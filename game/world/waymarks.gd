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
const Shop = preload("res://art/opening.png")
const Front = preload("res://art/thresholds.png")
const Pier = preload("res://art/pier.png")
const OXIDE := Rect2(908,263,489,213)
const PAINT := Rect2(886,516,355,173)
const FABRIC := Rect2(84,665,343,451)
const DARK := Color("10191d")
const RIM := Color("857966")
const RUST := Color("c85f3a")
static var _bloom: GradientTexture2D

# 门灯、绿漆门和红雨沿沿用开场店面。只取无人的门窗部分，左边沿墙收口。
static func porch(c:CanvasItem,at:Vector2) -> void:
	c.draw_set_transform(at)
	c.draw_texture_rect_region(Shop,Rect2(-38,-261,196,262),Rect2(1129,0,542,714),Color("cdc6b8"))
	c.draw_texture_rect_region(Shop,Rect2(-179,-261,142,262),Rect2(889,0,140,714),Color("788693"))
	for x in [-40,157]:
		_bar(c,Vector2(x,0),Vector2(x,-263),6.,Color("636e6d"))
	_bar(c,Vector2(-166,-263),Vector2(164,-263),12.)
	c.draw_rect(Rect2(-40,-3,77,4),Color("f8cd83"))
	_glow(c,Vector2(0,-136),Vector2(128,101),Color("ffb84a60"))
	_glow(c,Vector2(5,2),Vector2(135,13),Color("ffb156ad"))
	c.draw_set_transform(Vector2.ZERO)

static func linen(c:CanvasItem,at:Vector2,paper:bool,done:bool) -> void:
	c.draw_set_transform(at)
	for side in [-1,1]:
		_bar(c,Vector2(side*118,0),Vector2(side*118,-138),5.)
		_bar(c,Vector2(side*118,-100),Vector2(side*91,-132),3.)
	var cord:=PackedVector2Array()
	for i in 25: cord.append(Vector2((i-12)*10,-125+29*sin(i*PI/24.)))
	c.draw_polyline(cord,DARK,2.7,true)
	c.draw_polyline(cord,Color("ad9271"),1.,true)
	for j in [3,7,17,21]:
		var p:=cord[j]
		var length:=61.+8.*sin(j)
		var tint:Color=Color(.67,1.07,1.44) if j in [3,17] else Color(1.71,1.27,1.05)
		for dx in [-13,0]:
			var x:float=p.x+dx
			_panel(c,Cloth,FABRIC,[x,p.y,x+14,p.y,x+11,p.y+length,x+1,p.y+length-2],tint)
		_panel(c,Cloth,Rect2(74,47,412,232),[p.x-13,p.y,p.x+14,p.y,p.x+13,p.y+19,p.x-13,p.y+19],tint)
		for dx in [-9,9]: c.draw_rect(Rect2(p.x+dx,p.y-5,2,9),RIM)
	# 晒衣夹、相片、背面的图纸都落在故事物件的交互框内。取走后留下第二只空夹。
	c.draw_set_transform(at+Vector2(-3,-97),-.09)
	c.draw_rect(Rect2(-18,0,36,29),Color("b8aa92") if done else Color("ffe7b9"))
	c.draw_texture_rect_region(preload("res://art/port.png"),Rect2(-16,2,32,21),Rect2(385,235,662,419),Color("bcb4a9"))
	c.draw_set_transform(at+Vector2(23,-98),.16)
	if paper:
		c.draw_rect(Rect2(-8,0,18,32),Color("e9ca91"))
		c.draw_line(Vector2(1,1),Vector2(1,30),Color("b4815a"))
		for i in 3: c.draw_line(Vector2(-6,7+i*6),Vector2(8,6+i*6),RIM,.6)
	c.draw_set_transform(at)
	for x in [-6,24]:
		c.draw_rect(Rect2(x-2,-103,4,13),RUST)
		c.draw_circle(Vector2(x,-98),1.,Color("e8c886"))
	c.draw_set_transform(Vector2.ZERO)

static func pressure(c:CanvasItem,at:Vector2) -> void:
	c.draw_set_transform(at)
	var blue:=Color("4689a3")
	_bar(c,Vector2(-59,-33),Vector2(161,-33),24.,blue)
	_bar(c,Vector2(151,-32),Vector2(151,0),22.,blue)
	c.draw_texture_rect_region(Deck,Rect2(-66,-43,227,21),Rect2(493,358,432,100),Color("5688ab"))
	_bar(c,Vector2(-54,-30),Vector2(-54,-129),24.,blue)
	for x in [-37,28,105,114,123]:
		c.draw_texture_rect_region(Deck,Rect2(x,-50,8,34),Rect2(957,262,62,210),Color("78888d"))
	_bar(c,Vector2(0,-39),Vector2(0,-69),10.,RIM)
	var p:=Vector2(0,-76)
	c.draw_circle(p,24.,DARK,true,-1,true)
	c.draw_circle(p,19.,Color("b7ad8c"),true,-1,true)
	for i in 17:
		var angle:=PI*.72+i*PI*.097
		var tick:=Vector2.from_angle(angle)
		c.draw_line(p+tick*13,p+tick*18,RUST if i>12 else DARK,1.)
	c.draw_arc(p,22.,PI*.9,PI*2.,25,Color("e4c184"),2.,true)
	c.draw_set_transform(Vector2.ZERO)

static func quay(c:CanvasItem,id:String,y:float) -> void:
	var tint:=Color("8faab9")
	match id:
		"berth":
			c.draw_texture_rect_region(Pier,Rect2(-95,y-580,1826,581),Rect2(768,0,904,688),tint)
		"trestle":
			for x in range(95,1642,312):
				_bar(c,Vector2(x,y),Vector2(x,y-270),14.)
				_bar(c,Vector2(x,y-209),Vector2(x+76,y-268),10.)
				_bar(c,Vector2(x+236,y-268),Vector2(x+312,y-209),10.)
				c.draw_texture_rect_region(Quay,Rect2(x-7,y-89,328,91),Rect2(0,0,1536,427),tint)
			_bar(c,Vector2(78,y-268),Vector2(1698,y-268),12.)
		"crane":
			for x in [70,1271]:
				c.draw_texture_rect_region(Pier,Rect2(x,y-286,328,286),Rect2(28,386,328,302),tint)
				_bar(c,Vector2(x,y-288),Vector2(x+329,y-288),9.)
		"relay":
			c.draw_texture_rect_region(Pier,Rect2(290,y-253,505,253),Rect2(691,386,318,302),tint)
			_bar(c,Vector2(281,y-253),Vector2(813,y-253),10.)
	if id!="berth":
		for x in range(-72,1611,436):
			c.draw_texture_rect_region(Walk,Rect2(x,y-54,437,56),Rect2(12,106,1510,236),tint)

static func market(c:CanvasItem,id:String,y:float) -> void:
	# 不把六张入口原画当墙纸。只有实际会通往另一处的门才在行动层出现。
	var back:Texture2D=Windows
	var slice:=Rect2(6,772,1518,236)
	match id:
		"fish": back=Pier; slice=Rect2(716,363,297,320)
		"booth": back=Deck; slice=Rect2(8,256,1520,237)
		"loom": slice=Rect2(4,509,1522,245)
		"plaza": back=preload("res://art/galleries.png"); slice=Rect2(2,5,1522,243)
	var tint:=Color("718698")
	if id!="fish": c.draw_texture_rect_region(back,Rect2(-60,y-320,1730,320),slice,tint)
	var high:=y-174. if id!="plaza" else y-292.
	for x in range(-62,1640,336):
		if id=="fish":
			var glass:=slice if (x+62)%672 else Rect2(28,360,328,323)
			c.draw_texture_rect_region(Pier,Rect2(x,y-297,337,297),glass,tint)
			c.draw_texture_rect_region(Pier,Rect2(x,y-327,337,73),Rect2(614,355,444,65),tint)
		_bar(c,Vector2(x,y),Vector2(x,high),11.)
		if id=="loom":
			for i in 6:
				var a:=x+16+i*50
				var bottom:=high+70+14*sin(i*2.)
				_panel(c,Cloth,FABRIC,[a,high,a+43,high,a+40,bottom,a+2,bottom-6],
					[Color(.82,1.78,2.66),Color(2.,1.,.78),Color(2.,1.8,1.67)][i%3])
		elif id=="fish":
			c.draw_texture_rect_region(Front,Rect2(x-4,high-49,344,57),Rect2(1339,4,191,133),Color("6986ac"))
		elif id=="booth":
			c.draw_texture_rect_region(Windows,Rect2(x+23,high+32,290,80),Rect2(314,514,160,187),Color("998979"))
			for j in 9: _bar(c,Vector2(x+28+j*34,high+32),Vector2(x+28+j*34,high+113),4.)
	_bar(c,Vector2(-61,high),Vector2(1663,high),11.)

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
