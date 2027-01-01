extends Control
## 只呈现这次触碰的结果。线索、纸图与重访文字由现场交互一次决定。
const Ink = preload("res://ui/field_ink.gd")
const Gloss = preload("res://ui/print_gloss.gd")
const T = preload("res://ui/theme.gd")
const Reading = preload("res://ui/reading.gd")
const ObjectArt = preload("res://world/street_objects.gd")
const Paper = preload("res://ui/water_papers.gd")
const Supper = preload("res://ui/shore_supper.gd")
const Fittings = preload("res://ui/shore_fittings.gd")
const Leaves = preload("res://ui/shore_papers.gd")
const DURATION := .56
const WIDTH := 814
const YARD = preload("res://art/west_lane/yard_print.png")
const STAGE := Rect2(6,258,628,548)
const TABLE := Rect2(270,24,1060,736)
const EDGE := Rect2(76,68,1448,764)
const PAGE := Vector2(480,360)
var kind := ""
var phase := 0.
var _middle := 0.
var _depth := 0.
enum Grip { NONE, MOUSE, KEY, PAD }
var _grip:=Grip.NONE
var _pressed:=0
var _offered:=false
var _hint:Label
var _piece:=""
var _seen:=false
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
var _host
var _stage:=STAGE
var _stand:Node2D
var _flat:Node2D
var _ink:=Ink.new()
var _verso:=Ink.new()
var _gloss:=Gloss.new()
var _line:=-1
var _closed:=false
var _suspended:=false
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
	_host=panel
	_subject=id
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1600,900)
	var prop: Dictionary = panel.s.harbor.trail.stories.props(panel.s).get(id,{})
	kind = prop.get("kind","letter")
	var story:=id.trim_prefix("story_")
	_seen=panel.s.harbor.trail.stories.read.has(story)
	if story=="fleet": _seen=panel.s.harbor.tide(panel.s.day.day)=="low"
	var choice:String=prop.get("confirm","")
	_quiet = panel.quiet_motion
	var body := str(panel.get_meta("field_line",""))
	accessibility_name = str(prop.get("label",""))
	# 只看已碰到的物件。送船饭的票始终由这一头的绳结或扳杆收走。
	if id in Supper.ID:
		_supper=Supper.new(id,panel.s.harbor.trail.stories.read,choice,body)
		if _supper.ticket:
			_ink=Supper.stub(false)
			_verso=Supper.stub(true)
			_stage=TABLE
			body="吊篮里只有这一张。两头牵着同一根绳。"
			_prepare_object()
	elif id in Fittings.ID:
		_fitting=Fittings.new(id,panel.s.harbor.trail.stories.read)
	elif choice=="" and not prop.is_empty():
		if id in Leaves.SIZE:
			_leaf=Leaves.new(id,panel.s.harbor.trail.stories.read)
			_extent=Leaves.SIZE[id]
			_stage=TABLE
			_ink=_leaf.lettering(false)
			if _leaf.reversible: _verso=_leaf.lettering(true)
			if _seen: body=_observation(body)
		elif ObjectArt.PART.has(story):
			_piece=story
			_extent=ObjectArt.size(story,Vector2(433,316))
		if _leaf or id=="story_coat" or (_piece!="" and kind in ["letter","radio","photo"]): _prepare_object()
	if _supper and _supper.seen and id=="story_apron_lamp" and _supper.first:
		body="灯底下还压着一张伙房的条子。"
	if not _view and (_supper or _fitting or _piece!=""):
		_stand=Node2D.new()
		_stand.position=STAGE.get_center()
		add_child(_stand)
		_flat=Node2D.new()
		_flat.position=-STAGE.get_center()
		_flat.draw.connect(_draw_fixed)
		_stand.add_child(_flat)
	var apparatus:=id in ["story_supper_bell","story_wage_ticket"]
	if apparatus: _stand.position=Vector2(468 if _supper.bell() else 365,460)
	var px := T.px(T.READING)
	var step := T.px(36)
	var width:=742 if apparatus else WIDTH
	var lines := Reading.speech(body,px,width) if apparatus else Reading.rows(body,width,px)
	# 给末尾短句留足一行，避免最后一两个字单独挂在下一行。
	if not apparatus and lines.size()>1 and lines.back().length()<=4:
		var balanced := Reading.rows(body,WIDTH-4*px,px)
		if balanced.size()==lines.size(): lines=balanced
	var height := lines.size()*step
	if id=="story_coat": _back_body="十一个落款。晒相台的钢印。"
	if _back_body!="":
		var reverse:=Reading.rows(_back_body,WIDTH,px)
		_back_body="\n".join(reverse)
		height=maxi(height,reverse.size()*step)
	_depth = maxf(178.,height+64.)
	_middle = 848.-_depth*.5
	var close_up:=_view!=null or _supper!=null or _fitting!=null or _piece!=""
	if close_up: _middle=minf(568. if _supper else 598.,735.-height*.5)
	if apparatus: _middle=460.
	var area:=Rect2(766 if apparatus else (658 if close_up else 434),_middle-height*.5,width,height)
	if _stage==TABLE:
		area=Rect2(393,minf(769.,857.-height),WIDTH,height)
	var copy := T.label(self,"\n".join(lines),area,px)
	if _stage==TABLE: copy.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	Reading.typeset(copy,px,step)
	copy.accessibility_name = body
	if _back_body!="":
		_face_text=copy
		_front_body=copy.text
	add_child(_gloss)
	get_window().focus_exited.connect(suspend.bind(true))
	get_window().focus_entered.connect(suspend.bind(false))
	get_window().mouse_exited.connect(_leave)
	if _pending():
		_hint=T.label(self,"",Rect2(area.position.x,area.end.y+15,width,T.px(38)),T.px(T.BODY),T.GOLD)
		_hint.add_theme_font_override("font",T.story())
		accessibility_name=choice+"。"+body
		focus_mode=FOCUS_ALL
		_guide()
		grab_focus()
	# 未交票时只看铜铃。另一头已经退过票，铜铃同样不响。
	var still_bell:bool=id=="story_supper_bell" and not panel.s.harbor.trail.stories.read.has("supper_bell")
	if panel.quiet_motion or choice!="" or still_bell:
		phase = 1.
		set_process(false)
	_pose(_angles)
	_refresh_print()

# 纸上有的字留给玩家自己看。老雷只说纸面以外的发现，首次夹进地图的收据仍保留。
func _observation(body:String) -> String:
	var note:String={
		"story_punch":"一天班也没缺过，怎么没人来领工钱？",
		"story_receipt":"会计把警报器编进夜班，厂里每月就有钱修铃了。",
		"story_ticket":"车停了这么久，章上的印泥怎么还是湿的？",
		"story_lost":"又是这把伞。它倒认得回来的路。",
		"story_oar":"怪不得没人等到它下班。花卷签的是爪印。",
		"story_knot":"每隔十步一张布签，绣的都是这句话。",
		"story_kite_request":"纸都快描破了。",
		"story_splice":"两根线交叉的地方，正好有一圈茶渍。",
		"story_mast":"值班人拿指节给我敲了一遍。"
	}.get(_subject,"")
	return (body.get_slice("\n",0)+"\n" if body.begins_with("收下《") else "")+note

func _prepare_object() -> void:
	match _subject:
		"story_coat": _extent = Vector2(432,288)
		"story_meal_basket": _extent = Vector2(446,253)
	_view = SubViewport.new()
	_view.size = Vector2i(_stage.size)
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.gui_disable_input = true
	add_child(_view)
	var camera := Camera3D.new()
	camera.position.z = 12.
	camera.fov = rad_to_deg(2.*atan(_stage.size.y/2400.))
	_view.add_child(camera)
	_object = Node3D.new()
	_view.add_child(_object)
	_front = _face(false)
	if _subject in ["story_coat","story_meal_basket"] or (_leaf and _leaf.reversible):
		_reverse = _face(true)
	if _subject=="story_coat" or (_piece!="" and kind=="radio"):
		# 阴影只贴实物的剪影，听筒弯口、弯管和提手之间仍然透光。
		var layers:=1 if kind=="photo" else 8
		for i in layers:
			var edge:=_front.duplicate() as Sprite3D
			edge.position.z=-.01-i*.032
			edge.modulate=Color("98816a") if kind=="photo" else Color("675b52").darkened(.041*i)
			edge.render_priority=-1-i
			_object.add_child(edge)
	var display:=TextureRect.new()
	display.position=_stage.position
	display.size=_stage.size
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
		_leaf.paint(page,frame,back,_verso if back else _ink)
		return
	match _subject:
		"story_coat":
			if back: Paper.print_back(page,frame)
			else: page.draw_texture_rect(YARD,frame,false)
		"story_meal_basket": Supper.paint_ticket(page,frame,back,_verso if back else _ink)
		_:
			if _piece!="": ObjectArt.draw(page,_piece,frame,Color.WHITE,_seen)

func _pose(angles: Vector2) -> void:
	_angles=angles
	if _stand:
		_stand.rotation=angles.x*.16
		_stand.scale=Vector2.ONE*(1.22 if _near else 1.)
	if not _view: return
	var lift:=pow(1.-phase,3.)
	_object.rotation=Vector3(angles.y-.12*lift,angles.x,-.05-.085*lift if kind!="radio" else 0.)
	_object.position.y=-.34*lift
	var lift_scale:=1.-.11*absf(sin(angles.x)) if _near and _reverse else 1.
	var factor:=1.31 if _near else 1.
	if _stage==TABLE: factor=minf(1.97,601./_extent.y) if _near else 1.52
	_object.scale=Vector3.ONE*factor*lift_scale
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
	_clear_gloss()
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

func _refresh_print() -> void:
	if _fitting: _fitting.lettering(_ink,phase)
	if _supper and not _view: _supper.lettering(_ink,phase)
	if _piece=="lightbox":
		# 与街面灯箱铰链共用开合进度。盖板压住的交接条不参与命中。
		_ink.clear()
		var span:=ObjectArt.size(_piece,Vector2(453,369))
		var start:=STAGE.get_center()+Vector2(0,17)-span*.5
		var progress:=1.-pow(1.-phase,3.)
		if not _seen:
			_ink.at(start+span*Vector2(.183,.454),-.14)
			_ink.write(Vector2.ZERO,"DESK","门房",21,Color("342b22"))
		elif progress>.94:
			var h:=span.y*(1.-1.28*progress)
			_ink.at(start+Vector2(59,(span.y-h)*.061+h+36))
			_ink.write(Vector2.ZERO,"RELAY   /  LAMPS","继电器、灯具",19,Color("322720"))
			_ink.write(Vector2(0,21),"CABLE   /  WIRES","电缆、导线",19,Color("322720"))


func _pending()->bool:
	return _supper!=null and _supper.pending

# 发出命令的这一瞬间才有交票资格。上一次的热键、旧页面和重复松手都不能借用。
func accepts_choice(id:String)->bool:
	if not _offered or _closed or _suspended or _subject!=id or not _pending(): return false
	_offered=false
	return is_visible_in_tree() and _host.arg==id and _host.get_child(0)==self and _supper.travel==1.

func _guide(asked:=false,mouse:=false)->void:
	if not _hint: return
	var pull:="向下拉绳" if _supper.bell() else "向下扳闸"
	var done:="松手开饭" if _supper.bell() else "松手退票"
	var key:String=_host.KeyMap.label(KEY_E)
	var controls:="按住 "+key+" 拉到底再松手。中途松手或按 Esc 收手。"
	accessibility_description=done+"，按 Esc 收手。" if _supper.travel==1. else controls
	_hint.visible=asked or (_host.show_keys and (_grip!=Grip.NONE or mouse))
	if _hint.visible:
		if _supper.travel==1.: _hint.text=done
		elif asked: _hint.text="按住 "+key+"，到底后松手"
		elif _grip in [Grip.KEY,Grip.PAD]: _hint.text="到底后松手"
		else: _hint.text=pull

func _take(source:Grip,code:=0)->void:
	if _grip!=Grip.NONE or _drag or not _pending(): return
	_clear_gloss()
	_grip=source
	_pressed=code
	if source!=Grip.MOUSE: set_process(true)
	_guide()

func _slide(amount:float)->void:
	var next:=1. if amount>=.94 else clampf(amount,0.,1.)
	if _supper.travel==next: return
	_supper.travel=next
	_refresh_print()
	_flat.queue_redraw()
	_guide()

func _release(commit:=false)->void:
	if _grip==Grip.NONE: return
	_grip=Grip.NONE
	_pressed=0
	set_process(false)
	if commit and _supper.travel==1. and not _closed and not _suspended:
		_offered=true
		_host.command.emit("field_choice/"+_subject)
		_offered=false
		if not is_inside_tree(): return
	_slide(0.)
	_guide()

func _grasp(at:Vector2)->bool:
	return _pending() and _supper.catches(_local(at))

func _move_grip(event:InputEventMouse,at:Vector2)->void:
	if _grip!=Grip.MOUSE: return
	var stroke:=_supper.stroke(_local(at)-_anchor)
	if stroke<0. or not Rect2(Vector2.ZERO,size).has_point(at):
		_release()
	elif event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT: _slide(stroke)
		else: _release()
	elif event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		_release(stroke>=.94 and not event.is_canceled())

func _hold(event:InputEvent)->bool:
	if not _pending(): return false
	var pad:=event is InputEventJoypadButton
	var code:int=event.button_index if pad else event.keycode
	var source:=Grip.PAD if pad else Grip.KEY
	if _grip!=Grip.NONE:
		if not event.pressed and source==_grip and code==_pressed: _release(not event.is_canceled())
		elif event.pressed and (code==JOY_BUTTON_B if pad else code==KEY_ESCAPE): _release()
		return true
	if not event.pressed or event.is_echo(): return false
	if (code==JOY_BUTTON_A if pad else code in [_host.KeyMap.key(KEY_E),KEY_ENTER,KEY_KP_ENTER]):
		_take(source,code)
		return true
	if not pad and code==_host.KeyMap.key(KEY_F1):
		_guide(not _hint.visible)
		return true
	return false

func _clear_gloss() -> void:
	_gloss.clear()
	_line=-1

func _leave() -> void:
	_release()
	_guide()
	_clear_gloss()
	if _drag:
		_drag=false
		_pose(_origin)

func suspend(lost:bool) -> void:
	_suspended=lost
	if lost: _leave()

func _close() -> void:
	if _closed or _suspended: return
	_closed=true
	_leave()
	_host.command.emit("back")

func _page() -> Ink:
	return _verso if _reverse and _reverse.visible else _ink

func _surface() -> Sprite3D:
	return _reverse if _reverse and _reverse.visible else _front

func _local(point:Vector2) -> Vector2:
	if _stand: return _flat.transform.affine_inverse()*(_stand.transform.affine_inverse()*point)
	if not _view: return Vector2.INF
	# 与纸面实际的 Sprite3D 相交。背面也有自己的旋转，放大后不再另套矩形。
	var camera:=_view.get_camera_3d()
	var inv:=_surface().global_transform.affine_inverse()
	var ray:=inv.basis*camera.project_ray_normal(point-_stage.position)
	if absf(ray.z)<.001: return Vector2.INF
	var start:=inv*camera.project_ray_origin(point-_stage.position)
	var hit:=start-ray*start.z/ray.z
	return Vector2(hit.x,-hit.y)*100.+_extent*.5

func _point(local:Vector2) -> Vector2:
	if _stand: return _stand.transform*(_flat.transform*local)
	var p:=(local-_extent*.5)*.01
	return _stage.position+_view.get_camera_3d().unproject_position(_surface().to_global(Vector3(p.x,-p.y,0.)))

func _over(point:Vector2) -> bool:
	if _stand: return Rect2(58,212,570,573).has_point(_local(point))
	return _view and _stage.has_point(point) and Rect2(Vector2.ZERO,_extent).grow(7.).has_point(_local(point))

func handle_cursor(point:Vector2) -> int:
	if _drag or _grip==Grip.MOUSE: return Input.CURSOR_DRAG
	if _grasp(point): return Input.CURSOR_POINTING_HAND
	if _over(point): return -1 if _pending() else Input.CURSOR_MOVE
	if not EDGE.has_point(point): return Input.CURSOR_POINTING_HAND
	return -1

func _focus(index:int) -> void:
	_line=index
	if index<0: _gloss.clear()
	else:
		var page:=_page()
		var source:=_point(page.center(index))
		_gloss.show_line(page.lines[index].zh,source)
		# 留出下一行笔迹。先往这一行最近的纸边挂，空间不足再落在行下。
		if _supper and _stand:
			if _supper.bell(): _gloss.position.y=roundf(_point(Vector2(0,724)).y)
			elif _subject=="story_wage_ticket" and _supper.seen and index>0:
				_gloss.position.y=roundf(_point(Vector2(0,375)).y-_gloss.size.y)
		if _stage==TABLE:
			var right:=_point(Vector2(_extent.x,page.center(index).y)).x+24.
			var left:=_point(Vector2(0,page.center(index).y)).x-_gloss.size.x-24.
			var x:=left if source.x<_stage.get_center().x and left>38. and not _supper else right
			if x+_gloss.size.x<=1562.:
				_gloss.position=Vector2(x,source.y-.5*_gloss.size.y).round()

func _distance(near:bool) -> void:
	if _drag or _near==near: return
	_clear_gloss()
	_near=near
	_pose(_angles)

func _pointer(event:InputEventMouse) -> bool:
	var at:=get_global_transform().affine_inverse()*event.position
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		if _grip!=Grip.NONE: _release()
		else: _close()
		return true
	if _grip!=Grip.NONE:
		_move_grip(event,at)
		return true
	if _drag:
		var move:=at-_anchor
		if event is InputEventMouseMotion:
			var yaw:=_origin.x+move.x*(PI/208. if _reverse else .005)
			yaw=clampf(yaw,_origin.x-PI,_origin.x+PI) if _reverse else clampf(yaw,-.74,.74)
			_pose(Vector2(yaw,clampf(_origin.y+move.y*.004,-.41,.41)))
		elif event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			if not _stage.has_point(at):
				_leave()
				return true
			_drag=false
			if move.length()<6.: _pose(_origin)
			elif _reverse: _settle(Vector2(snappedf(_angles.x,PI),0.))
		return true
	if event is InputEventMouseMotion:
		if _pending(): _guide(false,_grasp(at))
		if (_turn and _turn.is_running()) or (not _stand and not _view): _clear_gloss()
		else: _focus(_page().hit(_local(at)))
		return false
	if not event.pressed: return false
	if event.button_index==MOUSE_BUTTON_LEFT and not EDGE.has_point(at) and not _over(at):
		_close()
		return true
	if _pending() and event.button_index==MOUSE_BUTTON_LEFT:
		if _grasp(at):
			_anchor=_local(at)
			_take(Grip.MOUSE)
		return true
	if not _over(at): return false
	if event.button_index==MOUSE_BUTTON_LEFT:
		if _turn and _turn.is_running(): return true
		_clear_gloss()
		_anchor=at
		_origin=_angles
		_drag=true
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_distance(event.button_index==MOUSE_BUTTON_WHEEL_UP)
	else: return false
	return true

func _key(key:int,shift:bool) -> bool:
	if key==KEY_ESCAPE:
		_close()
		return true
	if _drag: return true
	if key in [KEY_TAB,KEY_T]:
		if not (_turn and _turn.is_running()): _focus(_page().step(_line,-1 if shift else 1))
		return true
	if _pending() and key in [KEY_R,KEY_SPACE,KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]: return true
	if key in [_host.KeyMap.key(KEY_E),KEY_ENTER,KEY_KP_ENTER]:
		_close()
		return true
	if not _view and not _stand: return false
	match key:
		KEY_R,KEY_SPACE: _flip_over()
		KEY_Z: _distance(not _near)
		KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: _distance(true)
		KEY_MINUS,KEY_KP_SUBTRACT: _distance(false)
		KEY_HOME:
			_distance(false)
			_settle(Vector2.ZERO)
		KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT:
			if _reverse: _flip_over()
			else:
				var left:=key in [KEY_A,KEY_LEFT]
				_settle(Vector2(clampf(_angles.x+(-.27 if left else .27),-.74,.74),_angles.y))
		KEY_UP,KEY_W: _distance(true)
		KEY_DOWN,KEY_S: _distance(false)
		_: return false
	return true

func _input(event: InputEvent) -> void:
	if _closed or _suspended or not is_visible_in_tree(): return
	var viewport:=get_viewport()
	var handled:=false
	if event is InputEventMouse: handled=_pointer(event)
	elif (event is InputEventKey or event is InputEventJoypadButton) and _hold(event): handled=true
	elif event is InputEventKey and event.pressed and not event.echo:
		handled=_key(event.keycode,event.shift_pressed)
	elif event is InputEventJoypadButton and event.pressed:
		var mapped:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_SPACE,
			JOY_BUTTON_Y:KEY_TAB,JOY_BUTTON_LEFT_SHOULDER:KEY_MINUS,JOY_BUTTON_RIGHT_SHOULDER:KEY_PLUS,
			JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
			JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(event.button_index,0)
		if mapped: handled=_key(mapped,false)
	if handled: viewport.set_input_as_handled()

func _process(delta: float) -> void:
	if _grip in [Grip.KEY,Grip.PAD]:
		_slide(_supper.travel+delta/.68)
		if _supper.travel==1.: set_process(false)
		return
	phase = minf(1.,phase+delta/DURATION)
	if _view: _pose(_angles)
	_refresh_print()
	if _flat: _flat.queue_redraw()
	if not _view or _supper: queue_redraw()
	if phase==1.: set_process(false)

func _draw() -> void:
	if _view or _supper or _fitting or _piece!="":
		var top:=46. if _stage==TABLE else minf(247.,_middle-_depth*.5)
		var ground:=Rect2(65,top,1470,863-top)
		if _subject in ["story_supper_bell","story_wage_ticket"]: ground=Rect2(123,164,1426,624)
		T.shade(self,ground.grow_individual(358,157,321,205),Vector2(.5,.56),.97)
		if T.deep: T.carbon(self,ground,.95)
		else: T.shade(self,ground.grow_individual(150,0,180,186),Vector2(.55,.54),.87)
		if _supper and _view: _supper.draw(self,phase)
		return
	var area := Rect2(198,_middle-_depth*.5,1330,_depth)
	T.shade(self,area.grow_individual(335,136,325,175),Vector2(.5,.5),.93)
	if T.deep: T.carbon(self,area,.96)

func _draw_fixed() -> void:
	if _supper: _supper.draw(_flat,phase)
	if _fitting: _fitting.draw(_flat,phase)
	if _piece!="":
		var center:=STAGE.get_center()+Vector2(0,17)
		var span:=ObjectArt.size(_piece,Vector2(453,369))
		ObjectArt.draw(_flat,_piece,Rect2(center-span*.5,span),Color.WHITE,_seen,phase)
	if _piece!="lightbox": _ink.draw(_flat)
