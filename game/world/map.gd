extends Node2D

signal arrived(id: String)

const Places = preload("res://world/locations.gd")
const StreetWalk = preload("res://raid/street_walk.gd")
const Actor = preload("res://world/actor.gd")
const T = preload("res://ui/theme.gd")
const CENTER := Vector2(800,450)
const FOLLOW_SCALE := 2.32
const GOLD := T.GOLD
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
var show_keys := true
var large_type := false
var deep_ink := false
var follow := true
var auto_zoom := true
var zoom := 1.0
var quiet := false
var active := true
var phase := 0.0
var _prev_seller := false
var _from_center := CENTER
var _from_scale := 1.0
var _elapsed := 1.0
var _blend := 0.0
var lens = preload("res://world/lens.gd").new()
var _curtain := ColorRect.new()
var _place := ""
var _fade := 0.0
var _tracked := CENTER
var _moving := false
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

func setup(session) -> void:
	s = session
	add_child(weather)
	add_child(stage)
	add_child(closeup)
	closeup.hide()
	marks.z_index = 1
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
	_vignette = _pool([Color.TRANSPARENT,Color("07090c13"),Color("020408ca")])
	_bloom = _pool([Color.WHITE,Color("ffffff4a"),Color("ffffff00")])
	player.setup("player")
	guest.setup("customer")
	for patrol in watchers: patrol.setup("patrol")
	refresh(true)

func refresh(reset := false) -> void:
	var place: String = s.harbor.area if s.away() else "shop"
	if _place != place:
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
	if reset:
		reach = 0.0
		at_desk = not s.away() and s.level == 1 and absf(s.feet.x-Places.SHOP.till[0])<50
		goal = ""
		stair = 0
		stair_depth = 0.0
		stair_phase = ""
		destination = -1
		player.position = s.feet
		player.pose(facing,false)
		_tracked = _focus()
	places = Places.get_map(s)
	_objects.clear()
	for id: String in places:
		_objects[id] = Places.object_rect(s,id)
	if not s.away() and not s.inv.built:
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
		goal = ""
		destination = -1
	if not places.has(_hover_id): _hover_id = ""
	if not places.has(_focus_id):
		_focus_id = ""
		_focus_rect = Rect2()
	weather.setup(s.away(),s.day.hour >= 18,s)
	if street.visible: street.setup(s)
	elif pier.visible: pier.setup(s)
	elif house.visible: house.setup(s.away(),s.day.hour >= 18,s)
	_ferry.visible = s.away() and s.harbor.area=="ferry" and not s.harbor.boarded
	fixtures.queue_redraw()
	desk_front.queue_redraw()
	_sync()
	machines.sync(self)
	building.sync(self)

func _sync() -> void:
	player.update_light(self)
	for i in watchers.size():
		var patrol = watchers[i]
		patrol.visible = s.away() and i<s.run.patrols.size() and (not s.run.patrols[i].gone or s.run.patrols[i].delay>0)
		if patrol.visible:
			var state: Dictionary = s.run.patrols[i]
			patrol.position = Vector2(state.x,765-state.floor*150)
			patrol.modulate.a = smoothstep(0,0.50,state.delay) if state.gone else 1.0
			patrol.pose(state.dir,state.state not in ["rest","alert"])
			if state.state=="alert": patrol.travel("reach",0.0)
			patrol.update_light(self)
	guest.visible = s.day.shop == "open"
	if guest.visible:
		guest.position = Vector2(435,615)
		if guest.has_method("identity"): guest.identity(s.trade.current().get("id",""))
		var who := bool(s.trade.current().get("seller",false))
		if _prev_seller != who:
			guest.setup("trader" if who else "customer")
		_prev_seller = who
		guest.update_light(self)

func _fit() -> void:
	house.draw_fixtures(fixtures,s)
	if s.away(): return
	var displayed: Array = s.inv.list_at("shelf")
	for i in mini(displayed.size(),9):
		var p := Vector2(721+27*(i%3),503+24*floori(i/3.0))
		preload("res://ui/icons.gd").draw_item(fixtures,displayed[i].kind,Rect2(p,Vector2(24,24)))

func stairs(dir: int) -> void:
	if pier.visible or (s.away() and (s.run.slip>0 or s.run.shaken>0)): return
	if street.visible and s.level+dir not in [1,2]: return
	if not stair and s.level + dir in range(4):
		goal = ""
		destination = s.level + dir

func guide() -> String:
	if s.away():
		if pier.visible: return "sail" if s.run.remaining>=90 else "to_street"
		if s.run.remaining < 90: return "exit"
		if street.visible:
			if places.has("shore") and not s.inv.list_at("shore").is_empty(): return "shore"
			if places.has("boat"): return "boat"
			for key: String in s.harbor.STREET_DOORS:
				if not s.harbor.visited.has(key): return "to_"+key
			return "to_ferry" if s.inv.count_kind("water")==0 else "to_depot"
		for id in ["shipment","cold","tools","unload","office","sealed","fridge","tank","galley","manifest","locker"]:
			if places.has(id) and not s.inv.list_at(id).is_empty(): return id
		return "exit"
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
		if absf(delta)>47: continue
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
	return _objects[id].get_center()

func at_pointer(world_pos: Vector2) -> String:
	var screen := stage.to_global(world_pos)
	if not Rect2(Vector2.ZERO,CENTER*2).has_point(screen): return ""
	if closeup.visible:
		return closeup.target(screen)
	if markers and active and _focus_id!="" and places.has(_focus_id) and _focus_rect.has_point(screen):
		return _focus_id
	var best := INF
	var result := ""
	for k: String in _objects:
		if lens.in_room and places[k][1]!=3: continue
		var bounds: Rect2 = _objects[k]
		var distance := bounds.get_center().distance_to(world_pos)
		var score := distance-(4.0/stage.scale.x if k==_hover_id else 0.0)
		if score<best and (bounds.has_point(world_pos) or distance<22/stage.scale.x):
			best = score
			result = k
	return result

func request(id: String) -> void:
	if not places.has(id): return
	if s.away() and (s.run.shaken>0 or s.run.slip>0): return
	goal = id
	destination = places[id][1]

func evade() -> void:
	if not s.away() or stair or not active: return
	var axis := int(Input.is_action_pressed("harbor_right"))-int(Input.is_action_pressed("harbor_left"))
	if not s.run.evade(player.position.x,s.level,axis if axis else facing): return
	goal = ""
	destination = -1

func navigate(delta: float, axis: int, sneak: bool) -> void:
	if street.visible:
		StreetWalk.move(self,delta,axis,sneak)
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
		goal = ""
		destination = -1
	var speed := (138.0 if sneak else 332.0) * delta
	if dodge: speed = 520.0*minf(delta,s.run.slip)
	if closeup.visible: speed *= 0.47
	if stair:
		facing = -stair
		match stair_phase:
			"in":
				stair_depth = move_toward(stair_depth,1.0,delta/0.22)
				if stair_depth == 1.0: stair_phase = "up" if stair>0 else "down"
			"up","down":
				var landing := Vector2(track.x if stair>0 else track.y,765-(s.level+stair)*150)
				player.position = player.position.move_toward(landing,minf(speed,288.0*delta))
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
		elif goal != "":
			var x := int(places[goal][0])
			player.position.x = move_toward(player.position.x,x,speed)
			if player.position.x == x:
				var id := goal
				destination = -1
				goal = ""
				s.feet = player.position
				reach = 0.92
				_arriving = id
				arrived.emit(id)
				_arriving = ""
		else:
			destination = -1
	if not stair:
		s.feet = player.position
	if absf(player.position.x-before.x) > 0.01:
		facing = signi(roundi((player.position.x-before.x)*1000))
	var distance := before.distance_to(player.position)+absf(depth_before-stair_depth)*44.0
	_moving = distance>0.0
	player.pose(facing,distance>0.0)
	if distance>0.0: player.travel(movement,distance)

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

func update_view(delta: float, accepts_input: bool) -> void:
	phase += delta
	reach = move_toward(reach,0.0,delta*3.4)
	active = accepts_input
	_sync()
	var available: bool = not s.away() and s.level==1 and not stair and player.position.x<620 and machines.picking==""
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
	_placing = machines.picking!=""
	lens.track(self,delta,accepts_input)
	if pier.visible: pier.frame(self,delta)
	if _ferry.visible:
		var pan := stage.to_local(CENTER)-CENTER
		_ferry.position = Vector2(1310,554+1.8*sin(phase*1.7))+pan*0.047
	_update_focus(delta)
	machines.sync(self)
	building.sync(self)
	marks.queue_redraw()

func _update_focus(delta: float) -> void:
	var here := nearby()
	if here!=_previous_near:
		_previous_near = here
		_label_time = 2.2
	else:
		_label_time = maxf(0,_label_time-delta)
	var cursor := get_global_mouse_position()
	if cursor.distance_squared_to(_last_cursor)>1.0:
		_last_cursor = cursor
		_hover_id = at_pointer(stage.to_local(cursor)) if active else ""
	elif _hover_id!="" and (not active or at_pointer(stage.to_local(cursor))!=_hover_id):
		_hover_id = ""
	var target := ""
	if active and markers and not closeup.visible and not _placing:
		target = _hover_id if _hover_id!="" else goal
		if target=="" and destination<0 and _label_time>0: target=here
		if not _objects.has(target) or not _on_screen(pin(target)): target=""
	if _focus_id!=target:
		_focus_rect=Rect2()
		if target=="" and active and markers and _objects.has(_focus_id) and _on_screen(pin(_focus_id)):
			_focus_opacity=maxf(0.0,_focus_opacity-delta*10.0)
			if _focus_opacity>0: return
		_focus_id=target
		_focus_opacity=0.0
		_focus_side=-1 if target!="" and pin(target).x<player.position.x else 1
	if target!="": _focus_opacity=minf(1.0,_focus_opacity+delta*10.0)

func _on_screen(point: Vector2) -> bool:
	return Rect2(10,10,1580,880).has_point(stage.to_global(point))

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
	var view := Rect2(stage.to_local(Vector2.ZERO),CENTER*2/stage.scale.x)
	if not s.away():
		var late: bool = s.day.hour>=22
		var lamps := [Vector2(906,516),Vector2(1031,498)] if late else [Vector2(343,218),Vector2(754,221),Vector2(765,370),Vector2(606,509)]
		for lamp: Vector2 in lamps:
			marks.draw_texture_rect(_bloom,Rect2(lamp-Vector2(91,50),Vector2(182,155)),false,
				Color("ffd294",0.16 if late else (0.05+0.075*strength)))
	var sky := Color("b1d8f3",strength*(0.05 if s.away() or s.day.hour>=18 else 0.079))
	for glass in [Vector2(614,216),Vector2(1205,214),Vector2(1195,364),Vector2(391,519)]:
		marks.draw_texture_rect(_bloom,Rect2(glass-Vector2(153,74),Vector2(306,150)),false,sky)
	marks.draw_texture_rect(_vignette,view.grow_individual(view.size.x*0.15,view.size.y*0.10,
			view.size.x*0.15,view.size.y*0.10),false,Color(1,1,1,0.57+0.43*strength))

func _symbols() -> void:
	var floor_focus: float = (765.0-player.position.y)/150.0
	var emphasis := smoothstep(1.0,1.85,stage.scale.x)
	if house.visible and not lens.in_room:
		for i in 4:
			var shade := smoothstep(0.0,1.0,absf(i-floor_focus))
			if shade>0.0:
				marks.draw_rect(Rect2(218,617-150*i,1094,149),Color("080c11",(0.17+0.50*emphasis)*shade))
		_atmosphere()
	_focus_rect = Rect2()
	if not active or closeup.visible: return
	if s.away():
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
		if not stair and _encounter(): return
	if not markers: return
	var here := nearby()
	var id := _focus_id
	if street.visible and id=="" and s.level==1 and not stair and destination<0:
		var tide: Vector2 = s.harbor.flood(s.day.day)
		if player.position.x in [tide.x,tide.y]:
			_caption(player.position-Vector2(0,64),"W　上栈桥" if show_keys else "上栈桥",CHALK)
			return
	if id=="" or not places.has(id): return
	if s.market.flags.get("prologue",false) and id in ["book","till","stairs_down","bed"]: return
	var pos := pin(id)
	if not _on_screen(pos): return
	var locked: bool = (id=="trunk" and not s.market.flags.get("trunk",false)) or (id=="locker" and not s.unlocked)
	var empty: bool = s.away() and not locked and not s.case_available(id) and s.inv.dimensions(id)!=Vector2i.ZERO and s.inv.list_at(id).is_empty()
	if id=="shipment" and not s.inv.list_at("freight").is_empty(): empty=false
	var close_by := id==here and destination<0
	var tint := Color(Color("b3b5b0") if empty else CHALK,_focus_opacity)
	var face := stage.to_global(player.position-Vector2(0,92))
	var screen := stage.to_global(pos)
	if screen.distance_to(face)<46.0:
		pos.x+=_focus_side*44.0/stage.scale.x
	marks.draw_set_transform(pos,0,Vector2.ONE/stage.scale.x)
	marks.draw_arc(Vector2.ZERO,7,-1.85,3.45,32,Color("040608",0.65*_focus_opacity),4.5,true)
	marks.draw_arc(Vector2.ZERO,7,-1.85,3.45,32,tint,1.65,true)
	if empty: marks.draw_line(Vector2(-3,0),Vector2(3,0),tint,1.6)
	marks.draw_set_transform(Vector2.ZERO,0)
	if not close_by and not id.begins_with("to_") and id not in ["exit","boat","sail"]: return
	var label := _verb(id,locked,empty)
	if show_keys and close_by and id!="exit": label="E" if label=="" else "E   "+label
	if label!="":
		var actionable := close_by or id==_hover_id or id==goal
		_caption(pos,label,tint,actionable)

func _verb(id: String, locked: bool, empty: bool) -> String:
	if empty: return "空了"
	if locked:
		if id=="trunk": return "开后备箱"
		if s.key_in_bag(): return "开锁"
		if s.skills.knows("pick"): return "撬锁"
		return "上锁"
	if id=="till":
		if s.day.shop=="open": return "接待"
		return "开门" if s.day.shop=="fresh" else "存根"
	if id=="exit": return "停留 2 秒"
	if id=="clock": return "%02d:00" % s.day.hour
	if id=="bed": return "夜结" if s.day.hour==22 else "休息"
	if id=="door": return "出发" if s.day.hour>=18 else "等候"
	if id=="radio": return "调频"
	if id=="book": return "翻看"
	if id=="sail": return "登船"
	if id=="to_street": return "港湾街"
	if id=="stairs_down": return "下楼"
	if id in ["fridge","closet","locker","trunk","tools","cold"] and show_keys: return ""
	return places[id][2]

func _encounter() -> bool:
	var run = s.run
	var foot: Vector2 = player.position
	if run.shaken>0:
		var warmth := minf(1.0,run.shaken*5.0)
		var rect := Rect2(stage.to_local(Vector2.ZERO),CENTER*2/stage.scale.x)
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
		return true
	for actor: Dictionary in run.patrols:
		if actor.gone or actor.floor!=s.level or actor.state=="rest": continue
		var distance := absf(foot.x-actor.x)
		var warning: bool = actor.state in ["alert","rush"]
		var early: bool = run.heads_up>0 and distance<380
		if not early and not warning and (quiet or distance>205 or run.grace>0): continue
		var p := Vector2(actor.x,foot.y-116)
		var tint := T.RUST if warning else GOLD
		if early or warning:
			var u: float = 1.0-actor.delay/run.WINDUP if actor.state=="alert" else 1.0
			marks.draw_set_transform(p,0,Vector2.ONE/stage.scale.x)
			marks.draw_circle(Vector2.ZERO,14,Color("10151acc"))
			marks.draw_arc(Vector2.ZERO,13,-PI/2,-PI/2+TAU*u,42,tint,2.3,true)
			marks.draw_line(Vector2(0,-7),Vector2(0,1),tint,2.5,true)
			marks.draw_circle(Vector2(0,6),1.5,tint)
			marks.draw_set_transform(Vector2.ZERO,0)
		if not markers or run.slip>0: return false
		var warn := "Shift　静步" if show_keys else ""
		if early and not warning: warn = "前方有脚步"
		elif warning and run.rest<=0: warn = "空格　侧闪" if show_keys else ""
		if distance<=125 and run.grace<=0:
			if s.can_echo(): warn = ("Q　" if show_keys else "")+"回声匣　%d" % s.echo_left()
			elif run.health>1: warn = ("Q　" if show_keys else "")+"喝止　体力 −1"
		if warn!="": _caption(foot-Vector2(0,59),warn,tint)
		return warn!=""
	return false

func _caption(at: Vector2, label: String, tint: Color, hit := false) -> void:
	if not _on_screen(at): return
	var px := 30 if large_type else 21
	var size := Vector2(T.FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+26,px+19)
	var screen := stage.to_global(at)
	var side := _focus_side if hit else (1 if screen.x<800 else -1)
	var face := stage.to_global(player.position-Vector2(0,90))
	var point := Vector2(screen.x+(17 if side>0 else -size.x-17),screen.y-size.y*.5)
	var panel := Rect2(point,size)
	var body := Rect2(face-Vector2(22,25),Vector2(44,72))
	if not Rect2(16,12,1568,876).encloses(panel) or panel.intersects(body):
		var other := Rect2(Vector2(screen.x+(-size.x-17 if side>0 else 17),point.y),size)
		if Rect2(16,12,1568,876).encloses(other) and not other.intersects(body):
			panel = other
			if hit: _focus_side=-side
		else:
			panel.position.y+=size.y+16
			panel.position.x=clampf(panel.position.x,16,1584-size.x)
	if not Rect2(0,0,1600,900).encloses(panel): return
	if hit: _focus_rect=panel.grow(5)
	var b := panel.position-screen
	marks.draw_set_transform(at,0,Vector2.ONE/stage.scale.x)
	if deep_ink: T.carbon(marks,Rect2(b,size),tint.a*0.98)
	else: T.shade(marks,Rect2(b,size).grow(18),Vector2(.5,.5),tint.a*0.92)
	marks.draw_string(T.FONT,b+Vector2(13,px+5),label,0,-1,px,tint)
	marks.draw_set_transform(Vector2.ZERO,0)
