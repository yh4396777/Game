extends RefCounted
## 借道线索在设备上。主闩拉开后始终靠边，临时借道只改变信号和可用部件。
const ThemeArt = preload("res://ui/theme.gd")
const Metal = preload("res://art/locker.png")
const Wall = preload("res://art/below_deck.png")
const Slat = preload("res://art/salvage.png")
const Harbor = preload("res://art/port.png")
const Paper = preload("res://art/terminal.png")
const Brass := Color("bc9158")
const Steel := Color("7e908d")
const Dark := Color("101b20")
const Ivory := Color("efd4a1")
const Mint := Color("8dcdb0")

static func draw(t) -> void:
	var c:Node2D=t._scene
	var s=t._s
	var trail=s.harbor.trail
	for gate in t._gates.values():
		if not trail.Routes.PAIRS.has(gate.latch): continue
		var foot:=Vector2(gate.x,765.-150.*t.Layout.floor_at(trail.at,gate))
		var ready:bool=gate.usable or trail.Routes.available(s,gate)
		var light=t.light_at(foot)
		if gate.latch=="sewer_inside":
			light.shade(c,foot,99,101,"metal")
			preload("res://world/working_passage.gd").pipe(c,foot,s.harbor.tide(s.day.day),t.crossing_pull if t.crossing_at==trail.Routes.DRAIN else 0.,gate.open)
			if gate.usable:
				var pivot:=foot+Vector2(-37,-49)
				_rod(c,pivot,pivot+(Vector2(12,-32) if gate.open else Vector2(74,0)),Brass,5.)
				c.draw_circle(pivot,3.4,Ivory,true,-1.,true)
			light.paint(c,foot,99,101,"metal")
			continue
		light.shade(c,foot,68,122,"metal")
		c.draw_set_transform(foot)
		c.draw_rect(Rect2(-35,-112,70,112),Dark)
		c.draw_texture_rect_region(Wall,Rect2(-34,-110,68,110),Rect2(1054,788,332,211),light.tint(Color("494a4a")))
		for side in [-34.,34.]:
			_rod(c,Vector2(side,-112),Vector2(side,1),Steel,5.)
		_rod(c,Vector2(-37,-112),Vector2(37,-112),Steel,6.)
		var active:=Mint if gate.open else (Ivory if ready else Color("b84b2b"))
		match gate.latch:
			"mill_inside": _cart(c,foot,ready,gate.open)
			"dorm_inside": _chute(c,gate.open,t.crossing_pull if t.crossing_at==trail.Routes.CHUTE else 0.,s.feet.x-foot.x)
			"villa_inside": _basket(c,foot,gate.open)
			"salon_inside": _service(c,ready,gate.open)
			"tower_inside": _lift(c,active,gate.open)
		# 门闩横在返回侧。借道只点亮信号，永久解锁时在左柱留下收拢的闩舌。
		if gate.latch==trail.Routes.CART and trail.opened.get(gate.latch) is String:
			_rod(c,Vector2(-29,-52),Vector2(-24,-65),Brass,6.)
			_rod(c,Vector2(-9,-2),Vector2(18,-5),Brass,4.)
			c.draw_circle(Vector2(-9,-2),2.5,Steel)
		elif gate.latch==trail.Routes.CART and not gate.usable:
			_rod(c,Vector2(-28,-53),Vector2(9,-53),Steel,4.)
			_plate(c,Rect2(4,-59,12,13),Color("af5234"))
			c.draw_circle(Vector2(10,-53),2.2,Ivory,true,-1.,true)
		elif gate.open or gate.usable:
			var pivot:=Vector2(-29,-52)
			_rod(c,pivot,pivot+(Vector2(3,-41) if gate.open else Vector2(55,0)),Brass,6.)
			c.draw_circle(pivot,3.,Ivory,true,-1.,true)
		_plate(c,Rect2(27,-78,12,22),Color("998767"))
		c.draw_circle(Vector2(33,-69),4.8,Dark,true,-1.,true)
		c.draw_circle(Vector2(33,-69),3.4,active,true,-1.,true)
		t._street._glow(c,Vector2(33,-69),28.,28.,Color(active,.64))
		c.draw_set_transform(Vector2.ZERO)
		light.paint(c,foot,68,121,"metal")

static func _rod(c:Node2D,a:Vector2,b:Vector2,tint:Color,width:float) -> void:
	var shift:=(b-a).normalized().orthogonal()*width*.29
	if shift.y>0: shift=-shift
	c.draw_line(a,b,Dark,width+1.5,true)
	c.draw_line(a,b,tint.darkened(.53),width,true)
	c.draw_line(a+shift,b+shift,tint,.86,true)

static func _plate(c:Node2D,r:Rect2,tint:Color) -> void:
	c.draw_rect(r.grow(.9),Dark)
	c.draw_texture_rect_region(Metal,r,Rect2(1138,36,261,292),tint)
	c.draw_line(r.position,Vector2(r.end.x,r.position.y),Brass,1.)
	for side in [r.position.x+2.,r.end.x-2.]:
		c.draw_circle(Vector2(side,r.position.y+2.),1.,Ivory)

static func _cradle(c:Node2D,bottom:float) -> void:
	for x in [-24.,24.]:
		_rod(c,Vector2(x,-112),Vector2(x,bottom-12),Steel,2.)
		c.draw_circle(Vector2(x,-102),6.4,Dark,true,-1.,true)
		c.draw_arc(Vector2(x,-102),5.,0.,TAU,19,Brass,1.2,true)
		c.draw_circle(Vector2(x,-102),2.,Steel,true,-1.,true)
	_plate(c,Rect2(-29,bottom-13,58,13),Color("977c61"))

static func _basket(c:Node2D,foot:Vector2,opened:bool) -> void:
	var y:=-76. if opened else -4.
	_cradle(c,y)
	for i in 4:
		var base:=y-i*6.
		c.draw_texture_rect_region(Slat,Rect2(-30,base-8,60,9),Rect2(406,129,774,224),Color("c0a884"))
	for x in [-23.,23.]:
		_rod(c,Vector2(x,y-23),Vector2(x,y),Brass,3.)
	_plate(c,Rect2(-17,y-20,34,16),Color("815f43"))
	c.draw_string(ThemeArt.FONT,Vector2(-16,y-8),"6 kg",HORIZONTAL_ALIGNMENT_CENTER,32,11,Ivory)
	if not opened:
		# 送画用的包角硬纸框。
		c.draw_set_transform(foot+Vector2(0,-28),-.1)
		c.draw_texture_rect_region(Harbor,Rect2(-16,-28,32,31),Rect2(166,402,425,389),Color("ae906d"))
		c.draw_rect(Rect2(-17,-29,34,32),Brass,false,2.)
		c.draw_set_transform(foot)

static func _chute(c:Node2D,opened:bool,pull:float,offset:float) -> void:
	var grip:=preload("res://world/working_passage.gd").grasp("trail_dorm_clinic",offset,pull)
	for x in [-21.,21.]:
		var pivot:=Vector2(x,grip.y)
		if x*grip.x>=0.: pivot.x=lerpf(x,grip.x,smoothstep(0.,.19,pull))
		var top:=Vector2(x,-112)
		var end:=Vector2(x,-15)
		_rod(c,top,pivot,Color("a77b46"),4.)
		_rod(c,pivot,end,Color("a77b46"),4.)
		for n in 21:
			var y:=-109.+n*4.6
			var at:=top.lerp(pivot,(y+112.)/(pivot.y+112.)) if y<=pivot.y else pivot.lerp(end,(y-pivot.y)/(-15.-pivot.y))
			c.draw_line(at+Vector2(-1.7,2.),at+Vector2(1.7,0),Color("c9b392"),1.,true)
	# 磨破的粗绳和手边毛刺。
	for i in 10:
		var p:=Vector2(-21,-59.+i*3.)
		c.draw_line(p,p+Vector2(-7.+sin(i)*3.,4.+cos(i)*3.),Color("b09b77"),.9,true)
	for n in 7:
		var center:=Vector2(0.,-25.-n*3.+pull*9.)
		c.draw_arc(center,21.,0.,PI,24,Color("463f34").lerp(Color("817158"),n/7.),3.1,true)
		c.draw_arc(center,21.,.25,2.76,21,Color("a69172"),.75,true)
	if opened: return
	# 挡布上留一条撕裂的缝。
	for i in range(-3,4):
		var x:=i*6.
		c.draw_line(Vector2(x,-108),Vector2(x,-72.-sin(i*5.)*5.),Color("746952").darkened(absf(sin(i))*.36),6.,true)

static func _cart(c:Node2D,foot:Vector2,ready:bool,opened:bool) -> void:
	_rod(c,Vector2(-48,0),Vector2(54,0),Steel,4.)
	c.draw_set_transform(foot+Vector2(-47. if opened else 0.,0))
	for i in [-1.,1.]:
		var p:=Vector2(i*19,-9)
		c.draw_circle(p,8.,Dark,true,-1.,true)
		c.draw_arc(p,7.,0.,TAU,21,Steel,1.5,true)
		c.draw_circle(p,3.,Brass,true,-1.,true)
	_plate(c,Rect2(-33,-36,66,22),Color("967252"))
	_rod(c,Vector2(-35,-36),Vector2(35,-36),Brass,3.)
	for x in [-24.,0.,24.]:
		_rod(c,Vector2(x,-33),Vector2(x,-15),Steel,2.)
	var handle:=Vector2(26 if ready else 7,-59)
	_rod(c,Vector2(13,-31),handle,Steel,4.)
	c.draw_circle(handle,4.,Ivory if ready else Brass,true,-1.,true)
	# 缺楔的刹车，能嵌进一截木料或铁件。
	c.draw_rect(Rect2(-16,-32,11,14),Dark)
	if ready:
		c.draw_texture_rect_region(Slat,Rect2(-15,-43,8,24),Rect2(886,512,358,455),Ivory)
	c.draw_set_transform(foot)

static func _service(c:Node2D,ready:bool,opened:bool) -> void:
	var bottom:=-64. if opened else -9.
	_cradle(c,bottom)
	var p:=Vector2(0,bottom-14)
	for i in 16:
		var a:=PI+i*PI/16.
		c.draw_arc(p,15.,a,a+.205,6,Steel.lerp(Ivory,pow(sin(a*2.),2.)),4.,true)
	_rod(c,p-Vector2(22,0),p+Vector2(22,0),Ivory,3.)
	c.draw_circle(p-Vector2(0,18),2.,Brass)
	# 夹单口和当前托单的印泥。
	if opened: return
	_plate(c,Rect2(-11,-88,22,30),Color("825f43"))
	if ready:
		c.draw_texture_rect_region(Paper,Rect2(-9,-85,18,23),Rect2(1083,200,496,557),Ivory)
		c.draw_circle(Vector2(3,-67),3.5,Color("984333"),true,-1.,true)
	_rod(c,Vector2(-8,-80),Vector2(8,-80),Brass,3.)

static func _lift(c:Node2D,active:Color,opened:bool) -> void:
	_cradle(c,-3.)
	for n in range(-2,3):
		var x:float=n*10. if not opened else -28.+(n+2)*2.
		_rod(c,Vector2(x,-17),Vector2(x,-98),Steel,2.7)
	if not opened:
		for n in 3:
			_rod(c,Vector2(-24,-93+24*n),Vector2(24,-69+24*n),Steel,2.)
	# 电缆从配电盒通向吊机，送电时三只灯芯一齐亮。
	_plate(c,Rect2(-16,-108,32,13),Color("8e897e"))
	for i in [-9.,0.,9.]: c.draw_circle(Vector2(i,-102),2.6,active,true,-1.,true)
