extends RefCounted
## 印刷标题和钢印用港务字体，手写留言用书体。释读在右侧，随当前面更换。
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
var back_body:=""

func _init(subject:String,read:Dictionary) -> void:
	id=subject
	seen=read.has(subject.trim_prefix("story_"))
	if not seen: return
	match id:
		"story_receipt": back_body="半斤铜丝，两只弹簧。\n从夜班工钱里支。"
		"story_ticket": back_body="「请让座给抱孩子的乘客。」"

static func _write(c:CanvasItem,x:float,y:float,words:String,px:=22,tone:=INK) -> void:
	var face:=T.display() if words==words.to_upper() else T.story()
	c.draw_string(face,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

static func _bed(c:CanvasItem,frame:Rect2,texture:Texture2D,src:Rect2,tint:Color,back:bool) -> void:
	var pivot:=Vector2(frame.end.x,frame.position.y) if back else frame.position
	var scale:=Vector2(-1,1) if back else Vector2.ONE
	c.draw_set_transform(pivot,0.,scale)
	c.draw_texture_rect_region(texture,Rect2(3*scale.x,6,frame.size.x,frame.size.y),src,Color("07080ab0"))
	c.draw_texture_rect_region(texture,Rect2(Vector2.ZERO,frame.size),src,tint)
	c.draw_set_transform(frame.position)

func paint(c:Node2D,frame:Rect2,back:bool) -> void:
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
	c.draw_set_transform(Vector2.ZERO)

static func _wages(c:CanvasItem) -> void:
	_write(c,112,40,"NIGHT PAYROLL",23,BLUE)
	_write(c,30,91,"ID      LONG NIGHT")
	_write(c,30,136,"Ridge / Winding Shed")
	_write(c,30,186,"Days")
	for i in 7:
		var p:=Vector2(123+i*42,177)
		c.draw_circle(p,16,RED,false,1.7,true)
		_write(c,p.x-6,p.y+7,str(i+1),19,RED)
	_write(c,30,244,"Signed")
	Pencil.line(c,Vector2(134,249),Vector2(380,249),LINE,1.6)

func _receipt(c:CanvasItem,back:bool) -> void:
	var heading:="PARTS ISSUED" if back else "GANTRY REPAIR"
	_write(c,111,41,heading,23,BLUE)
	for i in 2:
		var x:=42+i*186
		var part:Rect2=Pencil.CROPS.coil if i==0 else Pencil.CROPS.spring
		if back and i==1:
			for j in 2:
				c.draw_texture_rect_region(Pencil.PACK,Rect2(x-3+j*64,74+j*34,87,63),part,Color("453832"))
		else:
			c.draw_texture_rect_region(Pencil.PACK,Rect2(x+15,72,107,91),part,Color("453832"))
		if back: _write(c,x-9,199,"250 g Cu wire" if i==0 else "2 springs",19)
		else: _write(c,x-14,199,"LONG NIGHT "+str(i+1),17)
	Pencil.line(c,Vector2(34,218),Vector2(382,218),LINE,1.6)
	if not seen: return
	if back:
		_write(c,38,272,"Charge to night payroll.",22,RED)
	else:
		_write(c,38,252,"Typhoon alarm")
		_write(c,38,291,"Test bell on crane rail",22,RED)

static func _ticket(c:CanvasItem,back:bool) -> void:
	if back:
		_write(c,39,78,"NIGHT MARKET",23,BLUE)
		_write(c,39,137,"Please offer your seat",22,BLUE)
		_write(c,39,180,"to anyone carrying a child.",22,BLUE)
		return
	_write(c,69,63,"NIGHT MARKET  /  LAST CAR",19,BLUE)
	for i in 2:
		var p:=Vector2(136+180*i,128)
		var ink:=BLUE if i else RED
		for radius in [42.,37.]: c.draw_circle(p,radius,ink,false,1.8,true)
		_write(c,p.x-57,204,"JUNCTION" if i else "AIR SHAFT",18,ink)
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
	_write(c,103,42,"LOST AND FOUND",23,BLUE)
	_write(c,30,88,"Plaid umbrella",21)
	for i in 4:
		var y:=135+i*46
		Pencil.line(c,Vector2(27,y+9),Vector2(393,y+9),LINE)
		_write(c,35,y,str(i+1)+".",20)
		if i<3:
			_write(c,82,y,"Claimed",21,BLUE)
			_write(c,240,y,"Returned",21,RED)
		else: _write(c,82,y,"Raining? Take it.",21,BLUE)

func _watch(c:CanvasItem) -> void:
	_write(c,98,43,"WINDLASS LOG",22,BLUE)
	if seen:
		_write(c,29,105,"Night patrol: Huajuan",21)
		_write(c,29,148,"Cleared for solo rounds.",21)
		_write(c,29,191,"Pay: two fish a week.",21,BLUE)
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
	for i in 4:
		var text:String=["Hold tight.","Ten steps","and I'll feel","your hand."][i]
		var p:=Vector2(43,117+i*50)
		_write(c,p.x+.9,p.y+1.2,text,20,Color("fcf3d7"))
		_write(c,p.x,p.y,text,20,Color("803823"))

static func _kite(c:CanvasItem) -> void:
	for k in range(12,425,28): c.draw_line(Vector2(k,9),Vector2(k,293),Color("48748b6a"),1.)
	for k in range(13,296,28): c.draw_line(Vector2(11,k),Vector2(410,k),Color("48748b6a"),1.)
	_write(c,28,38,"Dad sells tickets on the tram.")
	_write(c,28,81,"It can't stop at West Lane.")
	_write(c,28,124,"I want to touch his hand.")
	_write(c,28,165,"Just once.")
	_write(c,29,166,"Just once.",22,Color("211909be"))
	Pencil.line(c,Vector2(26,176),Vector2(154,173),INK,1.8)
	_write(c,41,235,"Come by the darkroom.",21,BLUE)
	_write(c,41,276,"I'll print the windows for you.",21,BLUE)

func _splice(c:CanvasItem) -> void:
	_write(c,109,42,"SILVER TOWER",23,BLUE)
	if not seen: return
	_write(c,41,100,"RED",20,RED)
	_write(c,311,100,"WHITE",20,BLUE)
	_write(c,27,281,"BEACON",18)
	_write(c,328,281,"SIGN",18)
	Pencil.line(c,Vector2(68,117),Vector2(353,242),RED,5.)
	Pencil.line(c,Vector2(355,117),Vector2(66,242),INK,7.)
	Pencil.line(c,Vector2(355,117),Vector2(66,242),Color("fffaec"),4.)
	c.draw_arc(Vector2(213,188),76,.15,5.94,80,Color("79472b71"),3.5,true)
	_write(c,162,281,"CELLAR",18,BLUE)

func _signal(c:CanvasItem) -> void:
	_write(c,105,41,"SIGNAL LOG",23,BLUE)
	if not seen: return
	_write(c,45,108,"Fog Point Light")
	for i in 3:
		var p:=Vector2(55+i*71,175)
		Pencil.line(c,p,p+Vector2(144 if i==2 else 39,0),RED,9.)
	_write(c,30,252,"Short   Short     Long",21,BLUE)
