extends RefCounted
const Relative=preload("res://core/relative_time.gd")
const Inventory=preload("res://pack/inventory.gd")
const Consumables=preload("res://pack/consumables.gd")
const Device=preload("res://shop/device.gd")
const StockText=preload("res://core/stock_text.gd")
const Indigo=preload("res://ui/indigo_goods.gd")
const NAME_PX := preload("res://ui/theme.gd").ITEM
const RECORDINGS:=["archive_reel","lullaby"]

static func source(origin:String) -> String:
	return StockText.source(origin)

static func weight(grams:int) -> String:
	return "%.2f kg"%(grams/1000.) if grams%10==0 else "%d 克"%grams

# 货格只抄实物和已知价格。完整来历、分类和描述留给检视。
static func facts(inv,item:Dictionary) -> Array[String]:
	var rows:Array[String]=[]
	if item.kind in RECORDINGS:
		var from:=source(item.get("origin",""))
		if from!="": rows.append(from)
		return rows
	if inv.liquid(item)!="water":
		rows.append("品相 %d　%s"%[item.q,preload("res://raid/find_grade.gd").name_of(item)])
	var state:=state_text(item,false)
	if state!="": rows.append(state)
	return rows

static func prices(inv,item:Dictionary) -> Array[String]:
	var rows:Array[String]=[]
	if item.kind in RECORDINGS: return rows
	var known:bool=inv.liquid(item)!="water" or item.get("proof",0)>0
	if known and inv.fresh_factor(item)>0:
		var unit:="基础单价 " if Inventory.STACKS.has(item.kind) else "基价 "
		rows.append(unit+price(inv.base_value(item)))
	var cost:int=inv.purchase_price(item.id)
	if cost>=0: rows.append("购入 "+preload("res://ui/theme.gd").money(cost))
	elif item.has("material") and item.has("cost"): rows.append("材料成本 "+preload("res://ui/theme.gd").money(item.cost))
	return rows

static func price(amount:float) -> String:
	if is_equal_approx(amount,roundf(amount)): return preload("res://ui/theme.gd").money(roundi(amount))
	return "%.2f G"%amount

static func order_notes(s,item:Dictionary) -> Array[String]:
	var ids:Array=item.get("order_tags",[]).duplicate()
	var legacy:String=item.get("order","")
	if legacy!="" and not ids.has(legacy): ids.append(legacy)
	var result:Array[String]=[]
	# 先接过原件，才写下老雷实际答应的事。
	if item.kind=="archive_reel" and item.id==s.water_book.reel and s.water_book.filing=="full":
		result.append("我给馆里签了收条。")
	if item.kind=="lullaby" and item.id==s.pickup.tape_id and s.pickup.tape=="stored" and s.pickup.mother_on:
		result.append("留给素秋的闺女")
	for id in ids:
		var order:Dictionary=s.market.orders.get(id,{})
		if order: result.append("%s交给%s"%[Relative.when(order.due,s.day.day),order.name])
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
				var tail:=1 if c in "，。！？：、）》」”" and row.length()>1 else 0
				lines.append(row.left(row.length()-tail))
				row=row.right(tail)
			row+=c
	if row!="": lines.append(row)
	return lines

static func properties(info: Dictionary,item: Dictionary) -> String:
	if item.kind in RECORDINGS: return weight(Inventory.mass(info.grams,item))
	var q: int=item.q
	var grade: String="珍藏" if q>=95 else ("上乘" if q>=80 else ("优良" if q>=60 else ("良好" if q>=40 else "普通")))
	var text:="%s　%s %d 分"%[weight(Inventory.mass(info.grams,item)),grade,q]
	if item.has("ml"): text=weight(Inventory.mass(info.grams,item))+"　"+state_text(item)
	elif state_text(item)!="": text+="　"+state_text(item)
	var price:=Inventory.acquired_price(item)
	if price>=0: text+="　购入价 %d G"%price
	return text

static func state_text(item:Dictionary,full:=true) -> String:
	var fields:=[]
	if item.has("ml"):
		fields.append("%d mL"%item.ml if not full and item.ml==item.capacity else "%d / %d mL"%[item.ml,item.capacity])
		if item.liquid=="water": fields.append(Consumables.proof(item))
	if item.kind=="test_cell": fields.append("电量 %d / 10"%item.charge)
	if Consumables.TESTERS.has(item.kind):
		fields.append("电量 %d / 10"%item.battery.charge if item.has("battery") else "未装电池")
	var age:=Consumables.freshness(item)
	if age!="" and (full or age!="长期保存"): fields.append(age)
	return "　".join(fields)

static func detail(info:Dictionary,item:Dictionary) -> String:
	match Indigo.study(item):
		Indigo.ROLL: return "沿着这排浪花裁，正好留出一条衣摆。"
		Indigo.COAT: return "棉绳一拉，领口就收紧了。布边的浪花留在了下摆。"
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
