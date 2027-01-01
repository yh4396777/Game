extends RefCounted
## 只看当前夜探已经记下的事实。选哪头交票仍由现场的 confirm 决定。
const Ink = preload("res://ui/field_ink.gd")
const T = preload("res://ui/theme.gd")
const Content = preload("res://core/content.gd")
const ART = preload("res://art/shore_supper.png")
const ID := ["story_apron_lamp","story_meal_basket","story_supper_bell","story_wage_ticket"]
const BELL := Rect2(98,13,327,493)
const BOX := Rect2(535,46,464,443)
const BASKET := Rect2(1080,1,390,502)
const LAMP := Rect2(64,518,377,497)
const TICKET := Rect2(519,617,495,281)
const WAGE := Rect2(1100,527,360,477)
const BLUE := Color("162936")
const SEAL := Color("8c3022")
static var _words:Dictionary=Content.table("trail_stories").objects
var id:String
var seen:bool
var pending:bool
var ticket:bool
var first:bool

# 轴套、箱盖、铜铃支架始终留在原位。图集上的黄铜轴心也是拖动时的圆心。
const HINGE:=Vector2(924,255)
const KNOB:=Vector2(965,133)
const TURN:=2.02
const DRAW:=82.
static var _case:=PackedVector2Array([Vector2(535,46),Vector2(934,46),Vector2(934,155),
	Vector2(920,187),Vector2(919,238),Vector2(932,244),Vector2(939,274),
	Vector2(920,283),Vector2(920,489),Vector2(535,489)])
static var _arm:=PackedVector2Array([Vector2(911,248),Vector2(940,158),Vector2(935,113),
	Vector2(998,99),Vector2(998,169),Vector2(970,175),Vector2(934,254)])
var travel:=0.

func bell() -> bool:
	return id=="story_supper_bell"

func _box_position()->Vector2:
	return Vector2(63 if seen else 116,293)

func handle(t:float)->Vector2:
	if bell(): return Vector2(347,730+DRAW*t)
	var tip:=HINGE+(KNOB-HINGE).rotated(TURN*t)
	return _box_position()+(tip-BOX.position)*.95

func catches(p:Vector2)->bool:
	if not pending: return false
	if bell(): return Rect2(308,590,78,193).has_point(p)
	var end:=handle(0.)
	var grip:=end+(HINGE-KNOB)*.62
	return Geometry2D.get_closest_point_to_segment(p,end,grip).distance_to(p)<40.

# 跟着把手走弧线或直着往下扳都可以，抽手、横扫出箱体则作废。
func stroke(delta:Vector2)->float:
	if bell():
		if absf(delta.x)>97. or delta.y< -52. or delta.y>191.: return -1.
		return clampf(delta.y/DRAW,0.,1.)
	if delta.x< -58. or delta.x>181. or delta.y< -52. or delta.y>301.: return -1.
	var arm:=(KNOB-HINGE)*.95
	var angle:=arm.angle_to(arm+delta)
	return clampf(angle/TURN,0.,1.)

static func _metal(c:CanvasItem,shape:PackedVector2Array,origin:Vector2,tint:Color)->void:
	var uv:=PackedVector2Array()
	var points:=PackedVector2Array()
	var shade:=PackedVector2Array()
	for p in shape:
		uv.append(p/ART.get_size())
		points.append(p-origin)
		shade.append(p-origin+Vector2(6,10))
	c.draw_colored_polygon(shade,Color("060807a8"),uv,ART)
	c.draw_colored_polygon(points,tint,uv,ART)

# 铜杆压在轴帽背后，转动后仍由同一颗螺钉遮住断面。
static func _cap(c:CanvasItem,pin:Vector2,tint:Color)->void:
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for n in 24:
		var normal:=Vector2.from_angle(n*TAU/24.)
		points.append(pin+normal*Vector2(17,21))
		uv.append((Vector2(134.5,76.)+normal*9.6)/ART.get_size())
	c.draw_set_transform(Vector2.ZERO)
	c.draw_colored_polygon(points,tint,uv,ART)

func _lever(c:CanvasItem,phase:float)->void:
	var origin:=_box_position()
	var pin:=origin+(HINGE-BOX.position)*.95
	var tint:=Color("d0c8bc") if seen else Color.WHITE
	c.draw_set_transform(origin,0.,Vector2(.95,.95))
	_metal(c,_case,BOX.position,tint)
	c.draw_set_transform(pin,TURN*(1. if seen else travel),Vector2(.95,.95))
	_metal(c,_arm,HINGE,tint)
	_cap(c,pin,tint)
	c.draw_set_transform(origin)
	if pending or (first and phase<1.):
		# 票有一截始终露在槽外，松开扳杆后才被完全收走。
		var height:=109.*(1.-travel*.42 if pending else .58*clampf(1.-phase*2.,0.,1.))
		if height>0.:
			var lower:=Rect2(TICKET.position+Vector2(0,TICKET.size.y*(1.-height/109.)),Vector2(TICKET.size.x,TICKET.size.y*height/109.))
			_print(c,lower,Rect2(81,146,177,height))
	if seen:
		c.draw_set_transform(_wage_at(phase),.075)
		_print(c,WAGE,Rect2(0,0,280,371))
		c.draw_line(Vector2(32,339),Vector2(162,339),Color("554c43ad"),1.5,true)

func _wage_at(phase:float)->Vector2:
	return Vector2(346,391+(156.*maxf(0.,1.-phase*1.4) if first else 0.))

func _bell(c:CanvasItem,phase:float)->void:
	var swing:=.15*sin(phase*TAU*1.4)*(1.-phase) if first else 0.
	var slip:=travel*DRAW
	# 以支架上的铜环为轴，绳结和垂绳独立走，麻绳的粗细不随行程变化。
	c.draw_set_transform(Vector2(346,312),swing,Vector2.ONE*1.014)
	var tint:=Color.WHITE if pending or seen else Color("bab9b4")
	_print(c,Rect2(98,13,327,357),Rect2(-192,-41,327,357),tint)
	var y:=316.
	while y<377.+slip:
		var n:=minf(27.,377.+slip-y)
		c.draw_texture_rect_region(ART,Rect2(-35,y,75,n),Rect2(255,370,75,n),tint)
		y+=n
	_print(c,Rect2(255,431,75,75),Rect2(-35,377.+slip,75,75),tint)
	if pending or seen:
		c.draw_set_transform(_stub_at(phase),-.09)
		_small_ticket(c,seen)

func _stub_at(phase:float)->Vector2:
	return Vector2(85+travel*14.,569+30.*pow(1.-phase,3.)-travel*21.)

func _init(subject:String,read:Dictionary,choice:String,line:String) -> void:
	id=subject
	var key:=subject.trim_prefix("story_")
	seen=read.has(key)
	pending=choice!=""
	first=seen and line==_words[key].line
	ticket=key=="meal_basket" and seen and not (read.has("supper_bell") or read.has("wage_ticket"))

static func _print(c:CanvasItem,src:Rect2,rect:Rect2,tint:=Color.WHITE) -> void:
	c.draw_texture_rect_region(ART,Rect2(rect.position+Vector2(9,13),rect.size),src,Color("050709a0"))
	c.draw_texture_rect_region(ART,Rect2(rect.position+Vector2(3,5),rect.size),src,Color("02050680"))
	c.draw_texture_rect_region(ART,rect,src,tint)

static func _mark(c:CanvasItem,at:Vector2,text:String,px:int,ink:Color) -> void:
	var measure:=T.display().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	c.draw_rect(Rect2(at.x-6,at.y-px,measure.x+12,px+10),ink,false,2.,true)

static func stub(back:bool) -> Ink:
	var ink:=Ink.new()
	var text:String=_words.meal_basket.back_ink if back else _words.meal_basket.front_ink
	var zh:=["劳您拿着这张票，","去粮仓外沿退了吧。","我儿还欠船上的饭钱。"] if back else ["师傅，劳您到干船坞拉铃。","我妈来送船，","别叫她饿着回去。"]
	var tone:=Color("413027") if back else BLUE
	ink.at(Vector2(45 if back else 53,0),.017 if back else -.013)
	ink.write(Vector2(0,63),"RETURN STUB" if back else "ONE SUPPER","退票存根" if back else "晚饭一份",21,tone)
	if not back: ink.write(Vector2(235,63),"1/2 DAY","半天工钱",20,SEAL)
	var i:=0
	for line in text.split("\n"):
		ink.write(Vector2(0,113+i*40),line,zh[i],22,tone)
		i+=1
	return ink

static func paint_ticket(page:Node2D,frame:Rect2,back:bool,ink:Ink) -> void:
	page.draw_texture_rect_region(ART,Rect2(frame.position+Vector2(4,6),frame.size),TICKET,Color("010407aa"))
	if back: page.draw_set_transform(Vector2(frame.get_center().x*2,0),0.,Vector2(-1,1))
	page.draw_texture_rect_region(ART,frame,TICKET,Color("ebe8db") if back else Color.WHITE)
	if not back:
		page.draw_set_transform_matrix(Transform2D(0.,frame.position)*ink.frame)
		_mark(page,Vector2(235,63),"1/2 DAY",20,SEAL)
	ink.draw(page,Transform2D(0.,frame.position))

func lettering(ink:Ink,phase:float) -> void:
	ink.clear()
	var lift:=pow(1.-phase,3.)
	match id:
		"story_apron_lamp":
			ink.at(Vector2(249 if seen else 329,(563 if seen else 616)+16*lift),-.06)
			if seen:
				ink.write(Vector2(42,53),"TICKETS AT WINDLASS","饭票在起锚机旁。",18,BLUE)
				ink.write(Vector2(42,83),"1 MEAL   1/2 DAY'S PAY","一顿饭扣半天工钱。",18,BLUE)
				ink.write(Vector2(42,121),"Once the stove is lit,","开火以后，",18,BLUE)
				ink.write(Vector2(42,149),"coal for refunded meals","退票的煤钱",18,BLUE)
				ink.write(Vector2(42,177),"is billed to the kitchen hand.","由当班帮厨出。",18,BLUE)
			else:
				ink.write(Vector2(46,84),"MESS","伙房",39,BLUE)
		"story_supper_bell":
			if pending or seen:
				ink.at(_stub_at(phase),-.09)
				ink.write(Vector2(37,55),"ONE SUPPER","晚饭一份",22,BLUE)
				if seen: ink.write(Vector2(73,95),"SERVED","已领饭",20,SEAL)
				else: ink.write(Vector2(37,95),"1/2 DAY'S PAY","半天工钱",18,BLUE)
		"story_wage_ticket":
			ink.at(_box_position())
			ink.write(Vector2(74,313),"REFUNDS","退票",36,Color("d7c7a6"))
			if seen:
				ink.at(_wage_at(phase),.075)
				ink.write(Vector2(41,77),"COAL CHARGE","煤钱",25,SEAL)
				ink.write(Vector2(33,125),"Kitchen hand","当班帮厨",22,T.PEN)
				ink.write(Vector2(33,166),"Deduct from pay","从工钱里扣。",22,T.PEN)
				ink.write(Vector2(28,238),"Next month, please.","求您下个月再扣。",19,BLUE)
				ink.write(Vector2(35,302),"Foreman","领班",19,T.PEN)
			elif pending: ink.write(Vector2(119,214-travel*46.),"SUPPER","晚饭",20,BLUE)

func draw(c:CanvasItem,phase:float) -> void:
	var rest:=1.-phase
	var lift:=rest*rest*rest
	match id:
		"story_meal_basket":
			if ticket:
				c.draw_set_transform(Vector2(340,209+65*lift),.09*rest)
				_print(c,BASKET,Rect2(-151,0,302,389),Color("9b9996"))
			else:
				c.draw_set_transform(Vector2(335,278+42*lift),.1*rest)
				_print(c,BASKET,Rect2(-176,0,352,453),Color.WHITE if seen else Color("777d82"))
		"story_apron_lamp":
			c.draw_set_transform(Vector2(323,270),-.05*rest)
			_print(c,LAMP,Rect2(-179,0,358,472),Color("747d89").lerp(Color.WHITE,phase) if seen else Color("484d56"))
			if seen:
				c.draw_set_transform(Vector2(249,563+16*lift),-.06)
				_print(c,TICKET,Rect2(0,0,354,212),Color("fff0d8"))
			else:
				c.draw_set_transform(Vector2(329,616+16*lift),-.06)
				_print(c,TICKET,Rect2(0,0,241,137),Color("9e9c91"))
		"story_supper_bell": _bell(c,phase)
		"story_wage_ticket": _lever(c,phase)
	c.draw_set_transform(Vector2.ZERO)

static func _small_ticket(c:CanvasItem,used:bool) -> void:
	_print(c,TICKET,Rect2(0,0,235,133))
	if used: _mark(c,Vector2(73,95),"SERVED",20,SEAL)
