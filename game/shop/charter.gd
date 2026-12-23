extends RefCounted
## Each line is one numbered lot. The draft contains positions only. Prices
## and the invoice are rebuilt from the same sailing when the order is signed.
const Grid=preload("res://pack/grid.gd")
const Trade=preload("res://shop/trade.gd")
const HOLD:=Vector2i(3,3)
const LOTS:=["turntable","scrap_radio","umbrella","cloth","kit","wire","cord"]
const FEE:=5

static func grade(s,arrival:int) -> int:
	return 40+posmod(hash([s.draw_seed,arrival,"charter"]),55)

static func occupied(inv,layout:Dictionary) -> Dictionary:
	var taken:={}
	for kind in layout:
		var spot: Array=layout[kind]
		var anchor:=Vector2i(spot[0],spot[1])
		for point in Grid.cells(inv.info(kind).shape,spot[2]):
			taken[anchor+point]=kind
	return taken

static func check(inv,layout:Dictionary,kind:String,spot:Array) -> String:
	if kind not in LOTS or layout.has(kind) or spot.size()!=3: return "这批货已装上船"
	for value in spot:
		if not (value is int or value is float) or int(value)!=value or value<0 or value>3: return "货得放在船舱里。"
	return Grid.check(HOLD,occupied(inv,layout),Grid.cells(inv.info(kind).shape,spot[2]),Vector2i(spot[0],spot[1]))

static func encode(layout:Dictionary) -> String:
	var result:=""
	for kind in layout:
		result+=str(LOTS.find(kind))
		for value in layout[kind]: result+=str(int(value))
	return result

static func unpack(inv,code:String) -> Dictionary:
	if code.length()%4 or code.length()>LOTS.size()*4 or code.is_empty(): return {}
	var layout:={}
	for index in range(0,code.length(),4):
		for n in 4:
			if code[index+n] not in "0123456789": return {}
		var lot:=int(code[index])
		if lot>=LOTS.size(): return {}
		var kind: String=LOTS[lot]
		var spot:=[int(code[index+1]),int(code[index+2]),int(code[index+3])]
		if check(inv,layout,kind,spot)!="": return {}
		layout[kind]=spot
	return layout

static func invoice(inv,code:String,arrival:int,q:int) -> Dictionary:
	var slots:=unpack(inv,code)
	if slots.is_empty(): return {}
	var prices:={}
	var cargo:={}
	var total:=FEE
	for kind in slots:
		prices[kind]=Trade.purchase_price(kind,q)
		cargo[kind]=1
		total+=prices[kind]
	return {"id":"charter","code":code,"cargo":cargo,"prices":prices,"arrival":arrival,"total":total,"q":q}
