extends Control
## 床头的住院单始终能取。合照只在亲自照过以后压进同一叠纸里。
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
var _translated:=false
var _sides:Array[CanvasItem]=[]
var _close:=false
var _press:=""
var _flip:Button
var _swap:Button
var _language:Button
var _near:Button
var _back:Button

func lift(home:Home)->void:
	_home=home
	_home.photo_lifted=true
	_home.queue_redraw()

func _exit_tree()->void:
	if is_instance_valid(_home):
		_home.photo_lifted=false
		_home.queue_redraw()

func _face(surface:CanvasItem,back:bool)->void:
	if not _sides.has(surface): _sides.append(surface)
	Form.draw_sheet(surface,not back,Rect2(Vector2.ZERO,SHEET),_panel.large_type,_panel.deep_ink,_translated)

func _print()->void:
	_sun.draw_texture_rect_region(Form.ROOM,Rect2(PRINT.position+Vector2(9,15),PRINT.size),Rect2(169,373,413,272),Color("020202bf"))
	Home.photograph(_sun,PRINT)

func _button(label:String,verb:String,action:Callable)->Button:
	var b:=T.button(self,label,Rect2(0,776,218,83),action,false,T.px(T.REPLY))
	b.set_meta("intent",verb)
	_panel._choices.append(b)
	return b

func setup(panel)->void:
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_IGNORE
	_panel=panel
	add_child(_paper)
	_paper.setup(Vector2(800,387),SHEET,_face,panel.quiet_motion,-.032)
	# 同一处按下和松开都应交给先拿住的那件东西。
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
	_flip=_button("翻到背面","flip",_paper.flip)
	_language=_button("看中文","translate",_translate)
	if _sun: _swap=_button("看住院单","switch",_switch)
	_snap=_button("拍下旧画","snap_notes",_take)
	_compare=_button("对照手册","compare_notes",_compare_notes)
	_near=_button("凑近看","zoom",_zoom)
	_back=_button("放回","back",panel.command.emit.bind("back"))
	_arrange()
	var first:=_swap if _photo else _flip
	first.set_meta("entry",true)
	first.grab_focus()

func _draw()->void:
	draw_rect(Rect2(0,0,1600,900),Color("060b0ef0" if T.deep else "070e11d8"))
	T.shade(self,Rect2(53,27,1494,762),Vector2(.5,.5),.85)

func _pair()->void:
	var box:=Rect2(58,155,722,476)
	_comparison.draw_texture_rect_region(Form.ROOM,Rect2(box.position+Vector2(9,16),box.size),Rect2(169,373,413,272),Color("030406ba"))
	Form.draw_sheet(_comparison,false,box,_panel.large_type,_panel.deep_ink,_translated)
	Sketch.phone(_comparison,Vector2(1172,400),.86,_translated,_panel.s.pickup.met_milo())

func _can_use()->bool:
	return is_visible_in_tree() and can_process() and _panel.page=="family_print" and not _paper._moving() and _press=="" and _paper.back and not _photo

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
	_compare.grab_focus()

func _arrange()->void:
	var paired:=_comparison.visible
	var reverse:=_paper.back and not _photo
	_flip.visible=not _photo and not paired
	_near.visible=not paired
	if _swap: _swap.visible=not paired
	_snap.visible=reverse and _panel.s.pickup.picture_waiting(_panel.s)
	_compare.visible=reverse and (_panel.s.pickup.met_milo() or _panel.s.pickup.at_counter(_panel.s).get("pictured",false))
	_compare.text="收起手机" if paired else ("对照手册" if _panel.s.pickup.met_milo() else "看拍的画")
	_language.visible=not _photo
	_language.text="看原文" if _translated else "看中文"
	_flip.text="翻回正面" if _paper.back else "翻到背面"
	_near.text="放远些" if (_close if _photo else _paper.near) else "凑近看"
	accessibility_name=SUNNY if _photo else (REVERSE if _paper.back else FRONT)
	if _sun:
		_swap.text="看住院单" if _photo else "看合照"
		_sun.visible=_photo or not _paper.near
		_paper.visible=not (_photo and _close)
		_paper.position.y=-32. if _photo else 0.
		_paper.modulate=Color("bab09e") if _photo else Color.WHITE
		_sun.modulate=Color.WHITE if _photo else Color("857e74")
		_sun.position=Vector2(800,390 if _close else 452) if _photo else Vector2(820,363)
		_sun.rotation=.024 if _photo else .087
		_sun.scale=Vector2.ONE*(1.27 if _photo and _close else 1.)
		move_child(_sun,1 if _photo else 0)
	_paper.visible=not (paired or (_photo and _close))
	if paired:
		if _sun: _sun.hide()
		_comparison.queue_redraw()
		accessibility_name+="　手机上是米洛的画。"+Sketch.DESCRIPTION if _panel.s.pickup.met_milo() else "　旧画已经拍下来了，原件还在。"
	var buttons:Array=_panel._choices.filter(func(b:Button):return b.visible)
	for i in buttons.size():
		var b:Button=buttons[i]
		b.position.x=roundf(800.-b.size.x*.5+261.*(i-(buttons.size()-1)*.5))

func _settled(_back_up:bool)->void:
	if _panel.sound: _panel.sound.cue("leaf")
	_arrange()

func _zoom()->void:
	if _comparison.visible: return
	if _photo:
		_close=not _close
		_arrange()
	else: _paper.zoom()

func _translate()->void:
	if _photo or _paper._moving() or not _press.is_empty(): return
	_translated=not _translated
	# 同一张纸同一姿势，只重印两面的字。翻回时保留当前阅读方式。
	for side in _sides:
		side.queue_redraw()
		side.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
	_paper._pose(_paper.angle)
	_arrange()

func _switch()->void:
	if not _sun or _paper._moving() or _comparison.visible: return
	if _panel.sound: _panel.sound.cue("paper")
	if _paper.near: _paper.zoom()
	_close=false
	_photo=not _photo
	_arrange()
	if _photo: _swap.grab_focus()
	else: _flip.grab_focus()

func put_down()->void:
	_press=""
	_paper.cancel()

func _hit(point:Vector2)->String:
	var local:=get_global_transform().affine_inverse()*point
	var paper:bool=_paper.visible and _paper._on_sheet(local-_paper.position)
	var photograph:bool=_sun!=null and _sun.visible and PRINT.has_point(_sun.to_local(point))
	if _photo and photograph: return "photo"
	if paper: return "paper"
	return "photo" if photograph else ""

func _input(ev:InputEvent)->void:
	if not is_visible_in_tree(): return
	var cancel:bool=(ev is InputEventKey and ev.keycode==KEY_ESCAPE and ev.pressed) or (ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed)
	if cancel:
		get_viewport().set_input_as_handled()
		if _comparison.visible: _compare_notes()
		elif _paper._moving() or not _press.is_empty(): put_down()
		else: _panel.command.emit("back")
		return
	if ev is InputEventKey and ev.keycode in [KEY_SPACE,KEY_R,KEY_Z,KEY_T]:
		get_viewport().set_input_as_handled()
		if not ev.pressed or ev.echo or _paper._moving() or not _press.is_empty(): return
		if ev.keycode==KEY_T: _translate()
		elif _comparison.visible: _compare_notes()
		elif ev.keycode==KEY_Z: _zoom()
		elif _photo: _switch()
		else: _paper.flip()
		return
	if _comparison.visible or not ev is InputEventMouse: return
	if _paper.held:
		_paper._input(ev)
		return
	if not ev is InputEventMouseButton: return
	var clicked:=_hit(ev.position)
	if ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed and _press!="":
		get_viewport().set_input_as_handled()
		var previous:=_press
		_press=""
		if clicked==previous:
			if _photo and clicked=="photo": _zoom()
			else: _switch()
		return
	if clicked=="" or not ev.pressed or _paper._moving(): return
	if not _photo and clicked=="paper":
		_paper._input(ev)
		return
	if ev.button_index==MOUSE_BUTTON_LEFT:
		_press=clicked
	elif _photo and clicked=="photo" and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if _close!=(ev.button_index==MOUSE_BUTTON_WHEEL_UP): _zoom()
	else: return
	get_viewport().set_input_as_handled()
