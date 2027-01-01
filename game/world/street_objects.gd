extends RefCounted
## 同一件物证从街上拿到眼前。cut 只选择画幅，open 取玩家已经查到的事实。
const COUNTER=preload("res://art/west_lane/street_evidence.png")
const IRON=preload("res://art/west_lane/street_mechanisms.png")
const PAPER=preload("res://art/west_lane/street_memories.png")
const Dock=preload("res://art/below_deck.png")
const T=preload("res://ui/theme.gd")
const ECHO=preload("res://art/echo.png")
const Samples=preload("res://art/west_lane/yard_print.png")
const SUPPER=preload("res://art/shore_supper.png")
const FITTINGS=preload("res://art/shore_fittings.png")
const PART:={
	"negative":[COUNTER,Rect2(6,40,402,329)],"ticket":[COUNTER,Rect2(431,90,394,231)],
	"lost":[COUNTER,Rect2(834,51,418,327)],"desk":[COUNTER,Rect2(3,409,410,336)],
	"glass":[COUNTER,Rect2(419,426,408,301)],"lightbox":[COUNTER,Rect2(835,425,417,301)],
	"ice":[COUNTER,Rect2(50,751,301,486)],"pipe":[COUNTER,Rect2(415,756,406,481)],
	"carriage":[COUNTER,Rect2(874,763,335,463)],"pier_tape":[ECHO,Rect2(275,182,1124,552)],
	"punch":[IRON,Rect2(80,2,273,337)],"points":[IRON,Rect2(424,1,308,335)],
	"spindle":[IRON,Rect2(755,29,396,304)],"disc":[IRON,Rect2(1180,7,317,328)],
	"bow":[IRON,Rect2(49,345,287,331)],"mirror":[IRON,Rect2(439,340,270,337)],
	"sluice_wheel":[IRON,Rect2(783,345,323,324)],"shutter":[IRON,Rect2(1177,343,323,322)],
	"roof_wire":[IRON,Rect2(76,679,240,344)],"toast":[IRON,Rect2(389,694,347,323)],
	"lantern":[IRON,Rect2(801,675,294,346)],"palm_wheel":[IRON,Rect2(1149,677,383,341)],
	"kite_tail":[PAPER,Rect2(37,1,309,345)],"tram_prints":[PAPER,Rect2(374,78,397,199)],
	"curtain":[PAPER,Rect2(779,9,360,321)],"buttons":[PAPER,Rect2(1159,1,371,332)],
	"fleet":[PAPER,Rect2(2,356,374,295)],"garden":[PAPER,Rect2(390,341,373,311)],
	"knot":[PAPER,Rect2(767,372,388,296)],"rain":[PAPER,Rect2(1220,334,248,330)],
	"splice":[PAPER,Rect2(1,656,378,367)],"receipt":[PAPER,Rect2(430,654,290,365)],
	"oar":[PAPER,Rect2(777,671,359,339)],"crank":[PAPER,Rect2(1152,732,383,205)],
	"float":[FITTINGS,Rect2(39,515,469,483)],"tap":[FITTINGS,Rect2(526,41,465,391)],
	"bowl":[FITTINGS,Rect2(1039,83,459,345)],"cat":[FITTINGS,Rect2(587,500,353,493)],
	"shift_bell":[FITTINGS,Rect2(1061,505,443,482)],"supper_bell":[SUPPER,Rect2(98,13,327,493)],
	"wage_ticket":[SUPPER,Rect2(535,46,464,443)],"meal_basket":[SUPPER,Rect2(1080,1,390,502)],
	"apron_lamp":[SUPPER,Rect2(64,518,377,497)],"slip":[SUPPER,Rect2(519,617,495,281)]}

static func size(id:String,limit:Vector2)->Vector2:
	var cut:Rect2=PART[id][1]
	return cut.size*minf(limit.x/cut.size.x,limit.y/cut.size.y)

static func _crop(c:CanvasItem,id:String,frame:Rect2,part:Rect2,tint:Color)->void:
	var cut:Rect2=PART[id][1]
	var src:=Rect2(cut.position+cut.size*part.position,cut.size*part.size)
	c.draw_texture_rect_region(PART[id][0],frame,src,tint)

static func print_on(c:CanvasItem,id:String,frame:Rect2,ink:Color,shadow:=false)->void:
	var h:=clampf(frame.size.y*.04,1.4,10.)
	if shadow:
		c.draw_texture_rect_region(PART[id][0],Rect2(frame.position+Vector2(.68,1.)*h,frame.size),PART[id][1],Color("03050496"))
	c.draw_texture_rect_region(PART[id][0],frame,PART[id][1],ink)

static func _wheel(c:CanvasItem,center:Vector2,radius:float,angle:float,tint:Color)->void:
	c.draw_set_transform(center,angle)
	print_on(c,"sluice_wheel",Rect2(-Vector2.ONE*radius,Vector2.ONE*radius*2.),tint,true)
	c.draw_set_transform(Vector2.ZERO)

static func _closed_curtains(c:CanvasItem,frame:Rect2,amount:float,ink:Color)->void:
	if amount<=.001: return
	for i in 2:
		var w:=amount*.285
		var at:=frame.position+frame.size*Vector2(.215 if not i else .785-w,.155)
		var patch:=Rect2(at,frame.size*Vector2(w,.69))
		_crop(c,"curtain",patch,Rect2(.12 if not i else .775,.12,.105,.70),ink)

static func _film(c:CanvasItem,frame:Rect2,opened:bool)->void:
	# 两张试片中间空一格。衣夹上的合照到手后，才完整照亮原先裁掉的两边。
	var shade:=Color("c8ab87") if opened else Color("333530")
	for i in 3:
		if i==1 and not opened: continue
		var p:=frame.position+frame.size*Vector2(.253+i*.196,.419-.024*i)
		c.draw_set_transform(p,-.091)
		var window:=Rect2(Vector2.ZERO,frame.size*Vector2(.136,.137))
		match i:
			0:
				c.draw_texture_rect_region(Dock,window,Rect2(690,247,244,178),shade)
				_crop(c,"kite_tail",window,Rect2(.46,.56,.54,.44),shade)
			1: c.draw_texture_rect(Samples,window,false,shade)
			2: c.draw_texture_rect_region(Dock,window,Rect2(796,257,228,226),shade)
		c.draw_set_transform(Vector2.ZERO)

static func _cover(c:CanvasItem,frame:Rect2,ink:Color,opened:bool,progress:float)->void:
	var p:=frame.position
	var span:=frame.size
	if not opened:
		print_on(c,"lightbox",frame,ink,true)
		if span.x>200.:
			c.draw_set_transform(p+span*Vector2(.183,.454),-.14)
			c.draw_string(T.display(),Vector2.ZERO,"DESK",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color("342b22"))
			c.draw_set_transform(Vector2.ZERO)
		return
	print_on(c,"glass",frame,ink,true)
	# 盖子铰在上沿。掀开后露出里侧交接字，外面的门房便条不再朝向玩家。
	var h:=span.y*(1.-1.28*progress)
	if absf(h)<1.: return
	var hinge:=p+Vector2(0,span.y*.061*(1.-h/span.y))
	c.draw_set_transform(hinge,0.,Vector2(1.,signf(h)))
	print_on(c,"lightbox",Rect2(Vector2.ZERO,Vector2(span.x,absf(h))),ink.darkened(.26*progress))
	c.draw_set_transform(Vector2.ZERO)
	if span.x>200. and progress>.94:
		var at:=hinge+Vector2(37,h+13)
		print_on(c,"slip",Rect2(at,Vector2(244,55)),Color("e8d8b2"))
		for i in 2:
			c.draw_string(T.display(),at+Vector2(22,23+i*21),["RELAY   /  LAMPS","CABLE   /  WIRES"][i],
					HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("322720"))

## 先看表面，再按已经完成的动作画零件。静态画面直接使用终态。
static func draw(c:CanvasItem,id:String,frame:Rect2,ink:Color,opened:bool,phase:=1.)->void:
	var p:=frame.position
	var mid:=frame.get_center()
	var span:=frame.size
	var lift:=pow(1.-phase,3.)
	var progress:=1.-lift if opened else 0.
	match id:
		"lightbox":
			_cover(c,frame,ink,opened,progress)
			return
		"sluice_wheel":
			_wheel(c,mid,span.x*.5,progress*.77,ink)
			return
		"roof_wire","rain":
			if id=="rain" and not opened:
				print_on(c,"cat",frame,ink,true)
				return
			c.draw_set_transform(Vector2(mid.x,p.y),sin(phase*TAU*1.4)*lift*.16)
			print_on(c,id,Rect2(Vector2(-span.x*.5,0.),span),ink,true)
			c.draw_set_transform(Vector2.ZERO)
			return
		"tram_prints":
			if not opened:
				_crop(c,id,Rect2(mid-span*Vector2(.135,.5),span*Vector2(.27,1.)),Rect2(.0,0.,.27,1.),ink)
				return
		"garden":
			if not opened: ink=ink.darkened(.46)
		"bow":
			c.draw_set_transform(mid,-.16*lift)
			print_on(c,id,Rect2(-span*.5,span),ink,true)
			c.draw_set_transform(Vector2.ZERO)
			return
	print_on(c,id,frame,ink,true)
	match id:
		"negative": _film(c,frame,opened)
		"carriage":
			if not opened:
				c.draw_set_transform(p+span*Vector2(.114,.04),.21)
				c.draw_texture_rect_region(PAPER,Rect2(span*Vector2(-.08,-.025),span*Vector2(.73,.45)),
						Rect2(1257,541,106,124),Color("aeb6a6"))
				c.draw_set_transform(Vector2.ZERO)
		"disc":
			var pivot:=p+span*Vector2(.502,.560)
			var dir:=Vector2.UP.rotated(lerpf(-.92,.97,progress))
			c.draw_line(pivot,pivot+dir*span.y*.32,Color("882e21"),maxf(1.8,span.y*.026),true)
			c.draw_circle(pivot,span.y*.035,Color("372b1c"),true,-1,true)
		"shutter": _wheel(c,mid,span.x*.30,progress*1.16,ink)
		"spindle": _wheel(c,p+span*Vector2(.723,.50),span.y*.276,progress*PI,ink)
		"palm_wheel":
			var center:=p+span*Vector2(.32,.17)
			var radius:=span.y*.14
			c.draw_set_transform(center,1.14 if not opened else -2.6*lift)
			c.draw_line(Vector2(0,-radius),Vector2(0,-radius*.52),Color("e14d36"),maxf(1.5,radius*.14),true)
			c.draw_set_transform(Vector2.ZERO)
		"curtain": _closed_curtains(c,frame,1.-progress,ink)
		"fleet":
			# 退潮前水尺与水面都在，不能先看见核桃船。
			if not opened:
				_crop(c,id,Rect2(p+span*Vector2(.075,.24),span*Vector2(.705,.565)),Rect2(.106,.226,.62,.11),ink.darkened(.4))
