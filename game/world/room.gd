extends Node2D
## Painted bedroom mounted in the same coordinates as the bed, desk and stairs.
const WALL = preload("res://art/room.png")
const AREA := Rect2(177,-30,786,442)
const SCALE := 1.55
var plate := Sprite2D.new()
var actor := Sprite2D.new()
var light := ShaderMaterial.new()
var t := 0.0
var rain := 0.0
var boat := false
var orders := 0
var letter := false
var bloom: Texture2D

func setup(m) -> void:
	hide()
	add_child(plate)
	plate.texture = WALL
	plate.position = AREA.get_center()
	plate.scale = AREA.size/WALL.get_size()
	light.shader = preload("res://world/window.gdshader")
	plate.material = light
	add_child(actor)
	actor.texture = m.building.view.get_texture()
	actor.texture_filter = TEXTURE_FILTER_LINEAR
	bloom=m._bloom
	var details := Node2D.new()
	add_child(details)
	move_child(details,1)
	details.position.y=-17
	details.draw.connect(_details.bind(details))

func sync(m) -> void:
	var d = m.s.day
	t = m.phase
	var tide: String = m.s.harbor.tide(d.day)
	rain = 1.0 if d.day in [16,17] else (0.24 if tide=="low" else 0.62)
	boat = m.s.harbor.boat(d.day)
	orders = m.s.market.orders.size()
	letter = m.s.note or m.s.harbor.ledger_read
	light.set_shader_parameter("time_of_day",float(d.hour))
	light.set_shader_parameter("storm",rain)
	light.set_shader_parameter("travel",clampf((m.player.position.x-533)/400,-1,1))
	light.set_shader_parameter("clock",t)
	actor.scale = Vector2.ONE*900.0/(m.building.view.size.y*m.stage.scale.x)
	actor.position = m.stage.to_local(m.CENTER)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-640,-660,2600,1800),Color("050808"))
	# Detail plane is in front of the painted wall, behind the walking actor.
	get_child(1).queue_redraw()

func _details(c: Node2D) -> void:
	if boat:
		var x := 486+fposmod(t*3.6+85,286.0)
		var p := Vector2(x,212+sin(t*1.6)*0.6)
		var a := smoothstep(0,24,minf(x-486,772-x))*(0.58+0.35*cos(t*2))
		for bar in [503,554,597,637,680,724]:
			a*=smoothstep(2,6,absf(x-bar))
		c.draw_texture_rect(bloom,Rect2(p-Vector2(6,5),Vector2(12,10)),false,Color("fd9e5e",a))
		c.draw_circle(p,0.9,Color("ffb783",a))
		for i in 5:
			c.draw_line(p+Vector2(sin(t*5+i)-1,3+i*1.2),p+Vector2(1.5,3+i*1.2),Color("ffc178",a*0.38),0.45)
	for n in orders:
		c.draw_set_transform(Vector2(750+n*5,242-n*0.8),-0.09+n*0.06)
		c.draw_rect(Rect2(0,-1,17,1.8),Color("bda983"))
		c.draw_rect(Rect2(13,-1,2,1.8),Color("903923"))
	c.draw_set_transform(Vector2.ZERO,0)
	if letter:
		c.draw_colored_polygon(PackedVector2Array([Vector2(739,241),Vector2(743,225),Vector2(753,226),Vector2(753,241)]),Color("b2a57d"))
		c.draw_line(Vector2(743,230),Vector2(750,230),Color("524537"),0.6)
	for i in 42:
		var u := fposmod(i*51.61+t*1.3,328)
		var p := Vector2(348+u+4*sin(t*.51+i),94+fposmod(i*71.54+t*2,186))
		c.draw_circle(p,0.33+0.08*cos(i),Color("ecd9ac",(.18+.13*sin(t*1.1+i))*(1-rain*.6)))
