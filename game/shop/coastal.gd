extends RefCounted
## 归航簿。选择时只记货号，签单后按每站封存的货品、潮序和介绍信结算。
const Device=preload("res://shop/device.gd")
const Advice=preload("res://shop/transfer_advice.gd")
const PORTS:={
	"L":{"name":"白塔礁","buyer":"守灯人阿源","needs":["lamp","lantern","bulb","receiver","cell","compass"],
		"return":"electronic","note":"塔脚的小窗亮起来了。守灯人阿源在回单背面画了张海图，标出两条进港的水道。"},
	"R":{"name":"苇湾","buyer":"邮船长秋婶","needs":["grain","wine","beer","medicine","raincoat","satchel","travel_set"],
		"return":"grape_seed","note":"秋婶说，苇湾八年没来信了。打仗封航，海那头的邮差把信袋吊在房梁上。一封也没扔。"},
	"T":{"name":"潮声剧场","buyer":"巡演领班孟叔","needs":["chime","sailboat","glass_ship","musicbox","craft","custom","watch","desk_fan"],
		"return":"design","note":"回单里夹了张电影票。孟叔在背面写了一行字，「靠过道那把椅子，给你留着。」"}}
const TIDES:=["LRT","RTL","TLR","LTR","TRL","RLT"]
const FARE:=15
const CRAFT_PAY:=280
const FOLLOW_PAY:=80
const SEAL_PAY:=350
const STANDARD:=60
const ENDINGS:={"mail":"邮路","fair":"巡展"}
const SPECIAL:={"L":"收音机能清楚收到港务台","R":"品质 75 以上的雨衣","T":"开到高档也安静的台扇"}
const SAMPLES:={"L":"receiver","R":"raincoat","T":"desk_fan"}
const KITS:={"L":"kit","R":"umbrella","T":"cloth"}
var seals:Dictionary={}
var stamps:Dictionary={}
var pennants:Array=[]
var voyage:Dictionary={}
var receipt:Dictionary={}
var mode:=""
var trips:=0
var earned:=0
var best:=0
var last_day:=0
var buyer_due:=""

func dump()->Dictionary:
	return {"stamps":stamps.duplicate(),"pennants":pennants.duplicate(),"voyage":voyage.duplicate(true),
		"receipt":receipt.duplicate(true),"mode":mode,"trips":trips,"earned":earned,"best":best,
		"last_day":last_day,"seals":seals.duplicate(),"buyer_due":buyer_due}

static func capacity(rank:int)->int:
	return 3 if rank>=6 else (2 if rank>=4 else (1 if rank>=3 else 0))

static func label(route:String)->String:
	var parts:=PackedStringArray()
	for code in route: parts.append(PORTS[code].name)
	return " → ".join(parts)

static func tide(s,date:int)->String:
	return TIDES[posmod(date+s.draw_seed,TIDES.size())]

static func preferred(s,k:String,date:int)->String:
	var needs:Array=PORTS[k].needs
	return needs[posmod(floori(date/3.)+s.draw_seed+k.unicode_at(0),needs.size())]

static func referral(s,k:String)->String:
	if s.local_trade.progress.get(k,0)>=4: return s.local_trade.BONDS[k].name
	match k:
		"L":
			if s.neighbours.father_day>0: return "老梁的海图"
			if s.foley.delivered>0: return "小满的录音"
			if s.neighbours.spread.has("night"): return "夜校"
			if s.neighbours.spread.has("air"): return "街口电台"
		"R":
			if s.parcel.count or s.parcel.unread: return "苇湾回信"
			if s.neighbours.spread.has("rain"): return "接雨装置"
		"T":
			if s.neighbours.theatre.studied or s.foley.archive_click: return "放映员"
			if s.display.delivered: return "电车售票员"
			if s.neighbours.casebook.finished or s.neighbours.casebook.past: return "失主"
			if s.neighbours.spread.has("retro"): return "旧物展"
	return ""

func next_goal(s)->String:
	match s.flow.rank:
		0,1,2: return "扩成社区杂货铺，船行才收整批货。"
		3: return "这趟只靠一港。"
		4: return "一趟最多靠两港。"
		5: return "一趟最多靠两港。返航后有买手上门。"
		6: return "一趟能把三港都跑完。"
	if pennants.is_empty(): return "顺着潮水跑完三港，每件品质都到 60，就能拿首旗。"
	if mode=="": return "决定老船今后载什么。"
	if pennants.size()<6: return "按不同潮序集齐六旗，修复船模。"
	return "六面航旗齐了。"

func unlocked(s)->bool:
	return s.flow.modern and s.flow.stage=="trading" and preload("res://shop/growth.gd").allows(s,"coast") and not s.trade.queue.any(func(g):return g.id=="first")

func available(s)->bool:
	return unlocked(s) and not s.away() and s.day.shop!="open" and s.flow.report.is_empty() and s.day.pressure<5

static func permitted(s,item:Dictionary,k:String)->bool:
	return k in PORTS and item.get("kind","") in PORTS[k].needs and free_stock(s,item)

static func free_stock(s,item:Dictionary)->bool:
	if not s.inv.is_owned_location(item.get("loc","")) or item.get("home","")!="": return false
	if s.inv.fresh_factor(item)<=0: return false
	if s.inv.liquid(item)!="" and (item.ml!=item.capacity or item.get("refilled",false)): return false
	if item.kind in s.inv.PROTECTED or "剧情" in s.inv.info(item.kind).tags: return false
	if item.has("part") or item.id in s.inv.equipped.values() or item.id in s.display.placements: return false
	if item.has("device") and (not Device.saleable(item.device) or item.device.owner!="" or not Device.state(item.device).runs): return false
	if item.id in s.bench.jobs or item.id==s.neighbours.theatre.uid: return false
	if item.id==s.neighbours.casebook.plate.get("uid","") and not s.neighbours.casebook.finished: return false
	for part in s.parcel.layout.values():
		if part.get("uid","")==item.id: return false
	return true

func stock(s,k:String)->Array:
	var rows:Array=[]
	for item in s.inv.owned():
		if permitted(s,item,k): rows.append(item)
	rows.sort_custom(func(a,b): return a.q>b.q if a.q!=b.q else a.id<b.id)
	return rows

static func signature(k:String,item:Dictionary)->bool:
	var device:Dictionary=item.get("device",{})
	if k=="R":
		if not item.has("sewn"): return item.kind=="raincoat" and item.get("q",0)>=75
		var stitch:Dictionary=item.get("sewn",{})
		return item.kind=="raincoat" and stitch.get("pocket",false) and stitch.get("holes",1)==0 and stitch.get("seams",0)>=75
	if device.is_empty(): return false
	if k=="L": return item.kind=="receiver" and Device.tuned(device)
	return item.kind=="desk_fan" and Device.state(device).quiet and device.tests.has("1")

func leg(s,k:String,item:Dictionary,index:int,delay:=0)->Dictionary:
	var row:={"port":k,"uid":item.id,"kind":item.kind,"q":item.q,"source":referral(s,k),
		"special":signature(k,item),"urgent":item.kind==preferred(s,k,s.day.day),"current":tide(s,s.day.day+delay)[index]==k}
	# 样品按首件给试制费，后续台扇得能给整排座位送风。运单封存本次实际报价。
	if k=="T" and seals.has(k) and row.special:
		row.special=Device.state(item.device).swing
	row.craft=(FOLLOW_PAY if seals.has(k) else CRAFT_PAY) if row.special else 0
	var warning:=Advice.warning(s,item)
	if warning!="": row.warning=warning
	if item.has("cost"):
		row.cost=int(item.cost)
		row.purchased=s.inv.acquired_price(item)>=0
	return row

static func price(s,row:Dictionary,rank:int)->int:
	var base:int=s.inv.info(row.kind).price
	# 接驳费按店级给付，紧俏货、街坊介绍与顺潮各自兑现，普通廉价货仍然能开航。
	var premium:=100+int(row.urgent)*50+int(row.current)*30+int(row.source!="")*25
	return int(row.craft)+(rank-2)*23+roundi((base*(1.+float(row.q)/65.0)+row.q*.45)*premium/100.)

static func referral_pay(s,row:Dictionary,rank:int)->int:
	if row.source=="": return 0
	var plain:=row.duplicate()
	plain.source=""
	return price(s,row,rank)-price(s,plain,rank)

static func route(rows:Array)->String:
	var code:=""
	for row in rows: code+=row.port
	return code

func qualify(rows:Array,rank:int)->bool:
	return rank==7 and rows.size()==3 and rows.all(func(a):return a.current and (a.q>=STANDARD or a.special))

func bonus(rows:Array,rank:int)->int:
	var amount:int=[0,0,120,460][rows.size()]
	if qualify(rows,rank): amount+=360 if route(rows) in pennants else 1200
	if mode=="mail" and rows.size()>=2: amount+=180
	if mode=="fair" and rows.all(func(r):return r.q>=80): amount+=rows.size()*135
	if seals.size()==3 and rows.any(func(r):return r.special): amount+=SEAL_PAY
	if pennants.size()==6 and rows.size()==3: amount+=260
	return amount

func net(s,rows:Array,rank:int)->int:
	var total:=bonus(rows,rank)-FARE*rows.size()
	for row in rows:
		if row.has("received"): total+=int(row.received)
		elif row.has("signed"): total+=int(row.signed)
		else: total+=price(s,row,rank)
	return total

## 运费在启航时扣。未记录进价的货物不参与整单利润估算。
static func costs(rows:Array)->Dictionary:
	var amount:=0
	var bought:=true
	for row in rows:
		if not row.has("cost"): return {}
		amount+=int(row.cost)
		if not row.get("purchased",false): bought=false
	return {"cost":amount,"purchased":bought}

func quote(s,draft:Array,delay:=0)->Array:
	var rows:=[]
	if draft.size()>capacity(s.flow.rank) or delay not in [0,1] or (delay==1 and not s.facilities.expansions.has("roof")): return []
	for slot in draft:
		if not slot is Dictionary or not slot.get("port") is String or slot.port not in PORTS or not slot.get("uid") is String: return []
		var unit:Dictionary=s.inv.items.get(slot.uid,{})
		if not permitted(s,unit,slot.port) or slot.port in route(rows): return []
		rows.append(leg(s,slot.port,unit,rows.size(),delay))
	return rows

## 重新比对签字前看见的货物。只卸下变动的那一件，其余按新的停靠次序计价。
func review(s,draft:Array,shown:Array,delay:int)->Dictionary:
	var keep:=[]
	var missing:=PackedStringArray()
	var first:=""
	for slot in draft:
		var key:String=slot.port
		var item:Dictionary=s.inv.items.get(slot.uid,{})
		var index:int=shown.find_custom(func(r):return r.uid==slot.uid and r.port==key)
		var prior:Dictionary=shown[index] if index>=0 else {}
		if permitted(s,item,key) and keep.size()<capacity(s.flow.rank) and not keep.any(func(r):return r.port==key):
			if not prior or leg(s,key,item,index,delay)==prior:
				keep.append(slot)
				continue
		if first=="": first=key
		var kind:String=prior.get("kind",item.get("kind",""))
		missing.append(PORTS[key].name+("的"+s.inv.info(kind).name if kind!="" else "的货"))
	return {"draft":keep,"first":first,"goods":"、".join(missing)}

func sail(s,draft:Array,expected:Array,date:int,delay:=0)->String:
	if pennants and mode=="": return "先为老船定下船籍。"
	if not available(s) or date!=s.day.day or not voyage.is_empty() or not receipt.is_empty() or last_day>=date: return "这一趟已经封舱。"
	var rows:=quote(s,draft,delay)
	if rows.is_empty() or rows!=expected: return "船单和货没对上。这趟还没发船，先核对装货单。"
	if not s.day.post(-FARE*rows.size(),"货款","沿海接驳运费"): return "钱不够付运费。"
	for row in rows:
		row.erase("warning")
		row.signed=price(s,row,s.flow.rank)
		var item:Dictionary=s.inv.items[row.uid]
		if item.has("device"):
			item.device.holder=PORTS[row.port].buyer
			s.bench.outside[row.uid]=item.device
		s.inv.remove(row.uid)
	s.trade.prune(s.inv)
	s.changed()
	last_day=date
	voyage={"day":date,"rank":s.flow.rank,"rows":rows,"paid":0,"delay":delay,"fast":s.facilities.expansions.has("yard")}
	s.day.record("装了 %d 件货出航，签收后结款。"%rows.size())
	return ""

func collect(s,key:String,serial:int,kit:=false)->String:
	if not available(s) or serial!=trips or receipt.is_empty() or key not in receipt.route: return "已领过这批回程货。"
	if kit and not seals.has(key): return "这港还没收过样品，先送一件过去。"
	var kind:String=KITS[key] if kit else PORTS[key]["return"]
	var uid:=""
	for bin in ["bag","shelf","store","kitchen"]:
		uid=s.inv.add(kind,bin,mini(95,62+stamps[key]*3+int(s.facilities.expansions.has("base"))*12),PORTS[key].name+" · 回程货")
		if uid!="": break
	if uid=="": return "腾出一格再来，货会替你留着。"
	s.day.record("第 %d 航 · 收到%s。"%[trips,s.inv.info(kind).name])
	receipt.clear()
	s.changed()
	return ""

static func knows_xiaoman(s)->bool:
	return s.trade.clues.has("met:foley") or s.foley.delivered>0 or s.market.flags.get("sent",false) or s.market.flags.get("reunion",false) or s.records.flags.has("rack")

static func liang_back(s)->bool:
	return s.market.flags.get("reunion",false) or s.neighbours.father_day>0

func letter(s)->String:
	if receipt.won and pennants.size()==1:
		if s.foley.delivered>0: return "小满把《末班船》放了一遍。录音停了，船声还在。她推开窗，桅杆上多了面新旗。"
		if knows_xiaoman(s): return "小满从食堂跑到栈桥上，指着船头。「快看！他们把咱们店名绣在旗上了。」"
		return "船头多了一面旗，边角绣着小店的名字。三家收货人都在旗背签了名，墨还没干。"
	if receipt.won and pennants.size()==6:
		if liang_back(s): return "最后一面旗也挂上了。老梁把船模放在柜台，说从今天起，每一条路上都有人记得你的店。"
		return "船模上最后一根空桅也挂上了旗。把六张航图叠在一起，条条水道都通向这家店。"
	if receipt.route[-1]=="T" and knows_xiaoman(s):
		return "银幕前空着两把椅子。孟叔说，给你和小满的。下趟船，记得上岸。"
	if stamps.get(receipt.route[-1],0)>1:
		return {"L":"守灯人把收货的时辰都记在海图上。他说，照着这串记号，就知道该在什么时候给你留灯。","R":"孩子们到堤上接信。有封没门牌，只画了一口歪灶。秋婶把信一翻，笑了。「我爹画锅，一向画不圆。」","T":"回单背面印着下场戏的开场时间。孟叔把散场那一栏划了，改成了回港的船期。"}[receipt.route[-1]]
	return PORTS[receipt.route[-1]].note

func charter(s,choice:String)->String:
	if not available(s) or choice not in ENDINGS or pennants.is_empty() or mode!="" or not voyage.is_empty(): return "船籍已定。"
	mode=choice
	s.day.record(("小满替船刷上了新名字。" if knows_xiaoman(s) else "我把新名字刷在船头。")+"往后走"+ENDINGS[choice]+"。")
	return ""

static func eta(v:Dictionary,i:int)->int:
	return v.day+v.delay+1+maxi(0,i-int(v.fast))

func morning(s)->void:
	if not voyage.is_empty():
		var v:=voyage
		var rows:Array=v.rows
		while v.paid<rows.size() and eta(v,v.paid)<=s.day.day:
			var station:Dictionary=rows[v.paid]
			var k:String=station.port
			if not s.day.post(station.signed,"尾款",PORTS[k].name,station.kind,1): return
			station.received=s.day.receipts.back().amount
			stamps[k]=int(stamps.get(k,0))+1
			s.day.record(PORTS[k].name+"已签收，货款 %d G 到账。"%station.received)
			v.paid+=1
		if v.paid==rows.size():
			var code:=route(rows)
			var extra:=bonus(rows,v.rank)
			var value:=net(s,rows,v.rank)
			var won:bool=qualify(rows,v.rank) and code not in pennants
			if won: pennants.append(code)
			for row in rows:
				if row.special and not seals.has(row.port):
					seals[row.port]=s.day.day
					s.day.record(PORTS[row.port].name+"留下了样品，返程可选工坊原料。")
			if extra: s.day.post(extra,"订单奖励","联运奖")
			trips+=1
			earned+=value
			best=maxi(best,value)
			receipt={"route":code,"value":value,"won":won}
			var marks:=""
			for row in rows:
				if row.special and seals[row.port]==s.day.day: marks+=row.port
			if marks!="": receipt.marks=marks
			receipt.merge(costs(rows))
			if v.rank>=5: buyer_due=code[-1]
			s.day.record("第 %d 航返港，扣运费后收 %d G。手机上可领一份回程货。"%[trips,value])
			voyage={}
	if buyer_due!="": _invite(s)

func _invite(s)->void:
	# 只占用空闲散客名额。剧情、取货、留货与街坊带来的客人原样保留。
	for guest in s.trade.queue:
		if guest.get("priority",6)!=6 or guest.seller or guest.story or guest.has("purpose") or guest.has("concert") or guest.get("street_pick",false) or not guest.has("rate"): continue
		var dest:Dictionary=PORTS[buyer_due]
		if guest.has("topic") or guest.has("followup") or guest.has("intro_job") or guest.has("keepsake") or guest.has("bench_return") or guest.get("lead",false) or guest.get("lead_return",false) or guest.id in s.trade._holds.values(): continue
		var kind:=preferred(s,buyer_due,s.day.day)
		var more:=PackedStringArray()
		for other in dest.needs:
			if other!=kind: more.append(s.inv.info(other).name)
		var intro:String={"L":"我在白塔礁守灯，值夜得多备一手。","R":"苇湾的邮船要走好几天，船上缺不得东西。","T":"我们在潮声剧场巡演，道具又该换了。"}[buyer_due]
		var line:String=intro+"上趟的货收到了。你这儿还有%s吗？"%s.inv.info(kind).name
		guest.clear()
		guest.merge({"id":"coast_"+buyer_due,"name":dest.buyer,"kind":kind,"min_q":1,"budget":900+100*pennants.size(),
			"rate":210+10*pennants.size(),"priority":5,"story":false,"seller":false,"offers":[],
			"line":line,"more":"、".join(more)+"也用得上。挑一样，我捎回去。"})
		buyer_due=""
		break

static func whole(v:Variant,low:int,high:int)->bool:
	return (v is float or v is int) and v==int(v) and v>=low and v<=high

func restore(data:Dictionary,s)->bool:
	if not data.has_all(dump().keys()) or not data.stamps is Dictionary or not data.pennants is Array: return false
	if not data.receipt is Dictionary or not data.voyage is Dictionary: return false
	if not data.mode is String or (data.mode!="" and data.mode not in ENDINGS): return false
	if not data.buyer_due is String or (data.buyer_due!="" and data.buyer_due not in PORTS): return false
	for key in ["trips","earned","best","last_day"]:
		if not whole(data[key],0,2000000000): return false
		set(key,int(data[key]))
	if last_day>s.day.day or best>earned or data.pennants.size()>trips or (data.mode!="" and not data.pennants): return false
	for k in data.stamps:
		if k not in PORTS or not whole(data.stamps[k],1,trips+1): return false
		stamps[k]=int(data.stamps[k])
	if not data.seals is Dictionary: return false
	for k in data.seals:
		if k not in stamps or not whole(data.seals[k],1,s.day.day): return false
		seals[k]=int(data.seals[k])
	for code in data.pennants:
		if code not in TIDES or code in pennants: return false
		pennants.append(code)
	mode=data.mode
	buyer_due=data.buyer_due
	var bill:Dictionary=data.receipt
	if bill:
		if not bill.get("route") is String or not whole(bill.get("value"),1,best) or not bill.get("won") is bool: return false
		if bill.route.is_empty() or bill.route.length()>3 or (bill.won and bill.route not in pennants): return false
		if not bill.get("marks","") is String or bill.get("marks","").length()>3: return false
		for k in bill.get("marks",""):
			if k not in bill.route or not seals.has(k) or bill.marks.count(k)!=1: return false
		var used:={}
		for k in bill.route:
			if k not in stamps or k in used: return false
			used[k]=true
		receipt=bill.duplicate()
		receipt.value=int(bill.value)
		if bill.has("cost")!=bill.has("purchased"): return false
		if bill.has("cost"):
			if not whole(bill.cost,0,6000000000) or not bill.get("purchased") is bool: return false
			receipt.cost=int(bill.cost)
	var v:Dictionary=data.voyage
	if v.is_empty(): return true
	if bill or not whole(v.get("day"),1,s.day.day) or v.day!=last_day or not whole(v.get("rank"),3,s.flow.rank): return false
	if not v.get("rows") is Array or v.rows.is_empty() or v.rows.size()>capacity(int(v.rank)): return false
	if not whole(v.get("paid"),0,v.rows.size()-1) or not whole(v.get("delay"),0,1) or not v.get("fast") is bool: return false
	if (v.fast and not s.facilities.expansions.has("yard")) or (v.delay and not s.facilities.expansions.has("roof")): return false
	if eta(v,int(v.paid))<=s.day.day or (v.paid and eta(v,int(v.paid)-1)>s.day.day): return false
	var seen:={}
	var used_ports:={}
	for row in v.rows:
		if not row is Dictionary or not row.get("port") is String or row.port not in PORTS or row.port in used_ports: return false
		if row.get("kind") not in PORTS[row.port].needs or not whole(row.get("q"),1,100): return false
		if row.has("cost")!=row.has("purchased"): return false
		if row.has("cost") and (not whole(row.cost,0,2000000000) or not row.get("purchased") is bool): return false
		if not whole(row.get("signed"),1,1000000): return false
		if row.has("received")!=(seen.size()<v.paid): return false
		if row.has("received") and (not whole(row.received,1,1000000) or row.received!=row.signed): return false
		if not row.get("uid") is String or not s.inv.issued(row.uid) or s.inv.items.has(row.uid) or row.uid in seen: return false
		if not row.get("source") is String or row.source.length()>18 or not row.get("urgent") is bool or not row.get("special") is bool or not row.get("current") is bool: return false
		if not whole(row.get("craft"),0,CRAFT_PAY) or row.craft!=((FOLLOW_PAY if seals.has(row.port) else CRAFT_PAY) if row.special else 0): return false
		if row.signed!=price(s,row,int(v.rank)): return false
		if row.current!=(tide(s,last_day+int(v.delay))[seen.size()]==row.port) or row.urgent!=(preferred(s,row.port,last_day)==row.kind): return false
		used_ports[row.port]=true
		seen[row.uid]=true
	voyage=v.duplicate(true)
	voyage.day=last_day
	voyage.rank=int(v.rank)
	voyage.delay=int(v.delay)
	voyage.paid=int(v.paid)
	for i in voyage.rows.size():
		var row:Dictionary=voyage.rows[i]
		row.q=int(row.q)
		row.craft=int(row.craft)
		if row.has("cost"): row.cost=int(row.cost)
		row.signed=int(row.signed)
		if i<voyage.paid: row.received=int(row.received)
	return true
