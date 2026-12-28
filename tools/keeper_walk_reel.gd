extends SceneTree
## Godot --path game --audio-driver Dummy --script ../tools/keeper_walk_reel.gd
## FOG_KEEPER_OUT 指定目录。walk-000.png 至 walk-179.png 按 60 fps 合成。
const Keeper = preload("res://world/keeper_3d.gd")
const Gear = preload("res://world/opening_gear.gd")
const FPS := 60
const PERIOD := preload("res://world/locomotion.gd").PERIOD
const FRAMES := int(FPS*PERIOD)
const SIZE := Vector2i(864,1080)
const CELL := SIZE/3
const SCALE := 535.
const FLOOR_Y := 986.
var camera := Camera3D.new()
var actor := Keeper.new()
var view := SubViewport.new()
var model := SubViewport.new()
var stage := Node2D.new()
var beat := 0

func _initialize() -> void:
	_record.call_deferred()

func _setup() -> void:
	view.size=SIZE
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(view)
	model.own_world_3d=true
	model.size=SIZE
	model.msaa_3d=Viewport.MSAA_4X
	model.transparent_bg=true
	model.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.add_child(model)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=SIZE.y/SCALE
	camera.position=Vector3(0.,(FLOOR_Y-SIZE.y*.5)/SCALE,3.)
	model.add_child(camera)
	model.add_child(actor)
	actor.rucksack=Gear.pack(actor,true)
	actor.spine.add_child(actor.rucksack)
	actor.rucksack.position=Gear.BACK
	actor.set_stride(preload("res://world/locomotion.gd").CYCLE,108.)
	actor.lighting(Color(.96,.99,1.05),Color(.82,.67,.49),.59)
	for mat in [actor.surface,actor.finish,actor.complexion]:
		mat.set_shader_parameter("window_light",Vector4(.36,.48,.52,-.83))
		mat.set_shader_parameter("floor_return",Vector4(.17,.21,.24,0.))
		mat.set_shader_parameter("body_frame",Vector4(0.,0.,0.,1./1.7))
		mat.set_shader_parameter("relief",Vector3(.84,1.,0.))
		mat.set_shader_parameter("grounded",1.)
	view.add_child(stage)
	var wash:=GradientTexture2D.new()
	wash.width=SIZE.x
	wash.height=SIZE.y
	wash.gradient=Gradient.new()
	wash.gradient.colors=PackedColorArray([Color("e2e2d2"),Color("8fa6a7")])
	wash.fill=GradientTexture2D.FILL_RADIAL
	wash.fill_from=Vector2(.55,.4)
	wash.fill_to=Vector2(1.19,.95)
	var backdrop:=Sprite2D.new()
	backdrop.centered=false
	backdrop.texture=wash
	backdrop.z_index=-1
	stage.add_child(backdrop)
	stage.draw.connect(_draw_ground)
	var subject:=Sprite2D.new()
	subject.texture=model.get_texture()
	subject.centered=false
	view.add_child(subject)

func _shadow(x:float,width:float,height:float,opacity:float) -> void:
	stage.draw_set_transform(Vector2(x,FLOOR_Y),0.,Vector2(width,height))
	for n in range(1,14):
		stage.draw_circle(Vector2.ZERO,n/13.,Color(.05,.11,.14,opacity*.09))
	stage.draw_set_transform(Vector2.ZERO)

func _draw_ground() -> void:
	stage.draw_rect(Rect2(0,FLOOR_Y,SIZE.x,SIZE.y-FLOOR_Y),Color("9aafae"))
	stage.draw_line(Vector2(0,FLOOR_Y),Vector2(SIZE.x,FLOOR_Y),Color("607775"),2.)
	_shadow(SIZE.x*.5,354.,18.,.20)
	for boot in [actor.joints["Boot-1"],actor.joints.Boot1]:
		# 分开投影前掌与后跟，翻滚时阴影随离地高度变淡。
		for x in [-31.,5.]:
			var p:=camera.unproject_position(boot.to_global(Vector3(x,-20.,0.)))
			_shadow(p.x,81.,10.,.55*(1.-smoothstep(0.,34.,FLOOR_Y-p.y)))
	if beat:
		stage.draw_string(ThemeDB.fallback_font,Vector2(42,84),"%02d"%beat,HORIZONTAL_ALIGNMENT_LEFT,-1,48,Color("253f43"))
		stage.draw_rect(Rect2(Vector2.ZERO,Vector2(SIZE)),Color("dfe7de"),false,6.)

func _pose(frame:float) -> void:
	actor.perform("walk",fposmod(frame/FRAMES,1.),1,0.,false,false,frame/FPS)

func _capture() -> Image:
	stage.queue_redraw()
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image:=view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image

func _record() -> void:
	var out:=OS.get_environment("FOG_KEEPER_OUT")
	if out=="": out=ProjectSettings.globalize_path("res://../build/keeper-walk").simplify_path()
	if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		push_error("需要图形渲染和可写的拍摄目录")
		quit(1)
		return
	_setup()
	for frame in 2*FRAMES: _pose(frame)
	await process_frame
	for frame in 2*FRAMES:
		_pose(2*FRAMES+frame)
		var image:=await _capture()
		if image.save_png(out.path_join("walk-%03d.png"%frame))!=OK:
			push_error("无法写入第 %d 帧"%frame)
			quit(1)
			return
	# 每拍为 5.625 帧，另采精确拍点，不对视频帧号取整。
	var sheet:=Image.create_empty(CELL.x*4,CELL.y*4,false,Image.FORMAT_RGB8)
	var next:=4*FRAMES
	for i in 16:
		beat=i+1
		var sample:=4*FRAMES+i*FRAMES/16.
		while next<sample:
			_pose(next)
			next+=1
		_pose(sample)
		next=floori(sample)+1
		var image:=await _capture()
		image.resize(CELL.x,CELL.y,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image,Rect2i(Vector2i.ZERO,CELL),Vector2i(i%4,i>>2)*CELL)
	if sheet.save_png(out.path_join("beats.png"))!=OK:
		push_error("无法写入步态对照图")
		quit(1)
		return
	print("Keeper · %d frames @ %d fps + 16 beats · %s"%[2*FRAMES,FPS,out])
	quit()
