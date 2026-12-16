extends SceneTree
## Actual counter camera, isolated sandbox. No saved progress is modified.
const Main=preload("res://main.gd")
var errors:=0
func _initialize() -> void: _run.call_deferred()

func check(ok:bool,what:String) -> void:
	if not ok:
		push_error(what)
		errors+=1

func _run() -> void:
	var game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	var s=game.s
	s.level=1
	s.feet=Vector2(524,615)
	game._sync(true)
	game.step(.4)
	game.interact("till")
	game.command("open")
	game.step(1.)
	var v=game.world.closeup
	var buyer:Dictionary=s.trade.current().duplicate(true)
	buyer.id="tao"
	s.trade.queue=[buyer]
	s.trade.arrived+=1
	s.trade.serving=true
	v.present_speaker(game.world)
	for j in 20: game.step(1./30.)
	var ship=v._steamer
	var out:=ProjectSettings.globalize_path("res://../build/portrait-study").simplify_path()
	var shots:=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	if shots: DirAccess.make_dir_recursive_absolute(out)
	for stage in ["before","first","mail","fair","full","reset"]:
		var c=s.coast
		match stage:
			"first": c.trips=1
			"mail":
				c.trips=3
				c.mode="mail"
				c.pennants=["LRT","RTL"]
				c.seals={"L":1}
			"fair": c.mode="fair"
			"full":
				c.trips=9
				c.pennants=c.TIDES.duplicate()
				c.seals={"L":1,"R":2,"T":5}
			"reset": c.trips=0
		var old=ship.mesh
		game.step(.016)
		check(ship.visible==(c.trips>0),stage+" visibility")
		if ship.visible:
			check(old!=ship.mesh and ship.mesh.get_aabb().has_volume(),stage+" new solid")
			check(ship.mesh.get_surface_count()==1,stage+" batches")
			var mesh=ship.mesh
			game.step(.016)
			check(mesh==ship.mesh,stage+" cached")
		if shots and stage!="reset":
			for j in 4: await process_frame
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png(out.path_join("ship-"+stage+".png"))==OK,stage+" image")
	game.queue_free()
	await process_frame
	print("Coastal steamer, ",errors," errors")
	quit(int(errors>0))
