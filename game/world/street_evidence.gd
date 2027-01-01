extends RefCounted
## 街上留的物证。桌面、把手与纸图只取现场状态，位置跟着故事的原有脚点。
const ObjectArt=preload("res://world/street_objects.gd")
const Table=preload("res://art/harbor_props.png")
const Stationery=preload("res://art/parcel_goods.png")
const Marks=preload("res://world/waymarks.gd")
const Light=preload("res://world/prop_light.gd")

static func _stand(c:Node2D,foot:Vector2,light:Light.Light)->void:
	light.shade(c,foot,62,44)
	c.draw_texture_rect_region(Table,Rect2(foot-Vector2(36,46),Vector2(72,47)),
			Rect2(6,209,410,197),light.tint(Color("c4beb2")))

static func _fold(c:Node2D,at:Vector2,angle:float,ink:Color)->void:
	c.draw_set_transform(at,angle)
	c.draw_texture_rect_region(Stationery,Rect2(-10,-14,20,28),Rect2(444,830,344,367),ink)
	c.draw_line(Vector2(-8,1),Vector2(8,1),Color("8b6a48a9"),1.,true)
	c.draw_set_transform(Vector2.ZERO)

static func _fixture(c:Node2D,id:String,base:Vector2,w:float,h:float,ink:Color,opened:=false)->void:
	var span:=ObjectArt.size(id,Vector2(w,h))
	ObjectArt.draw(c,id,Rect2(base-Vector2(span.x*.5,span.y),span),ink,opened)

static func _post(c:Node2D,foot:Vector2,light:Light.Light,dx:=0.,top:=83.)->void:
	light.shade(c,foot+Vector2(dx,0),22,top,"metal")
	Marks._bar(c,foot+Vector2(dx,0),foot+Vector2(dx,-top),7.)

static func _duty_book(c:Node2D,seat:Vector2,paper:Color,released:bool)->void:
	# 锚链暗门的闩杆搭在值班册上。抽闩后只剩导孔，是否翻过册子不影响杆的位置。
	_fixture(c,"oar",seat,50,45,paper)
	var eye:=seat-Vector2(0,26)
	for side in [-1.,1.]:
		var foot:=seat+Vector2(side*29.,0)
		Marks._bar(c,foot,foot-Vector2(0,30),5.,Color("7c7261"))
	if not released:
		c.draw_line(eye-Vector2(30,-2),eye+Vector2(30,2),Color("160f0b91"),7.,true)
		Marks._bar(c,eye-Vector2(33,0),eye+Vector2(33,0),5.,Color("ae8c63"))
	for side in [-1.,1.]:
		var pin:=eye+Vector2(side*29.,0.)
		c.draw_circle(pin,4.,Color("181e20"),true,-1.,true)
		c.draw_arc(pin,3.7,0.,TAU,14,Color("ac8759"),1.4,true)
		if not released: c.draw_line(pin-Vector2(3,0),pin+Vector2(3,0),Color("86715c"),2.)

static func _bracket(c:Node2D,foot:Vector2,light:Light.Light)->void:
	_post(c,foot,light,-31,99)
	Marks._bar(c,foot+Vector2(-31,-97),foot+Vector2(15,-97),5.)
	Marks._bar(c,foot+Vector2(-31,-73),foot+Vector2(-12,-97),4.)

static func _water(c:Node2D,foot:Vector2,light:Light.Light,done:bool,metal:Color)->void:
	_post(c,foot,light,-23,73)
	_fixture(c,"tap",foot-Vector2(2,42),49,43,metal)
	if done:
		c.draw_line(foot+Vector2(16,-44),foot+Vector2(17,-17),Color("accdd7b3"),2.,true)
	light.shade(c,foot+Vector2(16,0),36,21)
	c.draw_set_transform(foot+Vector2(16,-13),0. if done else PI)
	ObjectArt.print_on(c,"bowl",Rect2(-18,-13,36,27),metal)
	c.draw_set_transform(Vector2.ZERO)

static func draw(c:Node2D,subject:String,obj:Dictionary,foot:Vector2,light:Light.Light,session)->bool:
	var id:=subject.trim_prefix("story_")
	var paper:=light.tint(Color("d7cbb8") if obj.done else Color("fff2e1"),"paper")
	var metal:=light.tint(Color("d4d3d0") if obj.done else Color("ede5d9"),"metal")
	var seat:=foot-Vector2(0,44)
	var done:bool=session.harbor.trail.stories.read.has(id)
	# 纸图在夹页外侧，玩家实际收下才消失。另一个结局发生不代表这边也拉了闸。
	match id:
		"lightbox":
			for dx in [-26.,26.]: _post(c,foot,light,dx,76)
			_fixture(c,id,foot-Vector2(0,32),74,56,metal,done)
			if done: Marks._glow(c,foot-Vector2(12,58),Vector2(59,50),Color("ffe7a941"))
		"ice":
			_fixture(c,id,foot-Vector2(0,16),51,84,metal)
		"pipe","shift_bell","sluice_wheel","shutter","disc","splice","punch":
			_post(c,foot,light)
			var base:=foot-Vector2(0,27)
			_fixture(c,id,base,61,69,metal,done)
			if id=="punch" and obj.paper: _fold(c,base+Vector2(18,3),.12,paper)
			if id=="shift_bell" and not done:
				c.draw_line(base+Vector2(-21,-44),base+Vector2(-2,-23),Color("b9966b"),1.6,true)
		"negative","desk","carriage","pier_tape","mirror","bow","points","spindle","toast","palm_wheel":
			_stand(c,foot,light)
			if id=="negative": Marks._glow(c,seat-Vector2(0,18),Vector2(97,67),Color("ebcb8f47"))
			_fixture(c,id,seat,60,55,Color("fff3d9") if id=="negative" else metal,done)
		"ticket","lost","mast","oar","receipt","kite_request","buttons","wage_ticket":
			_stand(c,foot,light)
			if obj.paper: _fold(c,seat+Vector2(24,-17),.18,paper)
			var center:=seat-Vector2(4 if obj.paper else 0,0)
			if id=="oar": _duty_book(c,center,paper,session.harbor.trail.opened.has("anchor"))
			elif id=="kite_request": _fold(c,center-Vector2(0,14),-.12,paper)
			else: _fixture(c,"lost" if id=="mast" else id,center,57,54,metal if id=="wage_ticket" else paper,done)
		"knot","tram_prints","kite_tail":
			for dx in [-36.,36.]: _post(c,foot,light,dx,83.)
			Marks._bar(c,foot+Vector2(-36,-80),foot+Vector2(36,-80),4.)
			if obj.paper: _fold(c,foot+Vector2(21,-38),.27,paper)
			var span:=ObjectArt.size(id,Vector2(72,78))
			_fixture(c,id,foot-Vector2(0,85-span.y),72,78,paper,done)
		"fleet","garden","curtain":
			_stand(c,foot,light)
			var open:bool=session.harbor.tide(session.day.day)=="low" if id=="fleet" else done
			_fixture(c,id,seat,66,55,metal,open)
			if done and id=="garden": Marks._glow(c,seat+Vector2(11,-27),Vector2(57,52),Color("f8d18262"))
		"tap": _water(c,foot,light,done,metal)
		"supper_bell":
			_fixture(c,id,foot-Vector2(0,14),59,84,light.tint(Color("ffedcd"),"metal"),done)
		"float","meal_basket","roof_wire","lantern","apron_lamp","rain":
			_bracket(c,foot,light)
			var moving:=id in ["meal_basket","float"]
			var lit:=id in ["lantern","apron_lamp"]
			var raised:=not moving or done
			var base:=foot-Vector2(0,24 if raised else 1)
			if not raised: Marks._bar(c,foot-Vector2(0,97),foot-Vector2(0,53),3.)
			var color:=metal.darkened(.55) if not done and id=="apron_lamp" else metal
			_fixture(c,id,base,62,73 if raised else 61,color,done)
			if id=="apron_lamp": _fixture(c,"slip",base+Vector2(16,16),33,21,paper)
			if lit and (done or id=="lantern"): Marks._glow(c,base-Vector2(0,24),Vector2(86,71),Color("f8d18265"))
		"cat":
			_stand(c,foot,light)
			preload("res://world/street_life.gd").bell(c,foot-Vector2(0,66),done)
		_: return false
	return true
