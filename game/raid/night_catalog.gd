extends RefCounted
## 仅在脚本加载时解析一次。静态表不保存本局的开门、搜刮、委托或补货状态。
const Content = preload("res://core/content.gd")
const Schema = preload("res://raid/night_schema.gd")
static var INDEX := _load_index()

static func _load_index() -> Dictionary:
	var source := Content.table("night")
	var error := Schema.validate(source, Content.table("items"))
	if error != "":
		push_error("night.json · " + error)
		return compile_index({"places":{}, "links":[], "bins":{}})
	return compile_index(source)

# Godot 的 JSON 数字是 float。校验通过后再转整数，避免截断错误的层号和权重。
static func _integers(value: Variant) -> Variant:
	if value is float: return int(value)
	if value is Dictionary:
		for k in value: value[k] = _integers(value[k])
	elif value is Array:
		for i in value.size(): value[i] = _integers(value[i])
	return value

## 保留现有读者的索引及遍历顺序。权重项、房间和道路的次序会影响种子回放。
static func compile_index(source: Dictionary) -> Dictionary:
	var data: Dictionary = _integers(source.duplicate(true))
	var idx := {
		"routes":data.places, "districts":{}, "street":{}, "back":{}, "bridges":{},
		"front":{}, "names":{}, "sites":{}, "contracts":{}, "outputs":{},
		"links":data.links, "bins":data.bins, "passages":[], "crossings":{}, "areas":{}, "rooms":{}, "bench":{},
		"pools":{}, "parts":{}, "supplies":{}, "local":{}, "fixed":{}, "chance":{}
	}
	for area in data.places:
		var place: Dictionary = data.places[area]
		place.risk_id = place.risk
		place.risk = Schema.RISK_LABELS[place.risk_id]
		idx.districts[area] = place.district
		if place.has("back_x"): idx.back[area] = place.back_x
		if place.has("street_x"):
			idx.street[area] = place.street_x
			idx.bridges[area] = place.bridge_x
		if place.has("gate"):
			idx.front[area] = place.gate
			idx.names[area] = place.gate_name
		if place.has("site"):
			var site: Dictionary = place.site
			site.lamp = Color(site.lamp)
			idx.sites[area] = site
			if site.action == "contract": idx.contracts[area] = site.contract
			if site.action == "produce": idx.outputs[site.room] = site.product
	for edge in data.links:
		idx.crossings[edge.a + "/" + edge.b] = edge.name
		idx.passages.append([edge.a, edge.b, edge.a_gate, edge.b_gate, edge.get("latch","")])
	for room in data.bins:
		var bin: Dictionary = data.bins[room]
		var area: String = bin.area
		idx.areas[room] = area
		if bin.has("name"): idx.rooms[room] = bin.name
		if bin.has("bench"): idx.bench[area] = [room, bin.bench]
		if bin.has("stock"):
			idx.pools.get_or_add(area, {})[room] = [bin.stock, bin.draws, bin.weights]
		if bin.has("parts"): idx.parts.get_or_add(area, {})[room] = bin.parts
		if bin.has("supply"): idx.supplies.get_or_add(area, []).append([room] + bin.supply)
		for field in ["local","fixed","chance"]:
			if bin.has(field): idx[field][room] = bin[field]
	Content.freeze(idx)
	return idx
