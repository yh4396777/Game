extends RefCounted
## 与 Session 解耦，以便在进入游戏前检查一批改动。返回第一处错误的定位信息。
const RISK_LABELS := {"low":"低危", "medium":"中危", "high":"高危"}
const LineBells = preload("res://raid/line_bells.gd")
# v0.19 存档用这些 ID 定位玩家、原物和已开门闩。新内容可以追加，移除已存标识时同步提升版本。
const SAVED_PLACES := ["street","pier","apartment","ferry","depot","factory","office","subway","scrapyard","fringe","club"]
const SAVED_BINS := ["tools","fridge","tank","closet","locker","relief","trunk","shore","cold","office","galley",
	"unload","sealed","manifest","shipment","lathe","counterfeit","barter","circuit","relay","vault","pantry"]
const SAVED_LATCHES := ["washline","rail","pipes","scrap","relay"]

static func _whole(v: Variant, low: int, high := 2147483647) -> bool:
	return (v is float or v is int) and v >= low and v <= high and int(v) == v

static func _text(v: Variant) -> bool:
	return v is String and not v.strip_edges().is_empty()

static func _id(v: Variant) -> bool:
	return _text(v) and v.is_valid_ascii_identifier()

static func _point(v: Variant, event := false, pier_exit := false) -> bool:
	return v is Array and v.size() == (3 if event else 2) and _whole(v[0], 0 if pier_exit else 1, 1599) \
		and _whole(v[1], 0, 3) and (not event or _text(v[2]))

static func _site(site: Variant, area: String, bins: Dictionary, items: Dictionary) -> String:
	if not site is Dictionary: return "须为对象"
	var room: Variant = site.get("room")
	if not _id(room) or not bins.has(room) or bins[room].area != area or not _text(bins[room].get("name")):
		return "room 须指向本区有名称的箱子"
	if not _point(site.get("stock")) or not _point(site.get("event"), true): return "检查 stock 和 event 脚点"
	if site.stock[1] != 1: return "当前柜体和灯光在 1F，stock 楼层须为 1"
	if not _text(site.get("lamp")) or not Color.html_is_valid(site.lamp): return "lamp 须为十六进制颜色"
	match site.get("action"):
		"produce":
			if not items.has(site.get("product")) or not _text(site.get("origin")): return "检查 product 和 origin"
		"contract":
			var job: Variant = site.get("contract")
			if not job is Dictionary or not items.has(job.get("kind")) or not _text(job.get("name")) or not _text(site.get("quote")):
				return "检查 contract 商品、委托人和 quote"
			if not _whole(job.get("min_q"), 1, 100) or not _whole(job.get("qty"), 1) or not _whole(job.get("total"), 1):
				return "检查 contract 品质、数量和总价"
		"relay":
			if area != "fringe": return "中继剧情只在北岸触发"
		"purchase":
			if area != "subway": return "藏品交易只在废线夜市触发"
		_: return "未知 action"
	return ""

static func _bin(bin: Variant, places: Dictionary, items: Dictionary, benches: Dictionary) -> String:
	if not bin is Dictionary or not places.has(bin.get("area")): return "area 未定义"
	if bin.has("bench"):
		if not items.has(bin.bench) or benches.has(bin.area): return "bench 货品未知或同区重复"
		benches[bin.area] = true
	for field in ["stock","parts","supply","local","fixed","chance"]:
		if not bin.has(field): continue
		if not bin[field] is Array or bin[field].is_empty(): return field + " 须为非空列表"
		for kind in bin[field]:
			if not items.has(kind): return field + " 未知商品 " + str(kind)
	if bin.has("stock") or bin.has("draws") or bin.has("weights"):
		if not _text(bin.get("name")) or not bin.has("stock") or not _whole(bin.get("draws"), 0, 24):
			return "检查 name、stock 和 draws"
		if not bin.get("weights") is Dictionary or bin.weights.is_empty(): return "weights 须为非空字典"
		var total := 0
		for kind in bin.weights:
			if not items.has(kind) or not _whole(bin.weights[kind], 1): return "检查 weights." + str(kind)
			total += int(bin.weights[kind])
			if total > 2147483647: return "weights 总和超出随机抽取范围"
	return ""

static func _links(links: Array, places: Dictionary) -> String:
	var pairs := {}
	var latches := {}
	var reached := {}
	for area in places:
		if places[area].has("gate") and area != "subway": reached[area] = true
	for i in links.size():
		var edge: Variant = links[i]
		var path := "links[%d] " % i
		if not edge is Dictionary or not _text(edge.get("name")): return path + "缺少通道名"
		for side in ["a","b"]:
			if not places.has(edge.get(side)) or not places[edge[side]].has("street_x"): return path + side + " 地点未知"
			if not _point(edge.get(side + "_gate")): return path + side + "_gate 脚点无效"
		if edge.a == edge.b or pairs.has([edge.a,edge.b]): return path + "重复通道或自环"
		pairs[[edge.a,edge.b]] = true
		pairs[[edge.b,edge.a]] = true
		if edge.has("latch"):
			if not _id(edge.latch) or latches.has(edge.latch): return path + "门闩 ID 为空或重复"
			latches[edge.latch] = true
	for key in SAVED_LATCHES:
		if not latches.has(key): return "links 缺少必要门闩 " + key
	# 未开闩时只允许 a → b。船和管井均可能关闭，不能作为唯一通路。
	for step in places.size():
		var before := reached.size()
		for edge in links:
			if reached.has(edge.a): reached[edge.b] = true
			if reached.has(edge.b) and not edge.has("latch"): reached[edge.a] = true
		if reached.size() == before: break
	for area in places:
		if places[area].has("street_x") and not reached.has(area): return "links 无法步行抵达 " + area
	return ""

static func validate(data: Dictionary, items: Dictionary) -> String:
	if not data.get("places") is Dictionary or not data.get("bins") is Dictionary or not data.get("links") is Array:
		return "缺少 places、bins 或 links"
	for area in SAVED_PLACES:
		if not data.places.has(area): return "places 缺少必要地点 " + area
	for room in SAVED_BINS:
		if not data.bins.has(room): return "bins 缺少必要箱子 " + room
	var benches := {}
	for room in data.bins:
		if not _id(room) or room.begins_with("ground_") or room.begins_with("unit_") or room in ["bag","worn","store","kitchen","shelf","opening_box","freight"]:
			return "箱子 ID 无效或被库存占用 " + str(room)
		var error := _bin(data.bins[room], data.places, items, benches)
		if error != "": return "bins.%s %s" % [room,error]
	for area in LineBells.SITES:
		var room: String = LineBells.SITES[area].room
		var bin: Dictionary = data.bins.get(room, {})
		if bin.get("area") != area or not bin.has("supply"):
			return "bins.%s 须属于 %s 并设置吊篮补货 supply" % [room, area]
	for area in data.places:
		var path := "places.%s " % area
		var p: Variant = data.places[area]
		if not _id(area) or area == "exit" or not p is Dictionary: return path + "地点无效"
		for key in ["name","district","door","hint"]:
			if not _text(p.get(key)): return path + "缺少 " + key
		# 计时字段由 SaveStore 校验，超过 480 会使本局无法恢复。
		if not _whole(p.get("time"), 1, 480) or not RISK_LABELS.has(p.get("risk")): return path + "检查 time 和 risk"
		if p.get("disruption","") not in ["","strike","shutdown"]: return path + "未知断供事件"
		if not _point(p.get("entry")) or not _point(p.get("exit"), false, area == "pier"):
			return path + "检查 entry 和 exit"
		if not p.get("levels") is Array: return path + "缺少 levels"
		for floor_id in p.levels:
			if not _whole(floor_id, 0, 3) or p.levels.count(floor_id) > 1: return path + "巡逻楼层越界或重复"
		if area != "street" and not _whole(p.get("back_x"), 1, 1599): return path + "检查 back_x"
		if area in ["street","pier"] and (p.has("street_x") or p.has("site") or p.has("gate")): return path + "特殊地点不能重复定义街门或事件"
		if area not in ["street","pier"] and (not _whole(p.get("street_x"), 1, 1599) or not _whole(p.get("bridge_x"), 1, 1599)):
			return path + "检查 street_x 和 bridge_x"
		if p.has("gate") and (not _point(p.gate) or not _text(p.get("gate_name"))): return path + "检查 gate 和 gate_name"
		if p.has("gate") and not _whole(p.gate[1], 1, 2): return path + "港湾街 gate 只通 1F 或 2F"
		if p.has("site"):
			var error := _site(p.site, area, data.bins, items)
			if error != "": return path + "site " + error
	return _links(data.links, data.places)
