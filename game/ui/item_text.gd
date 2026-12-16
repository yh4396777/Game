extends RefCounted
const Inventory=preload("res://pack/inventory.gd")

static func properties(info: Dictionary,item: Dictionary) -> String:
	var q: int=item.q
	var grade: String="珍藏" if q>=95 else ("上乘" if q>=80 else ("优良" if q>=60 else ("良好" if q>=40 else "普通")))
	var grams:=preload("res://pack/inventory.gd").mass(info.grams,item)
	var mass:="%.2f kg"%(grams/1000.) if grams%10==0 else "%d 克"%grams
	var text:="%s　　%s · %d 分"%[mass,grade,q]
	var price:=Inventory.acquired_price(item)
	if price>=0: text+="　购入价 %d G"%price
	return text
