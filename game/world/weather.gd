extends Node2D
## 地图节点负责远处港口的视差。近岸地面与建筑同层，雨幕留在建筑后。

const PORT := preload("res://art/far.png")
const OUTER := Rect2(-1500, -900, 4600, 2700)

var _dark := false
var _raid := false
var _age := 0.0
var _spray: Node2D
var _mist: GradientTexture2D
var wind := 0.235
var intensity := 0.62
var _sky := ShaderMaterial.new()


static func rainfall(s) -> float:
	if s.day.day in [16,17]: return 1.0
	return .24 if s.harbor.tide(s.day.day)=="low" else .62

func setup(is_raid: bool, night: bool, s=null) -> void:
	_raid = is_raid
	_dark = night or is_raid
	if s: intensity=rainfall(s)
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
	_sky.set_shader_parameter("hour",float(s.day.hour) if s else 19. if night else 7.)
	_sky.set_shader_parameter("tide",float(s and s.harbor.tide(s.day.day)!="low"))
	_sky.set_shader_parameter("rain",intensity)
	_sky.set_shader_parameter("blackout",bool(s and s.day.scarce))
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	wind = 0.235 * cos(_age * 0.18) + 0.044 * sin(_age * 1.3)
	if is_visible_in_tree() and _spray:
		_sky.set_shader_parameter("seconds",_age)
		_spray.queue_redraw()


func _draw() -> void:
	draw_texture_rect(PORT,OUTER,false)


func _rain() -> void:
	var view := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var fog := Color("62758725") if _dark else Color("c1c9cf2d")
	fog.a *= .76+intensity*.74
	for i in 6:
		var drift := 136.0*sin(0.037*_age+i*1.2)
		var bank := Rect2(-589+i*421+drift,327+i%3*24,866,121-i%3*24)
		if view.intersects(bank): _spray.draw_texture_rect(_mist,bank,false,fog)
	var count := roundi((570 if _raid else 376)*(.50+intensity))
	for layer in range(2):
		var drops := PackedVector2Array()
		var rate := 360.0 + layer * 270
		for i in range(count):
			# 用每滴雨的下落距离算偏移，每次穿过下边界才重置。
			var h := fposmod(i * 157.71 + layer * 72.35 + _age * rate, 1720)
			var x := fposmod(i * 306.83 + i * i * 0.127 + h * wind + layer * 80, 2720) - 570
			var pos := Vector2(x, h - 875)
			if view.has_point(pos):
				drops.append(pos)
				drops.append(pos + Vector2(wind,1) * (7 + i % 10 + layer * 6))
		if not drops.is_empty():
			var opacity := ((0.17 if _raid else 0.13) + layer * 0.07)*(.72+intensity*.48)
			_spray.draw_multiline(drops,Color(0.79,0.87,0.94,opacity),1.0)
