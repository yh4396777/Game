extends Control
## 门是出发点。手碰到哪件东西，才说那一件的来历或代价。
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Props=preload("res://ui/counter_props.gd")
const Air=preload("res://raid/air.gd")
const Dial=preload("res://ui/filter_dial.gd")
const Prices=preload("res://shop/street_prices.gd")
const DOOR=preload("res://art/night_threshold.png")
const KIT=preload("res://art/night_kit.png")
const CARTON=preload("res://art/door_mail.png")
const HINGE:=Vector2(1060,509)
const LEVER:=Rect2(882,461,222,112)
const MASK:=Rect2(1179,486,209,218)
const PACK:=Rect2(1230,193,268,306)
const SPARE:=Rect2(1433,531,111,160)
const TAG:=Rect2(1406,612,155,101)
const CUT:={
	"pack":Rect2(27,0,568,650),"mask":Rect2(612,0,636,648),
	"filter":Rect2(106,666,403,566),"lever":Rect2(571,818,676,215),
	"meal":Rect2(20,67,587,535),"claim":Rect2(639,127,604,448),
	"price":Rect2(0,700,613,405),"coins":Rect2(633,681,589,527)}
const EDGE:=Rect2(39,790,175,71)
const NIGHT_LOSS:="滤罐空了，今晚搜的货就带不回来。"
const IN_HAND:=Rect2(636,217,328,293)
const SUPPER:="小满留的一餐一水。收下就得放弃夜探。"
var host
var s
var _hot:=""
var _pressed:=""
var _from:=Vector2.INF
var _pointer:=Vector2.INF
var _reading:=false
var _supper:=false
var _paid:=false
var _pocket:=""
var _reason:=""
var _goods:=""
var _demand:=""
var _weather:=""
var _fee:=""
var _departure:=""
var _items:={}
var _id:={}
var _hint:={}
var _shift:=0.
var _motion:=0.
var _keyboard:=0
var _buttons:Array[String]=[]
var _date:=0
var _box:={}
var _sill:={}
var _selection:={}
var _ticket:={}
var _money:=0

func setup(p)->void:
	host=p
	s=p.s
	p.card=self
	name="NightThreshold"
	size=Vector2(1600,900)
	set_meta("own_surface",true)
	mouse_filter=MOUSE_FILTER_STOP
	texture_filter=TEXTURE_FILTER_LINEAR
	p.add_child(self)
	_date=s.day.day
	_money=s.day.cash
	_reason=s.flow.can_leave(s)
	if _reason=="" and (s.day.hour<18 or s.day.hour>=22): _reason="天黑再来。" if s.day.hour<18 else "这会儿，街上已经封了。"
	if _reason=="" and s.day.pressure>=5: _reason="得先缓过这口气。"
	_fee="filter_offer/"+str(_date) if Air.offered(s) else ""
	_paid=_fee!="" and p.arg=="filter" and _money>=Air.FEE
	_pocket=Air.Filter.available(s)
	if _pocket!="": _selection=s.inv.items[_pocket].duplicate(true)
	_departure="filter_depart/"+str(_date) if _paid else "depart/trail"
	_demand=Prices.wanted(s) if _reason=="" else ""
	var tide:String={"low":"低潮","east":"东街涨潮","west":"西街涨潮"}[s.harbor.tide(_date)]
	_weather=s.weather_name()+"　"+tide
	_goods="出门用一只滤芯，自留的留在包里。" if _pocket!="" else ""
	var ready:="滤罐 "+Dial.clock(Air.capacity(s))+"。"+_goods+NIGHT_LOSS+_demand
	accessibility_name="临街门。"+_weather+"。"+(ready if _reason=="" else _reason)
	# 按下回车默认收手。焦点此后只在画面上确实存在的实物之间移动。
	_spot("back","back",EDGE,"放回滤芯" if _paid else "退回店里")
	if not _reason:
		_spot("door",_departure,LEVER,("换芯出门　−%d G"%Air.FEE if _paid else "出门夜探")+"。"+_goods+NIGHT_LOSS)
		p.shortcuts[KEY_E]=_departure
	if not _paid:
		_spot("bag","bag",Rect2(1223,184,279,298),"背包。"+_demand)
		p.shortcuts[KEY_B]="bag"
		p.shortcuts[KEY_TAB]="bag"
		if _fee!="":
			_spot("filter",_fee,Rect2(1397,518,172,200),"试装旧街摊的滤芯　%d G"%Air.FEE)
	# 试装时左边的饭盒和包裹仍在原位。先把手里的芯放回去，才能再碰它们。
	var reward:bool=not s.harbor.rewards.is_empty() and s.day.hour>=18 and s.day.hour<22 and s.day.raid=="fresh"
	var aid:bool=s.can_seek_aid()
	if reward:
		_sill.claim=Rect2(193,562,164,125) if aid else Rect2(95,543,205,151)
		if not _paid:
			_ticket=s.harbor.rewards.front().duplicate(true)
			var label:="收下%s　品相 %d"%[s.inv.info(_ticket.kind).name,_ticket.q]
			_spot("claim","claim",_sill.claim,label)
	if aid:
		_sill.aid=Rect2(18,556,174,157) if reward else Rect2(99,501,217,196)
		if not _paid: _spot("aid","aid",_sill.aid,SUPPER)
	_items.back.grab_focus()
	get_window().focus_exited.connect(cancel)
	get_window().mouse_exited.connect(_lost_point)
	set_process(not p.quiet_motion)
	queue_redraw()

func _spot(token:String,intent:String,r:Rect2,detail:String)->void:
	var b:=Button.new()
	b.flat=true
	b.position=r.position
	b.size=r.size
	b.mouse_filter=MOUSE_FILTER_IGNORE
	b.focus_mode=FOCUS_ALL
	b.set_meta("intent",intent)
	b.set_meta("custom_focus",true)
	b.accessibility_name=detail
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	add_child(b)
	_items[token]=b
	_box[token]=r
	_id[token]=intent
	_hint[token]=detail
	_buttons.append(token)
	host._choices.append(b)
	b.focus_entered.connect(_focus.bind(token))
	b.pressed.connect(_touch.bind(token))

func _live()->bool:
	return is_inside_tree() and is_visible_in_tree() and can_process() and not is_queued_for_deletion() and host.card==self and host.page=="night" and not s.away()

func _focus(token:String)->void:
	if not _live() or host._building: return
	_pointer=Vector2.INF
	_hot=token
	_pressed=""
	if token!="aid": _reset_supper()
	if host.sound: host.sound.focus_tick()
	queue_redraw()

func ready_for(intent:String)->bool:
	if not _live() or s.day.day!=_date or intent not in _id.values(): return false
	if intent=="aid": return _supper and s.can_seek_aid()
	if _supper: return false
	if intent=="claim": return _ticket and s.harbor.rewards and _ticket==s.harbor.rewards.front()
	if intent==_departure:
		if _reason!="" or s.flow.can_leave(s)!="": return false
		if _pocket!=Air.Filter.available(s) or (_pocket!="" and s.inv.items.get(_pocket,{})!=_selection): return false
		if _paid: return Air.offered(s) and s.day.cash==_money
	if intent==_fee: return Air.offered(s) and s.day.cash==_money
	return true

func _lost_point()->void:
	if not _pointer.is_finite() and not _pressed: return
	_pointer=Vector2.INF
	_hot=""
	_pressed=""
	_shift=0.
	mouse_default_cursor_shape=CURSOR_ARROW
	queue_redraw()

func _reset_supper()->void:
	if not _supper: return
	_supper=false
	_items.aid.position=_box.aid.position
	_items.aid.size=_box.aid.size

func cancel()->void:
	_lost_point()
	_reading=false
	_keyboard=0
	_hot=""
	_reset_supper()
	_shift=0.
	queue_redraw()

func _notification(what:int)->void:
	if what==NOTIFICATION_DISABLED or what==NOTIFICATION_APPLICATION_FOCUS_OUT: cancel()

func _back()->void:
	var undo:=_supper or _pressed!="" or _keyboard!=0
	cancel()
	if not undo: host.command.emit("back")

func _touch(token:String)->void:
	if not _live() or token=="": return
	if token=="back":
		_back()
		return
	if _supper and token!="aid":
		cancel()
		return
	if token=="aid" and not _supper:
		_supper=true
		_hot="aid"
		_items.aid.position=IN_HAND.position
		_items.aid.size=IN_HAND.size
		_items.aid.grab_focus()
		if host.sound: host.sound.cue("paper")
		queue_redraw()
		return
	if token!="aid": _reset_supper()
	if _paid and token in ["mask","filter"]:
		_back()
		return
	if token not in _id:
		_hot=token
		queue_redraw()
		return
	if token=="filter" and _money<Air.FEE:
		_hot=token
		queue_redraw()
		return
	var command:String=_id[token]
	if not ready_for(command): return
	if host.sound: host.sound.cue("latch" if token=="door" else ("insert" if token=="filter" else "paper"))
	host.command.emit(command)

func _hit(pos:Vector2)->String:
	if _supper: return "aid" if IN_HAND.has_point(pos) else "back"
	if LEVER.has_point(pos): return "door"
	if _paid and Rect2(1376,570,203,166).has_point(pos): return "filter"
	if MASK.has_point(pos): return "mask"
	if Rect2(475,20,588,390).has_point(pos): return "glass"
	for k in _box:
		if _box[k].has_point(pos): return k
	return ""

func _input(event:InputEvent)->void:
	if not _live(): return
	if event is InputEventMouse:
		if _keyboard: return
		get_viewport().set_input_as_handled()
		_pointer=get_global_transform().affine_inverse()*event.position
		_hot=_hit(_pointer)
		if _pressed=="door":
			var diff:=_pointer-_from
			if absf(diff.x)<91. and diff.y>=-22. and diff.y<142.: _hot="door"
			_shift=clampf(.32+diff.y/77.,0.,1.) if _hot=="door" else 0.
		mouse_default_cursor_shape=CURSOR_DRAG if _pressed not in ["","outside"] else (CURSOR_POINTING_HAND if _hot in _items or _paid and _hot in ["mask","filter"] else CURSOR_ARROW)
		queue_redraw()
		if not event is InputEventMouseButton: return
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			_back()
			return
		if event.button_index!=MOUSE_BUTTON_LEFT: return
		if event.pressed:
			if _pressed!="": return
			_pressed=_hot if _hot!="" else "outside"
			_from=_pointer
			_shift=.32 if _pressed=="door" else 0.
			return
		var prior:=_pressed
		_pressed=""
		_shift=0.
		mouse_default_cursor_shape=CURSOR_POINTING_HAND if _hot in _items else CURSOR_ARROW
		if prior=="" or not Rect2(Vector2.ZERO,size).has_point(_pointer): return
		if prior=="filter" and _hot=="mask" and not _paid: _touch("filter")
		elif prior=="outside" and _hot=="" and _from.distance_to(_pointer)<12.: _back()
		elif prior==_hot: _touch(prior)
		return
	if event is InputEventJoypadButton:
		var button:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(event.button_index,0)
		if button:
			get_viewport().set_input_as_handled()
			_key(button,event.pressed)
	if event is InputEventKey:
		var code:=Keys.resolve(event.keycode)
		# 开门那一下的松键还给世界，下一次走近时才能重新抓住把手。
		if not event.pressed and _keyboard!=code and code!=KEY_T: return
		if code not in [KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP,KEY_TAB,KEY_B,KEY_ESCAPE,KEY_M,KEY_E,KEY_KP_ENTER,KEY_ENTER,KEY_T,KEY_SPACE]: return
		get_viewport().set_input_as_handled()
		if not event.echo and not event.alt_pressed and not event.meta_pressed and not event.ctrl_pressed: _key(code,event.pressed)

func _key(code:int,down:bool)->void:
	if code==KEY_T:
		_reading=down
		queue_redraw()
		return
	if not down:
		if _keyboard==code:
			_keyboard=0
			_shift=0.
			_touch(_hot)
			queue_redraw()
		return
	if code in [KEY_ESCAPE,KEY_M]:
		_back()
		return
	if _keyboard or _pressed: return
	if code in [KEY_TAB,KEY_B] and not _paid:
		_touch("bag")
		return
	if code in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		if code==KEY_E: _hot="aid" if _supper else "door"
		else:
			var focus:=get_viewport().gui_get_focus_owner()
			_hot=_items.find_key(focus) if focus in _items.values() else "back"
		_pointer=Vector2.INF
		_keyboard=code
		_shift=1. if _hot=="door" else 0.
		queue_redraw()
		return
	if _supper:
		cancel()
		_items.back.grab_focus()
		return
	var now:=_buttons.find(_hot)
	var step:=1 if code in [KEY_RIGHT,KEY_D,KEY_DOWN] else -1
	if now<0: now=0
	var key:=_buttons[posmod(now+step,_buttons.size())]
	if _items[key].has_focus(): _focus(key)
	else: _items[key].grab_focus()

func _process(delta:float)->void:
	_motion+=minf(.08,delta)
	queue_redraw()

func _object(part:String,rect:Rect2,lit:bool=false)->void:
	var atlas:Texture2D=KIT if part in ["pack","mask","filter","lever"] else CARTON
	var r:=rect
	if lit and part!="lever": r.position.y-=3.
	draw_texture_rect_region(atlas,Rect2(r.position+Vector2(-5,8),r.size),CUT[part],Color("07080ac2"))
	var lamp:=Color("cdc5b4") if part not in ["lever","filter","price"] else Color("eee4d2")
	draw_texture_rect_region(atlas,r,CUT[part],Color(1.08,1.04,.95) if lit else lamp)

func _resting(part:String,r:Rect2,lit:bool)->void:
	Props.shadow(self,r.get_center()+Vector2(0.,r.size.y*.445),r.size.x*.94)
	_object(part,r,lit)

func _price(at:Vector2)->void:
	draw_set_transform(at,-.115)
	_object("price",Rect2(-5,0,TAG.size.x,TAG.size.y))
	draw_string(T.PENCIL,Vector2(23,75),T.money(Air.FEE),HORIZONTAL_ALIGNMENT_CENTER,113,T.px(27),Color("502717"))
	draw_set_transform(Vector2.ZERO)

func _caption(line:String,mid:Vector2,tone:=T.PAPER,max_width:=577.)->void:
	if line=="": return
	var span:=minf(max_width,maxf(107.,T.FONT.get_string_size(line,0,-1,T.px(T.TAB)).x+52.))
	mid.x=clampf(mid.x,span*.5+25.,1575.-span*.5)
	Props.caption(self,line,mid,span,T.TAB,tone)

func _words()->void:
	var spoken:=_hot if _pressed=="" else _pressed
	if _supper:
		_caption("小满留的饭和水。收下，今晚就不出门了。",Vector2(800,614),T.PAPER,778.)
		if host.show_keys: _caption(Keys.hint(KEY_E,"收下",true),Vector2(800,699),T.GOLD)
		return
	if _paid:
		_caption("换芯出门　−%d G　还剩 %d G"%[Air.FEE,_money-Air.FEE],Vector2(883,657),T.GOLD)
		if not _reading and spoken in ["mask","filter","back"]:
			_caption("放回去",Vector2(1390,786))
			return
	if _reading or spoken=="mask":
		_caption(("原滤罐　" if _paid else "滤罐　")+Dial.clock(Air.capacity(s)),Vector2(1290,784))
		if _goods!="": _caption(_goods,Vector2(893,677))
		return
	match spoken:
		"door":
			if _reason!="": _caption(_reason,Vector2(816,620))
			else:
				if not _paid:
					var line:=Keys.hint(KEY_E,"出门夜探",host.show_keys)
					if _goods!="": line+="　用一只滤芯"
					_caption(line,Vector2(913,657),T.GOLD)
				_caption(NIGHT_LOSS,Vector2(831,735),T.PAPER,653.)
		"bag":
			_caption(Keys.hint(KEY_B,"整理背包",host.show_keys),Vector2(1355,134))
		"glass": _caption(_weather,Vector2(797,327))
		"filter":
			if not _paid:
				var line:="旧街摊寄卖的滤芯，能多撑一阵。"
				if _money<Air.FEE: line="还差 %d G，旧的还能用。"%(Air.FEE-_money)
				_caption(line,Vector2(1330,786))
		"claim": _caption(_hint.claim,Vector2(234,472))
		"aid": _caption("小满留的饭和水",Vector2(207,421))
		"back":
			if not _paid: _caption("退回店里",EDGE.get_center())
		_:
			if _reason!="": _caption(_reason,Vector2(822,629))

func _draw()->void:
	if not host: return
	draw_texture_rect(DOOR,Rect2(Vector2.ZERO,size),false)
	# 灯和雨只留在玻璃外。把手围绕锁座转，手离开时弹回。
	if _motion>0. and "雨" in _weather:
		for i in 49:
			var x:=478.+posmod(i*157,586)
			if absf(x-678.)<9. or absf(x-905.)<9.: continue
			var p:=Vector2(x,fposmod(i*433.-17.+_motion*(157.+i),389.))
			draw_line(p,p+Vector2(-2,11),Color("d2e6f327"),1.,true)
	draw_set_transform(HINGE,-.56*_shift)
	_object("lever",Rect2(-170,-25,197,61),_hot=="door" or _shift>0.)
	draw_set_transform(Vector2.ZERO)
	var swing:=.012*sin(_motion*2.48) if _hot=="bag" else 0.
	draw_set_transform(PACK.position+Vector2(134,11),swing)
	_object("pack",Rect2(Vector2(-134,-11),PACK.size),_hot=="bag")
	draw_set_transform(Vector2.ZERO)
	if "claim" in _sill: _resting("claim",_sill.claim,_hot=="claim")
	if "aid" in _sill and not _supper: _resting("meal",_sill.aid,_hot=="aid")
	_resting("mask",MASK,_hot=="mask" or _pressed=="filter" or _paid)
	if _paid:
		_resting("coins",Rect2(1412,576,144,128),_hot=="filter")
	elif _fee!="":
		if _pressed=="filter" and _pointer.is_finite() and _from.distance_to(_pointer)>9.:
			_price(TAG.position)
			_object("filter",Rect2(_pointer-Vector2(55,104),SPARE.size),true)
		else:
			_resting("filter",SPARE,_hot=="filter")
			_price(TAG.position)
	if _supper:
		draw_rect(Rect2(Vector2.ZERO,size),Color("070c10a2"))
		_object("meal",IN_HAND,true)
	_words()
