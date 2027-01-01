extends Control
## 在原数字上写件数。编辑期间只管草稿，收笔后的确认仍由货单或柜台另行处理。
const T=preload("res://ui/theme.gd")
signal changed(value:int,issue:String)
signal committed(value:int)
signal cancelled

var validate:Callable
# 只有纸面上的明确动作可接住同一次落笔。其他页面照常消耗这次点击。
var paper_action:Callable
var face:Font=T.FONT
var ink:=T.FOCUS
var invalid_ink:=T.RUST
var paper:=T.INK
var digits:=6
var active:=false
var text:=""
var issue:=""
var _px:=0
var _unit:=""
var _who:=""
var _selected:=false
var _old_focus:Control
var _overflow:=false

static func digit(ev:InputEventKey)->int:
	if ev.ctrl_pressed or ev.alt_pressed or ev.meta_pressed or ev.shift_pressed: return -1
	if ev.keycode>=KEY_0 and ev.keycode<=KEY_9: return ev.keycode-KEY_0
	if ev.keycode>=KEY_KP_0 and ev.keycode<=KEY_KP_9: return ev.keycode-KEY_KP_0
	return -1

func begin(host:Control,area:Rect2,px:int,unit:String,who:String,initial:String="",first_digit:int=-1)->void:
	_px=px
	_unit=unit
	_who=who
	text=str(first_digit) if first_digit>=0 else initial
	_selected=first_digit<0 and not text.is_empty()
	_old_focus=host.get_viewport().gui_get_focus_owner()
	focus_mode=Control.FOCUS_ALL
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_IBEAM
	host.add_child(self)
	position=area.position
	size=area.size
	grab_focus()
	active=true
	focus_exited.connect(cancel)
	_update()

func _update()->void:
	var n:=-1 if text.is_empty() else int(text)
	issue=validate.call(n) if validate.is_valid() else ""
	if _overflow: issue="件数太大。"
	accessibility_name=_who+"　"+text+_unit
	accessibility_description=issue if issue!="" else "输入件数，回车写下，退出键还原。"
	queue_redraw()
	changed.emit(n,issue)

func _finish(keep:bool)->void:
	if not active: return
	if keep:
		_update()
		if not active: return
		if not text.is_empty() and issue!="":
			_selected=true
			queue_redraw()
			return
	active=false
	hide()
	if is_instance_valid(_old_focus) and _old_focus.is_visible_in_tree() and not _old_focus.is_queued_for_deletion():
		_old_focus.grab_focus()
	queue_free()
	if keep and not text.is_empty(): committed.emit(int(text))
	else: cancelled.emit()

func cancel()->void:
	_finish(false)

func _notification(what:int)->void:
	if active and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_DISABLED]:
		cancel()

func _input(ev:InputEvent)->void:
	if not active or not is_visible_in_tree(): return
	if ev is InputEventMouse:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT and paper_action.is_valid():
			var next:int=paper_action.call(ev.position)
			if next!=0:
				_finish(next>0)
				if not active: return
		get_viewport().set_input_as_handled()
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index==MOUSE_BUTTON_RIGHT: cancel()
			elif ev.button_index==MOUSE_BUTTON_LEFT:
				if get_global_rect().has_point(ev.position):
					_selected=true
					queue_redraw()
				else: _finish(true)
		return
	if not ev is InputEventKey: return
	get_viewport().set_input_as_handled()
	if not ev.pressed or ev.echo: return
	var value:=digit(ev)
	if value>=0:
		if _selected or text=="0": text=""
		_selected=false
		if text.length()>=digits:
			_overflow=true
		else:
			text+=str(value)
			_overflow=false
		_update()
		return
	match ev.keycode:
		KEY_ESCAPE: cancel()
		KEY_ENTER,KEY_KP_ENTER,KEY_TAB: _finish(true)
		KEY_BACKSPACE,KEY_DELETE:
			text="" if _selected or ev.keycode==KEY_DELETE else text.left(maxi(0,text.length()-1))
			_overflow=false
			_selected=false
			_update()
		KEY_A:
			if ev.ctrl_pressed or ev.meta_pressed:
				_selected=true
				queue_redraw()

func _draw()->void:
	var color:=invalid_ink if issue!="" and not text.is_empty() else ink
	draw_rect(Rect2(Vector2.ZERO,size),paper)
	draw_line(Vector2(4,size.y-4),Vector2(size.x-4,size.y-4),color,2.)
	var body:=text+(" "+_unit if _unit!="" else "")
	var w:=face.get_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,-1,_px).x
	var x:=maxf(3.,roundf((size.x-w)*.5))
	var y:=roundf((size.y-face.get_height(_px))*.5+face.get_ascent(_px))
	var end:=x+face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,_px).x
	if _selected and text!="":
		draw_rect(Rect2(x-2,4,minf(size.x-x-1,end-x+4),size.y-10),Color(color,.24))
	else:
		var caret:=minf(end+1,size.x-4)
		draw_line(Vector2(caret,y-_px*.85),Vector2(caret,y+3),color,2.)
	draw_string(face,Vector2(x,y),body,HORIZONTAL_ALIGNMENT_LEFT,size.x-x-1,_px,color)
