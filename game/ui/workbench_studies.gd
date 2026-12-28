extends RefCounted
## 同一幅铅炭习作。各个部件独立取样，缩放时不改变物件比例。
const SHEET=preload("res://art/workbench_studies.png")
const CROPS:={
	"gloves":Rect2(12,22,296,298),"spare_filter":Rect2(343,29,271,281),
	"patch":Rect2(624,32,302,278),"cord":Rect2(932,29,312,288),
	"wire":Rect2(38,344,259,288),"lens":Rect2(329,348,289,284),
	"cell":Rect2(677,324,160,306),"kit":Rect2(894,347,355,276),
	"filter":Rect2(65,638,153,260),"star_tide":Rect2(271,648,322,235),
	"star_legacy":Rect2(593,649,324,230),"star_night":Rect2(917,647,331,235),
	"heart":Rect2(24,909,246,335),"boots":Rect2(279,923,324,301),
	"lungs":Rect2(606,904,315,330),"wax":Rect2(926,922,323,295)
}

static func draw(c:CanvasItem,kind:String,area:Rect2,tone:=Color.WHITE) -> void:
	var crop:Rect2=CROPS[kind]
	var size:=crop.size*minf(area.size.x/crop.size.x,area.size.y/crop.size.y)
	c.draw_texture_rect_region(SHEET,Rect2(area.get_center()-size*.5,size),crop,tone)
