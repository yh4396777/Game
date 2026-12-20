extends RefCounted
## 归航簿。选择时只记货号，签单后按每站封存的货品、潮序和介绍信结算。
const Device=preload("res://shop/device.gd")
const PORTS:={
	"L":{"name":"白塔礁","buyer":"守灯人阿源","needs":["lamp","lantern","bulb","receiver","cell","compass"],
		"return":"electronic","note":"最早复明的是塔脚的小窗。阿源拿你送去的灯照着海图，画出了第二条水道。"},
	"R":{"name":"苇湾","buyer":"邮船长秋婶","needs":["grain","wine","beer","medicine","raincoat","satchel","travel_set"],
		"return":"grape_seed","note":"邮船捎回一个新邮戳。秋婶说，上回有信到湾里，还是八年前。"},
	"T":{"name":"潮声剧场","buyer":"巡演领班孟叔","needs":["chime","sailboat","glass_ship","musicbox","craft","custom","watch","desk_fan"],
		"return":"design","note":"银幕前空着两把椅子。孟叔说，给你和小满的。下趟船，记得上岸。"}}
const TIDES:=["LRT","RTL","TLR","LTR","TRL","RLT"]
const FARE:=15
const STANDARD:=60
const ENDINGS:={"mail":"邮路","fair":"巡展"}
const SPECIAL:={"L":"试过港务台的收音机","R":"品质 ≥75 的雨衣","T":"试过高档的静音台扇"}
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
		0,1,2: return "升到 Lv.3，重开沿海货运。"
		3: return "单港试航。Lv.4 可连跑两港。"
		4: return "连跑两港。Lv.5 解锁驻店买手。"
		5: return "每次返航引来买手。Lv.6 开三港联运。"
		6: return "三港联运。Lv.7 可争取六面航旗。"
	if pennants.is_empty(): return "按潮序跑完三港，每件品质 ≥60，赢首旗。"
	if mode=="": return "决定老船今后载什么。"
	if pennants.size()<6: return "按不同潮序集齐六旗，修复船模。"
	return "六面航旗齐了。"

func unlocked(s)->bool:
	return s.flow.modern and s.flow.stage=="trading" and not s.trade.queue.any(func(g):return g.id=="first")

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
	return {"port":k,"uid":item.id,"kind":item.kind,"q":item.q,"source":referral(s,k),
		"special":signature(k,item),"urgent":item.kind==preferred(s,k,s.day.day),"current":tide(s,s.day.day+delay)[index]==k}

static func price(s,row:Dictionary,rank:int)->int:
	var base:int=s.inv.info(row.kind).price
	# 接驳费按店级给付，紧俏货、街坊介绍与顺潮各自兑现，普通廉价货仍然能开航。
	var premium:=100+int(row.urgent)*50+int(row.current)*30+int(row.source!="")*25
	return int(row.special)*280+(rank-2)*23+roundi((base*(1.+float(row.q)/65.0)+row.q*.45)*premium/100.)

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
	if seals.size()==3 and rows.any(func(r):return r.special): amount+=350
	if pennants.size()==6 and rows.size()==3: amount+=260
	return amount

func net(s,rows:Array,rank:int)->int:
	var total:=bonus(rows,rank)-FARE*rows.size()
	for row in rows: total+=price(s,row,rank)
	return total

func quote(s,draft:Array,delay:=0)->Array:
	var rows:=[]
	if draft.size()>capacity(s.flow.rank) or delay not in [0,1] or (delay==1 and not s.facilities.expansions.has("roof")): return []
	for slot in draft:
		if not slot is Dictionary or not slot.get("port") is String or slot.port not in PORTS or not slot.get("uid") is String: return []
		var unit:Dictionary=s.inv.items.get(slot.uid,{})
		if not permitted(s,unit,slot.port) or slot.port in route(rows): return []
		rows.append(leg(s,slot.port,unit,rows.size(),delay))
	return rows

func sail(s,draft:Array,expected:Array,date:int,delay:=0)->String:
	if pennants and mode=="": return "先为老船定下船籍。"
	if not available(s) or date!=s.day.day or not voyage.is_empty() or not receipt.is_empty() or last_day>=date: return "这一趟已经封舱。"
	var rows:=quote(s,draft,delay)
	if rows.is_empty() or rows!=expected: return "店货或报价已变，请重新配货。"
	if not s.day.post(-FARE*rows.size(),"货款","沿海接驳"): return "运费不足。"
	for row in rows:
		var item:Dictionary=s.inv.items[row.uid]
		if item.has("device"):
			item.device.holder=PORTS[row.port].buyer
			s.bench.outside[row.uid]=item.device
		s.inv.remove(row.uid)
	s.trade.prune(s.inv)
	s.changed()
	last_day=date
	voyage={"day":date,"rank":s.flow.rank,"rows":rows,"paid":0,"delay":delay,"fast":s.facilities.expansions.has("yard")}
	s.day.record("出航 · "+label(route(rows))+"，货款按靠港日到账。")
	return ""

func collect(s,key:String,serial:int,kit:=false)->String:
	if not available(s) or serial!=trips or receipt.is_empty() or key not in receipt.route: return "已领过这批回程货。"
	if kit and not seals.has(key): return "先交付该港的工艺样品。"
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

func charter(s,choice:String)->String:
	if not available(s) or choice not in ENDINGS or pennants.is_empty() or mode!="" or not voyage.is_empty(): return "船籍已定。"
	mode=choice
	s.day.record("小满替船刷上了新名字。往后走"+ENDINGS[choice]+"。")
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
			var amount:=price(s,station,v.rank)
			s.day.post(amount,"尾款",PORTS[k].name,station.kind,1)
			stamps[k]=int(stamps.get(k,0))+1
			s.day.record(PORTS[k].name+"已签收。")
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
			if v.rank>=5: buyer_due=code[-1]
			s.day.record("第 %d 航返港，手机上可领取回程货。"%trips)
			voyage={}
	if buyer_due!="": _invite(s)

func _invite(s)->void:
	# 只占用空闲散客名额。剧情、取货、留货与街坊带来的客人原样保留。
	for guest in s.trade.queue:
		if guest.get("priority",6)!=6 or guest.seller or guest.story or guest.has("purpose") or guest.has("concert") or guest.get("street_pick",false) or not guest.has("rate"): continue
		var dest:Dictionary=PORTS[buyer_due]
		for flag in ["food","food_or_drink","both","water_min"]: guest.erase(flag)
		guest.id="coast_"+buyer_due
		guest.name=dest.buyer
		guest.kind=preferred(s,buyer_due,s.day.day)
		guest.min_q=1
		guest.budget=900+100*pennants.size()
		guest.rate=210+10*pennants.size()
		guest.priority=5
		guest.line="船带到了。再给我挑些%s，留给下一班。"%s.inv.info(guest.kind).name
		guest.more="你那趟跑得漂亮。今天收"+dest.name+"用得上的货，我带足了钱。"
		buyer_due=""
		break

static func whole(v:Variant,low:int,high:int)->bool:
	return (v is float or v is int) and v==int(v) and v>=low and v<=high

func restore(data:Dictionary,s)->bool:
	if data.is_empty(): return true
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
		var used:={}
		for k in bill.route:
			if k not in stamps or k in used: return false
			used[k]=true
		receipt=bill.duplicate()
		receipt.value=int(bill.value)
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
		if not row.get("uid") is String or not s.inv.issued(row.uid) or s.inv.items.has(row.uid) or row.uid in seen: return false
		if not row.get("source") is String or row.source.length()>18 or not row.get("urgent") is bool or not row.get("special") is bool or not row.get("current") is bool: return false
		if row.current!=(tide(s,last_day+int(v.delay))[seen.size()]==row.port) or row.urgent!=(preferred(s,row.port,last_day)==row.kind): return false
		used_ports[row.port]=true
		seen[row.uid]=true
	voyage=v.duplicate(true)
	voyage.day=last_day
	voyage.rank=int(v.rank)
	voyage.delay=int(v.delay)
	voyage.paid=int(v.paid)
	for row in voyage.rows: row.q=int(row.q)
	return true
