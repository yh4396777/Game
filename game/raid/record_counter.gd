extends RefCounted
## 旧货商只看拿到现场的物件。交割后离开人物库存，赎回时沿用原编号。
const STOCK:=["disc_night","disc_boat","flashlight","lamp","clock","scrap_radio"]
const TAKES:=["disc_night","disc_boat","flashlight","lamp","clock","scrap_radio","cup","cloth","umbrella","tin","desk_fan","port_tone","cell","wine","glass_ship","spring","coil","flask","coffee"]
const NOTES:=["这两天旧公寓有人找一张换班表。","到船日，轮渡办公室会整理旧节目。","磅房那摞空票，别整叠扔掉。"]
const SPAN:=3
var lots:={}
var sold_on:=-1
var coffee_bought:=0
const COFFEE_LIMIT:=3
const COFFEE_PRICE:=100

func dump() -> Dictionary:
	return {"lots":lots.duplicate(true),"sold_on":sold_on,"coffee_bought":coffee_bought}

func restore(data:Dictionary,s=null) -> bool:
	if data.is_empty(): return true
	var stamp=data.get("sold_on")
	var bought=data.get("coffee_bought",0)
	if not (bought is int or bought is float) or bought!=int(bought) or bought<0 or bought>COFFEE_LIMIT: return false
	if not data.get("lots") is Dictionary or not (stamp is float or stamp is int) or stamp!=int(stamp): return false
	for id in data.lots:
		var lot=data.lots[id]
		if not lot is Dictionary or not lot.get("unit") is Dictionary: return false
		var unit:Dictionary=lot.unit
		if not id is String or unit.get("id")!=id or unit.get("kind") not in TAKES: return false
		if unit.get("home")!="" or unit.get("loc")!="bag" or not unit.get("origin") is String: return false
		for x in [lot.get("day"),unit.get("q")]:
			if not (x is int or x is float) or x!=int(x) or x<1: return false
		if unit.q>100 or unit.get("order","")!="": return false
		if s and (not s.inv.issued(id) or s.inv.items.has(id) or s.day.day<lot.day): return false
	sold_on=int(stamp)
	coffee_bought=int(bought)
	lots=data.lots.duplicate(true)
	return true

func near(s) -> bool:
	return s.away() and s.harbor.area=="subway" and s.level==0 and absf(s.feet.x-760)<42

func cycle(s) -> int:
	return floori((s.day.day-1)/float(SPAN))

func offer(s) -> String:
	return STOCK[cycle(s)%STOCK.size()]

func hint(s) -> String:
	return NOTES[cycle(s)%NOTES.size()]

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
		if unit.kind not in TAKES or unit.get("device",{}): continue
		unit.amount=_pay(s,unit)
		rows.append(unit)
	return rows

func _pay(s,it:Dictionary) -> int:
	return maxi(1,floori(s.inv.info(it.kind).price*(.32+.004*it.q)))

func deal(s,id:String,amount:int) -> String:
	var match_row:={}
	for row in quotes(s):
		if row.id==id and row.amount==amount:
			match_row=row
			break
	if match_row.is_empty(): return "那份报价已经失效。"
	var key:String=match_row.kind
	var label:String=s.inv.info(key).name
	if amount<0:
		if s.day.cash+amount<0: return "现金不够，差 %d G。"%(-s.day.cash-amount)
		var reason:String=s.inv.room_for(key,"bag")
		if reason!="": return reason
		if id=="buy" or id.begins_with("coffee-"):
			var emergency:=id.begins_with("coffee-")
			var new_id:String=s.inv.add(key,"bag",int(match_row.q),"废线夜市 · 烘焙铺补货" if emergency else "废线夜市 · 铜印")
			if new_id=="": return "背包里放不下。"
			s.inv.items[new_id].cost=-amount
			if emergency: coffee_bought+=1
			else: sold_on=cycle(s)
		else:
			var item:Dictionary=lots[id].unit.duplicate(true)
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
		for tag in ["order","marked","personal","lock"]: unit.erase(tag)
		s.inv.remove(id)
		lots[id]={"day":s.day.day,"unit":unit}
		s.day.post(amount,"零售","废线夜市 · "+label,key,1,0,amount)
	s.changed()
	s.day.record("旧货商 · %s   %+d G"%[label,amount])
	if id.begins_with("coffee-"): return "咖啡已入包，摊上还剩 %d 袋。"%coffee_left(s)
	return "你那件我认得。号码还是 %s。"%id if amount<0 and id!="buy" else ("已装进背包。撤回时保留。" if amount<0 else "回条 %s，最迟第 %d 日取回。"%[id,s.day.day+SPAN])

func daily(s) -> void:
	for id in lots.keys():
		if s.day.day>int(lots[id].day)+SPAN: lots.erase(id)
