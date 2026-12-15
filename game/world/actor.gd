extends Node2D
## 地图负责路线与位置。演员只消费本帧移动距离，脚步声和画面使用同一个步相。

signal planted

const Poses = preload("res://world/poses.gd")
const CYCLE_PX := 85.0
const STAIR_CYCLE_PX := 68.0
const SCALE := 0.246
const QUAY := [Vector3(232,615,87),Vector3(362,615,121),Vector3(673,615,105),
	Vector3(774,615,140),Vector3(881,615,105),Vector3(1286,615,131),
	Vector3(1525,615,101),Vector3(593,465,141),Vector3(1137,465,141)]
const HOME := [Vector3(343,315,135),Vector3(754,315,155),Vector3(765,465,183),
	Vector3(606,615,176),Vector3(1199,615,127),Vector3(489,765,145)]
const LATE := [Vector3(906,615,143),Vector3(1031,615,111)]
const PIER := [Vector3(574,615,187),Vector3(1245,615,94)]
const HALL := [Vector3(316,615,123),Vector3(740,615,143),Vector3(637,465,125),
	Vector3(1037,465,118),Vector3(754,315,166),Vector3(1137,765,143)]

var stride := 0.25
var _role := "player"
var _guest_id := ""
var _phase := "idle"
var _direction := 1
var _last_x := INF
var _coat := ShaderMaterial.new()
var _rain := false
var _mirror := false
var _splash := 0.0
var _cast := 0.0
var _lit := false

func _init() -> void:
	_coat.shader = preload("res://world/rim.gdshader")
	material = _coat

# Key light in floor coordinates. The nearest pool lights the side facing it,
# preserving the blue skylight on the other shoulder. Each actor owns its coat.
func update_light(m) -> void:
	if not visible: return
	var away: bool = m.s.away()
	var street: bool = m.street.visible
	var pier: bool = away and m.s.harbor.area=="pier"
	var backyard: bool = position.x>1314 and (not away or m.s.harbor.area=="apartment")
	var outside := street or backyard or pier
	var lit: bool = _role=="player" and m.s.has_method("lit") and m.s.lit()
	if lit!=_lit:
		_lit = lit
		queue_redraw()
	var dusk := smoothstep(14,18,m.s.day.hour)
	var night: bool = m.s.day.hour>=22
	var depth: float = m.stair_depth if _role=="player" else 0.0
	var mirror := outside and position.y>613.5 and depth<0.06
	var lamps: Array = QUAY if street else (HALL if away else (LATE if night and position.y>324 else HOME))
	if pier: lamps = PIER
	var key := 0.0
	var dx := 0.0
	for p: Vector3 in lamps:
		var dist := (position-Vector2(p.x,p.y))*Vector2(1.0,1.32)
		var energy := 1.0-smoothstep(4,p.z,dist.length())
		if energy>key:
			key = energy
			dx = -dist.x
	var direct := Color(1.0,.70,.37)
	var ambient := Color(0.81,.87,.94).lerp(Color(.55,.67,.81),dusk)
	if street or away:
		ambient = Color(.54,.66,.78) if outside else Color(.58,.69,.78)
		if street and position.x<299: direct = Color(.47,.93,.83)
		elif not outside and m.s.harbor.area!="depot": direct = Color(.79,.88,.90)
		if street and position.y>575:
			var flood: Vector2 = m.s.harbor.flood(m.s.day.day)
			if flood.x>0:
				var side := flood.x if position.x<(flood.x+flood.y)*.5 else flood.y
				var hazard := 1.-smoothstep(3.,79.,absf(position.x-side))
				if hazard>key:
					dx = side-position.x
					key = hazard
					direct = Color(.96,.51,.24)
		if _lit:
			ambient += Color(.22,.17,.11,0)
	if night and not away: ambient = Color(.38,.49,.61)
	if backyard:
		dx=1432.-position.x
		key=0. if away else (1.-smoothstep(8.,154.,absf(dx)))*(.25+.64*dusk)
	if outside:
		ambient=ambient.darkened(.12*m.weather.intensity)
		if pier: ambient=ambient.darkened(.21*smoothstep(18.,21.,m.s.day.hour))
		direct=direct.lightened(.08*m.weather.intensity)
	var strength := key*(.78 if outside else .57)
	var shade := 1.0-depth*.35
	var light := Vector4(ambient.r*shade,ambient.g*shade,ambient.b*shade,float(outside))
	var sun := Vector4(direct.r*strength*shade,direct.g*strength*shade,direct.b*strength*shade,clampf(dx/53.0,-1,1))
	_coat.set_shader_parameter("sky",light)
	_coat.set_shader_parameter("source",sun)
	var cast := roundf(-sun.w*key*29)
	if outside!=_rain or mirror!=_mirror or cast!=_cast: queue_redraw()
	_rain = outside
	_mirror = mirror
	_cast = cast

func _process(delta: float) -> void:
	if _splash>0:
		_splash = maxf(0,_splash-delta)
		queue_redraw()

func setup(role: String) -> void:
	_role = role
	_last_x = INF
	_phase = "idle"
	stride = 0.25
	queue_redraw()

func identity(id: String) -> void:
	if id == _guest_id: return
	_guest_id = id
	queue_redraw()

func pose(facing: int, walking: bool) -> void:
	var direction := -1 if facing < 0 else 1
	if direction != _direction:
		_direction = direction
		queue_redraw()
	if _role == "patrol":
		# 巡逻位置由夜探模拟推进。同一物理帧的重复同步不应推进两次。
		var dx := absf(position.x - _last_x)
		_last_x = position.x
		if walking and dx < CYCLE_PX:
			travel("walk",dx)
			return
	if not walking: travel("idle",0)

func travel(phase: String, distance: float) -> void:
	var previous := _phase
	_phase = phase
	if _phase == "idle":
		if previous != "idle":
			stride = 0.25
			queue_redraw()
		return
	if previous != _phase: queue_redraw()
	if distance <= 0: return
	var length_px := STAIR_CYCLE_PX if _phase in ["up","down"] else CYCLE_PX
	var at := stride + distance / length_px
	var landings := floori(2*at) - floori(2*stride)
	stride = fposmod(at,1.0)
	queue_redraw()
	if landings>0 and _mirror: _splash = .145
	for i in landings: planted.emit()

func _character() -> String:
	match _role:
		"player": return "keeper"
		"trader": return "vendor"
		"customer": return "tao" if _guest_id=="tao" else "buyer"
		_: return _role

func _draw() -> void:
	var phase := "light" if _lit and _phase=="idle" else _phase
	var frame := Poses.sample(_character(),phase,stride,_direction)
	var foot: Vector2 = frame.foot
	var crop: Rect2 = frame.crop
	var stair := _phase in ["up","down"]
	var radius := 14.0 if stair else 25.0
	var facing := -1.0 if frame.flip else 1.0
	if _mirror:
		draw_set_transform(Vector2(0,.6),0,Vector2(facing,-.43)*SCALE)
		draw_texture_rect_region(frame.tex,Rect2(-foot,crop.size),crop,Color(1,1,1,.84))
	draw_set_transform(Vector2(_cast*.46 if not stair else 0,0),0,Vector2(1,.115))
	for i in 7:
		var width := radius+(absf(_cast)*.52 if not stair else 0.0)
		draw_circle(Vector2.ZERO,width*(1.28-i*.14),Color("03060929"))
	draw_set_transform(Vector2.ZERO,0,Vector2(1,.115))
	draw_circle(Vector2.ZERO,radius*.61,Color("020407c6"))
	draw_set_transform(Vector2.ZERO,0,Vector2(facing,1.0)*SCALE)
	draw_texture_rect_region(frame.tex,Rect2(-foot,crop.size),crop,frame.tint)
	draw_set_transform(Vector2.ZERO,0.0)
	if _splash>0 and _mirror:
		var t := 1.0-_splash/.145
		for j in 12:
			var splash := Vector2(_direction*(11-14*t)+(j-6)*3.6*t,-4*t*(1.0-t)*(3+j%6))
			draw_line(splash,splash+Vector2(.22,-1.1),Color("adcede",.64*(1.0-t)),.72,true)
