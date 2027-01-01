extends Node2D

signal arrived(id: String)

const Places = preload("res://world/locations.gd")
const StreetWalk = preload("res://raid/street_walk.gd")
const Actor = preload("res://world/actor.gd")
const Locomotion = preload("res://world/locomotion.gd")
const T = preload("res://ui/theme.gd")
const CENTER := Vector2(800,450)
const NightFrame=preload("res://world/night_frame.gd")
const FOLLOW_SCALE := 2.32
const STREET_SCALE := 2.66
const CHALK := T.PAPER
var weather = preload("res://world/weather.gd").new()
var street = preload("res://world/street.gd").new()
var pier = preload("res://world/pier.gd").new()
var house = preload("res://world/interior.gd").new()
var _ferry := Node2D.new()
var building = preload("res://world/building.gd").new()
var machines = preload("res://world/machines.gd").new()
var player = Actor.new()
var guest = Actor.new()
var watch = Actor.new()
var watchers := [watch,Actor.new(),Actor.new()]
var stage := Node2D.new()
var closeup = preload("res://world/counter.gd").new()
var at_desk := false
var marks := Node2D.new()
var desk_front := Node2D.new()
var details:=Node2D.new()
var fixtures := Node2D.new()
var s
var places: Dictionary
var goal := ""
var destination := -1
var stair := 0
var stair_phase := ""
var stair_depth := 0.0
var facing := 1
var reach := 0.0
var markers := true

func toggle_markers() -> void:
	if s.away(): return
	markers=not markers
	_label_time=2.2
	_focus_rect=Rect2()
	marks.queue_redraw()

const Keys=preload("res://ui/keymap.gd")
var show_keys := true
var large_type := false
var deep_ink := false
var follow := true
var auto_zoom := true
var zoom := 1.0
var quiet := false
var active := true
var phase := 0.0
var _from_center := CENTER
var _from_scale := 1.0
var _elapsed := 1.0
var _blend := 0.0
var lens = preload("res://world/lens.gd").new()
var passage=preload("res://world/passage.gd").new()
var bearings=preload("res://world/wayfinding.gd").new()
var gate_work:={}
var _curtain := ColorRect.new()
var _place := ""
var _fade := 0.0
var _tracked := CENTER
var _moving := false
var road_seam := false
var vertical_kind:=""
var vertical_choice:=""
var vertical_progress:=0.
var vertical_x:=0.
var landing_impact:=0.
var light_scheme:Dictionary
var _capture:=BackBufferCopy.new()
var _finish:=ColorRect.new()
var _grade:=ShaderMaterial.new()
var _night_exposure:=preload("res://world/night_exposure.gd").new()
var _insert: Node2D
var _placing := false
var _vignette: GradientTexture2D
var _bloom: GradientTexture2D
var _previous_near := ""
var _label_time := 0.0
var _hover_id := ""
var _focus_id := ""
var _focus_side := 1
var _focus_opacity := 0.0
var _focus_rect := Rect2()
var _arriving := ""
var _last_cursor := Vector2.ZERO
var _objects := {}
var _bench_pin:=Vector2(578,389)
var opening_target:=""
var cross_guard:=""
var _door_trip:=0
var still_at_door:=false
var hand_at:=""
var hand_pull:=0.
var grip_label:=""
var _ladder_glint:=0.

const Cutaway=preload("res://world/cutaway.gd")
var _cutaway:=Cutaway.new()

func passage_insert(mode:String) -> void:
	_clear_insert()
	_insert=preload("res://ui/gate_detail.gd").Insert.new()
	_insert.mode=mode
	_insert.z_index=3
	add_child(_insert)

func _clear_insert() -> void:
	if is_instance_valid(_insert):
		_insert.hide()
		_insert.queue_free()
	_insert=null

func setup(session) -> void:
	s = session
	add_child(weather)
	add_child(stage)
	add_child(closeup)
	closeup.hide()
	# 前景及人物合成后只取一次世界画面。键位、转场黑幕和物件特写在色彩处理之后。
	_capture.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	_capture.z_index=1
	_finish.z_index=1
	_finish.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_finish.size=CENTER*2
	_grade.shader=preload("res://world/scene_finish.gdshader")
	_finish.material=_grade
	add_child(_capture)
	add_child(_finish)
	marks.z_index = 2
	_curtain.z_index = 2
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.size = CENTER*2
	_curtain.color = Color("070c10")
	_curtain.hide()
	add_child(_curtain)
	for n in [street, pier, _ferry, house, fixtures, machines, building, desk_front, marks]:
		stage.add_child(n)
	building.setup(self)
	_ferry.draw.connect(house.draw_ferry.bind(_ferry))
	desk_front.draw.connect(house.draw_counter_front.bind(desk_front))
	fixtures.draw.connect(_fit)
	marks.draw.connect(_symbols)
	stage.add_child(details)
	stage.move_child(details,building.get_index())
	stage.add_child(_cutaway)
	stage.move_child(_cutaway,building.get_index())
	details.draw.connect(func(): preload("res://world/threshold.gd").draw(details,self))

	_vignette = _pool([Color.TRANSPARENT,Color("07090c13"),Color("020408ca")])
	_bloom = _pool([Color.WHITE,Color("ffffff4a"),Color("ffffff00")])
	player.setup("player")
	guest.setup("customer")
	for patrol in watchers: patrol.setup("patrol")
	refresh(true)

func refresh(reset := false) -> void:
	if reset: _clear_insert()
	var scheme:=preload("res://world/scene_light.gd").pick(s)
	if not is_same(light_scheme,scheme):
		light_scheme=scheme
		var sky:Color=scheme.ambient
		var lamp:Color=scheme.lamp
		_grade.set_shader_parameter("sky",Vector3(sky.r,sky.g,sky.b))
		_grade.set_shader_parameter("warm",Vector3(lamp.r,lamp.g,lamp.b))
		_grade.set_shader_parameter("exposure",scheme.exposure)
		_grade.set_shader_parameter("saturation",scheme.saturation)
	var place: String = s.harbor.area if s.away() else "shop"
	if _place != place:
		cross_guard=""
		if s.flow.modern and place=="shop" and _place!="": quiet=false
		if _place!="":
			_fade = 0.30
			_blend = 0.0
		_place = place
		reset = true
	street.visible = _place=="street"
	pier.visible = _place=="pier"
	house.visible = not street.visible and not pier.visible
	fixtures.visible = house.visible
	desk_front.visible = house.visible
	passage.enter(self,reset)
	if reset:
		reach = 0.0
		_ladder_glint=0.
		at_desk = not s.away() and s.level == 1 and absf(s.feet.x-Places.SHOP.till[0])<50
		cancel_walk()
		stair = 0
		stair_depth = 0.0
		vertical_kind=""
		landing_impact=0.
		vertical_choice=""
		vertical_progress=0.
		stair_phase = ""
		# 同层只换局部原点，保留相机相对脚点的距离、运动速度和当前步相。
		if passage.continuous:
			lens.shift(self,player.position.x-s.feet.x)
		player.position = s.feet
		if s.flow.stage=="walk" and not s.flow.flags.has("lost"): facing=1
		player.pose(facing,passage.through and _moving)
		if not passage.continuous:
			_tracked = _focus()
			lens.reset()
	places = Places.get_map(s)
	if s.flow.modern: preload("res://world/threshold.gd").places(self)
	bearings.enter(self)
	_objects.clear()
	for id: String in places:
		_objects[id] = Rect2(1495,476,99,141) if id=="pilot" else Places.object_rect(s,id)
		if not _objects[id].has_area():
			_objects[id]=Rect2(places[id][0]-23,765-150*places[id][1]-67,46,65)
	if places.has("sign"): _objects.sign=Rect2(223,498,52,46)
	if places.has("shutter_pull"): _objects.shutter_pull=Rect2(336,511,32,50)
	if places.has("family_print"): _objects.family_print=preload("res://world/west_lane_home.gd").PAPERS
	if places.has("bedside"): _objects.bedside=Rect2(288,351,60,54)
	if s.flow.stage=="intro" and places.has("closet_home"): _objects.closet_home=Rect2(396,354,68,86)
	if places.has("board"): _objects.board=preload("res://world/threshold.gd").BOARD
	if places.has("handbench"):
		# 工位共用一张桌。右端图纸仍可开工坊，摆上桌的家具沿用原来的热区。
		_objects.handbench=Places.OBJECTS.build
		if places.has("build"):
			_objects.handbench=Rect2(511,334,136,129)
			_objects.build=Rect2(647,334,164,129)
		_bench_pin=Vector2(578,389)
		for id:String in _objects:
			if not id.begins_with("unit_") or places[id][1]!=2: continue
			if _objects[id].has_point(_bench_pin) or absf(places[id][0]-_bench_pin.x)<18.:
				# 靠灯处不能摆家具，给鼠标和键盘都留下独立站位。
				_bench_pin=Vector2(624,390)
				places.handbench[0]=624
				break
	if places.has("store") and not s.away() and not s.inv.built:
		_objects.store = Rect2(places.store[0]-68,685,136,80)
	if reset:
		_focus_id = ""
		_focus_rect = Rect2()
		_focus_opacity = 0
		_arriving = ""
		_hover_id = ""
		_previous_near = ""
		_previous_near = nearby()
		_label_time = 0.0
		_last_cursor = get_global_mouse_position()
	if not places.has(goal) and goal!="":
		cancel_walk()
	if not places.has(_hover_id): _hover_id = ""
	if not places.has(_focus_id):
		_focus_id = ""
		_focus_rect = Rect2()
	weather.setup(s.away(),s.day.hour >= 18,s)
	if street.visible: street.setup(s,weather)
	elif pier.visible: pier.setup(s,weather)
	elif house.visible:
		house.setup(s.away(),s.day.hour >= 18,s,weather,building.opening)
		house._home.has_print=s.pickup.photo_on>0
	_ferry.visible = s.away() and s.harbor.area=="ferry" and not s.harbor.boarded
	details.queue_redraw()
	fixtures.queue_redraw()
	desk_front.queue_redraw()
	_sync()
	machines.sync(self)
	building.sync(self)
	_cutaway.sync(self)

func transitioning() -> bool:
	# 到站与室内近景的遮幕有各自的时长，换景当帧也要计入。
	return visible and (_fade>0. or _curtain.visible)

func at_night_door() -> bool:
	if not s.away() or not s.harbor.roaming or s.harbor.area!="street" or stair: return false
	var trail=s.harbor.trail
	return trail.road.is_empty() and trail.at==trail.HOME and s.harbor._close(s,trail.HOME_X)

func _sync(delta := 0.0) -> void:
	# 从铺门出发和原地续玩都先保护这一步。离开门前范围才解除，等候、开包不算离开。
	if s.away() and s.harbor.roaming and _door_trip!=s.run.get_instance_id():
		_door_trip=s.run.get_instance_id()
		still_at_door=at_night_door()
	elif still_at_door and not at_night_door():
		still_at_door=false
	for i in watchers.size():
		var patrol = watchers[i]
		patrol.visible = s.away() and i<s.run.patrols.size() and (not s.run.patrols[i].gone or s.run.patrols[i].delay>0)
		if patrol.visible:
			var state: Dictionary = s.run.patrols[i]
			patrol.position = Vector2(state.x,765-state.floor*150)
			patrol.modulate.a = smoothstep(0,0.50,state.delay) if state.gone else 1.0
			var down:bool=state.get("down",false)
			patrol.pose(state.dir,not down and state.state not in ["rest","alert"])
			if down: patrol.travel("hurt",0.)
			elif state.state=="alert" or state.get("flash",0.)>0: patrol.travel("reach",0.0)
			patrol.update_light(self)
	guest.visit(self,delta)

func blocked_ladder() -> void:
	_ladder_glint=house.VerticalFixtures.GLINT_TIME
	fixtures.queue_redraw()

func _fit() -> void:
	house.draw_fixtures(fixtures,s)
	if _ladder_glint>0.: house.VerticalFixtures.glint(fixtures,_bloom,_ladder_glint)
	# 楼面反光在角色和靴底阴影后面，不用一张光晕盖过衣物。
	var late: bool = s.day.hour>=22
	if not s.away():
		for lamp: Vector3 in Actor.HOME:
			var tint := Color("ffd593",.048 if late else .13)
			fixtures.draw_texture_rect(_bloom,Rect2(lamp.x-84,lamp.y-9,168,13),false,tint)
		if late: fixtures.draw_texture_rect(_bloom,Rect2(827,606,148,12),false,Color("ffbf78",.20))
	elif s.harbor.area in Actor.DESK_LIGHTS:
		var lamp: Array = Actor.DESK_LIGHTS[s.harbor.area]
		var p: Vector3 = lamp[0]
		fixtures.draw_texture_rect(_bloom,Rect2(p.x-76,p.y-9,152,14),false,Color(lamp[1],.16))
	if s.away(): return
	if s.flow.modern:
		if places.has("shelf") and (s.flow.stage=="trading" or s.flow.flags.has("shelf")):
			preload("res://world/facilities.gd").display_goods(fixtures,s.facilities.sections(s.inv),Rect2(718,501,94,104))
		return
	var displayed: Array = s.inv.list_at("shelf")
	for i in mini(displayed.size(),9):
		var p := Vector2(721+27*(i%3),503+24*floori(i/3.0))
		preload("res://ui/icons.gd").draw_item(fixtures,displayed[i].kind,Rect2(p,Vector2(24,24)))

func stairs(dir: int, choice:="") -> void:
	if s.run.carrying(): return
	if stair or dir not in [-1,1]: return
	if s.flow.modern and s.flow.stage=="walk": return
	if not s.flow.floor_open(s,s.level+dir): return
	if pier.visible or (s.away() and (s.run.slip>0 or s.run.shaken>0)): return
	if street.visible:
		if s.harbor.roaming:
			if not s.harbor.trail.road.is_empty():
				if not stair and dir==s.harbor.TrailRun.Decks.change(s):
					vertical_choice="normal"
					goal=""
					destination=s.level+dir
				return
			var section:Dictionary=s.harbor.TrailRun.Layout.sections[s.harbor.trail.at]
			if s.level+dir<section.base or s.level+dir>section.top: return
			if choice=="drop" and (dir!=-1 or not section.has("drop")): return
		elif s.level+dir not in [1,2]: return
	if not stair and s.level + dir in range(4):
		vertical_choice=choice
		goal = ""
		destination = s.level + dir

func guide() -> String:
	if s.away() and s.harbor.roaming and street.visible:
		for key in places:
			if key.begins_with("trail_box_") and s.inv.list_at(key): return key
		if places.has("path_site"): return "path_site"
		return "exit" if places.has("exit") else ""
	if s.flow.modern:
		var guide_id:String=preload("res://world/threshold.gd").guide(s)
		if places.has(guide_id) or s.flow.guiding(s): return guide_id
	if s.away():
		if s.flow.modern and s.harbor.marked!="":
			var next:String=s.harbor.next_gate(s)
			if places.has(next): return next
		if pier.visible: return "sail" if s.run.remaining>=90 else "to_street"
		if not s.run.untimed and s.run.remaining < 90: return "exit"
		if street.visible:
			if s.harbor.marked!="" and places.has("to_"+s.harbor.marked): return "to_"+s.harbor.marked
			if places.has("shore") and not s.inv.list_at("shore").is_empty(): return "shore"
			if places.has("boat"): return "boat"
			for key: String in s.harbor.STREET_DOORS:
				if not places.has("to_"+key): continue
				if not s.harbor.visited.has(key): return "to_"+key
			return "to_ferry" if s.inv.count_kind("water")==0 or not places.has("to_depot") else "to_depot"
		var home:="exit"
		if s.flow.modern:
			if places.has("shortcut_home"): home="shortcut_home"
			elif places.has("to_street"): home="to_street"
			else:
				var path:Array=s.harbor.path_to(s,s.harbor.area,"street")
				if path.size()>1: home="via_"+path[1]
		if Places.City.SITES.has(s.harbor.area):
			var stock: String = Places.City.SITES[s.harbor.area].room
			if not s.inv.list_at(stock).is_empty(): return stock
			if not Places.City.available(s) or (s.harbor.area=="fringe" and s.harbor.searched.has("relay_lit")):
				return home
			return "district_event"
		for id in ["shipment","cold","tools","unload","office","sealed","fridge","tank","galley","manifest","locker"]:
			if places.has(id) and not s.inv.list_at(id).is_empty(): return id
		return home
	if s.day.hour >= 22: return "bed"
	if s.day.hour >= 18: return "door"
	if s.day.shop == "open": return "till"
	if s.inv.count_kind("wood") >= 2 and s.inv.count_kind("screw") >= 2:
		return "build"
	if s.day.shop == "fresh": return "till"
	return ""

func nearby() -> String:
	if stair or (s.away() and (s.run.shaken>0 or s.run.slip>0)): return ""
	var closest := ""
	var best := INF
	var old := INF
	for k: String in places:
		var a: Array = places[k]
		if a[1]!=s.level: continue
		var delta: float = a[0]-player.position.x
		# The counter is several steps long. During setup all of the visible
		# worktop accepts the installation action, including the clock end.
		if k=="till" and not s.away() and s.flow.stage=="setup" and not s.flow.flags.has("till"):
			delta=clampf(player.position.x,448.,702.)-player.position.x
		if k=="family_print" and absf(delta)>24.: continue
		if k in ["handbench","build"] and places.has("handbench"):
			var desk:Rect2=_objects[k]
			if player.position.x<desk.position.x or player.position.x>=desk.end.x: continue
		elif absf(delta)>(78 if s.flow.stage=="intro" and k in ["bedside","closet_home"] else 47): continue
		if k==_arriving or k==goal: return k
		if k==_hover_id and active: return k
		var distance := absf(delta)+(2.0 if delta*facing<0 else 0.0)
		if k==_previous_near: old=distance
		if distance<best:
			closest=k
			best=distance
	if closest!="" and old<=best+8.0: return _previous_near
	return closest

func pin(id: String) -> Vector2:
	if id=="handbench": return _bench_pin
	if id.begins_with("vertical_ferry_"):
		return Vector2(places[id][0]+40,765.-150.*places[id][1]-62)
	if id=="district_event" and s.harbor.area=="fringe":
		# 圆标贴在显示器旁，不挡下方七盏回执灯。
		return _objects[id].get_center()-Vector2(0,22)
	return _objects[id].get_center()

func at_pointer(world_pos: Vector2) -> String:
	var screen := stage.to_global(world_pos)
	if not NightFrame.rect(self).has_point(screen): return ""
	if closeup.visible:
		return closeup.target(screen)
	if ((markers and (not s.away() or s.flow.stage=="walk")) or s.harbor.city.preview!="") and active and _focus_id!="" and places.has(_focus_id) and _focus_rect.has_point(screen):
		return _focus_id
	var best := INF
	var result := ""
	var desk := ""
	for k: String in _objects:
		if lens.in_room and places[k][1]!=3: continue
		var bounds: Rect2 = _objects[k]
		if k in ["handbench","build"] and places.has("handbench"):
			if bounds.has_point(world_pos): desk=k
			continue
		var distance := bounds.get_center().distance_to(world_pos)
		var score := distance-(4.0/stage.scale.x if k==_hover_id else 0.0)
		if score<best and (bounds.has_point(world_pos) or distance<22/stage.scale.x):
			best = score
			result = k
	return result if result!="" else desk

func request(id: String) -> void:
	if s.run.carrying(): return
	if building.opening.scene=="well": return
	if not places.has(id) or (stair and street.visible and s.harbor.roaming): return
	if s.away() and (s.run.shaken>0 or s.run.slip>0): return
	vertical_choice="normal"
	goal = id
	destination = places[id][1]

# 取消的是落脚后的操作。已踏上楼梯时，仍走完这一段，避免停在两层中间。
func cancel_walk() -> void:
	goal=""
	destination=-1
	if not stair: vertical_choice=""

# 到达信号可同步打开面板、换景或排入下一次行走。先取走这一次的意图。
func arrive(id:String) -> void:
	if id=="" or id!=goal: return
	goal=""
	destination=-1
	_arriving=id
	arrived.emit(id)
	_arriving=""

func evade() -> void:
	if not s.away() or stair or not active: return
	var axis := int(Input.is_action_pressed("harbor_right"))-int(Input.is_action_pressed("harbor_left"))
	if not s.run.evade(player.position.x,s.level,axis if axis else facing): return
	cancel_walk()

func navigate(delta: float, axis: int, sneak: bool, mode:=Locomotion.RUN) -> void:
	if s.harbor.roaming and not stair and preload("res://pack/return_load.gd").overload(s):
		cancel_walk()
		_moving=false
		player.pose(facing,false)
		return
	# 先定好本帧的步幅，再让脚步声和两个机位共用实际位移推进的步相。
	var pace:float=preload("res://pack/return_load.gd").pace(s) if s.flow.modern else 1.
	var walk_cycle:float=Actor.CYCLE_PX*(lens.room.SCALE if lens.in_room else 1.)
	if closeup.visible: walk_cycle=closeup.WALK_CYCLE
	var nominal:=Locomotion.cycle(mode,sneak,walk_cycle,85. if closeup.visible else Locomotion.RUN_CYCLE)
	if Locomotion.brisk(s,mode,sneak): nominal=Locomotion.FIELD_CYCLE*walk_cycle/Locomotion.CYCLE
	building.keeper.steps.walking=sneak or mode==Locomotion.WALK
	player.set_cycle(building.keeper.steps,nominal,pace,s.body.thirsty())
	if street.visible:
		var dropping:=vertical_kind=="drop"
		if s.harbor.roaming and not s.harbor.trail.road.is_empty(): s.harbor.trail.Roads.move(self,delta,axis,sneak,mode)
		elif s.harbor.roaming: s.harbor.TrailRun.Layout.move(self,delta,axis,sneak,mode)
		else: StreetWalk.move(self,delta,axis,sneak,mode)
		if dropping and not stair: landing_impact=1.
		return
	var before: Vector2 = player.position
	var track: Vector2 = building.FLAT if s.away() else building.SHOP
	var depth_before := stair_depth
	var movement := stair_phase if stair else "walk"
	if s.away() and not stair and s.run.shaken>0:
		player.pose(facing,false)
		_moving = false
		return
	var dodge: bool = s.away() and s.run.slip>0 and not stair
	if dodge:
		movement = "evade"
		axis = s.run.sway
	if axis:
		cancel_walk()
	var run_speed:=Locomotion.RUN_SPEED*(.47 if closeup.visible else 1.)
	var speed:=Locomotion.travel_speed(s,mode,sneak,walk_cycle,run_speed)*delta*pace
	if dodge: speed = 520.0*minf(delta,s.run.slip)
	if stair:
		facing = -stair
		match stair_phase:
			"in":
				stair_depth = move_toward(stair_depth,1.0,delta/0.22)
				if stair_depth == 1.0: stair_phase = "up" if stair>0 else "down"
			"up","down":
				var landing := Vector2(track.x if stair>0 else track.y,765-(s.level+stair)*150)
				player.position = player.climb(delta,landing,sneak,pace)
				if player.position == landing: stair_phase = "out"
			"out":
				stair_depth = move_toward(stair_depth,0.0,delta/0.22)
				if stair_depth == 0.0:
					s.level += stair
					stair = 0
					stair_phase = ""
	elif axis:
		var edge := 1290
		if s.level == 1:
			if not s.away(): edge = 1500
			elif s.harbor.area=="apartment": edge = 1405
		if pier.visible: player.position.x = clampf(player.position.x+speed*axis,315,1286)
		else: player.position.x = clampf(player.position.x + speed * axis,245,edge)
	elif destination >= 0:
		if destination != s.level:
			var dir := signi(destination-s.level)
			var x := track.y if dir > 0 else track.x
			player.position.x = move_toward(player.position.x,x,speed)
			if player.position.x == x:
				s.feet = player.position
				stair = dir
				stair_phase = "in"
				player.begin_flight(player.position)
		elif goal != "":
			var x := int(places[goal][0])
			player.position.x = move_toward(player.position.x,x,speed)
			if player.position.x == x:
				var id := goal
				s.feet = player.position
				reach = 0.92
				var origin:=_place
				arrive(id)
				# 出楼、换楼、登船的回调已经把演员放到下一张图，不能把
				# 两个局部坐标的差当成一次反向大步，再盖掉出口朝向。
				if origin!="shop" and origin!=_place and s.away(): return
				# 进旧街时已重置朝向，不把走到店门的最后一步带到室外。
				if id=="door" and s.flow.stage=="walk": before=player.position
		else:
			destination = -1
	if not stair:
		s.feet = player.position
	if absf(player.position.x-before.x) > 0.01:
		facing = signi(roundi((player.position.x-before.x)*1000))
	var distance := before.distance_to(player.position)+absf(depth_before-stair_depth)*44.0
	_moving = distance>0.0
	player.pose(facing,distance>0.0)
	if distance>0.0: player.travel(movement,distance,stair_depth)

func camera(amount := 0.0) -> void:
	if closeup.visible:
		if amount != 0:
			zoom = clampf(zoom + amount,0.8,1.3)
			return
		at_desk = false
		_from_center = stage.to_local(CENTER)
		_from_scale = stage.scale.x
		_elapsed = 0.0
		follow = false
		zoom = 1.0
		return
	_from_center = stage.to_local(CENTER)
	_from_scale = stage.scale.x
	_elapsed = 0.0
	if amount == 0:
		follow = not follow
		zoom = 1.0
	else:
		zoom = clampf(zoom+amount,0.8,1.3)
		if zoom>1.01: follow = true

func _focus() -> Vector2:
	return (player.position-Vector2(0,58)).clamp(Vector2(260,245),Vector2(1415,698))

func _transition(delta: float, focused: bool) -> void:
	lens.cut(self,delta,focused)
	passage.cut(self)

func update_view(delta: float, accepts_input: bool) -> void:
	if is_instance_valid(_insert):
		if accepts_input: _insert.advance(delta)
		else: _clear_insert()
	phase += delta
	if _ladder_glint>0.:
		if not places.has("vertical_apartment_2") or s.level!=2 or s.harbor.searched.has("closet"): _ladder_glint=0.
		elif accepts_input: _ladder_glint=maxf(0.,_ladder_glint-delta)
		fixtures.queue_redraw()
	if accepts_input: landing_impact=move_toward(landing_impact,0.,delta/.24)
	if street.visible and s.harbor.roaming:
		street.trail_stage.pose(vertical_kind,vertical_x,vertical_progress,phase)
	if accepts_input and street.visible and s.harbor.roaming:
		street.trail_stage.life_frame(self,delta)
		street.trail_stage.device.frame(delta,player.position,quiet)
	active = accepts_input
	building.opening.tick(self,delta)
	reach = move_toward(reach,0.0,delta*3.4)
	opening_target=""
	if s.flow.guiding(s) and not s.away() and s.flow.report.is_empty():
		var next:=preload("res://world/threshold.gd").guide(s)
		if _objects.has(next): opening_target=next
	_sync(delta)
	var serving:bool=s.flow.modern and (s.trade.serving or closeup.next_visit!="" or closeup.finishing)
	var available: bool = (not s.flow.modern or s.flow.stage=="trading") and not s.away() and s.level==1 and not stair and (player.position.x<620 or (serving and player.position.x<=820)) and machines.picking==""
	if not available:
		at_desk = false
	if available and (goal=="till" or s.trade.serving):
		at_desk = true
	if available and not at_desk and not closeup.visible and absf(player.position.x-Places.SHOP.till[0])<45 and Input.is_action_pressed("harbor_left"):
		at_desk = true
	_transition(delta,available and (at_desk or follow))
	if _placing and machines.picking=="":
		_from_center = stage.to_local(CENTER)
		_from_scale = stage.scale.x
		_elapsed = 0.0
	var placing:bool=machines.picking!=""
	if T.reduced and _placing!=placing: _elapsed=1.0
	_placing = placing
	lens.track(self,delta,accepts_input)
	_finish.visible=not closeup.visible and not lens.in_room
	_capture.visible=_finish.visible
	_night_exposure.sync(self)
	if street.visible and not s.harbor.lines.bells.is_empty(): details.queue_redraw()
	if pier.visible: pier.frame(self,delta)
	if _ferry.visible:
		var pan := stage.to_local(CENTER)-CENTER
		_ferry.position = Vector2(1310,554+1.8*sin(phase*1.7))+pan*0.047
	_update_focus(delta)
	bearings.tick(self,delta)
	machines.sync(self)
	building.sync(self)
	_cutaway.sync(self)
	marks.queue_redraw()

func _update_focus(delta: float) -> void:
	var here := nearby()
	if here!="district_event" or not active: s.harbor.city.cancel()
	if here!=_previous_near:
		_previous_near = here
		if not s.away(): _label_time = 2.2
	else:
		_label_time = maxf(0,_label_time-delta)
	var on_board:=_hover_id=="board"
	var cursor := get_global_mouse_position()
	if cursor.distance_squared_to(_last_cursor)>1.0:
		_last_cursor = cursor
		_hover_id = at_pointer(stage.to_local(cursor)) if active else ""
	elif _hover_id!="" and (not active or at_pointer(stage.to_local(cursor))!=_hover_id):
		_hover_id = ""
	var target := ""
	if active and s.away() and s.harbor.city.preview!="":
		target="district_event"
	elif active and markers and s.flow.stage=="walk" and destination<0 and building.opening.scene=="":
		target=s.flow.guide(s)
	elif active and not s.away() and markers and not closeup.visible and not _placing:
		target = _hover_id if _hover_id!="" else goal
		if target=="" and destination<0:
			if here=="family_print": target=here
			elif s.flow.guiding(s) and building.opening.scene=="":
				target=opening_target
			elif _label_time>0 and (here!="door" or not s.flow.modern or s.day.raid=="fresh"): target=here
		if not _objects.has(target) or (target!=opening_target and not _on_screen(pin(target))): target=""
	if on_board!=(_hover_id=="board"): details.queue_redraw()
	if _focus_id!=target:
		_focus_rect=Rect2()
		if not T.reduced and target=="" and active and not s.away() and markers and _objects.has(_focus_id) and _on_screen(pin(_focus_id)):
			_focus_opacity=maxf(0.0,_focus_opacity-delta*10.0)
			if _focus_opacity>0: return
		_focus_id=target
		_focus_opacity=0.0
		_focus_side=-1 if target!="" and pin(target).x<player.position.x else 1
	if target!="": _focus_opacity=1.0 if T.reduced else minf(1.0,_focus_opacity+delta*10.0)

func _on_screen(point: Vector2) -> bool:
	return NightFrame.rect(self).grow(-10.).has_point(stage.to_global(point))

func night_door_lit() -> bool:
	return s.flow.modern and s.flow.stage=="trading" and not s.away() and places.has("door") and s.day.raid=="fresh" and s.flow.can_leave(s)==""

# 歇业牌说的是生意。门把和门槛上另留一盏能照着出去的灯。
func door_light(c:Node2D,handle:Vector2,sill:Vector2,width:float,ring:bool) -> void:
	var warm:=Color("ffd493")
	var span:=Vector2(width,width*1.14)
	c.draw_texture_rect(_bloom,Rect2(handle-span*.5,span),false,Color(warm,.63 if _hover_id=="door" else .44))
	c.draw_texture_rect(_bloom,Rect2(handle-span*.15,span*.3),false,Color("fff0c1",.68))
	c.draw_texture_rect(_bloom,Rect2(sill-Vector2(width*.6,width*.06),Vector2(width*1.2,width*.12)),false,Color(warm,.47))
	if ring:
		c.draw_set_transform(handle,0,Vector2.ONE/stage.scale.x if c==marks else Vector2.ONE)
		c.draw_arc(Vector2.ZERO,8,-1.85,3.45,32,Color("040608bb"),4.5,true)
		c.draw_arc(Vector2.ZERO,8,-1.85,3.45,32,T.FOCUS,1.75,true)
		c.draw_set_transform(Vector2.ZERO)

func _pool(colors: PackedColorArray) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = colors
	g.offsets = PackedFloat32Array([0.0,0.48,1.0])
	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5,0.5)
	tex.fill_to = Vector2(1.0,0.5)
	return tex

func _atmosphere() -> void:
	var strength := smoothstep(1.0,1.85,stage.scale.x)
	var view:Rect2=stage.get_global_transform().affine_inverse()*NightFrame.rect(self)
	if not s.away():
		var late: bool = s.day.hour>=22
		var lamps := [Vector2(906,516),Vector2(1031,498)] if late else [Vector2(364,235),Vector2(718,241),Vector2(752,370),Vector2(609,495)]
		for lamp: Vector2 in lamps:
			marks.draw_texture_rect(_bloom,Rect2(lamp-Vector2(91,50),Vector2(182,155)),false,
				Color("ffd294",0.16 if late else (0.05+0.075*strength)))
	var sky := Color("b1d8f3",strength*(.067-.039*smoothstep(13.,19.,weather.hour)))
	for pane: Rect2 in house._panes:
		marks.draw_texture_rect(_bloom,pane.grow_individual(26,18,26,38),false,sky)
	marks.draw_texture_rect(_vignette,view.grow_individual(view.size.x*0.15,view.size.y*0.10,
			view.size.x*0.15,view.size.y*0.10),false,Color(1,1,1,0.57+0.43*strength))

func _symbols() -> void:
	building.opening.foreground(marks,self)
	Cutaway.foreground(marks,self)
	preload("res://world/local_light.gd").draw(self)
	var floor_focus: float = (765.0-player.position.y)/150.0
	var emphasis := smoothstep(1.0,1.85,stage.scale.x)
	if house.visible and not lens.in_room:
		var lit:=opening_target if active and markers and destination<0 and not stair and building.opening.scene=="" else ""
		for i in 4:
			var shade := smoothstep(0.0,1.0,absf(i-floor_focus))
			if stair and i in [s.level,s.level+stair]: shade*=1.-.78*stair_depth
			if lit!="" and places.has(lit) and places[lit][1]==i: shade*=.32
			if shade>0.0:
				var dim:=.65 if s.away() and s.flow.modern else .44
				if s.harbor.roaming and absf(i-floor_focus)<=1.: dim=.39 if not T.deep else .50
				marks.draw_rect(Rect2(218,617-150*i,1094,150),Color("05080b",(.17+dim*emphasis)*shade))
		_atmosphere()
		if lit in ["sign","door","bed"] and _objects.has(lit):
			var area:Rect2=_objects[lit]
			var light:=Color("ffda93",.47 if _hover_id==lit else .29)
			marks.draw_texture_rect(_bloom,area.grow(37),false,light)
			if lit=="sign" and s.flow.stage=="setup":
				for x in [234.,264.]:
					marks.draw_texture_rect(_bloom,Rect2(x-13,490,26,23),false,Color("ffda93",.51))
			else:
				marks.draw_texture_rect(_bloom,Rect2(area.position.x-17,area.end.y-7,area.size.x+34,13),false,light)
	_focus_rect = Rect2()
	if not active or closeup.visible: return
	if s.away():
		if s.flow.stage=="walk":
			_old_street()
			return
		if s.harbor.city.preview!="" and nearby()=="district_event":
			_offer()
			return
		if s.run.exit_time>0 and _objects.has("exit"):
			var at := pin("exit")
			if not _on_screen(at): return
			var progress := clampf(s.run.exit_time/s.run.HOLD,0,1)
			# 进度在门框上，避开站在门心的角色。H 不隐藏计时。
			var nudge := Vector2(-43 if s.run.exit_x>800 else 43,-14)
			marks.draw_set_transform(at,0,Vector2.ONE/stage.scale.x)
			marks.draw_circle(nudge,24,Color("080b0c99"),true,-1,true)
			marks.draw_arc(nudge,21,0,TAU,64,Color(CHALK,0.35),2.5,true)
			marks.draw_arc(nudge,21,-PI/2,TAU*progress-PI/2,64,CHALK,3.5,true)
			marks.draw_line(nudge+Vector2(0,-26),nudge+Vector2(0,-17),CHALK,2.5,true)
			marks.draw_set_transform(Vector2.ZERO,0)
			return
		if s.harbor.roaming: bearings.draw(self)
		elif not stair and not s.flow.modern: _encounter()
		return
	if not markers: return
	var here := nearby()
	var id := _focus_id
	if night_door_lit() and not stair and destination<0:
		door_light(marks,pin("door"),Vector2(302,614),93.,id!="door")
	if places.has("handbench") and s.level==2 and not stair and destination<0 and id!="handbench" and here!="handbench":
		marks.draw_set_transform(_bench_pin,0,Vector2.ONE/stage.scale.x)
		marks.draw_arc(Vector2.ZERO,7,-1.85,3.45,32,Color("040608bb"),4.5,true)
		marks.draw_arc(Vector2.ZERO,7,-1.85,3.45,32,T.FOCUS,1.65,true)
		marks.draw_set_transform(Vector2.ZERO)
	if id=="" or not places.has(id) or id==grip_label: return
	if s.market.flags.get("prologue",false) and id in ["book","till","stairs_down","bed"]: return
	var pos := pin(id)
	if id=="bedside": pos.y-=15.
	if not _on_screen(pos) and id!=opening_target: return
	var close_by := id==here and destination<0
	var tint := Color(T.FOCUS,_focus_opacity)
	var face := stage.to_global(player.position-Vector2(0,92))
	var screen := stage.to_global(pos)
	if id=="closet_home" and absf(pos.x-player.position.x)<31.:
		pos.x=player.position.x+38.
	elif screen.distance_to(face)<46.0:
		pos.x+=_focus_side*44.0/stage.scale.x
	if id==opening_target and destination<0 and not stair and building.opening.scene=="":
		_opening_hint(id,pos,tint)
		return
	marks.draw_set_transform(pos,0,Vector2.ONE/stage.scale.x)
	marks.draw_arc(Vector2.ZERO,7,-1.85,3.45,32,Color("040608",0.65*_focus_opacity),4.5,true)
	marks.draw_arc(Vector2.ZERO,7,-1.85,3.45,32,tint,1.65,true)
	marks.draw_set_transform(Vector2.ZERO,0)
	if not close_by: return
	var label := _verb(id)
	if label!="": _caption(pos,label,tint,Keys.label(KEY_E) if show_keys else "")

func _opening_hint(id:String,at:Vector2,tint:Color) -> void:
	var action:=preload("res://world/threshold.gd").approach(self,id)
	if action[0]=="": return
	var screen:=stage.to_global(at)
	var anchor:=screen.clamp(Vector2(75,162),Vector2(1525,708))
	marks.draw_set_transform(stage.to_local(anchor),0,Vector2.ONE/stage.scale.x)
	if screen.distance_to(anchor)>12.:
		var d:=anchor.direction_to(screen)
		var arm:=d.orthogonal()*6.
		marks.draw_polyline(PackedVector2Array([arm-d*5.,d*4.,-arm-d*5.]),tint,3.,true)
	else:
		marks.draw_arc(Vector2.ZERO,7,-1.85,3.45,32,Color("040608bb"),4.5,true)
		marks.draw_arc(Vector2.ZERO,7,-1.85,3.45,32,tint,1.65,true)
	marks.draw_set_transform(Vector2.ZERO,0)
	_caption(stage.to_local(anchor),action[0],tint,Keys.label(action[1]) if show_keys else "")

func _old_street() -> void:
	if building.opening.scene!="" or transitioning(): return
	var id:=preload("res://world/threshold.gd").guide(s)
	if not _objects.has(id): return
	var at:=Vector2(231,554) if id=="exit" else pin(id)-Vector2(0,16)
	var tint:=Color("afffe2") if id=="exit" else T.FOCUS
	if id=="exit": street._glow(marks,at,159,130,Color(tint,.46))
	street._glow(marks,at,103,78,Color(tint,.36))
	street._glow(marks,Vector2(at.x,613),119,14,Color(tint,.45))
	if not markers or destination>=0: return
	_opening_hint(id,at,tint)

func _offer() -> void:
	var rows: PackedStringArray = s.harbor.city.preview.split("\n")
	var px := T.px(T.BODY)
	var height := float(rows.size()*(px+14)+106)
	var width := 456.
	for row in rows: width=maxf(width,T.FONT.get_string_size(row,0,-1,px).x+82)
	var panel := Rect2(800-width*.5,843-height,width,height)
	var verb := "买下" if s.harbor.area=="subway" else "接单"
	verb=Keys.hint(KEY_E,verb,show_keys)
	_focus_rect=Rect2(panel.end.x-270,panel.end.y-76,246,62)
	_focus_id="district_event"
	marks.draw_set_transform(stage.to_local(panel.position),0,Vector2.ONE/stage.scale.x)
	T.carbon(marks,Rect2(Vector2.ZERO,panel.size),0.98 if deep_ink else 0.92)
	for n in rows.size():
		T.text(marks,rows[n],36,px+19+n*(px+14),px,T.SOFT if n==0 else CHALK)
	var action:=T.px(T.ACTION)
	var act_width:=T.FONT.get_string_size(verb,0,-1,action).x
	T.pointer(marks,Vector2(width-51-act_width,height-45),T.FOCUS,4.2)
	T.text(marks,verb,width-40-act_width,height-45+action*.35,action,T.FOCUS)
	marks.draw_set_transform(Vector2.ZERO,0)

func _verb(id: String, _locked:=false, _empty:=false) -> String:
	if s.flow.modern:
		if not s.away() and s.flow.stage=="trading" and id in ["kitchen","shelf"]: return places[id][2]
		match id:
			"family_print": return "看合照和住院单" if s.pickup.photo_on>0 else "翻看住院单"
			"bedside": return "拿起手机"
			"closet_home":
				if s.flow.stage=="intro": return "背上旧包"
			"door": return "出门" if s.flow.can_leave(s)=="" else "临街门"
			"counter_phone": return "拨号"
			"clock": return "查看目标"
			"sign": return "挂上" if s.flow.stage=="setup" else ("翻牌" if s.day.shop!="closed" else "已打烊")
			"till","shelf":
				if s.flow.stage=="setup" and not s.flow.flags.has(id): return "安装"
				if id=="till" and s.day.shop!="open": return "查货"
	if id=="till":
		if s.day.shop=="open": return "接待"
		return "开门" if s.day.shop=="fresh" else "存根"
	if id=="clock": return "%02d:00" % s.day.hour
	if id=="bed": return "夜结" if s.day.hour==22 else "休息"
	if id=="door": return "出发" if s.day.hour>=18 else "等候"
	if id=="book": return "翻看"
	if id=="stairs_down": return "下楼"
	if id in ["shelf","closet_home","kitchen"]: return "整理"
	if id=="store": return "入仓" if s.inv.built else "建仓"
	if id=="build": return "开工"
	return places[id][2]

func _encounter() -> void:
	var run = s.run
	var foot: Vector2 = player.position
	if run.shaken>0:
		var warmth := minf(1.0,run.shaken*5.0)
		var rect:Rect2=stage.get_global_transform().affine_inverse()*NightFrame.rect(self)
		marks.draw_texture_rect(_vignette,rect,false,Color(0.82,0.19,0.10,warmth))
	if run.rest>0 or run.shaken>0:
		var ready: float = 1.0-run.rest/run.REST
		if run.shaken>0: ready = 1.0-run.shaken/0.26
		marks.draw_set_transform(foot-Vector2(0,4),0,Vector2.ONE/stage.scale.x)
		marks.draw_arc(Vector2.ZERO,27,0,PI*ready,36,T.RUST if run.shaken>0 else T.MINT,2.3,true)
		marks.draw_set_transform(Vector2.ZERO,0.0)
	if run.echo>0:
		var u: float = 1.0-run.echo/run.FADE
		for i in 3:
			var t := maxf(0,u-i*0.17)
			if t>0.0: marks.draw_arc(foot-Vector2(0,64),13+72*t,-PI,PI,68,Color(T.GOLD,0.63*(1-t)),1.3,true)

func _caption(at: Vector2, label: String, tint: Color, key: String) -> void:
	if not _on_screen(at): return
	var px := T.px(21)
	var key_px:=T.px(T.CAPTION)
	var inset:=T.FONT.get_string_size(key,0,-1,key_px).x+13 if key!="" else 0.
	var size := Vector2(T.FONT.get_string_size(label,0,-1,px).x+32+inset,maxf(48,px+20))
	var screen := stage.to_global(at)
	var side := _focus_side
	var gap := 17.
	var face := stage.to_global(player.position-Vector2(0,90))
	var point := Vector2(screen.x+(gap if side>0 else -size.x-gap),screen.y-size.y*.5)
	var panel := Rect2(point,size)
	var body := Rect2(face-Vector2(24,25)*stage.scale.x,Vector2(48,72)*stage.scale.x)
	if not T.SAFE.encloses(panel) or panel.intersects(body):
		var other := Rect2(Vector2(screen.x+(-size.x-gap if side>0 else gap),point.y),size)
		if T.SAFE.encloses(other) and not other.intersects(body):
			panel = other
			_focus_side=-side
		else:
			var under:=maxf(body.end.y+12,screen.y+23)
			panel.position.y=under if under+size.y<=T.SAFE.end.y else minf(body.position.y,screen.y)-size.y-18
			panel.position=panel.position.clamp(T.SAFE.position,T.SAFE.end-size)
	_focus_rect=panel.grow(5)
	var b := panel.position-screen
	marks.draw_set_transform(at,0,Vector2.ONE/stage.scale.x)
	if deep_ink: T.carbon(marks,Rect2(b,size),tint.a*0.98)
	else: T.shade(marks,Rect2(b,size).grow(18),Vector2(.5,.5),tint.a*0.92)
	if key!="":
		marks.draw_string(T.FONT,b+Vector2(16,size.y*.5+key_px*.36),key,0,-1,key_px,Color(T.SOFT,tint.a))
	marks.draw_string(T.FONT,b+Vector2(16+inset,size.y*.5+px*.36),label,0,-1,px,tint)
	marks.draw_set_transform(Vector2.ZERO,0)
