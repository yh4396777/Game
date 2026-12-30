extends RefCounted
## 机架、原地散件、格内实物、台面取同一个轮廓。裁口留出边缘半透明的毛边。
const SHEET:=preload("res://art/loose_parts.png")
const CUTS:={
	"cloth":Rect2(33,80,329,213),"lens":Rect2(468,77,222,227),
	"cord@hawser":Rect2(773,68,367,231),"wood":Rect2(1167,91,354,201),
	"metal":Rect2(31,411,313,225),"cloth@green":Rect2(407,385,341,275),
	"spring":Rect2(870,373,179,269),"filter":Rect2(1183,371,329,277),
	"soap":Rect2(31,745,323,218),"cord":Rect2(388,748,371,217),
	"wire":Rect2(796,730,335,230),"cell":Rect2(1262,685,169,308)
}

static func key(kind:String,source:String)->String:
	if kind=="cord" and source=="trail_box_berth": return "cord@hawser"
	if kind=="cloth" and source=="trail_box_ridge": return "cloth@green"
	return kind

static func piece(it:Dictionary)->String:
	var from:String=it.get("landed_from",it.get("home",""))
	if from=="": from=it.get("loc","")
	return key(it.kind,from)

static func draw(c:CanvasItem,part:String,area:Rect2,tone:=Color.WHITE,mirror:=false,quarter:=0,on_shelf:=false) -> void:
	if not CUTS.has(part) or not area.has_area(): return
	var source:Rect2=CUTS[part]
	var extent:=source.size
	var tilt:=0.
	# 放入长槽时沿木纹摆平，保留锯口的宽度，旋转与镜像都绕物件中心。
	if part=="wood" and area.size.x>area.size.y*2.35:
		tilt=.373
		extent=Vector2(366,114)
	var scale:=minf(area.size.x/extent.x,area.size.y/extent.y)
	var center:=area.get_center()
	if on_shelf: center.y=area.end.y-extent.y*scale*.47
	c.draw_set_transform(center,quarter*PI*.5+(-tilt if mirror else tilt),Vector2(-1 if mirror else 1,1)*scale)
	c.draw_texture_rect_region(SHEET,Rect2(-source.size*.5,source.size),source,tone)
	c.draw_set_transform(Vector2.ZERO)
