extends SceneTree
## Godot --path game --audio-driver Dummy --script ../tools/keeper_turntable.gd
## FOG_TURNTABLE_OUT 指定输出目录。末尾加 -- --stills 可只拍五个角度。
## frames/turn-000.png 至 turn-179.png，1920×1080，30 fps，无重帧循环。
const Keeper=preload("res://world/keeper_3d.gd")
const FPS:=30
const FRAMES:=6*FPS
const SIZE:=Vector2i(960,1080)
const CELL:=SIZE/2
const GUTTER:=6
const ANGLES:=[-90,-45,0,45,90]
const CENTER:=Vector3(0.,1.58,0.)
const PIVOT:=Vector3(-3.,31.,0.)
const BACKDROP:=Color("bfccd2")
var actors:Array[Keeper]=[]
var views:Array[SubViewport]=[]
var out:=""

func _initialize() -> void:
	_record.call_deferred()

func _light(view:SubViewport,from:Vector3,energy:float,shadow:=false) -> void:
	var source:=DirectionalLight3D.new()
	view.add_child(source)
	source.position=CENTER+from
	source.look_at(CENTER)
	source.light_energy=energy
	if shadow:
		source.shadow_enabled=true
		source.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
		source.directional_shadow_max_distance=1.55
		source.shadow_bias=.08
		source.shadow_normal_bias=1.7
		source.shadow_blur=2.

func _setup(clay:bool) -> void:
	var view:=SubViewport.new()
	views.append(view)
	view.own_world_3d=true
	view.size=SIZE
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var camera:=Camera3D.new()
	view.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.35
	camera.position=CENTER+Vector3.BACK
	camera.near=.01
	camera.far=2.
	camera.current=true
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=BACKDROP
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.27
	camera.environment=env
	var actor:=Keeper.new()
	actors.append(actor)
	view.add_child(actor)
	actor.set_process(false)
	# 去除待机呼吸、侧倾和视线偏移，保留实机头脸、头发、衣领及原比例。
	for joint:Node3D in [actor.root,actor.hips,actor.spine,actor.head]:
		joint.rotation=Vector3.ZERO
	actor.wear_glasses(false)
	if clay:
		var material:=StandardMaterial3D.new()
		material.albedo_color=Color("9b9b9b")
		material.roughness=.84
		material.metallic_specular=.24
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		for part:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
			part.material_override=material
		_light(view,Vector3(.68,.88,.82),.58,true)
		_light(view,Vector3(-.95,.24,.46),.15)
		_light(view,Vector3(-.67,.49,-.65),.52)
	else:
		actor.lighting(Color(.76,.81,.87),Color(.65,.57,.46),.47)
		for mat in [actor.surface,actor.finish,actor.complexion]:
			mat.set_shader_parameter("window_light",Vector4(.29,.37,.42,-.79))
			mat.set_shader_parameter("floor_return",Vector4(.12,.14,.16,0.))
			mat.set_shader_parameter("relief",Vector3(.35,1.,0.))
			mat.set_shader_parameter("blink",0.)
			mat.set_shader_parameter("wet",0.)
			mat.set_shader_parameter("torch",0.)

func _capture(degrees:float,glasses:=false) -> Array[Image]:
	for i in actors.size():
		var actor:=actors[i]
		# 两个机位保持正交和水平。以头部中心旋转整个角色，颈肩不扭曲。
		actor.rotation.y=PI*.5+deg_to_rad(degrees)
		actor.position=Vector3.ZERO
		actor.position=CENTER-actor.head.to_global(PIVOT)
		actor.wear_glasses(glasses and i==1)
		views[i].render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var images:Array[Image]=[]
	for view in views:
		var image:=view.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		images.append(image)
	return images

func _save(frame:Image,path:String) -> bool:
	var error:=frame.save_png(out.path_join(path))
	if error!=OK: push_error("无法保存 %s · %s"%[path,error_string(error)])
	return error==OK

func _pair(images:Array[Image]) -> Image:
	var frame:=Image.create_empty(SIZE.x*2,SIZE.y,false,Image.FORMAT_RGB8)
	for i in 2: frame.blit_rect(images[i],Rect2i(Vector2i.ZERO,SIZE),Vector2i(i*SIZE.x,0))
	return frame

func _stills() -> bool:
	var sheet:=Image.create_empty((CELL.x+GUTTER)*ANGLES.size()-GUTTER,(CELL.y+GUTTER)*3-GUTTER,false,Image.FORMAT_RGB8)
	sheet.fill(Color("edf1f2"))
	for col in ANGLES.size():
		var angle:int=ANGLES[col]
		var pair:=await _capture(angle)
		if not _save(_pair(pair),"portrait-%+03d.png"%angle): return false
		var glasses:=await _capture(angle,true)
		pair.append(glasses[1])
		for row in 3:
			var photo:=pair[row]
			photo.resize(CELL.x,CELL.y,Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(photo,Rect2i(Vector2i.ZERO,CELL),Vector2i(col,row)*(CELL+Vector2i.ONE*GUTTER))
	return _save(sheet,"turntable.png")

func _record() -> void:
	out=OS.get_environment("FOG_TURNTABLE_OUT")
	if out=="": out=ProjectSettings.globalize_path("res://../build/keeper-turntable").simplify_path()
	var stills_only:bool="--stills" in OS.get_cmdline_user_args()
	var folder:=out if stills_only else out.path_join("frames")
	if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		push_error("转台拍摄需要图形渲染和可写目录")
		quit(1)
		return
	_setup(true)
	_setup(false)
	await process_frame
	await _capture(0.)
	if not await _stills():
		quit(1)
		return
	print("Keeper turntable · ",out,"/turntable.png")
	if not stills_only:
		for frame in FRAMES:
			var angle:=90.*sin(TAU*frame/FRAMES)
			var images:=await _capture(angle)
			if not _save(_pair(images),"frames/turn-%03d.png"%frame):
				quit(1)
				return
		print("Keeper turntable · ",FRAMES," frames @ ",FPS," fps")
	quit()
