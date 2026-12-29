extends SceneTree
## Exercise live controller transitions without opening the player's store.
const Main=preload("res://main.gd")
const Session=preload("res://core/session.gd")
var checks:=0
var errors:=0
var game
var capture:=false
var dest:="res://../build/v4-play/"

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool,desc: String) -> void:
	checks+=1
	if not condition:
		errors+=1
		push_error(desc)

func shot(id: String) -> void:
	if not capture: return
	await create_timer(.27).timeout
	await RenderingServer.frame_post_draw
	var file:=ProjectSettings.globalize_path(dest+id+".png").simplify_path()
	check(root.get_texture().get_image().save_png(file)==OK,file)

func _run() -> void:
	capture=OS.get_cmdline_user_args().has("--shots")
	if capture: DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest))
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	var s=game.s
	var h=game.halls
	for n in 60: game.step(1./60)
	check(game.world.lens.in_room,"room active")
	for hero in [h.actor,game.world.building.keeper]:
		var fabric:=0
		for piece in hero.hips.get_children():
			if piece is MeshInstance3D and piece.mesh.get_meta("dye","finish")=="finish":
				check(piece.material_override==hero.finish,"coat material "+piece.name)
				fabric+=1
		check(fabric>0 and hero.finish.get_shader_parameter("keeper_atlas")==preload("res://world/keeper_model.gd").PAINT,"every copy retains the coat UV atlas")
		check(hero.head.get_child(0).material_override==hero.complexion,"face atlas")
	await shot("bedroom")
	check(not s.lit(),"torch starts off")
	game.command("light")
	check(s.lit() and game.beam.field.visible,"physical light")
	var lamp: String=s.torch
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and copy.lit(),"save on")
	check(s.inv.move(lamp,"shelf")=="","stow light")
	s.changed()
	check(not s.lit() and s.switch_light()!="","no remote light")
	check(s.inv.move(lamp,"bag")=="" and not s.lit(),"stays off after returning")
	var echo: String=s.inv.add("echo","bag",65,"test")
	check(echo!="" and s.echo_left()==5,"echo unit")
	game.command("echo")
	var reel=game.panel.get_child(0)
	reel._scrub(1.63)
	check(game.panel.page=="echo" and reel.notch==2 and s.echo_left()==5,"scrub does not spend")
	await shot("reel")
	game.command("back")
	for n in 5: check(s.use_echo() and s.echo_left()==4-n,"charge decremented once")
	check(not s.use_echo(),"empty unit")
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and not copy.can_echo(),"empty on load")
	for id in ["pause","access","help","slots","build","gear"]:
		game.show_page(id)
		check(game.panel.get_child_count()>0,id+" drawn")
		if id in ["pause","build","gear"]: await shot(id)
	for page in ["counter","stock","offer","canteen","expand","margins","totals","gaps"]:
		game.command("market/"+page)
		check(game.panel.get_child_count()>0,page+" available")
		if page=="counter": await shot("counter")
	game.show_page("build")
	for room in ["garden","brew","mill"]:
		game.command("hall/"+room)
		check(h.visible and h.hall==room and not game.panel.visible,room+" walk in")
		var spot: Array=h.targets[1]
		h.click(Vector2(spot[0]+h.pan,460))
		for n in 390:
			game.step(1./60)
			if game.panel.visible: break
		check(game.panel.page=="industry" and game.panel.arg==spot[3].get_slice("/",1),room+" walk to machine")
		game.command("back")
		check(h.visible and not game.panel.visible,room+" return to floor")
		for n in 40: game.step(1./60)
		await shot(room)
		for n in 90: game.step(1./60,1)
		check(h.place>spot[0],room+" free walking")
	game.command("hall/exit")
	check(not h.visible and game.world.visible,"return to floor")
	game.command("confirm/18")
	game.command("depart")
	check(s.away(),"depart")
	for n in 45: game.step(1./60)
	await shot("unlit")
	for n in 60: game.step(1./60,1)
	for n in 26: game.step(1./60)
	await shot("parallax")
	game.command("light")
	for n in 10: game.step(1./60)
	check(s.lit() and game.world.building.keeper.emitter().visible,"torch toggles in rain")
	await shot("lit")
	s.finish(true)
	game._sync(true)
	game.command("settle")
	check(s.day.day==2 and s.echo_left()==5,"overnight recharge")
	s.day.day=30
	s.day.hour=22
	s.day.shop="missed"
	game.command("settle")
	check(s.day.day==31 and game.panel.page=="review","first month ends")
	await shot("month")
	game.command("back")
	check(not game.panel.visible and s.day.day==31,"can continue")
	game.queue_free()
	await process_frame
	print("Campaign checks: %d passed, %d failed" % [checks-errors,errors])
	quit(int(errors>0))
