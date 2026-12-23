extends RefCounted
## 老雷的短动作。只读来客与场景，不持有存档，不消耗经营和掉落用的随机数。
const T=preload("res://ui/theme.gd")
const SPAN:={"scan":1.06,"watch":1.96,"bargain":1.22,"listen":1.74}
var gesture:=""
var age:=0.
var _rng:=RandomNumberGenerator.new()
var _session:=0
var _date:=-1
var _away:=false
var _available:=false
var _serving:=false
var _visitor:=""
var _heard:=false
var _visit:=""
var _answered:=""
var _walk:=0.
var _idle:=0.
var _watch_after:=0.
var _cooldown:=0.
var _duration:=1.
var _release:=0.
var _saved:={}

func observe(s,sneak:bool) -> void:
	if _session!=s.get_instance_id() or _date!=s.day.day:
		_session=s.get_instance_id()
		_date=s.day.day
		_rng.seed=hash(["keeper",s.draw_seed,_date])
		_watch_after=_rng.randf_range(5.2,7.4)
		_cooldown=0.
		_answered=""
		_cancel()
	if _away!=s.away():
		_away=s.away()
		_cancel()
	_serving=s.trade.serving and not s.trade.queue.is_empty()
	if _serving:
		var guest:Dictionary=s.trade.queue[0]
		_visitor=guest.id
		_heard=guest.get("heard",false)
		_visit=s.trade.visit_key()
	_available=s.flow.modern and s.flow.stage=="trading" and s.ending.is_empty() and not sneak
	if not _available or not _away: return
	# 危险刚解除时也把手留给玩家。近处的巡逻、抱箱和机关握持都优先。
	if not s.run.active(s) or s.run.encounter.cycle!="" or s.run.shaken>0. or s.run.slip>0.:
		_available=false
		return
	for guard in s.run.patrols:
		if not guard.gone and guard.floor==s.level and absf(guard.x-s.feet.x)<385.:
			_available=false
			return
	var road:Dictionary=s.harbor.trail.road
	if road and s.harbor.TrailRun.Yards.station(s,road.index): _available=false

func _cancel() -> void:
	gesture=""
	age=0.
	_idle=0.
	_walk=0.
	_release=0.

func _begin(id:String) -> void:
	gesture=id
	age=0.
	_release=0.
	_duration=_rng.randf_range(.91,1.1)
	_cooldown=_rng.randf_range(5.1,8.3)

func restore() -> void:
	for joint:Node3D in _saved: joint.basis=_saved[joint]
	_saved.clear()

func _rotate(part:Node3D,target:Basis,w:float) -> void:
	_saved[part]=part.basis
	var scale:Vector3=part.basis.get_scale()
	part.basis=part.basis.orthonormalized().slerp(target,w).scaled_local(scale)

func _head(m,pitch:float,yaw:float,tilt:float,w:float) -> void:
	var angles:Vector3=m.head.rotation
	_rotate(m.head,Basis.from_euler(angles+Vector3(tilt,yaw,pitch)),w)

func pose(m,phase:String,reach:float,lit:bool,dt:float) -> void:
	if not _available or T.reduced or dt>.3 or phase not in ["idle","walk"] or lit or reach>0. or m.station or m.transit!="" or m.impact>0. or m.seated>0. or m.vault>0. or m.examining or m.playing_echo or m._gesture_release>0.:
		_cancel()
		return
	_cooldown=maxf(0.,_cooldown-dt)
	if phase=="walk":
		_walk+=dt
		_idle=0.
		# 迈步会打断读表，手臂在第一步内收回。拿灯、遇袭等上面的分支直接让出关节。
		if gesture!="" and _release<=0.: _release=.2
	elif _serving:
		_idle=0.
		_walk=0.
		if not m.receiving or not m.speaking:
			_cancel()
			return
		if gesture not in ["","bargain","listen"]: _cancel()
		if _visit!=_answered and (_visitor=="broker" or (_visitor=="dockworker" and _heard)):
			_answered=_visit
			_begin("bargain" if _visitor=="broker" else "listen")
	else:
		if gesture in ["bargain","listen"] or m.speaking or m.receiving:
			_cancel()
			return
		_idle+=dt
		if gesture=="" and _cooldown<=0.:
			if _walk>.5: _begin("scan")
			elif not _away and not m._dry and not m._hungry and _idle>=_watch_after:
				_begin("watch")
				_idle=0.
				_watch_after=_rng.randf_range(22.,37.)
		_walk=0.
	if gesture=="": return
	age+=dt
	var t:=age/_duration
	var amount:=1.
	if _release>0.:
		_release=maxf(0.,_release-dt)
		amount=smoothstep(0.,.2,_release)
	if amount<=0. or t>=SPAN[gesture]:
		gesture=""
		return
	var side:float=-m.direction
	match gesture:
		"scan":
			# 义臂先收住，带着下巴瞥一眼来路，肩膀不跟着大幅转身。
			var stop:=amount*smoothstep(0.,.16,t)*(1.-smoothstep(.39,.86,t))
			_rotate(m.joints.Sleeve1,Basis(Vector3.FORWARD,.93),stop*.83)
			var check:=amount*smoothstep(.09,.33,t)*(1.-smoothstep(.55,1.06,t))
			_head(m,-.13,side*.47,side*.06,check)
		"watch":
			# 停表在 Sleeve-1 的外侧。前臂旋转让表盘朝向眼睛，停一下又瞥回去。
			var arm:=amount*smoothstep(0.,.48,t)*(1.-smoothstep(1.35,1.96,t))
			var palm:=Basis(Vector3.UP,.24)*Basis(Vector3.FORWARD,.85)
			var dial:=Basis(Vector3.FORWARD,1.55)*Basis(Vector3.UP,1.94)
			_rotate(m.joints["Arm-1"],palm,arm)
			_rotate(m.joints["Sleeve-1"],dial,arm)
			_rotate(m.joints["Hand-1"],Basis(Vector3.BACK,.15),arm)
			var glance:=amount*smoothstep(.24,.59,t)*(1.-smoothstep(1.22,1.61,t))
			glance*=1.-.31*smoothstep(.83,.96,t)*(1.-smoothstep(.96,1.11,t))
			_rotate(m.head,Basis.from_euler(Vector3(-.045,-.2,.47)),glance)
		"bargain":
			# 压价时短促抬颏，偏开脸，再看回客人。
			var scoff:=amount*smoothstep(.12,.31,t)*(1.-smoothstep(.54,1.22,t))
			_head(m,-.23,-.24*side,.11*side,scoff)
		"listen":
			# 听完港工的难处才俯身点头，给柜台上的交接留出双手。
			var lean:=amount*smoothstep(.08,.59,t)*(1.-smoothstep(1.03,1.74,t))
			var nod:=amount*smoothstep(.51,.77,t)*(1.-smoothstep(.8,1.18,t))
			_rotate(m.spine,Basis.from_euler(m.spine.rotation+Vector3(0,0,.076)),lean)
			_head(m,.18*nod,.08*side*lean,-.085*side*lean,1.)
