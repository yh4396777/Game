extends RefCounted
const Grid=preload("res://pack/grid.gd")

static func properties(info: Dictionary,item: Dictionary) -> String:
	var size:=Grid.bounds(info.shape,item.get("rot",0))
	var q: int=item.q
	var grade: String="珍藏" if q>=95 else ("上乘" if q>=80 else ("优良" if q>=60 else ("良好" if q>=40 else "普通")))
	var grams:=preload("res://pack/inventory.gd").mass(info.grams,item)
	return "%.2f kg　　%d × %d　　%s · %d 分"%[grams/1000.,size.x,size.y,grade,q]
