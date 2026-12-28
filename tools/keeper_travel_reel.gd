extends SceneTree
## --path game --audio-driver Dummy --resolution 1280x720 --script ../tools/keeper_travel_reel.gd
## FOG_KEEPER_OUT 指向拍摄目录。追加 -- --samples 只出五组动作的连续帧对照。
## ffmpeg -framerate 60 -i travel-%04d.jpg -c:v libx264 -crf 15 -pix_fmt yuv420p -movflags +faststart travel.mp4
const Main = preload("res://main.gd")
const Motion = preload("res://world/locomotion.gd")
const DT := 1./60.
const CELL := Vector2i(280,358)
const ACTIONS := ["walk","run","sprint","up","down"]
var game
var world
var out: String
var frames := 0
var samples_only := false
var sheets := {}
var counts := {}
var failed := false

func _initialize() -> void:
	_record.call_deferred()

func _check(ok:bool,why:String) -> void:
	if ok: return
	failed=true
	push_error(why)

func _setup() -> void:
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.set_process_unhandled_input(false)
	game.command("new")
	world=game.world
	world.building.opening.stop()
	game.overlay.hide()
	world.markers=false
	world.follow=true
	world.zoom=1.3
	world.facing=1
	var s=game.s
	s.flow.stage="trading"
	s.inv.opening_kit=false
	s.day.hour=13
	s.level=2
	s.feet=Vector2(560,465)
	game._sync(true)
	for i in 70: _step(0,Motion.WALK)
	for action in ACTIONS:
		sheets[action]=Image.create_empty(CELL.x*4,CELL.y*2,false,Image.FORMAT_RGB8)
		counts[action]=0

func _step(axis:int,mode:int) -> void:
	game.step(DT,axis,mode)

func _capture(action:="",sample:=-1) -> void:
	var strip:=sample>=0 and sample<8
	if not samples_only or strip:
		await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		if image.get_size()!=Vector2i(1280,720):
			_check(false,"请用 1280×720 拍摄")
			return
		if not samples_only:
			_check(image.save_jpg(out.path_join("travel-%04d.jpg"%frames),.98)==OK,"无法写入第 %d 帧"%frames)
		if strip:
			image.convert(Image.FORMAT_RGB8)
			var b=world.building
			var pos:Vector2=b.camera.unproject_position(b.player_body.global_position)/Vector2(b.view.size)
			var start:=Vector2i(pos*Vector2(image.get_size()))-Vector2i(CELL.x>>1,CELL.y-37)
			_check(Rect2i(Vector2i.ZERO,image.get_size()).encloses(Rect2i(start,CELL)),"角色移出镜头 "+action)
			sheets[action].blit_rect(image,Rect2i(start,CELL),Vector2i(sample%4,sample>>2)*CELL)
			counts[action]+=1
	frames+=1

func _level(axis:int,mode:int,duration:int,action:="") -> void:
	var start:float=world.player.position.x
	# 取工作灯前的一段，避免楼梯在跑步的对照图里盖住鞋帮。
	var sample_from:int=[30,8,64][mode]
	if action!="": print(action," start @ ",frames)
	for i in duration:
		if failed: return
		_step(axis,mode)
		var sample:=-1
		if action!="" and i>=sample_from and (i-sample_from)%3==0: sample=(i-sample_from)/3
		await _capture(action,sample)
	var expected:=Motion.speed(mode,false)*axis*duration*DT
	_check(absf(world.player.position.x-start-expected)<.1,action+" 实际位移与速度不符")

func _flight(direction:int) -> void:
	var action:="up" if direction>0 else "down"
	var origin:int=game.s.level
	var sample_from:=24 if direction>0 else 92
	world.stairs(direction)
	var steps:=0
	for i in 420:
		if failed: return
		_step(0,Motion.RUN)
		var sample:=-1
		if world.player._phase==action:
			if steps==0: print(action," start @ ",frames)
			if steps>=sample_from and (steps-sample_from)%3==0: sample=(steps-sample_from)/3
			steps+=1
		await _capture(action,sample)
		if game.s.level!=origin and not world.stair: break
	_check(steps>0 and game.s.level==origin+direction and not world.stair,action+" 没有完成梯段")

func _record() -> void:
	out=OS.get_environment("FOG_KEEPER_OUT")
	if out=="": out=ProjectSettings.globalize_path("res://../build/keeper-travel").simplify_path()
	if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		push_error("需要图形渲染和可写的拍摄目录")
		quit(1)
		return
	samples_only=OS.get_cmdline_user_args().has("--samples")
	_setup()
	for i in 5: await process_frame
	_check(not game.opening.visible and world.stage.is_visible_in_tree(),"没有进入实景")
	# 从二楼向右走，转跑后停步，反向加速。请求走到梯口，完整走到一楼后再回二楼。
	await _level(0,Motion.WALK,14)
	await _level(1,Motion.WALK,204,"walk")
	await _level(1,Motion.RUN,84,"run")
	await _level(0,Motion.RUN,26)
	await _level(-1,Motion.SPRINT,116,"sprint")
	await _level(0,Motion.SPRINT,26)
	await _flight(-1)
	await _level(0,Motion.WALK,32)
	await _flight(1)
	await _level(-1,Motion.WALK,62)
	await _level(0,Motion.WALK,36)
	for action in ACTIONS:
		_check(counts[action]==8 and sheets[action].save_png(out.path_join(action+".png"))==OK,action+" 缺少连续帧")
	game.queue_free()
	await process_frame
	print("Travel · ",frames," simulation frames @ 60 fps · ",counts," · ",out)
	quit(int(failed))
