extends RefCounted
## 按地面中心绘制。用同一把闩的状态决定门扇、锁与碎片的位置。
const STREET = preload("res://art/street.png")
const PropLight = preload("res://world/prop_light.gd")
const QUAY = preload("res://art/foreshore.png")
const STEEL = preload("res://art/locker.png")
const TIMBER := Rect2(382,577,169,43)
const RUST := Rect2(1512,390,121,315)
const DARK := Color("0d1419")
const EDGE := Color("8ba4ac")
const BRASS := Color("ddad67")

static func draw(c: CanvasItem, foot: Vector2, kind: String, state: String, light: PropLight.Light = null, front:=true) -> void:
	if kind not in ["pipe","drain","plank","mesh","shutter"]: return
	if light==null: light = PropLight.sample()
	var size := Vector2(20,134) if kind=="pipe" else Vector2(78,50 if kind=="drain" else 115)
	var material := "stone" if kind=="drain" else ("wood" if kind=="plank" else "metal")
	light.shade(c,foot,size.x,size.y,material)
	c.draw_set_transform(foot)
	match kind:
		"pipe": _pipe(c,light)
		"drain": _drain(c,state=="flood",light)
		"plank","mesh","shutter": _door(c,kind,state,light,front)
	c.draw_set_transform(Vector2.ZERO)
	light.paint(c,foot,size.x,size.y,material)

static func _pipe(c: CanvasItem, light: PropLight.Light) -> void:
	# 弯头越过檐边，抓箍向两侧交错伸出。
	var tin := light.tint(Color.WHITE,"metal")
	var offset := light.direction.x*8.
	c.draw_line(Vector2(-offset,-132),Vector2(-offset,0),Color("15222c63"),25)
	c.draw_texture_rect_region(STREET,Rect2(-10,-138,20,138),Rect2(10,432,17,302),Color(2.1,2.25,2.32)*tin)
	c.draw_line(Vector2(offset,-133),Vector2(offset,-3),Color(light.key,.37*light.strength),1)
	c.draw_arc(Vector2(16,-130),16,PI,PI*1.5,12,Color("334450")*tin,18,true)
	c.draw_arc(Vector2(16,-130),23,PI,PI*1.5,12,EDGE*tin,1.6,true)
	c.draw_texture_rect_region(STREET,Rect2(15,-154,20,17),RUST,Color(1.26,1.41,1.48)*tin)
	c.draw_texture_rect_region(STEEL,Rect2(29,-157,7,24),Rect2(514,0,821,240),Color(1.6,1.6,1.6)*tin)
	c.draw_line(Vector2(12,-150),Vector2(29,-150),Color("657a84"),1)
	c.draw_line(Vector2(16,-153),Vector2(36,-153),EDGE,1.5)
	for y in [-155,-136]:
		c.draw_circle(Vector2(32,y),1.4,BRASS)
	for i in 6:
		var y := -8-i*24
		var side := -1 if i%2 else 1
		c.draw_line(Vector2(-16,y),Vector2(16,y),DARK,8)
		c.draw_texture_rect_region(STEEL,Rect2(-13,y-3,26,6),Rect2(514,0,821,240),Color(1.9,1.87,1.7)*tin)
		c.draw_line(Vector2(-10,y-3),Vector2(11,y-3),EDGE*tin,1.4)
		var grip := PackedVector2Array([Vector2(10*side,y),Vector2(22*side,y),Vector2(22*side,y-6)])
		c.draw_polyline(grip,DARK,6,true)
		c.draw_polyline(grip,Color("977150"),3,true)
		c.draw_line(Vector2(12*side,y-1),Vector2(21*side,y-1),BRASS,1.3)
		c.draw_circle(Vector2(-11*side,y),1.6,Color("b3ada0"))

static func _drain(c: CanvasItem, flooded: bool, light: PropLight.Light) -> void:
	# 半开的右半扇卡在铁轨内。底端留水光，涨潮时淹过可钻的缺口。
	var tin := light.tint(Color.WHITE,"metal")
	c.draw_texture_rect_region(STREET,Rect2(-39,-50,78,51),Rect2(334,160,157,78),light.tint(Color("a8b4b9"),"stone"))
	c.draw_rect(Rect2(-33,-44,66,44),DARK)
	c.draw_texture_rect_region(STREET,Rect2(-31,-41,63,41),Rect2(84,486,74,131),Color("536a79"))
	c.draw_rect(Rect2(-1,-41,32,40),Color("060b11c6"))
	for x in [-31,-24,-17,-10,-3]:
		c.draw_line(Vector2(x,-42),Vector2(x,-2),Color("49545b")*tin,4)
		var ridge:float = x+signf(light.direction.x)
		c.draw_line(Vector2(ridge,-42),Vector2(ridge,-3),EDGE*tin,1)
	for y in [-39,-8]:
		c.draw_texture_rect_region(STREET,Rect2(-33,y,33,5),Rect2(1316,355,326,21),Color(1.35,1.39,1.44)*tin)
		c.draw_rect(Rect2(-32,y,31,1),Color("85959b"))
	c.draw_line(Vector2(-2,-32),Vector2(-2,-19),BRASS,2)
	var height := 36 if flooded else 6
	c.draw_texture_rect_region(STREET,Rect2(-32,-height,64,height),Rect2(626,788,220,110),Color(.81,1.16,1.31,.83)*tin)
	for i in (10 if flooded else 3):
		var x := -30+posmod(i*17,47)
		var y := -height+i*3
		c.draw_line(Vector2(x,y),Vector2(x+12,y+1),Color("81adbe89")*tin,1,true)
	c.draw_line(Vector2(-39,1),Vector2(39,1),Color("0a1319d9"),2.)
	c.draw_line(Vector2(-33,-1),Vector2(32,-1),Color(light.ambient,.34),.85)

static func _door(c: CanvasItem, kind: String, state: String, light: PropLight.Light, front:bool) -> void:
	var smashed := state == "smash"
	var closed := state == ""
	var tin := light.tint(Color.WHITE,"metal")
	c.draw_texture_rect_region(STREET,Rect2(-39,-115,78,115),Rect2(1304,353,355,388),tin)
	c.draw_texture_rect_region(STREET,Rect2(-33,-106,66,106),Rect2(85,473,76,155),Color("435963"))
	c.draw_rect(Rect2(-32,-103,64,102),Color("070f1792"))
	c.draw_colored_polygon([Vector2(32,-104),Vector2(18,-93),Vector2(18,-19),Vector2(32,-7)],Color("24313799"))
	c.draw_colored_polygon([Vector2(-33,-8),Vector2(-20,-20),Vector2(18,-20),Vector2(32,-8)],Color("39434789"))
	c.draw_texture_rect_region(STREET,Rect2(-38,-10,76,11),Rect2(210,734,134,16))
	for x in [-37,35]:
		c.draw_line(Vector2(x,-107),Vector2(x,0),Color("61584c"),2)
		c.draw_line(Vector2(x-1,-107),Vector2(x-1,-6),Color("718089"),1)
		for y in [-95,-46,-12]:
			c.draw_circle(Vector2(x,y),1.7,Color("a39a7d"))
	if kind=="shutter":
		_shutter(c,closed,smashed,tin)
	else:
		if kind=="mesh": _mesh(c,closed,smashed,tin)
		else: _plank(c,closed,smashed,light.tint(Color.WHITE,"wood"))
		if closed and front:
			c.draw_texture_rect_region(STEEL,Rect2(10,-62,24,13),Rect2(346,260,1095,450),Color(1.6,1.5,1.35))
			c.draw_line(Vector2(22,-56),Vector2(30,-56),BRASS,1.5)
	if closed and not front:
		# 绕行回到背面，横闩伸进右门框，手柄有反复推拉的磨痕。
		c.draw_rect(Rect2(-36,-59,74,12),DARK)
		c.draw_texture_rect_region(STEEL,Rect2(-35,-58,72,9),Rect2(366,389,514,127),Color("beab8b"))
		for x in [-28,-9,31]:
			c.draw_rect(Rect2(x-3,-63,7,18),Color("4b5854"))
			c.draw_line(Vector2(x-3,-63),Vector2(x+3,-63),BRASS,1.4)
			c.draw_circle(Vector2(x,-47),1.,EDGE)
		c.draw_line(Vector2(12,-54),Vector2(12,-38),DARK,6.)
		c.draw_line(Vector2(12,-54),Vector2(12,-38),BRASS,3.)
		c.draw_circle(Vector2(12,-38),4.,Color("e6c785"),true,-1,true)
	if not closed:
		c.draw_line(Vector2(-19,-3),Vector2(21,-3),Color("f2c77eae"),1.5)
		c.draw_texture_rect_region(STEEL,Rect2(29,-59,8,9),Rect2(852,344,295,252),Color(1.7,1.7,1.55))
		if state=="pry" or smashed:
			for i in 3:
				c.draw_line(Vector2(25,-58+i*3),Vector2(35,-62+i*3),Color("edc893"),1.1,true)
	if smashed:
		for i in 5:
			var pos := Vector2(-33+i*14,-1-i%2*3)
			c.draw_line(pos,pos+Vector2(7+i,2-i%3*2),Color("946748") if kind=="plank" else EDGE,3,true)

static func _shutter(c: CanvasItem, closed: bool, smashed: bool, tin: Color) -> void:
	var rows := 12 if closed else (4 if smashed else 2)
	for i in rows:
		var y := -106+i*8
		var width := 66 if not smashed or i==0 else 63-i*6
		c.draw_texture_rect_region(STREET,Rect2(-33,y,width,8),Rect2(1501,433+18*i,133,18),Color(1.45,1.63,1.67)*tin)
		c.draw_rect(Rect2(-33,y,width,1),EDGE*tin)
		c.draw_rect(Rect2(-33,y+7,width,1),DARK)
	if smashed:
		for n in 3:
			var a := Vector2(8+n*8,-91-n*5)
			var b := Vector2(31,-46+n*15)
			c.draw_line(a,b,Color("4e5f65"),6,true)
			c.draw_line(a,b,EDGE,1,true)
	else:
		var lip := -106+rows*8
		c.draw_rect(Rect2(-33,lip,66,6),Color("465055"))
		c.draw_rect(Rect2(-11,lip-5,22,8),DARK)
		c.draw_rect(Rect2(-9,lip-4,18,3),BRASS)

static func _mesh(c: CanvasItem, closed: bool, smashed: bool, tin: Color) -> void:
	var width := 64 if closed else (25 if smashed else 13)
	c.draw_texture_rect_region(STREET,Rect2(-32,-105,width,99),RUST,Color("80889182"))
	for x in range(-32,width-31,6):
		c.draw_rect(Rect2(x,-105,1,99),Color("70818b")*tin)
	for y in range(-106,-7,8):
		c.draw_rect(Rect2(-32,y,width,1),Color("7e8a8f")*tin)
	c.draw_rect(Rect2(-32,-105,width,99),Color("675c50"),false,3)
	if smashed:
		for i in 7:
			var pos := Vector2(-9,-86+i*10)
			c.draw_line(pos,pos+Vector2(7+i%3*4,-7+i%2*12),EDGE,1.6,true)
	else:
		c.draw_line(Vector2(-31,-101),Vector2(width-32,-10),Color("705b42"),3,true)

static func _plank(c: CanvasItem, closed: bool, smashed: bool, wood: Color) -> void:
	var width := 64 if closed else (28 if smashed else 15)
	c.draw_texture_rect_region(STREET,Rect2(-32,-106,width,101),Rect2(219,530,119,197),Color(1.38,1.39,1.26)*wood)
	for i in 4:
		var y := -91+i*23
		var length := width if not smashed else 29+i%3*6
		c.draw_texture_rect_region(QUAY,Rect2(-32,y,length,11),TIMBER,Color(1.85,1.63,1.38)*wood)
		c.draw_circle(Vector2(-27,y+4),1.4,EDGE)
		if smashed:
			var end := -32+length
			c.draw_colored_polygon([Vector2(end,y),Vector2(end+9,y+4),Vector2(end+1,y+5),Vector2(end+4,y+9),Vector2(end,y+11)],Color("b78c5a"))
		else: c.draw_circle(Vector2(-37+length,y+4),1.4,EDGE)
