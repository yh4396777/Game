extends RefCounted
## 原画上的卡口与取力方向。特写和街景按同一比例取景，不移动整台机器。
const Sheet=preload("res://art/harbor_salvage.png")
const Pieces=preload("res://art/loose_parts.gd")
# 原件中心、最大尺寸、出卡口的第一段行程。坐标在原图中量取。
const FITS:={
	"canvas":[Vector2(164,229),144.,Vector2(-4,44)],
	"camera":[Vector2(543,132),59.,Vector2(0,10)],
	"winch":[Vector2(944,231),117.,Vector2(28,-17)],
	"saw":[Vector2(1267,245),212.,Vector2(60,-10)],
	"vise":[Vector2(86,520),96.,Vector2(-19,7)],
	"sewing":[Vector2(460,532),86.,Vector2(-26,18)],
	"punch":[Vector2(894,519),46.,Vector2(0,-8)],
	"fan":[Vector2(1241,611),79.,Vector2(13,19)],
	"cart":[Vector2(145,889),62.,Vector2(-5,-20)],
	"float":[Vector2(573,979),110.,Vector2(35,10)],
	"spool":[Vector2(845,950),116.,Vector2(-32,13)],
	"cells":[Vector2(1336,915),88.,Vector2(0,-56)]
}

# 钳台铆钉内侧一小片裸钢。底图上的样板本来焊死在桌面上，先以同面钢纹补齐台面。
static func _surface(c:CanvasItem,src:Rect2,box:Rect2,points:PackedVector2Array,patch:Rect2,tint:Color) -> void:
	var uv:=PackedVector2Array()
	var k:=box.size/src.size
	for n in 4:
		points[n]=box.position+(points[n]-src.position)*k
		uv.append((patch.position+Vector2([0.,1.,1.,0.][n],[0.,0.,1.,1.][n])*patch.size)/Sheet.get_size())
	c.draw_polygon(points,PackedColorArray([tint]),uv,Sheet)

static func base(c:CanvasItem,style:String,src:Rect2,box:Rect2,tint:Color) -> void:
	c.draw_texture_rect_region(Sheet,box,src,tint)
	match style:
		"vise":
			_surface(c,src,box,[Vector2(59,495),Vector2(142,495),Vector2(128,547),Vector2(30,547)],Rect2(137,505,13,41),tint)
		"cells":
			_surface(c,src,box,[Vector2(1308,857),Vector2(1364,857),Vector2(1363,953),Vector2(1308,953)],Rect2(1187,883,11,66),tint.darkened(.64))
			_surface(c,src,box,[Vector2(1308,968),Vector2(1364,968),Vector2(1363,998),Vector2(1308,998)],Rect2(1187,890,10,34),tint.darkened(.53))
		"punch":
			_surface(c,src,box,[Vector2(882,494),Vector2(905,494),Vector2(905,545),Vector2(882,545)],Rect2(813,610,20,35),tint.darkened(.72))
		"camera":
			# 遮光筒和外圈螺纹留在机身，卸下的是中心一枚玻璃。
			var lens:=Rect2(517,106,52,52)
			c.draw_texture_rect_region(Sheet,Rect2(box.position+(lens.position-src.position)*box.size/src.size,lens.size*box.size/src.size),lens,tint.darkened(.82))

static func in_place(c:CanvasItem,style:String,src:Rect2,box:Rect2,key:String,tint:Color,progress:=0.,still:=false) -> void:
	if key not in Pieces.CUTS or not FITS.has(style): return
	var fit:Array=FITS[style]
	var k:=box.size.x/src.size.x
	var p:float=clampf(progress,0.,1.)
	var at:Vector2=box.position+(fit[0]-src.position)*k
	var size:float=fit[1]*k
	var backing:=tint
	var pull:=smoothstep(.04,.55,p)
	var lift:=smoothstep(.49,.94,p)
	if still:
		pull=0.
		lift=0.
	at+=fit[2]*pull*k
	if lift>0.:
		var dest:=Vector2(box.get_center().x+76,box.end.y-30)
		at=at.lerp(dest,lift)-Vector2(0,42.*sin(lift*PI))
		size=lerpf(size,maxf(size,196. if key!="wood" else 292.),lift)
	var area:=Rect2(at-Vector2.ONE*(size*.5),Vector2.ONE*size)
	var drop:=Vector2(2,3.5)*k+Vector2(9.,13.)*lift
	Pieces.draw(c,key,Rect2(area.position+drop,area.size),Color(.04,.03,.02,.72-.27*lift))
	Pieces.draw(c,key,area,backing)
