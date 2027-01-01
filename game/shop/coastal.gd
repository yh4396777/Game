extends RefCounted
## 航行只改变老雷所在的码头，货与钱在买家面前同时交割。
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
const BOARD:=440.
const MEET:=1318.
const WORK:=1168.
const REACH:=66.
const LEFT:=201.
const RIGHT:=1368.
var landing:=""
var foot:=BOARD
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
		"receipt":receipt.duplicate(true),"landing":landing,"foot":foot,"mode":mode,"trips":trips,"earned":earned,"best":best,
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

static func signature(k:String,item:Dictionary)->bool:
	var device:Dictionary=item.get("device",{})
	if k=="R":
		if not item.has("sewn"): return item.kind=="raincoat" and item.get("q",0)>=75
		var stitch:Dictionary=item.get("sewn",{})
		return item.kind=="raincoat" and stitch.get("pocket",false) and stitch.get("holes",1)==0 and stitch.get("seams",0)>=75
	if device.is_empty(): return false
	if k=="L": return item.kind=="receiver" and Device.tuned(device)
	return item.kind=="desk_fan" and Device.state(device).quiet and device.tests.has("1")

func leg(s,k:String,item:Dictionary,index:int)->Dictionary:
	var row:={"port":k,"uid":item.id,"kind":item.kind,"q":item.q,"source":referral(s,k),
		"special":signature(k,item),"urgent":item.kind==preferred(s,k,s.day.day),"current":tide(s,s.day.day)[index]==k}
	# 样品按首件给试制费，后续台扇得能给整排座位送风。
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
	# 紧俏货、街坊介绍与顺潮各自兑现。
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

func _net(rows:Array,rank:int)->int:
	var total:=bonus(rows,rank)
	for row in rows:
		total+=int(row.received)-int(row.fare)
	return total

## 未记录进价的货物不参与整趟利润估算。
static func costs(rows:Array)->Dictionary:
	var amount:=0
	var bought:=true
	for row in rows:
		if not row.has("cost"): return {}
		amount+=int(row.cost)
		if not row.get("purchased",false): bought=false
	return {"cost":amount,"purchased":bought}

# 到港以后背包仍在老雷身上。只保存落脚处、已经当面成交的原件和真实收款。
func dock_open(s)->bool:
	return landing=="" and s.flow.rank>=3 and available(s)

func launch_ready(s)->bool:
	if landing!="": return absf(foot-BOARD)<=REACH and available(s)
	return dock_open(s) and s.level==1 and absf(s.feet.x-1497.)<=47.

func by_customer(s)->bool:
	return landing in PORTS and available(s) and absf(foot-MEET)<=REACH

func land(s,origin:String,target:String)->bool:
	if not launch_ready(s) or origin!=landing or target==origin or target!="" and target not in PORTS: return false
	landing=target
	foot=BOARD
	if target=="" and voyage: _return(s)
	s.changed()
	return true

func visited()->String:
	return route(voyage.get("rows",[]))

func can_trade(s)->bool:
	if not by_customer(s) or landing in visited() or visited().length()>=capacity(s.flow.rank): return false
	return last_day<s.day.day if not voyage else voyage.day==s.day.day and voyage.rank==s.flow.rank

func carried(s)->Array:
	if not can_trade(s): return []
	return s.inv.list_at("bag").filter(func(i):return permitted(s,i,landing))

func offer(s,uid:String)->Dictionary:
	var item:Dictionary=s.inv.items.get(uid,{})
	if not can_trade(s) or item.get("loc","")!="bag" or not permitted(s,item,landing): return {}
	var row:=leg(s,landing,item,visited().length())
	var fare:=0 if s.facilities.expansions.has("yard") else FARE
	var gross:=price(s,row,s.flow.rank)
	return {"item":item.duplicate(true),"day":s.day.day,"rank":s.flow.rank,"row":row,
		"visits":visited(),"fare":fare,"gross":gross,"net":gross-fare}

func sell(s,shown:Dictionary)->String:
	var uid:String=shown.get("item",{}).get("id","")
	if not shown or uid=="" or offer(s,uid)!=shown: return "货对不上。让我再看一眼。"
	var row:Dictionary=shown.row.duplicate(true)
	var item:Dictionary=s.inv.items[uid]
	row.erase("warning")
	row.received=shown.gross
	row.fare=shown.fare
	if not s.day.post(row.received,"港口现款",PORTS[landing].buyer,row.kind,1): return "这笔钱没收着。"
	if row.fare: s.day.post(-row.fare,"货款",PORTS[landing].name+"泊位费")
	if item.has("device"):
		item.device.holder=PORTS[landing].buyer
		s.bench.outside[uid]=item.device
	s.inv.remove(uid)
	s.trade.prune(s.inv)
	if not voyage:
		last_day=s.day.day
		voyage={"day":last_day,"rank":s.flow.rank,"rows":[],"gift":{}}
	voyage.rows.append(row)
	stamps[landing]=int(stamps.get(landing,0))+1
	if row.special and not seals.has(landing): seals[landing]=last_day
	s.day.record("%s买了%s，到手 %d G。"%[PORTS[landing].buyer,s.inv.info(row.kind).name,shown.net])
	s.changed()
	return ""

# 同一趟只收一份回礼。没伸手、背包满或已离开买家，都不把东西移到店里。
func gifts(s)->Array:
	if not by_customer(s) or not voyage or voyage.gift or landing not in visited(): return []
	var kinds:=[PORTS[landing]["return"]]
	if seals.has(landing): kinds.append(KITS[landing])
	return kinds

func take_gift(s,kind:String)->String:
	if kind not in gifts(s): return "这件已经收过了。"
	var grade:=mini(95,62+int(stamps[landing])*3+int(s.facilities.expansions.has("base"))*12)
	var uid:String=s.inv.add(kind,"bag",grade,PORTS[landing].buyer+"的回礼")
	if uid=="": return "背包里放不下了。"
	voyage.gift={"port":landing,"kind":kind,"uid":uid}
	s.day.record("%s送了我一份%s。"%[PORTS[landing].buyer,s.inv.info(kind).name])
	s.changed()
	return ""

# 第一面旗挂起来以后，可在邮船或剧团当面接下长期差事。推辞仍能往来。
func service(s)->String:
	if not available(s) or absf(foot-WORK)>REACH or not pennants or mode!="": return ""
	return {"R":"mail","T":"fair"}.get(landing,"")

func charter(s,choice:String)->String:
	if choice=="" or choice!=service(s): return "这趟不用捎东西。"
	mode=choice
	s.day.record("我跟%s说定了，往后走%s。"%[PORTS[landing].buyer,ENDINGS[choice]])
	s.changed()
	return ""

func _return(s)->void:
	var rows:Array=voyage.rows
	var rank:int=voyage.rank
	var code:=route(rows)
	var extra:=bonus(rows,rank)
	var value:=_net(rows,rank)
	var won:bool=qualify(rows,rank) and code not in pennants
	if won: pennants.append(code)
	if extra: s.day.post(extra,"订单奖励","联运奖")
	trips+=1
	earned+=value
	best=maxi(best,value)
	receipt={"route":code,"value":value,"won":won}
	var marks:=""
	for row in rows:
		if row.special and seals[row.port]==last_day: marks+=row.port
	if marks!="": receipt.marks=marks
	receipt.merge(costs(rows))
	if rank>=5: buyer_due=code[-1]
	s.day.record("第 %d 航返港，净收 %d G。"%[trips,value])
	voyage={}
	if won: s.day.record(letter(s))

func morning(s)->void:
	if buyer_due!="" and landing=="": _invite(s)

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
		return "银幕前空着两把椅子。孟叔说，给你和小满的。下回别赶着走。"
	if stamps.get(receipt.route[-1],0)>1:
		return {"L":"守灯人把收货的时辰都记在海图上。他说，照着这串记号，就知道该在什么时候给你留灯。","R":"孩子们到堤上接信。有封没门牌，只画了一口歪灶。秋婶把信一翻，笑了。「我爹画锅，一向画不圆。」","T":"回单背面印着下场戏的开场时间。孟叔把散场那一栏划了，改成了回港的船期。"}[receipt.route[-1]]
	return PORTS[receipt.route[-1]].note

func _invite(s)->void:
	# 只占用空闲散客名额。剧情、取货、留货与街坊带来的客人原样保留。
	for guest in s.trade.queue:
		if guest.has("neighbour") or guest.get("priority",6)!=6 or guest.seller or guest.story or guest.has("purpose") or guest.has("concert") or guest.get("street_pick",false) or not guest.has("rate"): continue
		var dest:Dictionary=PORTS[buyer_due]
		if guest.has("topic") or guest.has("followup") or guest.has("intro_job") or guest.has("keepsake") or guest.has("bench_return") or guest.get("lead",false) or guest.get("lead_return",false) or guest.id in s.trade._holds.values(): continue
		var kind:=preferred(s,buyer_due,s.day.day)
		var more:=PackedStringArray()
		for other in dest.needs:
			if other!=kind: more.append(s.inv.info(other).name)
		var intro:String={"L":"我在白塔礁守灯，值夜得多备一手。","R":"苇湾的邮船要走好几天，船上缺不得东西。","T":"我们在潮声剧场巡演，道具又该换了。"}[buyer_due]
		var line:String=intro+"上回你送来的用完了。你这儿还有%s吗？"%s.inv.info(kind).name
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
	if not data.landing is String or data.size()!=dump().size(): return false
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
		if k not in stamps or not whole(data.seals[k],1,last_day): return false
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
	landing=data.landing
	if not (data.foot is float or data.foot is int) or not is_finite(data.foot) or data.foot<LEFT or data.foot>RIGHT: return false
	foot=float(data.foot)
	if landing!="":
		if landing not in PORTS or s.flow.rank<3 or not available(s) or s.trade.serving: return false
		if s.level!=1 or absf(s.feet.x-1497.)>47.: return false
	elif foot!=BOARD: return false
	if (trips==0)!=bill.is_empty(): return false
	var v:Dictionary=data.voyage
	var count:=0
	for k in stamps: count+=int(stamps[k])
	var in_progress:=0
	if v:
		if not v.get("rows") is Array: return false
		in_progress=v.rows.size()
	if trips+int(not v.is_empty())>last_day or count<trips+in_progress or count>trips*3+in_progress: return false
	if (trips==0)!=(earned==0) or (trips==0)!=(best==0) or earned>best*trips: return false
	if trips==1 and (earned!=receipt.value or count!=receipt.route.length()+in_progress): return false
	if buyer_due!="" and (trips==0 or buyer_due!=bill.route[-1]): return false
	for k in PORTS:
		if int(stamps.get(k,0))<pennants.size(): return false
	if not v:
		if (trips==0)!=(last_day==0): return false
		for k in stamps:
			if stamps[k]>trips: return false
		return true
	if not landing or v.size()!=4 or not whole(v.get("day"),s.day.day,s.day.day) or v.day!=last_day: return false
	if not whole(v.get("rank"),s.flow.rank,s.flow.rank) or not v.get("rows") is Array: return false
	if not v.rows or v.rows.size()>capacity(s.flow.rank) or not v.get("gift") is Dictionary: return false
	if s.day.receipts.filter(func(slip):return slip.category=="港口现款").size()!=v.rows.size(): return false
	var seen:={}
	var used_ports:={}
	var entry:=0
	for row in v.rows:
		if not row is Dictionary or not row.get("port") is String or row.port not in stamps or row.port in used_ports: return false
		if row.get("kind") not in PORTS[row.port].needs or not whole(row.get("q"),1,100): return false
		if row.has("cost")!=row.has("purchased"): return false
		if row.has("cost") and (not whole(row.cost,0,2000000000) or not row.get("purchased") is bool): return false
		if not whole(row.get("received"),1,1000000) or not whole(row.get("fare"),0,FARE): return false
		if row.fare!=(0 if s.facilities.expansions.has("yard") else FARE): return false
		if not row.get("uid") is String or not s.inv.issued(row.uid) or s.inv.items.has(row.uid) or row.uid in seen: return false
		if not row.get("source") is String or row.source!=referral(s,row.port) or not row.get("urgent") is bool or not row.get("special") is bool or not row.get("current") is bool: return false
		if row.special and (row.kind!=SAMPLES[row.port] or not seals.has(row.port)): return false
		if seals.get(row.port,0)==last_day and not row.special: return false
		var reward:=CRAFT_PAY if seals.get(row.port,0)==last_day else FOLLOW_PAY
		if not whole(row.get("craft"),0,CRAFT_PAY) or row.craft!=(reward if row.special else 0): return false
		if row.received!=price(s,row,s.flow.rank): return false
		if row.current!=(tide(s,last_day)[seen.size()]==row.port) or row.urgent!=(preferred(s,row.port,last_day)==row.kind): return false
		# 当面结算的每一笔都已在当天收据中，不能靠次晨补发。
		while entry<s.day.receipts.size() and s.day.receipts[entry].category!="港口现款": entry+=1
		if entry>=s.day.receipts.size(): return false
		var sale:Dictionary=s.day.receipts[entry]
		if sale.name!=PORTS[row.port].buyer or sale.kind!=row.kind or sale.amount!=row.received or sale.qty!=1: return false
		entry+=1
		if row.fare:
			if entry>=s.day.receipts.size() or s.day.receipts[entry].category!="货款" or s.day.receipts[entry].amount!=-row.fare or s.day.receipts[entry].name!=PORTS[row.port].name+"泊位费": return false
			entry+=1
		used_ports[row.port]=true
		seen[row.uid]=true
	for k in stamps:
		var previous:int=stamps[k]-int(used_ports.has(k))
		if previous>trips or previous<pennants.size(): return false
		if previous==0 and (k in receipt.get("route","") or seals.get(k,last_day)<last_day): return false
		if seals.get(k,0)==last_day and not used_ports.has(k): return false
	if v.gift:
		var gift:Dictionary=v.gift
		if gift.size()!=3 or gift.get("port") not in used_ports or not gift.get("uid") is String: return false
		var original:Dictionary=s.inv.items.get(gift.uid,{})
		if not original or original.kind!=gift.get("kind") or original.loc!="bag": return false
		if original.origin!=PORTS[gift.port].buyer+"的回礼": return false
		if gift.kind!=PORTS[gift.port]["return"] and (not seals.has(gift.port) or gift.kind!=KITS[gift.port]): return false
	voyage=v.duplicate(true)
	voyage.day=last_day
	voyage.rank=s.flow.rank
	for row in voyage.rows:
		for key in ["q","craft","cost","received","fare"]:
			if row.has(key): row[key]=int(row[key])
	return true
