extends RefCounted
## 只画街上触手可及的实物。直接取库存余量作开合依据，空箱补货后恢复。
const Receptacles = preload("res://raid/receptacles.gd")
const PropLight = preload("res://world/prop_light.gd")
const Local = preload("res://world/room_receptacle.gd")
const QUAY = preload("res://art/foreshore.png")
const STEEL = preload("res://art/locker.png")
const ENAMEL = preload("res://art/trunk.png")
const SHELLS=preload("res://art/street_containers.png")
const State=Receptacles.Shell
# 中线是钉合的箱体底边，翻起的纸耳和木盖另外量。
const CARDBOARD:=[Rect2(66,107,312,238),Rect2(469,105,314,240),Rect2(845,51,373,300)]
const SLATS:=[Rect2(52,551,336,241),Rect2(459,539,334,252),Rect2(868,425,336,366)]
const ENAMEL_LIDS:=[Rect2(54,960,330,265),Rect2(461,953,328,272),Rect2(869,850,332,375)]
const INK := Color("10171c")
const BRASS := Color("efc27e")
const EDGE := Color("94a7a3")
const Rack=preload("res://world/rack_parts.gd")

static func at_site(c:CanvasItem,inv,loc:String,foot:Vector2,light:PropLight.Light)->void:
	var stock:Array=inv.list_at(loc)
	var state:=Receptacles.shell(inv,loc,stock)
	var part:String=preload("res://art/loose_parts.gd").piece(stock[0]) if stock else ""
	draw(c,loc,foot,state!=State.EMPTY,light,part,inv.field.loose.has(loc),state==State.SEARCHED)

static func draw(c: CanvasItem, loc: String, foot: Vector2, full: bool, light: PropLight.Light = null, part:="",loose:=false,searched:=false) -> void:
	if light==null: light = PropLight.sample()
	var state:=State.EMPTY if not full else (State.SEARCHED if searched else State.SHUT)
	var kind := Receptacles.kind(loc)
	var style := Receptacles.style(loc)
	if style=="manhole":
		preload("res://world/street_manhole.gd").draw(c,foot,full,light)
		return
	if style in Local.DURATION:
		var rect:=Receptacles.bounds(loc,foot)
		var mat:="wood" if style in Local.CABINETS else "metal"
		if style!="hanging_net": light.shade(c,foot,rect.size.x,rect.size.y,mat)
		Local.draw(c,style,rect,full,light.tint(Receptacles.tint(loc),mat),searched)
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
		light.shade(c,Vector2(0,-lift),size.x,size.y-lift,material)
	c.draw_set_transform(foot-Vector2(0,lift),0,scale)
	match kind:
		"locker","safe":
			if style == "pair":
				for side in [-1,1]:
					c.draw_set_transform(foot+Vector2(side*size.x*.25,0),0,scale*Vector2(.5,1))
					_cabinet(c,model,full,false,paint if side==1 else paint.darkened(.19),searched and side==1)
			else: _cabinet(c,model,full,kind=="safe",paint,searched)
		"bin": _bin(c,state,style,paint)
		"parcel": _parcel(c,state,paint)
		"crate": _crate(c,state,style,paint)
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

static func _crate(c:CanvasItem,state:int,style:String,paint:Color)->void:
	var h:float=Receptacles.LIDS.crate[state].y
	var grade:=paint*Color(1.15,1.19,1.21)
	if state==State.EMPTY: grade=grade.darkened(.28)
	c.draw_texture_rect_region(SHELLS,Rect2(-36,-h,72,h),SLATS[state],grade)
	if style=="band":
		for x in [-31,25]:
			c.draw_texture_rect_region(STEEL,Rect2(x,-36,6,35),Rect2(514,0,105,260),paint*Color(1.48,1.73,1.95))
			for y in [-32,-6]: c.draw_circle(Vector2(x+3,y),1.2,EDGE*paint)
	elif style=="net":
		# 渔网始终搭在左边，避开右侧活动锁鼻与箱口。
		c.draw_texture_rect_region(QUAY,Rect2(-38,-42,37,43),Rect2(51,651,320,357),paint)

static func _cabinet(c: CanvasItem, size: Vector2, full: bool, safe: bool, paint: Color, searched:bool) -> void:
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
	elif searched:
		# 门页斜掩，右侧能看见黑缝和锁舌，箱内还有东西。
		door.size.x-=10
		c.draw_rect(Rect2(door.end.x,door.get_center().y,5,3),BRASS*paint)
		c.draw_line(Vector2(door.end.x,door.position.y+1),Vector2(door.end.x,door.end.y),EDGE,1.7)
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
		c.draw_texture_rect_region(STEEL,Rect2(door.end.x-22,-56,20,10),Rect2(345,262,1105,458),Color(1.75,1.7,1.6))
		c.draw_line(Vector2(door.end.x-10,-52),Vector2(door.end.x-3,-52),BRASS,1.2)

static func _parcel(c:CanvasItem,state:int,paint:Color)->void:
	# 完整胶带、掀起一角、撕开并翻下四耳。空盒保持纸板原宽，纸耳伸出桌沿。
	var size:Vector2=Receptacles.LIDS.parcel[state]
	var grade:=paint*Color(1.14,1.23,1.33)
	if state==State.EMPTY: grade=grade.darkened(.23)
	c.draw_texture_rect_region(SHELLS,Rect2(Vector2(-size.x*.5,-size.y),size),CARDBOARD[state],grade)

static func _bin(c:CanvasItem,state:int,style:String,paint:Color)->void:
	var src:Rect2=ENAMEL_LIDS[state]
	var h:float=Receptacles.LIDS.bin[state].y
	# 转运斗和铁皮桶直接落地。仅带轮桶保留底轮。
	if style!="wheels": src.size.y-=31.
	var grade:=paint*Color(1.19,1.26,1.32)
	if state==State.EMPTY: grade=grade.darkened(.27)
	c.draw_texture_rect_region(SHELLS,Rect2(-29,-h,58,h),src,grade)
	if style=="drum":
		for y in [-41,-11]:
			c.draw_texture_rect_region(ENAMEL,Rect2(-29,y,58,5),Rect2(206,365,525,104),paint*Color(1.93,2.16,2.4))
			c.draw_line(Vector2(-27,y),Vector2(27,y),EDGE*paint,1.)
	elif style=="skip":
		for i in 5:
			c.draw_line(Vector2(-20+9*i,-17),Vector2(-15+9*i,-8),Color("cea969")*paint,4,true)
