extends Control

const Props=preload("res://ui/counter_props.gd")
const Goods=preload("res://ui/till_goods.gd")
const T=preload("res://ui/theme.gd")
const Radio=preload("res://shop/device.gd")
const Stubs=preload("res://ui/counter_stubs.gd")
const RECEIVER:=Rect2(969,174,534,338)
const CHANGE:=Rect2(1014,184,444,300)
const Room=preload("res://art/behind_till.png")
const RADIO:=Rect2(1058,498,196,128)
const NOTES:=Rect2(791,687,188,157)
const Tag=preload("res://art/pickup/slips.png")
const SHELF:=Rect2(0,136,178,390)
const SHOW:=Rect2(216,288,187,190)
const VISITOR_RADIO:=Rect2(881,343,196,128)
const LOUPE:=Rect2(1080,393,130,67)
const LABEL:={"notes":"街坊的托付","drawer":"拉开抽屉","close":"推回去","cash":"点零钱","paper":"翻存根","glass":"把放大镜搁到窗前收旧货","shelf":"转身挑货","radio":"听港务台","offer":"拿近些看","lens":"拿放大镜","leave":"收起"}
var host
var s
var stock
var idle:=false
var mode:=""
var _pressed:=""
var _start:=Vector2.ZERO
var _hot:=""
var _opened:=false
var _open:=0.
var _pull:=0.
var _page:=0
var _sheets:=[]
var _spots:={}
var _station:=""
var _frequency:=915
var _knob:=0
var _info:=""
var _info_time:=0.
var _show_glass:=false

func setup(p)->void:
	host=p
	s=p.s
	idle=p.page=="counter_stock"
	size=Vector2(1600,900)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	accessibility_name="柜台"
	if idle:
		stock=p.get_child(0)
		if stock._window==stock.PANEL:
			stock._window.size.y=604
			stock._layout()
		# 货簿保留在前层，挪动时不会同时碰到后面的把手。
		p.move_child(self,0)
	_station=receiver(s)
	_show_glass=s.bench.antique.loupe
	_zones()

static func receiver(state)->String:
	for loc in ["shelf","bag"]:
		for item in state.inv.list_at(loc):
			if item.kind!="receiver" or not item.has("device") or item.home!="" or item.device.id!=item.id: continue
			if item.device.owner=="" and Radio.tuned(item.device): return item.id
	return ""

func busy()->bool:
	return _pressed!="" or _opened or mode!=""

func _ready_to_use()->bool:
	return idle or (host._speech!=null and not host._responses) or (host._responses and host._flow and not host._flow.reading and not host._flow.reviewing)

func _clear_table()->void:
	if idle or not host.card: return
	host.card.visible=not _opened and mode==""
	if host.card.visible and host._flow and not host._flow.reading and not host._flow.reviewing:
		host._flow._buttons[host._flow.focus].grab_focus()
	host.queue_redraw()

func _drawer()->Vector2:
	# 说话时抽屉归收银机下方，正文留在中间，打烊在抽屉下。
	if not idle: return Vector2(1278,633)
	return Vector2(650,683) if idle and stock._frame().intersects(Rect2(105,701,304,187)) else Vector2(105,701)

func _zones()->void:
	_spots.clear()
	if mode!="":
		_spots.leave=Rect2(0,0,1600,900)
		return
	var at:=_drawer()
	if _opened:
		for i in 3:
			_spots[["cash","paper","glass"][i]]=Rect2(at+Vector2(10+93*i,3),Vector2(91,130))
		_spots.close=Rect2(at+Vector2(0,133),Vector2(304,54))
	else: _spots.drawer=Rect2(at,Vector2(304,91))
	if _station!="": _spots.radio=RADIO if idle else VISITOR_RADIO
	if idle:
		if s.neighbours.has_invitation(s): _spots.notes=NOTES if at.x<500 else Rect2(686,503,188,157)
	elif host._responses:
		if "goods" in host._active_answers.get("actions",[]) and not s.trade.current().get("seller",false): _spots.shelf=SHELF
		if "antique" in host._active_answers.get("actions",[]): _spots.offer=SHOW
	if _show_glass:
		_spots.lens=LOUPE

func _hit(pt:Vector2)->String:
	if mode=="":
		if idle and stock._frame().has_point(pt): return ""
		if not idle and not _opened and host._slip.has_point(pt): return ""
	for key in _spots:
		if _spots[key].has_point(pt): return key
	return ""

func _focus(key:String)->void:
	_hot=key
	mouse_default_cursor_shape=CURSOR_ARROW
	match mode:
		"paper": accessibility_description=Stubs.read(_sheets,_page)
		"cash": accessibility_description="现钱 "+T.money(s.day.cash)
		"radio": accessibility_description=("%.1f MHz。"%(_frequency*.1))+_broadcast()
		_: accessibility_description=LABEL.get(key,"")
	queue_redraw()

func _slide(open:bool)->void:
	_opened=open
	_clear_table()
	_pull=1. if open else 0.
	if T.reduced: _open=_pull
	if host.sound: host.sound.cue("latch")
	_zones()
	_focus("")

func _close()->void:
	if mode=="radio" and host.sound: host.sound.radio(-1)
	mode=""
	_pressed=""
	_clear_table()
	if idle:
		stock.show()
		if stock.is_inside_tree(): stock.grab_focus()
	_zones()
	_focus("")

func interrupt()->void:
	_pressed=""
	_pull=1. if _opened else 0.
	if mode!="": _close()
	_focus("")

func _activate(key:String)->void:
	match key:
		"drawer","close": _slide(not _opened)
		"glass","lens":
			if key=="glass" and _show_glass:
				_activate("paper")
				return
			var fresh:bool=not s.bench.antique.loupe
			preload("res://shop/till_antique.gd").take_loupe(s)
			host.loupe_visit=s.trade.visit_key()
			_show_glass=true
			_slide(false)
			if fresh: host.command.emit("loupe_placed")
			_info="放大镜搁在窗前。街坊瞧见，就知道这儿收旧货。" if fresh else "窗前这把放大镜，是收旧货的招牌。"
			_info_time=3.4
			if _spots.has("offer") and not _opened: host.command.emit("antique")
		"notes":
			if not idle or not _spots.has(key): return
			if host.sound: host.sound.cue("paper")
			host.command.emit("neighbours")
		"shelf":
			host.set_meta("shelf_turn",true)
			host.command.emit("goods")
		"offer": host.command.emit("antique")
		"cash","paper","radio":
			if key=="radio" and (_station=="" or receiver(s)!=_station): return
			mode=key
			_clear_table()
			_page=0
			if key=="paper": _sheets=Stubs.pages(s.day.receipts)
			if idle: stock.hide()
			if mode=="radio": _tune(0)
			elif host.sound: host.sound.cue("paper" if key=="paper" else "coin")
			_zones()
			_focus("")
		"leave": _close()

func _tune(by:int)->void:
	if receiver(s)!=_station:
		_close()
		return
	_frequency=clampi(_frequency+by,880,990)
	if host.sound: host.sound.radio(clampf(1.-absi(_frequency-936)/16.,0.,1.))
	accessibility_description=_broadcast()
	queue_redraw()

func _broadcast()->String:
	if absi(_frequency-936)<=2: return preload("res://shop/dock_bakery.gd").broadcast(s)
	return "港务台　93.6 MHz"

func _step(by:int)->void:
	if mode=="radio": _tune(by*3)
	elif mode=="paper":
		var next:=clampi(_page+by,0,_sheets.size()-1)
		if next==_page: return
		_page=next
		accessibility_description=Stubs.read(_sheets,_page)
		if host.sound: host.sound.cue("paper")
		queue_redraw()

func handle(ev:InputEvent)->bool:
	if not is_visible_in_tree() or not _ready_to_use(): return false
	if idle and (is_instance_valid(stock._name_edit) or stock._drag!=""): return false
	_zones()
	if ev is InputEventKey and ev.pressed:
		if mode!="":
			if ev.keycode in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN]:
				_step(-1 if ev.keycode in [KEY_LEFT,KEY_UP,KEY_PAGEUP] else 1)
			elif not ev.echo and ev.keycode in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER,KEY_E]: _close()
			return true
		if ev.keycode==KEY_ESCAPE and (_pressed!="" or _opened):
			if _pressed!="": interrupt()
			else: _slide(false)
			return true
		if _pressed!="": return true
		var key:String={KEY_D:"close" if _opened else "drawer",KEY_R:"radio",KEY_N:"notes",KEY_S:"shelf",KEY_L:"lens"}.get(ev.keycode,"")
		if _opened:
			key={KEY_1:"cash",KEY_2:"paper",KEY_3:"glass"}.get(ev.keycode,key)
		if _spots.has(key):
			if not ev.echo: _activate(key)
			return true
		if _opened:
			_slide(false)
			return true
	if not ev is InputEventMouse: return false
	var pt:Vector2=ev.position
	if ev is InputEventMouseMotion:
		if _pressed=="dial":
			_tune(_knob+roundi((pt.x-_start.x-_start.y+pt.y)*.34)-_frequency)
			return true
		if _pressed in ["drawer","close"]:
			_pull=clampf((1. if _opened else 0.)+(pt.y-_start.y)/105.,0.,1.)
			_open=_pull
			queue_redraw()
			return true
		var key:=_hit(pt)
		if key!=_hot: _focus(key)
		return _pressed!="" or mode!=""
	if not ev is InputEventMouseButton: return false
	if mode!="" and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var amount:=1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -1
		_step(-amount if mode=="paper" else amount)
		return true
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed and (mode!="" or _opened):
		if mode!="": _close()
		else: _slide(false)
		return true
	if ev.button_index!=MOUSE_BUTTON_LEFT: return mode!=""
	if ev.pressed:
		if _pressed!="": return true
		_start=pt
		if mode=="radio" and RECEIVER.has_point(pt):
			_pressed="dial"
			_knob=_frequency
		elif mode=="paper" and Stubs.BOX.has_point(pt):
			_pressed="paper_turn"
		else:
			_pressed=_hit(pt)
			if _opened and _pressed=="":
				_slide(false)
				return true
		return _pressed!=""
	if _pressed=="": return mode!=""
	var key:=_pressed
	_pressed=""
	if key=="paper_turn":
		if Stubs.BOX.grow(40.).has_point(pt) and absf(pt.y-_start.y)<95.:
			var dx:float=pt.x-_start.x
			if absf(dx)>30.: _step(-signi(roundi(dx)))
			elif _start.distance_to(pt)<9.: _step(1 if pt.x>Stubs.BOX.get_center().x else -1)
	elif key in ["drawer","close"] and _start.distance_to(pt)>10.:
		if absf(pt.x-_start.x)>133: interrupt()
		else: _slide(_pull>.5)
	elif key==_hit(pt): _activate(key)
	else: interrupt()
	return true

func _process(dt:float)->void:
	if not is_instance_valid(host): return
	if _open!=_pull:
		_open=move_toward(_open,_pull,dt*6.)
		queue_redraw()
	if _info_time>0.:
		_info_time=maxf(0.,_info_time-dt)
		queue_redraw()
	if mode=="radio":
		if receiver(s)!=_station: _close()
		queue_redraw()

func _paper_on_till(kind:String)->void:
	var r:Rect2=_spots[kind]
	var hot:=_hot==kind
	var down:=_pressed==kind
	var drift:=0. if host.quiet_motion else (3. if down else (-5. if hot else 0.))
	var face:=Rect2(-57,-80,114,160)
	var tilt:=PI*.5+.112
	var at:=r.get_center()+Vector2(0,drift)
	var texture:=Tag
	for i in range(3,0,-1):
		draw_set_transform(at+Vector2(3,2)*i,tilt)
		draw_texture_rect(texture,face,false,Color("05080a52"))
	draw_set_transform(at+Vector2(5,5),tilt-.09)
	draw_texture_rect(texture,face,false,Color("918979"))
	draw_set_transform(at,tilt)
	draw_texture_rect(texture,face,false,Color.WHITE if hot else Color("cfc6af"))
	draw_set_transform(at,tilt-PI*.5)
	var ink:=Color("342f29")
	draw_string(T.story(),Vector2(-47,9),"托  付",HORIZONTAL_ALIGNMENT_CENTER,94,23,ink)
	for i in 2:
		draw_line(Vector2(-39,23+i*8),Vector2(48-i*29,23+i*8),Color(ink,.44),1.2)
	draw_set_transform(Vector2.ZERO)

func _draw()->void:
	if idle: draw_texture_rect(Room,Rect2(0,0,1600,900),false)
	_zones()
	if not _ready_to_use(): return
	var at:=_drawer()
	var box:=Rect2(at,Vector2(304,91+96*_open))
	var tint:=Color.WHITE if _hot in ["drawer","close","paper","cash","glass"] else Color("b3b6b9")
	if _open<.01: Props.grounded(self,"closed",box,tint)
	else:
		Props.grounded(self,"open",box,tint)
		if _show_glass: draw_texture_rect_region(Props.Sheet,Rect2(at+Vector2(200,8),Vector2(77,127)*Vector2(1,_open)),Rect2(709,71,120,140),Color("68615a"))
	if _show_glass:
		draw_texture_rect_region(Room,Rect2(1063,450,178,13),Rect2(Vector2(458,742)*Room.get_size()/size,Vector2(237,19)*Room.get_size()/size))
		Props.grounded(self,"glass",LOUPE)
	if _spots.has("radio"): Props.grounded(self,"radio",_spots.radio,Color.WHITE if _hot=="radio" else Color("d1cbc1"))
	if _spots.has("notes"): _paper_on_till("notes")
	if _spots.has("offer") and not _opened:
		var kind:String=s.trade.current().antique
		Props.shadow(self,Vector2(SHOW.get_center().x,SHOW.end.y-14),146.)
		Goods.draw(self,kind,SHOW)
	if _spots.has("shelf") and _hot=="shelf":
		draw_texture_rect_region(Room,SHELF,Rect2(SHELF.position*Room.get_size()/size,SHELF.size*Room.get_size()/size),Color(1.34,1.32,1.24))
	if mode!="":
		T.shade(self,Rect2(893,30,690,640),Vector2(.5,.58),.63)
		match mode:
			"cash":
				Props.grounded(self,"till",CHANGE)
				Props.caption(self,"现钱　"+T.money(s.day.cash),Vector2(1236,541),525,T.BODY)
			"paper": Stubs.draw(self,s.day.day,_sheets,_page)
			"radio":
				Props.grounded(self,"radio",RECEIVER)
				var pivot:=RECEIVER.position+Vector2(369,161)
				var tip:=pivot+Vector2(-80,0).rotated(PI*(_frequency-880.)/110.)
				draw_line(pivot,tip,Color("492f23"),4.,true)
				Props.caption(self,"%.1f MHz"%(_frequency*.1),Vector2(1236,128),272,T.BODY,T.GOLD)
				Props.caption(self,_broadcast(),Vector2(1236,568),602,T.BODY)
		return
	if _info_time>0.: Props.caption(self,_info,Vector2(810,156),762)
	elif _hot in _spots:
		var key:String={ "drawer":"D","close":"D","radio":"R","notes":"N","shelf":"S","lens":"L","cash":"1","paper":"2","glass":"3" }.get(_hot,"")
		var label:String=LABEL.get(_hot,"")
		if _hot=="glass" and _show_glass: label="翻存根"
		if _hot=="lens" and not _spots.has("offer"): label="收旧货"
		var r:Rect2=_spots[_hot]
		var center:=Vector2(clampf(r.get_center().x,240.,1360.),r.position.y-49.)
		if _hot in ["paper","cash","glass","close","drawer"]: center.y=492.
		if _hot=="shelf": center=Vector2(175,97)
		Props.caption(self,(key+"　" if key!="" and host.show_keys else "")+label,center,470 if _hot=="glass" else 305)

