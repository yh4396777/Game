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
const WATER = preload("res://art/west_lane/dry.png")
const PAILS := [
	Vector2(721,983),Vector2(712,920),Vector2(761,919),Vector2(760,935),
	Vector2(803,935),Vector2(800,903),Vector2(806,897),Vector2(881,897),
	Vector2(889,902),Vector2(884,923),Vector2(953,923),Vector2(960,929),
	Vector2(947,989),Vector2(897,989),Vector2(885,947),Vector2(877,988),
	Vector2(816,988),Vector2(808,950),Vector2(798,985)]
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
	pails(c,at+Vector2(-117,-1),.267,Color("9c9faf"))

# 左扇的铰链在门框，木纹与雨点沿用同一块门板。先压低把手，再拉开门缝。
static func porch_latch(c:CanvasItem,foot:Vector2,pull:float)->void:
	var turned:=smoothstep(.01,.41,pull)
	var open:=smoothstep(.23,1.,pull)
	var jamb:=-38.
	var seam:=-11.5
	var edge:=lerpf(seam,jamb+9.5,open)
	var lintel:=-123.
	var bottom:=-4.
	var swing:=6.*open
	c.draw_set_transform(foot)
	if open>0.:
		c.draw_rect(Rect2(edge,lintel,seam-edge,bottom-lintel),Color("ad6b34"))
		c.draw_line(Vector2(seam,lintel),Vector2(seam,bottom),Color("f9ce84"),1.2)
		var warmth:=Color("ffbd65",open*.73)
		_glow(c,Vector2(edge+4,-57),Vector2(47,171),warmth)
		shaft(c,Vector2(edge+6.,-3),Vector2(edge-62.,12.),11.,29.,warmth)
		_glow(c,Vector2(edge-15.,1),Vector2(96,15),warmth)
		var corners:=[jamb,lintel,edge,lintel-swing,edge,bottom+swing,jamb,bottom]
		_panel(c,Shop,Rect2(1129,376,73,323),corners,Color("cdc6b8").darkened(.18*open))
		_bar(c,Vector2(edge,lintel-swing),Vector2(edge,bottom+swing),2.1,Color("d4a55d"))
	# 黄铜握柄下沿磨掉的漆，在没开操作标记时也露一线反光。
	var pivot:=Vector2(edge-2.5,-58)
	var tip:=pivot+Vector2(-11.*(1.-.48*open),1.).rotated(-turned*.94)
	_glow(c,pivot,Vector2(28,34),Color("ffbf6852"))
	_bar(c,pivot-Vector2(0,6),pivot+Vector2(0,7),4.5,Color("ac8455"))
	_bar(c,pivot,tip,4.,Color("c09b67"))
	c.draw_line(pivot-Vector2(0,1.2),tip-Vector2(0,1.2),Color("ffe4a4"),1.15,true)
	c.draw_set_transform(Vector2.ZERO)

# 片头那口磕瘪的水桶在门框阴影里，铁丝把手单独画，圈里能看见后墙。
static func pails(c:CanvasItem,foot:Vector2,k:float,tint:Color) -> void:
	var center:=foot+Vector2(111*k,0)
	_glow(c,center,Vector2(312,33)*k,Color("040609eb"))
	for handle in [Vector2(123,84),Vector2(205,61)]:
		var pivot:=foot+Vector2(handle.x,-handle.y)*k
		var r:=k*(39. if handle.x<200 else 29.)
		c.draw_arc(pivot,r,PI,TAU,20,DARK,1.65,true)
		c.draw_arc(pivot-Vector2.ONE*.48,r,3.34,5.09,13,tint*.72,.58,true)
	preload("res://world/district_decor.gd")._cutout(c,WATER,foot-Vector2(0,6*k),k,PAILS,tint)

# 棚沿两处缺口会汇水，滴下后在脚边溅开。干天不留下垂直的水线。
static func runoff(c:CanvasItem,lip:Vector2,floor_y:float,air,t:float) -> void:
	var strength:float=air.intensity
	if strength<.03 or preload("res://ui/theme.gd").reduced: return
	for j in 6:
		var f:=fposmod(t*(.68+.041*j)+j*.426,1.)
		var spread:=1.5*sin(47.*j)
		var v:=minf(1.,f/.72)
		var x:float=lip.x+spread+v*v*air.wind*27.
		var p:=Vector2(x,lerpf(lip.y,floor_y,v*v))
		var hue:=Color("bcdded",.62*strength)
		if v<1.:
			c.draw_line(p,p+Vector2(.3,minf(floor_y-p.y,1.+v*8.)),hue,.69,true)
		else:
			var a:=(f-.72)/.28
			c.draw_set_transform(p,0,Vector2(1,.21))
			c.draw_arc(Vector2.ZERO,2.+a*11.,0,TAU,17,Color(hue,hue.a*(1.-a)),1.4,true)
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
		var tint:Color=Color(.68,.94,1.16) if j in [3,17] else Color(1.26,1.15,1.04)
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
	c.draw_circle(p,19.,Color("948d77"),true,-1,true)
	_glow(c,p-Vector2(5,4),Vector2(30,25),Color("ebd5a33a"))
	for i in 17:
		var angle:=PI*.72+i*PI*.097
		var tick:=Vector2.from_angle(angle)
		c.draw_line(p+tick*13,p+tick*18,RUST if i>12 else DARK,1.)
	c.draw_arc(p,22.,PI*.9,PI*2.,25,Color("e4c184"),2.,true)
	c.draw_set_transform(Vector2.ZERO)

static func quay(c:CanvasItem,id:String,y:float,edge:float) -> void:
	var tint:=Color("8faab9")
	match id:
		"berth":
			# 码头原画自带远山，接鱼市的天际线前让山色和船尾没进港雾。
			var source:=Rect2(768,0,904,688)
			var panel:=Rect2(-95,y-580,1826,581)
			var u:=(edge-panel.position.x)/panel.size.x
			feather(c,Pier,Rect2(panel.position,Vector2(panel.size.x*u,panel.size.y)),
				Rect2(source.position,Vector2(source.size.x*u,source.size.y)),tint,0.,.21,.24)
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
					[Color(.78,1.12,1.39),Color(1.22,.83,.72),Color(1.27,1.24,1.16)][i%3])
		elif id=="fish":
			c.draw_texture_rect_region(Front,Rect2(x-4,high-49,344,57),Rect2(1339,4,191,133),Color("6986ac"))
			c.draw_texture_rect_region(Deck,Rect2(x-8,high-51,11,51),Rect2(957,262,62,210),Color("68778a"))
			_bar(c,Vector2(x+1,high-4),Vector2(x+17,high-48),3.,Color("5a686d"))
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

static func _falloff() -> GradientTexture2D:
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
	return _bloom

static func _glow(c: CanvasItem, at: Vector2, extent: Vector2, tint: Color) -> void:
	c.draw_texture_rect(_falloff(),Rect2(at-extent*.5,extent),false,tint)

# 沿光轴展开软边衰减纹理。远端渐隐，近端留给灯泡本身的高光。
static func shaft(c:CanvasItem,a:Vector2,b:Vector2,root:float,spread:float,tint:Color) -> void:
	var side:=(b-a).normalized().orthogonal()
	for i in 6:
		var u:=i/6.
		var v:=(i+1.)/6.
		var p:=a.lerp(b,u)
		var q:=a.lerp(b,v)
		var d:=side*lerpf(root,spread,u)
		var e:=side*lerpf(root,spread,v)
		var lu:=.5+.5*u
		var lv:=.5+.5*v
		c.draw_polygon([p-d,q-e,q+e,p+d],PackedColorArray([tint]),
			[Vector2(lu,0),Vector2(lv,0),Vector2(lv,1),Vector2(lu,1)],_falloff())

# 立面与远景共享相机，但只在天空或暗处交叠，门框与走道保留实边。
static func feather(c:CanvasItem,art:Texture2D,r:Rect2,src:Rect2,tint:Color,left:float,right:float,top:float,bottom:=0.) -> void:
	var columns:=[0.,left,1.-right,1.]
	var bands:=[0.,top,1.-bottom,1.]
	for i in 3:
		if columns[i]==columns[i+1]: continue
		for j in 3:
			var y0:float=bands[j]
			var y1:float=bands[j+1]
			if y0==y1: continue
			var vertices:=PackedVector2Array()
			var uv:=PackedVector2Array()
			var colors:=PackedColorArray()
			for pt in [Vector2(columns[i],y0),Vector2(columns[i+1],y0),Vector2(columns[i+1],y1),Vector2(columns[i],y1)]:
				vertices.append(r.position+pt*r.size)
				uv.append((src.position+pt*src.size)/art.get_size())
				var exposed:bool=(pt.x==0. and left>0.) or (pt.x==1. and right>0.) or (pt.y==0. and top>0.) or (pt.y==1. and bottom>0.)
				colors.append(Color(tint,0.) if exposed else tint)
			c.draw_polygon(vertices,colors,uv,art)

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
	_panel(c,Cloth,FABRIC,[0,-35,44,-3,0,59,-44,-3],Color(1.85,.92,.68))
	for side in [-1,1]:
		c.draw_polyline(PackedVector2Array([Vector2(0,-35),Vector2(44*side,-3),Vector2(0,59)]),Color("ab7956"),1.15,true)
	c.draw_line(Vector2(0,-36),Vector2(0,60),DARK,1.75,true)
	c.draw_line(Vector2(-44,-3),Vector2(44,-3),DARK,2.,true)
	c.draw_set_transform(Vector2.ZERO)
	var thread := p + Vector2(0,59).rotated(-.33)
	for i in 6:
		var tip := thread+Vector2(-19+12*sin(i*1.6),22)
		c.draw_line(thread,tip,Color("908069"),1.1,true)
		_panel(c,Cloth,FABRIC,[tip.x-9,tip.y-6,tip.x+11,tip.y+2,tip.x+8,tip.y+8,tip.x-12,tip.y],Color(1.72,1.03,.81))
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
	_panel(c,Deck,PAINT,[520,y-143,1144,y-132,1135,y-120,535,y-127],Color(1.04,.49,.37))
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
	# 旧布条打结后下垂，迎风的一面比背面的褶子略亮。
	_panel(c,Cloth,FABRIC,[-6,-5,4,-2,-21,35,-33,32],Color(1.29,.63,.54))
	_panel(c,Cloth,FABRIC,[-33,32,-21,35,-37,49,-42,45],Color(1.46,.76,.62))
	_panel(c,Cloth,FABRIC,[-54,17,2,-7,5,4,-48,31],Color(1.83,.86,.61))
	_panel(c,Cloth,FABRIC,[-83,22,-54,17,-48,31,-81,31],Color(1.36,.68,.52))
	_panel(c,Cloth,FABRIC,[-10,-7,3,-9,7,4,-7,7],Color(1.5,.79,.62))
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
	for x in [390,1155]:
		var edge:=Vector2(x,y-318)
		var offset:=48. if x==390 else -48.
		_bar(c,edge,Vector2(x,y),10.,Color("656960"))
		_bar(c,edge+Vector2(0,48),edge+Vector2(offset,0),6.,Color("515754"))
	_bar(c,Vector2(378,y-318),Vector2(1168,y-318),10.,Color("626765"))
	for x in [472,527,611,684,848]:
		var h := 61.+posmod(19*x,34)
		c.draw_texture_rect_region(Furnish,Rect2(x-h*.56,y-h-46,h*1.12,h),Rect2(1090,328,366,317),Color("a2c29d"))
	c.draw_texture_rect_region(Garden,Rect2(417,y-62,540,61),Rect2(304,527,981,123),Color("8d9d89"))
	_bar(c,Vector2(512,top-107),Vector2(1001,top-107),3.)
	_panel(c,Cloth,FABRIC,[674,top-106,807,top-106,785,top-22,658,top-30],Color(1.35,1.18,1.01))
	c.draw_line(Vector2(660,top-33),Vector2(785,top-25),Color("886953"),1.4,true)
	for x in [691,774]: _bar(c,Vector2(x,top-110),Vector2(x-6,top-97),4.)
	_glow(c,Vector2(551,y-246),Vector2(138,129),Color("f9c97238"))

static func _tower(c: CanvasItem, y: float, top: float) -> void:
	var light := Vector2(703,top-53)
	_panel(c,Deck,PAINT,[650,top-12,756,top-12,793,y,613,y],Color(.88,.95,.97))
	_panel(c,Deck,PAINT,[634,y-94,773,y-94,782,y-54,624,y-54],Color(.98,.43,.34))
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
	shaft(c,light,light+Vector2(602,-22),29.,145.,Color("ffe0a84a"))
	_glow(c,light,Vector2(186,154),Color("ffcd7479"))
	c.draw_circle(light,6.,Color("fff2c4"))

static func _bell(c: CanvasItem, y: float, top: float) -> void:
	_bar(c,Vector2(568,y),Vector2(568,top-80),15.)
	_bar(c,Vector2(558,top-55),Vector2(764,top-55),12.)
	_bar(c,Vector2(568,top+37),Vector2(641,top-54),8.)
	c.draw_texture_rect_region(Icons.COUNTER,Rect2(675,top-58,68,150),Icons.SUNDRIES.chime,Color("ffd096"))
	c.draw_texture_rect_region(Salvage,Rect2(772,y-157,234,158),Rect2(4,349,486,338),Color("8c9c97"))
	_glow(c,Vector2(709,top+2),Vector2(147,191),Color("e9a54742"))
