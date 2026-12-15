extends RefCounted

const COSTS := {
	"store": {"wood": 2, "screw": 2, "metal": 1},
	"sign": {"wood": 2, "screw": 2},
	"waterworks": {"wood": 2, "screw": 2, "metal": 1}
}
const NAMES := {"store": "首仓", "sign": "手绘招牌", "waterworks": "供水台"}


static func _check_time(d) -> String:
	if d.pressure >= 5:
		return "店主已经撤离。"
	if d.shop == "open" or d.raid == "away":
		return "营业或外出期间不能施工或开工。"
	if d.hour < 7 or d.hour >= 18:
		return "需要在 18:00 前完工，请明早再来。"
	return ""


static func build(d, inv, kind: String) -> String:
	var error := _check_time(d)
	if not error.is_empty():
		return error
	if not COSTS.has(kind):
		return "没有这种施工项目。"
	if (kind == "store" and inv.built) or (kind == "sign" and d.sign) or (
		kind == "waterworks" and d.waterworks
	):
		return "%s已建好。" % NAMES[kind]
	error = consume_parts(inv, COSTS[kind])
	if error != "":
		return error
	match kind:
		"store": inv.built = true
		"sign": d.sign = true
		"waterworks": d.waterworks = true
	d.record("完工 · %s" % NAMES[kind])
	d.advance_hour()
	return ""


static func consume_parts(inv, cost: Dictionary) -> String:
	# Collect all required instances before consuming any of them.
	var parts: Array = []
	var remaining: Dictionary = cost.duplicate()
	var owned: Array = inv.owned()
	owned.sort_custom(func(a, b): return a.q < b.q)
	for item in owned:
		if remaining.get(item.kind, 0) > 0 and item.get("order", "") == "":
			parts.append(item.id)
			remaining[item.kind] -= 1
	for material in remaining:
		if remaining[material] > 0:
			return "还缺%s × %d。" % [inv.info(material).name, remaining[material]]
	for id in parts:
		inv.remove(id)
	return ""


static func produce(d, inv, id: String) -> String:
	var error := _check_time(d)
	if not error.is_empty():
		return error
	if not d.waterworks:
		return "请先搭建供水台。"
	if d.made:
		return "供水台今天已经开过工了。"
	var raw: Dictionary = inv.items.get(id, {})
	if raw.get("kind") != "raw" or not inv.owned().has(raw):
		return "请选择一份自己的原水。"
	if raw.get("order", "") != "":
		return "这份原水已为订单预留。"
	# Reuse the input's footprint even when every container is full.
	var before: Dictionary = inv.dump()
	inv.remove(id)
	var result: String = inv.add("water", raw.loc, raw.q, "供水台 · 原水 " + id)
	if result.is_empty():
		inv.restore(before)
		return "原容器放不下成品，原水已保留。"
	inv.items[result].cost = int(raw.get("cost", 0))
	d.made = true
	d.record("供水台 · 饮用水 %d 分" % raw.q)
	d.advance_hour()
	return ""
