extends Node2D
## 地图负责路线与位置。演员只消费本帧移动距离，脚步声和画面使用同一个步相。

signal planted

const Locomotion=preload("res://world/locomotion.gd")
const Walk=preload("res://world/walk_cycle.gd")
const CYCLE_PX := Locomotion.CYCLE
const TREADS := 13
const ASCEND := .185
const DESCEND := .175
const ENTRY := Vector2(305,615)
const DESK := Vector2(435,615)
const City = preload("res://raid/districts.gd")
const Decor = preload("res://world/district_decor.gd")
const HOME := [Vector3(364,315,150),Vector3(718,315,165),Vector3(752,465,203),
	Vector3(609,615,192),Vector3(1253,315,134),Vector3(1253,465,134),Vector3(1253,615,134)]
const DESK_LIGHTS := {
	"club":[Vector3(486,315,146),Color("ffda9f")],
	"subway":[Vector3(626,765,153),Color("ffc389")],
	"depot":[Vector3(687,315,151),Color("ffd49e")],
	"ferry":[Vector3(559,315,154),Color("d3f2ff")]
}

var stride := 0.25
var nominal_cycle := CYCLE_PX
var cycle_px := CYCLE_PX
var _riser := 0.
var _flight_start := Vector2.ZERO
var _flight_time := 0.
var _flight_part := 0.
var _turn_phase := 0.
var _leading_foot := 0.
var _role := "player"
var _guest_id := ""
var picture_id:=""
var _visit_number := 0
var _session := 0
var _phase := "idle"
var _direction := 1
var _last_x := INF
var _rain := false
var _damp := 0.
var _fabric := 0.
var _last_weather := -1.
var _last_day := -1
var _wearer := ""
var _world_id := 0
var _wetness := 0.
var _film := 0.
var _bounce := Vector3.ZERO
var _air := 0.
var _exposed := false
var _mirror := false
var _splash := 0.0
var _cast := 0.0
var _sky := Color.WHITE
var _key := Color.BLACK
var _side := 0.
var _power := 0.
var _window_power := 0.
var _window_offset := 0.
var _window_weight := 0.
var _transmission := 1.

# 工作灯、窗光与脚下投影取同一楼层上的位置，门口和两灯中间平滑交接。
func _lamp(x: float, floor_y: float, radius: float, hue: Color, power: float) -> void:
	var gap := absf(position.y-floor_y)
	if gap>96.: return
	var dx := x-position.x
	var intensity := (1.-smoothstep(8.,radius,absf(dx)))*(1.-smoothstep(1.,96.,gap))*power*_transmission
	_key += hue*intensity
	_side += clampf(dx/59.,-1.,1.)*intensity
	_power += intensity

func _window(x: float, radius: float, strength: float) -> void:
	var dx := x-position.x
	var glow := (1.-smoothstep(radius*.23,radius,absf(dx)))*strength*_transmission
	if glow<=0.: return
	_window_power = maxf(_window_power,glow)
	_window_weight += glow*glow
	_window_offset = lerpf(_window_offset,clampf(dx/135.,-1.,1.),glow*glow/_window_weight)

func _bedroom(m, dusk: float, rain: float) -> void:
	# room.png 在室内特写的世界坐标范围是 (177,-30)..(963,412)。
	# 与窗玻璃着色器共用云层周期、雨量、灯罩和落地光斑的位置。
	var x := (position.x-177.)/786.
	var cloud := sin(m.phase*.33+x*6.)*.055+cos(m.phase*.17)*.08
	var day: float = (1.-dusk)*(.96+cloud-.12*rain)*(.79+.21*m.weather.visibility)
	_sky = Color(.21,.31,.44).lerp(Color(.83,.91,.96),day)
	_window(625.,316.,.22+day*1.08)
	var glow := .81+.31*dusk+.04*sin(1.72*m.phase)
	_lamp(365.,315.,192.,Color(1.,.59,.27),glow)
	_lamp(797.,315.,186.,Color(1.,.68,.34),glow)

func _interior(m, away: bool, dusk: float, rain: float) -> void:
	var late: bool = m.s.day.hour>=22
	_sky = Color(.72,.78,.82).lerp(Color(.50,.61,.73),dusk)
	if late: _sky=Color(.42,.51,.63)
	if away: _sky=Color(.59,.69,.76)
	var power := .25 if away or late else (.85-.39*dusk)*(1.-.22*rain)
	for glass: Rect2 in m.house._panes:
		var at := glass.get_center()
		var delta := absf(position.y-80.-at.y)
		if delta>87.: continue
		_window(at.x,glass.size.x*.68+114.,power*(1.-smoothstep(49.,87.,delta)))
	if not away:
		if m.s.flow.modern:
			var bulb:=preload("res://world/west_lane_home.gd").BULB
			_lamp(bulb.x,465.,163.,Color("ffb35e"),.75 if late else .63)
		for lamp: Vector3 in HOME:
			var strength := .72 if lamp.x<1200. else .38
			if late: strength*=.30
			_lamp(lamp.x,lamp.y,lamp.z,Color(1.,.77,.52),strength)
		if late:
			_lamp(904.,615.,177.,Color(1.,.70,.33),.98)
			_lamp(1031.,615.,114.,Color(1.,.69,.32),.32)
		if m.s.day.shop=="open": _lamp(311.,615.,94.,Color(1.,.76,.47),.26)
		if position.y>655.: _sky=_sky.darkened(.19*smoothstep(655.,760.,position.y))
		return
	var area: String = m.s.harbor.area
	_lamp(m.s.run.exit_x,765.-m.s.run.exit_level*150.,132.,Color(.50,1.,.84),.32)
	if Decor.LIGHTS.has(area):
		for source: Array in Decor.LIGHTS[area]:
			var point: Vector3 = source[0]
			_lamp(point.x,Decor.floor_at(point.y),point.z,source[1],source[2])
	if area in DESK_LIGHTS:
		var lamp: Array = DESK_LIGHTS[area]
		var p: Vector3 = lamp[0]
		var intensity := .30 if area=="depot" and m.s.day.scarce else .91
		_lamp(p.x,p.y,p.z,lamp[1],intensity)
	if area in City.SITES:
		var site: Dictionary = City.SITES[area]
		_lamp(site.stock[0],615.,142.,Decor.tone(area,site.lamp),.56)
		if area not in DESK_LIGHTS:
			_lamp(site.event[0]-40.,765.-site.event[1]*150.,126.,Decor.tone(area,site.lamp),.42)
	elif area=="apartment":
		_lamp(586.,465.,113.,Color("ffb76a") if m.s.broadcast else Color("e97250"),.31)
		_lamp(754.,315.,166.,Color("bfddee"),.27)

func _outside(m, dusk: float, rain: float) -> void:
	var late := smoothstep(18.,21.,m.weather.hour)
	_sky = Color(.76,.83,.89).lerp(Color(.58,.71,.84),dusk).darkened(.09*rain+.08*late)
	_window(position.x+(145. if m.pier.visible else -145.),580.,.79-.08*late+.13*rain)
	if m.street.visible:
		var street = m.street
		if street.trail_stage.visible:
			_sky=_sky.lerp(m.light_scheme.ambient,.52)
			if street.trail_stage.blackout:
				_sky=_sky.darkened(.29)
				_window_power*=.6
			for light in street.trail_stage.lights:
				_lamp(light.x,light.y,light.radius,light.tint,light.power)
			if street.trail_stage.avenue.visible:
				for pane in street.trail_stage.avenue.windows:
					_lamp(pane.x,pane.y,pane.radius,pane.tint,pane.power)
			# 受光按脚下的真实扫光范围，影子仍从灯头的方向投出。
			var device=street.trail_stage.device
			var beam:float=device.illumination(position)
			if beam>0.:
				_key+=device.beam_tint()*beam
				_side+=clampf((device.position.x-position.x)/59.,-1.,1.)*beam
				_power+=beam
			return
		for i in 3:
			var strength:float = street.door_light(i)
			_lamp(street.DOORS[i],615.,152.,street.HUES[i],.82*strength)
		for site in m.s.harbor.lines.bells:
			var lines=m.s.harbor.lines
			if not lines.collected.has(site):
				_lamp(lines.SITES[site].x+lines.REACH,615.,72.,Color("ffc078").lerp(Color("aff2d4"),lines.progress(m.s,site)),.51)
		_lamp(231.,615.,87.,street.SIGNAL,.72)
		if street._boat: _lamp(234.,465.,84.,street.SIGNAL,.65)
		for x in [593.,1137.]: _lamp(x,465.,151.,Color("fdd69f"),.88)
		for area in City.SITES:
			var gate: Vector2 = street.gate_source(area)
			_lamp(gate.x,465.,90.,City.SITES[area].lamp,gate.y)
		var flood: Vector2 = m.s.harbor.flood(m.s.day.day)
		if flood.x>0:
			for x in [flood.x,flood.y]: _lamp(x,615.,88.,Color(1.,.48,.22),.76)
	elif m.pier.visible:
		_lamp(m.pier.LAMP.x,615.,197.,Color(1.,.71,.36),1.05)
		_lamp(m.pier.LAMP.x,615.,466.,Color(1.,.73,.44),.29)
		_lamp(m.pier.BOW.x,615.,216.,Color(1.,.70,.41),.71)
	elif not m.s.away():
		_lamp(1432.,615.,154.,Color(1.,.72,.36),.23+.61*dusk+.12*rain)

func update_light(m) -> void:
	if not visible: return
	var away: bool = m.s.away()
	var backyard: bool = position.x>1314 and (not away or m.s.harbor.area=="apartment")
	var depth: float = m.stair_depth if _role=="player" else 0.
	var dusk := smoothstep(13.,19.,m.weather.hour)
	var rain: float = m.weather.intensity
	var covered:bool=m.street.visible and m.street.trail_stage.visible and m.street.trail_stage.inside
	_exposed = (m.street.visible and not covered) or m.pier.visible or backyard
	_damp = m.weather.rain_at(position) if _exposed else 0.
	_rain = _damp>.03
	# 躲进檐下，雨滴立即停，衣料随温度与风慢慢变干。同帧重绘不能再推进一次。
	var elapsed:float=m.phase-_last_weather
	if _world_id!=m.s.get_instance_id() or _last_day!=m.s.day.day or _wearer!=_guest_id or elapsed<0.:
		_fabric=_damp
		_last_day=m.s.day.day
		_world_id=m.s.get_instance_id()
		_wearer=_guest_id
	elif elapsed>0.:
		var temperature:float=m.weather.temperature if _exposed else m.s.day.temperature
		var dry:float=.055+.094*smoothstep(3.,25.,temperature)
		if _exposed: dry+=absf(m.weather.wind)*.20
		_fabric=lerpf(_fabric,_damp,1.-exp(-elapsed*(2.4 if _damp>_fabric else dry)))
	_last_weather=m.phase
	_wetness = m.weather.wetness if _exposed else 0.
	_film=0.
	if _wetness>.01 and depth<.06 and position.y>613.5:
		var open:=preload("res://world/climate.gd").exposure(m.weather._where,position,m.weather.wind)
		var runoff:=.53 if m.street.visible else (.15 if m.pier.visible else .045)
		_film=_wetness*lerpf(runoff,1.,open)
		if m.pier.visible: _film*=1.-.36*smoothstep(1040.,1080.,position.x)
		elif backyard: _film*=smoothstep(1314.,1332.,position.x)
	_mirror = _film>.012
	_window_power = 0.
	_window_offset = 0.
	_window_weight = 0.
	_key = Color(0.,0.,0.,0.)
	_power = 0.
	_side = 0.
	# 身体穿门时跨越两侧的照明范围，脚点跨过门槛不再使整个人瞬间变色。
	var boundary:bool=(not away or m.s.harbor.area=="apartment") and not m.lens.in_room
	var outdoors:=smoothstep(1292.,1336.,position.x) if boundary else float(_exposed)
	if covered:
		_sky=m.light_scheme.ambient.darkened(.12)
		for light in m.street.trail_stage.lights:
			_lamp(light.x,light.y,light.radius,light.tint,light.power)
	elif outdoors>0. and outdoors<1.:
		_transmission=1.-outdoors
		_interior(m,away,dusk,rain)
		var indoor_sky:=_sky
		_transmission=outdoors
		_outside(m,dusk,rain)
		_sky=indoor_sky.lerp(_sky,outdoors)
		_transmission=1.
	elif _exposed: _outside(m,dusk,rain)
	elif m.lens.in_room and not away: _bedroom(m,dusk,rain)
	else: _interior(m,away,dusk,rain)
	if m.street.visible and m.street.trail_stage.visible and _role=="player" and m.vertical_kind!="":
		# 两层之间，金属踏面和井道侧壁将上口的光反射回衣物，避免半途变黑。
		var reflected:=sin(PI*m.vertical_progress)
		_window(m.vertical_x+96.,275.,.43*reflected)
		_sky=_sky.lightened(.095*reflected)
	if depth>0.: _window(1178.,348.,depth*(.80-.34*dusk))
	var shade := 1.-depth*.11
	_sky *= shade
	_key *= shade/maxf(1.,_power)
	_side /= maxf(.07,_power)
	_cast = -_side*minf(1.,_power)*44.-_window_offset*_window_power*17.
	_window_power *= shade*(.81+.19*m.weather.visibility)
	_air = lerpf(.022*depth,.032+.046*(1.-m.weather.visibility),outdoors)
	if _role!="player": _air+=.011
	# 入射光先照亮地板，再从下方返回人物。积水保留低角度高光，减少粗糙漫反射。
	var albedo:=Color("927052")
	if away: albedo=Color("6b7272") if m.s.harbor.area!="club" else Color("ac7256")
	elif position.y>655.: albedo=Color("545559")
	albedo=albedo.lerp(Color("756953") if m.pier.visible else Color("546977"),outdoors)
	if away:
		albedo=albedo.lerp(m.light_scheme.floor,.78)
		if not m.street.visible:
			_sky=_sky.lerp(m.light_scheme.ambient,.22)
			_key=_key.lerp(_key*m.light_scheme.lamp,.23)*float(m.light_scheme.light)
	var returned:=(_sky*.35+_key*.91+Color(.49,.67,.83)*_window_power*.41)*albedo
	_bounce=Vector3(returned.r,returned.g,returned.b)*(.37-.18*_film)*shade

func illuminate(model,passing:=0.) -> void:
	model.lighting(_sky,_key,_side)
	var blue := Vector4(.59*_window_power,.82*_window_power,_window_power,_window_offset)
	var lead:=float(_role=="player")
	var patrol:=float(_role=="patrol")
	var clarity:=.44+.43*lead+.18*_damp-.23*passing+.14*patrol
	for mat in [model.surface,model.complexion,model.finish]:
		mat.set_shader_parameter("window_light",blue)
		mat.set_shader_parameter("patrol_fill",patrol)
		mat.set_shader_parameter("relief",Vector3(clarity,lead,passing))
		mat.set_shader_parameter("floor_return",Vector4(_bounce.x,_bounce.y,_bounce.z,_film))
		mat.set_shader_parameter("air",_air)
		mat.set_shader_parameter("wet",_damp*.45 if mat==model.complexion else _fabric)
		if _role!="player": mat.set_shader_parameter("visibility",modulate.a)

func _process(delta: float) -> void:
	if _splash>0:
		_splash = maxf(0,_splash-delta)

func setup(role: String) -> void:
	_role = role
	_last_x = INF
	_phase = "idle"
	stride = 0.25

# The projected shop and the register close-up share a visit counter. Waiting
# through a sale still shows the previous visitor crossing the doorway first.
func visit(m,delta: float) -> void:
	var t = m.s.trade
	var g: Dictionary = t.current() if m.s.day.shop=="open" else {}
	var restored: bool = _session!=m.s.get_instance_id()
	if restored or m.s.away():
		_session = m.s.get_instance_id()
		_guest_id = ""
	var leaving: bool = _guest_id!="" and (_guest_id!=g.get("id","") or _visit_number!=t.arrived)
	if t.serving and leaving:
		_guest_id = ""
		leaving = false
	if _guest_id=="" and not g.is_empty():
		setup("trader" if g.seller else "customer")
		_guest_id = g.id
		picture_id=preload("res://world/cast_faces.gd").key(g)
		_visit_number = t.arrived
		position = DESK if t.serving or (restored and t.patience<59.1) else ENTRY
	visible = _guest_id!=""
	if not visible: return
	if t.serving:
		position = DESK
	var target := ENTRY if leaving else DESK
	var distance := position.distance_to(target)
	position = position.move_toward(target,delta*(156. if leaving else 144.))
	# 最后一步仍有实际位移，到达后的下一拍再收脚。
	var walking := distance>0.
	pose(-1 if leaving else 1,walking)
	if walking: travel("walk",distance-position.distance_to(target))
	elif leaving:
		_guest_id=""
		visible=false
	update_light(m)

func pose(facing: int, walking: bool) -> void:
	var direction := -1 if facing < 0 else 1
	if direction != _direction:
		if _role!="player" and walking and _phase=="walk":
			# 掉头时优先用靠近来路的脚。它已蹬离地面时改由另一脚承重。
			var rear_down:=fposmod(stride,.5)<=Walk.OFF/Walk.BEATS-.5
			stride=.25 if (stride<.5)!=rear_down else .75
		_direction = direction
	if _role == "patrol":
		# 巡逻位置由夜探模拟推进。同一物理帧的重复同步不应推进两次。
		var dx := absf(position.x - _last_x)
		_last_x = position.x
		if walking and dx < CYCLE_PX:
			travel("walk",dx)
			return
	if not walking: travel("idle",0)

func begin_flight(at:Vector2) -> void:
	_flight_start=at
	_flight_time=0.
	_flight_part=0.
	_riser=0.
	_turn_phase=stride
	_leading_foot=ceilf((stride+.18)*2.)*.5

func climb(delta:float,landing:Vector2,sneak:bool,pace:float) -> Vector2:
	# 三种梯段跨度不同，每个踏板仍由一次落脚跨过。首尾两步略缓，转身时不抢拍。
	var step_time:=ASCEND if landing.y<_flight_start.y else DESCEND
	if sneak: step_time*=1.23
	_flight_time=minf(1.,_flight_time+delta*pace/(TREADS*step_time))
	_flight_part=lerpf(_flight_time,smoothstep(0.,1.,_flight_time),.16)
	return landing if _flight_part>=1. else _flight_start.lerp(landing,_flight_part)

func set_cycle(steps,nominal:float,pace:float,thirsty:bool) -> void:
	nominal_cycle=nominal
	cycle_px=steps.walking_cycle(nominal,pace,thirsty)

func travel(phase: String, distance: float, depth:=0.) -> void:
	var previous := _phase
	_phase = phase
	if _phase == "idle":
		if previous != "idle":
			stride = 0.25
		return
	if phase=="walk" and previous=="idle":
		stride=Locomotion.start(_direction)
	if distance <= 0: return
	# 进出平台只转身收脚，不能因横向速度变更额外触发楼梯脚步。
	if phase=="in":
		stride=fposmod(lerpf(_turn_phase,_leading_foot,depth),1.)
		return
	if phase=="out":
		stride=fposmod(_leading_foot+TREADS*.5+.5*(1.-depth),1.)
		return
	var before := stride
	var at := before+distance/cycle_px
	if phase in ["up","down"]:
		# 中途开背包会切到站姿，恢复时只计算新踩到的台阶。
		before = _riser
		at = _flight_part*TREADS*.5
		_riser = at
	var landings := floori(2*at) - floori(2*before)
	stride = fposmod(at+(_leading_foot if phase in ["up","down"] else 0.),1.0)
	if landings>0 and _mirror: _splash = .145
	for i in landings: planted.emit()

func _character() -> String:
	match _role:
		"player": return "keeper"
		"trader": return "vendor"
		"customer": return "tao" if _guest_id=="tao" else "buyer"
		_: return _role
