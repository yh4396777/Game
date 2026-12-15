extends RefCounted
## 走廊用稍有余量的固定机位。人物走出留白再跟随，镜头在楼梯上单独跟踪垂直运动。
var in_room := false
var room
var _still := 0.0
var _last := Vector2.ZERO
var _aim := 0.0
var _front: Node2D
var _shop
var _dark := 0.0
var _previous := false
var _enable := true
var _foreground := 0.0
var _texture: GradientTexture2D

func track(m, delta: float, _accepts_input: bool) -> void:
	if not _front:
		_shop = weakref(m)
		room = preload("res://world/room.gd").new()
		m.stage.add_child(room)
		room.setup(m)
		_front = Node2D.new()
		m.add_child(_front)
		m.move_child(_front,m.closeup.get_index())
		_front.draw.connect(_draw)
		_texture = m._pool([Color.TRANSPARENT, Color("03060922"), Color("000104fa")])
	var feet: Vector2 = m.player.position
	var moving := absf(_last.x-feet.x)>0.02
	if _last == Vector2.ZERO or _last.distance_to(feet)>300:
		m._tracked = m._focus()
		_aim = 0
		_still = 1.0
	elif moving:
		_still = 0.0
	else:
		_still += delta
	_last = feet
	# A brief turn does not throw the room to the opposite side of the screen.
	var target := float(m.facing)*63.0 if moving and not m.stair else 0.0
	if moving or _still > 0.50:
		_aim = move_toward(_aim,target,delta*(126.0 if moving else 58.0))
	var focus: Vector2 = m._focus()
	focus.y -= 15.0
	focus.x = clampf(focus.x+_aim,403,1336)
	var direction: float = focus.x - m._tracked.x
	var free := 26.0 if not m.stair else 7.0
	var dx := direction - clampf(direction,-free,free)
	m._tracked.x += dx * (1.0-exp(-delta*6.4))
	m._tracked.y = lerpf(m._tracked.y,focus.y,1.0-exp(-delta*8.0))
	m._elapsed = minf(0.62,m._elapsed+delta)
	var t := smoothstep(0.0,0.62,m._elapsed)
	var center: Vector2 = m._tracked if m.follow else m.CENTER
	var chamber: bool = not m.s.away() and m.s.level==3 and not m.stair and m.follow and m.machines.picking=="" and feet.x<938
	if chamber!=in_room:
		m._fade = 0.24
		in_room = chamber
	room.visible = chamber
	if chamber:
		center.y = 225.0
		center.x = clampf(center.x,485,680)
	var shot: float = m.zoom * (m.FOLLOW_SCALE if m.follow else 1.0)
	if chamber and m.auto_zoom: shot = maxf(2.38,shot*1.18)
	var z := exp(lerpf(log(m._from_scale),log(shot),t))
	m.stage.scale = Vector2.ONE*z
	m.stage.position = m.CENTER - m._from_center.lerp(center,t)*z
	if chamber: room.sync(m)
	m.weather.position = m.stage.position*0.22
	m.weather.scale = Vector2.ONE*(1+(z-1)*0.22)
	_foreground = smoothstep(1.25,1.88,z)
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

# The section above and below the player belongs to the inside of the house.
# Let the atmosphere continue uninterrupted over the yard and the parked car.
func _slab(c: Node2D, m, first: float, last: float, ink: Color) -> void:
	if last<=first: return
	var a: float = m.stage.position.x+218.*m.stage.scale.x
	var b: float = m.stage.position.x+1312.*m.stage.scale.x
	var margin: float = 46.*m.stage.scale.x
	var clear := Color(ink,0)
	c.draw_rect(Rect2(a+margin,first,b-a-margin*2,last-first),ink)
	for p in [a,b]:
		var q: float = p+margin if p==a else p-margin
		c.draw_polygon(PackedVector2Array([Vector2(p,first),Vector2(q,first),Vector2(q,last),Vector2(p,last)]),
				PackedColorArray([clear,ink,ink,clear]))

func _draw() -> void:
	var m = _shop.get_ref()
	if not m: return
	var c := _front
	var z: float = m.stage.scale.x
	var feet: Vector2 = m.stage.position + m.player.position*z
	var floor_y := clampf(feet.y,532,716)
	var weight := _foreground*(0.3 if m.stair else 1.0)
	var shadow := Color("010407",0.94*weight)
	var rail := Color("05090a",0.90*weight)
	# Close ceiling and floor silhouettes move faster than the main plane.
	var x: float = 800+(m.stage.position.x-800)*1.29
	var pitch := 688.0*z*1.29
	var edge := floor_y + 24.0
	var head := floor_y-151.0*z
	c.draw_texture_rect(_texture,Rect2(-87,-14,1774,928),false,Color(1,1,1,0.84*weight))
	_slab(c,m,edge,900,Color("020509",0.81*weight))
	_slab(c,m,0,head,Color("010508",0.64*weight))
	for i in range(-1,2):
		var post := fposmod(x+pitch*0.43,pitch) + i*pitch
		if post < -400 or post>2000: continue
		if post>m.stage.position.x+1312.*z or post<m.stage.position.x+218.*z: continue
		var fade := smoothstep(64,219,absf(feet.x-post))
		var tint := Color(shadow,shadow.a*fade)
		c.draw_rect(Rect2(post-11,head-40,21,edge-head+40),tint)
		c.draw_rect(Rect2(post-17,head-46,34,64),tint)
		c.draw_rect(Rect2(post-15,edge-28,30,45),tint)
		c.draw_line(Vector2(post,head+63),Vector2(post+84,head-6),tint,12,true)
		var wires := PackedVector2Array()
		for n in 33:
			var u := n/32.0
			wires.append(Vector2(post+u*437,head-7+151*u*(1-u)))
		c.draw_polyline(wires,tint,3,true)
		for n in 4:
			var bx := post-272+n*99
			var h := float([62,88,48,110][n])
			if m.s.away(): h*=1.36
			var ink := Color(rail,rail.a*smoothstep(53,180,absf(feet.x-bx-48)))
			c.draw_rect(Rect2(bx,edge-h,95,h+21),ink)
			c.draw_rect(Rect2(bx-3,edge-h-4,101,11),ink)
			c.draw_line(Vector2(bx+8,edge-h),Vector2(bx+8,edge),Color("0c1011",ink.a),4)
