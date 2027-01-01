extends Control
## 双面实物。只有松手且翻稳才通知读到哪一面。未安放的拖动随失焦撤回。
signal settled(back:bool)
signal magnified(near:bool)
const T=preload("res://ui/theme.gd")
var back:=false
var near:=false
var held:=false
var tap_to_turn:=false
var angle:=0.
var pivot:=Vector2.ZERO
var dimensions:=Vector2.ZERO
var touch:=Vector2.ZERO
var distance:=0.
var _base:=0.
var _tilt:=0.
var _stilled:=false
var _view:SubViewport
var _mount:Node3D
var _faces:Array[Sprite3D]=[]
var _anim:Tween
var _shadow:TextureRect

func setup(at:Vector2,extent:Vector2,paint:Callable,still:bool,tilt:=-.05,initial_back:=false)->void:
	pivot=at
	dimensions=extent
	_tilt=tilt
	_stilled=still
	back=initial_back
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1600,900)
	var crop:=Vector2i(extent*1.33)+Vector2i(128,92)
	_view=SubViewport.new()
	_view.size=crop
	_view.own_world_3d=true
	_view.transparent_bg=true
	_view.gui_disable_input=true
	add_child(_view)
	var camera:=Camera3D.new()
	camera.position.z=16.
	camera.fov=rad_to_deg(2.*atan(float(crop.y)/3200.))
	_view.add_child(camera)
	_mount=Node3D.new()
	_view.add_child(_mount)
	for side in 2:
		var ink:=SubViewport.new()
		ink.size=Vector2i(extent*2.)
		ink.disable_3d=true
		ink.transparent_bg=true
		ink.gui_disable_input=true
		ink.render_target_update_mode=SubViewport.UPDATE_ONCE
		_view.add_child(ink)
		var face:=Node2D.new()
		face.scale=Vector2.ONE*2.
		ink.add_child(face)
		face.draw.connect(paint.bind(face,side==1))
		var page:=Sprite3D.new()
		page.texture=ink.get_texture()
		page.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
		page.pixel_size=.005
		page.rotation.y=PI*side
		page.position.z=.009 if side==0 else -.009
		_mount.add_child(page)
		_faces.append(page)
	for layer in 2:
		var picture:=TextureRect.new()
		picture.texture=_view.get_texture()
		picture.position=pivot-Vector2(crop)*.5
		picture.size=Vector2(crop)
		picture.mouse_filter=MOUSE_FILTER_IGNORE
		add_child(picture)
		if not layer:
			_shadow=picture
			picture.modulate=Color("020609ad")
	get_window().focus_exited.connect(cancel)
	_pose(PI if back else 0.)

func _pose(yaw:float,tip:=0.)->void:
	angle=yaw
	var turn:=absf(sin(yaw))
	_mount.rotation=Vector3(tip,yaw,_tilt+turn*.046)
	_mount.scale=Vector3.ONE*(1.23 if near else 1.)*(1.-.09*turn)
	_faces[0].visible=cos(yaw)>=0.
	_faces[1].visible=not _faces[0].visible
	for face in _faces: face.modulate=Color.WHITE.lerp(Color("66584c"),turn*.82)
	_shadow.position=pivot-_shadow.size*.5+Vector2(9+20*turn,14+32*turn)
	_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func _moving()->bool:
	return held or (_anim!=null and _anim.is_running())

func _finish(target:float)->void:
	_anim=null
	var changed:=back!=(cos(target)<0.)
	back=cos(target)<0.
	_pose(PI if back else 0.)
	if changed: settled.emit(back)

func _turn(target:float)->void:
	if _stilled or is_equal_approx(angle,target):
		_finish(target)
		return
	_anim=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_anim.tween_method(_pose,angle,target,.14+.18*minf(1.,absf(target-angle)/PI))
	_anim.tween_callback(_finish.bind(target))

func flip()->void:
	if not _moving(): _turn(angle+(-PI if back else PI))

func zoom()->void:
	if _moving(): return
	near=not near
	_pose(angle)
	magnified.emit(near)

func cancel()->void:
	if held:
		held=false
		_pose(_base)
	if _anim and _anim.is_running():
		_anim.kill()
		_pose(PI if back else 0.)

# 从当前 Sprite3D 取纸面两轴。背面绕 Y 翻转后，斜角与正面相反。
# 翻动时先收起译文。平放时整张纸到相机等距，投影为仿射变换。
func sheet_frame()->Transform2D:
	var face:=_faces[1 if back else 0]
	var pose:=_mount.transform*face.transform
	var k:=16./(16.-pose.origin.z)
	var x:=Vector2(pose.basis.x.x,-pose.basis.x.y)*k
	var y:=Vector2(-pose.basis.y.x,pose.basis.y.y)*k
	var center:=pivot
	return Transform2D(x,y,center-(x*dimensions.x+y*dimensions.y)*.5)

func _on_sheet(at:Vector2)->bool:
	return Rect2(Vector2.ZERO,dimensions).has_point(sheet_frame().affine_inverse()*at)

func _input(ev:InputEvent)->void:
	if not is_visible_in_tree() or not ev is InputEventMouse: return
	var at:Vector2=get_global_transform().affine_inverse()*ev.position
	if held:
		var delta:Vector2=at-touch
		distance=maxf(distance,delta.length())
		if ev is InputEventMouseMotion:
			_pose(_base+clampf(delta.x*PI/(dimensions.x*.47),-PI,PI),clampf(delta.y*.003,-.33,.33))
		elif ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed:
			if not get_viewport_rect().has_point(ev.position):
				cancel()
			else:
				held=false
				if distance<7. and tap_to_turn: _turn(_base+(PI if not back else -PI))
				elif distance<7.: _pose(_base)
				else: _turn(snappedf(angle,PI))
		elif ev.button_index==MOUSE_BUTTON_RIGHT:
			cancel()
	elif ev is InputEventMouseButton and ev.pressed and _on_sheet(at):
		if _moving(): return
		if ev.button_index==MOUSE_BUTTON_LEFT:
			touch=at
			_base=angle
			distance=0.
			held=true
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if near!=(ev.button_index==MOUSE_BUTTON_WHEEL_UP): zoom()
		else: return
	else: return
	get_viewport().set_input_as_handled()
