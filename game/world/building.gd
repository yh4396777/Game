extends Node2D
## 横剖面的通道在 z=0，脚点与存档、地标共用 1600×900 坐标。
## 楼梯在后排，扶手在演员和镜头之间，平地行走则从扶手前方经过。

const MID := Vector2(800,450)
const UNIT := 0.01
const FOCAL := 1040.0
const REAR := -96.0
const BACK := REAR-48
const TREADS := 13
const SHOE := Vector2(80,136)
const FRAME := Vector2i(160,194)
const HEIGHT := 150.0
const SHOP := Vector2(959,1089)
const FLAT := Vector2(896,1065)
const WALL := preload("res://art/facade.png")

var view := SubViewport.new()
var camera := Camera3D.new()
var player_body := Node3D.new()
var keeper = preload("res://world/keeper_3d.gd").new()
var _shadow := Sprite3D.new()
var _contact := Sprite3D.new()
var _reflected := false
var _foot := Vector2.ZERO
var _glint := 0.0
var _splash := 0.0
var _cast := 1.0
var _image := Sprite2D.new()
var _structure := MultiMeshInstance3D.new()
var _actors: Array = []
var _walls: Array[Sprite3D] = []
var _apartment := -1
var _parts: Array[Transform3D] = []
var _colors: Array[Color] = []
var _pixels := Vector2i.ZERO
var _actor_scale := 1

static func point(x: float,y: float,z: float) -> Vector3:
	return Vector3(x-MID.x,MID.y-y,z)*UNIT

func setup(map) -> void:
	view.size = Vector2i(1600,900)
	view.msaa_3d = Viewport.MSAA_4X
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	view.add_child(camera)
	camera.position.z = FOCAL*UNIT
	camera.current = true
	view.add_child(_structure)
	_image.texture = view.get_texture()
	add_child(_image)
	_actor(map.guest)
	for patrol in map.watchers: _actor(patrol)
	# 行动步相、脚步声和灯光仍共享一个控制器。主角只由当前世界的三维模型成像。
	var motion := Node2D.new()
	add_child(motion)
	motion.hide()
	motion.add_child(map.player)
	view.add_child(player_body)
	player_body.add_child(keeper)
	var pool: Texture2D = map._pool([Color("03060aef"),Color("03060ab5"),Color("03060a00")])
	for patch in [_shadow,_contact]:
		patch.texture = pool
		patch.pixel_size = UNIT/256.0
		patch.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		view.add_child(patch)

# 复用搁在脚点上的二维帧和接触阴影，视口只截取人物周围的一小块。
func _actor(actor: Node2D) -> Sprite3D:
	var frame := SubViewport.new()
	frame.size = FRAME
	frame.transparent_bg = true
	frame.disable_3d = true
	view.add_child(frame)
	frame.add_child(actor)
	var body := Sprite3D.new()
	body.texture = frame.get_texture()
	body.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	body.pixel_size = UNIT
	view.add_child(body)
	_actors.append([actor,frame,body])
	return body

func _resize() -> void:
	var window := get_window().size
	if window==_pixels: return
	_pixels = window
	var density := minf(window.x/1600.0,window.y/900.0)
	# 只渲染可见的 16:9 区域。角色原画每逻辑像素约四个采样点，
	# 视窗大小未改变时沿用纹理，拉近镜头不重新分配显存。
	view.size = Vector2i(16,9)*maxi(100,ceili(density*107.0))
	_actor_scale = clampi(ceili(density*3.1),2,4)
	for row in _actors:
		row[1].size = FRAME*_actor_scale
		row[2].pixel_size = UNIT/_actor_scale

func _project(stage: Node2D) -> void:
	_resize()
	var center := stage.to_local(MID)
	var shift := (center-MID)*Vector2(1,-1)
	var pan := shift*0.09
	var near := 0.1
	# 偏轴视锥裁切到屏幕，避免把整栋建筑放大再截取中间一块。
	camera.position = Vector3(pan.x,pan.y,FOCAL)*UNIT
	camera.set_frustum(900.0*near/(FOCAL*stage.scale.x),(shift-pan)*near/FOCAL,near,30.0)
	_image.position = center
	_image.scale = Vector2.ONE*900.0/(view.size.y*stage.scale.x)

func sync(map) -> void:
	var away: bool = map.s.away()
	var mode := 2 if not map.house.visible else int(away)
	if _apartment != mode:
		_apartment = mode
		_construct(FLAT if away else SHOP)
	if not map.stage.visible: return
	_project(map.stage)
	var chamber: bool = map.lens.in_room
	_structure.visible = not chamber
	for wall: Sprite3D in _walls: wall.visible = not chamber
	_keeper(map,chamber)
	for row in _actors:
		var actor: Node2D = row[0]
		var frame: SubViewport = row[1]
		var body: Sprite3D = row[2]
		body.visible = actor.visible and not chamber
		if not body.visible: continue
		frame.canvas_transform = Transform2D(0.0,SHOE-actor.position).scaled(Vector2.ONE*_actor_scale)
		body.position = point(actor.position.x,actor.position.y-SHOE.y+FRAME.y/2.0,-1.0)

func _keeper(m, chamber: bool) -> void:
	var actor = m.player
	var depth: float = m.stair_depth
	var z := REAR*depth
	var scale_factor := 1.55 if chamber else 1.0
	var factor := scale_factor*108.0*UNIT/1.7
	var feet: Vector2 = actor.position
	var lift := 0.8+depth*3.4
	player_body.position = point(feet.x,feet.y-lift,z)
	# 偏轴视锥中保持侧身轮廓。消去画面边缘的横向放大，脚点仍留在真实楼面上。
	var ray := camera.position-player_body.position
	var yaw := atan2(ray.x,ray.z)
	var facing := Basis(Vector3.UP,yaw)
	player_body.basis = facing.scaled_local(Vector3(cos(yaw),1,1)*factor)
	var sky: Vector4 = actor._coat.get_shader_parameter("sky")
	var light: Vector4 = actor._coat.get_shader_parameter("source")
	keeper.lighting(Color(sky.x,sky.y,sky.z),Color(light.x,light.y,light.z),light.w)
	var lean: float = m.reach
	if m.s.away():
		var run = m.s.run
		if run.slip>0: lean = 0.54*sin(PI*run.slip/run.SLIP)
		elif run.shaken>0: lean = 0.48*sin(PI*run.shaken/0.26)
		elif run.echo>0: lean = sin(PI*run.echo/run.FADE)
	keeper.perform(actor._phase,actor.stride,m.facing,lean,m.s.lit(),actor._rain)
	var spread: float = actor._cast if depth<0.1 else 0.0
	var softness := 1.0-0.42*depth
	_shadow.scale = Vector3((67.0+absf(spread))*softness,8.4,1.0)*scale_factor
	_contact.scale = Vector3(33*softness,4.5,1.0)*scale_factor
	_shadow.position = point(feet.x+spread*0.52,feet.y+0.2,z+0.4)
	_contact.position = point(feet.x,feet.y-0.1,z+0.8)
	_shadow.modulate.a = 0.61
	var wet: bool = actor._mirror and not chamber
	if wet or _reflected: queue_redraw()
	_reflected = wet
	_foot = feet
	_splash = actor._splash
	_glint = m.phase
	_cast = float(m.facing)

func _draw() -> void:
	if not _reflected: return
	# 同一视口里的真实步态按横向波纹分层反射，绝不为倒影重算模型与光源。
	var tex := view.get_texture()
	var px := 1.0/_image.scale.x
	var origin := (_foot-_image.position)*px+Vector2(view.size)*0.5
	for i in 24:
		var ripple := sin(i*2.36+_glint*8.5)*(0.45+0.055*i)
		var source := Rect2(origin.x-51*px,origin.y-5*(i+1)*px,102*px,5.0*px)
		var dest := Rect2(_foot.x-51+ripple,_foot.y+1+i*2,102,-2.0)
		draw_texture_rect_region(tex,dest,source,Color(0.71,0.8,0.88,0.53*(1-i/24.0)))
	if _splash>0:
		var t := 1.0-_splash/0.145
		for j in 12:
			var p := _foot+Vector2(_cast*(11-14*t)+(j-6)*3.6*t,-4*t*(1.0-t)*(3+j%6))
			draw_line(p,p+Vector2(0.22,-1.1),Color("adcede",0.64*(1.0-t)),0.72,true)

func _beam(x: float,y: float,z: float,w: float,h: float,d: float,color: Color,angle := 0.0) -> void:
	var basis := Basis(Vector3.BACK,angle).scaled_local(Vector3(w,h,d)*UNIT)
	_parts.append(Transform3D(basis,point(x,y,z)))
	_colors.append(color)

func _construct(stairs: Vector2) -> void:
	for wall in _walls: wall.queue_free()
	_walls.clear()
	_parts.clear()
	_colors.clear()
	if _apartment==2:
		_structure.multimesh = null
		return
	var left := stairs.x-13
	var right := stairs.y+23
	if not _apartment:
		# 顶层原画残留的旧扶手。两块不同高度的灰泥绕开窗框和行李。
		_panel(Rect2(987,243,94,72),Rect2(939,124,70,106),Color("eff0f0"))
		_panel(Rect2(1081,279,38,36),Rect2(939,177,54,53),Color("e4e6e5"))
	for level in 4:
		var y := 765.0-level*HEIGHT
		# 梯井留出贯通的净空，前通道的两端与梯口有实际的进深。
		_floor(218,left,y)
		_floor(right,1312,y)
		_trim(left,y,right-left,9,Color("0b0e11"))
		_trim(left,y,right-left,1,Color("393b3c"))
		if level==0: _floor(left,right,y)
		if level<3: _flight(stairs,y)
	# 入口钢框和门槛。门框距镜头轴较远，保持窄侧边以露出玻璃门。
	for x in [275,334]:
		_beam(x,556,-5,3,114,8,Color("171d20"))
		_beam(x+1,556,-1,1,111,1,Color("42494b"))
	_beam(304,499,-5,62,3,8,Color("14181a"))
	_beam(304,615,-9,62,3,16,Color("48494a"))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	var box := BoxMesh.new()
	box.material = material
	box.size = Vector3.ONE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = box
	batch.instance_count = _parts.size()
	for i in _parts.size():
		batch.set_instance_transform(i,_parts[i])
		batch.set_instance_color(i,_colors[i])
	_structure.multimesh = batch
	_parts.clear()
	_colors.clear()

func _floor(left: float,right: float,y: float) -> void:
	var middle := (left+right)*0.5
	_beam(middle,y+4,-17,right-left,8,31,Color("0e1114"))
	_beam(middle,y+0.8,-1,right-left,1.6,2,Color("343638"))
	_beam(middle,y+7,-2,right-left,2,3,Color("070a0e"))

# 以背墙深度反投影墙面和收边，正对镜头时与原画相接。
func _panel(rect: Rect2,source: Rect2,tint: Color) -> void:
	var panel := Sprite3D.new()
	panel.texture = WALL
	panel.region_enabled = true
	panel.region_rect = source
	panel.modulate = tint
	var k := 1.0-BACK/FOCAL
	var at := MID+(rect.get_center()-MID)*k
	panel.pixel_size = UNIT
	panel.scale = Vector3(k*rect.size.x/source.size.x,k*rect.size.y/source.size.y,1)
	panel.position = point(at.x,at.y,BACK)
	view.add_child(panel)
	_walls.append(panel)

func _trim(x: float,y: float,w: float,h: float,color: Color) -> void:
	var z := BACK+8
	var k := 1.0-z/FOCAL
	var at := MID+(Vector2(x+w/2,y+h/2)-MID)*k
	_beam(at.x,at.y,z,w*k,h*k,3,color)

func _flight(stairs: Vector2,y: float) -> void:
	var run := stairs.y-stairs.x
	var start := y-HEIGHT
	var pitch := -atan2(HEIGHT,run)
	var length := Vector2(run,HEIGHT).length()
	var center := stairs.x+run*0.5
	var left := stairs.x-13
	var right := stairs.y+28
	var plaster := Rect2(939,20,62,212) if y==615 else Rect2(910,251,80,213)
	_panel(Rect2(left,start,right-left,HEIGHT),plaster,Color("8396ac") if _apartment else Color("b3b5b6"))
	for x in [left,right-5]:
		_trim(x,start,5,HEIGHT,Color("161c20"))
		_trim(x+4,start,1,HEIGHT,Color("303637"))
		for offset in [12,121]:
			_trim(x-1,start+offset,8,3,Color("0f1213"))
	var steel := Color("101418")
	var edge := Color("4c5152") if not _apartment else Color("414c55")
	_beam(center,start+HEIGHT*0.5+9,REAR, length,11,54,steel,pitch)
	_beam(center,start+HEIGHT*0.5+6,REAR+28,length,3,3,Color("282c30"),pitch)
	for i in TREADS:
		var t := (i+0.5)/TREADS
		var x := stairs.x+run*t
		var h := start+HEIGHT*t
		_beam(x,h+3,REAR,run/TREADS+1,6,56,Color("171b1e"))
		_beam(x,h+0.7,REAR,run/TREADS+2,1.4,58,edge)
	# 进出平台与楼梯共面，扶手立柱在演员前方。
	for side in [0,1]:
		_beam(stairs[side],start+HEIGHT*side+4,-61,26,8,120,steel)
	for i in 9:
		var t := i/8.0
		var x := stairs.x+t*run
		var h := start+t*HEIGHT
		_beam(x,h-20,REAR+31,2.0 if i%4 else 3.6,46,3,steel)
		_beam(x+1,h-20,REAR+33,0.9,45,1,Color("353b40"))
	_beam(center,start+HEIGHT*0.5-43,REAR+31,length+5,4,5,steel,pitch)
	_beam(center,start+HEIGHT*0.5-45,REAR+31,length+5,1,6,edge,pitch)
