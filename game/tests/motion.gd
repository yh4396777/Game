extends SceneTree
## --headless checks contact and grip. With -- --shots export consecutive
## samples of the rendered scene at fixed simulation intervals.
const Keeper=preload("res://world/keeper_3d.gd")
const OUT="res://../build/decor/"
var game
var errors:=0
var sheet: Image
var stamp:=0.

func _check(ok: bool,id: String) -> void:
	if ok: return
	errors+=1
	push_error(id)

func _initialize() -> void:
	_run.call_deferred()

func _measure(k: Keeper,cycle: float,height: float,facing: int,rise:=0.) -> void:
	var peak:=0.
	var contact:=Vector2.ZERO
	var mode:="walk" if is_zero_approx(rise) else ("up" if rise>0 else "down")
	k.set_stride(cycle,height,rise)
	k.initialized=false
	for i in 97:
		stamp+=1./120
		k.perform(mode,i/96.,facing,0.,false,false,stamp)
		var boot: Node3D=k.joints["Boot1" if i<48 else "Boot-1"]
		# 脚跟着地后前掌才压下。跟部在鞋底完全放平前后都留在落点。
		var probe:=Vector3(13,-20,0) if k.steps.walk.active else k.steps.SOLE
		var p:=k.to_local(boot.to_global(probe))*height/1.7
		var point:=Vector2(p.x+facing*cycle*i/96.,p.y+2.*rise*i/96.)
		if i%48==0: contact=point
		elif i%48<(36 if k.steps.walk.active else 96*k.steps.contact-1.): peak=maxf(peak,point.distance_to(contact))
	_check(peak<1.5,"planted foot moved by %.2fpx at %.0fpx" % [peak,height])
	print(mode," ",height,"px / ",facing," drift ",snapped(peak,.001))

func _soles(k:Keeper) -> Array[Vector3]:
	var boots:Array[Vector3]=[]
	for tag in ["Boot-1","Boot1"]:
		boots.append(k.to_local(k.joints[tag].to_global(k.steps.SOLE))*108./1.7)
	return boots

func _transitions(k:Keeper) -> void:
	var worst_stop:=0.
	var worst_turn:=0.
	var air:=0.
	var locked:=0
	var trials:=0
	var release_jump:=0.
	for rate in [30.,60.,120.]:
		for facing in [-1,1]:
			for cycle in [85.,154.]:
				var speed:=138. if cycle==85. else 332.
				for phase in 16:
					var t:=phase/16.
					for reverse in [false,true]:
						k.initialized=false
						k.set_stride(cycle,108.)
						stamp+=.1
						k.perform("walk",t,facing,0.,false,false,stamp)
						var before:=_soles(k)
						var index:=0 if before[0].y<before[1].y else 1
						var x:=before[index].x
						var last:=x
						var pinned:=false
						if not reverse: k.set_stride(85.,108.)
						for n in range(1,ceili(.36*rate)+1):
							stamp+=1./rate
							var elapsed:float=n/rate
							var dx:float=speed*elapsed if reverse else 0.
							k.perform("walk" if reverse else "idle",fposmod(t+dx/cycle,1.),-facing if reverse else facing,0.,false,false,stamp)
							var after:=_soles(k)
							var delta:=absf(after[index].x-dx*facing-x)
							if pinned and reverse and k.steps.pivot<0:
								release_jump=maxf(release_jump,absf(after[index].x-dx*facing-last))
							pinned=k.steps.pivot>=0
							last=after[index].x-dx*facing
							if reverse and k.steps.pivot>=0:
								locked+=1
								worst_turn=maxf(worst_turn,delta)
							if not reverse:
								if elapsed<=.15: worst_stop=maxf(worst_stop,delta)
								if elapsed>.07: air=maxf(air,minf(after[0].y,after[1].y))
							_check(k.hips.transform.is_finite() and after[0].is_finite() and after[1].is_finite(),"invalid leg pose")
						_check(k.steps.pivot<0,"pose remained pinned")
						trials+=1
	print("Transitions ",trials," | stop ",worst_stop," | turn ",worst_turn," (",locked," pinned frames) | airborne ",air)
	print("Max turn release distance ",release_jump)
	_check(worst_stop<.65 and worst_turn<.65 and locked>400 and air<.55,"pivot stability")
	_check(release_jump<16.,"pivot release teleported")

func _rig() -> void:
	var k:=Keeper.new()
	root.add_child(k)
	for facing in [-1,1]:
		for pair in [[85.,108.],[154.,108.],[85.*1.55,108.*1.55],[297.,362.5],[180.,285.]]:
			_measure(k,pair[0],pair[1],facing)
		_measure(k,260./13,108.,facing,-facing*150./13.)
	_transitions(k)
	for kind in ["clue","echo","water","radio","key","beef","trunk","meal","ledger","wire"]:
		k.examining=true
		k.study_kind=kind
		stamp+=.3
		k.perform("idle",.25,1,0.,false,false,stamp)
		_check(k.parcel!=null and k.parcel.visible and k.parcel.get_parent()==k.joints.Hand1,"hold "+kind)
	k.examining=false
	k.playing_echo=true
	for look in [-1,1]:
		stamp+=.3
		k.perform("call",.25,look,1.,true,true,stamp)
		_check(k.emitter().visible and k.parcel.visible and k.emitter().get_parent()!=k.parcel.get_parent(),"free palm")
		stamp+=.3
		k.perform("idle",.25,look,0.,false,false,stamp)
		_check(not k.parcel.visible and not k.emitter().visible,"stow props")
	k.free()

func _frame(name_: String,i: int,size: Vector2i) -> void:
	if i==0:
		for n in 2: await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var screen:=root.get_texture().get_image()
	var center: Vector2
	var b=game.world.building
	if game.halls.visible:
		center=Vector2(game.halls.place+game.halls.pan,546.)/Vector2(1600,900)
	elif game.world.closeup.visible:
		center=Vector2(.58,.5)
	else:
		center=b.camera.unproject_position(b.player_body.global_position)/Vector2(b.view.size)
		center.y-=size.y*.435/screen.get_height()
	var at:=Vector2i(center*Vector2(screen.get_size()))-size/2
	at=at.clamp(Vector2i.ZERO,screen.get_size()-size)
	if i==0: sheet=Image.create_empty(size.x*4,size.y*2,false,screen.get_format())
	sheet.blit_rect(screen,Rect2i(at,size),Vector2i(i%4,i>>2)*size)
	if i==7:
		var folder:=ProjectSettings.globalize_path(OUT).simplify_path()
		DirAccess.make_dir_recursive_absolute(folder)
		_check(sheet.save_png(folder.path_join(name_+".png"))==OK,"save "+name_)
		print("sample ",name_)

func _scene(level: int,x: int) -> void:
	game.s.feet=Vector2(x,765-150*level)
	game.s.level=level
	game.world.follow=true
	game._sync(true)
	for i in 30: game.step(1./30)

func _row(id: String,dt: float,axis: int,size:=Vector2i(260,350)) -> void:
	for i in 8:
		game.step(dt,axis)
		await _frame(id,i,size)

func _shoot() -> void:
	game=preload("res://main.gd").new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.world.markers=false
	_scene(2,568)
	for i in 10: game.step(1./60,1)
	await _row("walk",1./30,1)
	await _row("turn",1./30,-1)
	await _row("brake",1./24,0)
	_scene(3,958)
	game.world.stairs(-1)
	for i in 16: game.step(1./60)
	await _row("descend",1./12,0)
	for i in 22: game.step(1./60)
	game.world.stairs(1)
	for i in 16: game.step(1./60)
	await _row("climb",1./12,0)
	for i in 22: game.step(1./60)
	game.command("hall/garden")
	for i in 24: game.step(1./60,1)
	await _row("greenhouse",1./9,1,Vector2i(274,360))
	var h=game.halls.actor
	for i in 8:
		h.examining=true
		h.study_kind=["clue","clue","radio","radio","echo","echo","beef","water"][i]
		game.halls.tick(.14,0,true)
		await _frame("objects",i,Vector2i(274,360))
	game.command("hall/exit")
	_scene(1,524)
	game.s.trade.open(game.s.day)
	for i in 35: game.step(1./30)
	game.s.trade.start_service()
	for i in 25: game.step(1./30)
	for i in 4: await process_frame
	var id: String=game.s.inv.owned().filter(func(it):return it.kind=="water")[0].id
	game.command("goods")
	game.command("bid/"+id)
	game.command("reserve/"+id)
	game.command("sell/"+id)
	await _row("handover",.144,0,Vector2i(620,420))
	game.panel.clear()
	game.s.day.shop="closed"
	game.s.day.hour=18
	game.s.day.day=8
	game.s.harbor.shortcuts.apartment=true
	_check(game.s.enter("apartment")=="","expedition")
	_scene(1,764)
	var run=game.s.run
	run.patrols.clear()
	run.grace=10.
	run.flare=run.FLASH
	run.pulse_dir=-1
	run.flare_from=game.s.feet+Vector2(-31,-68)
	await _row("pulse",.04,0)
	run.shaken=.26
	await _row("hurt",.032,0)
	game.world.building.keeper.playing_echo=true
	run.echo=run.FADE
	await _row("echo",.075,0)
	game.world.building.keeper.playing_echo=false
	run.echo=run.FADE
	await _row("call",.075,0)
	run.slip=run.SLIP
	run.sway=-1
	await _row("dodge",.03,0)
	_check(game.s.switch_light()=="","turn on")
	for i in 14: game.step(1./60,-1)
	for i in 8:
		game.step(1./26,1 if i>0 else -1)
		var heading: Vector2=game.beam.material_light.get_shader_parameter("axis")
		if i==0 or i==7: _check(heading.x*game.world.facing>.67,"torch heading")
		await _frame("torch",i,Vector2i(470,340))
	game.s.switch_light()
	game.world.quiet=true
	game.s.day.temperature=2
	run.health=1
	for i in 7: game.s.inv.add("metal","bag",70,"test")
	for i in 14: game.step(1./60,-1)
	await _row("quiet",.07,-1)
	game.queue_free()
	await create_timer(.4).timeout

func _run() -> void:
	_rig()
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots"):
		await _shoot()
	await process_frame
	print("Motion · ",errors," failures")
	quit(1 if errors else 0)
