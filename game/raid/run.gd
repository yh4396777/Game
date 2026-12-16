extends RefCounted

const DURATION := 480.0
const EXIT_X := 320.0
const HOLD := 2.0
const TIME_EPSILON := 1.0e-9
const WINDUP := 0.88
const RUSH := 0.62
const RUSH_SPEED := 246.0
const CONTACT := 39.0
const RECOVER := 1.8
const FADE := 0.6
const FLASH := .32
var flare := 0.
var flare_from := Vector2.ZERO
var pulse_dir := 1
var pulse_floor := 1
const SLIP := 0.24
const REST := 1.85
var untimed := false
var elapsed_trip := 0.0
var remaining := DURATION
var health := 3
var patrol_x := 1170.0
var direction := -1
var grace := 0.0
var exit_time := 0.0
var escaped := false
var _resolved := false
var last_hit := false
var exit_x := EXIT_X
var exit_level := 1
var patrols: Array = []
var cleared := 0
var last_alert := false
var slip := 0.0
var sway := 1
var rest := 0.0
var shaken := 0.0
var echo := 0.0
var forewarn := false
var heads_up := 0.0
var _was_quiet := false
var encounter=preload("res://raid/encounter.gd").new()

func link(s) -> void:
	encounter.link(s)

func carrying() -> bool:
	return untimed and encounter.cycle=="carry"

# 保留单巡逻旧存档的坐标接口。实际移动、碰撞和绘制使用同一组脚点。
func prepare(seconds: int, door: Array, levels: Array, saved: Array, crossing:=false) -> void:
	encounter.cancel()
	_resolved = false
	escaped = false
	exit_time = 0.0
	remaining = float(seconds)
	exit_x = float(door[0])
	exit_level = int(door[1])
	patrols.clear()
	cleared = 0
	if not crossing:
		slip = 0.0
		shaken = 0.0
		heads_up = 0.0
		_was_quiet = false
	echo = 0.0
	flare = 0.0
	for index in levels.size():
		var entry := {"x":1170.0-index*263.0,"dir":-1 if index%2==0 else 1,"floor":int(levels[index]),"gone":false,
			"state":"walk","delay":0.0}
		if exit_x>800 and index==0:
			entry.x = 472.0
			entry.dir = 1
		if index < saved.size() and saved[index] is Dictionary:
			var old: Dictionary = saved[index]
			if old.get("started",false)==true:
				entry.merge({"started":true,"marks":clampi(int(old.get("marks",3)),0,3),
					"points":clampi(int(old.get("points",0)),0,2),"safe":old.get("safe",false)==true,
					"ordinary":clampi(int(old.get("ordinary",0)),0,3),"live":old.get("live",false)==true,
					"tracks":old.tracks if old.get("tracks") is Array else []})
			entry.x = clampf(float(old.get("x",entry.x)),418,1192)
			entry.dir = 1 if old.get("dir",entry.dir)>0 else -1
			entry.gone = bool(old.get("gone",false))
			if old.get("state") in ["alert","rush","rest","leave"]:
				entry.state = old.state
				if old.get("delay") is float or old.get("delay") is int:
					entry.delay = clampf(old.delay,0.0,RECOVER)
		patrols.append(entry)
	_sync()

func _sync() -> void:
	if patrols.is_empty(): return
	patrol_x = patrols[0].x
	direction = patrols[0].dir

func nearby(x: float, level: int, reach := 150.0) -> bool:
	for actor: Dictionary in patrols:
		if not actor.gone and actor.floor == level and absf(x-actor.x) <= reach:
			return true
	return false

func confront(x: float, level: int, session = null) -> String:
	if untimed:
		var result:String=encounter.command(self,"reply",x,level)
		return result if result!="" else ("回声匣  ·  回放一次" if encounter.cycle=="echo" else "接话")
	if grace > 0 or slip>0: return "脚步还没站稳"
	for actor: Dictionary in patrols:
		if actor.gone or actor.floor != level or absf(x-actor.x)>125: continue
		var played: bool = session!=null and session.use_echo()
		if not played:
			if health <= 1: return "体力不足，按 Shift 静步绕行"
			health -= 1
		echo = FADE
		actor.state = "leave"
		actor.delay = FADE
		actor.dir = 1 if actor.x>x else -1
		actor.gone = true
		cleared += 1
		grace = 1.25
		if played: return "回声匣响了，脚步声渐渐远去"
		return "脚步声远了  ·  体力 −1"
	return "附近没有巡逻"

# Same proximity and stamina cost as a call. A pulse never consumes a recording.
func pulse(x: float,level: int) -> String:
	if untimed: return encounter.command(self,"hit",x,level)
	if grace>0 or slip>0: return "脚步还没站稳"
	for actor in patrols:
		if actor.gone or actor.floor!=level or absf(actor.x-x)>125: continue
		if health<=1: return "体力不足，按 Shift 静步绕行"
		pulse_dir=1 if actor.x>x else -1
		confront(x,level)
		echo=0.
		flare=FLASH
		pulse_floor=level
		flare_from=Vector2(x+31.*pulse_dir,765.-level*150.-68.)
		return ""
	return "附近没有巡逻"

func begin(pressure: int) -> void:
	prepare(int(DURATION), [EXIT_X,1], [1], [])
	# 无时限夜探只在真实碰撞时记伤。旧版限时路线保留原结算。
	health = 2 if not untimed and pressure >= 2 else 3
	grace = 0.0
	exit_time = 0.0
	escaped = false
	rest = 0
	forewarn = false

func evade(x: float, level: int, dir: int) -> bool:
	if carrying(): return false
	if rest>0 or shaken>0 or health<=0 or remaining<=0 or not nearby(x,level,224): return false
	sway = 1 if dir>=0 else -1
	slip = SLIP
	rest = REST
	return true

func _recover(actor: Dictionary) -> void:
	actor.state = "rest"
	actor.delay = RECOVER

func _bump(actor: Dictionary) -> void:
	_recover(actor)
	if slip>0 or grace>0: return
	health -= 1
	last_hit = true
	shaken = 0. if untimed and encounter.interrupt() else 0.26
	grace = 3.2

func _advance(actor: Dictionary, dt: float, x: float, level: int, quiet: bool) -> void:
	if actor.get("flash",0.)>0: actor.flash=maxf(0.,actor.flash-dt)
	var same: bool = actor.floor==level
	var gap := absf(actor.x-x)
	var active_dt := minf(dt,actor.delay)
	actor.delay = maxf(0.0,actor.delay-dt)
	if actor.gone:
		if actor.delay>0: actor.x = clampf(actor.x+dt*actor.dir*98,418,1192)
		return
	if same and forewarn and gap<=306 and gap>164:
		forewarn = false
		heads_up = 1.55
	match actor.state:
		"rest":
			if actor.delay<=0:
				actor.state = "walk"
				actor.dir *= -1
		"alert":
			if not same or gap>230 or (quiet and gap>58):
				_recover(actor)
				return
			if gap>2: actor.dir = 1 if x>actor.x else -1
			if actor.delay<=0:
				actor.state = "rush"
				actor.delay = RUSH
				actor.flash = FLASH
				actor.flash_x = actor.x+actor.dir*26.
		"rush":
			# 短促的追逐有固定方向。离开这层或在接触时侧闪，追逐就会落空。
			actor.x = clampf(actor.x+active_dt*actor.dir*RUSH_SPEED,418,1192)
			if same and minf(gap,absf(x-actor.x))<=CONTACT+RUSH_SPEED*TIME_EPSILON:
				_bump(actor)
			elif not same or actor.delay<=0: _recover(actor)
		_:
			actor.x = clampf(actor.x+dt*actor.dir*72,418,1192)
			if actor.x<=418 or actor.x>=1192: actor.dir *= -1
			if not same or quiet or grace>0 or slip>0: return
			if not untimed and _was_quiet and gap<16:
				_bump(actor)
			elif gap<165:
				actor.state = "alert"
				actor.delay = WINDUP
				actor.dir = 1 if x>actor.x else -1
				last_alert = true

func tick(delta: float, x: float, floor_id: int, sneaking: bool) -> String:
	last_hit = false
	last_alert = false
	if _resolved: return ""
	var at_exit := not untimed and floor_id==exit_level and absf(x-exit_x)<48
	if not at_exit: exit_time=0.0
	# 三个时钟只消耗同一段有效时间。先截到本帧内的首个终点，
	# 再模拟到该时刻（含端点），使同刻耗尽体力优先于撤离和超时。
	var to_door := maxf(0,HOLD-exit_time) if at_exit else INF
	var elapsed := maxf(0,minf(delta,minf(remaining,to_door))) if health>0 else 0.0
	var parts := ceili(elapsed*30)
	var dt := elapsed/maxi(1,parts)
	for i in parts:
		if untimed: encounter.step(self,dt,x,floor_id)
		for actor: Dictionary in patrols:
			_advance(actor,dt,x,floor_id,sneaking)
		_was_quiet = sneaking
		slip = maxf(0,slip-dt)
		grace = maxf(0,grace-dt)
		rest = maxf(0,rest-dt)
		shaken = maxf(0,shaken-dt)
		echo = maxf(0,echo-dt)
		flare = maxf(0,flare-dt)
		heads_up = maxf(0,heads_up-dt)
		if health<=0:
			elapsed=dt*(i+1)
			break
	_sync()
	elapsed_trip+=elapsed
	if not untimed: remaining = maxf(0,remaining-elapsed)
	if remaining<=TIME_EPSILON: remaining=0.0
	if at_exit:
		exit_time+=elapsed
		if HOLD-exit_time<=TIME_EPSILON: exit_time=HOLD
	if health<=0 or exit_time==HOLD or remaining==0.0:
		_resolved=true
		escaped=health>0 and exit_time==HOLD
		return "escaped" if escaped else "failed"
	return ""

func dump() -> Dictionary:
	return {"encounter":encounter.dump(),"elapsed_trip":elapsed_trip,"time": remaining, "health": health, "x": patrol_x, "direction":direction,
		"slip":slip,"sway":sway,"rest":rest,"shaken":shaken,"echo":echo,
		"forewarn":forewarn,"heads_up":heads_up,"quiet":_was_quiet,
		"grace":grace, "hold":exit_time, "escaped":escaped, "patrols":patrols.duplicate(true),
		"exit_x":exit_x, "exit_level":exit_level,"cleared":cleared}

func restore(data: Dictionary) -> void:
	var saved: Array = data.get("patrols",[])
	var floors := saved.map(func(a): return clampi(int(a.floor),0,3))
	if not data.has("patrols"):
		saved = [{"x":data.x,"dir":data.direction}]
		floors = [1]
	prepare(0, [data.get("exit_x",EXIT_X),data.get("exit_level",1)],floors,saved)
	if data.get("encounter",{}) is Dictionary: encounter.restore(self,data.get("encounter",{}))
	cleared = int(data.get("cleared",0))
	elapsed_trip=float(data.get("elapsed_trip",0))
	remaining = float(data.time)
	health = int(data.health)
	patrol_x = float(data.x)
	direction = int(data.direction)
	grace = float(data.grace)
	exit_time = float(data.hold)
	escaped = bool(data.escaped)
	_resolved = escaped or remaining<=0 or health<=0
	slip = clampf(float(data.get("slip",0)),0,SLIP)
	sway = 1 if int(data.get("sway",1))>0 else -1
	rest = clampf(float(data.get("rest",0)),0,REST)
	shaken = clampf(float(data.get("shaken",0)),0,0.26)
	echo = clampf(float(data.get("echo",0)),0,FADE)
	forewarn = data.get("forewarn",false)
	heads_up = clampf(float(data.get("heads_up",0)),0,1.55)
	_was_quiet = data.get("quiet",false)
