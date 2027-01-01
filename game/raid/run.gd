extends RefCounted

const Equipment=preload("res://pack/field_gear.gd")
const ReturnLoad=preload("res://pack/return_load.gd")
const DURATION := 480.0
const EXIT_X := 320.0
const HOLD := 2.0
const TIME_EPSILON := 1.0e-9
const WINDUP := 0.88
const RUSH := 0.62
const RUSH_SPEED := 246.0
const CONTACT := 39.0
const ARRIVAL := 1.75
const SIGHT_LINE := 248.
const CLEARANCE := 57.
const EVADE_REACH := 224.
const WATER_SAVING := 2.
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
var air_capacity:=0.
var health := 3
var lethal := false
var patrol_x := 1170.0
var direction := -1
var grace := 0.0
var exit_time := 0.0
var escaped := false
var _resolved := false
var last_hit := false
var committed := false
var wound_detail := ""
var snatch_warning := ""
var spill_line := ""
var _snatch := {}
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
const Patrol = preload("res://raid/patrol_sense.gd")
var _foot := Vector2.INF
var _resuming := false

func link(s) -> void:
	encounter.link(s)
	if _resuming and s.harbor.roaming:
		# 读档后先重新给出警告，防止从冲撞接触帧直接结算伤害。
		for actor in patrols:
			if not actor.gone and actor.state in ["alert","rush"]:
				actor.state="alert"
				actor.delay=maxf(WINDUP,actor.delay)
				actor.erase("sense")
	_resuming=false

func noise(x:float, level:int, radius:=390.) -> void:
	var s=encounter.session()
	if not untimed or not s or not s.harbor.roaming or not active(s): return
	for actor:Dictionary in patrols:
		Patrol.hear(actor,x,level,radius)

func active(s) -> bool:
	return s.away() and s.ending.is_empty() and health>0 and not lethal and not escaped and remaining>0 and not _resolved

func carrying() -> bool:
	return untimed and encounter.cycle=="carry"

# 实际移动、碰撞和绘制使用同一组脚点。
func prepare(seconds: int, door: Array, levels: Array, saved: Array, crossing:=false) -> void:
	encounter.cancel()
	_snatch={}
	snatch_warning=""
	spill_line=""
	_foot=Vector2.INF
	_resuming=false
	_resolved = false
	escaped = false
	exit_time = 0.0
	if air_capacity==0.: remaining=float(seconds)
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
			if old.has("sense"): Patrol.restore(entry,old.sense)
			if old.has("peaceful"): entry.peaceful=old.peaceful
			if old.get("named",false)==true: entry.named=true
			if old.get("started",false)==true:
				entry.merge({"started":true,"marks":clampi(int(old.get("marks",3)),0,3),
					"points":clampi(int(old.get("points",0)),0,2),"safe":old.get("safe",false)==true,
					"ordinary":clampi(int(old.get("ordinary",0)),0,3),"live":old.get("live",false)==true,
					"tracks":old.tracks if old.get("tracks") is Array else []})
			# 追出巡逻线后读档，仍从当时的街面脚点回稳。
			entry.x = clampf(float(old.get("x",entry.x)),245. if entry.has("sense") else 418.,1405. if entry.has("sense") else 1192.)
			entry.dir = 1 if old.get("dir",entry.dir)>0 else -1
			entry.gone = bool(old.get("gone",false))
			if entry.gone and old.get("down",false)==true: entry.down=true
			if old.get("state") in ["alert","rush","rest","leave"]:
				entry.state = old.state
				if old.get("delay") is float or old.get("delay") is int:
					var inspecting:bool=entry.state=="rest" and entry.get("sense",{}).get("task")=="scan"
					entry.delay = clampf(old.delay,0.0,Patrol.ANSWER_SCAN if inspecting else RECOVER)
			# 进门时不会重播前一次离开前尚未结束的受击动画。
			if crossing and entry.get("down",false): entry.delay=0.
		patrols.append(entry)
	_sync()

func _sync() -> void:
	if patrols.is_empty(): return
	patrol_x = patrols[0].x
	direction = patrols[0].dir

func reassess(s) -> void:
	if not s.harbor.roaming: return
	for actor:Dictionary in patrols:
		actor.peaceful=s.harbor.trail.People.peaceful(s,actor.floor)
		if not actor.peaceful or actor.gone: continue
		if is_same(actor,encounter.target): encounter.cancel()
		if actor.state in ["alert","rush"] or actor.get("sense",{}).get("task") in ["challenge","watch"]:
			actor.state="walk"
			actor.delay=0.
			actor.erase("sense")

# 从门槛、近路或渡船真正落脚后再布置巡逻。不用于读档，不填回已消去的墨痕。
func land(s) -> void:
	if not untimed or s.flow.stage!="trading": return
	reassess(s)
	for actor: Dictionary in patrols:
		if actor.gone: continue
		if actor.state in ["alert","rush"]:
			actor.state="walk"
			actor.delay=0.
			actor.erase("sense")
		if actor.floor!=s.level: continue
		grace=maxf(grace,ARRIVAL)
		actor.x=maxf(actor.x,_lane_start(actor))
		if absf(actor.x-s.feet.x)>=SIGHT_LINE: continue
		var side:=1 if actor.x>s.feet.x else -1
		var trial:float=s.feet.x+side*SIGHT_LINE
		if trial<_lane_start(actor) or trial>1192.: side*=-1
		actor.x=clampf(s.feet.x+side*SIGHT_LINE,_lane_start(actor),1192.)
		actor.dir=-side
	_sync()

# 配餐台留给小满、交接人和箱子。正常行走时让出工位，冲过来仍能打断交接。
func _lane_start(actor:Dictionary) -> float:
	if not untimed or actor.floor!=1: return 418.
	var s=encounter.session()
	if not s or s.harbor.area!="ferry": return 418.
	return 912. if s.neighbours.table(s)!="" else 697.

func danger(s) -> bool:
	if not untimed or not active(s) or grace>0. or slip>0.: return false
	for actor:Dictionary in patrols:
		if actor.floor==s.level and not actor.gone and actor.state in ["alert","rush"] and absf(actor.x-s.feet.x)<=230.:
			return true
	return false

func nearby(x: float, level: int, reach := 150.0) -> bool:
	for actor: Dictionary in patrols:
		if actor.get("peaceful",false): continue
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
			if health <= 1: return "体力不够了，放轻脚步绕过去。"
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
func pulse(x: float,level: int,sneaking:=false) -> String:
	if untimed: return encounter.command(self,"hit",x,level,sneaking)
	if grace>0 or slip>0: return "脚步还没站稳"
	for actor in patrols:
		if actor.gone or actor.floor!=level or absf(actor.x-x)>125: continue
		if health<=1: return "体力不够了，放轻脚步绕过去。"
		pulse_dir=1 if actor.x>x else -1
		confront(x,level)
		echo=0.
		flare=FLASH
		pulse_floor=level
		flare_from=Vector2(x+31.*pulse_dir,765.-level*150.-68.)
		return ""
	return "附近没有巡逻"

func begin(pressure: int) -> void:
	lethal = false
	prepare(int(DURATION), [EXIT_X,1], [1], [])
	# 现代夜探只在真实碰撞时记伤。滤罐耗尽单独处理。
	health = 2 if not untimed and pressure >= 2 else 3
	grace = 0.0
	exit_time = 0.0
	escaped = false
	rest = 0
	forewarn = false

func _raincoat(s) -> bool:
	return s.harbor.area=="street" and Equipment.ready(s.inv,"躯干","raincoat") and s.weather_name() in ["雨天","暴雨","酸雨"]

static func water_saving(s) -> float:
	if s.flow.modern and s.flow.stage=="trading" and s.body.water>=s.body.WATER and s.body.illness==0:
		return WATER_SAVING
	return 0.

func evade_cost(s) -> float:
	var relief:=2. if Equipment.ready(s.inv,"脚部","boots") else 0.
	if _raincoat(s): relief+=1.
	return maxf(1.,6.+4.*s.inv.weight()/float(s.inv.limit())-relief-water_saving(s))

func evade(x: float, level: int, dir: int) -> bool:
	if carrying(): return false
	if rest>0 or shaken>0 or health<=0 or remaining<=0 or not nearby(x,level,EVADE_REACH): return false
	var s=encounter.session()
	if untimed and s:
		if not active(s): return false
		var cost:=evade_cost(s)
		if s.body.stamina<cost:
			encounter._say("脚下发软，试试静步绕开。")
			return false
		s.body.stamina-=cost
		Equipment.spend(s.inv,"脚部","boots")
		if _raincoat(s): Equipment.spend(s.inv,"躯干","raincoat")
		# 起手时就按下提示键也应有效，不能等玩家闪完后再转身锁定。
		for actor: Dictionary in patrols:
			if not actor.gone and actor.floor==level and actor.state=="alert" and absf(x-actor.x)<=EVADE_REACH:
				_recover(actor)
	sway = 1 if dir>=0 else -1
	slip = SLIP
	rest = REST
	return true

func _recover(actor: Dictionary) -> void:
	if is_same(_snatch.get("actor"),actor): _snatch={}
	actor.state = "rest"
	actor.delay = RECOVER

func _bump(actor: Dictionary) -> void:
	var attempt:=_snatch if actor.get("state")=="rush" and is_same(_snatch.get("actor"),actor) else {}
	_recover(actor)
	if slip>0 or grace>0: return
	health -= 1
	committed=untimed
	last_hit = true
	wound_detail=""
	if untimed:
		var interrupted:bool=encounter.cycle!="" and not encounter.landed
		var handover:=carrying()
		var kept:bool=encounter.interrupt()
		if interrupted:
			wound_detail="保住一箱" if kept else ("交接中断" if handover else "动作中断")
		encounter.linger=0.
		encounter.label=""
		shaken=0. if kept else .26
	else:
		shaken=.26
	grace = 3.2
	var s=encounter.session()
	if untimed and s and s.away():
		s.body.injury=mini(2,s.body.injury+1)
		var loss:=10. if Equipment.spend(s.inv,"头部","cap") else 15.
		s.body.stamina=maxf(0.,s.body.stamina-loss)
		lethal=health<=0 and s.harbor.area=="depot" and actor.floor==0
		if attempt and active(s) and s.harbor.roaming and actor.floor==s.level and not actor.gone and not actor.get("peaceful",false):
			if s.inv.spill_find(attempt.id,attempt.room,true):
				spill_line="%s掉在%s旁，去捡回来。"%[attempt.name,s.harbor.TrailRun.Receptacles.label(attempt.room)]
				s.changed()
		if lethal:
			s.die(["探索事故"])

func _advance(actor: Dictionary, dt: float, x: float, level: int, quiet: bool, roaming=null, lit:=false, mist:=false) -> void:
	if actor.get("flash",0.)>0: actor.flash=maxf(0.,actor.flash-dt)
	var same: bool = actor.floor==level
	var gap := absf(actor.x-x)
	var active_dt := minf(dt,actor.delay)
	actor.delay = maxf(0.0,actor.delay-dt)
	if actor.gone:
		if actor.delay>0 and not actor.get("down",false): actor.x = clampf(actor.x+dt*actor.dir*98,418,1192)
		return
	if roaming and actor.state!="rush":
		Patrol.advance(self,roaming,actor,dt,x,level,quiet,lit,mist)
		return
	# 冲撞接触后退开半步。避让也适用于玩家停在巡逻员脚点的情形。
	if untimed and same and gap<CLEARANCE and actor.state!="rush" and slip<=0.:
		var side:=1 if actor.x>x else -1
		if x+side*CLEARANCE<418. or x+side*CLEARANCE>1192.: side*=-1
		actor.x=move_toward(actor.x,x+side*CLEARANCE,dt*280.)
		gap=absf(actor.x-x)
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
			var ahead:bool=not roaming or (x-actor.x)*actor.dir>=0.
			# 巡逻端点不等于墙。街上冲撞可越过端点，最远到同层玩家的脚点。
			var left:=418.
			var right:=1192.
			if roaming and same and roaming.harbor.area=="street":
				left=minf(left,minf(x,actor.x))
				right=maxf(right,maxf(x,actor.x))
			actor.x = clampf(actor.x+active_dt*actor.dir*RUSH_SPEED,left,right)
			if same and ahead and minf(gap,absf(x-actor.x))<=CONTACT+RUSH_SPEED*TIME_EPSILON:
				_bump(actor)
			elif not same or actor.delay<=0: _recover(actor)
		_:
			var low:=_lane_start(actor)
			if actor.x<=low: actor.dir=1
			elif actor.x>=1192.: actor.dir=-1
			if untimed and same and gap<=CLEARANCE and slip<=0.:
				if quiet or grace>0.:
					actor.state="rest"
					actor.delay=.35
					actor.dir=1 if x>actor.x else -1
					return
			else:
				actor.x=clampf(actor.x+dt*actor.dir*72.,minf(actor.x,low),1192.)
			if not same or quiet or grace>0 or slip>0: return
			if not untimed and _was_quiet and gap<16:
				_bump(actor)
			elif gap<165:
				actor.state = "alert"
				actor.delay = WINDUP
				actor.dir = 1 if x>actor.x else -1
				last_alert = true

func breathe(delta:float) -> bool:
	if air_capacity<=0.: return false
	remaining=maxf(0.,remaining-maxf(0.,delta))
	# 消除逐帧相减落在整秒两侧的浮点尾差，避免表盘与夜探结算相差一秒。
	var whole:=roundf(remaining)
	if absf(remaining-whole)<=TIME_EPSILON: remaining=whole
	if remaining>0.: return false
	_resolved=true
	return true

func tick(delta: float, x: float, floor_id: int, sneaking: bool, use_air:=true) -> String:
	last_hit = false
	snatch_warning=""
	spill_line=""
	wound_detail=""
	committed=false
	last_alert = false
	if _resolved: return ""
	var at_exit := not untimed and floor_id==exit_level and absf(x-exit_x)<48
	if not at_exit: exit_time=0.0
	# 三个时钟只消耗同一段有效时间。先截到本帧内的首个终点，
	# 再模拟到该时刻（含端点），使同刻耗尽体力优先于撤离和超时。
	var to_door := maxf(0,HOLD-exit_time) if at_exit else INF
	var cutoff:=INF if air_capacity>0. and not use_air else remaining
	var elapsed := maxf(0,minf(delta,minf(cutoff,to_door))) if health>0 else 0.0
	var parts := ceili(elapsed*30)
	var dt := elapsed/maxi(1,parts)
	var s=encounter.session() if untimed and not patrols.is_empty() else null
	var roaming=s if s and s.harbor.roaming else null
	var lit:bool=roaming and s.lit()
	var mist:bool=roaming and s.harbor.area=="street" and (s.weather_name() in ["浓雾","暴雨"] or
		s.harbor.TrailRun.StreetLife.obscured(s.harbor.trail))
	if roaming and parts:
		var stride:=absf(_foot.x-x)
		if not sneaking and _foot.y==floor_id and stride>.1 and stride<=elapsed*540.+1.:
			# 走路、奔跑和重物晃动听起来不同。静步仍可从背后接近。
			var load_factor:=ReturnLoad.burden(s)
			var speed:=stride/elapsed/(1.-ReturnLoad.FULL_PENALTY*load_factor)
			var radius:=(132.+maxf(0.,speed-85.)*.48+load_factor*96.)*(.67 if mist else 1.)
			for actor in patrols:
				Patrol.hear(actor,x,floor_id,radius,true)
		_foot=Vector2(x,floor_id)
	for i in parts:
		if untimed: encounter.step(self,dt,x,floor_id,sneaking)
		for actor: Dictionary in patrols:
			_advance(actor,dt,x,floor_id,sneaking,roaming,lit,mist)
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
	if roaming and last_alert and health>1:
		_snatch=Patrol.snatch(s,x,floor_id)
		if _snatch: snatch_warning="他伸手来抢%s，快躲开！"%_snatch.name
	_sync()
	elapsed_trip+=elapsed
	if not untimed: remaining = maxf(0,remaining-elapsed)
	elif use_air: breathe(elapsed)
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
	return {"lethal":lethal,"pulse_dir":pulse_dir,"pulse_floor":pulse_floor,
		"flare":flare,"flare_x":flare_from.x,"flare_y":flare_from.y,
		"encounter":encounter.dump(),"elapsed_trip":elapsed_trip,"time": remaining, "health": health, "x": patrol_x, "direction":direction,
		"air_capacity":air_capacity,
		"slip":slip,"sway":sway,"rest":rest,"shaken":shaken,"echo":echo,
		"forewarn":forewarn,"heads_up":heads_up,"quiet":_was_quiet,
		"grace":grace, "hold":exit_time, "escaped":escaped, "patrols":patrols.duplicate(true),
		"exit_x":exit_x, "exit_level":exit_level,"cleared":cleared}

func restore(data: Dictionary) -> bool:
	for key in ["lethal","forewarn","quiet","escaped"]:
		if not data.get(key) is bool: return false
	for key in ["pulse_dir","pulse_floor","flare","flare_x","flare_y","elapsed_trip","time","air_capacity","health","x","direction",
			"slip","sway","rest","shaken","echo","heads_up","grace","hold","exit_x","exit_level","cleared"]:
		if typeof(data.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(data[key]): return false
	if not data.get("patrols") is Array or not data.get("encounter") is Dictionary: return false
	if data.air_capacity<0 or data.air_capacity>DURATION: return false
	if data.time<0 or data.time>DURATION or data.elapsed_trip<0: return false
	var fight:Dictionary=data.encounter
	if not fight.get("cycle") is String or not fight.get("landed") is bool or not fight.get("cargo") is String: return false
	if not Equipment.Mods.valid_attack(fight): return false
	if typeof(fight.get("elapsed")) not in [TYPE_INT,TYPE_FLOAT]: return false
	var floors:=[]
	for actor in data.patrols:
		if not actor is Dictionary or not actor.get("gone") is bool: return false
		if actor.has("peaceful") and not actor.peaceful is bool: return false
		if actor.has("sense") and not Patrol.valid(actor.sense): return false
		if actor.get("peaceful",false) and (actor.get("live",false) or actor.get("state") in ["alert","rush"]): return false
		# JSON 数值读回为 float。数组成员检查区分 1 和 1.0，先验数值再比值。
		for key in ["dir","floor","x"]:
			if typeof(actor.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(actor[key]): return false
		if absf(actor.dir)!=1. or actor.floor<0 or actor.floor>3 or actor.floor!=int(actor.floor): return false
		floors.append(int(actor.floor))
	lethal=data.lethal
	prepare(0,[data.exit_x,data.exit_level],floors,data.patrols)
	_resuming=true
	encounter.restore(self,fight)
	pulse_dir=1 if data.pulse_dir>0 else -1
	pulse_floor=clampi(int(data.pulse_floor),0,3)
	flare=clampf(float(data.flare),0.,FLASH)
	flare_from=Vector2(float(data.flare_x),float(data.flare_y))
	cleared = int(data.cleared)
	elapsed_trip=float(data.elapsed_trip)
	remaining = float(data.time)
	air_capacity=float(data.air_capacity)
	health = int(data.health)
	patrol_x = float(data.x)
	direction = int(data.direction)
	grace = float(data.grace)
	exit_time = float(data.hold)
	escaped = bool(data.escaped)
	_resolved = escaped or remaining<=0 or health<=0
	slip = clampf(float(data.slip),0,SLIP)
	sway = 1 if int(data.sway)>0 else -1
	rest = clampf(float(data.rest),0,REST)
	shaken = clampf(float(data.shaken),0,0.26)
	echo = clampf(float(data.echo),0,FADE)
	forewarn = data.forewarn
	heads_up = clampf(float(data.heads_up),0,1.55)
	_was_quiet = data.quiet
	return true
