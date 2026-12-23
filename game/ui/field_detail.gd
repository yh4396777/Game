extends Control
## 只呈现这次触碰的结果。线索、纸图与重访文字由现场交互一次决定。
const T = preload("res://ui/theme.gd")
const Reading = preload("res://ui/reading.gd")
const Icons = preload("res://ui/icons.gd")
const Iron = preload("res://ui/ironwork.gd")
const ART := {"photo":"card","letter":"document","radio":"scrap_radio","lamp":"lamp","bell":"chime"}
const DURATION := .56
const WIDTH := 814
var kind := ""
var phase := 0.
var _middle := 0.
var _depth := 0.
var _back: Button

func setup(panel, id: String) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1600,900)
	var prop: Dictionary = panel.s.harbor.trail.stories.props(panel.s).get(id,{})
	kind = prop.get("kind","letter")
	var body := str(panel.get_meta("field_line",""))
	accessibility_name = str(prop.get("label",""))
	var px := T.px(27)
	var step := T.px(39)
	var lines := Reading.rows(body,WIDTH,px)
	# 给末尾短句留足一行，避免最后一两个字单独挂在下一行。
	if lines.size()>1 and lines.back().length()<=4:
		var balanced := Reading.rows(body,WIDTH-4*px,px)
		if balanced.size()==lines.size(): lines=balanced
	var height := lines.size()*step
	_depth = maxf(178.,height+64.)
	_middle = 848.-_depth*.5
	var copy := T.label(self,"\n".join(lines),Rect2(434,_middle-height*.5,WIDTH,height),px)
	Reading.typeset(copy,px,step)
	copy.accessibility_name = body
	_back = T.button(self,panel.KeyMap.hint(KEY_E,"收起",panel.show_keys),
		Rect2(1280,_middle-36,204,72),panel.command.emit.bind("back"))
	_back.set_meta("intent","back")
	_back.set_meta("entry",true)
	panel._choices.append(_back)
	panel.shortcuts[panel.KeyMap.key(KEY_E)] = "back"
	if panel.quiet_motion:
		phase = 1.
		set_process(false)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		_back.pressed.emit()

func _process(delta: float) -> void:
	phase = minf(1.,phase+delta/DURATION)
	queue_redraw()
	if phase==1.: set_process(false)

func _draw() -> void:
	var area := Rect2(198,_middle-_depth*.5,1330,_depth)
	T.shade(self,area.grow_individual(335,136,325,175),Vector2(.5,.5),.93)
	if T.deep: T.carbon(self,area,.96)
	# 铃绳挂点固定，纸片略微翻起，阀轮沿轴转动。
	var center := Vector2(260,_middle-19)
	var lift := pow(1.-phase,3.)
	if kind=="wheel":
		draw_set_transform(center,-.52*lift)
		_wheel()
		return
	var source: Rect2 = Icons.SUNDRIES[ART[kind]]
	var extent := source.size*minf(244./source.size.x,236./source.size.y)
	var at := -extent*.5
	if kind=="bell":
		draw_set_transform(center+Vector2(0,at.y),.18*cos(phase*TAU*1.3)*(1.-phase))
		at.y = 0
	else:
		var paper := kind in ["letter","photo"]
		draw_set_transform(center+Vector2(0,28*lift),-.075-.15*lift if paper else 0.)
	draw_texture_rect_region(Icons.COUNTER,Rect2(at+Vector2(7,13),extent),source,Color("070809b0"))
	draw_texture_rect_region(Icons.COUNTER,Rect2(at,extent),source,Color("878d91").lerp(Color.WHITE,1.-lift))

func _wheel() -> void:
	for i in 6:
		var end := Vector2.from_angle(i*TAU/6.)*91.
		draw_line(Vector2(0,5),end+Vector2(0,5),Color("090e11"),22,true)
		var edge := end.orthogonal().normalized()*10
		draw_polygon(PackedVector2Array([edge,end+edge,end-edge,-edge]),
			PackedColorArray([Color("92bed9")]),Iron.GRIP_UV,Iron.PLATE)
	draw_circle(Vector2(0,5),92,Color("100f0c"),false,29,true)
	Iron.ring(self,Vector2.ZERO,106.,Color(.49,1.14,1.68))
	Iron.disc(self,Vector2.ZERO,31.,Color.WHITE)
	draw_circle(Vector2.ZERO,11,Color("b18b5c"))
	draw_line(Vector2(-7,-8),Vector2(7,-2),Color("3f3327"),4,true)
