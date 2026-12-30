extends RefCounted
## 只画街上触手可及的实物。直接取库存余量作开合依据，空箱补货后恢复。
const Receptacles = preload("res://raid/receptacles.gd")
const PropLight = preload("res://world/prop_light.gd")
const Local = preload("res://world/room_receptacle.gd")
const QUAY = preload("res://art/foreshore.png")
const STEEL = preload("res://art/locker.png")
const ENAMEL = preload("res://art/trunk.png")
const PAPER = preload("res://art/lunch.png")
const INK := Color("10171c")
const BRASS := Color("efc27e")
const EDGE := Color("94a7a3")
const Rack=preload("res://world/rack_parts.gd")

static func draw(c: CanvasItem, loc: String, foot: Vector2, full: bool, light: PropLight.Light = null, part:="",loose:=false) -> void:
	if light==null: light = PropLight.sample()
	var kind := Receptacles.kind(loc)
	var style := Receptacles.style(loc)
	if style=="manhole":
		preload("res://world/street_manhole.gd").draw(c,foot,full,light)
		return
	if style in Local.DURATION:
		var rect:=Receptacles.bounds(loc,foot)
		var mat:="wood" if style in Local.CABINETS else "metal"
		if style!="hanging_net": light.shade(c,foot,rect.size.x,rect.size.y,mat)
		Local.draw(c,style,rect,full,light.tint(Receptacles.tint(loc),mat))
		if style!="hanging_net": light.paint(c,foot,rect.size.x,rect.size.y,mat)
		return
	if kind=="salvage":
		var rect:=Receptacles.bounds(loc,foot)
		var tint:=light.tint(Color("ddd7d0"),"metal")
		light.shade(c,foot,rect.size.x,rect.size.y,"metal")
		var source:Rect2=Receptacles.Salvage.PARTS[style].src
		Rack.base(c,style,source,rect,tint if full and not loose else tint.darkened(.55))
		if loose:
			var base:=foot+Vector2(rect.size.x*.31,4)
			var side:=61. if part=="wood" else (44. if part=="metal" else 34.)
			light.shade(c,base,side,side*.56,"wood")
			const Pieces=preload("res://art/loose_parts.gd")
			var media:String="metal" if part in ["cell","wire","spring","filter","metal","lens"] else "wood"
			var size:=Vector2(side,side*.31) if part=="wood" else Vector2(side,side)
			Pieces.draw(c,part,Rect2(base-Vector2(side*.5,size.y),size),light.tint(Color("e1d8c6"),media),false,0,true)
			light.paint(c,base,side,side*.54,"wood")
		elif full:
			Rack.in_place(c,style,source,rect,part,tint)
			light.paint(c,foot,rect.size.x,rect.size.y,"metal")
		return
	var material := "wood" if kind=="crate" else ("paper" if kind=="parcel" else "metal")
	var paint := light.tint(Receptacles.tint(loc),material)
	if material=="paper":
		paint=paint.lerp(light.ambient,.26).darkened(.16-.09*light.strength)
	elif material=="wood":
		paint=paint.lerp(light.ambient,.19).darkened(.08-.06*light.strength)
	# 长街后排的散射光在木箱和纸盒背光面也能见到。保留扣件的局部金属色。
	if loc.begins_with("waybox_") and material in ["wood","paper"]:
		paint=paint.lerp(light.ambient,.21)
		paint*=Color(.86,.95,1.06)
	var size := Receptacles.bounds(loc,foot).size
	var lift: float = Receptacles.LIFT.get(style,0)
	var model: Vector2 = Receptacles.SIZE[kind]
	var scale := (size-Vector2(0,lift))/model
	var base := 64. if style=="table" else (79. if style=="recess" else size.x)
	light.shade(c,foot,base,size.y,material)
	if lift > 0:
		c.draw_set_transform(foot)
		_mount(c,style,lift,light)
	c.draw_set_transform(foot-Vector2(0,lift),0,scale)
	match kind:
		"locker","safe":
			if style == "pair":
				for side in [-1,1]:
					c.draw_set_transform(foot+Vector2(side*size.x*.25,0),0,scale*Vector2(.5,1))
					_cabinet(c,model,full,false,paint if side==1 else paint.darkened(.19))
			else: _cabinet(c,model,full,kind=="safe",paint)
		"bin": _bin(c,full,style,paint)
		"parcel": _parcel(c,full,paint)
		"crate": _crate(c,full,style,paint)
	c.draw_set_transform(Vector2.ZERO)
	var surface := foot-Vector2(0,lift)
	if style=="net":
		# 这只箱子的外沿是绳网，最高木板只在右半边。
		light.paint(c,surface+Vector2(14,-22),24.,25.,material)
	else:
		light.paint(c,surface,size.x,size.y-lift,material)

static func _mount(c: CanvasItem, style: String, lift: float, light: PropLight.Light) -> void:
	if style == "table":
		for x in [-31,26]:
			c.draw_rect(Rect2(x,-lift,5,lift),light.tint(Color("47372c")))
			c.draw_rect(Rect2(x+4 if light.direction.x>0 else x,-lift,1,lift),light.tint(Color("9b7960")))
		c.draw_texture_rect_region(QUAY,Rect2(-35,-lift,70,8),Rect2(377,576,171,45),light.tint(Color(1.6,1.35,1.08)))
		c.draw_line(Vector2(-29,-7),Vector2(29,-7),light.tint(Color("60472d")),4)
		c.draw_line(Vector2(-26,-lift+1),Vector2(26,-lift+1),Color("17202bb0"),2)
	else:
		# 档案室拆了架子，保管箱仍嵌在货梯间的铆接钢墙内。
		c.draw_texture_rect_region(ENAMEL,Rect2(-40,-97,80,97),Rect2(183,306,535,501),light.tint(Color(1.15,1.48,1.75),"metal"))
		c.draw_rect(Rect2(-34,-86,68,63),INK)
		c.draw_rect(Rect2(-36,-lift+2,72,3),Color("646d71"))
		for x in [-35,35]:
			for y in [-91,-12]:
				c.draw_circle(Vector2(x,y),2,Color("857764"))

static func _crate(c: CanvasItem, full: bool, style: String, paint: Color) -> void:
	var tint := paint*(Color(1.52,1.42,1.29) if full else Color("acb3bd"))
	if style in ["slats","band"]:
		c.draw_texture_rect_region(QUAY,Rect2(-35,-48,70,48),Rect2(381,578,173,157),tint)
		c.draw_rect(Rect2(-35,-54,70,8),INK if not full else Color("886c4e")*paint)
		for x in [-29,24]:
			c.draw_rect(Rect2(x,-52,5,52),Color("555963") if style=="band" else Color("705037")*paint)
			for y in [-42,-8]: c.draw_circle(Vector2(x+2,y),1.2,EDGE)
		if full: c.draw_line(Vector2(-32,-53),Vector2(33,-53),BRASS,1.2)
		else: c.draw_line(Vector2(-33,-55),Vector2(30,-61),Color("74543a"),4,true)
		return
	c.draw_texture_rect_region(QUAY,Rect2(-36,-54,72,56),Rect2(12,518,631,490),tint)
	if full:
		c.draw_line(Vector2(6,-47),Vector2(26,-46),BRASS,1.4,true)
	else:
		# 撬下的盖板倚在绳网旁。
		c.draw_colored_polygon([Vector2(3,-47),Vector2(25,-46),Vector2(28,-41),Vector2(5,-42)],INK)
		c.draw_texture_rect_region(QUAY,Rect2(3,-54,23,7),Rect2(382,576,172,45))
		c.draw_line(Vector2(3,-54),Vector2(25,-54),EDGE,1)

static func _cabinet(c: CanvasItem, size: Vector2, full: bool, safe: bool, paint: Color) -> void:
	var face := Rect2(-size.x*.5,-size.y,size.x-5,size.y-4)
	c.draw_rect(Rect2(face.position+Vector2(4,1),face.size),Color("252d31"))
	c.draw_rect(face,paint*(Color("535965") if safe else Color("5b6765")))
	c.draw_rect(face.grow(-2),INK)
	c.draw_line(face.position,Vector2(face.end.x,face.position.y),EDGE,1.5)
	for x in [face.position.x+7.,face.end.x-7.]:
		c.draw_rect(Rect2(x-4,-4,8,4),INK)
		for y in [face.position.y+7.,-17.]:
			c.draw_rect(Rect2(face.position.x-1 if x<0 else face.end.x-2,y,3,8),Color("887656"))
	var door := face.grow(-5 if safe else -3)
	if not full:
		for y in ([door.get_center().y] if safe else [-69.,-34.]):
			c.draw_rect(Rect2(door.position.x,y,door.size.x,3),Color("37454b"))
			c.draw_rect(Rect2(door.position.x,y+2,door.size.x,1),Color("728380"))
		# 门沿左铰链转出，能见空隔板和锁舌。
		door.size.x = 12
		c.draw_rect(door.grow(2),Color("435250"))
		c.draw_rect(Rect2(door.end.x,door.get_center().y,5,3),EDGE)
	var tint := Color(1.68,1.75,1.9)
	c.draw_texture_rect_region(STEEL,door,Rect2(514,0,821,265),paint*(tint if full else Color.WHITE))
	c.draw_line(door.position,Vector2(door.position.x,door.end.y),EDGE,1)
	if not full: return
	if safe:
		c.draw_rect(door.grow(-3),Color("aab4b283"),false,1)
		c.draw_texture_rect_region(STEEL,Rect2(-20,-44,36,22),Rect2(345,262,1105,458),Color(1.8,1.65,1.52))
		c.draw_arc(Vector2(-12.5,-33),8,-PI,-.55,12,BRASS,1.3,true)
		for i in 12:
			var tick := Vector2.UP.rotated(TAU*i/12)
			c.draw_line(Vector2(-12.5,-33)+tick*6,Vector2(-12.5,-33)+tick*7,BRASS,1)
	else:
		for y in [-79,-75,-71,-21,-17,-13]:
			c.draw_rect(Rect2(-15,y,25,2),INK)
			c.draw_rect(Rect2(-15,y+2,25,1),Color("a9c0b7a1"))
		c.draw_rect(Rect2(-11,-91,17,7),INK)
		c.draw_rect(Rect2(-10,-90,15,5),Color("d6c39b"))
		c.draw_texture_rect_region(STEEL,Rect2(-3,-56,20,10),Rect2(345,262,1105,458),Color(1.75,1.7,1.6))
		c.draw_line(Vector2(9,-52),Vector2(16,-52),BRASS,1.2)

static func _parcel(c: CanvasItem, full: bool, paint: Color) -> void:
	var tone := (Color("c79c75") if full else Color("947962"))*paint
	c.draw_texture_rect_region(PAPER,Rect2(-29,-34,58,34),Rect2(828,55,602,914),tone)
	c.draw_rect(Rect2(17,-34,12,34),Color("35150481"))
	c.draw_rect(Rect2(-10,-34,7,34),Color("85452e")*paint)
	c.draw_rect(Rect2(0,-25,14,12),Color("e7dbc5")*paint)
	for i in 3:
		c.draw_rect(Rect2(2,-22+i*3,9-i*2,1),Color("71675b"))
	if full:
		c.draw_rect(Rect2(-29,-42,58,8),Color("d4af83")*paint)
		c.draw_rect(Rect2(-10,-42,7,8),Color("b46338")*paint)
		c.draw_rect(Rect2(-29,-35,58,1),BRASS*paint)
	for x in [-26,14,19,26]:
		c.draw_line(Vector2(x,-32),Vector2(x-1,-26+sin(x)*3),Color("532d1844"),1.)
	if not full:
		c.draw_rect(Rect2(-29,-42,58,8),INK)
		c.draw_colored_polygon([Vector2(-29,-42),Vector2(-34,-52),Vector2(17,-49),Vector2(17,-42)],tone)
		c.draw_colored_polygon([Vector2(17,-42),Vector2(29,-42),Vector2(36,-35),Vector2(22,-34)],tone.lightened(.13))
		c.draw_colored_polygon([Vector2(-29,-34),Vector2(17,-34),Vector2(12,-27),Vector2(-35,-27)],tone.lightened(.22))

static func _bin(c: CanvasItem, full: bool, style: String, paint: Color) -> void:
	var wheels := style=="wheels"
	if wheels:
		for x in [-18,18]:
			c.draw_circle(Vector2(x,-6),6,INK)
			c.draw_circle(Vector2(x,-6),3,Color("586569"))
	c.draw_texture_rect_region(ENAMEL,Rect2(-22,-59,44,51 if wheels else 59),Rect2(183,306,535,501),Color(2.1,2.15,2.18)*paint)
	for x in [-22,-14,14,22]:
		c.draw_rect(Rect2(x,-57,2,43),Color("111a19a1"))
		c.draw_rect(Rect2(x+2,-57,1,42),Color("93ad9870"))
	if style == "drum":
		for y in [-48,-17,-3]:
			c.draw_rect(Rect2(-24,y,48,3),Color("66706b")*paint)
	elif style == "skip":
		for x in [-26,22]:
			c.draw_rect(Rect2(x,-52,4,48),Color("705d4b")*paint)
		for i in 5:
			c.draw_line(Vector2(-18+8*i,-46),Vector2(-14+8*i,-37),Color("cea969"),4,true)
	c.draw_rect(Rect2(-26,-64,52,8),INK)
	if full:
		c.draw_rect(Rect2(-29,-68,58,8),Color("5a6860")*paint)
		c.draw_rect(Rect2(-26,-70,52,3),EDGE)
		c.draw_rect(Rect2(-10,-66,20,4),INK)
		c.draw_line(Vector2(-9,-66),Vector2(9,-66),BRASS,1.4)
	else:
		c.draw_colored_polygon([Vector2(-25,-64),Vector2(-29,-80),Vector2(23,-80),Vector2(25,-64)],Color("495852")*paint)
		c.draw_rect(Rect2(-29,-81,53,3),EDGE)
		c.draw_rect(Rect2(-11,-76,20,4),INK)
