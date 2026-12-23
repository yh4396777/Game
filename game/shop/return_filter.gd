extends RefCounted
## 出门预览和正式装入都核对同一件实物。订单、自留、手持的滤芯不候选。
const Craft=preload("res://shop/handcraft.gd")
const KIND:="spare_filter"
const EXTRA_SECONDS:=Craft.FILTER_SECONDS

static func available(s)->String:
	return Craft.spare(s,KIND).get("id","")

static func spend(s,id:String)->bool:
	if id=="" or available(s)!=id: return false
	s.inv.remove(id)
	return true
