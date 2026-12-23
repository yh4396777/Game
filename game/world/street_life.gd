extends Node2D
## 起锚机的夜班巡检员。位置、注意力和动作都随现场重建，不改库存和存档。
const Layout = preload("res://raid/trail_layout.gd")
const T = preload("res://ui/theme.gd")
const GRAIN = preload("res://art/wardrobe.png")
const COUNTER = preload("res://art/counter_goods.png")
const REST := {"shop":1282., "laundry":988., "fish":539., "chain":575.}
const COAL := Color("39383a")
const GINGER := Color("bb7846")
const CREAM := Color("d8cdba")
const LEFT := 278.
const RIGHT := 1374.
var mood := "rest"
var _s
var _place := ""
var _day := -1
var _prev_x := 0.
var _bell := 0
var _known := false
var _fish := false
var _sniff := 0.
var _time := 0.
var _pause := 0.
var _call := 0.
var _startle := 0.
var _target := 0.
var _velocity := 0.
var _stride := 0.
var _sit := 1.
var _face := -1.
var _look := -1.

## 铃架的底座落在街边桌面上。铃身与近看时取自同一图集，缺失的铃舌单画。
static func bell(c: CanvasItem, p: Vector2, done: bool) -> void:
	var foot := p+Vector2(-17,23)
	var hook := p+Vector2(-17,-28)
	c.draw_line(foot,hook,Color("342820"),4,true)
	c.draw_line(foot-Vector2(1,0),hook-Vector2(1,0),Color("af8353"),1.2,true)
	c.draw_line(hook,p+Vector2(6,-28),Color("795338"),3.,true)
	c.draw_line(hook+Vector2(0,11),hook+Vector2(11,0),Color("ae7e47"),1.6,true)
	c.draw_line(foot-Vector2(6,0),foot+Vector2(8,0),Color("46392e"),4,true)
	c.draw_line(foot-Vector2(6,1),foot+Vector2(8,-1),Color("c4a36e"),1,true)
	c.draw_texture_rect_region(COUNTER,Rect2(p-Vector2(12,32),Vector2(24,46.6)),Rect2(1020,0,152,295),Color(1.42,1.35,1.19))
	if done:
		c.draw_line(p+Vector2(0,14),p+Vector2(0,17),Color("937347"),1.3,true)
		c.draw_circle(p+Vector2(0,17),2.2,Color("ecc371"),true,-1,true)

func bind(s) -> void:
	var trail = s.harbor.trail
	var here: String = trail.at if s.harbor.roaming and s.harbor.area=="street" and trail.road.is_empty() else ""
	if _s == s and _place == here and _day == s.day.day: return
	_s = s
	_place = here
	_day = s.day.day
	visible = REST.has(here)
	if not visible: return
	_known = trail.stories.read.has("cat")
	_bell = trail.stories.bell_count
	_prev_x = s.feet.x
	_time = 0.
	_stride = 0.
	_velocity = 0.
	_pause = 0.
	_startle = 0.
	_call = 0.
	_sniff = 0.
	_sit = 1.
	mood = "rest"
	position = Vector2(REST[here],765.-150.*Layout.base(here))
	_face = 1. if _prev_x > position.x else -1.
	_look = _face
	queue_redraw()

func frame(dt: float, feet: Vector2, quiet: bool) -> void:
	if not REST.has(_place) or dt<=0. or _s==null: return
	var stories = _s.harbor.trail.stories
	if not visible and _bell == stories.bell_count: return
	var same_floor := absf(feet.y-position.y)<27.
	var dx := feet.x-position.x
	var approach := (feet.x-_prev_x)/dt
	_prev_x = feet.x
	_time += dt
	_sniff -= dt
	_call = maxf(0.,_call-dt)
	_pause = maxf(0.,_pause-dt)
	_startle = maxf(0.,_startle-dt)
	if _sniff<=0.:
		_fish = stories.fresh_fish(_s)
		_sniff = .32
	if _place=="shop" and _bell != stories.bell_count:
		_bell = stories.bell_count
		_call = 2.+absf(dx)/99. if _known else 1.6
		if stories.read.has("cat") and not _known:
			_known = true
			mood = "carry"
			_target = feet.x-signf(dx)*30.
		elif mood=="inside":
			visible = true
			mood = "watch"
	if mood in ["carry","offer","home"]:
		_return_clapper(dt)
	else:
		_react(dt,feet.x,dx,approach,same_floor,quiet)
	var seated := mood=="rest" or mood=="wait"
	_sit = move_toward(_sit,1. if seated else 0.,dt*4.)
	queue_redraw()

func _return_clapper(dt: float) -> void:
	if mood=="carry":
		_move(dt,_target,145.)
		if absf(position.x-_target)<1.:
			mood = "offer"
			_pause = .8
	elif mood=="offer":
		if _pause<=0.: mood = "home"
	else:
		_move(dt,_s.harbor.trail.HOME_X,182.)
		if absf(position.x-_s.harbor.trail.HOME_X)<1.:
			position.x = _s.harbor.trail.HOME_X
			mood = "inside"
			visible = false

func _react(dt: float, x: float, dx: float, pace: float, same_floor: bool, quiet: bool) -> void:
	var distance := absf(dx)
	var sprint := not quiet and absf(pace)>185. and pace*dx<0.
	var frightened := same_floor and (distance<33. or (sprint and distance<175.))
	if frightened and mood!="flee":
		mood = "flee"
		var away := -1. if dx>=0. else 1.
		if position.x+away*74. < LEFT or position.x+away*74. > RIGHT: away *= -1.
		_target = clampf(position.x+away*(212. if sprint else 108.),LEFT,RIGHT)
		_startle = 1.55
	if mood=="flee":
		_move(dt,_target,247.)
		if absf(position.x-_target)<1.:
			mood = "watch"
			_pause = 1.15
		return
	if _startle>0. or _pause>0.:
		_velocity = 0.
		_look = signf(dx) if absf(dx)>1. else _face
		return
	var interested := _fish or _known or _call>0.
	var radius := 494. if _fish or _call>0. else (305. if _known else 182.)
	if _known and _call>0.: radius = RIGHT-LEFT+100.
	if same_floor and distance<radius:
		var gap := 51. if _fish else (61. if _known else 109.)
		if _call>0. and not _known: gap = 86.
		if sprint or (not interested and not quiet):
			mood = "watch"
			_move(dt,position.x,0.)
		elif distance>gap+3.:
			mood = "follow"
			_move(dt,x-signf(dx)*gap,99. if interested else 53.)
		else:
			mood = "sniff" if _fish else "wait"
			_move(dt,position.x,0.)
		if mood!="follow": _look = signf(dx) if distance>1. else _face
	elif absf(position.x-REST[_place])>3. and (not same_floor or distance>265.):
		mood = "return"
		_move(dt,REST[_place],49.)
	else:
		mood = "rest"
		_move(dt,position.x,0.)
		_look = _face

func _move(dt: float, target: float, speed: float) -> void:
	var prior := position.x
	_velocity = move_toward(_velocity,signf(target-prior)*speed,dt*1050.)
	position.x = clampf(move_toward(prior,target,absf(_velocity)*dt),LEFT,RIGHT)
	var travel := position.x-prior
	if absf(travel)<.001:
		_velocity = 0.
		return
	_face = signf(travel)
	_look = _face
	_stride += absf(travel)*TAU/(43. if speed>150 else 29.)

# 侧身步态按实走距离推进，对角足交替落地。蹲坐时后腿折进腹侧，尾巴收回脚边。
func _leg(root: Vector2, phase: float, hind: bool, far: bool, pace: float) -> void:
	var cycle := fposmod(phase/TAU,1.)
	var swing := maxf(0.,cycle-.5)*2.
	var step := (cycle*2. if cycle<.5 else 1.-swing)
	var stretch := pace*(1.-_sit)
	var reach := (10. if absf(_velocity)>150. else 7.)*stretch
	var sole := Vector2(root.x+lerpf(reach,-reach,step)+(5.*_sit if hind else 1.)-(3. if far else 0.),-1.6-sin(PI*swing)*6.*stretch)
	var knee := root.lerp(sole,.47)
	knee.x += (3. if hind else -2.)+(_sit*3. if hind else 0.)
	var heel := knee.lerp(sole,.54)+Vector2(-2.7 if hind else .8,0.)
	var fur := Color("715f53") if far else (GINGER if hind else CREAM)
	draw_line(root,knee,fur,5.6,true)
	draw_line(knee,heel,fur.darkened(.12),4.1,true)
	draw_line(heel,sole,fur.darkened(.18),3.1,true)
	_patch(sole+Vector2(1,.2),Vector2(2.8,1.45),Color("9f8d77") if far else CREAM)
	if not far: _patch(root.lerp(knee,.54),Vector2(4.1 if hind else 3.,5.),fur,-.19)

func _tail(hip: Vector2, clock: float, pace: float) -> void:
	var lift := 1. if mood in ["follow","sniff","carry"] else .28
	var last := hip
	for i in 12:
		var t := (i+1)/12.
		var curl := Vector2(-13.*sin(t*PI*1.37)-4.,6.*sin(t*PI*.58))
		var sweep := Vector2(-25.*t,-lift*23.*sin(t*2.)+sin(t*5.-clock*2.8)*3.*t)
		sweep.x += lift*10.*t*t
		sweep.y += pace*3.*t
		var tip := hip+sweep.lerp(curl,_sit)
		var tone := CREAM if i>9 else (COAL if i%4<2 else GINGER)
		draw_line(last,tip,tone,5.-t*1.6,true)
		draw_circle(tip,2.5-t*.8,tone,true,-1,true)
		draw_line(last+Vector2(0,-1.5),tip+Vector2(0,-1.5),Color("fdf2d654"),.7,true)
		last = tip

# 贴图只提供细碎笔触，斑纹随肩、胯和头转动。背部承上光，腹部和远足压暗。
func _patch(center: Vector2, radii: Vector2, tint: Color, angle := 0.) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	for n in 12:
		var v := Vector2.from_angle(TAU*n/12.)
		var p := (v*radii).rotated(angle)
		points.append(center+p)
		uv.append((Vector2(746,758)+v*52.)/GRAIN.get_size())
		colors.append(tint*Color(2.36,3.02,3.35)*(1.-v.y*.31))
	draw_polygon(points,colors,uv,GRAIN)

func _head(at: Vector2, clock: float) -> void:
	var raised := mood=="watch"
	var low := mood in ["sniff","offer"]
	var tilt := .38 if low else (-.14 if raised else 0.)
	draw_set_transform(Vector2(at.x*_face,at.y),tilt*_look,Vector2(_look,1))
	var ear := -6. if mood=="flee" else (-2. if raised else -3.)
	draw_colored_polygon([Vector2(0,-4),Vector2(3,-10),Vector2(5,-3)],GINGER)
	_patch(Vector2(-.5,0),Vector2(7.2,6.4),CREAM)
	_patch(Vector2(-1.4,-1.3),Vector2(6.3,5.3),GINGER)
	_patch(Vector2(-3,-2),Vector2(3.9,4.),COAL)
	draw_colored_polygon([Vector2(-6,-3),Vector2(ear-4,-11),Vector2(.6,-4)],COAL)
	draw_colored_polygon([Vector2(-5,-4),Vector2(ear-2.9,-9),Vector2(-1,-4)],Color("997160"))
	_patch(Vector2(4,2),Vector2(4.6,3.3),CREAM)
	draw_colored_polygon([Vector2(6,0),Vector2(9,0),Vector2(8,2)],Color("714438"))
	var eye := Vector2(3.4,-1.9)
	if fposmod(clock+1.6,4.1)<.16:
		draw_line(eye-Vector2(1.8,0),eye+Vector2(1.8,0),COAL,1.2,true)
	else:
		draw_circle(eye,1.6,COAL,true,-1,true)
		draw_circle(eye,1.15,Color("d2b772"),true,-1,true)
		draw_line(eye-Vector2(0,1),eye+Vector2(0,1),COAL,.85,true)
		draw_circle(eye+Vector2(.65,-.4),.56,Color("fff5ce"),true,-1,true)
	for dy in [-1.4,.2,1.9]:
		draw_line(Vector2(4,2),Vector2(12,2+dy),Color("e7e0c6aa"),.37,true)
	if mood=="carry":
		draw_line(Vector2(6,4),Vector2(7,9),Color("b49556"),1.2)
		draw_circle(Vector2(7,9),2.3,Color("ecc371"),true,-1,true)

func _draw() -> void:
	var clock := 0. if T.reduced else _time
	var pace := clampf(absf(_velocity)/70.,0.,1.)
	var bounce := 0. if T.reduced else cos(_stride*2.)*pace*1.1
	var hip := Vector2(-12.+_sit*5.,-18.+_sit*10.+bounce)
	var shoulders := Vector2(10.-_sit*8.,-18.-_sit*2.+bounce+sin(clock*3.)*.5)
	var low := mood in ["sniff","offer"]
	var head := shoulders+Vector2(7.,6.+sin(clock*5.) if low else -7.-_sit*3.)
	draw_set_transform(Vector2.ZERO,0.,Vector2(_face,1))
	for i in 3:
		draw_line(Vector2(-17,-1),Vector2(17,-1),Color("04070955"),3.+i*1.9,true)
	_tail(hip,clock,pace)
	_leg(hip,_stride+PI,true,true,pace)
	_leg(shoulders,_stride+PI*.25,false,true,pace)
	var angle := (shoulders-hip).angle()
	var mid := hip.lerp(shoulders,.5)
	_patch(mid,Vector2(hip.distance_to(shoulders)*.5+5.,7.45),CREAM,angle)
	_patch(hip,Vector2(8.,8.4),GINGER)
	_patch(shoulders,Vector2(6.9,7.9),CREAM)
	_patch(mid-Vector2(0,3.),Vector2(12.,4.8),GINGER,angle)
	_patch(hip+Vector2(-2,-3),Vector2(5.,4.5),COAL,.45)
	_patch(mid-Vector2(-4,4.),Vector2(6.,3.8),COAL,angle+.39)
	draw_line(hip-Vector2(0,8.),mid-Vector2(0,7.),Color("fee6b968"),.85,true)
	_leg(hip,_stride,true,false,pace)
	_leg(shoulders,_stride+PI*1.25,false,false,pace)
	draw_line(shoulders,head,CREAM,9.,true)
	draw_line(shoulders-Vector2(0,5),head-Vector2(2,2),GINGER,5.,true)
	_head(head,clock)
