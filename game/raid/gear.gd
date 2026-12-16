extends RefCounted
## 星潮沿用第一次捡到的编号。装饰随成品交易，拆下则用原编号归还。
const Inventory = preload("res://pack/inventory.gd")
const MODES := ["base","legacy","night"]
const TYPES := {"base":"star_tide","legacy":"star_legacy","night":"star_night"}
const TITLES := {"base":"原样","legacy":"旧港纪念","night":"夜航"}
const PART := {"base":"","legacy":"wax","night":"cell"}
const COST := {"base":0,"legacy":8,"night":12}
const OFFER := "star-collection"
const REWARD := 162
var history := {}
var serial := ""

func dump() -> Dictionary:
	return {"history":history.duplicate(),"serial":serial}

func restore(data: Dictionary) -> bool:
	if not data.get("history",{}) is Dictionary or not data.get("serial","") is String: return false
	history.clear()
	for key in MODES:
		if data.get("history",{}).get(key,false)==true: history[key] = true
	serial = data.get("serial","")
	return true

func mode(item: Dictionary) -> String:
	var key = TYPES.find_key(item.get("kind",""))
	return "" if key==null else key

func current(s) -> Dictionary:
	for it in s.inv.owned():
		if it.kind in TYPES.values() and (serial=="" or serial==it.id): return it
	return {}

func remember(s) -> void:
	var it := current(s)
	if it.is_empty(): return
	serial = it.id
	history[mode(it)] = true

func in_bag(s) -> bool:
	var it := current(s)
	return s.day.day>=8 and it.get("loc")=="bag" and it.get("kind")==TYPES.night and it.get("order","")==""

func ratings(which: String) -> Array:
	# 这里仅是纪念品收藏图鉴的拟声评分，原件品质由库存独立记录。
	match which:
		"legacy": return [83,57,92,74]
		"night": return [74,91,66,82]
	return [68,64,75,62]

func preview(s, target: String) -> Dictionary:
	var it := current(s)
	var p := {"item":it,"target":target,"error":"","cost":0,"free":s.inv.capacity("bag")-s.inv.occupied("bag").size(),
		"after":{},"balance":s.day.cash,"part":"","trade":target=="legacy"}
	if target not in MODES: p.error = "未选择样式"
	elif it.is_empty(): p.error = "已转手" if serial!="" else "第 8 日起　南堤 · 旧磅房"
	elif s.day.day<8: p.error = "尚未开放"
	elif s.away() or s.day.shop=="open" or s.day.hour>=18: p.error = "白天歇业时定制"
	elif it.get("order","")!="": p.error = "已预留给藏家"
	elif mode(it)==target: p.error = "已装配"
	if p.error!="": return p
	p.cost = COST[target]
	p.balance -= p.cost
	if p.balance<0:
		p.error = "还差 %d G" % -p.balance
		return p
	var plan := Inventory.new()
	if not plan.restore(s.inv.dump()):
		p.error = "库存待核对"
		return p
	var result: Dictionary = plan.items[it.id]
	var previous: Dictionary = result.get("inlay",{})
	result.erase("inlay")
	var needs: String = PART[target]
	if needs!="":
		var materials: Array = s.market.options(s,needs)
		if materials.is_empty():
			p.error = "缺"+s.inv.info(needs).name
			return p
		var piece: Dictionary = materials.front()
		result.inlay = piece.duplicate()
		p.part = piece.id
		plan.remove(piece.id)
	result.kind = TYPES[target]
	if plan.placement_error(it.id,it.loc,it.x,it.y,it.rot)!="" and plan.move(it.id,it.loc)!="":
		p.error = "缺少连通空格"
		return p
	if plan.weight()>plan.LIMIT:
		p.error = "超出背包载重"
		return p
	if not previous.is_empty():
		if previous.get("kind")!=PART[mode(it)] or not previous.has_all(["home","loc","id","q","rot"]) or not plan.reclaim(previous):
			p.error = "没有空间放回原饰件"
			return p
	p.free = plan.capacity("bag")-plan.occupied("bag").size()
	p.after = plan.dump()
	return p

func commit(s, target: String) -> String:
	if target=="order":
		if s.away() or s.day.day<8 or s.day.hour>=18 or s.day.shop=="open" or s.day.pressure>=4: return "暂时无法接单"
		if current(s).is_empty() or s.market.flags.has(OFFER): return "委托已失效"
		if s.market.orders.size()>=3: return "交货箱已满"
		s.market.orders[OFFER] = {"id":OFFER,"kind":TYPES.legacy,"name":"旧港藏家","qty":1,"min_q":1,
			"due":s.day.day+2,"total":REWARD,"deposit":0}
		s.market.flags[OFFER] = true
		remember(s)
		s.day.record("旧港藏家预订一枚星潮 · 旧港纪念。")
		return ""
	var plan := preview(s,target)
	if plan.error!="": return plan.error
	if not s.inv.restore(plan.after): return "无法确认库存"
	s.day.post(-int(plan.cost),"定制","星潮 · "+str(TITLES[target]))
	remember(s)
	var line := "星潮 %s　·　%s" % [serial,TITLES[target]]
	if plan.cost>0: line += "　−%d G" % plan.cost
	s.day.record(line)
	return ""
