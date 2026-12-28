extends SceneTree
## FOG_NIGHT_OUT 指定输出目录。用隔离的 APPDATA 运行。
## --path game --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --script ../tools/night_camera_reel.gd
## 追加 -- --samples 仅拍对照帧。--headless 仅复走并导出轨迹。
## ffmpeg -framerate 30 -i frames/night-%04d.jpg -c:v libx264 -crf 15 -pix_fmt yuv420p -movflags +faststart night.mp4
const Game=preload("res://main.gd")
const Motion=preload("res://world/locomotion.gd")
const DT:=1./60.
const CELL:=Vector2i(480,270)
const SIZE:=Vector2i(1280,720)
var g
var s
var m
var trail
var out:String
var samples:bool
var render:bool
var trace:FileAccess
var tick:=0
var frame:=0
var count:=0
var page:Image
var pending:=""
var failed:=false

func _initialize() -> void:
	_run.call_deferred()

func _check(ok:bool,why:String) -> void:
	if ok or failed: return
	failed=true
	push_error("%s @ %d %s/%s %s %s"%[why,tick,s.harbor.area,trail.at,s.feet,m.nearby()])

func _key(code:Key) -> void:
	if failed: return
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		g._input(event)

func _shot(label:String) -> void:
	if failed: return
	_check(pending=="","有未采集的帧")
	pending=label

func _step(axis:=0,mode:=Motion.RUN) -> void:
	if failed: return
	g.step(DT,axis,mode)
	tick+=1
	if tick%2: return
	var feet:Vector2=m.player.position
	var anchor:Vector2=m.stage.to_local(m.CENTER)
	var point:Vector2=m.stage.to_global(feet)
	var label:=pending
	pending=""
	trace.store_csv_line(PackedStringArray([frame,tick,s.harbor.area,trail.at,s.level,m.stair,
		feet.x,feet.y,anchor.x,anchor.y,m.stage.scale.x,point.x,point.y,m._fade,label]))
	if label!="":
		print(frame," ",label," ",s.harbor.area," ",trail.at," ",feet," scale ",m.stage.scale.x)
	_check(not g.opening.visible and not g.panel.visible and m.stage.is_visible_in_tree(),"实景被遮住")
	_check(m.follow and m.auto_zoom,"跟拍或自动取景未开启")
	if render and (not samples or label!=""):
		await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		_check(image.get_size()==SIZE,"请用 1280×720 截取")
		if not samples:
			_check(image.save_jpg(out.path_join("frames/night-%04d.jpg"%frame),.98)==OK,"无法写入连续帧")
		if label!="":
			_check(image.save_png(out.path_join(label+".png"))==OK,"写入对照帧失败")
			image.convert(Image.FORMAT_RGB8)
			image.resize(CELL.x,CELL.y,Image.INTERPOLATE_LANCZOS)
			page.blit_rect(image,Rect2i(Vector2i.ZERO,CELL),Vector2i(count%3,count/3)*CELL)
	if label!="": count+=1
	frame+=1

func _hold(ticks:int,axis:=0,mode:=Motion.RUN) -> void:
	for i in ticks:
		if failed: return
		await _step(axis,mode)

func _move(x:float) -> void:
	var axis:=signi(roundi(x-s.feet.x))
	for i in 300:
		if failed or absf(s.feet.x-x)<Motion.RUN_SPEED*DT*.5+.08: return
		await _step(axis)
	_check(false,"没有走到 "+str(x))

func _door(id:String,area:String,room:String) -> void:
	if failed: return
	_check(m.places.has(id),"缺少入口 "+id)
	if failed: return
	await _move(m.places[id][0])
	await _hold(12)
	_check(m.nearby()==id,"没有对准入口 "+id)
	_key(KEY_E)
	_check(s.harbor.area==area and trail.at==room,"未穿过 "+id)

func _route() -> void:
	# 只在出发前初始化店铺。之后沿街实走，E 进出建筑，W 走完晾衣巷楼梯。
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.set_process_unhandled_input(false)
	g.command("new")
	m=g.world
	s=g.s
	trail=s.harbor.trail
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	_check(s.enter("trail")=="" and trail.at=="shop","从铺门出发失败")
	g._sync(true)
	for i in 4: await process_frame
	await _hold(24)
	await _hold(70,1,Motion.WALK)
	_shot("01-shop")
	await _move(979.)
	_shot("02-quay")
	for i in 160:
		if failed or trail.at=="laundry": break
		await _step(1)
	_check(trail.at=="laundry","未从铺门连续穿过街界")
	await _hold(19,1)
	_shot("03-cross")
	await _door("path_site","apartment","laundry")
	await _hold(28)
	_shot("04-apartment")
	await _move(869.)
	_shot("05-hall")
	await _hold(20)
	await _door("to_street","street","laundry")
	await _hold(35)
	_shot("06-laundry")
	await _hold(10)
	_key(KEY_W)
	var climbing:=false
	for i in 360:
		if failed or (s.level==2 and not m.stair): break
		if m.stair and m.vertical_progress>=.45 and not climbing:
			climbing=true
			_shot("07-stairs")
		await _step()
	_check(climbing and s.level==2 and not m.stair,"未沿实梯走上二层")
	await _hold(30)
	_shot("08-landing")
	await _door("trail_villa_entry","street","villa_entry")
	await _hold(42)
	_shot("09-villa")
	await _door("trail_villa_cellar","street","villa_cellar")
	await _hold(30)
	_shot("10-cellar")
	await _move(570.)
	_shot("11-cellar-turn")
	await _hold(29)
	await _move(966.)
	_shot("12-cellar-return")
	await _hold(48)
	_check(count==12 and s.away() and s.harbor.roaming,"夜探路线不完整")

func _run() -> void:
	seed(2)
	out=OS.get_environment("FOG_NIGHT_OUT")
	samples="--samples" in OS.get_cmdline_user_args()
	render=DisplayServer.get_name()!="headless"
	if out=="" or DirAccess.make_dir_recursive_absolute(out.path_join("frames"))!=OK:
		push_error("请将 FOG_NIGHT_OUT 指向可写目录")
		quit(1)
		return
	trace=FileAccess.open(out.path_join("trace.csv"),FileAccess.WRITE)
	if not trace:
		quit(1)
		return
	trace.store_line("frame,tick,area,segment,level,stairs,x,y,center_x,center_y,zoom,screen_x,screen_y,fade,sample")
	page=Image.create_empty(CELL.x*3,CELL.y*4,false,Image.FORMAT_RGB8)
	await _route()
	trace.close()
	if render and not failed: _check(page.save_png(out.path_join("night.png"))==OK,"无法写对照图")
	g.queue_free()
	await process_frame
	print("Night camera · ",frame," frames at 30 fps · ",count," samples · ",out)
	quit(int(failed))
