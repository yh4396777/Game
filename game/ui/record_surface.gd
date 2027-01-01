extends Control
## 唱机、餐票和值班簿共享输入。焦点只供读屏和手柄定位，不能替玩家触碰实物。
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Props=preload("res://ui/counter_props.gd")
const JACKETS=preload("res://art/record_sleeves.png")
const SLEEVES:=[Rect2(23,13,595,606),Rect2(631,12,605,609),Rect2(22,628,598,617),Rect2(631,625,607,624)]
var desk
var buttons:={}
var grabbed:=""
var hot:=""
var focused:=""
var by_key:=false
var down:=Vector2.ZERO
var at:=Vector2.INF
var held_key:=0
var tip:=""

func place(d)->void:
	desk=d
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_IGNORE
	desk.controls.add_child(self)
	desk.surface=self

func target(id:String,r:Rect2,spoken:String,primary:=false)->Button:
	var b:=Button.new()
	b.position=r.position
	b.size=r.size
	b.mouse_filter=MOUSE_FILTER_IGNORE
	b.focus_mode=FOCUS_ALL
	b.flat=true
	b.accessibility_name=spoken
	b.set_meta("intent",id)
	b.set_meta("custom_focus",true)
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	add_child(b)
	buttons[id]=b
	desk.allowed.append(id)
	if primary or not desk.focus_btn: desk.focus_btn=b
	b.focus_entered.connect(_focus.bind(id))
	b.focus_exited.connect(_blur.bind(id))
	b.pressed.connect(_activate.bind(id))
	return b

func _focus(id:String)->void:
	focused=id
	queue_redraw()

func _blur(id:String)->void:
	if focused==id:
		focused=""
		by_key=false
		held_key=0
		queue_redraw()

func _live()->bool:
	return is_inside_tree() and is_visible_in_tree() and desk.surface==self and not is_queued_for_deletion()

func _activate(id:String)->void:
	if _live() and grabbed=="" and held_key==0 and id in buttons and not buttons[id].disabled: desk._act(id)

func interrupt()->void:
	grabbed=""
	held_key=0
	by_key=false
	hot=""
	tip=""
	at=Vector2.INF
	queue_redraw()

func _input_key(ev:InputEvent)->int:
	if ev is InputEventKey:
		if ev.alt_pressed or ev.ctrl_pressed or ev.meta_pressed: return 0
		return Keys.resolve(ev.keycode)
	if ev is InputEventJoypadButton:
		return {JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_R}.get(ev.button_index,0)
	return 0

func keys(ev:InputEvent)->bool:
	var k:=_input_key(ev)
	if not k: return false
	if k==KEY_ESCAPE:
		if not ev.pressed: return true
		if grabbed!="" or held_key!=0:
			interrupt()
			return true
		return false
	if grabbed!="": return true
	if k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB]:
		if not ev.pressed or held_key!=0: return held_key!=0
		by_key=true
		hot=""
		tip=""
		at=Vector2.INF
		queue_redraw()
		return false
	if k not in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE] or not focused: return false
	# 跨门按下的 E 要由原场景接到松开，不能让工作台截走。
	if not ev.pressed and k!=held_key: return false
	if ev is InputEventKey and ev.echo: return true
	if ev.pressed and held_key==0:
		held_key=k
		by_key=true
		hot=""
		tip=""
		at=Vector2.INF
	elif not ev.pressed and k==held_key:
		held_key=0
		_activate(focused)
	queue_redraw()
	return true

func jacket(n:int,r:Rect2,lit:bool,raise_by:=0.)->void:
	var crop:Rect2=SLEEVES[n]
	draw_texture_rect_region(JACKETS,Rect2(r.position+Vector2(5,8+raise_by),r.size),crop,Color("05060bbb"))
	draw_texture_rect_region(JACKETS,r,crop,Color("fffdee") if lit else Color("c4bfb4"))

func who()->String:
	return grabbed if grabbed else (focused if by_key else hot)

func handle_cursor(_point:Vector2)->int:
	return Input.CURSOR_DRAG if grabbed else (Input.CURSOR_POINTING_HAND if hot else -1)
