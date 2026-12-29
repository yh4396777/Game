extends RefCounted
## 同一台旧机的三处磨痕。抽走的电刷留缺口，改装后提带露在顶上，送电时指针抬起。
const STOCK=preload("res://art/sort_choices.png")
const PARTS=preload("res://art/sort_parts.png")
const MACHINE:=Rect2(36,645,576,590)
const CASE:=Color("2b2a25")
const BRASS:=Color("b7a17b")
const PAPER:=Color("ede4d2")

static func _lens(c:CanvasItem,at:Vector2,r:float,tint:Color) -> void:
	var edge:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in 44:
		var dir:=Vector2.from_angle(TAU*i/44.)
		edge.append(at+dir*r)
		uv.append((Vector2(119,737)+dir*95.)/PARTS.get_size())
	c.draw_polygon(edge,PackedColorArray([tint]),uv,PARTS)

static func meter(c:CanvasItem,needle:float,tint:Color,detail:bool) -> void:
	var at:=Vector2(346,412)
	c.draw_circle(at+Vector2(8,12),87,Color("090904a6")*tint,true,-1,true)
	c.draw_circle(at,87,CASE*tint,true,-1,true)
	_lens(c,at,85.,Color("faebd8")*tint)
	c.draw_circle(at,66,Color("d6c9b4")*tint,true,-1,true)
	if detail:
		c.draw_arc(at,63.,3.2,5.53,35,Color(CASE,.42)*tint,8.,true)
		c.draw_arc(at,85.,3.46,4.7,31,PAPER*tint,2.,true)
		c.draw_arc(at,79.,.7,2.36,31,Color(CASE,.68)*tint,4.,true)
	for i in 17:
		var unit:=Vector2.from_angle(-2.78+i*.149)
		c.draw_line(at+unit*(46. if i%4==0 else 53.),at+unit*61.,CASE*tint,2.6,true)
	c.draw_arc(at,49,-2.78,-.39,27,Color(CASE,.47)*tint,1.9,true)
	c.draw_arc(at,71,-2.63,-.98,23,PAPER*tint,3.,true)
	c.draw_arc(at,74,.4,2.4,23,Color(CASE,.54)*tint,5.,true)
	if detail:
		for i in 29:
			var p:=at+Vector2.from_angle(i*2.24)*fmod(i*29.,55.)
			c.draw_line(p,p+Vector2(7,-10),Color(CASE,.13)*tint,.85,true)
		c.draw_arc(at,42.,.33,2.53,24,Color(CASE,.45)*tint,2.,true)
		c.draw_polyline(PackedVector2Array([at+Vector2(-6,20),at+Vector2(0,32),at+Vector2(6,20)]),CASE*tint,2.3,true)
	var end:=at+Vector2.from_angle(-2.71+needle*2.3)*55
	c.draw_line(at,end,Color("432818")*tint,4.7,true)
	c.draw_circle(at,10,CASE*tint,true,-1,true)
	c.draw_circle(at-Vector2(3,3),3.8,BRASS*tint,true,-1,true)
	if detail:
		_lens(c,at,84.,Color(1.,.96,.88,.41)*tint)
		for pin in [at+Vector2(-71,23),at+Vector2(71,-23)]:
			c.draw_circle(pin,5,BRASS*tint,true,-1,true)
			c.draw_line(pin-Vector2(2,2),pin+Vector2(2,2),CASE*tint,1.9,true)

static func show(c:CanvasItem,r:Rect2,tint:Color,ready:bool,hero:=false,quarter:=0,mirror:=false,needle:=-1.) -> void:
	var side:=minf(r.size.x,r.size.y)
	var k:=side/615.
	c.draw_set_transform(r.get_center(),PI*.5*quarter,Vector2(-k if mirror else k,k))
	var at:=Rect2(-288,-290,576,590)
	if hero:
		for p in [33.,19.,9.]:
			c.draw_texture_rect_region(STOCK,Rect2(at.position+Vector2(.65,1.)*p,at.size),MACHINE,Color(0,0,0,.28))
	if ready:
		var strap:=PackedVector2Array([Vector2(-196,-106),Vector2(-177,-241),Vector2(-156,-262),Vector2(110,-296),Vector2(136,-275),Vector2(154,-216)])
		for layer in [[43,CASE],[33,BRASS],[28,Color("51463b")],[14,Color("312d27")]]:
			c.draw_polyline(strap,layer[1]*tint,layer[0],true)
		for i in 24:
			var p:=Vector2(-154+11*i,-272-i*1.4)
			c.draw_line(p,p+Vector2(6,-1),PAPER*tint,1.3,true)
	c.draw_texture_rect_region(STOCK,at,MACHINE,tint)
	c.draw_set_transform(r.get_center()+Vector2((-1 if mirror else 1)*at.position.x,at.position.y).rotated(quarter*PI*.5)*k,PI*.5*quarter,Vector2(-k if mirror else k,k))
	meter(c,needle if needle>=0 else (.68 if ready else 0.),tint,side>200.)
	if not ready and needle<0.:
		var split:=PackedVector2Array([Vector2(315,351),Vector2(337,377),Vector2(331,388),Vector2(349,397),Vector2(360,420),Vector2(354,425),Vector2(391,460)])
		c.draw_polyline(split,PAPER*tint,3.8,true)
		c.draw_polyline(split,CASE*tint,1.9,true)
		c.draw_line(split[3],Vector2(382,391),CASE*tint,1.35,true)
	c.draw_set_transform(Vector2.ZERO)

static func badge(c:CanvasItem,at:Vector2,tone:Color) -> void:
	# 柜门与电车道用同一枚旧路徽。铜边上方的一截受电弓在暗处也能辨认。
	c.draw_circle(at,10.5,CASE,true,-1,true)
	c.draw_arc(at,9.1,0,TAU,32,tone,1.5,true)
	c.draw_polyline(PackedVector2Array([at+Vector2(-2,-4),at+Vector2(1,-7),at+Vector2(4,-5)]),tone,1.,true)
	c.draw_circle(at+Vector2(-3.5,5),1.45,tone,true,-1,true)
	c.draw_circle(at+Vector2(3.5,5),1.45,tone,true,-1,true)
	c.draw_rect(Rect2(at-Vector2(5,4),Vector2(10,8)),tone)
	for dx in [-4,1]: c.draw_rect(Rect2(at+Vector2(dx,-3),Vector2(3,4)),CASE)

static func mount(c:CanvasItem,lit:bool) -> void:
	var flex:=PackedVector2Array([Vector2(594,386),Vector2(603,399),Vector2(615,406),Vector2(623,401)])
	c.draw_polyline(flex,Color("141a18"),3.,true)
	c.draw_polyline(flex,Color("b08b69"),.7,true)
	for i in [23.,14.,7.]:
		c.draw_set_transform(Vector2(582,420),0.,Vector2(1.,.11))
		c.draw_circle(Vector2.ZERO,i+6.,Color("11151452"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	show(c,Rect2(559,375,46,46),Color("8c8171"),false,false,0,false,.77 if lit else .05)
	c.draw_circle(Vector2(593,384),1.4,Color("ffdd90") if lit else BRASS,true,-1,true)

static func terminal(c:CanvasItem,at:Vector2,powered:bool) -> void:
	var steel:=Color("8d8b74")
	var box:=at+Vector2(42,-67)
	c.draw_line(box,box-Vector2(0,51),CASE,4.,true)
	c.draw_line(box,box-Vector2(0,51),steel,1.,true)
	c.draw_texture_rect_region(STOCK,Rect2(box-Vector2(18,19),Vector2(36,38)),MACHINE,Color("9a9d99"))
	badge(c,box+Vector2(1,5),PAPER if powered else BRASS)
	c.draw_circle(box-Vector2(5,10),2.2,Color("ffcc83") if powered else Color("604339"),true,-1,true)
	var cable:=PackedVector2Array([box+Vector2(-9,13),box+Vector2(-13,32),at+Vector2(46,-13),at+Vector2(68,-8),at+Vector2(87,-10)])
	c.draw_polyline(cable,CASE,3.2,true)
	c.draw_polyline(cable,steel,.8,true)
	c.draw_line(cable[-1],cable[-1]+Vector2(8,-5),BRASS,4.,true)

static func connect_lead(c:CanvasItem,at:Vector2,u:float) -> void:
	var origin:=at+Vector2(71,-29)
	var plug:=at+Vector2(36,-77)
	var extent:=smoothstep(0.,.42,u)
	var lead:=PackedVector2Array()
	for n in 16:
		var t:=n/15.*extent
		lead.append(origin.lerp(plug,t)+Vector2(0,12*sin(t*PI)))
	c.draw_polyline(lead,CASE,4.,true)
	c.draw_polyline(lead,BRASS,1.5,true)
	show(c,Rect2(at+Vector2(43,-42),Vector2(42,42)),Color("928778"),true,false,0,false,.82*smoothstep(.27,.85,u))
	if extent>=.99: c.draw_circle(plug,2.7,Color("ffe59b"),true,-1,true)

static func copper(c:CanvasItem,r:Rect2,tint:Color) -> void:
	var side:=minf(r.size.x,r.size.y)
	for index in 3:
		var size:Vector2=Vector2.ONE*side*[.54,.52,.57][index]
		var offset:Vector2=[Vector2(-.19,-.15),Vector2(.21,-.13),Vector2(0,.185)][index]
		var art:=Rect2(0,936,317,318) if index==2 else Rect2(937,316,317,308)
		var pos:=r.get_center()+offset*side-size*.5
		c.draw_texture_rect_region(PARTS,Rect2(pos+Vector2(5,11),size),art,Color(0,0,0,.26))
		c.draw_texture_rect_region(PARTS,Rect2(pos,size),art,tint)
