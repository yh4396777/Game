extends RefCounted
## 港湾街上下两层共用三对梯口。下层淹水时，点击目的地会走相同的楼梯绕行。
const Street = preload("res://world/street.gd")
const RISE := 130.0

static func _blocked(flood: Vector2, a: float, b: float) -> bool:
	return flood!=Vector2.ZERO and minf(a,b)<flood.y and maxf(a,b)>flood.x

static func _steps(flood: Vector2, x: float, target: float, level: int, has_goal: bool) -> float:
	var best := INF
	var choice := 0.0
	for top in Street.STEPS:
		var bottom: float = top+RISE
		if level==1 and _blocked(flood,x,bottom): continue
		if level==2 and has_goal and _blocked(flood,bottom,target): continue
		var cost := absf(x-(bottom if level==1 else top))
		if has_goal: cost += absf(target-(top if level==1 else bottom))
		if cost<best:
			best = cost
			choice = top
	return choice

static func move(m, delta: float, axis: int, sneak: bool) -> void:
	var s = m.s
	var p: Vector2 = m.player.position
	var flood: Vector2 = s.harbor.flood(s.day.day)
	var speed := (138.0 if sneak else 332.0)*delta
	var motion := "walk"
	var arrived := ""
	if axis:
		m.goal = ""
		m.destination = -1
	if m.stair:
		motion = "up" if m.stair>0 else "down"
		var top := float(m.stair_phase)
		var landing := Vector2(top,Street.DECK) if m.stair>0 else Vector2(top+RISE,Street.ROAD)
		p = p.move_toward(landing,minf(speed,288.0*delta))
		if p==landing:
			s.level += m.stair
			m.stair = 0
			m.stair_phase = ""
	elif axis:
		var x := clampf(p.x+speed*axis,245,1500)
		if s.level==1 and _blocked(flood,p.x,x):
			x = flood.x if p.x<=flood.x else flood.y
		p.x = x
	elif m.destination>=0:
		var target: float = m.places[m.goal][0] if m.goal!="" else p.x
		if m.destination!=s.level or (s.level==1 and _blocked(flood,p.x,target)):
			var top := _steps(flood,p.x,target,s.level,m.goal!="")
			var step := top+RISE if s.level==1 else top
			p.x = move_toward(p.x,step,speed)
			if p.x==step:
				s.feet = p
				m.stair = 1 if s.level==1 else -1
				m.stair_phase = str(top)
		else:
			p.x = move_toward(p.x,target,speed)
			if p.x==target:
				arrived = m.goal
				m.destination = -1
				m.goal = ""
	var distance: float = m.player.position.distance_to(p)
	if distance>0.0: m.facing = 1 if p.x>m.player.position.x else -1
	m.player.position = p
	if not m.stair: s.feet = p
	m._moving = distance>0.0
	m.player.pose(m.facing,m._moving)
	if m._moving: m.player.travel(motion,distance)
	if arrived!="": m.arrived.emit(arrived)
