extends SceneTree
## 实机运动复查。以 --fixed-fps 30 运行，-- --frames 输出连续画面。
## 只有镜头起点使用场景夹具，位移、互动、转场、收款、手部与光照均从游戏调用。
const Main=preload("res://main.gd")
const OUTPUT="res://../build/cinematic/"
const DT=1./30.
var game
var s
var folder:String
var frame:=0
var record:=false
var errors:=0

func _initialize():
	run.call_deferred()

func verify(condition:bool,issue:String):
	if not condition:
		push_error(issue)
		errors+=1

func roll(n:int,axis:=0):
	for i in n:
		game.step(DT,axis)
		await RenderingServer.frame_post_draw
		if record:
			verify(root.get_texture().get_image().save_jpg(folder.path_join("frames/%04d.jpg"%frame),.96)==OK,"frame")
		frame+=1

func snap(label:String):
	verify(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,label)
	print("Shot ",label," frame ",frame," ",game.world.player.position," ",s.harbor.area if s.away() else "shop")

func place(x:float,level:int):
	s.feet=Vector2(x,765-150*level)
	s.level=level
	game._sync(true)
	game.world.weather._update_air(5.)
	for j in 20: game.step(DT)

func run():
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	folder=ProjectSettings.globalize_path(OUTPUT).simplify_path()
	record="--frames" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(folder.path_join("frames"))
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	s=game.s
	var w=game.world
	w.markers=false
	game.opening.present(false,false,false,false)
	await roll(29)
	snap("title")
	game.opening.close()
	place(434,3)
	await roll(16)
	await roll(28,1)
	await roll(9)
	snap("morning")
	await roll(12,-1)
	await roll(10)
	place(1089,1)
	w.stairs(1)
	await roll(22)
	snap("riser")
	await roll(72)
	verify(s.level==2,"stair")
	place(524,1)
	game.interact("till")
	game.command("open")
	await roll(50)
	game.interact("till")
	await roll(60)
	snap("speaking")
	verify(w.closeup.visitor.visible,"missing visitor")
	game.panel.clear()
	s.day.shop="closed"
	s.trade.serving=false
	s.trade.queue.clear()
	s.day.hour=18
	s.day.day=16
	s.day.scarce=true
	verify(s.enter("street")=="","street")
	place(315,2)
	w.quiet=true
	await roll(14)
	for i in [20,58,35,50,44,38]:
		await roll(i,1)
		snap("quay-"+str(i))
	await roll(9)
	verify(s.feet.x>1400.,"upper promenade")
	s.finish(true)
	s.day.day=2
	s.day.scarce=false
	s.day.hour=18
	s.day.raid="fresh"
	verify(s.enter("street")=="","return")
	place(703,2)
	await roll(29,1)
	await roll(9)
	verify(w.nearby()=="to_subway","stairs to market")
	game.interact("to_subway")
	await roll(25)
	verify(s.harbor.area=="subway","entered")
	snap("market-entry")
	await roll(17,-1)
	await roll(6)
	game.interact("to_street")
	await roll(23)
	verify(s.harbor.area=="street","back to street")
	snap("market-exit")
	place(s.harbor.LANDING,2)
	game.interact("boat")
	await roll(25)
	verify(s.harbor.area=="pier","pier")
	w.quiet=false
	await roll(36,1)
	snap("pier-edge")
	await roll(17,1)
	await roll(15)
	snap("gangway")
	s.harbor._arrive(s,"depot")
	place(510,1)
	if s.run.patrols:
		var guard:Dictionary=s.run.patrols[0]
		guard.x=607.
		guard.floor=1
		guard.gone=false
		s.run.grace=0.
		game._sync(true)
		await roll(14)
		var event:=InputEventKey.new()
		event.keycode=KEY_K
		event.pressed=true
		root.push_input(event,true)
		event.pressed=false
		root.push_input(event,true)
		await roll(3)
		verify(s.run.flare>0,"flash")
		snap("discharge")
		await roll(26)
	s.finish(true)
	s.day.hour=22
	place(721,3)
	await roll(25)
	snap("night")
	game.queue_free()
	await process_frame
	await create_timer(.65).timeout
	print("Walkthrough ",frame," frames ",errors," errors")
	quit(1 if errors else 0)
