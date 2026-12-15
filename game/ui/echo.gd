extends Control
## The field recorder is read-only. Scrubbing through the five recordings
## never spends a charge. The session owns the recorder, even while inspected.
const T=preload("res://ui/theme.gd")
const PLATE=preload("res://art/echo.png")
const HUB=Vector2(979,440)
const STOP=.78
var host
var position_on_dial:=0.
var dragging:=false
var last_angle:=0.
var notch:=0
var direction:=0
var latched:=false
var moving:=0.

func setup(p) -> void:
	host=p
	size=Vector2(1600,900)
	notch=clampi(5-p.s.echo_left(),0,4)
	position_on_dial=notch*STOP
	queue_redraw()

func _scrub(delta: float) -> void:
	position_on_dial=clampf(position_on_dial+delta,0.,4.*STOP)
	var n:=roundi(position_on_dial/STOP)
	if n!=notch:
		notch=n
		host.sound.cue("dial")
		moving=.25
	queue_redraw()

func _process(dt: float) -> void:
	if direction and latched: _scrub(dt*2.4*direction)
	elif not dragging:
		var rest:=notch*STOP
		if position_on_dial!=rest:
			position_on_dial=move_toward(position_on_dial,rest,dt*2.9)
			queue_redraw()
	if moving>0.:
		moving=maxf(0,moving-dt)
		queue_redraw()

func _draw() -> void:
	draw_texture_rect(PLATE,Rect2(0,0,1600,900),false,Color("c3c4c2"))
	var left: int=host.s.echo_left()
	for j in 5:
		var theta: float=(j-2)*STOP
		var p:=HUB+Vector2.UP.rotated(theta)*221
		draw_circle(p,8.4,Color("392f22"),true,-1,true)
		draw_circle(p,5.7,Color("ecc279" if j>=5-left else "241a11"),true,-1,true)
		if j==notch: draw_arc(p,12,0,TAU,24,Color("423327"),1.8,true)
	var r:=position_on_dial-2*STOP
	draw_set_transform(HUB,r)
	draw_line(Vector2(0,-135),Vector2(0,-175),Color("ede3c9"),6.,true)
	draw_set_transform(Vector2.ZERO)
	if dragging or latched: draw_arc(HUB,195,r-1.2-PI*.5,r+1.2-PI*.5,86,Color("dfbd7691"),2,true)
	var label: String="录音 %d　　%s　　%d / 5" % [notch+1,"有声" if notch>=5-left else "空白",left]
	T.carbon(self,Rect2(581,781,438,72),.88)
	draw_string(T.story(),Vector2(596,825),label,HORIZONTAL_ALIGNMENT_CENTER,408,27,T.PAPER)
	if moving>0. and notch>=5-left:
		for n in 21:
			var h:=2.+absf(sin(n*.73+moving*34.))*12.
			draw_line(Vector2(537+n*6,413-h),Vector2(537+n*6,413),Color("ffe29b",moving*2.8),2,true)

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or not ev is InputEventKey or ev.echo: return
	match ev.keycode:
		KEY_E,KEY_ENTER: latched=ev.pressed
		KEY_LEFT,KEY_A: direction=-1 if ev.pressed else 0
		KEY_RIGHT,KEY_D: direction=1 if ev.pressed else 0
		KEY_R:
			if ev.pressed: host.command.emit("back")
		_: return
	queue_redraw()
	get_viewport().set_input_as_handled()

func _gui_input(ev: InputEvent) -> void:
	if not ev is InputEventMouse: return
	var offset: Vector2=ev.position-HUB
	var hot:=offset.length()<213
	mouse_default_cursor_shape=CURSOR_DRAG if dragging else (CURSOR_POINTING_HAND if hot else CURSOR_ARROW)
	if ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed: host.command.emit("back")
		elif ev.button_index==MOUSE_BUTTON_LEFT:
			dragging=ev.pressed and hot
			last_angle=offset.angle()
			queue_redraw()
	elif dragging and ev is InputEventMouseMotion:
		var a:=offset.angle()
		if offset.length()>23: _scrub(wrapf(a-last_angle,-PI,PI))
		last_angle=a
