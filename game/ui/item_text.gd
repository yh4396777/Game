extends RefCounted
const Inventory=preload("res://pack/inventory.gd")
const Device=preload("res://shop/device.gd")
const StockText=preload("res://core/stock_text.gd")

static func source(origin:String) -> String:
	return StockText.source(origin)

static func weight(grams:int) -> String:
	return "%.2f kg"%(grams/1000.) if grams%10==0 else "%d 克"%grams

static func properties(info: Dictionary,item: Dictionary) -> String:
	var q: int=item.q
	var grade: String="珍藏" if q>=95 else ("上乘" if q>=80 else ("优良" if q>=60 else ("良好" if q>=40 else "普通")))
	var text:="%s　%s %d 分"%[weight(Inventory.mass(info.grams,item)),grade,q]
	var price:=Inventory.acquired_price(item)
	if price>=0: text+="　购入价 %d G"%price
	return text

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
