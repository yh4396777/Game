extends RefCounted
## 只看当前夜探已经记下的事实。选哪头交票仍由现场的 confirm 决定。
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

func _init(subject:String,read:Dictionary,choice:String,line:String) -> void:
	id=subject
	var key:=subject.trim_prefix("story_")
	seen=read.has(key)
	pending=choice!=""
	first=seen and line==_words[key].line
	ticket=key=="meal_basket" and seen and not (read.has("supper_bell") or read.has("wage_ticket"))

func copy(back:bool) -> String:
	var words:String=_words.meal_basket.back if back else _words.meal_basket.front
	var detail:="两头牵着一根绳。就这么一张票。" if back else "背面还有铅笔字。"
	return "「"+words+"」\n"+detail

static func _ink(c:CanvasItem,p:Vector2,line:String,px:int,ink:Color) -> void:
	var face:=T.display() if line==line.to_upper() else T.story()
	c.draw_string(face,p,line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

static func _print(c:CanvasItem,src:Rect2,rect:Rect2,tint:=Color.WHITE) -> void:
	c.draw_texture_rect_region(ART,Rect2(rect.position+Vector2(9,13),rect.size),src,Color("050709a0"))
	c.draw_texture_rect_region(ART,Rect2(rect.position+Vector2(3,5),rect.size),src,Color("02050680"))
	c.draw_texture_rect_region(ART,rect,src,tint)

static func _mark(c:CanvasItem,at:Vector2,text:String,px:int,ink:Color) -> void:
	var measure:=T.display().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	c.draw_rect(Rect2(at.x-6,at.y-px,measure.x+12,px+10),ink,false,2.,true)
	_ink(c,at,text,px,ink)

# 英文原笔迹和中文释读由同一面驱动。
static func paint_ticket(page:Node2D,frame:Rect2,back:bool) -> void:
	page.draw_texture_rect_region(ART,Rect2(frame.position+Vector2(4,6),frame.size),TICKET,Color("010407aa"))
	if back: page.draw_set_transform(Vector2(frame.get_center().x*2,0),0.,Vector2(-1,1))
	page.draw_texture_rect_region(ART,frame,TICKET,Color("ebe8db") if back else Color.WHITE)
	var text:String=_words.meal_basket.back_ink if back else _words.meal_basket.front_ink
	var ink:=Color("413027") if back else BLUE
	page.draw_set_transform(frame.position+Vector2(45 if back else 53,0),.017 if back else -.013)
	_ink(page,Vector2(0,63),"RETURN STUB" if back else "ONE SUPPER",21,ink)
	if not back: _mark(page,Vector2(235,63),"1/2 DAY",20,SEAL)
	var y:=113
	for line in text.split("\n"):
		_ink(page,Vector2(0,y),line,22,ink)
		y+=40
	page.draw_set_transform(Vector2.ZERO)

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
				_ink(c,Vector2(42,53),"TICKETS AT WINDLASS",18,BLUE)
				_ink(c,Vector2(42,83),"1 MEAL   1/2 DAY'S PAY",18,BLUE)
				_ink(c,Vector2(42,121),"Once the stove is lit,",18,BLUE)
				_ink(c,Vector2(42,149),"refunds cost the kitchen",18,BLUE)
				_ink(c,Vector2(42,177),"hand the price of the coal.",18,BLUE)
			else:
				c.draw_set_transform(Vector2(329,616+16*lift),-.06)
				_print(c,TICKET,Rect2(0,0,241,137),Color("9e9c91"))
				_ink(c,Vector2(46,84),"MESS",39,BLUE)
		"story_supper_bell":
			var swing:=.15*sin(phase*TAU*1.4)*rest if first else 0.
			c.draw_set_transform(Vector2(350,287),swing)
			_print(c,BELL,Rect2(-198,-16,332,500),Color.WHITE if pending or seen else Color("bab9b4"))
			if pending or seen:
				c.draw_set_transform(Vector2(85,569+30*lift),-.09)
				_small_ticket(c,seen)
		"story_wage_ticket":
			c.draw_set_transform(Vector2(116,293))
			_print(c,BOX,Rect2(0,0,441,421),Color("d0c8bc") if seen else Color.WHITE)
			_ink(c,Vector2(74,313),"REFUNDS",38,Color("d7c7a6"))
			if pending or (first and rest>0.):
				# 票的上沿从箱口向下垂。闸一拉，才收完这张票。
				var height:=109.*(1. if pending else clampf(1.-phase*2.,0.,1.))
				if height>0.:
					var lower:=Rect2(TICKET.position+Vector2(0,TICKET.size.y*(1.-height/109.)),Vector2(TICKET.size.x,TICKET.size.y*height/109.))
					_print(c,lower,Rect2(81,146,177,height))
					if height>68.: _ink(c,Vector2(119,height+105),"SUPPER",20,BLUE)
			if seen:
				var offset:=240.*maxf(0.,1.-phase*1.4) if first else 0.
				c.draw_set_transform(Vector2(317,391+offset),.075)
				_print(c,WAGE,Rect2(0,0,280,371))
				_ink(c,Vector2(41,77),"COAL CHARGE",25,SEAL)
				_ink(c,Vector2(33,125),"Kitchen hand",22,T.PEN)
				_ink(c,Vector2(33,166),"Deduct from pay",22,T.PEN)
				_ink(c,Vector2(28,238),"Next month, please.",19,BLUE)
				_ink(c,Vector2(35,302),"Foreman",19,T.PEN)
				c.draw_line(Vector2(32,339),Vector2(162,339),Color("554c43ad"),1.5,true)
	c.draw_set_transform(Vector2.ZERO)

static func _small_ticket(c:CanvasItem,used:bool) -> void:
	_print(c,TICKET,Rect2(0,0,235,133))
	_ink(c,Vector2(37,55),"ONE SUPPER",22,BLUE)
	if used: _mark(c,Vector2(73,95),"SERVED",20,SEAL)
	else: _ink(c,Vector2(37,95),"1/2 DAY'S PAY",18,BLUE)
