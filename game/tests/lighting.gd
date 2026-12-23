extends SceneTree
## Render the same camera at morning, closing and return without using a save.
const Main = preload("res://main.gd")
var game
var directory := "res://../build/light-study"
var errors := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _initialize() -> void:
	shoot.call_deferred()

func frame(file: String) -> void:
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(directory + "/" + file + ".png").simplify_path()
	if img.save_png(path) != OK: check(false,path)
	else: print("FRAME ",file)

func shoot() -> void:
	if OS.has_environment("FOG_LIGHT_SHOTS"): directory=OS.get_environment("FOG_LIGHT_SHOTS")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	game = Main.new()
	game.sandbox = true
	root.add_child(game)
	game.set_process(false)
	game.step(0)
	await frame("start")
	game.world.camera()
	game.step(0.8)
	await frame("overview")
	if not game.world.follow:
		game.world.camera()
		game.step(0.4)
	game.world.request("till")
	for i in 840:
		game.step(1.0/60)
		if game.panel.page=="open": break
	game.step(0.4)
	await frame("open")
	game.command("open")
	for i in 75: game.step(1.0/60)
	await frame("arrive")
	game.interact("till")
	game.step(0.4)
	await create_timer(0.54).timeout
	await frame("tao")
	var shop = game.world.closeup
	check(shop.held_kind=="water" and shop._seals==1,"首场对话要显示一瓶待售水")
	var bottle: Vector3=shop.item.position
	check(shop.camera.position.z < -5.8,"柜台双人推镜未完成")
	check(shop.view.msaa_3d==Viewport.MSAA_4X and shop.view.size.x>=1920,"柜台采样不足")
	var key: Vector2 = shop.projected(shop._point(shop.FIRST_KEY.x,shop.FIRST_KEY.y,shop.REGISTER_Z))
	check(shop.target(key)=="till","近景按键命中偏移")
	check(shop._local_point(key,shop.REGISTER_Z).distance_to(shop.FIRST_KEY)<.25,"推镜时拾取未对齐")
	game.command("more")
	for i in 39: game.step(1./60.)
	await frame("question")
	check(shop.held_kind=="water" and shop.item.position.is_equal_approx(bottle),"追问时瓶子移位")
	check(shop.visitor.last_phase=="idle","追问时不重复递券")
	game.world.auto_zoom=false
	game.step(.45)
	await frame("steady")
	check(is_zero_approx(shop.camera.position.z) and shop.held_kind=="water","关闭自动推镜")
	game.world.auto_zoom=true
	game.step(.45)
	game.command("goods")
	game.panel._choices[0].grab_focus()
	game.step(0.1)
	await frame("goods")
	var id: String = game.s.inv.owned().filter(func(i):return i.kind=="water")[0].id
	game.command("bid/"+id)
	game.command("reserve/"+id)
	game.command("sell/"+id)
	game.step(0.23)
	await frame("exchange")
	for i in 32: game.step(1./60)
	await frame("register")
	check(not shop.item.visible and game.s.day.cash==68 and not game.audio._last.has("register"),"成交即时入账且无收款特效")
	for i in 12:
		if game.s.day.shop!="open": break
		for j in 150: game.step(1.0/60)
		game.interact("till")
		game.command("dismiss")
	game.command("wait/18")
	for i in 222: game.step(1.0/60)
	await frame("dusk")
	game.s.market.flags["reunion"] = true
	game.s.market.flags["canteen"] = true
	game.step(0.1)
	await frame("reunion")
	game.command("confirm/22")
	for i in 122: game.step(1.0/60)
	await frame("return")
	game.queue_free()
	await create_timer(0.55).timeout
	quit(1 if errors else 0)
