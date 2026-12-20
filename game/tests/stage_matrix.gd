extends SceneTree
## 沙盒内交叉检查。用 -- --shots 获取同机位的实际渲染，默认只检查骨架和渲染参数。
const World=preload("res://world/map.gd")
const Session=preload("res://core/session.gd")
const Cast=preload("res://world/cast_faces.gd")
const Model=preload("res://world/keeper_3d.gd")
const Architecture=preload("res://world/architecture.gd")
const Capture=preload("res://world/gait_capture.gd")
const TIMES=[[2,480.],[2,60.],[16,480.],[16,60.],[8,480.]]
const POSES=["idle","walk","reach","up","down","evade","hurt","pulse","call","in","out"]
var m:World
var s:=Session.new()
var errors:=0
var poses:=0
var locations:=0
var frames:=0
var out:=""
var filming:=false
var clock:=0.

func _initialize() -> void:
	_start.call_deferred()

func check(ok:bool,reason:String) -> void:
	if ok: return
	if errors<8: push_error(reason)
	errors+=1

func _frame(label:String) -> void:
	if not filming: return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var shot:=root.get_texture().get_image()
	check(shot.save_png(out.path_join(label+".png"))==OK,label)
	frames+=1

func _place(area:String,x:float,floor_id:int) -> void:
	if area!=s.harbor.area:
		var remaining:float=s.run.remaining
		s.harbor._arrive(s,area)
		s.run.remaining=remaining
	s.feet=Vector2(x,765.-150.*floor_id)
	s.level=floor_id
	m.follow=true
	m.refresh(true)
	m.weather._process(5.)
	m.update_view(.6,true)
	m.update_view(.12,true)
	check(m.player.position.is_equal_approx(s.feet),area+" feet")
	check(m.building._projected.strength>=0. and m.player._bounce.is_finite(),area+" lighting")
	var mat=m.building.keeper.finish
	var floor_light:Vector4=mat.get_shader_parameter("floor_return")
	check(is_equal_approx(floor_light.w,m.player._film),area+" floor material")
	if area in Architecture.PLAN:
		check(m.building._architecture==area and not m.player._exposed and m.player._film==0.,area+" wrong interior")
	else:
		for watcher in m.watchers: check(not watcher.visible,area+" stale patrol")
	locations+=1

func _story(state:int) -> void:
	s.harbor.informed=state>=1
	s.harbor.boarded=state==2
	s.harbor.registered=state==2
	if state==2: s.harbor.searched["relay_lit"]=true
	else: s.harbor.searched.erase("relay_lit")

func _cast() -> void:
	# 以同一组灯光和温度驱动各个身份。非剧情姿势也可在这里做极值检查。
	var extra:=Model.new()
	root.add_child(extra)
	var bodies:=["vic","tao","vendor","porter"]
	for id in Cast.CELLS.keys()+Cast.LOCAL.keys():
		if not bodies.has(id): bodies.append(id)
	for id:String in bodies:
		if id!="vic":
			var role:="patrol" if id.begins_with("patrol") else ("vendor" if id in ["vendor","liang","dealer"] else "buyer")
			extra.as_guest(role,id)
		for day in TIMES:
			s.day.day=day[0]
			s.run.remaining=day[1]
			m.weather._process(5.)
			m.player.update_light(m)
			for direction:int in [-1,1]:
				for mode:String in POSES:
					for t in [.0,.25,.58,.84]:
						clock+=.055
						var stairs:=mode in ["up","down"]
						var rise:=(-11.54 if mode=="down" else 11.54) if stairs else 0.
						extra.set_stride(20. if stairs else 85.,108.,rise)
						extra.condition(s,false,true,m.weather.temperature)
						extra.perform(mode,t,direction,.7 if mode!="walk" else 0.,false,m.player._rain,clock)
						m.player.illuminate(extra)
						poses+=1
						check(extra.head.global_transform.is_finite() and extra.spine.global_transform.is_finite(),id+" "+mode)
						for side in ["1","-1"]:
							var shoe:Node3D=extra.joints["Boot"+side]
							var palm:Node3D=extra.joints["Hand"+side]
							check(shoe.global_transform.is_finite() and palm.global_transform.is_finite(),id+" nonfinite")
							check(shoe.global_position.distance_to(extra.hips.global_position)<1.04 and palm.global_position.distance_to(extra.spine.global_position)<1.28,id+" out of reach")
	extra.free()
	print(bodies.size()," actor entries | ",poses," pose samples")

func _start() -> void:
	filming=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots")
	out=ProjectSettings.globalize_path("res://../build/performance/stage/").simplify_path()
	if filming: DirAccess.make_dir_recursive_absolute(out)
	if not InputMap.has_action("harbor_left"): InputMap.add_action("harbor_left")
	m=World.new()
	root.add_child(m)
	s.start(42)
	m.setup(s)
	m.markers=false
	m.weather.set_process(false)
	s.day.hour=18
	s.day.raid="away"
	for day in TIMES:
		s.day.day=day[0]
		s.day.scarce=s.day.day==16
		for story in 3:
			_story(story)
			for area:String in Architecture.PLAN:
				var spec:Dictionary=s.harbor.ROUTES[area]
				s.run.prepare(spec.time,spec.exit,spec.levels,[])
				s.run.remaining=day[1]
				for level in 4:
					_place(area,522+level*51,level)
					if area=="ferry":
						check(m.building._residents[0].visible==(story!=2),"terminal boarding")
						check(m.building._residents[1].visible==(story==1),"terminal family")
				if day==TIMES[3] and area=="ferry":
					_place(area,1160,1)
					await _frame("ferry-"+str(story))
			await process_frame
		s.run.remaining=day[1]
		var label:="day%d-%d"%[s.day.day,int(day[1])]
		_place("street",775.,2)
		check(m.player._film==0.,"upper grating")
		_place("street",875.,1)
		print(label," | rain ",snapped(m.weather.intensity,.01)," | road ",snapped(m.player._film,.01))
		if s.day.scarce:
			check(m.player._film>.4 and m.weather.intensity>.75,"storm "+label)
		elif s.day.day==8:
			check(m.weather.intensity<.01 and m.player._film<.2,"dry pavement")
		elif day[1]==60.:
			check(m.weather.intensity<.08 and m.player._film>.2,"rain passed but pavement still wet")
		else:
			check(m.weather.intensity>.1 and m.weather.intensity<.4,"light rain")
		await _frame("street-"+label)
		_place("pier",1190.,1)
		await _frame("pier-"+label)
		if s.day.scarce:
			m.update_view(1.,true)
			var film:float=m.player._film
			var amount:float=m.player._fabric
			_place("pier",580.,1)
			check(m.player._damp==0. and m.player._film<film and amount>m.player._fabric and m.player._fabric>0.,"wet coat crossing shelter")
			var held:float=m.player._fabric
			m.player.update_light(m)
			check(held==m.player._fabric,"repeated light update changes moisture")
			await _frame("canopy-"+label)
	_place("pier",1177.,1)
	_cast()
	_place("pier",1165.,1)
	var left:float=m.building._projected.sweep
	_place("pier",1282.,1)
	check(left<0. and m.building._projected.sweep>0.,"pier light shadow sign")
	_place("apartment",564.,1)
	check(m.building._projected.film==0.,"outdoor reflection stuck")
	check(Capture.scoop(0.)==Vector2.ZERO and Capture.scoop(1.)==Vector2.ZERO and Capture.scoop(.5).y>.99,"capture interval")
	m.queue_free()
	await process_frame
	print("Stage matrix | ",locations," camera states | ",frames," stills | ",errors," failed")
	quit(int(errors>0))
