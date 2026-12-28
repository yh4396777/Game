extends RefCounted
## 所有坐标都以低层楼面为零。踏鼻、货台与楼梯出口在相邻楼面收口。
const PropLight = preload("res://world/prop_light.gd")
const Access = preload("res://world/access_props.gd")
const Walk = preload("res://art/gangway.png")
const Dock = preload("res://art/apron.png")
const Mill = preload("res://art/harbor_fittings.png")
const Steel = preload("res://art/harbor_props.png")
const Boards = preload("res://art/salvage.png")
const Canvas = preload("res://art/wardrobe.png")
const Lamps = preload("res://art/harbor_furniture.png")
const ThemeArt = preload("res://ui/theme.gd")
const GIRDER := Rect2(115,303,412,56)
const RAIL := Rect2(97,110,414,18)
const PLANK := Rect2(203,156,745,115)
const STRIPE := Rect2(534,796,51,147)
const INK := Color("161d24")
const STEEL := Color("839497")
const BRASS := Color("c89455")
const BELT := Vector2(0,-43)
const CAB_RAIL := 67.
const MAT := Vector2(36,0)

## 传给三维骨架的也是这里实际画出的承重面和把手。坐标原点是下层通路脚点。
static func incline(progress:float) -> Vector2:
	return Vector2(76,0).lerp(Vector2(-76,-150),progress)

static func cab(progress:float) -> Vector2:
	return Vector2(0,-150.*progress)

static func handle(facing:int,progress:float) -> Vector2:
	return cab(progress)+Vector2(20*facing,-CAB_RAIL)

static func rung(i:int) -> Vector2:
	return Vector2(16 if i%2==0 else -16,-8-24*i)

static func footrest(i:int) -> Vector2:
	var p:=rung(i)
	return Vector2(signf(p.x)*14.,p.y-3.)

static func spiral(p:float) -> Vector2:
	return Vector2(cos(p*3.*PI)*52.,-150.*p)

static func banister(i:int) -> Vector2:
	return Vector2(cos(i*PI/10.)*62.,-52.-5.*i)

static func spiral_grip(p:float,dir:int) -> Vector2:
	# 手指沿折成三十段的钢管滑行。转角处同样落在实体杆上。
	var section:=clampf(30.*p+dir*.45,0.,30.)
	var i:=mini(29,floori(section))
	return banister(i).lerp(banister(i+1),section-i)

static func belt_grip(progress:float) -> Vector2:
	return incline(minf(1.,progress+.115))+BELT

static func draw(c: Node2D, kind: String, foot: Vector2, light, age: float, progress: float) -> void:
	var lit: PropLight.Light = PropLight.sample() if light==null else light
	var iron := lit.tint(Color(1.15,1.18,1.22),"metal")
	var timber := lit.tint(Color(1.02,1.04,1.06))
	var variation := posmod(floori(foot.x/30.),3)
	# 减弱动态只停空转中的扶梯。实际承载人物的踏板仍要随脚移动。
	var clock := 0. if ThemeArt.reduced and (progress<=0. or progress>=1.) else age
	if kind=="pipe": Access.draw(c,foot,"pipe","",lit)
	c.draw_set_transform(foot)
	match kind:
		"pipe":
			_landing(c,0,iron)
			_beam(c,Vector2(-14,-146),Vector2(17,-146),7,iron)
			for x in [-19,19]:
				_rail(c,Vector2(x,-150),Vector2(x,-228),iron)
				_rail(c,Vector2(x,-228),Vector2(x*1.45,-228),iron)
			# 原有六道铸铁管箍外侧加防滑踏片，上方接到露台的两根扶杆。
			for i in 10:
				var p:=rung(i)
				var dx:=Vector2(signf(p.x),0)
				if i<6:
					var shoe:=footrest(i)
					_beam(c,shoe-dx*5.,shoe+dx*7.,3.,iron,RAIL)
					c.draw_line(shoe-dx*4.,shoe+dx*6.,Color("a39679"),1.2)
				else:
					_beam(c,p+dx*3.,p-dx*6.,5.,iron)
					_beam(c,p-dx*6.,p-dx*6.+Vector2.UP*5.,4.,iron)
				c.draw_line(p-dx*4.,p+dx*4.,Color("976e44"),2.6,true)
				c.draw_line(p-dx*4.+Vector2.UP,p+dx*4.+Vector2.UP,BRASS,1.,true)
		"lift":
			_lift(c,lit,iron,clampf(progress,0.,1.))
		"spiral":
			_landing(c,-52,iron)
			_spiral(c,lit,iron)
		"drop":
			_drop(c,lit,iron,timber,variation)
		"heap","escalator","steps":
			_landing(c,-76,iron)
			if kind=="heap": _heap(c,lit,iron,timber,variation)
			elif kind=="escalator":
				_escalator(c,lit,iron,clock)
				if progress>0. and progress<1.:
					_beam(c,incline(1.)+BELT,incline(0.)+BELT,6.,iron.darkened(.32),RAIL)
			else: _steps(c,lit,iron,timber)
	c.draw_set_transform(Vector2.ZERO)

## 朝镜头的部分在角色之后单独投影。轿厢前门系链，扶梯沿玻璃边压一道扶手。
static func foreground(c: Node2D, kind: String, foot: Vector2, light, progress: float) -> void:
	if kind not in ["lift","escalator","spiral"]: return
	var lit: PropLight.Light = PropLight.sample() if light==null else light
	var iron := lit.tint(Color("aeb9ba"),"metal")
	c.draw_set_transform(foot)
	match kind:
		"lift":
			var y := cab(clampf(progress,0.,1.)).y
			for x in [-35,35]:
				_beam(c,Vector2(x,y),Vector2(x,y-44),4,iron,RAIL)
				c.draw_circle(Vector2(x,y-44),2.5,Color("775837"))
			c.draw_texture_rect_region(Walk,Rect2(-35,y-45,70,16),Rect2(735,171,291,66),iron)
			_beam(c,Vector2(-43,y+4),Vector2(43,y+4),10,iron)
			c.draw_line(Vector2(-36,y),Vector2(36,y),Color("ad9572"),1.5)
			for i in 8:
				c.draw_line(Vector2(-40+10*i,y+1),Vector2(-35+10*i,y+7),Color("9c7842"),3,true)
		"spiral":
			_spiral_rail(c,iron,true)
		"escalator":
			var low := incline(0.)
			var high := incline(1.)
			var rail := BELT
			c.draw_colored_polygon([high,low,low+rail,high+rail],Color("4e696938"))
			for i in 5:
				var post := low.lerp(high,i/4.)
				_rail(c,post,post+rail,iron)
			# 手心扣在带上，近侧仅露出指节，松手后扶手重新遮住人物。
			var span:=3.6*smoothstep(.055,.105,progress)*smoothstep(.055,.12,1.-progress)
			if span>.01:
				var grip:=belt_grip(progress)
				var margin:=(low-high).normalized()*span
				_beam(c,high+rail,grip-margin,6.,iron,RAIL)
				_beam(c,grip+margin,low+rail,6.,iron,RAIL)
			else:
				_beam(c,high+rail,low+rail,6.,iron,RAIL)
			for p in [low,high]:
				var side := 1. if p==low else -1.
				c.draw_arc(p+rail+Vector2(0,12),12,-PI*.5,PI*.5 if side>0 else -1.5*PI,14,Color("252f33"),5.,true)
				c.draw_circle(p+rail+Vector2(0,12),3.,Color("88ae98"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)

# 实际锈钢、旧木板和铁轨的纹理沿杆件铺开。短于一个像素的绳段并入挂点。
static func _beam(c: Node2D, a: Vector2, b: Vector2, width: float, tone: Color,
		region := GIRDER, atlas: Texture2D = Walk) -> void:
	if a.distance_squared_to(b)<1.: return
	var n := (b-a).normalized().orthogonal()*(width*.5)
	var uv0 := region.position/atlas.get_size()
	var uv1 := region.end/atlas.get_size()
	var corners := PackedVector2Array([a+n,b+n,b-n,a-n])
	var uv := PackedVector2Array([uv0,Vector2(uv1.x,uv0.y),uv1,Vector2(uv0.x,uv1.y)])
	c.draw_polygon(corners,PackedColorArray([tone]),uv,atlas)

static func _rail(c: Node2D, a: Vector2, b: Vector2, iron: Color) -> void:
	_beam(c,a,b,4.,iron,RAIL)
	for p in [a,b]:
		c.draw_circle(p,2.3,INK,true,-1,true)
		c.draw_circle(p+Vector2(-.3,-.55),1.35,STEEL,true,-1,true)

static func _landing(c: Node2D, x: float, iron: Color) -> void:
	_beam(c,Vector2(x-38,-146),Vector2(x+38,-146),9.,iron)
	c.draw_line(Vector2(x-31,-150),Vector2(x+31,-150),STEEL,1.25)
	for side in [-1,1]:
		var a := Vector2(x+34*side,-150)
		_rail(c,a,a-Vector2(0,39),iron)
		c.draw_texture_rect_region(Mill,Rect2(a-Vector2(3,37),Vector2(6,13)),STRIPE)

static func _steps(c: Node2D, light: PropLight.Light, iron: Color, wood: Color) -> void:
	light.shade(c,Vector2(65,0),61,52,"metal")
	# 原梯的首末踏板中心约在图集的 (501,530) 和 (1052,959)。
	c.draw_texture_rect_region(Walk,Rect2(-95,-194,191,198),Rect2(432,405,691,566),iron)
	for i in 13:
		var at := incline(1.-i/12.)
		if i%3==1: _beam(c,at-Vector2(12,-1),at+Vector2(14,1),4.,wood,PLANK,Boards)
		c.draw_line(at-Vector2(12,0),at+Vector2(12,0),Color(light.key,.45),1.)
	_beam(c,Vector2(60,1),Vector2(95,1),4.,iron)

static func _escalator(c: Node2D, light: PropLight.Light, iron: Color, clock: float) -> void:
	var low := incline(0.)
	var high := incline(1.)
	light.shade(c,low,74,64,"metal")
	_beam(c,high+Vector2(-7,12),low+Vector2(-24,-7),21.,iron)
	for i in 16:
		var t := (i+fposmod(clock*3.,1.))/16.
		var p := incline(t)
		var reveal := minf(1.,minf(t,1.-t)*25.)
		var extent := Vector2(11.*reveal,0)
		_beam(c,p-extent,p+extent,8.*reveal,iron)
		c.draw_line(p-extent,p+extent,Color("a3b3ad"),1.1)
		c.draw_line(p+extent-Vector2(3,0),p+extent,BRASS,1.8)
	for p in [low,high]:
		_beam(c,p-Vector2(20,-2),p+Vector2(20,2),6,iron)

static func _lift(c: Node2D, light: PropLight.Light, iron: Color, travel: float) -> void:
	var base := cab(travel).y
	var weight := -236.+travel*150.
	light.shade(c,Vector2.ZERO,105,176,"metal")
	for side in [-1,1]:
		var x: float = side*47.
		_beam(c,Vector2(x,-274),Vector2(x,1),12.,iron)
		_beam(c,Vector2(x-11,0),Vector2(x+11,0),5,iron)
		_beam(c,Vector2(x,-238),Vector2(x-side*23,-271),6.,iron)
		c.draw_line(Vector2(x-side*5,-268),Vector2(x-side*5,-5),Color("687778"),1.25)
	_beam(c,Vector2(-62,-275),Vector2(62,-275),13.,iron)
	for x in [-31.,31.]:
		c.draw_line(Vector2(x,-266),Vector2(x,base-66),Color("716251"),2.5,true)
		c.draw_line(Vector2(x-1,-264),Vector2(x-1,base-66),Color("a69473"),.85,true)
		c.draw_circle(Vector2(x,-266),8,INK,true,-1,true)
		c.draw_circle(Vector2(x,-266),6,BRASS,false,1.2,true)
		var axle := Vector2.from_angle(travel*15.)*5.
		c.draw_line(Vector2(x,-266)-axle,Vector2(x,-266)+axle,STEEL,2,true)
	c.draw_line(Vector2(39,-268),Vector2(58,-268),Color("827762"),2)
	c.draw_line(Vector2(58,-268),Vector2(58,weight),Color("827762"),2)
	c.draw_texture_rect_region(Steel,Rect2(52,weight,12,39),Rect2(917,9,66,394),iron)
	# 敞开的装卸口始终停在角色的脚下，配重反向移动。
	c.draw_texture_rect_region(Steel,Rect2(-35,base-64,70,63),Rect2(563,44,127,183),Color("9d9e92"))
	for side in [-1,1]:
		var a := Vector2(side*36,base)
		_beam(c,a,a-Vector2(0,67),6,iron)
		c.draw_texture_rect_region(Mill,Rect2(a-Vector2(3,52),Vector2(6,34)),STRIPE)
	_beam(c,Vector2(-39,base-CAB_RAIL),Vector2(39,base-CAB_RAIL),7,iron)
	for side in [-1,1]:
		var grip:=handle(side,travel)
		c.draw_line(grip-Vector2(8,0),grip+Vector2(8,0),INK,5.)
		c.draw_line(grip-Vector2(7,0),grip+Vector2(7,0),Color("846344"),3.)
		for i in [-6,-3,0,3,6]:
			c.draw_line(grip+Vector2(i,-1),grip+Vector2(i+1,1),BRASS,1.,true)
	var lamp := Vector2(0,base-59)
	c.draw_circle(lamp,8,Color("ffb45029"),true,-1,true)
	c.draw_circle(lamp,3.4,Color("ffda89"),true,-1,true)
	light.paint(c,Vector2(0,base),76,69,"metal")

static func _spiral(c: Node2D, light: PropLight.Light, iron: Color) -> void:
	light.shade(c,Vector2.ZERO,93,108,"metal")
	_beam(c,Vector2(-23,0),Vector2(23,0),7,iron)
	# 先画背面的踏板，再立中柱，最后收前侧的栏杆。每半圈升高 50。
	for front in [false,true]:
		if front: _beam(c,Vector2(0,-186),Vector2.ZERO,12,iron)
		var tone := iron if front else iron.darkened(.38)
		for i in 30:
			var a := i*PI/10.
			var b := (i+1)*PI/10.
			if (sin((a+b)*.5)>0.)!=front: continue
			var p := spiral(i/30.)
			_beam(c,Vector2(0,p.y),p,5.,tone)
			c.draw_line(p-Vector2(5,0),p+Vector2(5,0),Color(STEEL,.8 if front else .41),1.1)
	_spiral_rail(c,iron.darkened(.55),false)

static func _spiral_rail(c: Node2D, iron: Color, front: bool) -> void:
	for i in 30:
		var a := i*PI/10.
		var b := (i+1)*PI/10.
		if (sin((a+b)*.5)>0.)!=front: continue
		_beam(c,banister(i),banister(i+1),3.3,iron,RAIL)
		if i%2==0: _beam(c,spiral(i/30.),banister(i),2.75,iron,RAIL)
		if i==29: _beam(c,spiral(1.),banister(30),2.75,iron,RAIL)

static func _heap(c: Node2D, light: PropLight.Light, iron: Color, timber: Color, variation: int) -> void:
	light.shade(c,Vector2(-7,0),177,120)
	c.draw_texture_rect_region(Dock,Rect2(-111,-152,111,103),Rect2(16,584,480,383),timber)
	match variation:
		0:
			c.draw_texture_rect_region(Mill,Rect2(-102,-92,156,95),Rect2(519,382,505,282),iron)
			c.draw_texture_rect_region(Dock,Rect2(8,-57,94,60),Rect2(492,199,534,284),timber)
			c.draw_texture_rect_region(Steel,Rect2(-56,-83,77,53),Rect2(1,877,391,320),iron)
		1:
			c.draw_texture_rect_region(Dock,Rect2(-106,-104,148,107),Rect2(16,584,480,383),timber*Color("88a1bd"))
			c.draw_texture_rect_region(Access.QUAY,Rect2(5,-63,86,66),Rect2(12,518,631,490),timber)
			c.draw_texture_rect_region(Dock,Rect2(-37,-104,51,86),Rect2(517,605,178,348),timber)
		2:
			c.draw_texture_rect_region(Mill,Rect2(-114,-112,161,114),Rect2(6,350,491,330),iron*Color("b9ae8e"))
			c.draw_texture_rect_region(Dock,Rect2(5,-51,97,52),Rect2(492,199,534,284),timber)
			c.draw_texture_rect_region(Steel,Rect2(-31,-67,77,69),Rect2(1,877,391,320),iron*Color("a37765"))
	for i in 6:
		var at := incline(i/6.)
		_beam(c,at-Vector2(18,0),at+Vector2(15,-3+3*(i%3)),6.,timber,PLANK,Boards)
		c.draw_circle(at+Vector2(7,0),1.2,STEEL)

static func _sack(c: Node2D, base: Vector2, width: float, h: float, tint: Color) -> void:
	var shape := PackedVector2Array()
	var uv := PackedVector2Array()
	var shades:=PackedColorArray()
	# 布袋沿两股麻绳收腰，底部压暗。落脚垫上沿仍在 MAT 的承重线上。
	for i in 48:
		var v := Vector2.from_angle(TAU*i/48.)
		var p := Vector2(signf(v.x)*pow(absf(v.x),.62),signf(v.y)*pow(absf(v.y),.72))
		var pinch:=exp(-pow((absf(p.x)-.54)*8.,2.))
		shape.append(base+Vector2(p.x*width*.5,(p.y*(1.-.12*pinch)-1.)*h*.5))
		uv.append((Vector2(387,304)+p*Vector2(184,222))/Canvas.get_size())
		shades.append(tint.darkened(.29+.24*p.y+.10*p.x+.14*pinch))
	c.draw_polygon(shape,shades,uv,Canvas)
	shape.append(shape[0])
	c.draw_polyline(shape,Color("0c101692"),1.2,true)
	for side in [-1.,1.]:
		var x:float=side*width*.27
		var cord:=PackedVector2Array()
		for i in 9:
			var u:=i/8.
			cord.append(base+Vector2(x+sin(u*PI)*side*1.25,lerpf(-h*.94,-h*.07,u)))
		c.draw_polyline(cord,Color("251d17b9"),2.1,true)
		c.draw_polyline(cord,Color("827058"),.95,true)
	c.draw_line(base-Vector2(width*.21,h*.95),base+Vector2(width*.19,-h*.92),Color("c7a57a5a"),.8,true)

static func _drop(c: Node2D, light: PropLight.Light, iron: Color, timber: Color, variation: int) -> void:
	light.shade(c,Vector2(35,0),113,48,"wood")
	for x in [-34,50]:
		_rail(c,Vector2(x,-151),Vector2(x,-188),iron)
		_beam(c,Vector2(x-5,-146),Vector2(x+6,-146),9,iron)
		c.draw_texture_rect_region(Mill,Rect2(x-4,-183,8,26),STRIPE)
	c.draw_texture_rect_region(Dock,Rect2(-51,-148,34,52),Rect2(250,240,72,135),timber)
	var dye: Color = [Color(1.1,1.09,1.06),Color(.87,1.09,1.24),Color(1.19,.96,.82)][variation]
	var cloth := timber*dye
	_sack(c,Vector2(4,1),51,24,cloth)
	_sack(c,Vector2(62,1),69,28,cloth.darkened(.23))
	_sack(c,Vector2(0,-18),45,19,cloth)
	match variation:
		0: c.draw_texture_rect_region(Dock,Rect2(59,-20,40,21),Rect2(488,357,185,118),timber)
		1:
			_sack(c,Vector2(71,-23),41,15,cloth.darkened(.14))
			c.draw_texture_rect_region(Dock,Rect2(-13,-28,32,30),Rect2(21,614,196,328),timber)
		2:
			c.draw_texture_rect_region(Dock,Rect2(65,-41,25,44),Rect2(252,240,73,129),timber)
			_sack(c,Vector2(15,-1),62,15,cloth.lightened(.15))
	# 后排堆袋前单独铺一张压实的旧垫。上缘与实际落脚楼面重合。
	_sack(c,MAT+Vector2(0,8),69,8,cloth.darkened(.19))
	c.draw_line(MAT-Vector2(25,0),MAT+Vector2(25,0),Color("98805f"),1.1)

# 背架从地面承重，铆接斜撑托住上方短廊。梯口挂一盏旧搪瓷灯。
static func _gallery(c: Node2D, iron: Color) -> void:
	var old := iron.darkened(.27)
	c.draw_texture_rect_region(Steel,Rect2(-37,-116,74,116),Rect2(918,8,257,402),old)
	for side in [-1,1]:
		var x: float = side*36.
		_beam(c,Vector2(x,0),Vector2(x,-118),10,iron)
		_beam(c,Vector2(x,-73),Vector2(side*60,-115),8,iron)
		_beam(c,Vector2(x-9,-2),Vector2(x+9,-2),5,old)
		for y in [-9,-66,-109]:
			c.draw_circle(Vector2(x,y),2.,INK)
			c.draw_circle(Vector2(x-.5,y-.5),1.15,Color("877864"))
		# 中间空出检修梯的出口，两翼延伸至栈道的立柱。
		var size := Vector2(40,46)
		var left := -64. if side<0 else 24.
		c.draw_texture_rect_region(Walk,Rect2(Vector2(left,-157),size),Rect2(85,105,229,222),iron)
	_beam(c,Vector2(-64,-113),Vector2(64,-113),12,iron)
	_beam(c,Vector2(-63,-116),Vector2(63,-116),3,iron,RAIL)
	_beam(c,Vector2(-58,-119),Vector2(-58,-170),4,old,RAIL)
	_beam(c,Vector2(-59,-169),Vector2(-35,-169),4,iron,RAIL)
	c.draw_circle(Vector2(-40,-151),18,Color("efa55a15"),true,-1,true)
	c.draw_circle(Vector2(-40,-151),11,Color("e9ac642b"),true,-1,true)
	c.draw_texture_rect_region(Lamps,Rect2(-52,-169,24,25),Rect2(607,342,322,330),Color("f6debc"))

## 换景爬梯接在栈桥的检修口。向下只露扶手和井内上面几级。
static func gate(c: Node2D, foot: Vector2, up: bool, light) -> void:
	var lit: PropLight.Light = PropLight.sample() if light==null else light
	var iron := lit.tint(Color("b6aca1"),"metal")
	lit.shade(c,foot,84 if up else 70,154 if up else 42,"metal")
	c.draw_set_transform(foot)
	var height := 152. if up else 41.
	if up:
		_gallery(c,iron)
	else:
		c.draw_colored_polygon([Vector2(-30,-9),Vector2(30,-9),Vector2(40,7),Vector2(-40,7)],Color("0e161d"))
		_beam(c,Vector2(-40,7),Vector2(40,7),6,iron)
		for side in [-1,1]: _beam(c,Vector2(30*side,-9),Vector2(40*side,7),5,iron)
		c.draw_texture_rect_region(Steel,Rect2(-33,-24,66,14),Rect2(923,12,250,41),iron)
	for x in [-19,19]:
		_beam(c,Vector2(x,-height),Vector2(x,1),6,iron)
		_beam(c,Vector2(x-6,0),Vector2(x+6,0),5,iron)
		c.draw_arc(Vector2(x+signf(x)*6,-height),6,PI,TAU,12,Color("555452"),3,true)
		_beam(c,Vector2(x+signf(x)*12,-height),Vector2(x+signf(x)*12,-height+29),4,iron,RAIL)
	for n in (9 if up else 2):
		var y := -10.-n*13.
		_beam(c,Vector2(-20,y),Vector2(20,y),4.5,iron)
		var wear := -10. if n%2==0 else 2.
		c.draw_line(Vector2(wear,y-1),Vector2(wear+8,y-1),Color("9c8267"),1.2)
	c.draw_set_transform(Vector2.ZERO)
