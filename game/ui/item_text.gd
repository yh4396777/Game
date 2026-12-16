extends RefCounted
const Grid=preload("res://pack/grid.gd")

static func properties(info: Dictionary,item: Dictionary) -> String:
	var size:=Grid.bounds(info.shape,item.get("rot",0))
	var q: int=item.q
	var grade: String="珍藏" if q>=95 else ("上乘" if q>=80 else ("优良" if q>=60 else ("良好" if q>=40 else "普通")))
	var grams:=preload("res://pack/inventory.gd").mass(info.grams,item)
	var mass:="%.2f kg"%(grams/1000.) if grams%10==0 else "%d 克"%grams
	var cells:=Grid.cells(info.shape).size()
	var footprint:="%d × %d"%[size.x,size.y] if cells==size.x*size.y else "占 %d 格"%cells
	return "%s　　%s　　%s · %d 分"%[mass,footprint,grade,q]
