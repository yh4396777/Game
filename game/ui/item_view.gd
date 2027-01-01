extends SubViewportContainer
## A separate, read-only view of a single unit. The workbench owns the parts,
## tuning and repair camera. Inspection must never move them or run a test.
const Device=preload("res://shop/device.gd")
const Cabinet=preload("res://world/bench_models.gd")
const Goods=preload("res://world/item_models.gd")
const T=preload("res://ui/theme.gd")
const COLLECTION:={
	"tide_chronometer":preload("res://world/tide_chronometer.gd"),
	"pilot_lantern":preload("res://world/pilot_lantern.gd"),
	"harbor_compass":preload("res://world/harbor_compass.gd")
}
var elapsed:=0.
const REST:=Vector2(-.32,.21)
var scene:=SubViewport.new()
var camera:=Camera3D.new()
var pivot:=Node3D.new()
var model:Node3D
var parts:Dictionary={}
var notes:Dictionary={}
var selected:=""
var angle:=REST
var zoom:=1.
var keyboard:=false
var dragging:=false
var _home:=REST
var _down:=Vector2.ZERO
var _initial:=Vector2.ZERO
var _moved:=false
var _meshes:Dictionary={}
var _triangles:Dictionary={}
var _rear:Array[String]=[]
var _highlight:=StandardMaterial3D.new()

static func supports(item:Dictionary) -> bool:
	return COLLECTION.has(item.kind) or Device.MODELS.has(item.kind) or Goods.supports(item)

func setup(item:Dictionary,area:Rect2,tuning:int) -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	position=area.position
	size=area.size
	scene.size=Vector2i(size)
	scene.own_world_3d=true
	scene.transparent_bg=true
	scene.msaa_3d=Viewport.MSAA_2X
	scene.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(scene)
	scene.add_child(camera)
	scene.add_child(pivot)
	camera.current=true
	camera.near=.035
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c7dde7")
	env.ambient_light_energy=.38
	camera.environment=env
	_light(Vector3(-3,4,3),"ffe0bc",1.04,true)
	_light(Vector3(3,2,-4),"b2ccd8",.73,false)
	_highlight.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight.albedo_color=Color(1.,.77,.37,.18)
	var snapshot:=item.duplicate(true)
	if Device.MODELS.has(snapshot.kind):
		_appliance(snapshot,tuning)
	else:
		var goods:Goods=COLLECTION.get(snapshot.kind,Goods).new()
		model=goods
		pivot.add_child(goods)
		goods.build(snapshot)
		parts=goods.parts
		notes=goods.notes
	var moving:=COLLECTION.has(snapshot.kind)
	if moving: model.animate(0.,T.reduced)
	set_process(moving and not T.reduced)
	# Fit the entire rotation, including asymmetric handles and protrusions.
	var bounds:=AABB()
	var groups:={}
	for name_key in parts: groups[parts[name_key]]=name_key
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh or not mesh.is_visible_in_tree(): continue
		var local:AABB=mesh.global_transform*mesh.get_aabb()
		bounds=local if not bounds.has_volume() else bounds.merge(local)
		var owner_node:Node=mesh
		while owner_node!=model and not groups.has(owner_node): owner_node=owner_node.get_parent()
		_meshes[mesh]=groups.get(owner_node,"")
	model.position-=bounds.get_center()
	camera.position.z=maxf(.1,bounds.size.length()*.5)/(.95*sin(deg_to_rad(15.)))
	reset()

func _process(delta:float) -> void:
	if not is_visible_in_tree() or not model: return
	elapsed+=delta
	model.animate(elapsed,T.reduced)
	scene.render_target_update_mode=SubViewport.UPDATE_ONCE
	if T.reduced: set_process(false)

func _light(at:Vector3,tint:String,power:float,shadows:bool) -> void:
	var sun:=DirectionalLight3D.new()
	scene.add_child(sun)
	sun.position=at
	sun.look_at(Vector3.ZERO)
	sun.light_color=Color(tint)
	sun.light_energy=power
	sun.shadow_enabled=shadows
	sun.directional_shadow_max_distance=22.

func _appliance(item:Dictionary,tuning:int) -> void:
	var d:Dictionary=item.device if item.has("device") else Device.make(item)
	# A portable receiver opens the field tuner. Keep the dial in step with
	# that control, without retuning the separate workshop snapshot.
	if item.kind=="receiver": d.freq=tuning
	var cabinet:=Cabinet.new()
	model=cabinet
	pivot.add_child(cabinet)
	cabinet.build(d.model,d.parts,d.id)
	cabinet.set_turn(d.turn)
	cabinet.set_tuning((d.freq-880.)/200.)
	if d.model in ["record","box"]: _home.y=.52
	var labels:={
		"body":{"radio":"雾港 R 88","fan":"南风 02","box":"旧港八音","record":"海燕 HY 2"}[d.model],
		"knob":{"radio":"调台时看红针。","fan":"低档和高档。","record":"唱盘开关","box":"播放开关"}[d.model],
		"screw":"螺纹已松开" if d.turn>.01 else "逆时针拧松，才能揭开背盖。",
		"cover":"接线藏在盖子底下。","board":"拆这件前得先拔插头。","speaker":"背面印着「春城电声」。",
		"tone":"板上印着「回潮」。" if d.parts.get("tone",{}).get("variant","")=="original" else "板上印着「春城电声」。",
		"grill":"拆下网罩才够得着扇叶。","blade":"扇叶得跟着马达转。",
		"swing":"马达旁的黄铜齿轮。","plug":"四根铜针，红黑两色的线。"}
	for slot in cabinet.pieces:
		var node:Node3D=cabinet.pieces[slot]
		node.visible=slot=="body" or d.parts.has(slot)
		if not node.visible: continue
		# A closed case is opaque to keyboard navigation as well as the eye.
		if d.parts.has("cover") and slot not in ["body","knob","grill","blade","screw","cover"]: continue
		var title:=Device.label(d.model,slot)
		parts[title]=node
		notes[title]=labels[slot]
		if slot not in ["body","knob","grill","blade"]: _rear.append(title)
		if d.probed.has(slot): notes[title]+="　上次读数"+str(d.probed[slot])
	match d.model:
		"radio":
			parts["刻度盘"]=cabinet._needle.get_parent()
			notes["刻度盘"]="%.1f MHz"%(d.freq*.1)
		"box":
			parts["滚筒"]=cabinet._spin
			notes["滚筒"]="铜筒转动，凸钉依次拨响簧片。"
		"record":
			parts["唱臂"]=cabinet._arm
			notes["唱臂"]="唱针就在末端，别碰弯了。"
			parts["唱片"]=cabinet._spin
			notes["唱片"]="红纸签上印着《白帆》。"

func _pose() -> void:
	pivot.basis=Basis(Vector3.RIGHT,angle.y)*Basis(Vector3.UP,angle.x)
	camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(15.))/zoom))
	scene.render_target_update_mode=SubViewport.UPDATE_ONCE

func reset() -> void:
	dragging=false
	angle=_home
	zoom=1.
	select_part("")
	_pose()

func pick(point:Vector2) -> String:
	# Intersect the real triangles, not their rectangular screen projections.
	# Unlabelled surfaces still occlude the fittings behind them.
	var origin:=camera.project_ray_origin(point)
	var direction:=camera.project_ray_normal(point)
	var nearest:=INF
	var result:=""
	var glass:=""
	var glass_distance:=INF
	for mesh:MeshInstance3D in _meshes:
		var inv:=mesh.global_transform.affine_inverse()
		var start:=inv*origin
		var ray:=inv.basis*direction
		if mesh.get_aabb().intersects_ray(start,ray)==null: continue
		if not _triangles.has(mesh.mesh):
			var tri:=TriangleMesh.new()
			if not tri.create_from_faces(mesh.mesh.get_faces()): continue
			_triangles[mesh.mesh]=tri
		var hit:Dictionary=_triangles[mesh.mesh].intersect_ray(start,ray)
		if hit.is_empty(): continue
		var distance:=origin.distance_squared_to(mesh.to_global(hit.position))
		if mesh.get_meta("inspect_glass",false):
			if distance<glass_distance:
				glass=_meshes[mesh]
				glass_distance=distance
			continue
		if distance<nearest:
			nearest=distance
			result=_meshes[mesh]
	return glass if nearest==INF else result

func select_part(title:String) -> void:
	if selected==title: return
	for mesh:MeshInstance3D in _meshes:
		if title!="" and _meshes[mesh]==title: mesh.material_overlay=_highlight
		elif mesh.material_overlay==_highlight: mesh.material_overlay=null
	selected=title
	scene.render_target_update_mode=SubViewport.UPDATE_ONCE

func _step(direction:int) -> void:
	if parts.is_empty(): return
	var names:=parts.keys()
	var index:=names.find(selected)
	if index<0: index=-1 if direction>0 else 0
	select_part(names[wrapi(index+direction,0,names.size())])
	angle=Vector2(PI,.07) if selected in _rear else _home
	if selected in ["拉环","开口","正极","蓝边","唱片","唱臂"]: angle.y=.97
	elif selected=="负极": angle.y=-.97
	zoom=1.
	_pose()

func key(event:InputEventKey) -> bool:
	if not event.pressed or event.ctrl_pressed or event.alt_pressed: return false
	match event.keycode:
		KEY_W: angle.y-=.14
		KEY_S: angle.y+=.14
		KEY_A: angle.x-=.17
		KEY_D: angle.x+=.17
		KEY_MINUS,KEY_KP_SUBTRACT: zoom=maxf(.72,zoom/1.13)
		KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: zoom=minf(2.2,zoom*1.13)
		KEY_TAB:
			if not event.echo: _step(-1 if event.shift_pressed else 1)
		KEY_HOME: reset()
		_: return false
	dragging=false
	keyboard=true
	_pose()
	return true

func pointer(event:InputEventMouse) -> bool:
	var outside:=not get_rect().has_point(event.position)
	if outside and not dragging: return false
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					zoom=clampf(zoom*(1.13 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.13),.72,2.2)
					_pose()
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_down=event.position
					_initial=angle
					dragging=true
					_moved=false
				elif dragging:
					dragging=false
					if not _moved and not outside and _down.distance_to(event.position)<7.:
						select_part(pick(event.position-position))
			_: return false
	elif event is InputEventMouseMotion and dragging:
		var travel:=event.position-_down
		if travel.length()>6.: _moved=true
		if _moved:
			angle=_initial+Vector2(travel.x,travel.y)*.009
			_pose()
	keyboard=false
	return true
