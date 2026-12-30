extends Control
## 片段共用暂停、跳过和失焦规则。按下时从未出现在这里的鼠标不能在松手时跳片。
signal finished
const T=preload("res://ui/theme.gd")
const SKIP:=Rect2(1404,18,176,73)
const HOLD:=Rect2(1163,18,238,73)
var elapsed:=0.
var paused:=false
var background:=false
var quiet:=false
var large:=false
var deep:=false
var keys:=true
var preview:=false
var _hover:=-1
var _press:=-1
var doorway:AudioStreamPlayer
var _hint_time:=-1.

func _ready()->void:
	size=Vector2(1600,900)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_STOP
	hide()
	set_process_input(false)

func finish()->void:
	if not visible: return
	set_process_input(false)
	if doorway and not preview: doorway.handover()
	hide()
	finished.emit()

func suspend(lost:bool)->void:
	background=lost
	if doorway and not preview: doorway.stream_paused=lost or paused
	_press=-1
	queue_redraw()

func _action(id:int)->void:
	if id==1: finish()
	elif id==0:
		paused=not paused
		_hint_time=elapsed+1.8
		suspend(background)

func _input(event:InputEvent)->void:
	if not visible: return
	get_viewport().set_input_as_handled()
	if background: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: _action(1)
			KEY_SPACE: _action(0)
	if event is InputEventMouse:
		if (event is InputEventMouseMotion and event.relative.length()>1.) or event is InputEventMouseButton:
			_hint_time=elapsed+1.6
		# 视口的输入已经换算成逻辑坐标。
		var at:Vector2=get_global_transform().affine_inverse()*event.position
		_hover=1 if SKIP.has_point(at) else (0 if HOLD.has_point(at) else -1)
		mouse_default_cursor_shape=CURSOR_POINTING_HAND if _hover>=0 else CURSOR_ARROW
		queue_redraw()
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: _press=_hover
			else:
				var id:=_press
				_press=-1
				if id==_hover: _action(id)


func _words(body:String,r:Rect2,px:int,tint:Color,face:Font)->void:
	var center:=r.get_center().y+(face.get_ascent(px)-face.get_descent(px))*.5
	var origin:=Vector2(r.position.x,roundf(center))
	draw_string(face,origin+Vector2(2,3),body,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,Color("02070a",tint.a))
	draw_string(face,origin,body,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,tint)

func _buttons()->void:
	if preview or (elapsed>_hint_time and not paused): return
	for j in 2:
		var title:String=("继续" if paused else "暂停") if j==0 else "跳过"
		if keys: title=("空格  " if j==0 else "Esc  ")+title
		var r:Rect2=HOLD if j==0 else SKIP
		_words(title,r,T.px(T.BODY),Color.WHITE if j==_hover or deep else Color("b9c6c4"),T.FONT)
		if j==_hover: draw_rect(Rect2(r.position.x+32,83,r.size.x-64,2),Color.WHITE)
