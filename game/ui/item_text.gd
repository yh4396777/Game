extends RefCounted
const Inventory=preload("res://pack/inventory.gd")
const Consumables=preload("res://pack/consumables.gd")
const Device=preload("res://shop/device.gd")
const StockText=preload("res://core/stock_text.gd")

static func source(origin:String) -> String:
	return StockText.source(origin)

static func weight(grams:int) -> String:
	return "%.2f kg"%(grams/1000.) if grams%10==0 else "%d 克"%grams

static func order_notes(s,item:Dictionary) -> Array[String]:
	var ids:Array=item.get("order_tags",[]).duplicate()
	var legacy:String=item.get("order","")
	if legacy!="" and not ids.has(legacy): ids.append(legacy)
	var result:Array[String]=[]
	for id in ids:
		var order:Dictionary=s.market.orders.get(id,{})
		if order: result.append("第 %d 日交给%s"%[order.due,order.name])
	if ids and not result: result.append("订单标记")
	return result

static func wrap_fields(fields,font:Font,px:int,width:float) -> Array[String]:
	var lines:Array[String]=[]
	var row:=""
	for field in fields:
		if field=="": continue
		var joined:String=row+"　"+field if row!="" else field
		if font.get_string_size(joined,0,-1,px).x<=width:
			row=joined
			continue
		if row!="": lines.append(row)
		row=""
		for c in field:
			if row!="" and font.get_string_size(row+c,0,-1,px).x>width:
				lines.append(row)
				row=""
			row+=c
	if row!="": lines.append(row)
	return lines

static func title_size(title:String,font:Font,px:int,width:float) -> int:
	while px>16 and font.get_string_size(title,0,-1,px).x>width: px-=1
	return px

static func properties(info: Dictionary,item: Dictionary) -> String:
	var q: int=item.q
	var grade: String="珍藏" if q>=95 else ("上乘" if q>=80 else ("优良" if q>=60 else ("良好" if q>=40 else "普通")))
	var text:="%s　%s %d 分"%[weight(Inventory.mass(info.grams,item)),grade,q]
	if item.has("ml"): text=weight(Inventory.mass(info.grams,item))+"　"+state_text(item)
	elif state_text(item)!="": text+="　"+state_text(item)
	var price:=Inventory.acquired_price(item)
	if price>=0: text+="　购入价 %d G"%price
	return text

static func state_text(item:Dictionary) -> String:
	var fields:=[]
	if item.has("ml"):
		fields.append("%d / %d mL"%[item.ml,item.capacity])
		if item.liquid=="water": fields.append(Consumables.proof(item))
	if item.kind=="test_cell": fields.append("电量 %d / 10"%item.charge)
	if Consumables.TESTERS.has(item.kind):
		fields.append("电量 %d / 10"%item.battery.charge if item.has("battery") else "未装电池")
	var age:=Consumables.freshness(item)
	if age!="": fields.append(age)
	return "　".join(fields)

static func detail(info:Dictionary,item:Dictionary) -> String:
	if item.has("sewn"):
		return "针脚 %d 分　%s　%s"%[item.sewn.seams,"旧绣" if item.sewn.crest else "素面",
			"带口袋" if item.sewn.pocket else "补过破口"]
	if not item.has("device"): return info.description
	var d:Dictionary=item.device
	var state:=Device.state(d)
	var status:="运转正常" if state.runs else "无法运转"
	if state.runs:
		match d.model:
			"fan": status=("静音" if state.quiet else "有杂音")+(" · 摇头" if state.swing else " · 定向")
			"radio": status="港务台 · 信号清晰" if Device.tuned(d) else "%.1f MHz"%(d.freq*.1)
			"record","box": status="原版音色" if state.voice else "普通音色"
	return status+("　铭牌清晰" if state.clean else "　铭牌积灰")
