extends RefCounted
## 走廊用稍有余量的固定机位。人物走出留白再跟随，镜头在楼梯上单独跟踪垂直运动。
var in_room := false
var room
var _still := 0.0
var _last := Vector2.ZERO
var _aim := 0.0
var _night:=preload("res://world/night_framing.gd").new()
var _heading:=0.
var _travelling:=false
var _in_flight:=false
var _landing_x:=INF
var _street_mix := -1.
var _hall_mix := -1.
var _velocity := Vector2.ZERO
var _focus_x := INF
var _protected := []
var _front: Node2D
var _shop
var _dark := 0.0
var _previous := false
var speaker:=""
var _pair:=Vector2.ZERO
var _conversation:=0.
var _wake:=0.
var _enable := true
var _foreground := 0.0
var _texture: GradientTexture2D
var _planes := ShaderMaterial.new()

func reset() -> void:
	_last = Vector2.ZERO
	_street_mix = -1.
	_hall_mix = -1.
	_still = 0.
	_heading=0.
	_travelling=false
	_in_flight=false
	_landing_x=INF
	_conversation=0.
	_wake=0.

# 同一楼层两人对话时给双方留出空间，远处的路人与巡逻不会把镜头拖走。
func _subjects(m, feet: Vector2) -> void:
	_protected.clear()
	_protected.append(feet)
	_focus_x = INF
	if m.stair or m.closeup.visible: return
	if not m.s.away() and m.s.flow.modern and m.s.level==2:
		# 让近处的梁柱避开床头合影，不牵动跟拍中心。
		_protected.append(preload("res://world/west_lane_home.gd").PHOTO)
	var extent := 184. if m.s.harbor.city.preview!="" else 156.
	for row in m.building._actors:
		var person = row.actor
		if not person.visible or absf(person.position.y-feet.y)>8.: continue
		var delta: float = absf(person.position.x-feet.x)
		if delta<282.: _protected.append(person.position)
		if person._role=="patrol" or delta>extent: continue
		_focus_x = (feet.x+person.position.x)*.5
	if m._objects.has(m.goal):
		var point: Vector2 = m.pin(m.goal)
		if absf(point.y-feet.y)<136. and absf(point.x-feet.x)<250.:
			_protected.append(point)
			if is_inf(_focus_x): _focus_x=lerpf(feet.x,point.x,.38)

func shift(m,dx:float) -> void:
	_last.x-=dx
	m._tracked.x-=dx
	if m.follow and m._elapsed<.62: m._from_center.x-=dx
	_pair.x-=dx

# 纵向通路取两端的世界支点。绕梯时演员会绕轴往返，构图只从入口走向出口。
const Routes = preload("res://raid/vertical_routes.gd")

func _landing(m,feet:Vector2) -> float:
	var span:float=Routes.SPAN[m.vertical_kind]
	var u:float=m.vertical_progress if m.stair>0 else 1.-m.vertical_progress
	var anchor:float=m.vertical_x+m.stair*span*(1.-2.*smoothstep(0.,1.,u))
	var lead:=float(m.stair)*minf(span*.45,30.)*(1.-u)
	return anchor-feet.x-lead

func _forward(m,speed:float,distance:float) -> float:
	# 连续移动一小段才移交视线。点一下反向键、在箱子前微调不甩镜头。
	_heading=clampf(_heading+distance,-17.,17.)
	if _heading*speed<=0.: return _aim
	var far:=145. if _night.outside else 97.
	if m.T.reduced: far=48.
	return signf(speed)*minf(far,29.+absf(speed)*.34)

func _track_feet(m, delta: float, accepts: bool) -> void:
	var feet: Vector2 = m.player.position
	var reset := _last==Vector2.ZERO or _last.distance_to(feet)>300.
	var speed := 0. if reset else (feet.x-_last.x)/maxf(.001,delta)
	var walking := absf(speed)>5.
	_still = 0. if walking else _still+delta
	var night:bool=m.s.harbor.roaming and m.s.away()
	if night:
		_night.sample(m,feet)
		# 落脚的最后一小段位移仍属楼梯。停在出口时不应先收回视线又探下去。
		if _in_flight and not m.stair: walking=false
		if m.stair and not _in_flight and m.vertical_kind in Routes.SPAN:
			_landing_x=_night.landing_x(m,m.vertical_x-m.stair*Routes.SPAN[m.vertical_kind])
		elif not m.stair and (walking or not m.follow or not m.auto_zoom): _landing_x=INF
		_in_flight=m.stair!=0
		if walking and not m.stair: _travelling=true
		elif _still>.38 or m.stair: _travelling=false
		if reset or m.stair or _still>.38: _heading=0.
	_last = feet
	_subjects(m,feet)
	var together: bool = not is_inf(_focus_x) and (not walking or m.goal!="")
	var lead := _aim
	var on_path:bool=m.stair!=0 and m.vertical_kind in Routes.SPAN
	if together:
		lead = _focus_x-feet.x
	elif on_path:
		lead=_landing(m,feet)
		if night and not is_inf(_landing_x):
			var crossing:float=m.vertical_progress if m.stair>0 else 1.-m.vertical_progress
			lead=lerpf(lead,_landing_x-feet.x,smoothstep(.28,.96,crossing))
	elif m.stair:
		lead = -m.stair*25.
	elif walking:
		lead = _forward(m,speed,speed*delta) if night else clampf(speed*.30,-101.,101.)
	elif night and not is_inf(_landing_x):
		lead=_landing_x-feet.x
	elif _still>.53 and accepts:
		lead = m.facing*19.
	if reset:
		_aim = lead if together else 0.
		if night and not together: _aim=m.facing*(20. if m.T.reduced else (62. if _night.outside else 30.))
		_velocity = Vector2.ZERO
	else:
		var ease := 6.2 if walking or m.stair or together else 2.9
		var aim:=lerpf(_aim,lead,1.-exp(-delta*ease))
		_aim=move_toward(_aim,aim,delta*345.) if night and not m.stair else aim
	var headroom := 76. if not m.s.away() else 82.
	if m.s.harbor.city.preview!="": headroom=56.
	elif together: headroom=68.
	# 在旋梯中段抵消围绕立柱的摆动，避免横向速度被当成连续折返。
	var cx:=feet.x+_aim
	if on_path and (m.vertical_kind=="spiral" or m.T.reduced):
		cx=m.vertical_x if m.T.reduced else feet.x+lead
	var target := Vector2(clampf(cx,398.,1340.),feet.y-headroom)
	if night:
		var z:float=m.zoom*m.FOLLOW_SCALE if reset or not m.follow else m.stage.scale.x
		target.x=_night.limit_x(cx,z)
		target.y=_night.elevation(m,feet,_establish(m),headroom)
	# 开张前，尽量让人物和能亲手操作的物件同框。楼梯移动沿用跟拍。
	var frame:bool=m.follow and not m.stair and m.destination<0 and m.opening_target in ["door","bed","sign"]
	if frame:
		var point:Vector2=m.pin(m.opening_target)
		_protected.append(point)
		var span:float=620./(m.FOLLOW_SCALE*m.zoom)
		target.x=clampf(clampf(target.x,point.x-span,point.x+span),feet.x-span,feet.x+span)
		if m.places[m.opening_target][1]!=m.s.level:
			var mix:=1.-smoothstep(span,span*2.,absf(feet.x-point.x))
			target.y=lerpf(target.y,475. if m.s.level==2 else 522.,mix)
	if reset:
		m._tracked = target
		return
	# 临界阻尼的解析步进，短促转身时保留留白。上下楼时底板移动不会牵动视线。
	var free := 6. if m.stair or together or frame else 22.
	if night and _night.wing: free=minf(free,13.)
	var error: Vector2 = m._tracked-target
	error.x -= clampf(error.x,-free,free)
	var rate := 13.8 if walking or m.stair else 10.2
	var decay := exp(-rate*delta)
	var change := (_velocity+error*rate)*delta
	m._tracked += (error+change)*decay-error
	_velocity = (_velocity-change*rate)*decay

func _street_shot(m, delta:float, feet:Vector2) -> float:
	if not m.auto_zoom or m.T.reduced or not m.follow or not m.s.harbor.roaming or m.s.harbor.area!="street":
		_street_mix=-1.
		return m.FOLLOW_SCALE
	var distance:float=_night.travel_scale(m,_travelling)
	if m.stair or m.destination>=0 and m.destination!=m.s.level:
		distance=minf(distance,m.FOLLOW_SCALE)
	for enemy in m.s.run.patrols:
		if not enemy.gone and enemy.floor==m.s.level:
			var risk:=1.-smoothstep(260.,465.,absf(feet.x-enemy.x))
			distance=minf(distance,lerpf(m.STREET_SCALE,m.FOLLOW_SCALE,risk))
	# 不因视野边缘进出短促抽动，拉远比推近快。
	if _street_mix<0.: _street_mix=distance
	else: _street_mix=lerpf(_street_mix,distance,1.-exp(-delta*(8. if distance<_street_mix else 3.2)))
	return lerpf(_street_mix,2.03,_establish(m))

# 进门先看剖面，留出第一眼辨认来路的时间。手动取景和减弱动态不做这次推镜。
func _establish(m) -> float:
	# 走过同层内门也延续原景别。只有真正换层、钻过旁门才停一拍看新房间。
	if not m.auto_zoom or not m.follow or m.T.reduced or not m.s.harbor.roaming or m.passage.through or m.passage.continuous: return 0.
	return 1.-smoothstep(.42,1.95,m.bearings.age)

func _hall_shot(m,delta:float) -> float:
	# 跑动与攀梯时留住相邻楼板。停步靠近居民、容器才收近。
	if not m.s.harbor.roaming: return m.FOLLOW_SCALE*1.34
	var close:=1. if not m.stair and _still>.28 and (m.nearby()!="" or not is_inf(_focus_x)) else 0.
	if m.T.reduced: return m.FOLLOW_SCALE
	if _hall_mix<0.: _hall_mix=0.
	_hall_mix=lerpf(_hall_mix,close,1.-exp(-delta*(5. if close==0. else 2.7)))
	return lerpf(lerpf(2.24,2.56,_hall_mix),1.96,_establish(m))

func track(m, delta: float, accepts_input: bool) -> void:
	if not _front:
		_shop = weakref(m)
		_planes.shader=preload("res://world/planes.gdshader")
		m.house.material=_planes
		room = preload("res://world/room.gd").new()
		m.stage.add_child(room)
		room.setup(m)
		_front = Node2D.new()
		m.add_child(_front)
		m.move_child(_front,m.closeup.get_index())
		_front.draw.connect(_draw)
		_texture = m._pool([Color.TRANSPARENT, Color("03060922"), Color("000104fa")])
	var feet: Vector2 = m.player.position
	_track_feet(m,delta,accepts_input)
	m._elapsed = minf(0.62,m._elapsed+delta)
	var t := smoothstep(0.0,0.62,m._elapsed)
	var center: Vector2 = m._tracked if m.follow else m.CENTER
	var chamber: bool = not m.s.away() and m.s.level==3 and not m.stair and m.follow and m.machines.picking=="" and feet.x<(938 if in_room else 922)
	if chamber!=in_room:
		m._fade = 0.24
		in_room = chamber
	room.visible = chamber
	var shot: float = m.zoom * (_street_shot(m,delta,feet) if m.follow else 1.0)
	# 床头特写接住片尾手机所在的左三分之一。按方向键或取手机即可结束。
	if m.auto_zoom and m.follow and not m.T.reduced and m.s.flow.stage=="intro" and not m.s.away() and m.s.level==2:
		_wake=1.-smoothstep(.26,2.64,m.building.opening.seconds) if m.building.opening.scene=="intro" else move_toward(_wake,0.,delta*3.6)
	else: _wake=0.
	if _wake>0.:
		# 先让亮屏和老雷的侧脸占据画面，再带出旧照、背包和房门。
		var detail:=smoothstep(.55,1.,_wake)
		var close:=maxf(shot,lerpf(3.65*m.zoom,minf(7.6,6.9*m.zoom),detail))
		center=center.lerp(Vector2(371.,408.).lerp(Vector2(365.,388.),detail),_wake)
		shot=lerpf(shot,close,_wake)
	if m.follow and m.s.flow.stage=="walk":
		# 清仓这段路让街灯和木箱同框。走过箱子再跟人，保留手动缩放。
		shot=1.88*m.zoom
		center.x=minf(center.x,maxf(560.,feet.x-582./shot))
		center.y=minf(center.y,734.-450./shot)
		if m.auto_zoom and m.building.opening.scene=="well":
			var look:float=m.building.opening.focus()
			center=center.lerp(Vector2(488.,557.),look)
			shot*=1.+.76*look
	if m.s.flow.modern and m.follow and m.auto_zoom and m.s.away() and m.house.visible:
		shot=m.zoom*_hall_shot(m,delta)
	var night:bool=m.s.harbor.roaming and m.s.away()
	if night and not m.follow:
		var wide:=_night.overview()
		center=Vector2(wide.x,wide.y)
		shot=m.zoom*wide.z
	if chamber and m.auto_zoom: shot = maxf(2.38,shot*1.18)
	# 对话沿下沿排字，两人留在画面上方。交谈不改变脚点。
	if not m.follow or not m.auto_zoom or not m.street.visible or m.T.reduced:
		_conversation=0.
	else:
		var talking:bool=speaker!="" and m.places.has(speaker)
		if talking:
			var other:float=643. if speaker=="stall" else m.places[speaker][0]
			_pair=Vector2((feet.x+other)*.5,feet.y-66.)
		_conversation=move_toward(_conversation,float(talking),delta*(2.25 if talking else 2.9))
		if _conversation>0.:
			var blend:=smoothstep(0.,1.,_conversation)
			var two_shot:float=3.05*m.zoom
			center=center.lerp(_pair+Vector2(0.,90.)/two_shot,blend)
			shot=lerpf(shot,two_shot,blend)
	var z := exp(lerpf(log(m._from_scale),log(shot),t))
	if chamber:
		center.y = 225.
		var half_width := minf(room.AREA.size.x*.5,800./z)
		center.x = lerpf(center.x,568.,.49)
		center.x = clampf(center.x,room.AREA.position.x+half_width,room.AREA.end.x-half_width)
		center.x = clampf(center.x,feet.x-half_width+24.,feet.x+half_width-24.)
	center=m._from_center.lerp(center,t)
	if night and m.follow and _conversation==0.:
		center=_night.protect(center,feet,z)
	m.stage.scale = Vector2.ONE*z
	m.stage.position = m.CENTER - center*z
	if chamber: room.sync(m)
	m.weather.position = m.stage.position*0.22
	m.weather.scale = Vector2.ONE*(1+(z-1)*0.22)
	_foreground = smoothstep(1.25,1.88,z)
	_planes.set_shader_parameter("subject",Vector2(feet.x if is_inf(_focus_x) else _focus_x,feet.y-75.))
	_planes.set_shader_parameter("depth",_foreground*(.3 if m.stair else 1.))
	_front.visible = not m.closeup.visible and not m.street.visible and not m.pier.visible and not in_room and _foreground>0 and m.machines.picking==""
	if _front.visible: _front.queue_redraw()

func cut(m, delta: float, focused: bool) -> void:
	# Do not dissolve one actor into another. The doorway briefly occludes the cut.
	if focused!=_previous and _enable:
		_dark = 0.27
	_previous = focused
	_enable = true
	if m.closeup.visible and not focused and m.closeup.view:
		m.closeup.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	m.closeup.update_stage(m,delta,focused)
	m._blend = float(focused)
	m.closeup.modulate.a = 1.0
	m.stage.visible = not focused
	m.weather.visible = not focused
	m._fade = maxf(0,m._fade-delta)
	_dark = maxf(0,_dark-delta)
	m._curtain.visible = m._fade>0 or _dark>0
	m._curtain.modulate.a = maxf(smoothstep(0,0.30,m._fade),0.82*smoothstep(0,0.27,_dark))

func _clearance(m, x: float, radius: float) -> float:
	var distance := INF
	for p: Vector2 in _protected:
		distance = minf(distance,absf(m.stage.position.x+p.x*m.stage.scale.x-x))
	return smoothstep(radius,radius+145.,distance)

func _draw() -> void:
	var m = _shop.get_ref()
	if not m: return
	var c := _front
	var z: float = m.stage.scale.x
	var feet: Vector2 = m.stage.position + m.player.position*z
	var floor_y := feet.y
	var weight: float = _foreground*(1.-smoothstep(.0,.88,m.stair_depth))
	var shadow := Color("03070b",0.82*weight)
	# Close ceiling and floor silhouettes move faster than the main plane.
	var x: float = 800+(m.stage.position.x-800)*1.29
	var pitch := 688.0*z*1.29
	var edge := floor_y + 12.0
	var head := floor_y-151.0*z
	var left: float = m.stage.position.x+218.*z
	var right: float = m.stage.position.x+1312.*z
	var screen:=preload("res://world/night_frame.gd").rect(m)
	c.draw_texture_rect(_texture,screen.grow_individual(87,14,87,14),false,Color(1,1,1,0.52*weight))
	for i in range(floori((screen.position.x-400.)/pitch),ceili((screen.end.x+400.)/pitch)):
		var post := fposmod(x+pitch*0.43,pitch) + i*pitch
		if post>right or post<left: continue
		var fade := _clearance(m,post,84.)
		fade*=smoothstep(0.,143.,minf(right-post,post-left))
		var tint := Color(shadow,shadow.a*fade)
		c.draw_rect(Rect2(post-15,head-4,29,edge-head+4),Color(tint,tint.a*.25))
		c.draw_rect(Rect2(post-11,head-4,21,edge-head+4),tint)
		c.draw_rect(Rect2(post-9,head+16,1.6,edge-head-37),Color("353230",tint.a*.36))
		c.draw_rect(Rect2(post-17,head-4,34,24),tint)
		c.draw_rect(Rect2(post-15,edge-28,30,33),tint)
		c.draw_line(Vector2(post,head+63),Vector2(post+84,head+5),tint,12,true)
		for base in [head+10,edge-14]:
			for sign_id in [-1.,1.]:
				c.draw_circle(Vector2(post+sign_id*6.,base),2.7,Color("574d41",tint.a*.32),true,-1.,true)
		var wires := PackedVector2Array()
		for n in 33:
			var u := n/32.0
			wires.append(Vector2(post+u*minf(right-post,437.),head+4+115*u*(1-u)))
		c.draw_polyline(wires,tint,3,true)
		for n in 2:
			var bx := post-220.+n*122.
			var alpha := weight*_clearance(m,bx+62,112.)*smoothstep(-4.,108.,bx-left)
			if alpha<.01: continue
			var h := 72. if n==0 else 55.
			var source := Rect2(981,394,142,73)
			var art: Texture2D = m.house.SHOP
			if m.s.away() and n==0:
				source=m.street.CARGO
				art=m.street.QUAY
				h=98.
			c.draw_texture_rect_region(art,Rect2(bx,edge-h,126,h),source,Color("424958",alpha))
