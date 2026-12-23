extends RefCounted
## 纸上的轮廓在实景中有对应的实物。统一画在角色、门、栏杆和拾取物后方。
const Deck = preload("res://art/below_deck.png")
const Salvage = preload("res://art/harbor_fittings.png")
const Cloth = preload("res://art/wardrobe.png")
const Windows = preload("res://art/cutaways.png")
const Furnish = preload("res://art/harbor_furniture.png")
const Garden = preload("res://art/garden.png")
const Quay = preload("res://art/foreshore.png")
const Walk = preload("res://art/gangway.png")
const Icons = preload("res://ui/icons.gd")
const OXIDE := Rect2(908,263,489,213)
const PAINT := Rect2(886,516,355,173)
const FABRIC := Rect2(84,665,343,451)
const DARK := Color("10191d")
const RIM := Color("857966")
const RUST := Color("c85f3a")
static var _bloom: GradientTexture2D

static func paint(c: CanvasItem, id: String, floor_y: float, top_y: float) -> bool:
	match id:
		"kite": _kite(c, floor_y, top_y)
		"rooftank": _tank(c, floor_y, top_y)
		"drydock": _hull(c, floor_y)
		"crane": _hook(c, floor_y, top_y)
		"tunnel": _carriage(c, floor_y)
		"court": _garden(c, floor_y, top_y)
		"beacon": _tower(c, floor_y, top_y)
		"turbine": _bell(c, floor_y, top_y)
		_: return false
	return true

static func _glow(c: CanvasItem, at: Vector2, extent: Vector2, tint: Color) -> void:
	if not _bloom:
		_bloom = GradientTexture2D.new()
		_bloom.gradient = Gradient.new()
		_bloom.gradient.offsets = PackedFloat32Array([0.,.20,.53,1.])
		_bloom.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,.65), Color(1,1,1,.18), Color(1,1,1,0)])
		_bloom.fill = GradientTexture2D.FILL_RADIAL
		_bloom.fill_from = Vector2(.5,.5)
		_bloom.fill_to = Vector2(.5,1.)
		_bloom.width = 128
		_bloom.height = 128
	c.draw_texture_rect(_bloom,Rect2(at-extent*.5,extent),false,tint)

static func _panel(c: CanvasItem, art: Texture2D, src: Rect2, hull: Array, tint: Color) -> void:
	var corners := [src.position,Vector2(src.end.x,src.position.y),src.end,Vector2(src.position.x,src.end.y)]
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 4:
		points.append(Vector2(hull[i*2],hull[i*2+1]))
		uv.append(corners[i]/art.get_size())
	c.draw_polygon(points,PackedColorArray([tint]),uv,art)

static func _bar(c: CanvasItem, a: Vector2, b: Vector2, w: float, rim := RIM) -> void:
	var edge := (b-a).normalized().orthogonal()*(w*.5-1.)
	c.draw_line(a,b,DARK,w,true)
	c.draw_line(a+edge,b+edge,rim,1.25,true)
	c.draw_line(a-edge,b-edge,Color("080d11"),1.6,true)

static func _kite(c: CanvasItem, y: float, top: float) -> void:
	# 断线挂住天线。风筝在上层栏杆之上，尾带一直垂到下层可见处。
	for x in [674,1154]:
		_bar(c,Vector2(x,y),Vector2(x,top-107),6.)
		for dy in [26,42,58]:
			_bar(c,Vector2(x-35,top-105+dy),Vector2(x+35,top-105+dy),3.)
	var p := Vector2(734,top-79)
	c.draw_polyline(PackedVector2Array([Vector2(496,y-31),Vector2(674,top-79),p,Vector2(922,top-42),Vector2(1154,top-79)]),DARK,1.7,true)
	c.draw_set_transform(p,-.33)
	_panel(c,Cloth,FABRIC,[0,-35,44,-3,0,59,-44,-3],Color(3.7,1.0,.55))
	for side in [-1,1]:
		c.draw_polyline(PackedVector2Array([Vector2(0,-35),Vector2(44*side,-3),Vector2(0,59)]),Color("e7a46b"),1.25,true)
	c.draw_line(Vector2(0,-36),Vector2(0,60),DARK,1.75,true)
	c.draw_line(Vector2(-44,-3),Vector2(44,-3),DARK,2.,true)
	c.draw_set_transform(Vector2.ZERO)
	var thread := p + Vector2(0,59).rotated(-.33)
	for i in 6:
		var tip := thread+Vector2(-19+12*sin(i*1.6),22)
		c.draw_line(thread,tip,Color("dcba8d"),1.2,true)
		_panel(c,Cloth,FABRIC,[tip.x-9,tip.y-6,tip.x+11,tip.y+2,tip.x+8,tip.y+8,tip.x-12,tip.y],Color(3.8,1.6,1.1))
		thread = tip

static func _tank(c: CanvasItem, y: float, top: float) -> void:
	for x in [768,936]:
		_bar(c,Vector2(x,y),Vector2(x,top),14.)
		_bar(c,Vector2(x,top-2),Vector2(1704-x,y),6.)
	c.draw_texture_rect_region(Deck,Rect2(729,top-117,248,116),Rect2(445,243,604,252),Color("879f9c"))
	for dy in [-115,-94,-24,0]: _bar(c,Vector2(722,top+dy),Vector2(982,top+dy),6.)
	for x in [729,972]: _bar(c,Vector2(x,top),Vector2(x,top-113),6.)
	_panel(c,Deck,OXIDE,[812,top-136,878,top-136,988,top-116,711,top-116],Color("798485"))

static func _hull(c: CanvasItem, y: float) -> void:
	for x in range(617,1099,143):
		_bar(c,Vector2(x-35,y),Vector2(x,y-53),13.)
		_bar(c,Vector2(x+36,y),Vector2(x,y-53),13.)
		_bar(c,Vector2(x-47,y),Vector2(x+45,y),9.)
	c.draw_texture_rect_region(Deck,Rect2(687,y-231,304,104),Rect2(331,250,695,251),Color("8999a1"))
	_panel(c,Deck,OXIDE,[454,y-190,1184,y-175,1076,y-49,632,y-49],Color("90b1be"))
	_panel(c,Deck,PAINT,[520,y-143,1144,y-132,1135,y-120,535,y-127],Color(1.67,.53,.36))
	_bar(c,Vector2(449,y-192),Vector2(1185,y-176),8.)
	_bar(c,Vector2(626,y-50),Vector2(1082,y-50),9.)
	for x in range(639,1042,45):
		_bar(c,Vector2(x,y-52),Vector2(x+(x-841)*.095,y-119),3.4,Color("5b6061"))
	c.draw_texture_rect_region(Quay,Rect2(1039,y-191,41,73),Rect2(691,444,311,578),Color("ac9573"))

static func _hook(c: CanvasItem, y: float, top: float) -> void:
	for x in [553,1042]:
		_bar(c,Vector2(x,y),Vector2(x,top-111),16.)
		_bar(c,Vector2(x,top-12),Vector2(x+(-68 if x>800 else 68),top-83),8.)
	for x in range(558,1017,45):
		_bar(c,Vector2(x,top-108),Vector2(x+22,top-78),5.)
		_bar(c,Vector2(x+22,top-78),Vector2(x+44,top-108),5.)
	for v in [top-108,top-78]: _bar(c,Vector2(495,v),Vector2(1104,v),11.)
	for x in [671,935]: _bar(c,Vector2(x,top-83),Vector2(x,top-44),9.)
	c.draw_texture_rect_region(Salvage,Rect2(605,top-66,394,201),Rect2(1050,344,478,349),Color("bdc0bf"))
	var at := Vector2(773,top+88)
	c.draw_set_transform(at,.24)
	_panel(c,Cloth,FABRIC,[-6,-8,7,-8,9,8,-86,26],Color(4.,1.1,.57))
	_panel(c,Cloth,FABRIC,[-7,-7,1,-4,-41,32,-60,39],Color(3.,.71,.55))
	c.draw_set_transform(Vector2.ZERO)

static func _carriage(c: CanvasItem, y: float) -> void:
	for x in [410,503,969,1063]:
		c.draw_circle(Vector2(x,y-26),26,DARK)
		c.draw_circle(Vector2(x,y-26),23,Color("464749"),false,3.,true)
		c.draw_circle(Vector2(x,y-26),10,Color("0c0e10"))
	c.draw_texture_rect_region(Deck,Rect2(359,y-194,763,158),OXIDE,Color("88949a"))
	_panel(c,Deck,OXIDE,[403,y-215,1087,y-215,1132,y-187,345,y-187],Color("76807d"))
	for dy in [187,80,38]: _bar(c,Vector2(351,y-dy),Vector2(1125,y-dy),6.)
	c.draw_rect(Rect2(360,y-73,761,9),Color("763428"))
	for x in [383,486,589,774,877,980]:
		var r := Rect2(x,y-174,86,82)
		var lit: bool = x==877
		c.draw_rect(r.grow(6),DARK)
		c.draw_texture_rect_region(Windows,r,Rect2(362,517,166,214),Color("f2c689") if lit else Color("2f4556"))
		_bar(c,Vector2(x,y-148),Vector2(x+86,y-148),3.)
		if lit:
			c.draw_texture_rect_region(Furnish,Rect2(x+14,y-174,60,48),Rect2(596,327,332,322))
			_glow(c,r.get_center(),Vector2(238,176),Color("f5ae5462"))
	c.draw_rect(Rect2(673,y-173,74,151),DARK)

static func _garden(c: CanvasItem, y: float, top: float) -> void:
	c.draw_texture_rect_region(Garden,Rect2(390,y-318,765,318),Rect2(0,0,1672,694),Color("94a3a1"))
	for x in [472,527,611,684,848]:
		var h := 61.+posmod(19*x,34)
		c.draw_texture_rect_region(Furnish,Rect2(x-h*.56,y-h-46,h*1.12,h),Rect2(1090,328,366,317),Color("a2c29d"))
	c.draw_texture_rect_region(Garden,Rect2(417,y-62,540,61),Rect2(304,527,981,123),Color("8d9d89"))
	_bar(c,Vector2(512,top-107),Vector2(1001,top-107),3.)
	_panel(c,Cloth,FABRIC,[674,top-106,807,top-106,785,top-22,658,top-30],Color(3.05,1.69,1.35))
	for x in [691,774]: _bar(c,Vector2(x,top-110),Vector2(x-6,top-97),4.)
	_glow(c,Vector2(551,y-246),Vector2(138,129),Color("f9c97238"))

static func _tower(c: CanvasItem, y: float, top: float) -> void:
	var light := Vector2(703,top-53)
	_panel(c,Deck,PAINT,[650,top-12,756,top-12,793,y,613,y],Color(1.55,1.64,1.62))
	_panel(c,Deck,PAINT,[634,y-94,773,y-94,782,y-54,624,y-54],Color(1.7,.46,.34))
	for i in 12:
		var k := (i+1.)/12.
		var x := 703+53*k
		c.draw_line(Vector2(x,top-13),Vector2(703+90*k,y),Color(0,0,0,.35*k*k),6.+k*3.)
	c.draw_texture_rect_region(Deck,Rect2(675,y-133,55,34),Rect2(696,310,140,120),Color("bbc6cd"))
	c.draw_texture_rect_region(Windows,Rect2(660,top-77,86,59),Rect2(362,517,166,214),Color("f5d9ab"))
	for x in [658,684,723,747]: _bar(c,Vector2(x,top-75),Vector2(x,top-14),4.)
	c.draw_texture_rect_region(Walk,Rect2(622,top-46,163,39),Rect2(12,106,1510,270))
	_bar(c,Vector2(620,top-14),Vector2(785,top-14),7.)
	_panel(c,Deck,OXIDE,[695,top-106,711,top-106,762,top-75,644,top-75],Color("b59882"))
	_bar(c,Vector2(703,top-125),Vector2(703,top-105),3.)
	_bar(c,Vector2(640,top-76),Vector2(766,top-76),5.)
	var beam := Color("ffe0a85c")
	c.draw_polygon(PackedVector2Array([light-Vector2(0,8),light+Vector2(602,-90),light+Vector2(602,52),light+Vector2(0,9)]),PackedColorArray([beam,Color(beam,0.),Color(beam,0.),beam]))
	_glow(c,light,Vector2(186,154),Color("ffcd74b0"))
	c.draw_circle(light,6.,Color("fff2c4"))

static func _bell(c: CanvasItem, y: float, top: float) -> void:
	_bar(c,Vector2(568,y),Vector2(568,top-80),15.)
	_bar(c,Vector2(558,top-55),Vector2(764,top-55),12.)
	_bar(c,Vector2(568,top+37),Vector2(641,top-54),8.)
	c.draw_texture_rect_region(Icons.COUNTER,Rect2(675,top-58,68,150),Icons.SUNDRIES.chime,Color("ffd096"))
	c.draw_texture_rect_region(Salvage,Rect2(772,y-157,234,158),Rect2(4,349,486,338),Color("8c9c97"))
	_glow(c,Vector2(709,top+2),Vector2(147,191),Color("e9a54742"))
