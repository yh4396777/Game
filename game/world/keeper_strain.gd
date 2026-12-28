extends RefCounted
## 老雷的身体只影响骨架。受伤时护肋、偏向好腿，饿时护腹，体力见底时屈膝喘气。
## 不从奔跑速度猜身体情况，慢走、背负和低温仍走原动作。
const T=preload("res://ui/theme.gd")
var _owner:=0
var _need:=Vector3.ZERO
var _shown:=Vector3.ZERO
var hurt:=0.
var hungry:=0.
var tired:=0.
var guard:=0.
var clearance:=Vector2.ONE

func observe(s) -> void:
	if _owner!=s.get_instance_id():
		_owner=s.get_instance_id()
		_shown=Vector3.ZERO
	_need=Vector3.ZERO
	if not s.flow.modern or s.flow.stage!="trading": return
	var body=s.body
	if body.injury>0: _need.x=.72 if body.injury==1 else 1.
	if body.hungry(): _need.y=.68+.32*smoothstep(0.,3.*body.FOOD,body.hunger)
	# 低于 25 点体力时，出门只有一次承伤机会。
	_need.z=1.-smoothstep(25.,60.,body.stamina)

func sample(m,phase:String,reach:float,dt:float) -> void:
	var free:bool=(m.role=="" and phase in ["idle","walk"] and m.transit=="" and reach<=0.
		and not m.station and not m.receiving and not m.speaking and not m.examining
		and not m.playing_echo and m.seated<=0. and m.vault<=0. and m.impact<=0. and m.tools.beat=="")
	# 攀梯、操作和受击立刻归还关节。停步、疗伤或吃饱则逐渐舒展。
	_shown=_shown.lerp(_need,1.-exp(-9.*dt)) if free else Vector3.ZERO
	if _shown.length_squared()<.00001: _shown=Vector3.ZERO
	hurt=_shown.x
	hungry=_shown.y
	tired=_shown.z
	guard=maxf(hurt,hungry)
	clearance=Vector2(1.-.58*hurt,1.)*(1.-.36*tired)*(1.-.12*hungry)

func pose(m,equipped:bool) -> float:
	if _shown==Vector3.ZERO: return 0.
	var step:float=cos(TAU*(m.step_phase-.11))*m.pace
	var rest:float=1.-m.pace
	var breath:=0. if T.reduced else sin(m.clock*4.5)
	# 只在本帧的呼吸姿态上追加旋转，不向攀梯或持物的插值目标写回。
	var bend:=.17*hungry+.09*hurt+(.17+.22*rest+.038*breath)*tired
	m.spine.rotation.z+=minf(.50,bend)+.064*hurt*step
	m.spine.rotation.x+=hurt*(.17+.067*step)
	# 转向时仍用同一只手护住身体，侧身让手留在前臂轮廓之外。
	if not equipped: m.spine.rotation.y+=.43*guard*smoothstep(0.,.9,m.root.basis.orthonormalized().x.x)
	m.head.rotation.z+=.14*hungry+.08*hurt+(.18+.036*breath)*tired
	m.spine.position.y-=2.7*hungry+(4.+1.8*breath)*tired
	return hurt*(8.-6.*step)+tired*(11.+12.*rest)+hungry*3.

func protect(m,light:bool,tool:bool,lips:float,quiet:float) -> void:
	if guard<=0. or (light and tool): return
	# 一只手照亮前路或拿工具，另一只手仍能按住衣襟。
	var side:int=1 if light else -1
	var target:=Vector3(-50.,27.,17.*side)
	if hurt>0.: target=target.lerp(Vector3(-49.,82.,31.*side),smoothstep(0.,.54,hurt))
	if lips>0.:
		var across:=lerpf(-20.,11.,smoothstep(11.53,12.29,quiet))
		target=target.lerp(m.head.transform*Vector3(-37.,11.,across),lips)
	m._rest_hand(target,smoothstep(0.,.72,guard),side)
