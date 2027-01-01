extends Control
## 货主的铅笔开价和老雷写下的数字。听没听过、货还在不在、卖家肯不肯收由交钱处核实。
signal paid(price:int)
signal cancelled
const T=preload("res://ui/theme.gd")
const Props=preload("res://ui/counter_props.gd")
const Digits=preload("res://ui/count_entry.gd")
const PAPER=preload("res://art/pickup/slips.png")
const PAGE:=Rect2(877,635,350,218)
const CASH:=Rect2(1290,686,233,154)
const SMALL:=Rect2(1098,689,266,153)
const INK:=Color("2d2b2a")
const BLUE:=Color("173443")
var s
var ask:=0
var value:=0
var writing:=false:
	set(on):
		if on==writing: return
		writing=on
		if get_parent() is CanvasItem: get_parent().queue_redraw()
var allow_enter:=true
var available:Callable
var _digits:=""
var _overflow:=false
var _pressed:=""
var _hot:=""
var _start:=Vector2.ZERO
var _original:=0
var _moved:=false
var _edited:=false
var _funds:=0
var _cited:=0
var _key_payment:=false
var _point:=Vector2.INF

func begin(session,asking:int)->void:
	s=session
	size=Vector2(1600,900)
	name="PriceTag"
	mouse_filter=MOUSE_FILTER_IGNORE
	focus_mode=FOCUS_NONE
	set_ask(asking)
	get_window().focus_exited.connect(interrupt)

func set_ask(asking:int)->void:
	if asking==ask: return
	interrupt()
	ask=asking
	writing=false
	_edited=false
	_write_amount(ask)

func open()->void:
	if writing or not _available(): return
	writing=true
	_pressed=""
	_edited=false
	_hot="ink"
	_point=Vector2.INF
	_write_amount(ask)

func _available()->bool:
	return s!=null and ask>0 and is_visible_in_tree() and can_process() and (not available.is_valid() or available.call())

func interrupt()->void:
	_key_payment=false
	if _pressed=="ink": _write_amount(_original)
	_pressed=""
	_point=Vector2.INF
	_hot="ink" if writing else ""
	_moved=false
	_refresh()

func back()->void:
	if not writing: return
	interrupt()
	writing=false
	_hot=""
	_write_amount(ask)
	cancelled.emit()

func _write_amount(n:int)->void:
	_key_payment=false
	_digits=str(n) if n>=0 else ""
	value=n
	_overflow=false
	_refresh()

func _error()->String:
	if _overflow or value>ask: return "开价只要 "+T.money(ask)
	if value<=0: return "价钱还没写。"
	if value>s.day.cash: return "还差 "+T.money(value-s.day.cash)
	return ""

func _refresh()->void:
	if s==null: return
	accessibility_name="货主开价 "+T.money(ask)
	accessibility_description="回车还价，也可直接写数字。"
	if writing:
		accessibility_name+="。出价 "+(T.money(value) if value>0 else "未填")+"，手头 "+T.money(s.day.cash)
		accessibility_description=_error()
		if accessibility_description=="":
			accessibility_description=("交钱。拒绝还价时货主会收回东西，成交后剩 "+T.money(s.day.cash-value)+"。" if _hot=="pay" else "数字或方向键改价，Tab 移到钱上。按退出键收起。")
	queue_redraw()

func _target(point:Vector2)->String:
	if not writing: return "open" if SMALL.has_point(point) else ""
	if PAGE.has_point(point): return "ink"
	if CASH.has_point(point): return "pay" if _error()=="" else "blocked"
	return ""

func handle_cursor(point:Vector2)->int:
	if not _available(): return -1
	if _pressed in ["ink","pay"]: return CURSOR_DRAG
	match _target(point):
		"ink": return CURSOR_IBEAM
		"open","pay": return CURSOR_POINTING_HAND
	return CURSOR_ARROW if writing else -1

func _adjust(amount:int)->void:
	if not writing: open()
	_edited=false
	_hot="ink"
	_write_amount(clampi(clampi(value,1,ask)+amount,1,ask))

func _digit(digit:int)->void:
	if not writing: open()
	_hot="ink"
	if not _edited: _digits=""
	_edited=true
	var text:=_digits+str(digit)
	if text.length()>maxi(3,str(ask).length()):
		_overflow=true
		_refresh()
	else: _write_amount(int(text))

func _arm()->void:
	_funds=s.day.cash
	_cited=value

func _offer()->void:
	_key_payment=false
	if not writing or not _available() or _error()!="" or _funds!=s.day.cash or value!=_cited:
		_hot="ink"
		_refresh()
		return
	# 同一个按下只能交一次，拒绝、离店和实际成交由货主处理。
	var amount:=value
	interrupt()
	writing=false
	_hot=""
	_refresh()
	paid.emit(amount)

func _keyboard(event:InputEventKey)->bool:
	if event.alt_pressed or event.meta_pressed or event.ctrl_pressed: return false
	var digit:=Digits.digit(event)
	var k:=event.keycode
	var enter:=k in [KEY_ENTER,KEY_KP_ENTER]
	if not writing and digit<0 and (not enter or not allow_enter): return false
	if not event.pressed: return writing
	if k==KEY_ESCAPE and not event.echo:
		back()
		return true
	if _pressed!="" or event.echo and k not in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]: return true
	if digit>=0: _digit(digit)
	elif not writing:
		if enter: open()
	elif k in [KEY_BACKSPACE,KEY_DELETE]:
		_hot="ink"
		_edited=true
		_write_amount(int(_digits.left(-1)) if k==KEY_BACKSPACE and _digits.length()>1 else -1)
	elif k in [KEY_LEFT,KEY_DOWN,KEY_RIGHT,KEY_UP]: _adjust(1 if k in [KEY_RIGHT,KEY_UP] else -1)
	elif k==KEY_TAB or enter or k==KEY_SPACE:
		if k!=KEY_TAB and _hot=="pay" and _key_payment: _offer()
		elif _key_payment or _error()!="":
			_hot="ink"
			_key_payment=false
		else:
			_hot="pay"
			_key_payment=true
			_arm()
	_refresh()
	return true

func _mouse(event:InputEventMouse)->bool:
	var pt:=get_global_transform().affine_inverse()*event.position
	var where:=_target(pt)
	_point=pt
	if event is InputEventMouseMotion:
		if _pressed=="ink" and (_moved or _start.distance_to(pt)>6.):
			_moved=true
			_edited=false
			_write_amount(clampi(_original+roundi((pt.x-_start.x+_start.y-pt.y)/7.),1,ask))
		if _hot!=where and _pressed=="":
			_hot=where
			_key_payment=false
			_refresh()
		return writing or _pressed!=""
	if not event is InputEventMouseButton: return writing
	var b:int=event.button_index
	if b==MOUSE_BUTTON_RIGHT and event.pressed and (writing or _pressed!=""):
		interrupt()
		back()
		return true
	if b in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and where in ["ink","open"]:
		if event.pressed and _pressed=="": _adjust(1 if b==MOUSE_BUTTON_WHEEL_UP else -1)
		return true
	if b!=MOUSE_BUTTON_LEFT: return writing
	if event.pressed:
		if _pressed!="": return true
		if not writing and where=="": return false
		_key_payment=false
		_pressed=where if where!="" else "outside"
		_hot=where
		_moved=false
		_start=pt
		_original=value
		if where=="pay": _arm()
		_refresh()
		return true
	if _pressed=="": return writing
	var previous:=_pressed
	_pressed=""
	var close:=_start.distance_to(pt)<13.
	if previous=="open" and where=="open" and close: open()
	elif previous=="ink":
		_edited=false
		if not PAGE.grow(75).has_point(pt): _write_amount(_original)
	elif previous=="pay" and where=="pay" and close: _offer()
	elif previous=="outside" and close and where=="": back()
	_refresh()
	return true

func _input(ev:InputEvent)->void:
	if not _available(): return
	var vp:=get_viewport()
	var used:=false
	if ev is InputEventMouse: used=_mouse(ev)
	elif ev is InputEventKey: used=_keyboard(ev)
	elif ev is InputEventJoypadButton and ev.pressed and (writing or allow_enter and ev.button_index==JOY_BUTTON_A):
		var code:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}.get(ev.button_index,0)
		if code:
			var event:=InputEventKey.new()
			event.keycode=code
			event.pressed=true
			used=_keyboard(event)
	if used or writing and (ev is InputEventJoypadMotion or ev is InputEventJoypadButton or ev is InputEventKey): vp.set_input_as_handled()

func _draw()->void:
	if not s or not ask: return
	var area:=PAGE if writing else SMALL
	var center:=area.get_center()
	var angle:=-.026 if writing else -.063
	var stock:=Rect2(-area.size.y*.5,-area.size.x*.5,area.size.y,area.size.x)
	if not writing and _hot=="open" and not T.reduced: center.y-=5.
	for i in [2,1,0]:
		draw_set_transform(center+Vector2(3,6)*i,PI*.5+angle)
		draw_texture_rect(PAPER,stock,false,(Color("d2d5d4") if _hot=="" else Color("e7e9df")) if i==0 else Color("05070878"))
	draw_set_transform(center,angle)
	var px:=T.px(T.BODY)
	var asking:=T.money(ask)
	var text:="开价  "+asking
	draw_string(T.story(),Vector2(-area.size.x*.5+12,(-46. if writing else 0.)+px*.35),text,HORIZONTAL_ALIGNMENT_CENTER,area.size.x-64,px,INK)
	if not writing:
		draw_line(Vector2(-69,34),Vector2(36,35),Color(BLUE,.55),1.4)
		draw_set_transform(Vector2.ZERO)
		return
	draw_line(Vector2(-137,69),Vector2(93,68),Color(BLUE,.92 if _hot=="ink" else .48),1.6)
	draw_string(T.story(),Vector2(-129,41),"我出",HORIZONTAL_ALIGNMENT_LEFT,101,px,INK)
	draw_string(T.LEI,Vector2(-41,44),_digits,HORIZONTAL_ALIGNMENT_CENTER,93,T.px(T.TITLE),BLUE)
	draw_string(T.story(),Vector2(63,42),"G",HORIZONTAL_ALIGNMENT_LEFT,42,px,BLUE)
	draw_set_transform(Vector2.ZERO)
	var reason:=_error()
	var money:=CASH
	if _hot=="pay" and not T.reduced: money.position.y-=6.
	Props.grounded(self,"cash",money,Color.WHITE if _hot=="pay" else Color("b5b2ab") if reason=="" else Color("676966"))
	if _hot=="pay": T.pointer(self,money.position+Vector2(-7,74),T.FOCUS,6.)
	var detail:="付完剩 "+T.money(s.day.cash-value) if reason=="" else reason
	Props.caption(self,detail,Vector2(1390,622),390,T.LINE_ITEM,T.PAPER if reason=="" else T.RUST)
