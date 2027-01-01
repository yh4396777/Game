extends RefCounted
## 旧住院单与铅笔画。机位永远在店内，半盏灯被铆着铁皮的窗角遮住。
const Ink=preload("res://ui/field_ink.gd")
const T=preload("res://ui/theme.gd")
const ROOM=preload("res://art/pickup/receipt.png")
const NUMBER:="573-0914"
const FRONT:="东岸康复院，2083 年。维克·雷恩，右手。五次拨给 573-0914，第一天写着打错了。岚姨。第四晚，拇指先松。纸没响。"
const REVERSE:="纸背有一幅铅笔画。柜台下面望向桥，左灯是整的，右灯让一片有两颗铆钉的铁皮挡住了半边。窗下只画了双花布鞋。蓝章印着 2083。"
const GRAPHITE:=Color("28292c")
const BLUE:=Color("304d60")
const RUST:=Color("852922")

const PAGE_SIZE:=Vector2(826,544)
const STAMPS:=[Vector2(642,444),Vector2(657,82)]

static func lettering(front:bool,r:Rect2,large:bool,deep:bool,cn:=false)->Ink:
	var ink:=Ink.new()
	var paper:=Transform2D(0.,r.size/PAGE_SIZE,0.,r.position)
	ink.frame=paper
	if front:
		var tone:=Color("111314") if deep else GRAPHITE
		var face:=T.story()
		var title:=44 if large else 38
		var px:=32 if large else 28
		ink.write(Vector2(47,75),"东岸康复院" if cn else "EAST BANK","东岸康复院",title,BLUE,T.display())
		ink.write(Vector2(49,112),"义肢科　住院通话单" if cn else "Prosthetics  /  Ward calls","义肢科　住院通话单",px,BLUE,face)
		ink.write(Vector2(53,176),"维克·雷恩" if cn else "Vic Rane","维克·雷恩",px+4,tone,face if cn else T.LEI)
		ink.write(Vector2(450,176),"右手" if cn else "Right hand","右手",px,tone,face)
		for j in 5:
			var y:=229+j*43
			ink.write(Vector2(53,y),"03 / %02d"%(11+j),"3 月 %d 日"%(11+j),px,BLUE,face)
			var origin:=Vector2([234,239,231,236,233][j],y+[1,0,-1,1,-1][j])
			ink.frame=paper*Transform2D([-.025,.012,-.013,-.007,.018][j],origin)
			ink.write(Vector2.ZERO,NUMBER,"",px+2,Color(tone,[1.,.92,.95,.9,1.][j]),T.LEI)
			ink.frame=paper
			if not j: ink.write(Vector2(491,y-.5),"打错了" if cn else "Wrong number","打错了。",px,tone,T.LEI)
		ink.frame=paper*Transform2D(-.043,Vector2(57,463))
		ink.write(Vector2.ZERO,"岚姨　　第四晚" if cn else "Aunt Lan     /     Night four","岚姨　第四晚",px+4,tone,T.LEI)
		ink.write(Vector2(0,44),"拇指先松。纸没响。" if cn else "Thumb first. The paper stayed quiet.","拇指先松。纸没响。",px+3,tone,T.LEI)
	ink.frame=paper*Transform2D(-.074,STAMPS[int(front)])
	var year:="东岸 2083" if cn else "EB   2083"
	var left:=roundf(-T.display().get_string_size(year,0,-1,34).x*.5)
	ink.write(Vector2(left,14),year,"东岸　2083 年",34,Color(BLUE,.92),T.display())
	return ink

static func draw_sheet(c:CanvasItem,front:bool,r:Rect2,large:bool,deep:bool,cn:=false,printed:Ink=null)->void:
	var crop:=Rect2(169 if front else 937,373,413,272)
	c.draw_texture_rect_region(ROOM,r,crop,Color("dedfe0"))
	var paper:=Transform2D(0.,r.size/PAGE_SIZE,0.,r.position)
	c.draw_set_transform_matrix(paper)
	if front: _record(c)
	else: _bridge(c,paper)
	c.draw_set_transform_matrix(paper*Transform2D(-.074,STAMPS[int(front)]))
	for n in 2:
		c.draw_rect(Rect2(-101,-39,202,78).grow(-5*n),Color(BLUE,.77),false,3. if not n else 1.,true)
	if not printed: printed=lettering(front,r,large,deep,cn)
	printed.draw(c)

static func _record(c:CanvasItem)->void:
	var fine:=Color(BLUE,.71)
	for y in [128,133,195]:
		c.draw_line(Vector2(45,y),Vector2(783,y),fine,2. if y!=133 else 1.,true)
	for j in 5:
		var y:=229+j*43
		c.draw_line(Vector2(45,y+10),Vector2(782,y+10),Color(BLUE,.37),1.3,true)
		if j:
			var x:=491.+4.*j+8.*sin(j)
			var mark:=PackedVector2Array([Vector2(x,y-15),Vector2(x+14,y+1),Vector2(x+42,y-28+j)])
			c.draw_polyline(mark,Color(BLUE,.89),3.1,true)
			c.draw_polyline(mark.slice(1),Color(BLUE,.75),1.,true)
	for x in [200,459]: c.draw_line(Vector2(x,195),Vector2(x,411),fine,1.5,true)

# 石墨随真实纸页坐标走，翻面和放大不重排。用同一个笔锋画远桥与近处窗框。
static func _stroke(c:CanvasItem,raw:Array,width:=2.,alpha:=.8,ink:=GRAPHITE)->void:
	var path:=PackedVector2Array()
	for i in range(1,raw.size()):
		var a:Vector2=raw[i-1]
		var b:Vector2=raw[i]
		var steps:=maxi(2,ceili(a.distance_to(b)/6.4))
		for k in steps:
			var q:=a.lerp(b,float(k)/steps)
			q+=Vector2(sin(q.y*4.+k*.14),cos(q.x*2.7-i*.27))*(.48+width*.048)
			path.append(q)
	path.append(raw.back())
	c.draw_polyline(path,Color(ink,alpha),width,true)
	if width>1.7:
		for j in path.size(): path[j]+=Vector2(.76*sin(j),1.2*sin(.3*j+1.)+1.25)
		c.draw_polyline(path,Color(ink,alpha*.39),width*.66,true)

static func _shoe(c:CanvasItem,paper:Transform2D,at:Vector2,rot:float,low:float)->void:
	c.draw_set_transform_matrix(paper*Transform2D(rot,at))
	var shoe:=[Vector2(0,-1),Vector2(5,-24),Vector2(44,-29),Vector2(62,-45),Vector2(91,-42),Vector2(132,-25),Vector2(144,-11),Vector2(141,0),Vector2(101,6),Vector2(5,5),Vector2(0,-1)]
	c.draw_colored_polygon(PackedVector2Array(shoe),Color(GRAPHITE,.28))
	_stroke(c,shoe,2.7)
	_stroke(c,[Vector2(0,-2),Vector2(87,-3),Vector2(128,-7),Vector2(144,-11)],2.)
	_stroke(c,[Vector2(4,-23),Vector2(35,-12),Vector2(47,-16),Vector2(63,-45)],1.8)
	for i in 6:
		var center:=Vector2(32+i*16.,-13.-sin(i*.62)*14.-low)
		for j in 5:
			c.draw_circle(center+Vector2.from_angle(j*TAU/5.)*3.5,2.4,Color(GRAPHITE,.61))
	for k in 21:
		var x:=5.+k*6.
		_stroke(c,[Vector2(x,4),Vector2(x-8,10+sin(k)*3)],1.,.43)

static func _bridge(c:CanvasItem,paper:Transform2D)->void:
	# 窗外斜雨、桥下倒影和吊索是最淡的三层。
	for i in 86:
		var start:=Vector2(86.+fposmod(219.55*i,566.),54.+fposmod(13.13*i,239.))
		_stroke(c,[start,start+Vector2(-23,47)*(1.+.4*sin(i))],.92,.21)
	for i in 38:
		var pos:=Vector2(106+fposmod(191.83*i,493.),292+fposmod(i*7.6,51.))
		_stroke(c,[pos,pos+Vector2(34.+23.*cos(i*5.),-.6)],1.21,.4)
	for y in [241,250,267]: _stroke(c,[Vector2(58,y+8),Vector2(719,y-9)],2.8)
	for x in range(67,694,34):
		var y:=244.-(x-368)*.026
		_stroke(c,[Vector2(x,y+20),Vector2(x+17,y+6),Vector2(x+34,y+19)],1.5)
	for x in [201.,527.]:
		var sign_x:=1. if x<220. else -1.
		for i in 5:
			var dx:float=x+6*i-12
			_stroke(c,[Vector2(dx-9,315),Vector2(dx-3,266),Vector2(dx,124)],1.8,.82)
		for i in 5:
			var y:=138.+i*21
			_stroke(c,[Vector2(x-12,y),Vector2(x+12,y+17),Vector2(x-12,y+19)],2.)
		_stroke(c,[Vector2(x,128),Vector2(x-122*sign_x,237)],2.2)
		for i in 7:
			var start:=Vector2(x+sign_x*i*23.,129.+79.*sin(i*.227))
			_stroke(c,[start,Vector2(start.x,241-(start.x-351)*.026)],1.4,.69)
			_stroke(c,[start,Vector2(start.x+23.*sign_x,129.+79.*sin((i+1)*.227))],2.3)
		var center:=Vector2(x,103)
		c.draw_circle(center,23.,Color(RUST,.68),true,-1.,true)
		for k in 13:
			var dx:=k*3.5-21.
			var h:=sqrt(maxf(0.,490.-dx*dx))
			_stroke(c,[center+Vector2(dx-3,-h),center+Vector2(dx+3,h)],2.,.89,RUST)
		c.draw_arc(center,23.,.03,TAU,38,Color(RUST,.8),2.8,true)
	# 近处的铁皮压住半盏灯。两颗铆钉在窗框上，右下尖角卷起。
	var patch:=[Vector2(525,38),Vector2(771,44),Vector2(766,217),Vector2(707,172),Vector2(552,181),Vector2(530,199),Vector2(525,38)]
	c.draw_colored_polygon(PackedVector2Array(patch),Color("978b76"))
	_stroke(c,patch,3.5)
	for i in 38:
		var x:=530.+i*5.92
		_stroke(c,[Vector2(x,44),Vector2(x+3,164+9*sin(i))],1.9,.46)
	_stroke(c,[Vector2(530,199),Vector2(530,157),Vector2(557,181)],3.)
	for x in [567.,715.]:
		c.draw_circle(Vector2(x,72),12.,Color("b5aa94"))
		c.draw_arc(Vector2(x,72),12,-.27,TAU,32,Color(GRAPHITE,.89),2.5,true)
		_stroke(c,[Vector2(x-7,72),Vector2(x+5,70)],3.)
	for i in 6:
		_stroke(c,[Vector2(59+i*5,50),Vector2(57+i*5,352)],2.4,.64)
		_stroke(c,[Vector2(48,349+i*4),Vector2(505,333+i*4),Vector2(770,335+i*3)],2.2,.59)
	_shoe(c,paper,Vector2(83,482),-.047,0.)
	_shoe(c,paper,Vector2(222,472),-.171,.8)
