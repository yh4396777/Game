extends Control
## Oblong stage, rough till metal reused as the back of the shop sound desk.
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const METAL=preload("res://art/till.png")
const TEAL=Color("527772")
const BRASS=Color("c2a676")
const SHADOW=Color("101518")
const TRAVEL=Rect2(175,243,805,226)
const RADII:=[80,52,46,59,85,98,83]
const HEIGHT:=[84,55,79,42,61,54,41]
var fan_phase:=0.
var slat_lift:=-1.

func point(x:float,y:float) -> Vector2:
	var p:=TRAVEL.position+Vector2(x,y)*TRAVEL.size*.001
	p.x=TRAVEL.get_center().x+(p.x-TRAVEL.get_center().x)*(.82+y*.00018)
	return p

func place(at:Vector2) -> Array:
	var y:=clampf((at.y-TRAVEL.position.y)/TRAVEL.size.y,0.,1.)
	var x:=.5+(at.x-TRAVEL.get_center().x)/TRAVEL.size.x/(.82+y*.18)
	return [clampi(roundi(x*1000),0,1000),roundi(y*1000)]

func depth(y:float) -> float:
	return .75+y*.00039

func _oval(at:Vector2,radii:Vector2,tone:Color,width:=-1.) -> void:
	var path:=PackedVector2Array()
	var steps:=12 if radii.x<6 else 36
	for i in steps:
		path.append(at+Vector2.from_angle(i*TAU/steps)*radii)
	if width<0: draw_colored_polygon(path,tone)
	else:
		path.append(path[0])
		draw_polyline(path,tone,width,true)

func board() -> void:
	# Lip, cast shadows, table, wire for the recorder.
	var table:=PackedVector2Array([Vector2(172,178),Vector2(989,178),Vector2(1125,529),Vector2(39,529)])
	var uv:=PackedVector2Array([Vector2(.049,.49),Vector2(.699,.49),Vector2(.699,.886),Vector2(.049,.886)])
	var cold:=Color(.4,.48,.5)
	draw_polygon(table,PackedColorArray([cold,Color(.56,.60,.64),Color(.82,.68,.54),Color(.70,.72,.7)]),uv,METAL)
	draw_rect(Rect2(40,509,1084,20),Color("242524"))
	draw_texture_rect_region(METAL,Rect2(39,529,1086,24),Rect2(32,310,1398,30),Color("878987"))
	draw_line(Vector2(40,529),Vector2(1124,529),Color("c1baa190"),1.8)
	for n in 5:
		var left:=point(0,n*250.)
		var right:=point(1000,n*250.)
		draw_line(left-Vector2(47,0),left-Vector2(25,0),Color("c1baa190"),1.4)
		draw_line(right+Vector2(25,0),right+Vector2(47,0),Color("c1baa190"),1.4)
	T.text(self,"远",162,211,T.px(18),T.SOFT)
	T.text(self,"近",72,509,T.px(18),T.SOFT)
	var wire:=Curve2D.new()
	wire.add_point(Vector2(359,548),Vector2.ZERO,Vector2(73,-11))
	wire.add_point(Vector2(479,516),Vector2(-41,-2),Vector2(33,2))
	wire.add_point(Vector2(563,522),Vector2(-35,10))
	draw_polyline(wire.get_baked_points(),SHADOW,6.,true)
	draw_polyline(wire.get_baked_points(),Color("646258"),1.3,true)
	draw_set_transform(Vector2(583,514))
	_oval(Vector2(3,12),Vector2(41,8),Color("05080bb3"))
	_oval(Vector2(0,8),Vector2(34,8),Color("232424"))
	_oval(Vector2(0,5),Vector2(33,8),Color("605d52"))
	draw_rect(Rect2(-4,-25,8,31),Color("b0a590"))
	draw_rect(Rect2(-3,-25,4,31),Color("4e514d"))
	_oval(Vector2(0,-32),Vector2(13,22),Color("d9c6a3"))
	for n in 7:
		var r:=12-absf(n-3.)
		draw_line(Vector2(-r,-47+n*5),Vector2(r,-47+n*5),Color("292926"),3.)
	draw_line(Vector2(-18,-29),Vector2(-14,-10),BRASS,3.)
	draw_line(Vector2(18,-29),Vector2(14,-10),BRASS,3.)
	draw_line(Vector2(-14,-10),Vector2(14,-10),BRASS,3.)
	draw_set_transform(Vector2.ZERO)

func prop(n:int,base:Vector2,k:float,age:float,active:bool,hover:bool) -> void:
	var amp:=0. if age<0 or T.reduced else exp(-age*2.5)
	var tilt:float=sin(25.*age)*amp*.27 if n in [1,2,3,5] else 0.
	var r:float=RADII[n]
	draw_set_transform(base,0,Vector2.ONE*k)
	_oval(Vector2(-14,4),Vector2(r*.97,11.),Color("05080b6e"))
	_oval(Vector2(-5,1),Vector2(r*.73,9.),Color("05080baf"))
	if active or hover:
		_oval(Vector2(0,3),Vector2(r,16),T.GOLD if active else T.SOFT,1.7)
	draw_set_transform(base,tilt,Vector2.ONE*k)
	match n:
		0: _fan(age)
		1: _tin()
		2: _bottle()
		3:
			draw_texture_rect_region(Icons.ATLAS,Rect2(-58,-86,115,94),Icons.CROPS.cup,Color("d7d3c6"))
		4: _shutter(amp,age)
		5: _umbrella(amp,age)
		6: _deck(age)
	draw_set_transform(Vector2.ZERO)
	if amp>.02:
		for j in 2: draw_arc(base-Vector2(0,HEIGHT[n]*k),(r+age*48+j*12)*k,-.8,-.14,16,Color(T.GOLD,amp),1.8,true)

func _fan(age:float) -> void:
	_oval(Vector2.ZERO,Vector2(49,11),Color("172628"))
	_oval(Vector2(0,-4),Vector2(48,10),TEAL)
	_oval(Vector2(0,-6),Vector2(42,7),Color("405954"))
	draw_line(Vector2(0,-7),Vector2(0,-85),Color("1b2c2c"),22.)
	draw_line(Vector2(-5,-7),Vector2(-5,-85),TEAL,9.)
	var pivot:=Vector2(0,-98)
	draw_circle(pivot,72.,Color("19292a"),true,-1,true)
	var theta:=fan_phase+(0. if age<0 or T.reduced else 11.*age)
	for n in 4:
		var tip:=Vector2.from_angle(theta+n*PI*.5)
		var edge:=tip.orthogonal()
		var pts:=PackedVector2Array([pivot,pivot+tip*38-edge*24,pivot+tip*56-edge*21,pivot+tip*63-edge*7,pivot+tip*58+edge*18,pivot+tip*47+edge*24])
		draw_colored_polygon(pts,TEAL)
		draw_polyline(pts,Color("81928a"),1.4,true)
	for radius in [71.,67.,49.,29.]:
		draw_arc(pivot,radius,0.,TAU,52,Color("988c70"),1.7,true)
	for n in 24:
		draw_line(pivot,pivot+Vector2.from_angle(n*PI/12.)*68,Color("bfb49b9a"),1.3,true)
	draw_circle(pivot,17.,Color("a08a61"),true,-1,true)
	draw_circle(pivot,13.,Color("504b38"),true,-1,true)
	draw_circle(pivot-Vector2(5,4),3.,Color("baab88"))

func _tin() -> void:
	_oval(Vector2.ZERO,Vector2(44,11),Color("4a4138"))
	draw_rect(Rect2(-44,-106,88,104),Color("857765"))
	for j in 10:
		var tone:=Color("352d29").lerp(Color("aa9a80"),sin(.35+j*.28))
		draw_rect(Rect2(-44+j*8.8,-105,9,103),tone)
	for h in [0,-5,-38,-44,-50,-56,-62,-96]:
		var arc:=PackedVector2Array()
		for i in 25: arc.append(Vector2(0,h)+Vector2.from_angle(i*PI/24.)*Vector2(44,11))
		draw_polyline(arc,Color("3f3b35"),3.2,true)
		for i in arc.size(): arc[i].y-=1.8
		draw_polyline(arc,Color("b6ab93"),1.3,true)
	_oval(Vector2(0,-105),Vector2(45,12),Color("bfb494"))
	_oval(Vector2(0,-105),Vector2(42,10),Color("343233"))
	for n in 34:
		_oval(Vector2(sin(n*61.4)*36,-103+sin(n*31.77)*6),Vector2(3.3,1.4),Color("decba3"))

func _bottle() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-34,0),Vector2(-34,-87),Vector2(-14,-111),Vector2(-12,-156),Vector2(12,-156),Vector2(14,-111),Vector2(34,-87),Vector2(34,0)]),Color("36584dcc"))
	_oval(Vector2.ZERO,Vector2(34,9),Color("1c2925"))
	_oval(Vector2(0,-4),Vector2(34,9),Color("849989"),2.)
	draw_line(Vector2(-27,-78),Vector2(-27,-13),Color("aac6abbb"),5.)
	draw_line(Vector2(-26,-84),Vector2(-12,-104),Color("dbe3c6"),4.)
	draw_line(Vector2(-7,-112),Vector2(-7,-151),Color("8ca18d"),3.)
	draw_line(Vector2(25,-87),Vector2(25,-14),Color("15241ebf"),7.)
	draw_line(Vector2(18,-51),Vector2(18,-20),Color("87a98a"),1.8)
	for y in [-154,-159]:
		_oval(Vector2(0,y),Vector2(15,4),Color("1e2725"))
		_oval(Vector2(0,y),Vector2(15,4),Color("a5bba5"),2.)

func _shutter(amp:float,age:float) -> void:
	draw_rect(Rect2(-84,-149,168,151),SHADOW)
	for sign_x in [-1,1]:
		draw_rect(Rect2(sign_x*83-7,-149,14,151),Color("665849"))
		draw_line(Vector2(sign_x*83,-149),Vector2(sign_x*83,0),Color("a89778"),2.)
	var lift:=slat_lift if slat_lift>=0 else absf(sin(age*5.))*amp*111.
	for n in 10:
		var y:float=-14.*n-lift-14.
		if y< -155.: break
		draw_texture_rect_region(METAL,Rect2(-78,y,156,12),Rect2(325+32*n,311,186,31),Color("a0998f"))
	draw_texture_rect_region(METAL,Rect2(-96,-168,192,23),Rect2(524,305,289,35))
	draw_rect(Rect2(-18,-lift-17,36,10),Color("ac9c7f"))
	draw_rect(Rect2(-15,-lift-13,30,6),Color("382d22"))

func _umbrella(amp:float,age:float) -> void:
	draw_line(Vector2(10,-128),Vector2(-17,-17),Color("ccae80"),3.,true)
	draw_arc(Vector2(-27,-17),11,0,PI,20,Color("987449"),6.,true)
	var crown:=Vector2(10,-120+amp*sin(age*23)*7.)
	for n in 6:
		var p:=Vector2(-99+33*n,-50-absf(3.-n)*10.)
		var q:=Vector2(-66+33*n,-50-absf(2.-n)*10.)
		var r:Vector2=p.lerp(q,.5)-Vector2(0,9)
		var rib:=crown.lerp(p,.5)+Vector2(0,-21)
		var other:=crown.lerp(q,.5)+Vector2(0,-21)
		var shape:=PackedVector2Array([p,rib,crown,other,q,r])
		draw_colored_polygon(shape,Color("592e29").lerp(Color("9c5640"),sin((n+1)*.47)))
		draw_polyline(shape.slice(0,3),Color("d29877"),1.,true)
		draw_line(p,p+Vector2(0,4),BRASS,2.)

func _deck(age:float) -> void:
	draw_rect(Rect2(-81,-76,162,76),Color("3f291d"))
	draw_rect(Rect2(-81,-88,162,72),Color("80533a"))
	_oval(Vector2(-15,-52),Vector2(56,30),Color("17191b"))
	for n in 6: _oval(Vector2(-15,-52),Vector2(49-4*n,26-2*n),Color("423f3d"),1.3)
	_oval(Vector2(-15,-52),Vector2(14,7),Color("b0654b"))
	draw_line(Vector2(56,-76),Vector2(15,-32),BRASS,4.)
	var angle:=0. if age<0 or T.reduced else 5.*age
	draw_circle(Vector2(-15,-52)+Vector2.from_angle(angle)*Vector2(26,14),2.3,T.PAPER)
	draw_line(Vector2(-65,-7),Vector2(-14,-7),BRASS,2.)
	draw_circle(Vector2(63,-8),4.,BRASS)
