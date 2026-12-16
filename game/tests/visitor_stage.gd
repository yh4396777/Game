extends SceneTree
## Run with -- --shots to capture the stage at each checkpoint. No save slot.
const Map = preload("res://world/map.gd")
const Session = preload("res://core/session.gd")
var m: Map
var s := Session.new()
var passed := 0
var failed := 0
var stair_steps := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,message: String) -> void:
	if ok: passed+=1
	else:
		failed+=1
		push_error(message)

func _frame(name: String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	var out := ProjectSettings.globalize_path("res://../build/visitor-stage/").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,name)

func _step(frames: int) -> void:
	for n in frames: m.update_view(1./60.,true)

func _home(x: int, level: int) -> void:
	s.level=level
	s.feet=Vector2(x,765.-150.*level)
	m.follow=true
	m.refresh(true)
	_step(40)

func _stair_sound() -> void:
	if m.player._phase in ["up","down"]: stair_steps+=1

func _camera() -> void:
	_home(712,3)
	check(m.lens.in_room and is_equal_approx(m.player.cycle_px,85.*1.55),"bedroom stride matches scale")
	check(m.player._side>0 and m.player._cast<0,"shadow points away from reading lamp")
	await _frame("reading")
	_home(832,3)
	check(m.player._side<0 and m.player._cast>0,"crossing lamp changes lit side")
	_home(611,3)
	check(m.player._window_power>.5 and m.player._power<.1,"window light between lamps")
	var still := m.stage.position
	_step(120)
	check(m.stage.position.distance_to(still)<6.,"resting camera")
	_home(1089,1)
	check(not m.lens.in_room and m.player.cycle_px==85.,"normal walking cycle")
	m.player.planted.connect(_stair_sound)
	m.stairs(1)
	for n in 110:
		m.navigate(1./60.,0,false)
		m.update_view(1./60.,true)
		if n==33:
			check(m.stair_depth==1. and m.building.player_body.position.z<-.95,"climb behind banister")
			await _frame("ascending")
		if not m.stair: break
	check(s.level==2 and stair_steps==13,"one sound per upward tread")
	m.stairs(-1)
	for n in 110:
		m.navigate(1./60.,0,false)
		m.update_view(1./60.,true)
		if not m.stair: break
	check(s.level==1 and stair_steps==26,"one sound per downward tread")
	m.player.planted.disconnect(_stair_sound)

func _location(area: String,x: int,floor_id: int) -> void:
	s.harbor.city.cancel()
	s.day.hour=18
	s.day.raid="away"
	s.harbor.area=area
	var spec: Dictionary = s.harbor.ROUTES[area]
	s.run.prepare(spec.time,spec.exit,spec.levels,[])
	s.level=floor_id
	s.feet=Vector2(x,765.-150.*floor_id)
	m.follow=true
	m.facing=-1
	m.refresh(true)
	_step(45)

func _run() -> void:
	if not InputMap.has_action("harbor_left"): InputMap.add_action("harbor_left")
	m=Map.new()
	s.start(2)
	s.level=1
	s.feet=Vector2(524,615)
	m.follow=false
	root.add_child(m)
	m.setup(s)
	m.at_desk=false
	s.trade.open(s.day)
	m.refresh(false)
	_step(24)
	var v=m.building._actors[0]
	check(v.model.visible and v.model.role=="tao" and v.model.last_phase=="walk","guest entering")
	check(m.guest.position.x>305 and m.guest.position.x<435,"cross threshold")
	await _frame("entry")
	_step(39)
	check(m.guest.position==m.guest.DESK and v.model.last_phase=="idle" and v.model.direction==1,"standing at till")
	await _frame("till")
	s.trade.start_service()
	var water: Dictionary = s.inv.owned().filter(func(item):return item.kind=="water")[0]
	check(s.trade.sell(s.day,s.inv,water.id)=="","sale")
	_step(16)
	check(m.guest._phase=="reach","handover before departure")
	_step(35)
	check(v.model.direction==-1 and v.model.role=="tao" and m.guest.position.x<435,"previous guest turns away")
	await _frame("leave")
	s.trade.tick(s.day,1.38)
	_step(48)
	check(m.guest.position.x>305 and m.guest.position.x<435,"next guest enters after sale")
	_step(80)
	check(v.model.role=="buyer" and m.guest.position==m.guest.DESK,"next visitor arrives")
	s.trade.early_close(s.day)
	_step(60)
	check(not v.model.visible,"closed")
	await _camera()
	var people=m.building._residents
	for location in [["depot",714,3,"liang"],["club",522,3,"steward"],["subway",665,0,"dealer"],["ferry",564,3,"lan"]]:
		_location(location[0],location[1],location[2])
		check(people[0].visible and people[0]._guest_id==location[3],"present "+location[3])
		check(absf(m.lens._focus_x-(people[0].position.x+s.feet.x)*.5)<.01,"shared sightline "+location[3])
		if location[0] in ["club","subway"]:
			s.harbor.inspect(s,"district_event")
			_step(8)
			check(people[0]._phase=="reach","respond to inquiry")
		await _frame(location[3])
	s.harbor.informed=true
	_location("ferry",1110,1)
	check(people[1].visible and people[1]._direction==-1,"family at the dock")
	await _frame("family")
	s.harbor.boarded=true
	_step(2)
	check(not people[0].visible and not people[1].visible,"on board")
	_location("apartment",1080,1)
	var guard=m.building._actors[1].model
	s.run.patrols[0].flash = s.run.FLASH
	s.run.patrols[0].flash_x = 1135
	_step(1)
	check(guard.get_meta("glow").x==0.,"arm rises before flash")
	s.run.patrols[0].flash -= .04
	_step(2)
	var first: float = guard.get_meta("glow").x
	s.run.patrols[0].flash -= .04
	_step(2)
	var peak: float = guard.get_meta("glow").x
	check(guard.role=="patrol" and guard.last_phase=="reach" and peak>0,"patrol response")
	check(first>0. and first<peak,"flash ramps up")
	check(m.building.keeper.get_meta("glow").x>0,"both actors receive flash")
	await _frame("guard")
	s.run.patrols[0].flash=.12
	_step(7)
	var tail: float = guard.get_meta("glow").x
	check(tail>0. and tail<peak,"flash decays")
	s.run.patrols[0].flash=0.
	_step(1)
	check(guard.get_meta("glow").x==0. and m.building.keeper.get_meta("glow").x==0.,"flash ends together")
	check(s.run.pulse(s.feet.x,s.level)=="" and s.run.health==2,"pulse costs one")
	s.run.flare -= .08
	s.run.patrols[0].delay=.25
	_step(5)
	var spill: Vector4=m.building.keeper.get_meta("glow")
	check(spill.z>spill.x and guard.get_meta("glow").z>0,"pulse reaches both")
	for mat in [guard.surface,guard.complexion,guard.finish]:
		check(is_equal_approx(mat.get_shader_parameter("visibility"),.5),"uniform fade across face and coat")
	s.run.flare=0.
	s.run.patrols[0].delay=0.
	_step(1)
	check(not guard.visible and not m.building._actors[1].contacts[0].visible,"no lingering body or shadow")
	_location("pier",940,1)
	s.run.remaining=20.
	m.weather.hour=21.85
	m.facing=1
	_step(31)
	check(m.player._window_power>.42 and m.player._sky.b>.62,"night sky on pier")
	await _frame("pier-late")
	_location("street",s.harbor.STREET_DOORS.subway,2)
	var lamp: Color = m.player._key
	s.harbor.marked="subway"
	_step(1)
	check(m.player._key.is_equal_approx(lamp),"wayfinding never changes the bulb")
	await _frame("upper-gate")
	m.queue_free()
	await process_frame
	print("Visitor stage: %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))
