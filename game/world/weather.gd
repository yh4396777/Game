extends Node2D
## 地图节点负责远处港口的视差。近岸地面与建筑同层，雨幕留在建筑后。

const PORT := preload("res://art/far.png")
const NightFrame = preload("res://world/night_frame.gd")
const Climate = preload("res://world/climate.gd")
const OUTER := Rect2(-1500, -900, 4600, 2700)

var _dark := false
var _raid := false
var _age := 0.0
var _spray: Node2D
var _mist: GradientTexture2D
var wind := 0.235
var intensity := 0.62
var hour := 7.
var humidity := .5
var visibility := .75
var wetness := .62
var temperature := 10.
var drift := 0.
var _where := "shop"
var _session
var _seed := 0
var _date := -1
var _gust := 0.
var _squall := 0.
var _sky := ShaderMaterial.new()

static func rainfall(s) -> float:
	return Climate.precipitation((s.day.day-1)*24.+Climate.hour_for(s),posmod(s.draw_seed,65521),s.flow.modern)

func rain_at(p: Vector2) -> float:
	if intensity<.001: return 0.
	# 迎风的雨带穿过街面，离开街口仍沿同一方向移动。
	var variation := .86+.17*sin(.0068*(p.x-drift*163.)+_squall)+.08*cos(.013*p.x-.002*p.y+_squall)
	return clampf(intensity*variation,0.,1.)*Climate.exposure(_where,p,wind)

func showers(c: Node2D,view: Rect2,field: Rect2,density: int) -> void:
	if intensity<.006: return
	# 同一风场下，细雨和大滴的落速、透光度不同。视口只裁剪粒子，换镜头不会重新播雨。
	for layer in 2:
		var lines := PackedVector2Array()
		var count := roundi(density*sqrt(intensity)*(.67 if layer==0 else .33))
		for i in count:
			var rate := 345.+i%7*34.+layer*123.
			var x := fposmod(i*359.47+i*i*.0387+drift*rate+layer*104.,field.size.x)
			var y := fposmod(i*781.17+_age*rate+layer*321.,field.size.y)
			var p := field.position+Vector2(x,y)
			if not view.has_point(p): continue
			var length := 6.+i%8+layer*7.
			var end := p+Vector2(wind,1)*length
			var chance := rain_at(end)/intensity
			if chance<fposmod(i*.7719+.05,1.): continue
			lines.append(p)
			lines.append(end)
		if not lines.is_empty():
			var alpha := (.065+layer*.061)*(.87+.51*intensity)
			c.draw_multiline(lines,Color("c6dbe7",alpha),.63+layer*.25,true)

func _update_air(delta: float) -> void:
	if not _session: return
	var target := Climate.hour_for(_session)
	var first: bool = _session.day.day!=_date or _seed!=posmod(_session.draw_seed,65521)
	_date = _session.day.day
	_seed = posmod(_session.draw_seed,65521)
	hour = target if first or absf(hour-target)<.05 else lerpf(hour,target,1.-exp(-delta*1.8))
	var air := Climate.sample(_session,hour)
	temperature = air.temperature
	_gust = 2.*Climate.noise(_age/7.7,_seed+902)-1.
	_squall = 2.*Climate.noise(_age/16.1,_seed+529)-1.
	wind = air.wind+_gust*.094+(Climate.noise(_age/1.3,_seed+823)-.5)*.075
	drift += wind*delta
	intensity = clampf(air.rain*(1.+.17*_squall),0.,1.)
	# 降雨变化快于表面干燥、雾气消散。日内跳时与切场共用这组滞后值。
	wetness = air.wetness if first else lerpf(wetness,air.wetness,1.-exp(-delta*(.95 if air.wetness>wetness else .15)))
	humidity = air.humidity if first else lerpf(humidity,air.humidity,1.-exp(-delta*.39))
	visibility = air.visibility if first else lerpf(visibility,air.visibility,1.-exp(-delta*.27))
	_sky.set_shader_parameter("hour",hour)
	_sky.set_shader_parameter("rain",intensity)
	_sky.set_shader_parameter("drift",drift)
	_sky.set_shader_parameter("clarity",visibility)
	_sky.set_shader_parameter("warmth",smoothstep(0.,18.,temperature))
	_sky.set_shader_parameter("damp",humidity)
	_sky.set_shader_parameter("seconds",_age)

func setup(is_raid: bool, night: bool, s=null) -> void:
	_raid = is_raid
	_dark = night or is_raid
	_session = s
	_where = s.harbor.area if s and is_raid else "shop"
	if not _spray:
		_sky.shader=preload("res://world/harbor_sky.gdshader")
		material=_sky
		_spray = Node2D.new()
		add_child(_spray)
		_spray.draw.connect(_rain)
		_mist = GradientTexture2D.new()
		_mist.width = 192
		_mist.height = 64
		_mist.fill = GradientTexture2D.FILL_RADIAL
		_mist.fill_from = Vector2(0.5,0.5)
		_mist.fill_to = Vector2(1,0.5)
		_mist.gradient = Gradient.new()
		_mist.gradient.colors = PackedColorArray([Color.WHITE,Color("ffffff00")])
	_update_air(0.)
	_sky.set_shader_parameter("tide",float(s and s.harbor.tide(s.day.day)!="low"))
	_sky.set_shader_parameter("blackout",bool(s and s.day.scarce))
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	_update_air(delta)
	if is_visible_in_tree() and _spray:
		_spray.queue_redraw()


func _draw() -> void:
	draw_texture_rect(PORT,OUTER,false)


func _rain() -> void:
	var view := get_global_transform_with_canvas().affine_inverse() * NightFrame.rect(self)
	var fog := Color("62758725") if _dark else Color("c1c9cf2d")
	fog.a *= .16+(1.-visibility)*1.54
	for i in 6:
		var x := fposmod(i*491.+drift*(20.+i*1.63),2946.)-847.
		var bank := Rect2(x,323+i%3*24+_gust*9.,866,121-i%3*24)
		if view.intersects(bank): _spray.draw_texture_rect(_mist,bank,false,fog)
	var count := roundi((930 if _raid else 612)*sqrt(intensity))
	for layer in range(2):
		var drops := PackedVector2Array()
		var base_speed:=310.+layer*264.
		for i in range(count):
			# 积分风速，变向时雨滴不会围绕屏幕顶端整片摆动。
			var rate:=base_speed*(.86+.32*fposmod(float(i)*.61803,1.))
			var h := fposmod(i * 157.71 + layer * 72.35 + _age * rate, 1720)
			var x := fposmod(i * 306.83 + i * i * 0.127 + drift*rate + layer * 80, 2720) - 570
			var pos := Vector2(x, h - 875)
			if view.has_point(pos):
				drops.append(pos)
				drops.append(pos + Vector2(wind+.057*sin(i*39.71+_age),1) * (3.+fposmod(i*7.64,14.)+layer*6.))
		if not drops.is_empty():
			var opacity := ((0.17 if _raid else 0.13) + layer * 0.07)*(.72+intensity*.48)
			_spray.draw_multiline(drops,Color(0.79,0.87,0.94,opacity),.53+layer*.39,true)
