extends RefCounted
## 只画壳体。轴、锁扣与纸翼都相对拖动后的窗口定位，不持有物品或会话。
const T = preload("res://ui/theme.gd")
const Iron = preload("res://ui/ironwork.gd")
const PLATE = Iron.PLATE
const RAIN = preload("res://art/trunk.png")
const PAPER = preload("res://art/lunch.png")
const FITTINGS = preload("res://art/opening_objects.png")
const METAL := Rect2(516,0,830,268)
const WET := Rect2(184,308,536,496)
const KRAFT := Rect2(830,58,582,886)
const BOLT := Rect2(137,887,60,30)
const DURATION := {"locker":.52, "safe":.89, "parcel":.65, "bin":.44}
const ENAMEL := {"locker":Color(.94,1.44,1.57), "safe":Color(1.1,1.15,1.28), "bin":Color(1.65,1.99,1.58)}
const CREAM := Color("e6d6b4")
const BLACK := Color("070b0b")

static func on_grip(kind: String, p: Vector2, size: Vector2, f: float) -> bool:
	var uv := p/size
	match kind:
		"safe": return f<.4 and p.distance_to(size*Vector2(.37,.5))<minf(size.x*.22,size.y*.32)
		"locker":
			var offset := (p-size*Vector2(.605,.495)).rotated(-smoothstep(0.,.28,f)*.87)
			return f<.28 and Rect2(-15,-20,minf(size.x,size.y)*.31+20,40).has_point(offset)
		"bin":
			var reach := .87*cos(1.89*smoothstep(.01,.88,f))
			return f<.39 and absf(uv.y-reach)<.079 and absf(uv.x-.5)<.2
		"parcel": return f<.32 and absf(uv.x-.5)<.065 and uv.y<1.-smoothstep(0.,.35,f)
	return false

static func body(c: CanvasItem, kind: String, box: Rect2, area: Rect2, tint: Color) -> void:
	var r := box.grow(7)
	var paper := kind=="parcel"
	var wet := kind=="bin"
	var tex: Texture2D = PAPER if paper else (RAIN if wet else PLATE)
	var dye: Color = Color("a77753") if paper else ENAMEL[kind]
	var crop := KRAFT if paper else (WET if wet else METAL)
	c.draw_rect(Rect2(r.position+Vector2(0,7),r.size),BLACK)
	c.draw_texture_rect_region(tex,r,crop,dye*tint)
	c.draw_rect(r,Color("67472d") if paper else Color("353e3e"),false,2.)
	c.draw_rect(r.grow(-6),Color("0d0a08be"),false,4.)
	c.draw_rect(area.grow(8),Color("dbc49e85") if paper else Color("84968caa"),false,3.)
	c.draw_rect(area.grow(5),BLACK)
	c.draw_texture_rect_region(tex,area,crop,Color("35281c") if paper else Color("606972"))
	T.carbon(c,Rect2(box.position,Vector2(box.size.x,57)),.68 if not T.deep else .93)
	T.carbon(c,Rect2(box.position.x,area.end.y+8,box.size.x,62),.64 if not T.deep else .92)
	if kind=="safe" or kind=="locker":
		for y in [.25,.5,.75]:
			var slot := Rect2(r.end.x-20,r.position.y+y*r.size.y-13,9,26)
			c.draw_rect(slot.grow(2),Color("998d71"))
			c.draw_rect(slot,BLACK)
			c.draw_line(slot.position,Vector2(slot.end.x,slot.position.y),Color("d9c6a0"),1.3)
	elif wet:
		for x in [.11,.89]:
			c.draw_texture_rect_region(RAIN,Rect2(r.position.x+r.size.x*x-24,r.end.y-2,48,24),Rect2(365,845,96,50))

static func cover(c: CanvasItem, kind: String, r: Rect2, f: float, closing: bool, tint: Color, style: String) -> void:
	match kind:
		"locker","safe": _cabinet(c,r,kind,f,tint,style)
		"parcel": _carton(c,r,f,closing,tint,style)
		"bin": _bin(c,r,f,tint,style)
	c.draw_set_transform(Vector2.ZERO)

# 锁芯有独立的转轴。转柄先压下，门闩退入门内，然后整扇门沿左侧两枚合页转动。
static func _cabinet(c: CanvasItem, r: Rect2, kind: String, f: float, tint: Color, style: String) -> void:
	var safe := kind=="safe"
	var grip := smoothstep(.36,.52,f) if safe else smoothstep(0.,.28,f)
	var open := smoothstep(.49 if safe else .23,1.,f)
	var angle := open*(PI*.5+asin(minf(.50,215./r.size.x)))
	var depth := sin(angle)
	var sx := cos(angle)
	var lift := depth*minf(r.size.x*.052,26.)
	var corner := r.position-Vector2(0,lift)
	var scale := Vector2(sx,1.+2.*lift/r.size.y)
	var texture: Color = ENAMEL[kind]*tint
	var end := corner+Vector2(r.size.x*sx,0)
	var h := r.size.y*scale.y
	var edge := (43. if safe else 17.)*depth
	if sx>0:
		c.draw_rect(Rect2(r.position,r.size*Vector2(minf(1.,sx+.08*depth),1)),Color("040403aa"))
	if absf(sx)>.002:
		c.draw_set_transform(corner,0,scale)
		var plate := Rect2(Vector2.ZERO,r.size)
		c.draw_texture_rect_region(PLATE,plate,METAL,texture.darkened(depth*.24))
		c.draw_rect(plate.grow(-3),Color("111716"),false,5.)
		c.draw_rect(plate.grow(-8),Color("aeaca591"),false,2.)
		var frame := plate.grow(-22)
		c.draw_rect(frame,Color("0c1211b3"),false,5.)
		c.draw_rect(frame.grow(-4),Color("cebd9f53"),false,1.8)
		if sx<0: _inside(c,frame,safe,style)
		else:
			if safe: _dial(c,plate,f)
			else: _vents(c,plate,style)
			_lever(c,plate,corner,scale,grip,safe)
		c.draw_set_transform(Vector2.ZERO)
	# 厚门露出的侧壁与退入的圆栓；转过垂直位置时仍能看到厚度。
	if edge>.6:
		var wall := Rect2(end,Vector2(edge,h))
		c.draw_texture_rect_region(PLATE,wall,Rect2(119,325,118,582),Color(1.72,1.75,1.89))
		c.draw_line(end,end+Vector2(0,h),Color("bcb8a0a1"),2,true)
		c.draw_line(end+Vector2(edge,0),wall.end,Color("111316"),3,true)
		if safe:
			for y in [.26,.5,.74]:
				var point := end + Vector2(edge*.5,h*y)
				c.draw_circle(point,edge*.40,BLACK)
				Iron.disc(c,point,edge*.345,Color(.9,1.1,1.35))
				c.draw_circle(point,edge*.215,Color("776d58"))
				c.draw_arc(point,edge*.21,-2.9,-.4,15,Color("c3b396"),1.5,true)
	for y in [.16,.84]:
		var pivot := r.position+Vector2(0,r.size.y*y)
		c.draw_set_transform(pivot,PI*.5)
		c.draw_texture_rect_region(FITTINGS,Rect2(-28,-13,56,26),BOLT)
	c.draw_set_transform(Vector2.ZERO)

static func _inside(c: CanvasItem, frame: Rect2, safe: bool, style: String) -> void:
	var beam := Rect2(frame.position+Vector2(frame.size.x*.72,0),Vector2(37,frame.size.y))
	c.draw_texture_rect_region(PLATE,beam,Rect2(752,76,109,164),Color(1.25,1.32,1.42))
	c.draw_rect(beam,Color("0d1213"),false,5.)
	c.draw_line(beam.position,beam.position+Vector2(0,beam.size.y),Color("948a70"),2)
	if safe:
		for y in [.24,.5,.76]:
			var reach := Rect2(frame.position+Vector2(frame.size.x*.34,frame.size.y*y-16),Vector2(frame.size.x*.63,32))
			c.draw_texture_rect_region(PLATE,reach,Rect2(1018,451,372,97),Color("bac7cd"))
		Iron.disc(c,frame.position+frame.size*Vector2(.39,.5),minf(frame.size.y*.21,frame.size.x*.32),Color("a09376"))
	else:
		_vents(c,frame,style)
		for y in [.27,.73]:
			c.draw_texture_rect_region(FITTINGS,Rect2(beam.position+Vector2(-7,y*beam.size.y),Vector2(49,25)),BOLT)

static func _vents(c: CanvasItem, plate: Rect2, style: String) -> void:
	for y in ([.09] if style=="short" else [.09,.73]):
		for x in ([.11,.415] if style=="pair" else [.12]):
			var size := plate.size*Vector2(.24 if style=="pair" else .48,.16)
			c.draw_texture_rect_region(PLATE,Rect2(plate.position+plate.size*Vector2(x,y),size),Rect2(72,38,455,238),Color(1.3,1.5,1.65))

static func _dial(c: CanvasItem, plate: Rect2, f: float) -> void:
	var at := plate.size*Vector2(.37,.5)
	var radius := minf(plate.size.x*.22,plate.size.y*.32)
	var turn := 2.42*smoothstep(0.,.18,f)-3.5*smoothstep(.18,.34,f)+1.08*smoothstep(.34,.415,f)
	c.draw_circle(at+Vector2(3,9),radius+6,Color("050605bb"))
	Iron.disc(c,at,radius,Color(1.38,1.26,1.12))
	c.draw_circle(at,radius*.72,Color("131919"))
	c.draw_circle(at,radius*.7,Color("c1a36f"),false,1.8,true)
	for i in 50:
		var ray := Vector2.UP.rotated(i*TAU/50.+turn)
		var big := i%5==0
		c.draw_line(at+ray*radius*(.545 if big else .595),at+ray*radius*.67,CREAM,2.5 if big else 1.,true)
		if big:
			var px := clampi(int(radius*.14),10,18)
			var digit := str(i/5)
			var center := at+ray*radius*.45
			c.draw_string(T.FONT,center+Vector2(-px,px*.38),digit,HORIZONTAL_ALIGNMENT_CENTER,px*2,px,CREAM)
	c.draw_circle(at,radius*.42,Color("080807"))
	Iron.disc(c,at,radius*.35,Color(1.41,1.4,1.35))
	c.draw_circle(at,radius*.215,Color("332b1f"))
	c.draw_line(at,at+Vector2.UP.rotated(turn)*radius*.38,CREAM,2.8,true)
	c.draw_colored_polygon(PackedVector2Array([at+Vector2(-8,-radius-10),at+Vector2(8,-radius-10),at+Vector2(0,-radius+5)]),Color("e4c084"))

static func _lever(c: CanvasItem, plate: Rect2, origin: Vector2, scale: Vector2, grip: float, safe: bool) -> void:
	var pivot := plate.size*Vector2(.735 if safe else .605,.495)
	var size := minf(plate.size.x*(.2 if safe else .31),plate.size.y*.31)
	var tint := Color("eee7db") if safe else Color(1.55,1.26,.76)
	if not safe: Iron.disc(c,pivot-Vector2(size*.83,0),size*.40,tint)
	Iron.disc(c,pivot,size*.32,Color("8e9598"))
	var path := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in [Vector2(974,446),Vector2(1357,448),Vector2(1404,455),Vector2(1429,475),
		Vector2(1429,526),Vector2(1415,542),Vector2(1370,551),Vector2(980,550),Vector2(956,531),Vector2(956,474)]:
		path.append(((p-Vector2(993,489))*size/440.).rotated(grip*.87))
		uv.append(p/PLATE.get_size())
	c.draw_set_transform(origin+(pivot+Vector2(2,8))*scale,0,scale)
	c.draw_colored_polygon(path,Color("060505ce"))
	c.draw_set_transform(origin+pivot*scale,0,scale)
	c.draw_polygon(path,PackedColorArray([tint]),uv,PLATE)

static func _bin(c: CanvasItem, r: Rect2, f: float, tint: Color, style: String) -> void:
	var a := (PI*.5+.32)*smoothstep(.01,.88,f)+sin(smoothstep(.68,1.,f)*PI)*.074
	var span := cos(a)
	var wide := 1.+.044*sin(a)
	if absf(span)>.002:
		c.draw_set_transform(r.position-Vector2(r.size.x*(wide-1.)*.5,0),0,Vector2(wide,span))
		var lid := Rect2(Vector2.ZERO,r.size)
		c.draw_texture_rect_region(RAIN,lid,WET,(ENAMEL.bin if span>0 else Color(1.32,1.48,1.29))*tint)
		for x in ([.16,.5,.84] if style=="drum" else [.09,.295,.5,.705,.91]):
			var ridge := Rect2(r.size*Vector2(x-.036,.125),r.size*Vector2(.072,.60))
			c.draw_rect(ridge.grow(4),Color("020303ba"))
			c.draw_texture_rect_region(RAIN,ridge,Rect2(307,327,41,383),Color(1.8,2.25,1.97)*tint)
			c.draw_line(ridge.position,ridge.position+Vector2(0,ridge.size.y),Color("9fafa3a9"),2.4,true)
		c.draw_rect(lid.grow(-5.),Color("0b1212"),false,11)
		c.draw_rect(lid.grow(-12.),Color("829180"),false,2.)
		var grip := Rect2(r.size*Vector2(.31,.821),r.size*Vector2(.38,.105))
		c.draw_rect(grip.grow(7),BLACK)
		c.draw_texture_rect_region(RAIN,grip,Rect2(236,844,473,95),Color(1.46,1.59,1.51))
		c.draw_set_transform(Vector2.ZERO)
	var lip := Rect2(r.position+Vector2(-5,r.size.y*span-3),Vector2(r.size.x+10,15))
	c.draw_texture_rect_region(RAIN,lip,Rect2(215,843,1118,56),Color(.9,1.1,1.)*tint)
	for x in [.17,.83]:
		var at := r.position+Vector2(r.size.x*x,0)
		c.draw_texture_rect_region(RAIN,Rect2(at-Vector2(35,11),Vector2(70,22)),Rect2(365,842,210,60),Color(.8,.95,.89))

static func _carton(c: CanvasItem, r: Rect2, f: float, closing: bool, tint: Color, style: String) -> void:
	var peel := smoothstep(0.,.35,f)
	var sides := smoothstep(.30,.83,f)
	var ends := smoothstep(.56,1.,f)
	for opposite in [false,true]:
		_flap(c,r,false,opposite,ends,tint,style)
	for opposite in [false,true]:
		_flap(c,r,true,opposite,sides,tint,style)
	if peel>=1. or closing: return
	var width := r.size.x*.126
	var bottom := r.end.y-r.size.y*peel
	var strip := Rect2(r.get_center().x-width*.5,r.position.y,width,bottom-r.position.y)
	c.draw_texture_rect_region(PAPER,strip,KRAFT,Color("aa5839"))
	c.draw_rect(strip,Color("582f1f"),false,2.)
	c.draw_line(strip.get_center()-Vector2(0,strip.size.y*.5),strip.get_center()+Vector2(0,strip.size.y*.5),Color("54251786"),2.)
	var crease := Vector2(strip.position.x,bottom)
	var tip := crease+Vector2(86*peel,-minf(148.,peel*r.size.y))
	var edge := Vector2(width,0)
	if peel>.002:
		var shape := PackedVector2Array([crease,crease+edge,tip+edge,tip])
		c.draw_colored_polygon(Transform2D(0,Vector2(6,9))*shape,Color("150f09a9"))
		var uv := PackedVector2Array([Vector2(.58,.29),Vector2(.73,.29),Vector2(.73,.06),Vector2(.58,.06)])
		c.draw_polygon(shape,PackedColorArray([Color("ebca90"),Color("e6c180"),Color("cea476"),Color("cca374")]),uv,PAPER)
		c.draw_line(crease,tip,Color("fff0bf"),2,true)
		c.draw_line(tip,tip+edge,Color("a05d3c"),5,true)
	c.draw_line(crease,crease+edge,Color("f5d094"),2.)

static func _flap(c: CanvasItem, r: Rect2, side: bool, opposite: bool, opened: float, tint: Color, style: String) -> void:
	var axis := Vector2.RIGHT if side else Vector2.DOWN
	var anchor := r.position+axis*r.size if opposite else r.position
	var extent := r.size*(Vector2.ONE-axis*.5)
	var reach := (36. if opposite else 106.) if side else (54. if opposite else 82.)
	var span := cos(opened*(PI*.5+asin(minf(.8,reach/extent.dot(axis)))))
	if absf(span)<.002: return
	var scale := Vector2.ONE+axis*(span-1.)
	c.draw_set_transform(anchor,0,scale)
	var flap := Rect2(-extent*axis if opposite else Vector2.ZERO,extent)
	var tone := Color("c9986d") if side else Color("976f4f")
	if span<0: tone=Color("a37956")
	c.draw_texture_rect_region(PAPER,flap,KRAFT,tone*tint)
	c.draw_rect(flap.grow(-1),Color("66472b"),false,2.)
	c.draw_rect(flap.grow(-4),Color("edc5898c"),false,2.)
	var far := flap.end if not opposite else flap.position
	var tangent := Vector2.DOWN if side else Vector2.RIGHT
	c.draw_dashed_line(far,far+tangent*extent*(1. if opposite else -1.),Color("4b3222"),4.,3.)
	if side and span>0:
		var stain := Rect2(flap.position+Vector2(4 if opposite else extent.x*.88,0),extent*Vector2(.11,1))
		c.draw_texture_rect_region(PAPER,stain,KRAFT,Color("8944286d"))
		if opposite!=(style=="flat"): _waybill(c,flap)
	c.draw_set_transform(Vector2.ZERO)

static func _waybill(c: CanvasItem, flap: Rect2) -> void:
	var tag := Rect2(flap.position+flap.size*Vector2(.20,.14),flap.size*Vector2(.67,.31))
	c.draw_rect(Rect2(tag.position+Vector2(1,3),tag.size),Color("51372378"))
	c.draw_texture_rect_region(PAPER,tag,Rect2(877,129,324,213),Color(1.1,1.12,1.16))
	for i in 26:
		var at := tag.position+tag.size*Vector2(.08+i*.032,.10)
		c.draw_line(at,at+Vector2(0,tag.size.y*.28),Color("4d4336"),1. if i%3 else 3.)
	for i in 3:
		var at := tag.position+tag.size*Vector2(.08,.54+i*.12)
		c.draw_line(at,at+Vector2(tag.size.x*(.52-.08*(i%2)),0),Color("605846a2"),1.7)
	var stamp := tag.position+tag.size*Vector2(.79,.74)
	c.draw_circle(stamp,tag.size.x*.14,Color("9e442da1"),false,3.,true)
	c.draw_circle(stamp,tag.size.x*.106,Color("9e442d85"),false,1.,true)
