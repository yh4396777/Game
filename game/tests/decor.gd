extends SceneTree
## Use -- --shots with the graphics driver for the four floors and counter.
const Session = preload("res://core/session.gd")
const Items = preload("res://shop/decor.gd")
const Sites = preload("res://shop/placement.gd")
const OUT := "res://../build/decor/"
var game
var errors := 0

func _check(ok: bool, title: String) -> void:
	if not ok:
		errors+=1
		push_error(title)

func _initialize() -> void:
	_run.call_deferred()

func _shot(id: String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(OUT).simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	_check(root.get_texture().get_image().save_png(path.path_join(id+".png"))==OK,"capture "+id)

func _scene(id: String,x: int,level: int,follow:=true) -> void:
	game.s.feet=Vector2(x,765-150*level)
	game.s.level=level
	game.world.follow=follow
	game._sync(true)
	for i in 28: game.step(1./30)
	await _shot(id)

func _key(code: int) -> void:
	var ev:=InputEventKey.new()
	ev.pressed=true
	ev.keycode=code
	game._input(ev)

func _click(x: float,y: float) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=true
	ev.position=Vector2(x,y)
	game.layout.decor._gui_input(ev)

func _checks() -> void:
	var s:=Session.new()
	s.start(41)
	_check(Items.place(s,"arcade",371,1,1)=="" and s.day.cash==51,"first charge")
	var old:=s.dump()
	_check(Items.place(s,"arcade",372,1,-1)=="" and s.day.cash==51 and s.day.receipts.size()==1,"free move")
	_check(Items.place(s,"vinyl",390,1,-1)!="" and s.day.cash==51,"overlap")
	_check(Items.place(s,"poster",971,1,-1)!="" and s.day.cash==51,"stairs")
	_check(Items.stow(s,"arcade")=="" and Items.stow(s,"arcade")!="","stow once")
	var copy:=Session.new()
	_check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and copy.installs.decor.arcade.level==-1,"stored save")
	_check(Items.place(copy,"arcade",281,2,1)=="" and copy.day.cash==51,"reuse collection")
	_check(s.restore(old) and s.installs.decor.arcade.level==1,"display save")
	s.day.shop="open"
	_check(Items.stow(s,"arcade")!="" and Items.place(s,"arcade",281,2,-1)!="","service hold")
	s.day.shop="closed"
	s.day.cash=2
	_check(Items.place(s,"neon",390,1,1)!="" and s.installs.decor.size()==1,"affordability")
	_check(Items.place(s,"arcade",704,0,1)=="" and Sites.blocked(s,"store","east",1)!="","block machine")
	s.inv.built=true
	s.installs.store={"site":"stairs","facing":-1}
	_check(Items.place(s,"arcade",891,0,1)!="","block decor")
	_check(Items.ITEMS.size()==11,"catalog size")

func _run() -> void:
	_checks()
	game=preload("res://main.gd").new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.world.markers=false
	await _scene("workshop",655,2)
	game.command("build")
	await _shot("entry")
	game.command("place/decor")
	for i in 22: game.step(1./30)
	await _shot("catalog")
	var s=game.s
	var ui=game.layout.decor
	var entry:int=s.day.cash
	_key(KEY_ENTER)
	_key(KEY_D)
	_key(KEY_R)
	_key(KEY_ESCAPE)
	_check(not ui.edit and s.day.cash==entry,"cancel keyboard")
	_click(1102,175)
	_click(395,580)
	await _shot("preview")
	_click(1334,829)
	_check(s.installs.get("decor",{}).has("arcade") and s.day.cash==entry-9,"click purchase")
	_key(KEY_E)
	_key(KEY_F)
	_check(s.installs.decor.arcade.level==-1,"keyboard storage")
	_key(KEY_DOWN)
	_key(KEY_E)
	game._background(true)
	_check(game.paused and not game.layout.visible and s.day.cash==entry-9,"interrupt preview")
	game._background(false)
	game.command("back")
	s.day.cash=100
	s.day.receipts.clear()
	var plans := {"arcade":[275,2],"vinyl":[619,3],"poster":[486,3],"neon":[404,1],"clock":[469,1],"sofa":[404,1],"humidor":[702,0],"crt":[854,2],"monitor":[1199,1],"bike":[860,0],"pet":[1208,1]}
	for id in plans:
		_check(Items.place(s,id,plans[id][0],plans[id][1],1)=="",id+" footprint")
	_check(s.installs.decor.size()==11 and s.day.receipts.size()==10,"full set")
	await _scene("section",394,2,false)
	await _scene("bedroom",492,3)
	game.world.building.keeper.examining=true
	game.world.building.keeper.study_kind="clue"
	for i in 15: game.world.update_view(1./30,false)
	await _shot("inspect")
	game.world.building.keeper.examining=false
	game.world.stairs(-1)
	for i in 83:
		game.step(1./30)
		if i in [7,41,51,60,67,73]: await _shot("stairs"+str(i))
	await _scene("lounge",1132,1)
	game.s.trade.open(game.s.day)
	await _scene("counter",524,1)
	game.s.trade.start_service()
	await _scene("deal",524,1)
	for role in ["buyer","vendor","patrol"]:
		game.world.closeup.visitor.as_guest(role)
		game.world.closeup.visitor.perform("idle",0.,1,0.,false,false)
		await _shot(role)
	game.queue_free()
	await create_timer(.4).timeout
	print("Decor checks · ",errors," failures")
	quit(1 if errors else 0)
