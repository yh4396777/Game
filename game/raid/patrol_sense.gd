extends RefCounted
## 只用于连续夜探。动作仍沿用 walk/rest/alert/rush，让牌面、侧闪和响应窗口共用同一组时钟。
const MODES := ["pace","listen","search","scan","turn","watch","challenge","yield","hold","answer"]
const RIGHT := 1192.
const RECEIVERS:={"crane":548,"tunnel":487,"roofbar":493}
const ANSWER_SCAN:=2.15

static func _task(a: Dictionary, mode: String, point: float, time: float) -> void:
	a.sense={"task":mode,"point":point,"time":time}

static func valid(data:Variant)->bool:
	if not data is Dictionary or data.get("task") not in MODES: return false
	for key in ["point","time"]:
		if typeof(data.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(data[key]): return false
	if data.point<0. or data.point>1600. or data.time<0. or data.time>6.: return false
	if data.task=="answer":
		return data.time>0. and data.point==int(data.point) and int(data.point) in RECEIVERS.values()
	return true

static func restore(a: Dictionary, data: Variant) -> void:
	if valid(data): _task(a,data.task,data.point,data.time)

static func _pause(a: Dictionary, mode: String, at: float, seconds: float) -> void:
	_task(a,mode,at,0.)
	a.state="rest"
	a.delay=seconds

static func hear(a: Dictionary, x: float, level: int, radius: float, footstep:=false) -> void:
	if a.gone or level!=a.floor or absf(x-a.x)>radius: return
	if a.state in ["rush","alert"]: return
	# 脚步只触发一次回头。听声后调查的是响声所在的脚点，没有持续追踪。
	if footstep:
		if a.state!="walk" or (x-a.x)*a.dir>=0. or a.get("sense",{}).get("task","pace")!="pace": return
	elif a.state=="rest":
		# 同一只箱子反复响不能让已看见玩家的守卫停在听声动作上。
		var mind:Dictionary=a.get("sense",{})
		if mind.get("task") not in ["listen","scan","turn"]: return
		if mind.task=="listen" and absf(mind.point-x)<4.: return
	_pause(a,"listen",x,.27 if footstep else .16)

# 岗位呼铃有固定的响处。走过去按铃盒，和只听见一下异响、找不到来源不同。
static func answer(a:Dictionary,point:float,level:int)->void:
	if a.gone or a.floor!=level or a.get("peaceful",false) or a.get("live",false) or absf(a.x-point)>770.: return
	if a.state not in ["walk","rest"] or a.get("sense",{}).get("task","pace") not in ["pace","turn","scan"]: return
	if a.state=="rest" and absf(a.x-point)<4.: return
	_task(a,"answer",point,6.)
	a.state="rest"
	a.delay=.16

## 起手时就定下盯上的货。只在现场有同层、能重新打开的箱柜时才会被抢落。
static func snatch(s,x:float,level:int) -> Dictionary:
	var guard:Dictionary={}
	for actor in s.run.patrols:
		if actor.floor!=level or actor.gone or actor.get("peaceful",false) or actor.state!="alert": continue
		if actor.get("sense",{}).get("task")=="challenge":
			guard=actor
			break
	if guard.is_empty(): return {}
	var room:=""
	var nearest:=INF
	var points:Dictionary=load("res://world/locations.gd").get_map(s)
	for id in points:
		if points[id][1]!=level or not s.inv.field.is_box(id): continue
		if s.harbor.TrailRun.Receptacles.kind(id)=="salvage": continue
		# 不牵动未启用的室内箱柜及其三日清货时钟。
		if s.inv.field.ROOMS.has(id) and not s.inv.field.cycles.has(id): continue
		var distance:=absf(points[id][0]-x)
		if distance<nearest:
			nearest=distance
			room=id
	if room=="": return {}
	var chosen:={}
	var mass:=0
	for item in s.inv.pending_loot():
		var grams:int=s.inv.grams_of(item)
		if grams>mass and s.inv.spill_find(item.id,room):
			mass=grams
			chosen={"actor":guard,"room":room,"id":item.id,"name":s.inv.info(item.kind).name}
	return chosen

static func _search(a: Dictionary, point: float) -> void:
	_task(a,"search",point,4.)
	a.state="walk"
	a.delay=0.
	if absf(a.x-point)>3.: a.dir=1 if point>a.x else -1

static func _idle(a: Dictionary) -> void:
	a.state="walk"
	a.delay=0.
	_task(a,"pace",a.x,0.)

static func _challenge(run,a: Dictionary, x: float) -> void:
	_task(a,"challenge",x,0.)
	a.state="alert"
	a.delay=maxf(a.delay,run.WINDUP)
	run.last_alert=true

static func advance(run,s,a: Dictionary,dt: float,x: float,level: int,quiet: bool,lit: bool,mist: bool) -> void:
	if not a.has("sense"): _task(a,"pace",a.x,0.)
	var mind: Dictionary=a.sense
	var low: float=run._lane_start(a)
	var gap:=absf(a.x-x)
	var same: bool=a.floor==level
	if a.get("peaceful",false):
		# 近身时让路，远处仍然能听见铃响、回头寻声。没有战斗预警。
		if same and gap<74. and a.state=="walk" and mind.task in ["pace","search"]:
			_yield_ground(a,x,low)
		same=false
	var facing: bool=(x-a.x)*a.dir>=0.
	var range_x:=144. if mist else 193.
	if lit: range_x+=32.
	if quiet: range_x=minf(range_x,108. if lit else 58.)
	var visible: bool=same and facing and gap<=range_x and run.slip<=0.
	var exhausted: bool=a.get("marks",3)<=1 and not a.get("named",false)
	if same and run.forewarn and gap<=306 and gap>164:
		run.forewarn=false
		run.heads_up=1.55

	if a.state=="alert":
		# 门响和玩家的主动还击已有明确来源，不能跳过起手时间。
		if mind.task!="challenge":
			if same and gap<=230.:
				if gap>2.: a.dir=1 if x>a.x else -1
				_challenge(run,a,x)
			else: run._recover(a)
			return
		if not visible or gap>188.:
			_search(a,mind.point)
			return
		mind.point=x
		if exhausted:
			_yield_ground(a,x,low)
		elif run.last_alert or run.grace>0.:
			# 一帧内可能含几十次物理细分。至少画过一次完整预警再开始倒数。
			a.delay=maxf(a.delay,run.WINDUP)
		elif a.delay<=0.:
			a.state="rush"
			a.delay=run.RUSH
			a.flash=run.FLASH
			a.flash_x=a.x+a.dir*26.
		return

	if a.state=="rest":
		# 侧闪、接话、冲撞落空都用原有的回稳时间。
		if mind.task=="watch":
			if not visible or run.grace>0.:
				_search(a,mind.point)
			elif exhausted: _yield_ground(a,x,low)
			elif a.delay<=0.: _challenge(run,a,x)
			else: mind.point=x
			return
		if a.delay>0.: return
		match mind.task:
			"listen": _search(a,mind.point)
			"answer":
				a.state="walk"
				if absf(a.x-mind.point)>3.: a.dir=1 if mind.point>a.x else -1
			"turn","scan":
				a.dir=-a.dir
				_idle(a)
			_: _idle(a)
		return

	if mind.task=="yield":
		mind.time-=dt
		a.x=move_toward(a.x,mind.point,dt*109.)
		if mind.time<=0. or absf(a.x-mind.point)<2.: _pause(a,"turn",a.x,.97)
		return
	if visible and run.grace<=0.:
		# 过路人无意纠缠，仓库看守守住近处，报幕人会多等一会儿听回应。
		var reach:=128. if s.harbor.area=="street" else 157.
		if mind.task=="search": reach=165.
		if gap<=reach:
			if exhausted:
				_yield_ground(a,x,low)
				return
			var wait:=.39 if s.harbor.area=="street" else .22
			if quiet: wait=.62
			if a.get("named",false): wait=.52
			_pause(a,"watch",x,wait)
			return
		if mind.task=="search": mind.point=x

	if mind.task=="answer":
		mind.time-=dt
		var source:=clampf(mind.point,low,RIGHT)
		# 与平常循声慢找不同，听到当班急铃会快步赶到固定的接收端。
		a.x=move_toward(a.x,source,dt*154.)
		if absf(a.x-source)<2. or mind.time<=0.: _pause(a,"scan",a.x,ANSWER_SCAN)
		return
	if mind.task=="search":
		mind.time-=dt
		var dest:=clampf(mind.point,low,RIGHT)
		a.x=move_toward(a.x,dest,dt*96.)
		if absf(a.x-dest)<2. or mind.time<=0.: _pause(a,"scan",a.x,.71)
		return
	a.x=clampf(a.x+dt*float(a.dir)*66.,minf(a.x,low),maxf(a.x,RIGHT))
	if (a.x<=low and a.dir<0) or (a.x>=RIGHT and a.dir>0):
		_pause(a,"turn",a.x,.42+float(a.floor)*.08)

static func _yield_ground(a: Dictionary,x: float,low: float) -> void:
	var side:=1 if a.x>x else -1
	var dest:=clampf(a.x+side*148.,low,RIGHT)
	if absf(dest-a.x)<15.:
		_pause(a,"hold",a.x,1.5)
		return
	a.dir=side
	a.state="walk"
	a.delay=0.
	_task(a,"yield",dest,1.5)
