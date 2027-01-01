extends Control
## 床头的住院单始终能取。合照只在亲自照过以后压进同一叠纸里。
const Ink=preload("res://ui/field_ink.gd")
const PAIR:=Rect2(58,198,722,476)
const PHONE:=Vector2(1172,446)
const Home=preload("res://world/west_lane_home.gd")
const Sketch=preload("res://ui/milo_sketch.gd")
const Form=preload("res://ui/ward_sheet.gd")
const Leaf=preload("res://ui/paper_leaf.gd")
const T=preload("res://ui/theme.gd")
const SHEET:=Vector2(856,564)
const PRINT:=Rect2(-534,-251,1068,502)
const FRONT:=Form.FRONT
const REVERSE:=Form.REVERSE
const SUNNY:="晴天。米洛穿着雨衣，挨着我笑得眯起了眼。"
var _panel
var _home:Home
var _paper:=Leaf.new()
var _sun:Node2D
var _comparison:Node2D
var _snap:Button
var _compare:Button
var _photo:=false
var _close:=false
var _press:=""
var _gloss:=preload("res://ui/print_gloss.gd").new()
var _ink:Ink
var _faces:Array[Ink]=[]
var _suspended:=false

func lift(home:Home)->void:
	_home=home
	_home.photo_lifted=true
	_home.queue_redraw()

func _exit_tree()->void:
	if is_instance_valid(_home):
		_home.photo_lifted=false
		_home.queue_redraw()

func _face(surface:CanvasItem,back:bool)->void:
	Form.draw_sheet(surface,not back,Rect2(Vector2.ZERO,SHEET),_panel.large_type,_panel.deep_ink,false,_faces[int(back)])

func _print()->void:
	_sun.draw_texture_rect_region(Form.ROOM,Rect2(PRINT.position+Vector2(9,15),PRINT.size),Rect2(169,373,413,272),Color("020202bf"))
	Home.photograph(_sun,PRINT)

func _device(verb:String,label:String,action:Callable)->Button:
	var b:=T.button(self,"",Rect2(1300,338,266,190),action)
	b.set_meta("intent",verb)
	b.set_meta("custom_focus",true)
	b.accessibility_name=label
	for mode in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	b.draw.connect(_phone.bind(b))
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	_panel._choices.append(b)
	return b

func _phone(b:Button)->void:
	var center:=b.size*.5
	var held:=b.button_pressed
	if held and not T.reduced: center.y+=3.
	var camera:=b==_snap
	Sketch.phone(b,center,.30,false,not camera and _panel.s.pickup.met_milo())
	if camera:
		var shutter:=center+Vector2(97,0)
		b.draw_circle(shutter,14,Color("21221e"))
		b.draw_circle(shutter,11,Color("e9e4d3") if not held else Color("d0ae7f"))
		b.draw_arc(shutter,15,0,TAU,32,Color("d8d5c8"),1.6,true)
	if b.is_hovered() or b.has_focus():
		var px:=T.px(22)
		T.text(b,b.accessibility_name,0,b.size.y+px,px,T.PAPER,b.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func setup(panel)->void:
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_IGNORE
	_panel=panel
	for front in [true,false]:
		_faces.append(Form.lettering(front,Rect2(Vector2.ZERO,SHEET),panel.large_type,panel.deep_ink))
	add_child(_paper)
	_paper.setup(Vector2(800,440),SHEET,_face,panel.quiet_motion,-.032)
	_paper.set_process_input(false)
	_paper.settled.connect(_settled)
	_paper.magnified.connect(func(_nearby:bool): _arrange())
	_photo=panel.s.pickup.photo_on>0
	if _photo:
		_sun=Node2D.new()
		add_child(_sun)
		_sun.draw.connect(_print)
	_comparison=Node2D.new()
	add_child(_comparison)
	_comparison.hide()
	_comparison.draw.connect(_pair)
	_snap=_device("snap_notes","拍下旧画",_take)
	_compare=_device("compare_notes","对照手册",_compare_notes)
	add_child(_gloss)
	get_window().focus_exited.connect(_blur)
	get_window().focus_entered.connect(_resumed)
	_arrange()

func _blur()->void:
	_suspended=true
	put_down()

func _resumed()->void:
	_suspended=false

func _draw()->void:
	draw_rect(Rect2(0,0,1600,900),Color("060b0ef0" if T.deep else "070e11d8"))
	T.shade(self,Rect2(53,27,1494,762),Vector2(.5,.5),.85)

func _pair()->void:
	var box:=PAIR
	_comparison.draw_texture_rect_region(Form.ROOM,Rect2(box.position+Vector2(9,16),box.size),Rect2(169,373,413,272),Color("030406ba"))
	Form.draw_sheet(_comparison,false,box,_panel.large_type,_panel.deep_ink)
	Sketch.phone(_comparison,PHONE,.86,false,_panel.s.pickup.met_milo())

func _can_use()->bool:
	return not _suspended and is_visible_in_tree() and can_process() and _panel.page=="family_print" and not _paper._moving() and _press=="" and _paper.back and not _photo

func _take()->void:
	if not _can_use() or _comparison.visible or not is_instance_valid(_home) or not _home.photo_lifted: return
	if not _panel.s.pickup.photograph(_panel.s): return
	if _panel.sound: _panel.sound.cue("click")
	_compare_notes()

func _compare_notes()->void:
	if not _can_use(): return
	if not _panel.s.pickup.met_milo() and not _panel.s.pickup.at_counter(_panel.s).get("pictured",false): return
	_comparison.visible=not _comparison.visible
	_arrange()

func _arrange()->void:
	_gloss.clear()
	var paired:=_comparison.visible
	var reverse:=_paper.back and not _photo
	_snap.visible=not paired and reverse and _panel.s.pickup.picture_waiting(_panel.s)
	_compare.visible=not paired and not _snap.visible and reverse and (_panel.s.pickup.met_milo() or _panel.s.pickup.at_counter(_panel.s).get("pictured",false))
	_compare.accessibility_name="对照手册" if _panel.s.pickup.met_milo() else "看拍的画"
	accessibility_name=SUNNY if _photo else (REVERSE if _paper.back else FRONT)
	_paper.position.x=-71. if _snap.visible or _compare.visible else 0.
	if _sun:
		_sun.visible=not paired and (_photo or not _paper.near)
		_paper.position.y=-43. if _photo else 0.
		_paper.modulate=Color("bab09e") if _photo else Color.WHITE
		_sun.modulate=Color.WHITE if _photo else Color("857e74")
		_sun.position=Vector2(800,449 if _close else 478) if _photo else Vector2(820,416)
		_sun.rotation=.024 if _photo else .087
		_sun.scale=Vector2.ONE*(1.27 if _photo and _close else 1.)
		move_child(_sun,1 if _photo else 0)
	_paper.visible=not (paired or (_photo and _close))
	_ink=_faces[int(_paper.back)]
	if paired:
		_comparison.queue_redraw()
		var west:bool=_panel.s.pickup.met_milo()
		accessibility_name+="　手机上是米洛的画。"+Sketch.DESCRIPTION if west else "　旧画已经拍下来了，原件还在。"
		_ink=Form.lettering(false,PAIR,T.large,T.deep)
		_ink.lines.append_array(Sketch.phone_ink(PHONE,.86,west).lines)

func _settled(_back_up:bool)->void:
	if _panel.sound: _panel.sound.cue("leaf")
	_arrange()

func _zoom()->void:
	if _comparison.visible: return
	if _photo:
		_close=not _close
		_arrange()
	else: _paper.zoom()

func _switch()->void:
	if not _sun or _paper._moving() or _comparison.visible: return
	if _panel.sound: _panel.sound.cue("paper")
	if _paper.near: _paper.zoom()
	_close=false
	_photo=not _photo
	_arrange()

func put_down()->void:
	_gloss.clear()
	_press=""
	_paper.cancel()

func _hit(point:Vector2)->String:
	var local:=get_global_transform().affine_inverse()*point
	var paper:bool=_paper.visible and _paper._on_sheet(local-_paper.position)
	var photograph:bool=_sun!=null and _sun.visible and PRINT.has_point(_sun.to_local(point))
	if _photo and photograph: return "photo"
	if paper: return "paper"
	return "photo" if photograph else ""

func _print_frame()->Transform2D:
	if _comparison.visible: return Transform2D.IDENTITY
	return _paper.get_transform()*_paper.sheet_frame()

func _margin()->void:
	if not _gloss.visible: return
	if _comparison.visible:
		var bound:=PAIR if _gloss.index==0 else Sketch.phone_image(PHONE,.86)
		_gloss.position.y=bound.end.y+19.
	else:
		var bound:=_print_frame()*Rect2(Vector2.ZERO,SHEET)
		if _snap.visible or _compare.visible: bound=bound.merge(_snap.get_rect())
		_gloss.beside(bound)

func handle_cursor(local:Vector2)->int:
	if _paper.held: return Input.CURSOR_DRAG
	if _comparison.visible: return -1
	var hit:=_hit(get_global_transform()*local)
	if hit=="paper" and not _photo: return Input.CURSOR_MOVE
	if not hit.is_empty(): return Input.CURSOR_POINTING_HAND
	return -1

func _cancel()->void:
	if _paper._moving() or not _press.is_empty(): put_down()
	elif _comparison.visible: _compare_notes()
	else: _panel.command.emit("back")

func _key(key:int,shift:bool)->bool:
	if key==KEY_ESCAPE or key==_panel.KeyMap.key(KEY_E):
		_cancel()
		return true
	if _paper._moving() or not _press.is_empty(): return true
	if key in [KEY_T,KEY_TAB]:
		if not _photo:
			_gloss.cycle(_ink,-1 if shift else 1,_print_frame())
			_margin()
		return true
	_gloss.clear()
	if _comparison.visible:
		if key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER,KEY_C]: _compare_notes()
		return true
	if key in [KEY_C,KEY_ENTER,KEY_KP_ENTER] and (_snap.visible or _compare.visible):
		if _snap.visible: _take()
		else: _compare_notes()
		return true
	match key:
		KEY_Z: _zoom()
		KEY_UP,KEY_W,KEY_PLUS,KEY_EQUAL,KEY_KP_ADD:
			if not (_close if _photo else _paper.near): _zoom()
		KEY_HOME,KEY_DOWN,KEY_S,KEY_MINUS,KEY_KP_SUBTRACT:
			if (_close if _photo else _paper.near): _zoom()
		KEY_F: _switch()
		KEY_R,KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER:
			if _photo: _switch()
			else: _paper.flip()
		_: return false
	return true

func _mouse(ev:InputEventMouse)->bool:
	var local:Vector2=get_global_transform().affine_inverse()*ev.position
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		_cancel()
		return true
	if _paper.held:
		_gloss.clear()
		_paper._input(ev)
		return true
	if ev is InputEventMouseMotion:
		if not _paper._moving() and not _photo and _press.is_empty():
			_gloss.probe(_ink,local,_print_frame())
			_margin()
		return false
	if not ev is InputEventMouseButton: return false
	if _paper._moving(): return true
	if ev.pressed: _gloss.clear()
	if _comparison.visible:
		if ev.button_index==MOUSE_BUTTON_LEFT:
			if ev.pressed:
				if _ink.hit(local)<0: _press="paired"
			elif _press=="paired":
				_press=""
				if _ink.hit(local)<0: _compare_notes()
		return true
	var clicked:=_hit(ev.position)
	if ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed and _press!="":
		var previous:=_press
		_press=""
		if previous=="desk" and clicked=="" and not _is_device(local):
			_cancel()
		elif clicked==previous:
			if _photo and clicked=="photo": _zoom()
			else: _switch()
		return true
	if _is_device(local) or not ev.pressed: return false
	if clicked=="":
		if ev.button_index!=MOUSE_BUTTON_LEFT: return false
		_press="desk"
	elif not _photo and clicked=="paper":
		_paper._input(ev)
	elif ev.button_index==MOUSE_BUTTON_LEFT: _press=clicked
	elif _photo and clicked=="photo" and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if _close!=(ev.button_index==MOUSE_BUTTON_WHEEL_UP): _zoom()
	else: return false
	return true

func _is_device(point:Vector2)->bool:
	return (_snap.visible or _compare.visible) and _snap.get_rect().has_point(point)

func _input(ev:InputEvent)->void:
	if not is_visible_in_tree() or not can_process() or _suspended: return
	var viewport:=get_viewport()
	var used:=false
	if ev is InputEventMouse: used=_mouse(ev)
	elif ev is InputEventKey and ev.pressed and not ev.echo: used=_key(ev.keycode,ev.shift_pressed)
	elif ev is InputEventJoypadButton and ev.pressed:
		var key:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_SPACE,JOY_BUTTON_Y:KEY_TAB,
			JOY_BUTTON_LEFT_SHOULDER:KEY_MINUS,JOY_BUTTON_RIGHT_SHOULDER:KEY_PLUS,JOY_BUTTON_DPAD_RIGHT:KEY_F}.get(ev.button_index,0)
		if key: used=_key(key,false)
	if used: viewport.set_input_as_handled()
