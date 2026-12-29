extends RefCounted
## 桶签直接取自片头，圈的位置固定在纸上。摊前的寻人纸和泵房的抄件都用旧运单纸。
const T=preload("res://ui/theme.gd")
const SHEET=preload("res://art/freight_slip.png")
const RED_THREAD=preload("res://art/west_lane/red_thread.png")
const INK=Color("302722")
const SEAL=Color("782f22")

static func circles(c:CanvasItem)->void:
	# 末笔被锅盖顶歪。
	for j in 7:
		var xy:=Vector2(814.+(j%2)*24.-1.6*(j/2),453.+(j%2)*2.+(j/2)*23.)
		var path:=PackedVector2Array()
		for n in 23:
			var a:=n*.29-.75
			var r:=7.2+sin(j+n*1.6)*.49
			var mark:=xy+Vector2(cos(a)*r,sin(a)*r*1.18)
			if j==6: mark.x+=smoothstep(16.,22.,float(n))*14.
			path.append(mark)
		c.draw_polyline(path,Color("372517",.82),1.75,true)

static func tag(c:CanvasItem,at:Vector2,lift:float)->void:
	var cut:=PackedVector2Array([Vector2(816,359),Vector2(829,364),Vector2(837,358),Vector2(842,368),Vector2(835,375),
		Vector2(834,408),Vector2(855,410),Vector2(863,420),Vector2(856,545),Vector2(789,541),Vector2(798,424),
		Vector2(808,411),Vector2(827,409),Vector2(823,377),Vector2(787,421),Vector2(782,450),Vector2(779,439),
		Vector2(783,417),Vector2(814,374)])
	var uv:=PackedVector2Array()
	for pt in cut: uv.append((pt+Vector2(0,526))/RED_THREAD.get_size())
	var rot:=-.11+.21*lift
	var zoom:=1.48
	var origin:=at-Vector2(823,468).rotated(rot)*zoom
	c.draw_set_transform(origin+Vector2(9,11),rot,Vector2.ONE*zoom)
	c.draw_colored_polygon(cut,Color("070809ab"))
	c.draw_set_transform(origin,rot,Vector2.ONE*zoom)
	c.draw_polygon(cut,PackedColorArray([Color.WHITE]),uv,RED_THREAD)
	circles(c)
	c.draw_set_transform(Vector2.ZERO)

static func _paper(c:CanvasItem,at:Vector2,rot:float,rect:Rect2)->void:
	c.draw_set_transform(at+Vector2(8,12),rot)
	c.draw_texture_rect(SHEET,rect,false,Color("06080ab0"))
	c.draw_set_transform(at,rot)
	c.draw_texture_rect(SHEET,rect,false,Color("e0e0d4"))

static func copy(c:CanvasItem,at:Vector2,lift:float)->void:
	_paper(c,at,-.09-.17*lift,Rect2(-120,-126,246,265))
	c.draw_string(T.FONT,Vector2(-96,-44),"HOUSEHOLD",HORIZONTAL_ALIGNMENT_CENTER,198,24,INK)
	c.draw_string(T.story(),Vector2(-96,6),"户",HORIZONTAL_ALIGNMENT_CENTER,198,33,INK)
	c.draw_line(Vector2(-95,25),Vector2(97,25),Color("4c483e87"),1.6,true)
	c.draw_set_transform(at+Vector2(2,75),-.19-.17*lift)
	c.draw_string(T.story(),Vector2(-96,10),"凭门牌领",HORIZONTAL_ALIGNMENT_CENTER,198,31,SEAL)
	c.draw_set_transform(Vector2.ZERO)

static func witness(c:CanvasItem,left:bool)->void:
	_paper(c,Vector2(1165 if left else 435,243),-.05,Rect2(-238,-181,476,357))
	var font:=T.story()
	var px:=T.px(23)
	c.draw_string(font,Vector2(-145,-105),"寻七号水车押车人",HORIZONTAL_ALIGNMENT_CENTER,346,px,SEAL)
	for j in 3:
		var line:String=["停火那晚，我们都在。","谁说过一声不要水？","劳你留个名，作个证。"][j]
		c.draw_string(font,Vector2(-186,-44+j*47),line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,INK)
	c.draw_string(font,Vector2(-175,132),"西巷六户",HORIZONTAL_ALIGNMENT_RIGHT,352,px,INK)
	c.draw_set_transform(Vector2.ZERO)
