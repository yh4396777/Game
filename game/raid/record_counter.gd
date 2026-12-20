extends RefCounted
const Goods=preload("res://pack/consumables.gd")
## 旧货商只看拿到现场的物件。交割后离开人物库存，赎回时沿用原编号。
const STOCK:=["disc_night","disc_boat","flashlight","lamp","clock","scrap_radio"]
const TAKES:=["disc_night","disc_boat","flashlight","lamp","clock","scrap_radio","cup","cloth","umbrella","tin","desk_fan","port_tone","cell","wine","glass_ship","spring","coil","flask","coffee"]
const NOTES:=["这两天旧公寓有人找一张换班表。","到船日，轮渡办公室会整理旧节目。","磅房那摞空票，别整叠扔掉。"]
const SPAN:=3
var lots:={}
var sold_on:=-1
var coffee_bought:=0
var sold_today:={}
const COFFEE_LIMIT:=3
const COFFEE_PRICE:=100

func dump() -> Dictionary:
	return {"lots":lots.duplicate(true),"sold_on":sold_on,"coffee_bought":coffee_bought,"sold_today":sold_today.duplicate()}

func restore(data:Dictionary,s=null) -> bool:
	if data.is_empty(): return true
	var stamp=data.get("sold_on")
	var bought=data.get("coffee_bought",0)
	if not data.get("sold_today",{}) is Dictionary: return false
	for key in data.get("sold_today",{}):
		if not key is String or not key.begins_with("stock-") or data.sold_today[key]!=true: return false
	if not (bought is int or bought is float) or bought!=int(bought) or bought<0 or bought>COFFEE_LIMIT: return false
	if not data.get("lots") is Dictionary or not (stamp is float or stamp is int) or stamp!=int(stamp): return false
	for id in data.lots:
		var lot=data.lots[id]
		if not lot is Dictionary or not lot.get("unit") is Dictionary: return false
		var unit:Dictionary=lot.unit
		if not id is String or unit.get("id")!=id or not _takes(unit): return false
		if unit.get("home")!="" or unit.get("loc")!="bag" or not unit.get("origin") is String: return false
		for x in [lot.get("day"),unit.get("q")]:
			if not (x is int or x is float) or x!=int(x) or x<1: return false
		if unit.q>100 or unit.get("order","")!="": return false
		if s and (not s.inv.issued(id) or s.inv.items.has(id) or s.day.day<lot.day): return false
		if s and (s.inv.info(unit.kind).is_empty() or not Goods.validate(unit,s.inv.items,s.inv._serial,{})): return false
	sold_today=data.get("sold_today",{}).duplicate()
	sold_on=int(stamp)
	coffee_bought=int(bought)
	lots=data.lots.duplicate(true)
	return true

func near(s) -> bool:
	return s.run.active(s) and s.harbor.area=="subway" and s.level==0 and absf(s.feet.x-760)<42

func cycle(s) -> int:
	return floori((s.day.day-1)/float(SPAN))

func offer(s) -> String:
	return STOCK[cycle(s)%STOCK.size()]

func hint(s) -> String:
	if s.market.flags.get("glasses_witness",false): return "我告诉他们了。老雷，还是老地方见。"
	if s.flow.flags.has("glasses_lost"): return "那副墨镜是我从井里捡的。你要找旧识，我作证。"
	return NOTES[cycle(s)%NOTES.size()]

func testify(s) -> String:
	if not near(s) or s.inv.field.state("shades")!="lost" or not s.flow.flags.has("glasses_lost"): return ""
	if s.market.flags.get("glasses_witness",false): return ""
	s.market.flags.glasses_witness=true
	s.day.record("拾得人认出了镜腿上的铜缝，答应替我联系旧识。")
	return hint(s)

func _takes(unit:Dictionary) -> bool:
	return unit.get("kind") is String and (unit.kind in TAKES or unit.get("liquid")=="water") and not unit.get("device",{})

func _daily_rows(s) -> Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("废线/%d/%d"%[s.draw_seed,s.day.day])
	var offers:=[
		"test_cell","pellet","pellet","pellet",["tester_basic","tester"][rng.randi_range(0,1)]
	]
	if rng.randf()<.35: offers.append("tester_pro")
	if rng.randf()<.3: offers.append("slug_pistol")
	var rows:=[]
	for index in offers.size():
		var id:="stock-%d-%d"%[s.day.day,index]
		if sold_today.has(id): continue
		var kind:String=offers[index]
		rows.append({"id":id,"kind":kind,"q":70,"origin":"废线夜市 · 今日现货",
			"amount":-int(s.inv.info(kind).price)})
	if rng.randf()<.35:
		var plan:String=["purifier","test_station","chiller"][rng.randi_range(0,2)]
		var spec:Array=s.facilities.PLANS[plan]
		if s.shop_level()>=spec[1] and not s.facilities.known.has(plan):
			rows.append({"id":"print-%d-%s"%[s.day.day,plan],"kind":plan,"plan":plan,
				"name":spec[0]+"蓝图","amount":-spec[2],"origin":"废线夜市 · 稀有图样"})
	return rows

func coffee_left(s) -> int:
	if not s.market.orders.has("coffee") and not s.market.flags.get("coffee_sold",false): return 0
	return COFFEE_LIMIT-coffee_bought

func quotes(s) -> Array:
	var rows:=[]
	if not near(s): return rows
	if coffee_left(s)>0:
		rows.append({"id":"coffee-"+str(coffee_bought+1),"kind":"coffee","q":72,"amount":-COFFEE_PRICE,
			"origin":"赶船的烘焙铺只托卖三袋，还剩 %d 袋"%coffee_left(s)})
	if sold_on!=cycle(s):
		var key:=offer(s)
		rows.append({"id":"buy","kind":key,"q":74,"amount":-ceili(1.12*s.inv.info(key).price),"origin":"背面压了旧货商的铜印"})
	for id:String in lots:
		var lot:Dictionary=lots[id]
		if s.day.day>int(lot.day)+SPAN: continue
		var row:Dictionary=lot.unit.duplicate()
		row.amount=-_pay(s,row)-maxi(3,ceili(.2*s.inv.info(row.kind).price))
		rows.append(row)
	for unit in s.inv.list_at("bag"):
		if not _takes(unit): continue
		unit.amount=_pay(s,unit)
		if unit.amount>0: rows.append(unit)
	if s.flow.modern: rows.append_array(_daily_rows(s))
	return rows

func _pay(s,it:Dictionary) -> int:
	if it.get("liquid","")=="water": return floori(Goods.base_value(it,0.)*.8)
	return maxi(1,floori(s.inv.info(it.kind).price*(.32+.004*it.q)))

func deal(s,id:String,amount:int,revision:=-1) -> String:
	var match_row:={}
	for row in quotes(s):
		if row.id==id and row.amount==amount and (revision<0 or row.get("revision",0)==revision):
			match_row=row
			break
	if match_row.is_empty(): return "那份报价已经失效。"
	var key:String=match_row.kind
	if match_row.has("plan"):
		if not s.day.post(amount,"build",match_row.name): return "现金不够。"
		s.facilities.known[key]=true
		s.day.record("废线夜市 · 购入"+match_row.name)
		return "已解锁，回店即可建造。"
	var label:String=s.inv.info(key).name
	if amount<0:
		if s.day.cash+amount<0: return "现金不够，差 %d G。"%(-s.day.cash-amount)
		if id=="buy" or id.begins_with("coffee-") or id.begins_with("stock-"):
			var reason:String=s.inv.room_for(key,"bag")
			if reason!="": return reason
			var emergency:=id.begins_with("coffee-")
			var new_id:String=s.inv.add(key,"bag",int(match_row.q),"废线夜市 · 烘焙铺补货" if emergency else "废线夜市 · 铜印")
			if new_id=="": return "背包里放不下。"
			s.inv.items[new_id].cost=-amount
			if emergency: coffee_bought+=1
			elif id.begins_with("stock-"): sold_today[id]=true
			else: sold_on=cycle(s)
		else:
			var item:Dictionary=lots[id].unit.duplicate(true)
			if s.inv.weight()+s.inv.grams_of(item)>s.inv.limit(): return "背包太重了。"
			var pos:Vector3i=s.inv._find_slot(key,"bag","",0)
			if not s.inv.issued(id) or s.inv.items.has(id) or pos.x<0: return "这张回条有问题。"
			item.erase("mirror")
			s.inv._set_pose(item,pos.x,pos.y,pos.z)
			item.q=int(item.q)
			item.cost=-amount
			s.inv.items[id]=item
			lots.erase(id)
		s.day.post(amount,"采购","废线夜市 · "+label,key,1)
	else:
		var unit:Dictionary=s.inv.items[id].duplicate(true)
		unit.home=""
		for tag in ["order","order_tags","marked","personal","lock"]: unit.erase(tag)
		s.inv.remove(id)
		lots[id]={"day":s.day.day,"unit":unit}
		s.day.post(amount,"零售","废线夜市 · "+label,key,1,0,amount)
	s.changed()
	s.day.record("旧货商 · %s   %+d G"%[label,amount])
	if id.begins_with("coffee-"): return "咖啡已入包，摊上还剩 %d 袋。"%coffee_left(s)
	if amount>0: return "%s，最迟第 %d 日取回。"%[label,s.day.day+SPAN]
	return "你那件我认得，给你留着呢。" if id.begins_with("P") else "已装进背包。撤回时保留。"

func daily(s) -> void:
	for key in sold_today.keys():
		if key.get_slice("-",1).to_int()<s.day.day: sold_today.erase(key)
	for id in lots.keys():
		if s.day.day>int(lots[id].day)+SPAN: lots.erase(id)
