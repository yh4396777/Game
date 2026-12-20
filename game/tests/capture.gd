extends SceneTree
## Capture pages in an isolated, seed-fixed game. No access to the user's save.
const Main = preload("res://main.gd")
const Icons = preload("res://ui/icons.gd")
const T = preload("res://ui/theme.gd")
var game
var directory := "res://../build/harbor-new"

func _initialize() -> void:
	shoot.call_deferred()

func frame(file: String) -> void:
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(directory + "/" + file + ".png").simplify_path()
	if img.save_png(path) != OK:
		push_error(path)
	else: print("FRAME ",file)

func shoot() -> void:
	if OS.get_cmdline_user_args().has("--cinema"):
		directory = "res://../build/v4-shots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	game = Main.new()
	game.sandbox = true
	root.add_child(game)
	game.set_process(false)
	game.step(0)
	if OS.get_cmdline_user_args().has("--packonly"):
		game.command("confirm/18")
		game.command("depart")
		game.world.request("tools")
		for i in 560: game.step(1.0/60)
		await frame("pack-"+str(root.size.x))
		game.queue_free()
		await create_timer(0.5).timeout
		quit()
		return
	if OS.get_cmdline_user_args().has("--timing"):
		await timing()
		return
	if OS.get_cmdline_user_args().has("--stairs"):
		await stairs()
		return
	if OS.get_cmdline_user_args().has("--reel"):
		await reel()
		return
	if OS.get_cmdline_user_args().has("--small"):
		await small()
		return
	if OS.get_cmdline_user_args().has("--cinema"):
		game.step(0.55)
		await frame("home")
		if game.world.follow: game.command("camera")
		for i in 60: game.step(1.0/60)
	await frame("shop")
	game.world.request("till")
	for i in 840:
		game.step(1.0/60)
		if game.panel.page=="open": break
	game.step(0.4)
	await frame("open")
	game.command("open")
	for i in 24: game.step(1.0/60)
	await frame("entry")
	for i in 51: game.step(1.0/60)
	await frame("arrival")
	game.interact("till")
	game.step(0.1)
	for i in 45: game.step(1./60)
	await create_timer(1.0).timeout
	await frame("tao")
	if OS.get_cmdline_user_args().has("--cinema"):
		game.panel.advance_line()
		await frame("responses")
		game.panel.large_type=true
		game.panel.deep_ink=true
		game.panel.instant=true
		game.panel.speaker=true
		game.command("more")
		await frame("large")
		game.panel.advance_line()
		game.panel.advance_line()
		await frame("large_choices")
		game.panel.large_type=false
		game.panel.deep_ink=false
		game.panel.speaker=false
		game.command("dialog")
	game.command("goods")
	game.panel._choices[0].grab_focus()
	game.step(0.1)
	await frame("goods")
	var id: String = water()
	game.command("bid/"+id)
	game.step(0.06)
	await frame("receipt")
	if OS.get_cmdline_user_args().has("--cinema"):
		game.command("breakdown")
		await frame("cost")
		game.command("breakdown")
	game.command("reserve/"+id)
	await frame("reserve")
	game.command("sell/"+id)
	game.step(0.23)
	await frame("exchange")
	if OS.get_cmdline_user_args().has("--cinema"):
		# Separate counter fixture. No payment is rolled back to get this frame.
		game.panel.clear()
		game.s=game.Session.new()
		game.s.start(2)
		game.world.s=game.s
		game.hud.s=game.s
		game.panel.s=game.s
		game.s.level=1
		game.s.feet=Vector2(game.world.places.till[0],615)
		game.s.inv.remove(water())
		game._sync(true)
		game.world.at_desk=true
		game.command("open")
		game.s.trade.start_service()
		game.show_page("bid",water())
		for i in 105: game.step(1./60)
		await frame("last_water")
		game.queue_free()
		await create_timer(0.35).timeout
		quit()
		return
	for i in 51: game.step(1.0/60)
	await frame("leave")
	for i in 94: game.step(1.0/60)
	await frame("next")
	while game.s.day.shop=="open":
		game.interact("till")
		game.command("dismiss")
	game.command("wait/18")
	game.world.request("door")
	for i in 120: game.step(1.0/60)
	game.command("depart")
	for i in 45: game.step(1.0/60)
	await frame("night")
	game.world.request("locker")
	for i in 520: game.step(1.0/60)
	await frame("locker")
	game.panel.clear()
	game.world.request("tools")
	for i in 720: game.step(1.0/60)
	await frame("bag")
	game.panel.clear()
	game.s.finish(true)
	game._sync(true)
	game.step(0.4)
	game.command("settle")
	for i in 42: game.step(1.0/60)
	game.show_page("build")
	await frame("workshop")
	game.command("place/waterworks")
	game.layout.cycle(-1)
	for i in 33: game.step(1.0/60)
	await frame("obstruction")
	game.layout.flip()
	await frame("placement")
	game.layout.cancel()
	game.panel.clear()
	game.show_page("help")
	await frame("keys")
	game.panel.clear()
	game.world.hide()
	game.hud.hide()
	var canvas := Node2D.new()
	game.overlay.add_child(canvas)
	canvas.draw.connect(_gallery.bind(canvas))
	await frame("icons")
	game.queue_free()
	await create_timer(0.55).timeout
	quit()

func water() -> String:
	for obj in game.s.inv.list_at("kitchen"):
		if obj.kind=="water": return obj.id
	return ""

func small() -> void:
	game.world.markers = false
	game.world.camera()
	game.world.camera(0.3)
	game.step(0.5)
	await frame("small-home")
	game.command("action")
	for i in 840: game.step(1.0/60)
	await frame("small-counter")
	game.command("open")
	for i in 88: game.step(1.0/60)
	game.interact("till")
	await create_timer(0.45).timeout
	await frame("small-talk")
	game.command("bid/"+water())
	game.step(0.1)
	await frame("small-sale")
	game.world.camera(-0.5)
	game.step(0.1)
	await frame("small-wide")
	game.queue_free()
	await create_timer(0.5).timeout
	quit()

func measure(label: String, seconds: float, until_page := "") -> void:
	var timings: Array[float] = []
	var start := Time.get_ticks_usec()
	var before := start
	var over_50 := 0
	var switches := 0
	var closeup: bool = game.world.closeup.visible
	var change := -100
	var switch_max := 0.0
	while (before-start) < seconds*1000000:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now-before)*0.001
		timings.append(ms)
		if ms>50: over_50+=1
		game.step(minf(ms/1000.0,0.1))
		if game.world.closeup.visible!=closeup:
			closeup=not closeup
			change=timings.size()
			switches+=1
		if timings.size()-change<=15:
			switch_max=maxf(switch_max,ms)
		before=now
		if until_page!="" and game.panel.page==until_page: break
	timings.sort()
	if timings.is_empty(): return
	print("TIMING %s | n=%d mean=%.1f fps p50=%.1f p95=%.1f max=%.1f ms >50ms=%d cuts=%d cutMax=%.1f" %
		[label, timings.size(),timings.size()*1000000.0/(before-start), timings[timings.size()/2],
		timings[floori(timings.size()*0.95)],timings.back(),over_50,switches,switch_max])

func timing() -> void:
	# Uses actual time between desktop frames. Do not combine with --fixed-fps.
	await measure("warmup",0.9)
	game.command("action")
	await measure("walk/stairs/desk",15.0,"open")
	assert(game.panel.page=="open")
	game.command("open")
	await measure("entry",1.45)
	game.interact("till")
	await measure("dialog",0.95)
	game.command("goods")
	game.panel._choices[0].grab_focus()
	await measure("goods",0.65)
	game.command("bid/"+water())
	game.command("reserve/"+water())
	game.command("sell/"+water())
	await measure("exchange",2.75)
	while game.s.day.shop=="open":
		game.interact("till")
		game.command("dismiss")
	game.command("wait/18")
	game.world.request("door")
	await measure("leave",4.0,"night")
	game.command("depart")
	await measure("raid",1.5)
	game.queue_free()
	await create_timer(0.5).timeout
	quit()

func play_for(seconds: float) -> void:
	for i in roundi(seconds*24):
		game.step(1.0/24)
		await process_frame

func arrive(page: String) -> void:
	for i in 24 * 20:
		if game.panel.page==page: return
		game.step(1.0/24)
		await process_frame
	push_error("No arrival at "+page)
	quit(1)

func stairs() -> void:
	# Construction demo uses a test bag stocked from the tool chest.
	for kind in ["wood","wood","metal","screw","screw"]:
		game.s.inv.add(kind,"bag",35,"测试")
	game.world.camera()
	await play_for(0.55)
	game.world.request("build")
	await arrive("build")
	await play_for(1)
	game.command("project/waterworks")
	await play_for(0.7)
	game.command("place/waterworks")
	await play_for(0.85)
	game.layout.cycle(-1)
	await play_for(0.95)
	game.layout.flip()
	await play_for(0.75)
	game.layout.cycle(-1)
	await play_for(0.85)
	game.layout.commit()
	await play_for(0.6)
	game.world.request("book")
	await arrive("journal")
	await play_for(0.8)
	game.command("back")
	await play_for(0.8)
	print("REEL END  frame ",Engine.get_frames_drawn(),"  equipment ",game.s.installs)
	game.queue_free()
	await create_timer(0.5).timeout
	quit()

func reel() -> void:
	# Record the actual game at a fixed rate, without accessing either save slot.
	await play_for(0.65)
	game.command("action")
	await arrive("open")
	await play_for(0.32)
	game.panel._choices.back().grab_focus()
	await play_for(0.45)
	game.panel._choices.back().pressed.emit()
	await play_for(1.55)
	game.interact("till")
	await play_for(1.15)
	game.panel.advance_line()
	await play_for(1.6)
	game.command("goods")
	game.panel._choices[0].grab_focus()
	await play_for(0.75)
	game.panel._choices[2].grab_focus()
	await play_for(0.7)
	game.panel._choices[0].grab_focus()
	await play_for(0.75)
	game.panel._choices[0].pressed.emit()
	game.panel._choices.back().grab_focus()
	await play_for(1.45)
	game.panel._choices.back().pressed.emit()
	game.panel._choices.back().grab_focus()
	await play_for(1.15)
	game.panel._choices.back().pressed.emit()
	await play_for(3.3)
	print("REEL END  frame ",Engine.get_frames_drawn(),"  cash ",game.s.day.cash)
	game.queue_free()
	await create_timer(0.5).timeout
	quit()

func _gallery(canvas: Node2D) -> void:
	canvas.draw_rect(Rect2(0,0,1600,900),T.INK)
	var list := ["meal","water","raw","screw","wood","metal","cloth","cup","clue"]
	for n in list.size():
		var x := (n%5)*280+114
		var y := 88+floori(n/5.0)*300
		Icons.draw_item(canvas,list[n],Rect2(x+27,y,190,190))
		T.text(canvas,game.s.inv.info(list[n]).name,x,y+241,25,T.PAPER,244,HORIZONTAL_ALIGNMENT_CENTER)
	T.stamp(canvas,"beacon",Vector2(1353,486),T.GOLD,82)
	T.text(canvas,"雾港杂货铺",1235,629,25,T.GOLD,244,HORIZONTAL_ALIGNMENT_CENTER)
	canvas.draw_line(Vector2(120,704),Vector2(1480,704),T.RULE,2)
	var symbols := ["sun","moon","clock","bag","coin","heart","pressure"]
	for i in symbols.size(): T.stamp(canvas,symbols[i],Vector2(206+i*198,794),T.MINT,30)
