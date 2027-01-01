extends RefCounted
## 只用于取图。同一匹布在绞盘、包里、收货后都保留其来处，裁成普通雨衣时不再带印。
const Landed=preload("res://shop/landed_goods.gd")
const SHEET=preload("res://art/indigo_oilskin.png")
const ROLL:="oilskin@printed"
const COAT:="raincoat@printed"
const CUTS:={ROLL:Rect2(31,323,688,437),COAT:Rect2(808,15,690,996)}

static func study(item:Dictionary)->String:
	if item.get("kind")=="oilskin" and item.get("origin")==Landed.PRINT_SOURCE:
		if Landed.special_oilskin(item) or item.get("home")==Landed.PRINT_BIN or item.get("loc")==Landed.PRINT_BIN:
			return ROLL
	if item.get("kind")=="raincoat" and item.get("printed",false)==true:
		return COAT
	return ""

static func draw(c:CanvasItem,key:String,area:Rect2,tone:=Color.WHITE,mirror:=false,quarter:=0,on_shelf:=false)->void:
	if not area.has_area() or not CUTS.has(key): return
	var src:Rect2=CUTS[key]
	var size:=src.size*minf(area.size.x/src.size.x,area.size.y/src.size.y)
	var center:=area.get_center()
	if on_shelf: center.y=area.end.y-size.y*.49
	c.draw_set_transform(center,quarter*PI*.5,Vector2(-1 if mirror else 1,1))
	c.draw_texture_rect_region(SHEET,Rect2(-size*.5,size),src,tone)
	c.draw_set_transform(Vector2.ZERO)
