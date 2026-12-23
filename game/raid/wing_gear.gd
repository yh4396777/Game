extends RefCounted
## 六处楼内的固定实物。只在箱子第一次生成时清点，日常补货不再投放装备。
const Receptacles = preload("res://raid/receptacles.gd")
const CONTENTS := {
	"villa_store":[{"kind":"gloves","q":54,"uses_left":10}],
	"dorm_store":[{"kind":"boots","q":48,"uses_left":22}],
	"mill_store":[{"kind":"fire_axe","q":65,"uses_left":18}],
	"mill_secret":[{"kind":"flashlight","q":62}],
	"sewer_store":[{"kind":"raincoat","q":32,"uses_left":9}],
	"salon_secret":[{"kind":"slug_pistol","q":78,"uses_left":29},{"kind":"pellet","q":70}],
	"tower_store":[{"kind":"cap","q":57,"uses_left":8}],
	"tower_secret":[{"kind":"compass","q":75}]
}

static func seed(s, row:Dictionary, bin_id:String) -> void:
	if not CONTENTS.has(row.id) or row.bin!=bin_id or s.harbor.trail.stamps.has(bin_id): return
	var origin:String=row.name+" · "+Receptacles.label(bin_id)
	for item in CONTENTS[row.id]:
		var uid:String=s.inv.add(item.kind,bin_id,item.q,origin)
		if uid!="" and item.has("uses_left"): s.inv.items[uid].uses_left=item.uses_left
