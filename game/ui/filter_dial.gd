extends Control
## 只读本次装进罐里的实际余量。沿路、翻找和动手共用这支表。
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Studies=preload("res://ui/workbench_studies.gd")
const Ink=preload("res://ui/filter_ink.gdshader")
const LOW:=10.
var _stroke:=ColorRect.new()
var _ink:=ShaderMaterial.new()
var _face:=Control.new()
var _held:=false
var _hover:=false
var _below:=false
var _style:=[]
var fraction:=-1.
var low:=false
var reading:=""

func _init()->void:
	name="FilterDial"
	for node in [self,_stroke,_face]:
		node.mouse_filter=MOUSE_FILTER_IGNORE
	_ink.shader=Ink
	_stroke.material=_ink
	_stroke.show_behind_parent=true
	add_child(_stroke)
	add_child(_face)
	_face.draw.connect(_paint)
	visibility_changed.connect(_put_away)
	hide()

func _ready()->void:
	get_window().focus_exited.connect(_put_away)
	get_window().mouse_exited.connect(_leave)

static func clock(seconds:float)->String:
	var t:=ceili(maxf(0.,seconds))
	return "%d:%02d"%[floori(t/60.),t%60]

static func value(seconds:float)->String:
	if seconds<=0.: return "已耗尽"
	if seconds<.1: return "不足 0.1 秒"
	return "%.1f 秒"%seconds if seconds<=LOW else clock(seconds)

func sync(run,overhead:=false)->void:
	if run.air_capacity<=0.:
		hide()
		return
	_below=overhead
	var dim:=((78. if T.large else 70.) if overhead else (98. if T.large else 84.))
	var next:float=clampf(run.remaining/run.air_capacity,0.,1.)
	var critical:bool=run.remaining<=LOW
	var label:=value(run.remaining)
	var style:=[dim,T.deep,critical]
	if _style!=style:
		_style=style
		size=Vector2.ONE*dim
		_stroke.size=size
		_face.size=size
		low=critical
		_ink.set_shader_parameter("low",low)
		_ink.set_shader_parameter("deep",T.deep)
		_face.queue_redraw()
	if next!=fraction:
		fraction=next
		_ink.set_shader_parameter("amount",fraction)
	if label!=reading:
		reading=label
		accessibility_name="滤罐 "+reading
		if inspecting(): _face.queue_redraw()
	show()

func inspecting()->bool:
	return _held or _hover

func _put_away()->void:
	_held=false
	_leave()
	_face.queue_redraw()

func _leave()->void:
	if not _hover: return
	_hover=false
	_face.queue_redraw()

func _input(ev:InputEvent)->void:
	if not is_visible_in_tree() or not can_process(): return
	if ev is InputEventMouseMotion:
		var point:Vector2=get_global_transform().affine_inverse()*ev.position
		var over:bool=point.distance_to(size*.5)<size.x*.5
		if _hover!=over:
			_hover=over
			_face.queue_redraw()
	elif ev is InputEventKey and Keys.resolve(ev.keycode)==KEY_T and not ev.meta_pressed:
		_held=ev.pressed
		_face.queue_redraw()
		get_viewport().set_input_as_handled()

func _paint()->void:
	var box:=Rect2(size*.207,size*.586)
	var tone:=Color(1.31,1.30,1.24) if not low else Color(1.6,1.03,.69)
	if T.deep: tone*=1.12
	Studies.draw(_face,"spare_filter",box,tone)
	if low:
		# 最后一点墨即将看不清时，罐身的白色叹号仍然可辨。
		var px:=T.px(24)
		var at:=Vector2(size.x*.74,size.y*.80)
		T.shade(_face,Rect2(at-Vector2(16,21),Vector2(32,42)),Vector2(.5,.5),1.)
		T.text(_face,"!",at.x-16,at.y+px*.37,px,T.PAPER,32,HORIZONTAL_ALIGNMENT_CENTER)
	if not inspecting(): return
	var px:=T.px(21)
	var width:=T.FONT.get_string_size(accessibility_name,0,-1,px).x+36.
	var label:=Rect2(size.x+6.,size.y*.5-px, width,px*2.)
	if not _below: label.position=Vector2(-6.,-label.size.y-3.)
	T.carbon(_face,label,.97)
	T.text(_face,accessibility_name,label.position.x,label.get_center().y+px*.36,px,T.PAPER,width,HORIZONTAL_ALIGNMENT_CENTER)
