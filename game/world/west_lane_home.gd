extends Node2D
## 同一扇门的两种景别。挂在后墙上的旧物不占货格，不注册交互。
const RELICS:=preload("res://art/west_lane/relics.png")
const FAMILY:=preload("res://art/west_lane/family.png")
const APRON:=Rect2(164,11,274,616)
const SCALE:=Rect2(640,60,586,523)
const RACK:=Rect2(20,663,572,582)
const ROUTES:=Rect2(626,663,621,564)
const LINEN:=Color(1.01,1.24,1.19)
const PHOTO:=Vector2(262,390)
const STOOL:=[
	[Vector2(660,420),Vector2(679,418),Vector2(707,419),Vector2(712,420),
	Vector2(712,429),Vector2(660,429)],
	[Vector2(676,429),Vector2(694,429),Vector2(705,438),Vector2(712,467),
	Vector2(707,467),Vector2(702,440),Vector2(695,433),Vector2(690,433),
	Vector2(691,467),Vector2(681,467),Vector2(682,432),Vector2(675,435),
	Vector2(669,440),Vector2(665,467),Vector2(659,467),Vector2(666,438)],
	[Vector2(664,457),Vector2(707,457),Vector2(707,460),Vector2(664,460)]]
var bare:=false
var tint:=Color.WHITE

func _ready() -> void:
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	upstairs(self,tint*Color("c6c8c3"))
	downstairs(self,tint,bare)

static func _hang(c:CanvasItem,src:Rect2,at:Vector2,w:float,light:Color) -> void:
	var r:=Rect2(at,src.size*(w/src.size.x))
	c.draw_texture_rect_region(RELICS,Rect2(at+Vector2(1.3,1.3),r.size),src,Color("080a0b99"))
	c.draw_texture_rect_region(RELICS,r,src,light)

static func upstairs(c:CanvasItem,light:Color) -> void:
	# 片头的照片钉在床边。按折角取轮廓，照片外的硬币和桌板留在镜头里。
	const EDGE:=[Vector2(145,76),Vector2(157,64),Vector2(929,4),
		Vector2(1151,3),Vector2(1236,488),Vector2(1224,502),Vector2(516,556),
		Vector2(199,556),Vector2(180,530)]
	var uv:=PackedVector2Array()
	var frame:=PackedVector2Array()
	for corner:Vector2 in EDGE:
		uv.append(corner/FAMILY.get_size())
		frame.append((corner-EDGE[0])*.055)
	var at:=PHOTO-Vector2(30,11)
	c.draw_set_transform(at+Vector2.ONE,.042)
	c.draw_colored_polygon(frame,Color("060909ae"))
	c.draw_set_transform(at,.042)
	c.draw_polygon(frame,PackedColorArray([light*Color("ffe4cf")]),uv,FAMILY)
	c.draw_set_transform(Vector2.ZERO)
	# 床脚的矮凳从工台那只取样。凳脚踩在楼板上，座沿对齐起身前的髋部。
	for part in STOOL:
		var pos:Vector2=Vector2(372,438.5)+(part[0]-STOOL[0][0])*.57
		preload("res://world/district_decor.gd")._cutout(c,preload("res://art/facade.png"),
			pos,.57,PackedVector2Array(part),light)
	# 旧枪套已空。修过的膝托留在包旁，路线单压在修理台后。
	_hang(c,RACK,Vector2(458,346),51.,light)
	_hang(c,ROUTES,Vector2(638,337),73.,light*Color("dcc8ab"))

static func downstairs(c:CanvasItem,light:Color,unfinished:bool) -> void:
	# 装台前后不挪钩子。装好台面，秤盘和布面才吃到灯下的反光。
	var bounce:=light*(Color("948e87") if unfinished else Color("ded1b8"))
	_hang(c,SCALE,Vector2(591,501),48.,bounce)
	_hang(c,APRON,Vector2(688,491),25.,bounce*LINEN)

static func behind_counter(shop) -> void:
	# 交易近景里两件旧物仍在柜台后，避开货架各格、电话和订单板。
	for row in [[APRON,Rect2(1214,238,72,162),LINEN],[SCALE,Rect2(1090,166,104,93),Color.WHITE]]:
		var area:Rect2=row[1]
		var shadow:=Rect2(area.position+Vector2(4,4),area.size)
		shop._plane(RELICS,shadow,13.96,4,row[0]).modulate=Color("080a0bad")
		var figure:Sprite3D=shop._plane(RELICS,area,13.89,4,row[0])
		figure.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		figure.modulate=Color("d2c5ac")*row[2]
