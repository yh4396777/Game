extends SceneTree
const Main = preload("res://main.gd")
var game
var directory := "res://../build/light-study"
var errors := 0

func _initialize() -> void:
	shoot.call_deferred()

func frame(file: String) -> void:
	for i in 5: await process_frame
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(directory + "/" + file + ".png").simplify_path()
	if root.get_texture().get_image().save_png(path)!=OK:
		errors+=1
		push_error(path)
	else: print("FRAME ",file)

func shoot() -> void:
	if not OS.get_environment("FOG_TRAIL_SHOTS").is_empty():
		directory=OS.get_environment("FOG_TRAIL_SHOTS")
	if DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	game = Main.new()
	game.sandbox = true
	root.add_child(game)
	game.set_process(false)
	game.s.day.wait_until(18)
	game.s.enter("street")
	game._sync(true)
	var w = game.world
	w.markers=false
	w.follow = false
	game.step(0.9)
	await frame("street")
	w.camera()
	for d in [1,2,3]:
		game.s.day.day=d
		game.s.feet = Vector2([335,520,925][d-1],615)
		if d==2: game.s.feet = Vector2(529,465)
		game.s.level=2 if d==2 else 1
		game._sync(true)
		game.step(0.94)
		await frame("walk%d" % d)
	game.s.feet = Vector2(1400,615)
	game._sync(true)
	game.step(0.91)
	await frame("depot")
	game.s.day.day=2
	game.s.level=1
	var origin := {}
	for x in [354,429]:
		game.s.feet=Vector2(x,615)
		game._sync(true)
		game.step(.88)
		await frame("pan%d"%x)
		var street = w.street
		var markers := {}
		for pair in [["port",w.weather,Vector2(514,441)],["vessel",street._ship,Vector2(0,-100)],
				["lamp",street._building,Vector2(593,350)],["sign",street._building,Vector2(429,504)],
				["step",street._pier,Vector2(421,575)],
				["chain",street._front,Vector2(442,624)]]:
			var p: Vector2 = pair[1].get_global_transform_with_canvas()*pair[2]
			markers[pair[0]]=snappedf(p.x,.1)
		print("PARALLAX ",x," ",markers)
		# 公寓瓷牌钉在墙上，第一段梯架接在同一立面。即使是恒定偏移也会错开门洞。
		var anchor:Vector2=street._building.get_global_transform_with_canvas()*Vector2(429,504)
		var base:Vector2=street._pier.get_global_transform_with_canvas()*Vector2(429,504)
		if anchor.distance_to(base)>.25:
			errors+=1
			push_error("公寓门牌与栈桥错位 "+str(anchor-base))
		if origin.is_empty():
			origin=markers
		else:
			# 港口、船、立面、近链分开移动。门灯、瓷牌与楼梯应同速。
			var previous := 0.0
			for id in ["port","vessel","lamp","chain"]:
				var shift: float = origin[id]-markers[id]
				if shift<=previous+.5:
					errors+=1
					push_error("街道视差顺序异常 "+id)
				previous=shift
			var wall:float=origin.lamp-markers.lamp
			for id in ["sign","step"]:
				var shift:float=origin[id]-markers[id]
				if absf(shift-wall)>.25:
					errors+=1
					push_error("楼梯与门灯相对滑移 "+id+" "+str(shift-wall))
	for d in [1,16]:
		game.s.day.day=d
		game.s.run.remaining=480 if d==1 else 64
		game.s.feet=Vector2(535,615)
		game.s.harbor.shortcuts.apartment=(d==16)
		game._sync(true)
		game.step(.9)
		await frame("quay%d"%d)
	game.queue_free()
	await create_timer(0.55).timeout
	quit(1 if errors else 0)
