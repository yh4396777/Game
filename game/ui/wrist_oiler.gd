extends Control
## 灯下的一次保养。热区只在实物上，不建任务，也不写库存或存档。
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const WOOD=preload("res://art/sort_bench.png")
const WRIST=preload("res://art/west_lane/service_wrist.png")
const LIFE=preload("res://art/west_lane/daily_life.png")
const TOOLS:=Rect2(1024,552,494,413)
const ARM:=Rect2(0,307,1536,717)
const SHIELD:=Rect2(442,0,596,307)
const SIZE:=.735
const BASE:=Vector2(1600.-1536.*SIZE,69.)
const BORE:=BASE+Vector2(1028,625)*SIZE
const SEAT:=Rect2(968,373,349,262)
const LIFT:=305.
const SPOUT:=Vector2(1347,579)
const PARK:=Vector2(394,396)
const AIM:=BORE-Vector2(0,34)
const HINGE:=Vector2(1116,670)
const BACK:=Rect2(1447,43,68,75)
# 同一张生活物件图集。沿油罐、手柄的实边取样，布和扳手留在原处。
const CAN:=[Vector2(1062,730),Vector2(1104,702),Vector2(1104,633),Vector2(1133,547),
	Vector2(1364,547),Vector2(1364,669),Vector2(1250,697),Vector2(1241,744),
	Vector2(1230,855),Vector2(1216,887),Vector2(1063,890)]
const LEVER:=[Vector2(1026,811),Vector2(1048,626),Vector2(1109,622),Vector2(1124,651),
	Vector2(1123,678),Vector2(1088,690),Vector2(1065,736),Vector2(1060,812)]
enum Grip { FREE, LIFT_OFF, REPLACE, TIP, PRESS, EXIT }
var trigger:Button
var _panel
var _open:=false
var _docked:=false
var _wet:=false
var _complete:=false
var _grip:=Grip.FREE
var _held:=0
var _start:=Vector2.ZERO
var _pointer:=Vector2.INF
var _pressure:=0.
var _press_drag:=false
var _slide:=0.
var _tip:=PARK
var _drip:=0.
var _test:=0.
var _clock:=0.
var _keyboard:=false

func install(p,surface:Control,compact:bool)->void:
	_panel=p
	name="WristOil"
	size=Vector2(1600,900)
	focus_mode=FOCUS_ALL
	mouse_filter=MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()
	set_process(false)
	p.add_child(self)
	var area:=Rect2(373,33,86,83) if compact else Rect2(374,16,123,100)
	trigger=T.button(surface,"",area,_begin)
	trigger.name="OilCan"
	trigger.accessibility_name="机油壶，给右腕上油"
	trigger.set_meta("custom_focus",true)
	trigger.set_meta("intent","wrist_oil")
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		trigger.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	trigger.draw.connect(_draw_trigger)
	p._choices.append(trigger)

func _draw_trigger()->void:
	var pick:=trigger.has_focus() or trigger.is_hovered()
	var area:=Rect2(Vector2.ZERO,trigger.size)
	area.position.y=2. if trigger.button_pressed else 0.
	trigger.draw_texture_rect_region(LIFE,Rect2(area.position+Vector2(3,4),area.size),TOOLS,Color("020305ba"))
	trigger.draw_texture_rect_region(LIFE,area,TOOLS,Color.WHITE if pick else Color("d9ccbd"))
	if pick: trigger.draw_line(Vector2(8,area.end.y+1),area.end+Vector2(-8,2),T.GOLD,1.5,true)

func _begin()->void:
	if visible or _panel.page!="desk": return
	_open=false
	_docked=false
	_wet=_complete
	_slide=0.
	_tip=PARK
	_drip=0.
	_test=0.
	_keyboard=trigger.has_focus() and not trigger.is_hovered()
	_pointer=Vector2.INF
	move_to_front()
	show()
	set_process(true)
	grab_focus()
	_describe()
	_cue("rub")

func _leave()->void:
	_reset_grip()
	hide()
	set_process(false)
	trigger.grab_focus()
	trigger.queue_redraw()

func _cue(id:String)->void:
	if _panel.sound: _panel.sound.cue(id)

func _cover()->Rect2:
	return Rect2(SEAT.position-Vector2(0,LIFT*_slide),SEAT.size)

func _transform_can()->Transform2D:
	return Transform2D(_tilt(),Vector2(.94,.94),0.,_tip).translated_local(-SPOUT)

func _tilt()->float:
	return clampf((_tip.x-PARK.x)/(AIM.x-PARK.x),0.,1.)

func _target(at:Vector2)->Grip:
	if BACK.has_point(at): return Grip.EXIT
	if _drip>0. or _test>0.: return Grip.FREE
	if _cover().has_point(at) and not _docked: return Grip.REPLACE if _open else Grip.LIFT_OFF
	if not _open or _wet: return Grip.FREE
	var local:=_transform_can().affine_inverse()*at
	if _docked:
		if Rect2(1010,596,205,232).has_point(local): return Grip.PRESS
	elif Geometry2D.is_point_in_polygon(local,PackedVector2Array(CAN)) or Rect2(1019,613,115,218).has_point(local):
		return Grip.TIP
	return Grip.FREE

func _action()->Grip:
	if not _open: return Grip.LIFT_OFF
	if _wet: return Grip.REPLACE
	return Grip.PRESS if _docked else Grip.TIP

func _describe()->void:
	accessibility_name="老雷的右腕。"+_verb(_action())

func _verb(kind:Grip)->String:
	match kind:
		Grip.LIFT_OFF: return "往上提护板"
		Grip.REPLACE: return "扣回护板"
		Grip.TIP: return "壶嘴对准油孔"
		Grip.PRESS: return "压下油把"
		Grip.EXIT: return "收起"
	return ""

func _reset_grip()->void:
	_held=0
	_grip=Grip.FREE
	_press_drag=false
	_pressure=0.
	_slide=1. if _open else 0.
	_tip=AIM if _docked else PARK

func _back()->void:
	if _grip!=Grip.FREE:
		_reset_grip()
	elif _docked and _drip==0.:
		_docked=false
		_reset_grip()
		_describe()
	else:
		_leave()

func _notification(what:int)->void:
	if visible and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_reset_grip()
		_pointer=Vector2.INF

func _input(ev:InputEvent)->void:
	if not is_visible_in_tree() or _panel.page!="desk": return
	if ev is InputEventKey:
		if ev.alt_pressed or ev.meta_pressed: return
		get_viewport().set_input_as_handled()
		if ev.echo: return
		if ev.pressed and ev.keycode==KEY_ESCAPE:
			_back()
		elif ev.pressed and _grip==Grip.FREE and _drip==0. and _test==0. and (Keys.resolve(ev.keycode)==KEY_E or ev.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]):
			_keyboard=true
			_held=ev.keycode
			_grip=_action()
		elif not ev.pressed and _held!=0 and _held==ev.keycode:
			_finish()
		return
	if not ev is InputEventMouse: return
	get_viewport().set_input_as_handled()
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:
		_back()
		return
	if _held: return
	_pointer=get_global_transform_with_canvas().affine_inverse()*ev.position
	_keyboard=false
	if ev is InputEventMouseMotion:
		_drag()
	elif ev.button_index==MOUSE_BUTTON_LEFT:
		if ev.pressed and _grip==Grip.FREE:
			_start=_pointer
			_grip=_target(_pointer)
		elif not ev.pressed and _grip!=Grip.FREE:
			_drag()
			_finish()

func _drag()->void:
	var d:=_pointer-_start
	match _grip:
		Grip.LIFT_OFF: _slide=clampf(-d.y/LIFT,0.,1.)
		Grip.REPLACE: _slide=clampf(1.-d.y/LIFT,0.,1.)
		Grip.TIP:
			_tip=PARK+d
			# 拿住壶身哪一点，倾斜时那一点也得留在手里。
			for i in 3: _tip=_pointer+(PARK-_start).rotated(_tilt())
			if _tip.distance_to(AIM)<57. or _pointer.distance_to(BORE)<50.: _tip=AIM
		Grip.PRESS:
			if d.length()>7.: _press_drag=true
			if _press_drag: _pressure=clampf(d.y/51.,0.,1.)

func _finish()->void:
	var on_rail:=_held!=0 or (absf(_pointer.x-_start.x)<134. and Rect2(Vector2.ZERO,size).has_point(_pointer))
	match _grip:
		Grip.EXIT:
			if BACK.has_point(_pointer): _leave()
		Grip.LIFT_OFF:
			if _slide>.78 and on_rail:
				_open=true
				_cue("latch")
		Grip.REPLACE:
			if _slide<.22 and on_rail:
				_open=false
				_complete=_wet
				if _wet and not T.reduced: _test=.60
				_cue("insert")
		Grip.TIP:
			if _tip.distance_to(AIM)<24.:
				_docked=true
				_cue("click")
		Grip.PRESS:
			if _pressure>=.94 and (_held!=0 or (_pointer-_start).length()<145.):
				_drip=.48
				_cue("drip")
	_reset_grip()
	_pointer=Vector2.INF
	_describe()

func _process(delta:float)->void:
	_clock+=delta
	_test=maxf(0.,_test-delta)
	if _drip>0.:
		_drip=maxf(0.,_drip-delta)
		if _drip==0.:
			_wet=true
			_docked=false
			_reset_grip()
			_describe()
	if _grip==Grip.PRESS and not _press_drag:
		_pressure=minf(1.,_pressure+delta*3.)
	elif _held:
		match _grip:
			Grip.LIFT_OFF: _slide=minf(1.,_slide+delta*2.5)
			Grip.REPLACE: _slide=maxf(0.,_slide-delta*2.5)
			Grip.TIP: _tip=_tip.move_toward(AIM,delta*1620.)
	var target:=_target(_pointer) if _pointer.is_finite() else Grip.FREE
	mouse_default_cursor_shape=CURSOR_DRAG if _grip!=Grip.FREE else (CURSOR_POINTING_HAND if target!=Grip.FREE else CURSOR_ARROW)
	queue_redraw()

func _part(points:Array,tr:Transform2D,tint:Color)->void:
	var shape:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for v:Vector2 in points:
		shape.append(tr*v)
		uv.append(v/LIFE.get_size())
	draw_colored_polygon(shape,tint,uv,LIFE)

func _can(tr:Transform2D,tint:Color)->void:
	_part(LEVER,tr.translated_local(HINGE).rotated_local(-.29*_pressure).translated_local(-HINGE),tint)
	_part(CAN,tr,tint)

func _draw()->void:
	if not visible: return
	draw_texture_rect(WOOD,Rect2(Vector2.ZERO,size),false,Color("b2bcc1") if _panel.deep_ink else Color("d4d6d5"))
	var hint:=_grip
	if hint==Grip.FREE:
		hint=_action() if _keyboard else (_target(_pointer) if _pointer.is_finite() else Grip.FREE)
	var light:=Color("e5d8ca")
	var tone:=Color("eee5d5").lerp(Color("fff6dc"),.5 if T.reduced else .5+.5*sin(_clock*2.2))
	var arm:=Rect2(BASE+ARM.position*SIZE,ARM.size*SIZE)
	var pivot:=Vector2(1586,501)
	var press:=0. if _test==0. or T.reduced else .031*sin(_test*TAU/.6)
	# 试动时整只前臂绕袖口轻转，护板与油孔跟同一个支点。
	draw_set_transform(pivot,press)
	arm.position-=pivot
	draw_texture_rect_region(WRIST,Rect2(arm.position+Vector2(5,13),arm.size),ARM,Color("010204d0"))
	draw_texture_rect_region(WRIST,arm,ARM,light)
	if _wet:
		var bore:=BORE-pivot
		draw_circle(bore,17.,Color("211309f2"),true,-1,true)
		draw_arc(bore,17.,.07,2.33,18,Color("c8883ebd"),2.,true)
		draw_arc(bore,14.,3.60,4.41,16,Color("ffe2a6de"),2.,true)
		draw_arc(bore,26.,.87,1.87,12,Color("55360fb5"),3.,true)
	var cover:=_cover()
	cover.position-=pivot
	draw_texture_rect_region(WRIST,Rect2(cover.position+Vector2(2,6+3*_slide),cover.size),SHIELD,Color("050609d7"))
	draw_texture_rect_region(WRIST,cover,SHIELD,tone if hint in [Grip.LIFT_OFF,Grip.REPLACE] else light)
	draw_set_transform(Vector2.ZERO)
	# 油嘴、压把和油孔都按实物在图集里的坐标取点。
	var tr:=_transform_can()
	var shade:=Vector2(6,8) if _tip==PARK else Vector2(10,19)
	_can(tr.translated(shade),Color("030405b0"))
	_can(tr,tone if hint in [Grip.TIP,Grip.PRESS] else light)
	if _drip>0. or _pressure>0.:
		var t:=1.-_drip/.48 if _drip>0. else 0.
		var at:=AIM.lerp(BORE,t*t)
		var r:=5.3 if _drip>0. else 4.*_pressure
		draw_circle(at,r,Color("9f5d23"),true,-1,true)
		draw_circle(at-Vector2(1,1),r*.53,Color("ffdf93"),true,-1,true)
	T.text(self,"×",BACK.position.x,92,T.px(30),T.FOCUS if hint==Grip.EXIT else T.PAPER,BACK.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if (_keyboard or _panel.show_keys) and hint!=Grip.FREE and hint!=Grip.EXIT and _drip==0. and _test==0. and not (_complete and not _open and _grip==Grip.FREE):
		var verb:=_verb(hint)
		if _keyboard and _panel.show_keys: verb="按住 "+Keys.hint(KEY_E,verb,true)
		T.text(self,verb,478,860,T.px(T.BODY),T.PAPER,610.,HORIZONTAL_ALIGNMENT_CENTER)
