extends SceneTree
## Run with the video driver, e.g. --resolution 1280x720 --audio-driver Dummy
## --path game --script res://tests/scene_review.gd. No save store is opened.
const Main = preload("res://main.gd")
const OUT := "res://../build/scene-review/"
var game
var s
var w
var frames := 0
var errors := 0
var _sheet: Image

func _initialize() -> void:
	shoot.call_deferred()

func _capture(id: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var file := ProjectSettings.globalize_path(OUT+id+".png").simplify_path()
	var pic := root.get_texture().get_image()
	if pic.save_png(file)!=OK:
		errors+=1
		push_error(file)
	if frames%4==0: _sheet = Image.create(1280,720,false,pic.get_format())
	pic.resize(640,360,Image.INTERPOLATE_LANCZOS)
	_sheet.blit_rect(pic,Rect2i(0,0,640,360),Vector2i(640*(frames%2),360*((frames%4)>>1)))
	if frames%4==3:
		var page := ProjectSettings.globalize_path(OUT+"sheet-"+str(frames>>2)+".png").simplify_path()
		if _sheet.save_png(page)!=OK: errors+=1
	print("FRAME ",id," · day ",s.day.day," @ ",s.day.hour," · ",s.harbor.area if s.away() else "shop"," · ",s.feet)
	frames+=1

func _here(id: String, x: float, level: int, follow := true) -> void:
	s.feet = Vector2(x,765-150*level)
	s.level=level
	w.follow=follow
	game._sync(true)
	# The capture advances game.step manually. Settle the weather clock as well,
	# otherwise a 22:00 fixture can sample the sky from the preceding morning.
	w.weather._update_air(5.)
	for i in 26: game.step(1.0/30)
	await _capture(id)

func _enter(area: String,day: int) -> void:
	if s.away(): s.finish(true)
	s.day.day=day
	s.day.hour=18
	s.day.raid="fresh"
	s.day.scarce = day in [16,17]
	if area!="street": s.harbor.shortcuts[area]=true
	var failure: String = s.enter(area)
	if failure!="":
		errors+=1
		push_error(failure)

func shoot() -> void:
	if DisplayServer.get_name()=="headless":
		print("场景截图需要图形驱动")
		quit()
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	s=game.s
	w=game.world
	w.markers=false
	await _here("bedroom-am",473,3)
	await _here("shop-am",473,3,false)
	await _here("kitchen",899,1)
	await _here("yard",1430,1)
	await _here("workshop",655,2)
	await _here("cellar",535,0)
	s.switch_light()
	await _here("cellar-lit",535,0)
	s.switch_light()
	await _here("door-am",524,1)
	s.trade.open(s.day)
	await _here("line",524,1)
	s.trade.start_service()
	await _here("counter",524,1)
	s.trade.serving=false
	s.trade.queue.clear()
	s.trade.patience=0.0
	s.day.shop="closed"
	s.day.hour=18
	s.market.flags["reunion"]=true
	s.market.flags["canteen"]=true
	await _here("counter-pm",524,1)
	s.day.hour=22
	await _here("counter-late",524,1)
	await _here("shop-late",743,1,false)
	await _here("bedroom-late",744,3)
	s.day.hour=7
	s.day.day=16
	s.day.scarce=true
	await _here("bedroom-storm",473,3)
	await _here("counter-storm",524,1)
	_enter("street",1)
	await _here("street-low",390,1,false)
	await _here("shore",572,1)
	_enter("street",16)
	await _here("street-east",920,1)
	await _here("bridge",1141,2)
	_enter("street",2)
	await _here("street-west",440,1)
	s.level=2
	s.feet=Vector2(s.harbor.LANDING,465)
	s.harbor.cross(s,"boat")
	if s.harbor.area!="pier": errors+=1
	await _here("pier",655,1,false)
	await _here("pier-bow",1196,1)
	s.switch_light()
	await _here("pier-lit",682,1)
	s.switch_light()
	_enter("apartment",3)
	await _here("apartment",430,1,false)
	await _here("apartment-cellar",555,0)
	await _here("apartment-radio",611,2)
	await _here("apartment-trunk",1365,1)
	_enter("ferry",3)
	await _here("ferry",500,1,false)
	await _here("ferry-stove",642,1)
	await _here("ferry-ice",477,0)
	await _here("ferry-office",623,2)
	_enter("depot",18)
	await _here("depot",609,1,false)
	await _here("depot-unload",529,1)
	await _here("depot-shelter",714,3)
	await _here("depot-cellar",669,0)
	s.finish(true)
	for hour in [7,19]:
		s.day.hour=hour
		for id in ["garden","brew","mill"]:
			game.command("hall/"+id)
			if not game.halls.visible: errors+=1
			for n in 64: game.step(1./30,1 if n<43 else 0)
			await _capture(id+"-"+str(hour))
		game.command("hall/exit")
		await _here("shop-entry-"+str(hour),305,1)
	for hour in [7,13,18,22]:
		s.day.hour=hour
		await _here("yard-"+str(hour),1430,1)
	s.day.day=16
	s.day.scarce=true
	s.day.hour=7
	await _here("yard-rain",1430,1)
	for day in [10,16]:
		_enter("street",day)
		s.level=2
		s.feet=Vector2(s.harbor.LANDING,465)
		s.harbor.cross(s,"boat")
		if s.harbor.area!="pier": errors+=1
		await _here("pier-"+str(day),655,1,false)
	s.day.hour=21
	s.market.given=2
	await _here("pier-aid",655,1,false)
	game.queue_free()
	await create_timer(.3).timeout
	print("Scene review ",frames," frames · ",errors," errors")
	quit(1 if errors else 0)
