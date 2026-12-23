extends RefCounted
## 交割前按实物检查。留货和唱片组合记在物件之外，也要随报价一起核对。
const Lines=preload("res://shop/order_lines.gd")

## 去掉整批后逐行检查新增缺口。标记只说明这件货原来放在哪里，
## 能否按约交货仍取决于品质、实物、鲜度和已验过的水量。
static func gaps(s,ids:Array)->PackedStringArray:
	var messages:=PackedStringArray()
	if ids.is_empty() or s.market.orders.is_empty(): return messages
	var removed:={}
	for id in ids:
		if s.inv.items.has(id): removed[id]=s.inv.items[id]
	if not removed: return messages
	var stock:Array=s.inv.owned()
	var before:=Lines.allocation(s.inv,s.market.orders,stock)
	var after:=Lines.allocation(s.inv,s.market.orders,stock,removed)
	for i in after.size():
		if after[i].left<=before[i].left: continue
		var line:Dictionary=after[i].line
		var order:Dictionary=s.market.orders[after[i].order]
		var kind:String="水" if line.kind=="water" else s.inv.info(line.kind).name
		messages.append("%s的%s还差 %d%s"%[order.get("name","订单"),kind,after[i].left,Lines.unit(line)])
	return messages

static func warning(s,item:Dictionary)->String:
	if item.is_empty(): return ""
	var text:=""
	var who:String=s.trade.held_for(item.id)
	var personal:bool=item.get("personal",false)
	var marked:bool=item.get("marked",false)
	if who!="": text="这件留给了%s，交出会取消留货"%who+("和自留。" if personal else ("和标记。" if marked else "。"))
	elif personal: text="交出会取消自留。"
	elif marked: text="交出会清掉标记。"
	if item.get("order","")!="" or item.get("order_tags",[]): text+="会清除订单标记。"
	var missing:=gaps(s,[item.id])
	if missing: text+="交出后，"+"，".join(missing)+"。"
	if item.has("device"): text+="随整机交出机内零件。"
	if item.kind in ["disc_night","disc_boat"] and item.kind.trim_prefix("disc_") in s.records.current:
		var spare:bool=s.inv.owned().any(func(other):
			return other.id!=item.id and other.kind==item.kind and other.home=="" and other.get("order","")=="")
		if not spare: text+="唱片离架，恢复基础拍点。"
	return text

static func tag(s,item:Dictionary)->String:
	if s.trade.held_for(item.id)!="": return "已留货"
	if item.get("order","")!="" or item.get("order_tags",[]): return "订单货"
	if item.get("personal",false): return "自留"
	if item.get("marked",false): return "已标记"
	if gaps(s,[item.id]): return "订单缺货"
	return "整机" if item.has("device") else "在播"

# Each consequence names the actual piece. The cargo on the chart is the key.
static func shipping(s,rows:Array)->PackedStringArray:
	var notices:=PackedStringArray()
	var departing:=[]
	for row in rows:
		var item:Dictionary=s.inv.items.get(row.uid,{})
		if not item or row.uid in departing: continue
		departing.append(row.uid)
		var changes:=PackedStringArray()
		var who:String=s.trade.held_for(row.uid)
		var personal:bool=item.get("personal",false)
		if who!="": changes.append("取消给"+who+"的留货"+("和自留" if personal else ""))
		elif personal: changes.append("取消自留")
		if item.get("marked",false) and not personal: changes.append("清除标记")
		if item.get("order","")!="" or item.get("order_tags",[]): changes.append("清除订单标记")
		if item.has("device"): changes.append("连同机内零件送出")
		if changes: notices.append(s.inv.info(item.kind).name+"　"+"，".join(changes))
	for shortage in gaps(s,departing): notices.append("发船后，"+shortage)
	return notices
