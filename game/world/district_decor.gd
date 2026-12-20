extends RefCounted

const SIGNS=preload("res://art/harbor_signs.png")
const FITTINGS=preload("res://art/harbor_fittings.png")
const PROPS=preload("res://art/harbor_props.png")
const OPENING=preload("res://art/opening_objects.png")
const FRONTS=preload("res://art/thresholds.png")
const LEDGER=preload("res://art/ledger.png")
const Art=preload("res://ui/icons.gd")
const SAMPLES:={"flask":Rect2(121,421,215,373),"cup":Rect2(469,497,338,269),"lamp":Rect2(894,421,304,374)}
const OAK=preload("res://art/room.png")
const EDGE:=Color("0d1216")
const PINK:=Color("ff469f")
const BLUE:=Color("4ca9ff")
const JADE:=Color("4de3de")
# 灯芯中心、横向照射半径、灯色和强度。演员与墙地反光共用光位。
const LIGHTS:={
	"ferry":[[Vector3(663,507,120),Color("ff5431"),.89],[Vector3(570,495,173),Color("ffad69"),.95],
		[Vector3(757,569,106),Color("ffb15e"),.76]],
	"subway":[[Vector3(455,522,145),PINK,.81],[Vector3(656,522,164),BLUE,.97],
		[Vector3(431,673,142),PINK,.85],[Vector3(511,673,159),BLUE,.84]],
	"office":[[Vector3(304,516,153),JADE,.69],[Vector3(692,543,194),Color("3fd3f7"),.85]],
	"factory":[[Vector3(651,508,158),Color("ffad5d"),.86]],
	"scrapyard":[[Vector3(539,509,156),Color("a2d4aa"),.85]]
}

static func floor_at(y:float) -> float:
	return 165.+ceilf((y-165.)/150.)*150.

static func tone(area:String, fallback:Color) -> Color:
	match area:
		"subway": return Color("fa62bd")
		"office": return Color("6be9e7")
	return fallback

static func furnish(c:CanvasItem,area:String,light:Texture2D) -> void:
	if not LIGHTS.has(area): return
	match area:
		"ferry": _galley(c,light)
		"subway": _market(c,light)
		"factory": _mill(c,light)
		"scrapyard": _salvage(c,light)
	for row:Array in LIGHTS[area]:
		var p:Vector3=row[0]
		var hue:Color=row[1]
		c.draw_texture_rect(light,Rect2(p.x-p.z,p.y-72,p.z*2,144),false,Color(hue,row[2]*.34))
		c.draw_texture_rect(light,Rect2(p.x-p.z*.71,floor_at(p.y)-12,p.z*1.42,17),false,Color(hue,row[2]*.42))

static func _prop(c:CanvasItem,light:Texture2D,src:Rect2,foot:Vector2,w:float,tint:Color) -> void:
	var h:=w*src.size.y/src.size.x
	var rect:=Rect2(foot.x-w*.5,foot.y-h,w,h)
	c.draw_texture_rect(light,Rect2(foot.x-w*.65,foot.y-8,w*1.3,14),false,Color("060709f8"))
	c.draw_texture_rect_region(FITTINGS,Rect2(rect.position+Vector2(3,1),rect.size),src,Color("080d13b3"))
	c.draw_texture_rect_region(FITTINGS,rect,src,tint)

# 只截取原招牌的不规则图案，玻璃管在墙上、柜面上各保留一道反光。
static func _motif(c:CanvasItem,origin:Vector2,scale:float,outline:PackedVector2Array,tint:=Color.WHITE) -> void:
	_cutout(c,SIGNS,origin,scale,outline,tint)

static func _cutout(c:CanvasItem,atlas:Texture2D,origin:Vector2,scale:float,outline:PackedVector2Array,tint:=Color.WHITE) -> void:
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for v in outline:
		points.append(origin+(v-outline[0])*scale)
		uv.append(v/atlas.get_size())
	c.draw_polygon(points,PackedColorArray([tint]),uv,atlas)

static func _tube(c:CanvasItem,a:Vector2,b:Vector2,hue:Color) -> void:
	c.draw_line(a,b,EDGE,4.2,true)
	c.draw_line(a,b,Color(hue,.17),9.,true)
	c.draw_line(a,b,hue,2.2,true)
	c.draw_line(a,b,hue.lightened(.57),.92,true)

static func _galley(c:CanvasItem,light:Texture2D) -> void:
	# 货箱和配餐台仍占据中间一段，靠舷窗的卡座退到立柱一侧。
	c.draw_texture_rect_region(OAK,Rect2(699,478,122,135),Rect2(76,528,205,156),Color("8e584b"))
	c.draw_rect(Rect2(471,555,227,58),Color("5e1f168a"))
	for y in [481,557,602]:
		c.draw_line(Vector2(470,y),Vector2(817,y),Color("5c3226"),4.)
		c.draw_line(Vector2(470,y-1),Vector2(817,y-1),Color("ac7c52"),1.)
	_prop(c,light,Rect2(32,6,442,338),Vector2(757,614),135,Color("d1b599"))
	_motif(c,Vector2(636,480),.286,PackedVector2Array([Vector2(519,92),Vector2(711,92),
		Vector2(711,131),Vector2(678,143),Vector2(681,228),Vector2(703,235),
		Vector2(706,285),Vector2(519,285)]),Color("d4b6a7"))
	_tube(c,Vector2(547,558),Vector2(691,558),Color("b83722"))
	c.draw_texture_rect(light,Rect2(617,515,92,36),false,Color("fa41225c"))
	c.draw_texture_rect(light,Rect2(734,546,47,47),false,Color("ffd48f8e"))

static func _market(c:CanvasItem,light:Texture2D) -> void:
	_prop(c,light,Rect2(518,4,501,343),Vector2(471,762),184,Color("d4c0dc"))
	# 旧轨道上方的电缆在进站口分叉，小灯串接到拱脚。
	for y in [496,503]:
		var wire:=PackedVector2Array()
		for j in 24:
			var u:=j/23.
			var point:=Vector2(659+121*u,y+sin(u*PI)*(y-481))
			wire.append(point)
			if y==496 and j%3==1:
				var bulb:=point+Vector2(0,4)
				var color:=PINK if j%2 else BLUE
				c.draw_line(point,bulb,EDGE,2.)
				c.draw_circle(bulb,1.27,color.lightened(.52),true,-1,true)
				c.draw_texture_rect(light,Rect2(bulb-Vector2(11,10),Vector2(22,20)),false,Color(color,.69))
		c.draw_polyline(wire,EDGE,1.7,true)
	_tube(c,Vector2(402,525),Vector2(507,529),PINK)
	_tube(c,Vector2(553,528),Vector2(663,524),BLUE)
	_motif(c,Vector2(678,520),.38,PackedVector2Array([Vector2(1378,570),Vector2(1404,546),
		Vector2(1457,531),Vector2(1462,585),Vector2(1391,645),Vector2(1375,639)]))
	c.draw_texture_rect(light,Rect2(648,474,90,83),false,Color("4594ff62"))
	for j in 2:
		var tone:=PINK if j==0 else BLUE
		c.draw_texture_rect(light,Rect2(388+82*j,645,92,49),false,Color(tone,.37))
		c.draw_line(Vector2(421+j*81,754),Vector2(450+j*81,754),Color(tone,.31),1.2)

static func doors(c:CanvasItem,light:Texture2D,area:String,x:int,bridge:int,open:bool,fixed:bool) -> void:
	var entry:=Rect2(x-31,501,62,114)
	if not open:
		var origin:=Vector2(x-11,531) if area=="subway" else Vector2(x,528)
		var width:=87. if area=="subway" else 112.
		# Bolt the mill plate directly to the wall. Neons hang from the beam,
		# inside the first arch of the old railway station.
		if area not in ["factory","scrapyard"]:
			for side:int in [-1,1]:
				c.draw_texture_rect_region(FITTINGS,Rect2(origin.x+side*width*.26-2,474,4,42),
					Rect2(1243,390,22,103),Color("717c80"))
		var tint:=tone(area,Color("ffd89c"))
		c.draw_texture_rect(light,Rect2(origin-Vector2(98,63),Vector2(196,126)),false,Color(tint,.21))
		preload("res://world/passage_signs.gd").fixture(c,area,origin,width,.84)
	elif area=="office":
		c.draw_texture_rect_region(SIGNS,Rect2(263,479,84,27),Rect2(603,358,345,111),Color("a7ccc6"))
		c.draw_texture_rect_region(FRONTS,Rect2(x-38,505,76,110),Rect2(585,130,369,350),Color("b5dbd1"))
	elif area=="club":
		c.draw_texture_rect_region(FRONTS,Rect2(x-44,503,88,112),Rect2(1137,624,264,353),Color("ddc9ac"))
	else:
		c.draw_texture_rect_region(PROPS,entry,Rect2(513,2,228,411),Color("a0b1ad"))
	if open:
		c.draw_texture_rect(light,Rect2(x-59,491,121,103),false,Color("d5c8ab24"))
	var arch:=Rect2(bridge-35,496,70,119)
	c.draw_texture_rect_region(PROPS,arch,Rect2(911,3,270,411),Color("b2bdb9"))
	if fixed:
		c.draw_texture_rect_region(preload("res://art/shop.png"),Rect2(bridge-28,506,56,108),
			Rect2(1487,286,184,439),Color("a4beb4"))
		c.draw_texture_rect_region(FRONTS,Rect2(bridge-13,504,26,4),Rect2(682,140,172,15),Color("98e1c7"))
		c.draw_texture_rect(light,Rect2(bridge-30,492,60,49),false,Color("a3d3cf3e"))
		c.draw_texture_rect(light,Rect2(bridge-47,601,94,20),false,Color("7bc9b344"))

static func showcase(c:CanvasItem,light:Texture2D,x:int,things:Array) -> void:
	# 原画柜体保持原比例。用带有锈斑的内胆盖住固定陈列，逐件摆出库存。
	_prop(c,light,Rect2(1052,11,475,332),Vector2(x,615),185,Color("c9e1dd"))
	c.draw_texture_rect_region(preload("res://art/inside.png"),Rect2(x-86,542,172,44),
		Rect2(667,65,988,695),Color("65c7c8"))
	c.draw_texture_rect(light,Rect2(x-90,525,180,64),false,Color("6bdfdc4d"))
	var slot:=0
	for item in things:
		if not SAMPLES.has(item.kind): continue
		var crop:Rect2=SAMPLES[item.kind]
		var p:=Vector2(x-34+34*slot,580)
		var size:=crop.size*minf(16./crop.size.x,22./crop.size.y)
		c.draw_texture_rect(light,Rect2(p-Vector2(15,3),Vector2(30,5)),false,Color("000409d9"))
		c.draw_texture_rect_region(PROPS,Rect2(p-Vector2(size.x*.5,size.y),size),crop,Color("c4dcd1"))
		if item.kind=="lamp":
			c.draw_texture_rect(light,Rect2(p.x-18,p.y-28,36,36),false,Color("ffbc6f50"))
		slot+=1
		if slot==3: break
	if not things.is_empty() and slot==0:
		c.draw_texture_rect_region(Art.ATLAS,Rect2(x-15,562,30,22),Art.CROPS.clue,Color("b0c2b7"))
	for post:int in [-60,54]:
		c.draw_texture_rect_region(FITTINGS,Rect2(x+post,540,6,48),Rect2(1127,151,16,113),Color("b5ded8"))
	c.draw_texture_rect(light,Rect2(x-98,525,196,47),false,Color(JADE,.35 if slot else .10))

static func storage(c:CanvasItem,light:Texture2D,area:String,x:int,empty:bool) -> void:
	var foot:=Vector2(x,614)
	c.draw_texture_rect(light,Rect2(x-63,605,126,18),false,Color("00060bda"))
	if area in ["factory","scrapyard","fringe"]:
		if empty:
			c.draw_texture_rect_region(OPENING,Rect2(x-36,566,72,48),Rect2(12,776,604,402),Color("6f7e7e"))
		else:
			var tone:=Color("d0b096") if area=="factory" else Color("a6bab9")
			c.draw_texture_rect_region(PROPS,Rect2(foot-Vector2(43,71),Vector2(86,71)),Rect2(4,873,386,329),tone)
		return
	var tint:=Color("e0c5ae") if area=="club" else Color("c3b0cc")
	var r:=Rect2(x-48,550,96,64)
	if not empty:
		c.draw_texture_rect_region(OPENING,r,Rect2(12,776,604,402),tint)
	else:
		c.draw_texture_rect_region(OPENING,Rect2(x-48,518,96,96),Rect2(12,776,604,402),tint.darkened(.28))

static func desk(c:CanvasItem,light:Texture2D,area:String,active:bool) -> void:
	var tint:=Color.WHITE if active else Color("858d8e")
	c.draw_texture_rect(light,Rect2(-137,-11,196,17),false,Color("040409e5"))
	if area=="office":
		c.draw_texture_rect_region(PROPS,Rect2(-92,-92,113,92),Rect2(5,74,410,334),tint*Color("cbcfbf"))
		if active:
			c.draw_texture_rect(light,Rect2(-89,-112,101,81),false,Color("ffd8955b"))
	elif area=="club":
		c.draw_texture_rect_region(PROPS,Rect2(-89,-61,110,61),Rect2(412,898,432,241),tint*Color("dcb89d"))
		if active: c.draw_texture_rect_region(Art.ATLAS,Rect2(-69,-65,36,16),Art.CROPS.cloth,Color("eddaac"))
	else:
		c.draw_texture_rect_region(OPENING,Rect2(-82,-102,102,102),Rect2(647,13,596,583),tint*Color("c2b4bd"))
		if active: c.draw_texture_rect(light,Rect2(-31,-106,66,64),false,Color("ffbe854b"))

static func _mill(c:CanvasItem,light:Texture2D) -> void:
	c.draw_rect(Rect2(589,487,237,124),Color("0911139f"))
	_prop(c,light,Rect2(9,355,486,320),Vector2(672,614),156,Color("b79c83"))
	c.draw_texture_rect_region(FITTINGS,Rect2(662,482,96,66),Rect2(1043,350,486,339),Color("c8ad92"))
	c.draw_line(Vector2(642,485),Vector2(642,493),EDGE,1.7)
	_cutout(c,LEDGER,Vector2(639,490),.15,PackedVector2Array([Vector2(159,840),Vector2(201,839),
		Vector2(215,866),Vector2(256,880),Vector2(294,918),Vector2(289,935),Vector2(224,961),
		Vector2(126,979),Vector2(143,935),Vector2(167,899)]))
	c.draw_texture_rect(light,Rect2(617,498,69,26),false,Color("ffc5756f"))

static func register_book(c:CanvasItem,p:Vector2,scale:float) -> void:
	_cutout(c,LEDGER,p,scale,PackedVector2Array([Vector2(32,536),Vector2(130,511),
		Vector2(132,462),Vector2(150,444),Vector2(181,442),Vector2(218,489),Vector2(276,471),
		Vector2(405,658),Vector2(368,740),Vector2(159,797),Vector2(112,764)]))

static func scale_dial(c:CanvasItem) -> void:
	_cutout(c,FITTINGS,Vector2(424,353),.46,PackedVector2Array([Vector2(522,488),Vector2(542,473),
		Vector2(573,473),Vector2(591,486),Vector2(589,500),Vector2(578,524),Vector2(567,532),
		Vector2(568,610),Vector2(550,610),Vector2(550,532),Vector2(537,527)]))
	c.draw_texture_rect_region(FITTINGS,Rect2(421,407,50,12),Rect2(525,609,101,36))

static func lever(c:CanvasItem,p:Vector2,up:bool) -> void:
	# The disconnect is bolted to the pillar of the drill press. Keep the
	# lower rail on the floor and the handle at the keeper's waist.
	var foot:=p+Vector2(13.,0.)
	for side in [-1.,1.]:
		var x:float=foot.x+side*8.
		c.draw_texture_rect_region(FRONTS,Rect2(x-2,foot.y-73,4,73),Rect2(914,652,13,113),Color("8e9393"))
		c.draw_texture_rect_region(FRONTS,Rect2(x-5,foot.y-5,10,5),Rect2(935,745,48,21),Color("908777"))
	var plate:=Rect2(foot-Vector2(15,73),Vector2(30,38))
	c.draw_texture_rect_region(FRONTS,Rect2(plate.position+Vector2(2,2),plate.size),Rect2(914,651,91,115),Color("090d10d9"))
	c.draw_texture_rect_region(FRONTS,plate,Rect2(914,651,91,115),Color("d2c4ae"))
	c.draw_set_transform(plate.get_center()-Vector2(6,1),-.59 if up else .64)
	_cutout(c,preload("res://art/locker.png"),Vector2(-5,-.5),.042,PackedVector2Array([
		Vector2(861,468),Vector2(889,403),Vector2(947,363),Vector2(1020,353),Vector2(1102,406),
		Vector2(1119,444),Vector2(1396,449),Vector2(1429,470),Vector2(1426,519),Vector2(1397,552),
		Vector2(1111,548),Vector2(1062,598),Vector2(990,620),Vector2(889,574)]))
	c.draw_set_transform(Vector2.ZERO,0.)

static func _salvage(c:CanvasItem,light:Texture2D) -> void:
	_prop(c,light,Rect2(519,386,501,277),Vector2(567,615),153,Color("adb4a0"))
	for i in 4:
		var point:=Vector2(397+i*8,479)
		var cable:=PackedVector2Array()
		for j in 25:
			var u:=j/24.
			cable.append(point+Vector2(9*u+sin(u*TAU)*4,(22+8*i)*sin(u*PI)))
		c.draw_polyline(cable,Color("161c18"),2.2,true)
		c.draw_polyline(cable,Color("686542"),.56,true)
	for x in [507,573]: c.draw_line(Vector2(x,479),Vector2(x,505),EDGE,1.6,true)
	c.draw_rect(Rect2(497,501,86,7),Color("354341"))
	c.draw_rect(Rect2(503,507,74,2),Color("c1ecc9"))
	c.draw_texture_rect(light,Rect2(485,486,104,50),false,Color("a9edb364"))
