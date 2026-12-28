extends RefCounted
## 港湾街上下两层共用三对梯口。下层淹水时，点击目的地会走相同的楼梯绕行。
const Street = preload("res://world/street.gd")
const Locomotion = preload("res://world/locomotion.gd")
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

# The fold-out map uses these exact landings, including both flights when
# high tide cuts across the ground floor.
static func waypoints(flood: Vector2, start: Vector2, finish: Vector2) -> PackedVector2Array:
	var result:=PackedVector2Array([start])
	if start.y==1. and (finish.y==2. or _blocked(flood,start.x,finish.x)):
		var up:=_steps(flood,start.x,finish.x,1,true)
		if up==0.: return PackedVector2Array()
		result.append(Vector2(up+RISE,1))
		result.append(Vector2(up,2))
	var last:=result[result.size()-1]
	if last.y==2. and finish.y==1.:
		var down:=_steps(flood,last.x,finish.x,2,true)
		if down==0.: return PackedVector2Array()
		result.append(Vector2(down,2))
		result.append(Vector2(down+RISE,1))
	result.append(finish)
	return result

static func move(m, delta: float, axis: int, sneak: bool, mode:=Locomotion.RUN) -> void:
	var s = m.s
	var p: Vector2 = m.player.position
	var flood: Vector2 = s.harbor.flood(s.day.day)
	var pace:float=preload("res://pack/return_load.gd").pace(s) if s.flow.modern else 1.
	var speed := Locomotion.speed(mode,sneak)*delta*pace
	var landed:=false
	var motion := "walk"
	var arrived := ""
	# 走近井沿或水摊按下交互后，继续按右仍能走完最后几步。反向照常取消。
	if axis>0 and s.flow.stage=="walk" and m.goal in ["well","stall"] and m.nearby()==m.goal:
		axis=0
	if axis:
		m.cancel_walk()
	if m.stair:
		motion = "up" if m.stair>0 else "down"
		var top := float(m.stair_phase)
		var landing := Vector2(top,Street.DECK) if m.stair>0 else Vector2(top+RISE,Street.ROAD)
		p = m.player.climb(delta,landing,sneak,pace)
		landed=p==landing
	elif axis:
		var x := clampf(p.x+speed*axis,245,1500)
		# The opening barricade and stall are physical stops on the way east.
		if s.flow.stage=="walk" and axis>0:
			for stop in ["well","stall"]:
				if m.places.has(stop): x=minf(x,maxf(p.x,m.places[stop][0]))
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
				m.player.begin_flight(p)
		else:
			p.x = move_toward(p.x,target,speed)
			if p.x==target:
				arrived = m.goal
				if arrived=="": m.cancel_walk()
	var distance: float = m.player.position.distance_to(p)
	if distance>0.0: m.facing = 1 if p.x>m.player.position.x else -1
	m.player.position = p
	m._moving = distance>0.0
	m.player.pose(m.facing,m._moving)
	if m._moving: m.player.travel(motion,distance)
	if landed:
		s.level += m.stair
		m.stair = 0
		m.stair_phase = ""
	if not m.stair: s.feet = p
	if arrived!="": m.arrive(arrived)
