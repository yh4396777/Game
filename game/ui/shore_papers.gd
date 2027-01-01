extends RefCounted
## 印刷标题和钢印用港务字体，手写留言用书体。翻面只看朝外的那层墨。
const Ink = preload("res://ui/field_ink.gd")
const T = preload("res://ui/theme.gd")
const Pencil = preload("res://ui/charcoal.gd")
const Supper = preload("res://ui/shore_supper.gd")
const PAGE = preload("res://art/freight_slip.png")
const TAG = preload("res://art/pickup/slips.png")
const SIZE := {
	"story_punch":Vector2(425,292),"story_receipt":Vector2(420,320),
	"story_ticket":Vector2(446,254),"story_lost":Vector2(422,317),
	"story_kite_request":Vector2(434,316),"story_oar":Vector2(387,322),
	"story_knot":Vector2(238,340),"story_splice":Vector2(436,319),
	"story_mast":Vector2(404,312)
}
const BLUE := Color("192f42")
const INK := Color("2d231b")
const RED := Color("8e3627")
const LINE := Color("44566280")
var id:String
var seen:bool
var reversible:bool

func _init(subject:String,read:Dictionary) -> void:
	id=subject
	seen=read.has(subject.trim_prefix("story_"))
	reversible=seen and id in ["story_receipt","story_ticket"]

func lettering(back:bool) -> Ink:
	var ink:=Ink.new()
	match id:
		"story_punch":
			ink.write(Vector2(112,40),"NIGHT PAYROLL","夜班工资单",23,BLUE)
			ink.write(Vector2(30,91),"ID      LONG NIGHT","工号　长夜",22,INK)
			ink.write(Vector2(30,136),"Ridge / Winding Shed","斜屋脊、绕线棚",22,INK)
			ink.write(Vector2(30,186),"Days","出勤天数",22,INK)
			ink.write(Vector2(30,244),"Signed","签收",22,INK)
		"story_receipt":
			ink.write(Vector2(111,41),"PARTS ISSUED" if back else "GANTRY REPAIR","领料单" if back else "天车检修单",23,BLUE)
			for i in 2:
				var x:=42+i*186
				if back: ink.write(Vector2(x-9,199),"250 g Cu wire" if i==0 else "2 springs","半斤铜丝" if i==0 else "两只弹簧",19,INK)
				else: ink.write(Vector2(x-14,199),"LONG NIGHT "+str(i+1),"长夜 "+str(i+1),17,INK)
			if seen:
				if back: ink.write(Vector2(38,272),"Charge to night payroll.","从夜班工钱里支。",22,RED)
				else:
					ink.write(Vector2(38,252),"Typhoon alarm","台风警报器",22,INK)
					ink.write(Vector2(38,291),"Test bell on crane rail","试铃在天车道。",22,RED)
		"story_ticket":
			if back:
				ink.write(Vector2(39,78),"NIGHT MARKET","夜市",23,BLUE)
				ink.write(Vector2(39,137),"Please offer your seat","请给抱孩子的乘客让座。",22,BLUE)
				ink.write(Vector2(39,180),"to anyone carrying a child.","请给抱孩子的乘客让座。",22,BLUE)
			else:
				ink.write(Vector2(69,63),"NIGHT MARKET  /  LAST CAR","夜市末班车",19,BLUE)
				ink.write(Vector2(79,204),"AIR SHAFT","风井口",18,RED)
				ink.write(Vector2(259,204),"JUNCTION","换轨岔口",18,BLUE)
		"story_lost":
			ink.write(Vector2(103,42),"LOST AND FOUND","失物招领",23,BLUE)
			ink.write(Vector2(30,88),"Plaid umbrella","格子伞",21,INK)
			for i in 3:
				var y:=135+i*46
				ink.write(Vector2(82,y),"Claimed","已认领",21,BLUE)
				ink.write(Vector2(240,y),"Returned","已归还",21,RED)
			ink.write(Vector2(82,273),"Raining? Take it.","下雨请自取。",21,BLUE)
		"story_oar":
			ink.write(Vector2(98,43),"WINDLASS LOG","起锚机值班簿",22,BLUE)
			if seen:
				ink.write(Vector2(29,105),"Night patrol: Huajuan","夜巡员　花卷",21,INK)
				ink.write(Vector2(29,148),"Cleared for solo rounds.","准许单独巡夜。",21,INK)
				ink.write(Vector2(29,191),"Pay: two fish a week.","每周两条鱼。",21,BLUE)
		"story_knot":
			for i in 4:
				var text:String=["Hold tight.","Ten steps","and I'll feel","your hand."][i]
				var zh:String=["牵紧。","再往前十步，","我就能摸到","你的手。"][i]
				var p:=Vector2(43,117+i*50)
				ink.write(Vector2(p.x+.9,p.y+1.2),text,"",20,Color("fcf3d7"))
				ink.write(Vector2(p.x,p.y),text,zh,20,Color("803823"))
		"story_kite_request":
			ink.write(Vector2(28,38),"Dad sells tickets on the tram.","爸爸在电车上卖票。",22,INK)
			ink.write(Vector2(28,81),"It can't stop at West Lane.","电车在西巷不停。",22,INK)
			ink.write(Vector2(28,124),"I want to touch his hand.","我想摸摸他的手。",22,INK)
			ink.write(Vector2(28,165),"Just once.","一下就好。",22,INK)
			ink.write(Vector2(29,166),"Just once.","",22,Color("211909be"))
			ink.write(Vector2(41,235),"Come by the darkroom.","来一趟晒相台。",21,BLUE)
			ink.write(Vector2(41,276),"I'll print the windows for you.","我给你印一串车窗。",21,BLUE)
		"story_splice":
			ink.write(Vector2(109,42),"SILVER TOWER","银厦",23,BLUE)
			if seen:
				ink.write(Vector2(41,100),"RED","红线",20,RED)
				ink.write(Vector2(311,100),"WHITE","白线",20,BLUE)
				ink.write(Vector2(27,281),"BEACON","塔灯",18,INK)
				ink.write(Vector2(328,281),"SIGN","招牌",18,INK)
				ink.write(Vector2(162,281),"CELLAR","地窖",18,BLUE)
		"story_mast":
			ink.write(Vector2(105,41),"SIGNAL LOG","信号记录",23,BLUE)
			if seen:
				ink.write(Vector2(45,108),"Fog Point Light","雾角灯塔",22,INK)
				ink.write(Vector2(30,252),"Short   Short     Long","两短一长",21,BLUE)
	return ink

static func _bed(c:CanvasItem,frame:Rect2,texture:Texture2D,src:Rect2,tint:Color,back:bool) -> void:
	var pivot:=Vector2(frame.end.x,frame.position.y) if back else frame.position
	var scale:=Vector2(-1,1) if back else Vector2.ONE
	c.draw_set_transform(pivot,0.,scale)
	c.draw_texture_rect_region(texture,Rect2(3*scale.x,6,frame.size.x,frame.size.y),src,Color("07080ab0"))
	c.draw_texture_rect_region(texture,Rect2(Vector2.ZERO,frame.size),src,tint)
	c.draw_set_transform(frame.position)

func paint(c:Node2D,frame:Rect2,back:bool,ink:Ink) -> void:
	match id:
		"story_ticket":
			_bed(c,frame,Supper.ART,Supper.TICKET,Color("ffe3c4"),back)
			_ticket(c,back)
		"story_knot":
			_bed(c,frame,TAG,Rect2(Vector2.ZERO,TAG.get_size()),Color("edeae1"),false)
			_stitches(c)
		"story_kite_request":
			_bed(c,frame,PAGE,Rect2(0,179,1120,812),Color("e9eff0"),false)
			_kite(c)
		_:
			_bed(c,frame,PAGE,Rect2(0,1,1120,887),Color("eee9dc"),back)
			match id:
				"story_punch": _wages(c)
				"story_receipt": _receipt(c,back)
				"story_lost": _lost(c)
				"story_oar": _watch(c)
				"story_splice": _splice(c)
				"story_mast": _signal(c)
	ink.draw(c,Transform2D(0.,frame.position))

static func _wages(c:CanvasItem) -> void:
	for i in 7:
		var p:=Vector2(123+i*42,177)
		c.draw_circle(p,16,RED,false,1.7,true)
		c.draw_string(T.display(),p+Vector2(-6,7),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,19,RED)
	Pencil.line(c,Vector2(134,249),Vector2(380,249),LINE,1.6)

func _receipt(c:CanvasItem,back:bool) -> void:
	for i in 2:
		var x:=42+i*186
		var part:Rect2=Pencil.CROPS.coil if i==0 else Pencil.CROPS.spring
		if back and i==1:
			for j in 2:
				c.draw_texture_rect_region(Pencil.PACK,Rect2(x-3+j*64,74+j*34,87,63),part,Color("453832"))
		else:
			c.draw_texture_rect_region(Pencil.PACK,Rect2(x+15,72,107,91),part,Color("453832"))
	Pencil.line(c,Vector2(34,218),Vector2(382,218),LINE,1.6)

static func _ticket(c:CanvasItem,back:bool) -> void:
	if back:
		return
	for i in 2:
		var p:=Vector2(136+180*i,128)
		var ink:=BLUE if i else RED
		for radius in [42.,37.]: c.draw_circle(p,radius,ink,false,1.8,true)
		if i==0:
			c.draw_circle(p,4,ink)
			for j in 4:
				var axis:=Vector2.from_angle(PI*.5*j+.19)
				var tangent:=axis.orthogonal()
				c.draw_colored_polygon(PackedVector2Array([p+axis*3,p+axis*15+tangent*8,
					p+axis*27+tangent*4,p+axis*29-tangent*9,p+axis*14-tangent*4]),ink)
		else:
			var jaw:=p+Vector2(10,-10)
			c.draw_arc(jaw,10,-.05,PI*1.53,28,ink,6.,true)
			c.draw_line(jaw+Vector2(-7,7),p+Vector2(-13,13),ink,7.,true)
			c.draw_circle(p+Vector2(-15,15),5,ink,false,4.,true)

static func _lost(c:CanvasItem) -> void:
	for i in 4:
		var y:=135+i*46
		Pencil.line(c,Vector2(27,y+9),Vector2(393,y+9),LINE)
		c.draw_string(T.display(),Vector2(35,y),str(i+1)+".",HORIZONTAL_ALIGNMENT_LEFT,-1,20,INK)

func _watch(c:CanvasItem) -> void:
	var at:=Vector2(299,254)
	c.draw_circle(at,17,Color("3c3329cf"))
	for i in 4:
		var digit:=Vector2.from_angle(-2.56+.68*i)
		c.draw_circle(at+digit*31,8.+sin(i*1.2),Color("443128c8"))
		for j in 5:
			var fuzz:=Vector2.from_angle(i+j*5.2)
			c.draw_circle(at+digit*31+fuzz*8,.7+j*.2,Color("43271988"))

static func _stitches(c:CanvasItem) -> void:
	for x in [29,208]:
		for j in 27:
			var a:=Vector2(x+sin(j)*.8,88+j*8.)
			c.draw_line(a,a+Vector2(1,5),Color("815b46b3"),2.2,true)

static func _kite(c:CanvasItem) -> void:
	for k in range(12,425,28): c.draw_line(Vector2(k,9),Vector2(k,293),Color("48748b6a"),1.)
	for k in range(13,296,28): c.draw_line(Vector2(11,k),Vector2(410,k),Color("48748b6a"),1.)
	Pencil.line(c,Vector2(26,176),Vector2(154,173),INK,1.8)

func _splice(c:CanvasItem) -> void:
	if not seen: return
	Pencil.line(c,Vector2(68,117),Vector2(353,242),RED,5.)
	Pencil.line(c,Vector2(355,117),Vector2(66,242),INK,7.)
	Pencil.line(c,Vector2(355,117),Vector2(66,242),Color("fffaec"),4.)
	c.draw_arc(Vector2(213,188),76,.15,5.94,80,Color("79472b71"),3.5,true)

func _signal(c:CanvasItem) -> void:
	if not seen: return
	for i in 3:
		var p:=Vector2(55+i*71,175)
		Pencil.line(c,p,p+Vector2(144 if i==2 else 39,0),RED,9.)
