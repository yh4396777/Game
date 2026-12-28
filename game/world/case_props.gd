extends RefCounted
## 机关状态直接反映在投影、考勤卡、皮带、浮标、杯位和波形上。
const Cases=preload("res://raid/wing_cases.gd")
const Mark=preload("res://world/waymarks.gd")
const ThemeArt=preload("res://ui/theme.gd")
const Tools=preload("res://art/harbor_props.png")
const Work=preload("res://art/harbor_fittings.png")
const Lock=preload("res://art/locker.png")
const Hardware=preload("res://art/fixtures.png")
const Hull=preload("res://art/below_deck.png")
const Page=preload("res://art/terminal.png")
const Dark:=Color("10171a")
const Iron:=Color("344349")
const Brass:=Color("b38352")
const Ivory:=Color("fbdea5")
const Mint:=Color("8de3c1")
const Red:=Color("c35432")

static func _position(t) -> int:
	var wing:String=t._row.wing
	return t._s.harbor.trail.apparatus.get(wing,Cases.START[wing])

static func draw(t,y:float) -> void:
	var wing:String=t._row.wing
	var v:=_position(t)
	var handles:Dictionary=Cases.HANDLES[wing]
	var c:Node2D=t._scene
	var light=t.light_at(Vector2(805,y))
	light.shade(c,Vector2(805,y),539,117,"metal")
	c.draw_set_transform(Vector2(0,y),0.)
	match wing:
		"villa": _projection(c,handles,v)
		"dorm": _payroll(c,handles,v)
		"mill": _drive(c,handles,v)
		"sewer": _lock(c,handles,v)
		"salon": _service(c,handles,v)
		"tower": _receiver(c,handles,v)
	c.draw_set_transform(Vector2.ZERO)
	for x in handles.values():
		var foot:=Vector2(x,y)
		t.light_at(foot).paint(c,foot,78,103,"metal")

static func _stamp(c:Node2D,p:Vector2,s:String,ink:=Ivory,px:=14) -> void:
	c.draw_string(ThemeArt.FONT,p+Vector2(-33,px*.36),s,HORIZONTAL_ALIGNMENT_CENTER,66,px,ink)

static func _bar(c:Node2D,a:Vector2,b:Vector2,width:float,tint:=Brass) -> void:
	var offset:=(b-a).normalized().orthogonal()*width*.26
	if offset.y>0: offset=-offset
	c.draw_line(a,b,Dark,width+2.,true)
	c.draw_line(a,b,tint.darkened(.39),width,true)
	c.draw_line(a+offset,b+offset,tint,width*.38,true)
	c.draw_line(a+offset,b+offset,tint.lightened(.32),.86,true)

static func _plate(c:Node2D,r:Rect2,tint:Color) -> void:
	c.draw_rect(r.grow(2),Dark)
	c.draw_texture_rect_region(Lock,r,Rect2(1138,36,261,292),tint)
	c.draw_rect(r,Color(Brass,.73),false,1.3)
	c.draw_line(r.position,r.position+Vector2(r.size.x,0),Color(Ivory,.53),1.25)
	for a in [r.position.x+3.,r.end.x-3.]:
		for b in [r.position.y+3.,r.end.y-3.]:
			c.draw_circle(Vector2(a,b),1.75,Dark)
			c.draw_circle(Vector2(a-.3,b-.4),1.05,Brass)

static func _wheel(c:Node2D,p:Vector2,r:float,angle:float,metal:=Brass) -> void:
	c.draw_circle(p,r+2.,Dark,true,-1.,true)
	c.draw_circle(p,r,metal.darkened(.44),true,-1.,true)
	c.draw_circle(p,r-4.,Dark,true,-1.,true)
	c.draw_arc(p,r-1.,-2.9,-.42,24,metal.lightened(.31),1.7,true)
	for i in 6:
		var d:=Vector2.from_angle(angle+i*TAU/6.)
		_bar(c,p,p+d*(r-3),r*.14,metal)
	c.draw_circle(p,5.,metal,true,-1.,true)
	c.draw_circle(p,2.4,Dark,true,-1.,true)
	c.draw_circle(p+Vector2.from_angle(angle)*(r-3.),3.,Ivory,true,-1.,true)

static func _dial(c:Node2D,p:Vector2,angle:float) -> void:
	c.draw_circle(p,25.,Dark,true,-1.,true)
	c.draw_circle(p,23.,Brass.darkened(.36),true,-1.,true)
	c.draw_circle(p,20.,Iron,true,-1.,true)
	for i in 32:
		var d:=Vector2.from_angle(i*TAU/32.+angle)
		c.draw_line(p+d*15,p+d*20,Dark,1.8,true)
	c.draw_circle(p,16.,Dark,true,-1.,true)
	c.draw_arc(p,14.,-.95*PI,-.22*PI,27,Color("acaa94"),.9,true)
	var mark:=Vector2.from_angle(angle)
	c.draw_line(p+mark*7,p+mark*22,Ivory,2.6,true)
	c.draw_circle(p,4.,Brass,true,-1.,true)
	c.draw_circle(p,2.,Iron,true,-1.,true)

static func _projection(c:Node2D,h:Dictionary,v:int) -> void:
	var slide:=v%3
	var lens:=floori(v/3.)
	var screen:=Vector2(810,-74)
	for x in [h.slide,h.focus]:
		for dx in [-35,35]:
			_bar(c,Vector2(x,-70),Vector2(x+dx,0),5.)
		_bar(c,Vector2(x,-75),Vector2(x,-11),4.)
	_bar(c,Vector2(810,-34),Vector2(810,0),8.)
	_plate(c,Rect2(726,-122,168,96),Color("c9a27e"))
	c.draw_rect(Rect2(731,-117,158,86),Color("c39666"))
	c.draw_texture_rect_region(Page,Rect2(733,-115,154,82),Rect2(1103,212,208,443),Color("ceb991"))
	Mark._glow(c,screen,Vector2(158,91),Color("ffe5b267"))
	var emblems:=[
		PackedVector2Array([Vector2(-35,13),Vector2(-4,13),Vector2(-4,8),Vector2(-28,8),Vector2(-2,-29),Vector2(-2,-19),Vector2(22,8),Vector2(2,8),Vector2(2,13),Vector2(33,13),Vector2(23,22),Vector2(-24,22)]),
		PackedVector2Array([Vector2(-37,-19),Vector2(-12,-12),Vector2(-1,-5),Vector2(2,-13),Vector2(11,-10),Vector2(6,-7),Vector2(23,-17),Vector2(37,-18),Vector2(26,-7),Vector2(9,2),Vector2(3,11),Vector2(9,27),Vector2(-2,17),Vector2(-15,25),Vector2(-8,9),Vector2(-14,1),Vector2(-28,-6)]),
		PackedVector2Array([Vector2(-18,25),Vector2(-12,-9),Vector2(-19,-9),Vector2(-19,-19),Vector2(0,-29),Vector2(19,-19),Vector2(19,-9),Vector2(12,-9),Vector2(18,25)])]
	var off:=(lens-slide-1)*9
	for sign_x in [-1,1]:
		var origin:=screen+Vector2(sign_x*off,0)
		var shape:=PackedVector2Array()
		for point in emblems[slide]: shape.append(origin+point)
		var ink:=Color("281e1ac8") if off==0 else (Color("094156a5") if sign_x<0 else Color("821a1c95"))
		c.draw_colored_polygon(shape,ink)
		shape.append(shape[0])
		c.draw_polyline(shape,Color(ink,.27),1.8,true)
	for x in [h.slide,h.focus]:
		var dir:=1 if x==h.slide else -1
		var nose:=Vector2(x+dir*49,-73)
		var edge:=Vector2(810-dir*78,-73)
		Mark.shaft(c,nose,edge+Vector2(dir*13.,0.),10.,60.,Color("ffe4a24d"))
		Mark._glow(c,nose,Vector2(31,32),Color("ffde974b"))
		_bar(c,nose,Vector2(x,-73),16.)
		_plate(c,Rect2(x-34,-94,68,44),Color("c19574"))
		if dir>0:
			for dx in [0,1]:
				var reel:=Vector2(x-17+dx*33,-102)
				c.draw_circle(reel,17.,Dark,true,-1.,true)
				c.draw_circle(reel,15.,Brass,true,-1.,true)
				c.draw_circle(reel,13.,Color("634a36"),true,-1.,true)
				for i in 5:
					var d:=Vector2.UP.rotated(i*TAU/5.+slide*TAU/3.)
					c.draw_circle(reel+d*8,3.8,Dark,true,-1.,true)
				c.draw_circle(reel,2.5,Ivory,true,-1.,true)
			for i in 3:
				var slot:=Rect2(x-23+i*16,-77,13,18)
				c.draw_rect(slot.grow(1.),Brass)
				c.draw_rect(slot,Ivory if i==slide else Dark)
		else:
			_dial(c,Vector2(x,-75),lens*TAU/4.-PI*.5)
		c.draw_line(nose-Vector2(0,8),nose+Vector2(0,8),Ivory,4.,true)
		if dir<0:
			for i in 4: c.draw_line(nose+Vector2(i*4+3,-9),nose+Vector2(i*4+3,9),Brass,1.4,true)

static func _payroll(c:Node2D,h:Dictionary,v:int) -> void:
	_bar(c,Vector2(528,-23),Vector2(1045,-23),10.,Iron)
	for input in h:
		var x:int=h[input]
		var dial:=Vector2(x,-86)
		var hour:int={"midnight":0,"two":2,"ten":10}[input]
		c.draw_texture_rect_region(Tools,Rect2(x-56,-51,112,53),Rect2(18,196,394,205),Color("ba9880"))
		_plate(c,Rect2(x-36,-111,72,64),Color("92b3ad"))
		c.draw_circle(dial,31.,Dark,true,-1.,true)
		c.draw_circle(dial,28.,Brass,true,-1.,true)
		c.draw_circle(dial,25.,Color("ac9874"),true,-1.,true)
		Mark._glow(c,dial-Vector2(5,5),Vector2(42,39),Color("ffe3af62"))
		c.draw_arc(dial,27.,-2.9,-.57,23,Ivory,1.7,true)
		for i in 60:
			var d:=Vector2.UP.rotated(i*TAU/60.)
			c.draw_line(dial+d*21,dial+d*23,Color("715944"),.8,true)
		for i in [3,6,9]:
			_stamp(c,dial+Vector2.UP.rotated(i*TAU/12.)*13.5,str(i),Color("504532"),8)
		for i in 12:
			var d:=Vector2.UP.rotated(i*TAU/12.)
			c.draw_line(dial+d*19,dial+d*23,Dark,2. if i%3==0 else 1.,true)
		c.draw_line(dial,dial+Vector2.UP*18,Dark,1.7,true)
		c.draw_line(dial,dial+Vector2.UP.rotated(hour*TAU/12.)*14,Dark,3.5,true)
		c.draw_circle(dial,2.8,Red)
		_bar(c,Vector2(x-24,-51),Vector2(x+24,-51),5.)
	_plate(c,Rect2(643,-110,101,104),Color("baa59c"))
	var card:=Rect2(656,-115+v*6,75,68)
	c.draw_texture_rect_region(Page,card,Rect2(1095,202,241,480),Color("d6c69c"))
	for row in 5: c.draw_line(card.position+Vector2(6,9+row*10),card.position+Vector2(69,9+row*10),Color("76533494"),1.)
	for i in 3:
		var hole:=card.position+Vector2(16+i*21,34)
		c.draw_circle(hole,6.,Dark if i<v else Color("926343"),i<v,-1. if i<v else 1.,true)
		if i<v: c.draw_arc(hole,6.,.4,2.8,8,Ivory,1.,true)
	_bar(c,Vector2(648,-50),Vector2(739,-50),7.,Iron)
	if v==3: c.draw_texture_rect_region(Page,Rect2(662,-42,63,39),Rect2(1095,202,241,480))

static func _drive(c:Node2D,h:Dictionary,v:int) -> void:
	for side in 2:
		var x:int=h.furnace_i if side==0 else h.furnace_iii
		var live:=not bool(v&(1<<side))
		var gear:=Vector2(683+side*249,-53)
		c.draw_texture_rect_region(Work,Rect2(gear.x-83,-104,163,105),Rect2(5,360,490,313))
		_plate(c,Rect2(x-37,-106,74,100),Color("93aaa2"))
		_stamp(c,Vector2(x,-90),"Ⅰ" if side==0 else "Ⅲ")
		c.draw_texture_rect_region(Hardware,Rect2(x-24,-70,48,43),Rect2(398,434,260,222),Color("999797"))
		var knob:=Vector2(x,-71 if live else -26)
		for a in [-6,6]: _bar(c,Vector2(x+a,-50),knob+Vector2(a,0),5.)
		_bar(c,knob-Vector2(15,0),knob+Vector2(15,0),8.,Red if live else Brass)
		var bulb:=Vector2(x+(23 if side==0 else -23),-89)
		c.draw_circle(bulb,6.,Iron,true,-1.,true)
		c.draw_circle(bulb,4.,Color("ffac52") if live else Dark,true,-1.,true)
		if live: Mark._glow(c,bulb,Vector2(32,33),Color("ffab4c80"))
		var shaft:=Vector2(h.belt,-83 if v&4 else -38)
		for up in [-1,1]:
			var dy:=Vector2(0,up*20)
			_bar(c,gear+dy,shaft+dy,4.,Color("815239"))
		_wheel(c,gear,28.,side*1.4+v*.2)
	_plate(c,Rect2(h.belt-38,-111,76,105),Color("ccccbe"))
	_wheel(c,Vector2(h.belt,-83 if v&4 else -38),23.,.85,Color("b96044"))
	_stamp(c,Vector2(h.belt,-37 if v&4 else -81),"检修" if v&4 else "传动")

static func _lock(c:Node2D,h:Dictionary,v:int) -> void:
	_bar(c,Vector2(h.tide,-181),Vector2(h.tide,-75),12.)
	for dy in [-167,-126]: _bar(c,Vector2(h.tide-10,dy),Vector2(h.tide+10,dy),6.,Iron)
	_bar(c,Vector2(h.outlet,0),Vector2(h.outlet,-75),12.)
	_bar(c,Vector2(h.tide,-75),Vector2(h.outlet,-75),14.)
	_bar(c,Vector2(667,-22),Vector2(935,-22),11.)
	for x in [h.tide,h.equalize,h.outlet]:
		_plate(c,Rect2(x-22,-96,44,42),Color("b59678"))
		var p:=Vector2(x,-75)
		c.draw_circle(p,16.,Iron,true,-1.,true)
		c.draw_arc(p,22.,0,TAU,58,Dark,7.,true)
		c.draw_arc(p,22.,0,TAU,58,Color("873e2e"),4.,true)
		c.draw_arc(p,22.,-2.9,-.3,28,Color("dc804c"),1.8,true)
		for i in 3: _bar(c,p,p+Vector2.UP.rotated(v*.47+TAU*i/3.)*21.,4.,Red)
		c.draw_circle(p,4.,Brass,true,-1.,true)
	# 水尺和取样刻线一同夹在两块玻璃的内侧，能在人物站到阀门前时比对。
	for side in 2:
		var x:=667+side*268
		var units:=floori(v/5.) if side==0 else v%5
		var fill:=units*21
		var edge:=1 if side==0 else -1
		_plate(c,Rect2(x-56,-127,112,123),Color("a1c3b9"))
		c.draw_rect(Rect2(x-42,-113,84,98),Dark)
		var water:=Rect2(x-42,-20-fill,84,fill+5)
		c.draw_texture_rect_region(Hull,water,Rect2(920,312,125,fill+6),Color("4ab7a9"))
		c.draw_polygon(PackedVector2Array([water.position,water.position+Vector2(84,0),water.end,water.end-Vector2(84,0)]),
			PackedColorArray([Color("618e8cbd"),Color("5e9393b8"),Color("0d303994"),Color("0d303994")]))
		c.draw_rect(Rect2(x-37,-111,10,96),Color("aedec92f"))
		c.draw_rect(Rect2(x+30,-111,4,96),Color("aedec920"))
		for i in 4:
			var n:=4-i
			var mark:="Ⅰ" if n==4 else ("Ⅱ" if n==3 else ("Ⅲ" if n==1 else ""))
			_stamp(c,Vector2(x+edge*27,-20-n*21),mark,Ivory,13)
			c.draw_line(Vector2(x-edge*41,-20-n*21),Vector2(x-edge*24,-20-n*21),Ivory,1.3)
		c.draw_line(Vector2(x-41,-20-fill),Vector2(x+41,-20-fill),Mint,1.5)
		_bar(c,Vector2(x-12,-20-fill),Vector2(x+12,-20-fill),7.)
		if units: c.draw_circle(Vector2(x+10,-19-fill),2.,Mint)

static func _service(c:Node2D,h:Dictionary,v:int) -> void:
	for x in [629,977]:
		c.draw_texture_rect_region(Tools,Rect2(x-84,-72,168,74),Rect2(18,196,394,205),Color("cf9f7e"))
	c.draw_texture_rect_region(Tools,Rect2(680,-72,259,80),Rect2(425,948,397,207),Color("e5b3a1"))
	_bar(c,Vector2(547,-68),Vector2(1070,-68),8.,Color("a17755"))
	c.draw_rect(Rect2(562,-66,484,45),Color("501827be"))
	for i in 3:
		var x:=585+i*222
		c.draw_texture_rect_region(Tools,Rect2(x-44,-68,88,47),Rect2(431,973,364,169),Color("c48461"))
	for x in h.values():
		_bar(c,Vector2(x-49,-46),Vector2(x+49,-46),4.,Color("b8976b"))
		c.draw_texture_rect_region(Lock,Rect2(x-14,-60,28,28),Rect2(354,299,399,398),Color("b7c3ba"))
		for sign_x in [1,-1]:
			var end:=Vector2(x+sign_x*48,-46)
			c.draw_line(end,end+Vector2(-8*sign_x,-6),Color("c5a777"),1.7,true)
			c.draw_line(end,end+Vector2(-8*sign_x,6),Color("c5a777"),1.7,true)
	for i in 3:
		var x:=585+i*222
		var cup:=int(str(v)[i])
		c.draw_texture_rect_region(Page,Rect2(x-22,-80,44,7),Rect2(1089,249,441,102))
		_bar(c,Vector2(x-8,-80),Vector2(x+8,-80),1.,Ivory)
		c.draw_line(Vector2(x,-80),Vector2(x,-91),Color("eedfbd"),1.7,true)
		var bowl:=Vector2(x,-101)
		c.draw_arc(bowl,11.,-.4,PI+.4,32,Color("cfb9a9"),1.15,true)
		c.draw_line(bowl-Vector2(10,4),bowl+Vector2(10,-4),Color("c5bba7"),1.1,true)
		var drink:=Color("eb993c") if cup==2 else Color("ac2842")
		var wine:=PackedVector2Array()
		for j in 21: wine.append(bowl+Vector2.from_angle(.13+j*(PI-.26)/20.)*10.)
		c.draw_colored_polygon(wine,drink)
		c.draw_line(bowl+Vector2(-8,-1),bowl+Vector2(-6,5),Color("f8e5bdaf"),1.5,true)
		c.draw_arc(bowl,9.,.56,1.1,9,drink.lightened(.4),1.2,true)
		_plate(c,Rect2(x-24,-61,48,30),Color("774a38"))
		_stamp(c,Vector2(x,-46),["Ⅰ","Ⅱ","Ⅲ"][cup-1],Ivory,17)
	if v==Cases.SOLVED.salon:
		c.draw_texture_rect_region(Page,Rect2(550,-31,72,27),Rect2(1090,202,253,481))

static func _receiver(c:Node2D,h:Dictionary,v:int) -> void:
	for x in h.values():
		var sign_x:=1 if x==h.coarse else -1
		_bar(c,Vector2(x,-106),Vector2(x+sign_x*28,-147),2.,Iron)
		_bar(c,Vector2(x+sign_x*28,-147),Vector2(x+sign_x*37,-161),1.,Brass)
		c.draw_texture_rect_region(Tools,Rect2(x-53,-19,106,22),Rect2(18,239,394,155),Color("806857"))
		c.draw_texture_rect_region(Hardware,Rect2(x-28,-124,56,51),Rect2(392,416,287,256),Color("827b72"))
	_bar(c,Vector2(627,-142),Vector2(987,-142),2.,Iron)
	_plate(c,Rect2(552,-107,510,98),Color("aba68c"))
	for x in h.values():
		var dial:=Vector2(x,-65)
		for i in 18:
			var d:=Vector2.UP.rotated(i*TAU/18.)
			c.draw_line(dial+d*27,dial+d*31,Ivory if i%6==0 else Brass,1.5,true)
		_dial(c,dial,-PI*.5+v*TAU/18.)
		_stamp(c,Vector2(x,-23),"+30" if x==h.coarse else "−5")
		for i in 6:
			var sx:int=x+(51 if x==h.coarse else -51)
			c.draw_line(Vector2(sx-15,-81+i*8),Vector2(sx+15,-81+i*8),Dark,3.)
	var panel:=Rect2(693,-101,228,84)
	c.draw_rect(panel,Color("112322"))
	for x in range(703,920,13): c.draw_line(Vector2(x,-100),Vector2(x,-51),Color("437d7244"),1.)
	for y in range(-98,-50,11): c.draw_line(Vector2(695,y),Vector2(919,y),Color("437d7244"),1.)
	for i in 18:
		var x:=704+i*12
		c.draw_line(Vector2(x,-45),Vector2(x,-28 if i==v else -37),Red if i==v else Brass,3. if i==v else 1.)
	_stamp(c,Vector2(808,-28),str(455+v*5),Ivory,16)

static func ambient(t,time:float) -> void:
	var c:Node2D=t._spill
	var y:float=t._floor
	var v:=_position(t)
	match t._row.wing:
		"villa":
			for i in 24:
				var x:=fposmod(i*7.7+time*4.,68.)
				var dy:=sin(time*.73+i*4.7)*(.37*x+3.)
				c.draw_circle(Vector2(657+x if i%2 else 974-x,y-73+dy),.82,Color("ffe1aa94"))
		"sewer":
			for i in 16:
				var level:=floori(v/5.) if i%2==0 else v%5
				if not level: continue
				var x:=667.+268.*(i%2)+sin(i*2.8)*21.
				c.draw_circle(Vector2(x,y-19-fposmod(11.*time+i*43.,level*21.)),1.2,Color("c2fef274"))
		"mill":
			for i in 2:
				if v&(1<<i): continue
				var axle:=Vector2(683+i*249,y-53)
				var spin:=time*3.6*(1 if i else -1)
				c.draw_arc(axle,21.,spin,spin+2.5,19,Color("f9c970ad"),2.,true)
		"tower":
			for i in 2:
				var trace:=PackedVector2Array()
				var cycles:=10 if i==0 else v
				for dx in 110: trace.append(Vector2(699+dx*2,y-76+sin(dx*(.1+cycles*.011)-time*1.6)*15.))
				var phosphor:=Ivory if i==0 else Mint
				c.draw_polyline(trace,Color(phosphor,.15),3.8,true)
				c.draw_polyline(trace,Color(phosphor,.83),1.6,true)
