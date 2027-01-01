extends RefCounted
## 成交日只在柜台收款时增加。看过报价、送客、休息和同一天的第二笔买卖都不算。
const Device=preload("res://shop/device.gd")

static func sale_days(s) -> int:
	return int(s.flow.flags.get("sale_days",0))

static func sold(s) -> void:
	var flags:Dictionary=s.flow.flags
	if flags.get("last_sale",0)==s.day.day: return
	flags.sale_days=sale_days(s)+1
	flags.last_sale=s.day.day

static func installed(s,plans:Array) -> bool:
	return s.facilities.units.values().any(func(u):return u.level>=0 and not u.has("eta") and u.plan in plans)

static func _knows_street(flow) -> bool:
	return flow.flags.get("street_R",false) or flow.flags.get("street_L",false) or flow.flags.get("street_T",false)

static func repair_item(s,item:Dictionary)->bool:
	if item.kind not in Device.MODELS and item.kind!="port_tone": return false
	if item.home!="" or not s.inv.is_owned_location(item.loc): return false
	return item.get("order","")=="" and s.trade.held_for(item.id)==""

static func allows(s,key:String) -> bool:
	var f=s.flow
	if not f.modern: return true
	if f.stage!="trading": return false
	var days:=sale_days(s)
	var established:bool=f.rank>=2
	match key:
		"upgrade": return established or days>0 or s.local_trade.progress or allows(s,"management") or _knows_street(f)
		"coast": return established or days>0 or not s.local_trade.progress.is_empty() or s.coast.trips>0 or _knows_street(f)
		"phone": return s.pickup.news_on>0 or preload("res://shop/terminal.gd").took_delivery(s) or f.flags.has("port") or s.trade.clues.has("number") or (f.flags.has("reply") and f.flags.get("asked_port",false))
		"facilities": return established or days>=2 or s.facilities.known or s.facilities.units
		"neighbours":
			return established or days>=2 or s.foley.accepted or s.parcel.accepted or s.display.accepted or s.neighbours.casebook.active
		"management": return allows(s,"facilities") or s.neighbours.has_invitation(s) or allows(s,"workshop")
		"workshop":
			if s.skills.saw_lock: return true
			if preload("res://shop/landed_goods.gd").stock(s): return true
			if established or s.bench.rack or s.bench.antique.goods or s.bench.box or s.bench.sold or s.neighbours.theatre.uid!="": return true
			if preload("res://shop/handcraft.gd").known(s): return true
			return s.inv.items.values().any(func(item):return repair_item(s,item))
		"records": return established or s.records.found or s.records.flags or s.records.collection or s.inv.count_kind("turntable")>0
		"orders": return established or days>=3 and not s.market.partners.is_empty()
		"clinic": return allows(s,"orders") and (installed(s,["distiller","purifier"]) or s.inv.count_kind("distilled")>0)
		"regulars": return established or days>=2
		"bar": return f.rank>=3 or allows(s,"regulars") and (installed(s,["vat"]) or s.inv.count_kind("wine")>0 or s.market.best.has("wine"))
	return false
