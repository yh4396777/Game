extends RefCounted
## 米洛的西岸康复手册。日期、两颗铆钉和下半页的红漂都在同一张纸上。
const Ink=preload("res://ui/field_ink.gd")
const T=preload("res://ui/theme.gd")
const Ward=preload("res://ui/ward_sheet.gd")
const Paper=preload("res://art/freight_slip.png")
const Phone=preload("res://art/mobile.png")
const INK:=Color("162d37")
const BLUE:=Color("21485b")
const RED:=Color("8d281f")
const AREA:=Rect2(0,0,826,544)
const DESCRIPTION:="西岸 2082 年。铆钉两颗，铁皮遮住右灯一半。红漆鱼漂挂在窗下，先碰铁角，再碰木头。"

static func _line(c:CanvasItem,a:Vector2,b:Vector2,width:=2.,alpha:=.77,shade:=INK)->void:
	Ward._stroke(c,[a,b],width,alpha,shade)

static func _pen(c:CanvasItem,path:Array,w:=2.3,alpha:=.8,ink:=INK)->void:
	Ward._stroke(c,path,w,alpha,ink)

static func _text(c:CanvasItem,at:Vector2,word:String,size_px:int,color:=BLUE)->void:
	c.draw_string(T.display(),at,word,0,-1,size_px,color)

const STAMP:=Vector2(77,112)
const PALE:=Color("e2dabf")

static func lettering(box:Rect2,face_up:bool,cn:=false)->Ink:
	var ink:=Ink.new()
	ink.frame=Transform2D(0.,box.size/AREA.size,0.,box.position)
	if face_up:
		ink.frame=ink.frame*Transform2D(.051,STAMP)
		ink.write(Vector2(2,0),"西岸 2082" if cn else "WB   2082","西岸　2082 年",35,BLUE,T.display())
	else:
		ink.write(Vector2(72,105),"西岸康复院" if cn else "WEST  BANK","西岸康复院",48,PALE,T.display())
		ink.write(Vector2(75,186),"义肢科　训练记录" if cn else "Prosthetics     /     Therapy log","义肢科　训练记录",33,PALE,T.display())
		ink.write(Vector2(106,327),"米洛" if cn else "Milo","米洛",43,INK,T.MILO)
		ink.write(Vector2(106,379),"右手    2082" if cn else "Right hand      2082","右手　2082 年",34,INK,T.MILO)
	return ink

# 手册是医院的练习纸。装订孔、棉线和横格在翻页后仍能对上。
static func manual(c:CanvasItem,box:Rect2,face_up:bool,cn:=false)->void:
	var page:=Transform2D(0.,box.size/AREA.size,0.,box.position)
	c.draw_set_transform_matrix(page)
	c.draw_texture_rect_region(Ward.ROOM,AREA,Rect2(169,373,413,272),Color("d7e6ee") if face_up else Color("65899a"))
	if face_up:
		c.draw_rect(AREA,Color("bfced559"))
		for n in 12:
			c.draw_line(Vector2(52,43+n*41),Vector2(794,43+n*41),Color(BLUE,.21),1.2,true)
		c.draw_line(Vector2(88,26),Vector2(88,514),Color(RED,.21),1.4,true)
		_west(c)
		c.draw_set_transform_matrix(page*Transform2D(.051,STAMP))
		for n in 2: c.draw_rect(Rect2(-16,-41,203,60).grow(-5*n),Color(BLUE,.77),false,3. if not n else 1.1,true)
		c.draw_set_transform_matrix(page)
	else:
		c.draw_rect(AREA,Color("0920314a"))
		c.draw_rect(AREA.grow(-28),Color("ddd9bd8c"),false,2.1,true)
		c.draw_rect(AREA.grow(-33),Color("ddd9bd8c"),false,.9,true)
		var pale:=PALE
		c.draw_line(Vector2(75,215),Vector2(735,215),Color(pale,.56),1.8,true)
		c.draw_texture_rect_region(Ward.ROOM,Rect2(83,272,432,132),Rect2(177,389,313,118),Color("e0ded1"))
		for i in 18:
			var at:=Vector2(741+sin(i*2.8)*46,480+cos(i*.81)*23)
			_line(c,at,at+Vector2(12,-14),.8,.42,pale)
	for j in 8:
		var xy:=Vector2(43 if face_up else 783,70+56*j)
		c.draw_circle(xy+Vector2(2,3),6.,Color("ded7c0b2"),true,-1.,true)
		c.draw_circle(xy,5.9,Color("081116e6"),true,-1.,true)
		if j%2:
			_line(c,xy+Vector2(1,-57),xy+Vector2(2,1),4.,.8,Color("292c28"))
			_line(c,xy+Vector2(1,-57),xy,2.6,.93,Color("c1b691"))
	lettering(box,face_up,cn).draw(c)

static func _west(c:CanvasItem)->void:
	# 两个人画的是同一扇窗。米洛从被挡住的那盏灯往外画，重描了钉和卷边。
	var l:=Vector2(292,144)
	var r:=Vector2(538,119)
	for n in 59:
		var a:=Vector2(134.+fposmod(71.57*n,472.),84.+fposmod(13.09*n,197.))
		_line(c,a,a+Vector2(21,-37),1.16,.22)
	for y in [261.,274.,287.]: _line(c,Vector2(110,y+14),Vector2(727,y-29),2.2,.74)
	for lamp in [l,r]:
		var direction:=1. if lamp==l else -1.
		for offset in [-8.,-4.,8.]:
			var corner:Vector2=lamp+Vector2(offset,15)
			_line(c,corner,corner+Vector2(-5,146),2.8)
		for q in 5:
			var p:Vector2=lamp+Vector2(-7,22+18*q)
			_pen(c,[p,p+Vector2(14,7),p+Vector2(0,16)],1.6,.73)
		_line(c,lamp+Vector2(0,16),lamp+Vector2(-119*direction,121),2.6)
		c.draw_circle(lamp,21,Color(RED,.86),true,-1.,true)
		for i in 14:
			var a:=Vector2.from_angle(i*PI/7.)
			_line(c,lamp+a*24,lamp+a*(28+(i*13)%11),1.8,.81,RED)
		c.draw_arc(lamp,21.,0.,TAU,41,RED,2.2,true)
	var cable:=[]
	for i in 14:
		var t:=i/13.
		var peak:=l.lerp(r,t)+Vector2(0,22+48*sin(t*PI))
		cable.append(peak)
		_line(c,peak,Vector2(peak.x,262-t*19),1.65,.82)
	_pen(c,cable,2.4)
	for i in 23:
		var x:=117+i*25
		_line(c,Vector2(x,288-(x-110)*.071),Vector2(x+19,275-(x-110)*.071),1.4)
	var tin:=[Vector2(532,47),Vector2(773,37),Vector2(764,224),Vector2(701,178),Vector2(557,194),Vector2(546,208),Vector2(532,47)]
	c.draw_colored_polygon(PackedVector2Array(tin),Color("7d8987"))
	_pen(c,tin,3.7)
	_pen(c,[Vector2(764,224),Vector2(753,187),Vector2(703,178)],3.2)
	for i in 28:
		var j:=i/28.
		var x:=552+j*209
		_line(c,Vector2(x-11,52-j*9),Vector2(x+1,188-16*j),2.,.52)
	for bolt in [Vector2(579,84),Vector2(728,74)]:
		c.draw_circle(bolt,13.,Color("c9c2ae"),true,-1.,true)
		c.draw_arc(bolt,14.,-.15,TAU,37,INK,3.4,true)
		c.draw_arc(bolt+Vector2(1,1),16.,.1,TAU,37,Color(INK,.6),1.35,true)
		_line(c,bolt-Vector2(6,-1),bolt+Vector2(6,-1),2.5)
	for k in 6: _line(c,Vector2(119,314+k*3),Vector2(741,290+k*3),1.65,.63)
	# 线通到下面。米洛把红漂、木挡和两道摆弧一起画了。
	_line(c,Vector2(447,307),Vector2(409,394),2.3,.92)
	_pen(c,[Vector2(263,345),Vector2(285,346),Vector2(292,470),Vector2(279,477),Vector2(263,345)],3.)
	_pen(c,[Vector2(276,459),Vector2(328,450),Vector2(328,481),Vector2(279,489)],3.)
	_pen(c,[Vector2(558,343),Vector2(549,476),Vector2(594,475),Vector2(598,338)],3.1)
	for j in 7: _line(c,Vector2(562+j*5,346),Vector2(552+j*5,471),1.2,.58)
	for j in 8: _line(c,Vector2(289+j*5,458),Vector2(282+j*5,476),1.7,.67)
	for j in 3:
		c.draw_arc(Vector2(448,307),159.+j*6.,.98,1.55,32,Color(INK,.68),1.6,true)
		c.draw_arc(Vector2(448,307),160.+j*5.,1.85,2.36,21,Color(INK,.69),1.6,true)
	_pen(c,[Vector2(411,388),Vector2(408,411),Vector2(368,467)],3.3)
	var body:=[Vector2(413,391),Vector2(427,407),Vector2(418,435),Vector2(395,455),Vector2(371,459),Vector2(370,440),Vector2(383,411),Vector2(401,397),Vector2(413,391)]
	c.draw_colored_polygon(PackedVector2Array(body),Color(RED,.84))
	_pen(c,body,2.8,.86)
	_line(c,Vector2(385,415),Vector2(404,402),4.,.63,Color("e2ceae"))
	_line(c,Vector2(391,458),Vector2(371,445),6.,.86,Color("f8dabb"))

static func slip(c:CanvasItem,r:Rect2)->void:
	c.draw_texture_rect(Paper,Rect2(r.position+Vector2(3,6),r.size),false,Color("0406059c"))
	c.draw_texture_rect(Paper,r,false,Color("e0ddcf"))
	for n in 3:
		var a:=r.position+Vector2(r.size.x*(.28+n*.24),r.size.y*.14)
		var b:=a+Vector2(0,r.size.y*.72)
		c.draw_line(a,b,Color(BLUE,.34),1.4,true)
		_text(c,a+Vector2(10,r.size.y*.49),["I","II","III"][n],29)
	for n in 2:
		var y:=r.position.y+r.size.y*(.17+n*.68)
		c.draw_line(Vector2(r.position.x+26,y),Vector2(r.end.x-22,y),Color(BLUE,.38),1.2,true)

# 六棱黄漆铅笔，钝端朝着收银机。笔尖掉的漆和阴影跟着笔身走。
static func pencil(c:CanvasItem,tail:Vector2,rot:float,lift:float)->void:
	var shadow:=Color("080505").lerp(Color.TRANSPARENT,.19+lift*.59)
	c.draw_set_transform(tail+Vector2(2+7*lift,7+lift*31),rot)
	c.draw_line(Vector2(-188,0),Vector2(-4,0),shadow,15.,true)
	c.draw_set_transform(tail,rot)
	var wood:=PackedVector2Array([Vector2(-215,0),Vector2(-175,-9),Vector2(-175,9)])
	c.draw_colored_polygon(wood,Color("c69c6f"))
	c.draw_line(Vector2(-205,1),Vector2(-172,7),Color("845136"),3.,true)
	c.draw_line(Vector2(-216,0),Vector2(-201,0),Color("0e1212"),4.,true)
	var colors:=[Color("f3d081"),Color("c89239"),Color("905723"),Color("4c281d")]
	for i in 4:
		var x:=-179.-4.*sin(i)
		var y:=-6.+4.4*i
		c.draw_line(Vector2(x,y),Vector2(-3,y),colors[i],4.7,true)
		c.draw_line(Vector2(x+16,y+.9),Vector2(-12,y+1.5),Color("61382186"),.65,true)
	for i in 17:
		var a:=Vector2(-173.+fmod(i*59.1,152.),-6.+fmod(i*7.1,11.))
		c.draw_line(a,a+Vector2(4+i%7,.9),Color("ecd4a4aa"),1.,true)
	c.draw_line(Vector2(-4,-7),Vector2(-4,6),Color("8a3319"),8.,true)
	c.draw_line(Vector2(-8,-7),Vector2(-8,6),Color("421e11"),1.4,true)
	c.draw_line(Vector2(-6,-6),Vector2(-3,-6),Color("f7dea9"),2.7,true)
	c.draw_set_transform(Vector2.ZERO)

const SCALE_RECT:=Rect2(506,282,588,315)
const SCALE_SHIFT:=Vector2(403,-43)

static func weigh_ink(near:=false)->Ink:
	var ink:=Ink.new()
	var ratio:=1.22 if near else 1.
	ink.frame=Transform2D(0.,Vector2.ONE*ratio,0.,SCALE_SHIFT+SCALE_RECT.get_center()*(1.-ratio))
	ink.write(Vector2(664,354),"WAREHOUSE   7","七号仓",T.px(T.TAB),BLUE,T.display())
	for i in 3:
		var y:=416.+i*55
		ink.write(Vector2(574,y),["Vessel","Cargo","Total"][i],["船名","货物","总重"][i],T.px(T.BODY),BLUE,T.display())
		ink.write(Vector2(803,y),["Dawn   IV","Scrap copper","3.5   t"][i],["黎明四号","废铜","3.5 吨"][i],T.px(T.BODY),INK,T.display())
	return ink

static func weigh(c:CanvasItem,ink:Ink=null)->void:
	if not ink: ink=weigh_ink()
	c.draw_set_transform_matrix(ink.frame)
	var r:=SCALE_RECT
	c.draw_texture_rect(Paper,Rect2(r.position+Vector2(8,15),r.size),false,Color("050807bf"))
	c.draw_texture_rect(Paper,r,false,Color("e0e5e1"))
	for i in 4:
		var y:=378.+i*55
		c.draw_line(Vector2(550,y),Vector2(1050,y),Color(BLUE,.49),1.65,true)
	ink.draw(c)

static func phone_image(center:Vector2,ratio:float)->Rect2:
	var extent:=Vector2(607,399)*ratio
	return Rect2(center+Vector2(34,-11)*ratio-extent*.5,extent)

static func phone_ink(center:Vector2,ratio:float,west:bool)->Ink:
	var rect:=phone_image(center,ratio)
	return lettering(rect,true) if west else Ward.lettering(false,rect,T.large,T.deep)

static func phone(c:CanvasItem,center:Vector2,ratio:float,cn:=false,west:=false)->void:
	# 使用手里那部手机的机壳和屏幕开口，横过来放照片。
	var body:=Rect2(-318,-441,636,882)
	c.draw_set_transform(center+Vector2(7,15),PI*.5,Vector2.ONE*ratio)
	c.draw_texture_rect(Phone,body,false,Color("050607b4"))
	c.draw_set_transform(center,PI*.5,Vector2.ONE*ratio)
	c.draw_texture_rect(Phone,body,false,Color("e3e7e6"))
	c.draw_rect(Rect2(-255,-338,487,607),Color("10171c"))
	var image_area:=phone_image(center,ratio)
	c.draw_set_transform(Vector2.ZERO)
	if west: manual(c,image_area,true,cn)
	else: Ward.draw_sheet(c,false,image_area,T.large,T.deep,cn)
	c.draw_rect(image_area,Color("92c9dc1c"))
