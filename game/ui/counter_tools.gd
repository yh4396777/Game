extends Control

const Props=preload("res://ui/counter_props.gd")
const Goods=preload("res://ui/till_goods.gd")
const T=preload("res://ui/theme.gd")
const Radio=preload("res://shop/device.gd")
const Room=preload("res://art/behind_till.png")
const RADIO:=Rect2(1058,498,196,128)
const SHIPMENT:=Rect2(1021,675,197,177)
const NOTES:=Rect2(791,687,188,157)
const Waybill=preload("res://art/freight_slip.png")
const Tag=preload("res://art/pickup/slips.png")
const SHELF:=Rect2(0,136,178,390)
const SHOW:=Rect2(216,288,187,190)
const VISITOR_RADIO:=Rect2(881,343,196,128)
const LOUPE:=Rect2(1080,393,130,67)
const LABEL:={"freight":"翻运单","notes":"街坊的托付","drawer":"拉开抽屉","close":"推回去","cash":"点零钱","paper":"翻存根","glass":"把放大镜搁到窗前收旧货","shelf":"转身挑货","radio":"听港务台","offer":"拿近些看","lens":"拿放大镜","leave":"收起"}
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

func _ready_to_use()->bool:
	return idle or (host._responses and host._flow and not host._flow.reading and not host._flow.reviewing)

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
		if s.coast.available(s): _spots.freight=SHIPMENT
		if s.neighbours.has_invitation(s): _spots.notes=NOTES if at.x<500 else Rect2(686,503,188,157)
	else:
		if "goods" in host._active_answers.get("actions",[]) and not s.trade.current().get("seller",false): _spots.shelf=SHELF
		if "antique" in host._active_answers.get("actions",[]): _spots.offer=SHOW
	if _show_glass:
		_spots.lens=LOUPE

func _hit(pt:Vector2)->String:
	if mode=="":
		if idle and stock._frame().has_point(pt): return ""
		if not idle and not _opened and (host._slip.has_point(pt) or (host._flow and host._flow.service and host._flow.service.get_global_rect().has_point(pt))): return ""
	for key in _spots:
		if _spots[key].has_point(pt): return key
	return ""

func _focus(key:String)->void:
	_hot=key
	mouse_default_cursor_shape=CURSOR_ARROW
	accessibility_description=LABEL.get(key,"")
	queue_redraw()

func _slide(open:bool)->void:
	_opened=open
	if not idle and host.card:
		host.card.visible=not open
		host.queue_redraw()
	_pull=1. if open else 0.
	if T.reduced: _open=_pull
	if host.sound: host.sound.cue("latch")
	_zones()
	_focus("")

func _close()->void:
	if mode=="radio" and host.sound: host.sound.radio(-1)
	mode=""
	_pressed=""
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
		"freight","notes":
			if not idle or not _spots.has(key): return
			if host.sound: host.sound.cue("paper")
			host.command.emit("coast" if key=="freight" else "neighbours")
		"shelf":
			host.set_meta("shelf_turn",true)
			host.command.emit("goods")
		"offer": host.command.emit("antique")
		"cash","paper","radio":
			if key=="radio" and (_station=="" or receiver(s)!=_station): return
			mode=key
			_page=0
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
		_page=clampi(_page+by,0,maxi(0,ceili(s.day.receipts.size()/5.)-1))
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
		var key:String={KEY_D:"close" if _opened else "drawer",KEY_R:"radio",KEY_V:"freight",KEY_N:"notes",KEY_S:"shelf",KEY_L:"lens"}.get(ev.keycode,"")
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
		_step(1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		return true
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed and (mode!="" or _opened):
		if mode!="": _close()
		else: _slide(false)
		return true
	if ev.button_index!=MOUSE_BUTTON_LEFT: return mode!=""
	if ev.pressed:
		if _pressed!="": return true
		_start=pt
		if mode=="radio" and Rect2(533,366,534,338).has_point(pt):
			_pressed="dial"
			_knob=_frequency
		elif mode=="paper" and Rect2(505,356,590,385).has_point(pt):
			_step(1 if pt.x>800 else -1)
			return true
		else:
			_pressed=_hit(pt)
			if _opened and _pressed=="":
				_slide(false)
				return true
		return _pressed!=""
	if _pressed=="": return mode!=""
	var key:=_pressed
	_pressed=""
	if key in ["drawer","close"] and _start.distance_to(pt)>10.:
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

func _receipts()->void:
	var rows:Array=s.day.receipts
	var box:=Rect2(459,273,682,505)
	T.carbon(self,box,.99)
	var px:=T.px(20)
	draw_string(T.display(),Vector2(503,333),"今日存根",0,340,T.px(24),T.PAPER)
	draw_line(Vector2(503,358),Vector2(1096,358),T.RULE,2)
	if rows.is_empty(): draw_string(T.FONT,Vector2(503,435),"今儿还没开单。",0,544,px,T.SOFT)
	for i in 5:
		var j:=rows.size()-1-_page*5-i
		if j<0: break
		var row:Dictionary=rows[j]
		var y:=408.+i*58.
		var title:String=row.name
		if T.FONT.get_string_size(title,0,-1,px).x>340: title=row.category
		draw_string(T.FONT,Vector2(505,y),title,0,343,px,T.PAPER)
		draw_string(T.FONT,Vector2(856,y),T.money(row.amount,true),HORIZONTAL_ALIGNMENT_RIGHT,238,px,T.GOLD)
	if rows.size()>5:
		draw_string(T.FONT,Vector2(504,718),"‹    %d / %d    ›"%[_page+1,ceili(rows.size()/5.)],HORIZONTAL_ALIGNMENT_CENTER,590,px,T.SOFT)

func _paper_on_till(kind:String)->void:
	var r:Rect2=_spots[kind]
	var bill:=kind=="freight"
	var hot:=_hot==kind
	var down:=_pressed==kind
	var drift:=0. if host.quiet_motion else (3. if down else (-5. if hot else 0.))
	var face:=Rect2(-84,-61,168,122) if bill else Rect2(-57,-80,114,160)
	var tilt:=-.118 if bill else PI*.5+.112
	var at:=r.get_center()+Vector2(0,drift)
	var texture:=Waybill if bill else Tag
	for i in range(3,0,-1):
		draw_set_transform(at+Vector2(3,2)*i,tilt)
		draw_texture_rect(texture,face,false,Color("05080a52"))
	draw_set_transform(at+Vector2(5,5),tilt-.09)
	draw_texture_rect(texture,face,false,Color("918979"))
	draw_set_transform(at,tilt)
	draw_texture_rect(texture,face,false,Color.WHITE if hot else Color("cfc6af"))
	if not bill: draw_set_transform(at,tilt-PI*.5)
	var ink:=Color("342f29")
	var caption:=("回程单" if s.coast.receipt else ("运 单" if s.flow.rank>=3 else "样 单")) if bill else "托  付"
	draw_string(T.story(),Vector2(-64 if bill else -47,9),caption,HORIZONTAL_ALIGNMENT_CENTER,128 if bill else 94,23,ink)
	if bill and s.coast.receipt:
		draw_set_transform(at+Vector2(45,34),tilt-.25)
		draw_string(T.story(),Vector2(-30,5),"到港",HORIZONTAL_ALIGNMENT_CENTER,60,17,Color("783325"))
	else:
		for i in 2:
			draw_line(Vector2(-39,23+i*8),Vector2(48-i*29,23+i*8),Color(ink,.44),1.2)
	draw_set_transform(Vector2.ZERO)

func _draw()->void:
	if idle: draw_texture_rect(Room,Rect2(0,0,1600,900),false)
	_zones()
	if not idle and not host._responses and mode=="": return
	if not idle and host._flow and (host._flow.reviewing or host._flow.reading): return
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
	for paper in ["freight","notes"]:
		if _spots.has(paper): _paper_on_till(paper)
	if _spots.has("offer") and not _opened:
		var kind:String=s.trade.current().antique
		Props.shadow(self,Vector2(SHOW.get_center().x,SHOW.end.y-14),146.)
		Goods.draw(self,kind,SHOW)
	if _spots.has("shelf") and _hot=="shelf":
		draw_texture_rect_region(Room,SHELF,Rect2(SHELF.position*Room.get_size()/size,SHELF.size*Room.get_size()/size),Color(1.34,1.32,1.24))
	if mode!="":
		T.shade(self,Rect2(55,30,1490,1000),Vector2(.5,.58),.94)
		match mode:
			"cash":
				Props.grounded(self,"till",Rect2(578,334,444,300))
				Props.caption(self,"现钱　"+T.money(s.day.cash),Vector2(800,700),525,23)
			"paper": _receipts()
			"radio":
				Props.grounded(self,"radio",Rect2(533,366,534,338))
				var pivot:=Vector2(902,527)
				var tip:=pivot+Vector2(-80,0).rotated(PI*(_frequency-880.)/110.)
				draw_line(pivot,tip,Color("492f23"),4.,true)
				Props.caption(self,"%.1f MHz"%(_frequency*.1),Vector2(800,324),272,22,T.GOLD)
				Props.caption(self,_broadcast(),Vector2(800,759),805,21)
		Props.caption(self,"收起",Vector2(800,851),164)
		return
	if _info_time>0.: Props.caption(self,_info,Vector2(810,156),762)
	elif _hot in _spots:
		var key:String={ "drawer":"D","close":"D","radio":"R","notes":"N","freight":"V","shelf":"S","lens":"L","cash":"1","paper":"2","glass":"3" }.get(_hot,"")
		var label:String=LABEL.get(_hot,"")
		if _hot=="freight": label="挑回程货" if s.coast.receipt else ("街坊生意" if s.flow.rank<3 else "沿海货运")
		if _hot=="glass" and _show_glass: label="翻存根"
		if _hot=="lens" and not _spots.has("offer"): label="收旧货"
		var r:Rect2=_spots[_hot]
		var center:=Vector2(clampf(r.get_center().x,240.,1360.),r.position.y-49.)
		if _hot in ["paper","cash","glass","close","drawer"]: center.y=492.
		if _hot=="shelf": center=Vector2(175,97)
		Props.caption(self,(key+"　" if key!="" and host.show_keys else "")+label,center,470 if _hot=="glass" else 305)

