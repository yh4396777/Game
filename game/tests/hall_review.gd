extends SceneTree
## Sandbox only. Use -- --shots and optionally --large or --before.
var game
var errors:=0
var passed:=0
var out:=""
var args:=OS.get_cmdline_user_args()

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool,what: String) -> void:
	if ok: passed+=1
	else:
		errors+=1
		push_error(what)

func _shoot(id: String) -> void:
	if not args.has("--shots") or DisplayServer.get_name()=="headless": return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(out+id+".png")==OK,id)

func _steps(n: int,axis:=0) -> void:
	for i in n: game.step(1./30.,axis)

func _key(key: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	game._input(event)

func _click(k: int) -> void:
	var h=game.halls
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=Vector2(h.pan+h.targets[k][0],h.targets[k][1])
	game._unhandled_input(event)
	_check(h.aim==k,"target "+str(k))
	_steps(151)

func _air(hour: int,rain: float) -> void:
	game.s.day.hour=hour
	var air=game.world.weather
	air.hour=float(hour)
	air.intensity=rain
	air.wetness=rain
	air.humidity=.44+.54*rain
	air.visibility=1.-.62*rain
	air.wind=.21*rain
	air.temperature=21.-18.*rain

func _shop(id: String,level: int,x: int) -> void:
	game.s.feet=Vector2(x,765-level*150)
	game.s.level=level
	game.world.follow=true
	game._sync(true)
	_steps(32)
	await _shoot(id)

func _run() -> void:
	game=preload("res://main.gd").new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	var s=game.s
	var h=game.halls
	var farm=s.industry
	var large:=args.has("--large")
	game.panel.large_type=large
	game.panel.deep_ink=large
	game.panel.quiet_motion=large
	var folder:=ProjectSettings.globalize_path("res://../build/hall-review/").simplify_path()
	DirAccess.make_dir_recursive_absolute(folder)
	out=folder+"/"+("before-" if args.has("--before") else "")+("large-" if large else "")
	game.world.weather.set_process(false)
	s.day.day=8
	s.day.waterworks=true
	s.inv.built=true
	for key in ["brewery","leafhouse","clinic","crafts","customs"]: farm.levels[key]=2
	farm.fields.append_array([{},{},{},{}])
	for i in 5:
		var kind: String=["grain","grape","leaf","grape","leaf"][i]
		var seed: String=s.inv.add(kind+"_seed","shelf",80,"试种")
		_check(farm.execute(s,"plant:%d:%s" % [i,seed])=="","plant")
		var f: Dictionary=farm.fields[i]
		if i<3:
			for n in farm.GROWTH[kind]: f.scores.append(80)
			f.ready.append({"kind":kind,"q":80,"loc":"shelf","cost":0})
		elif i==3:
			var water: String=s.inv.add("raw","shelf",83,"试种")
			_check(farm.execute(s,"water:3:"+water)=="","water")
	farm.automation["clinic"]={"kind":"medicine","min_q":1,"mode":"need"}
	_air(8,0.)
	await _shop("yard",1,1345)
	s.installs.waterworks={"site":"east","facing":1}
	await _shop("cellar",0,624)
	s.day.made=true
	for i in 3: s.inv.add("wood","store",80,"送货")
	await _shop("cellar-on",0,624)
	s.day.made=false
	await _shop("workshop",2,658)
	game.command("hall/garden")
	for hall in ["garden","brew","mill"]:
		_check(h.hall==hall and not game.world.visible,"enter "+hall)
		_air(8,0.)
		_steps(27)
		await _shoot(hall+"-entry")
		_steps(36,1)
		_steps(21)
		await _shoot(hall+"-dry")
		_air(19,.9)
		_steps(18)
		await _shoot(hall+"-wet")
		for k in ["brewery","clinic","crafts","waterworks"]: farm.used[k]=s.day.day
		_steps(18)
		await _shoot(hall+"-on")
		for n in 4:
			_steps(5,1)
			await _shoot(hall+"-walk"+str(n))
		var pos: float=h.place
		var stamp: float=h.time
		game._background(true)
		_steps(5,1)
		_check(game.paused and h.place==pos and h.time==stamp,"interrupt "+hall)
		game._background(false)
		_key(KEY_ESCAPE)
		_check(not game.paused and not game.panel.visible,"resume "+hall)
		_air(8,0.)
		farm.used.clear()
		for i in range(1,h.targets.size()-1):
			var op: String=h.targets[i][3]
			_click(i)
			_check(game.panel.page=="industry" and game.panel.arg==op.get_slice("/",1),op+" got "+game.panel.page+"/"+game.panel.arg)
			if i==1: await _shoot(hall+"-panel")
			for n in 5:
				if game.panel.visible: _key(KEY_ESCAPE)
			_check(not game.panel.visible and h.hall==hall and h.proximity==i,"return "+op)
		_key(KEY_E)
		_check(game.panel.page=="industry","keyboard "+hall)
		for n in 5:
			if game.panel.visible: _key(KEY_ESCAPE)
		_click(h.targets.size()-1)
	_check(game.world.visible and not h.visible,"exit")
	for hall in ["mill","brew","garden"]:
		if hall=="mill": game.command("hall/mill")
		_check(h.hall==hall,"reverse "+hall)
		_click(0)
	_check(game.world.visible and not h.visible,"back out")
	game.queue_free()
	await create_timer(.25).timeout
	print("Hall review: ",passed," passed, ",errors," failed")
	quit(int(errors>0))
