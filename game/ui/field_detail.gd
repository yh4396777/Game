extends Control
## 只呈现这次触碰的结果。线索、纸图与重访文字由现场交互一次决定。
const T = preload("res://ui/theme.gd")
const Reading = preload("res://ui/reading.gd")
const Icons = preload("res://ui/icons.gd")
const Iron = preload("res://ui/ironwork.gd")
const Paper = preload("res://ui/water_papers.gd")
const Supper = preload("res://ui/shore_supper.gd")
const Fittings = preload("res://ui/shore_fittings.gd")
const Leaves = preload("res://ui/shore_papers.gd")
const ART := {"photo":"card","letter":"document","radio":"scrap_radio","lamp":"lamp","bell":"chime"}
const DURATION := .56
const WIDTH := 814
const PHONE = preload("res://art/terminal.png")
const YARD = preload("res://art/west_lane/yard_print.png")
const STAGE := Rect2(6,258,628,548)
const PAGE := Vector2(480,360)
var kind := ""
var phase := 0.
var _middle := 0.
var _depth := 0.
var _back: Button
var _film_wheel:=false
var _offset:=0.
var _face_text:Label
var _front_body:=""
var _back_body:=""
var _supper:Supper
var _fitting:Fittings
var _leaf:Leaves
var _subject := ""
var _view: SubViewport
var _object: Node3D
var _front: Sprite3D
var _reverse: Sprite3D
var _zoom: Button
var _flip: Button
var _near := false
var _quiet := false
var _drag := false
var _anchor := Vector2.ZERO
var _origin := Vector2.ZERO
var _angles := Vector2.ZERO
var _turn: Tween
var _extent := Vector2(308,300)

# 证人只在靠近并开口时取证。重新排版或暂停回来不能再记一次口供。
static func speak(panel)->void:
	var witness:Dictionary=panel.get_meta("witness",{})
	var person:Dictionary=panel.s.harbor.trail.People.resident(panel.s)
	if panel.arg!="wing_person" or not witness or not person or person.label!=witness.speaker:
		panel.clear()
		return
	var answer:String={"keeper":"好，我轻点。","engineer":"那就麻烦你了。","notice":"辛苦了。","office":"明白。"}.get(person.face,"我记下了。")
	panel._conversation(witness.speaker,witness.line,[["back",answer]])

func setup(panel, id: String) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1600,900)
	var prop: Dictionary = panel.s.harbor.trail.stories.props(panel.s).get(id,{})
	kind = prop.get("kind","letter")
	_film_wheel=id=="story_palm_wheel"
	if _film_wheel and not prop.done: _offset=1.14
	var choice:String=prop.get("confirm","")
	_quiet = panel.quiet_motion
	var body := str(panel.get_meta("field_line",""))
	accessibility_name = str(prop.get("label",""))
	# 只看已碰到的物件。承诺前的双选、现场手轮和铜铃仍由原交互独占。
	if id in Supper.ID:
		_supper=Supper.new(id,panel.s.harbor.trail.stories.read,choice,body)
		if _supper.ticket:
			body=_supper.copy(false)
			_subject=id
			_prepare_object()
	elif id in Fittings.ID:
		_fitting=Fittings.new(id,panel.s.harbor.trail.stories.read)
	elif choice=="" and not prop.is_empty() and kind in ["letter","radio","photo"]:
		_subject = id
		if id in Leaves.SIZE:
			_leaf=Leaves.new(id,panel.s.harbor.trail.stories.read)
			_extent=Leaves.SIZE[id]
		_prepare_object()
	var px := T.px(27)
	var step := T.px(39)
	var lines := Reading.rows(body,WIDTH,px)
	# 给末尾短句留足一行，避免最后一两个字单独挂在下一行。
	if lines.size()>1 and lines.back().length()<=4:
		var balanced := Reading.rows(body,WIDTH-4*px,px)
		if balanced.size()==lines.size(): lines=balanced
	var height := lines.size()*step
	if _supper and _supper.ticket: _back_body=_supper.copy(true)
	if _leaf: _back_body=_leaf.back_body
	if _back_body!="":
		var reverse:=Reading.rows(_back_body,WIDTH,px)
		_back_body="\n".join(reverse)
		height=maxi(height,reverse.size()*step)
	_depth = maxf(214. if choice!="" else 178.,height+64.)
	_middle = 848.-_depth*.5
	var close_up:=_view!=null or _supper!=null or _fitting!=null
	if close_up: _middle=minf(568. if _supper else 598.,(630. if choice!="" else 735.)-height*.5)
	var copy := T.label(self,"\n".join(lines),Rect2(658 if close_up else 434,_middle-height*.5,WIDTH,height),px)
	Reading.typeset(copy,px,step)
	copy.accessibility_name = body
	if id=="story_coat": _back_body="十一个落款。晒相台的钢印。"
	if _back_body!="":
		_face_text=copy
		_front_body=copy.text
	var back_title:="先放着" if choice!="" else "收起"
	var back_rect:=Rect2(1280,770 if close_up else _middle-36,204,72)
	if choice!="": back_rect=Rect2(1184,668,300,72)
	_back = T.button(self,panel.KeyMap.hint(KEY_E,back_title,panel.show_keys),back_rect,panel.command.emit.bind("back"))
	_back.set_meta("intent","back")
	_back.set_meta("entry",true)
	panel._choices.append(_back)
	panel.shortcuts[panel.KeyMap.key(KEY_E)] = "back"
	if _view:
		_flip = T.button(self,"翻面" if _reverse else "转一转",Rect2(111,770,184,72),_flip_over)
		panel._choices.append(_flip)
		_zoom = T.button(self,"凑近看",Rect2(338,770,210,72),_magnify)
		panel._choices.append(_zoom)
		get_window().focus_exited.connect(_cancel_drag)
	if choice!="":
		var intent:="field_choice/"+id
		var action:=T.button(self,choice,Rect2(1184,754,300,72),panel.command.emit.bind(intent))
		action.set_meta("intent",intent)
		panel._choices.append(action)
		# 刚才即使把焦点移到拉铃，重新打开也先让玩家收手。
		_back.grab_focus()
	# 未交票时只看铜铃。另一头已经退过票，铜铃同样不响。
	var still_bell:bool=id=="story_supper_bell" and not panel.s.harbor.trail.stories.read.has("supper_bell")
	if panel.quiet_motion or choice!="" or still_bell:
		phase = 1.
		set_process(false)
	if _view: _pose(_angles)

func _prepare_object() -> void:
	match _subject:
		"story_coat": _extent = Vector2(432,288)
		"story_meal_basket": _extent = Vector2(446,253)
		"story_ice","story_desk": _extent = Vector2(247,306)
		"story_pier_tape": _extent = Vector2(432,225)
	_view = SubViewport.new()
	_view.size = Vector2i(STAGE.size)
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.gui_disable_input = true
	add_child(_view)
	var camera := Camera3D.new()
	camera.position.z = 12.
	camera.fov = rad_to_deg(2.*atan(STAGE.size.y/2400.))
	_view.add_child(camera)
	_object = Node3D.new()
	_view.add_child(_object)
	_front = _face(false)
	if _subject in ["story_coat","story_meal_basket"] or (_leaf and _leaf.back_body!=""):
		_reverse = _face(true)
	if _subject in ["story_coat","story_ice","story_desk","story_pier_tape"]:
		var depth:=.02 if kind=="photo" else .48
		var edge:=MeshInstance3D.new()
		var block:=BoxMesh.new()
		block.size=Vector3(_extent.x*.01,_extent.y*.01,depth)
		var side:=StandardMaterial3D.new()
		side.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		side.albedo_color=Color("98816a")
		if kind=="radio":
			side.albedo_texture=PHONE
			side.albedo_color=Color("948982")
			side.uv1_scale=Vector3(.019,.735,1)
			side.uv1_offset=Vector3(.327,.075,0)
		block.material=side
		edge.mesh=block
		edge.position.z=-depth*.5 if kind!="photo" else 0.
		_object.add_child(edge)
	var display:=TextureRect.new()
	display.position=STAGE.position
	display.size=STAGE.size
	display.mouse_filter=MOUSE_FILTER_IGNORE
	display.texture=_view.get_texture()
	add_child(display)

func _face(back: bool) -> Sprite3D:
	# 字、指印和红线随纸转，静置时不再重画两张纸面。
	var ink:=SubViewport.new()
	ink.size=Vector2i(PAGE*2.)
	ink.transparent_bg=true
	ink.disable_3d=true
	ink.gui_disable_input=true
	ink.render_target_update_mode=SubViewport.UPDATE_ONCE
	_view.add_child(ink)
	var page:=Node2D.new()
	page.scale=Vector2.ONE*2.
	page.draw.connect(_paint.bind(page,back))
	ink.add_child(page)
	var surface:=Sprite3D.new()
	surface.texture=ink.get_texture()
	surface.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	surface.pixel_size=.005
	surface.rotation.y=PI if back else 0.
	surface.position.z=-.013 if back else .013
	_object.add_child(surface)
	return surface

func _paint(page: Node2D, back: bool) -> void:
	var frame:=Rect2((PAGE-_extent)*.5,_extent)
	if _leaf:
		_leaf.paint(page,frame,back)
		return
	match _subject:
		"story_coat":
			if back: Paper.print_back(page,frame)
			else: page.draw_texture_rect(YARD,frame,false)
		"story_meal_basket": Supper.paint_ticket(page,frame,back)
		"story_ice","story_desk": page.draw_texture_rect_region(PHONE,frame,Rect2(332,53,646,812))
		"story_pier_tape": page.draw_texture_rect_region(Icons.ECHO,frame,Rect2(275,182,1124,552))
		_:
			if kind=="radio":
				page.draw_texture_rect(Icons.ANTIQUES.scrap_radio,Rect2(34,-23,412,412),false)
			else:
				var src:Rect2=Icons.SUNDRIES[ART[kind]]
				page.draw_texture_rect_region(Icons.COUNTER,frame,src)

func _pose(angles: Vector2) -> void:
	_angles=angles
	var lift:=pow(1.-phase,3.)
	_object.rotation=Vector3(angles.y-.12*lift,angles.x,-.05-.085*lift if kind!="radio" else 0.)
	_object.position.y=-.34*lift
	var lift_scale:=1.-.11*absf(sin(angles.x)) if _near and _reverse else 1.
	_object.scale=Vector3.ONE*(1.31 if _near else 1.)*lift_scale
	_front.visible=cos(angles.x)>=0.
	var light:=Color("888986").lerp(Color.WHITE,absf(cos(angles.x)*cos(angles.y))*(1.-.45*lift))
	_front.modulate=light
	if _reverse:
		_reverse.visible=not _front.visible
		if _face_text:
			_face_text.text=_front_body if _front.visible else _back_body
			_face_text.accessibility_name=_face_text.text
		_reverse.modulate=light
	_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func _settle(target: Vector2) -> void:
	if _turn: _turn.kill()
	if _quiet:
		_pose(target)
	else:
		_turn=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_turn.tween_method(_pose,_angles,target,.27)

func _flip_over() -> void:
	if _drag or (_turn and _turn.is_running()): return
	if _reverse:
		_settle(Vector2(_angles.x+(PI if _front.visible else -PI),0.))
	else:
		var yaw:=.57 if absf(_angles.x)<.1 else (-.57 if _angles.x>0 else 0.)
		_settle(Vector2(yaw,-yaw*.3))

func _magnify() -> void:
	if _drag: return
	_near=not _near
	_zoom.text="放远些" if _near else "凑近看"
	_pose(_angles)

func _cancel_drag() -> void:
	if not _drag: return
	_drag=false
	_pose(_origin)

func _handle_object(event: InputEventMouse) -> bool:
	var at:=get_global_transform().affine_inverse()*event.position
	if _drag:
		var move:=at-_anchor
		if event is InputEventMouseMotion:
			var yaw:=_origin.x+move.x*(PI/208. if _reverse else .005)
			yaw=clampf(yaw,_origin.x-PI,_origin.x+PI) if _reverse else clampf(yaw,-.74,.74)
			_pose(Vector2(yaw,clampf(_origin.y+move.y*.004,-.41,.41)))
		elif event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			if not STAGE.has_point(at):
				_cancel_drag()
				return true
			_drag=false
			if move.length()<6.:
				_pose(_origin)
				_magnify()
			elif _reverse:
				_settle(Vector2(snappedf(_angles.x,PI),0.))
		return true
	if not event is InputEventMouseButton or not event.pressed: return false
	var bounds:=Rect2(STAGE.get_center()-_extent*.5,_extent).grow(16. if not _near else 65.)
	if not bounds.has_point(at): return false
	if event.button_index==MOUSE_BUTTON_LEFT:
		if _turn and _turn.is_running(): return true
		_anchor=at
		_origin=_angles
		_drag=true
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if _near!=(event.button_index==MOUSE_BUTTON_WHEEL_UP): _magnify()
	else: return false
	return true

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		_back.pressed.emit()
	elif _view and is_visible_in_tree() and event is InputEventMouse and _handle_object(event):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	phase = minf(1.,phase+delta/DURATION)
	if _view: _pose(_angles)
	if not _view or _supper: queue_redraw()
	if phase==1.: set_process(false)

func _draw() -> void:
	if _view or _supper or _fitting:
		var top:=minf(400.,_middle-_depth*.5)
		var ground:=Rect2(65,top,1470,863-top)
		T.shade(self,ground.grow_individual(358,157,321,205),Vector2(.5,.56),.97)
		if T.deep: T.carbon(self,ground,.95)
		else: T.shade(self,ground.grow_individual(150,0,180,186),Vector2(.55,.54),.87)
		if _supper: _supper.draw(self,phase)
		if _fitting: _fitting.draw(self,phase)
		return
	var area := Rect2(198,_middle-_depth*.5,1330,_depth)
	T.shade(self,area.grow_individual(335,136,325,175),Vector2(.5,.5),.93)
	if T.deep: T.carbon(self,area,.96)
	# 铃绳挂点固定，纸片略微翻起，阀轮沿轴转动。
	var center := Vector2(260,_middle-19)
	var lift := pow(1.-phase,3.)
	if kind=="wheel":
		draw_set_transform(center,_offset-(2.6 if _film_wheel else .52)*lift)
		_wheel()
		if _film_wheel:
			# 褪红的停片线随轮缘转到正上方。
			draw_line(Vector2(-2,-105),Vector2(1,-81),Color("8b3931"),8,true)
			draw_line(Vector2(-3,-103),Vector2(0,-88),Color("e39674"),2,true)
			draw_line(Vector2(2,-87),Vector2(3,-80),Color("dc7050"),2,true)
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
