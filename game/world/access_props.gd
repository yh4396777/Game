extends RefCounted
## 按地面中心绘制。用同一把闩的状态决定门扇、锁与碎片的位置。
const STREET = preload("res://art/street.png")
const PropLight = preload("res://world/prop_light.gd")
const QUAY = preload("res://art/foreshore.png")
const STEEL = preload("res://art/locker.png")
const Gate = preload("res://ui/gate_iron.gd")
const RUST := Rect2(1512,390,121,315)
const DARK := Color("0d1419")
const EDGE := Color("8ba4ac")
const BRASS := Color("ddad67")

static func draw(c: CanvasItem, foot: Vector2, kind: String, state: String, light: PropLight.Light = null, front:=true, id:="") -> void:
	if kind not in ["pipe","drain","plank","mesh","shutter"]: return
	if light==null: light = PropLight.sample()
	var size := Vector2(20,134) if kind=="pipe" else Vector2(78,50 if kind=="drain" else 115)
	var material := "stone" if kind=="drain" else ("wood" if kind=="plank" else "metal")
	light.shade(c,foot,size.x,size.y,material)
	c.draw_set_transform(foot)
	match kind:
		"pipe": _pipe(c,light)
		"drain": _drain(c,state=="flood",light)
		"plank","mesh","shutter": _door(c,kind,state,light,front,id)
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

static func _door(c: CanvasItem, kind: String, state: String, light: PropLight.Light, front:bool,id:String) -> void:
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
	if not Gate.DOORS.has(id): return
	if closed:
		# 走近看到的正是这一段。门框保持原高，裂口和把手在腰间。
		var d:Dictionary=Gate.DOORS[id]
		var patch:=Rect2(-32,-105,65,102)
		var metal:=Color(1.52,1.49,1.39)*tin
		var tone:=light.tint(Color(1.26,1.27,1.26),"wood" if kind=="plank" else "metal")
		if kind=="mesh":
			# 上下沿使用与门闩同一幅网格布，交替折返 UV，网目接在同一根铁丝上。
			patch=Rect2(-32,-78,65,54)
			for side in [-1.,1.]:
				var v:=0. if side<0 else 1.
				var rib:=.117
				if side<0.: rib=.175 if id=="trestle" else .069
				for n in 3:
					var ay:float=patch.position.y-(n+1)*9. if side<0. else patch.end.y+n*7.
					var by:=ay+(9. if side<0. else 7.)
					var uv:=Vector2(v-side*rib,v)
					if (n%2==0)!=(side<0.): uv=Vector2(uv.y,uv.x)
					c.draw_polygon([Vector2(-32,ay),Vector2(33,ay),Vector2(33,by),Vector2(-32,by)],
						[tone.darkened(.12*n)],[Vector2(0,uv.x),Vector2(1,uv.x),Vector2(1,uv.y),Vector2(0,uv.y)],d.face)
		var y:float=patch.position.y+patch.size.y*d.y/900.
		c.draw_texture_rect(d.face,patch,false,tone)
		for sill in [-104,-7]:
			c.draw_texture_rect_region(Gate.STOCK,Rect2(-32,sill,65,5),Gate.IRON,tin)
		c.draw_texture_rect_region(Gate.STOCK,Rect2(-14,y-1,47,5),Gate.BAR,Color("171914c8"))
		c.draw_texture_rect_region(Gate.STOCK,Rect2(-14,y-3,47,5),Gate.BAR,metal)
		for x in [-10,21]:
			c.draw_texture_rect_region(Gate.STOCK,Rect2(x-2.5,y-8,5,16),Gate.GUIDE,metal)
		c.draw_texture_rect_region(Gate.STOCK,Rect2(27,y-8,8,16),Gate.KEEPER,metal)
		if front:
			c.draw_texture_rect_region(Gate.STOCK,Rect2(12,y-4,4,8),Gate.KEEPER,metal)
			c.draw_line(Vector2(12,y+2),Vector2(16,y+2),BRASS,1.5)
		else:
			c.draw_texture_rect_region(Gate.STOCK,Rect2(3,y-2,9,23),Gate.KNOB,metal)
			c.draw_arc(Vector2(7.4,y+16.),3.4,PI,PI*1.56,8,Color("ffe3a4"),1.4,true)
	else:
		_open_leaf(c,id,kind,smashed,tin)
		c.draw_line(Vector2(-19,-3),Vector2(21,-3),Color("f2c77eae"),1.5)
		if not smashed: c.draw_texture_rect_region(Gate.STOCK,Rect2(28,-63,8,16),Gate.KEEPER,Color(1.7,1.7,1.55)*tin)
		if state=="pry":
			c.draw_line(Vector2(26,-56),Vector2(32,-58),Color("c8a477"),1.2,true)
		elif smashed:
			for x in [29,34]:
				for y in [-61,-49]:
					c.draw_circle(Vector2(x,y),1.7,Color("201611"),true,-1.,true)
					c.draw_arc(Vector2(x,y),1.7,.2,2.3,7,Color("bb845b"),.9,true)
	if smashed:
		for i in 5:
			var pos := Vector2(-33+i*14,-1-i%2*3)
			c.draw_line(pos,pos+Vector2(7+i,2-i%3*2),Color("946748") if kind=="plank" else EDGE,3,true)

# 卷闸从下面卷起。左右门扇打开时门缘还留在左边，撞坏的才露出断处。
static func _open_leaf(c:CanvasItem,id:String,kind:String,smashed:bool,tin:Color)->void:
	var d:Dictionary=Gate.DOORS[id]
	var face:Texture2D=d.face
	var tint:=tin*Color(1.37,1.39,1.40)
	if kind=="shutter":
		var height:=31. if smashed else 17.
		var source:=Rect2(0.,568. if smashed else 805.,1408.,353. if smashed else 124.)
		c.draw_texture_rect_region(face,Rect2(-32,-105,65,height),source,tint)
		c.draw_texture_rect_region(Gate.STOCK,Rect2(-32,-107+height,65,4),Gate.IRON,tin)
		if smashed:
			c.draw_polygon([Vector2(4,-77),Vector2(29,-69),Vector2(27,-63),Vector2(1,-73)],
				[tint],[Vector2(.51,.846),Vector2(.94,.846),Vector2(.94,.921),Vector2(.51,.921)],Gate.STOCK)
		return
	var width:=23. if smashed else 13.
	var sample:=width/65.*face.get_width()
	var src:=Rect2(d.seam/1600.*face.get_width()-sample,0.,sample,face.get_height())
	c.draw_texture_rect_region(face,Rect2(-32,-105,width,102),src,tint)
	var edge:=-32.+width
	c.draw_texture_rect_region(Gate.STOCK,Rect2(edge-13,-65,14,5),Gate.BAR,tint)
	c.draw_texture_rect_region(Gate.STOCK,Rect2(edge-11,-70,5,15),Gate.GUIDE,tint)
	if not smashed: return
	var timber:=kind=="plank"
	var object:=Gate.TIMBER if timber else Gate.IRON
	var y:=-36. if timber else -32.
	c.draw_texture_rect_region(Gate.STOCK,Rect2(edge-16,y,25,8),object,tint)
	for i in 4:
		var p:=Vector2(edge+2,y+i*2)
		c.draw_line(p,p+Vector2(10-i,sin(i*2.)*5.),Color("c49867") if timber else EDGE,1.35,true)
