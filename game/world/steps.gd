extends RefCounted
## 步相来自场景的实际位移。角色的模型空间从头顶到脚底共 461 单位。
## 每个周期有两次着地，每只支撑脚从身前移动到身后各半步。
const LEG := 220.
const ANKLE := 20.
const WALK_YAW := .30
var walking := true
var walk := preload("res://world/walk_cycle.gd").new()
var span := 90.
var riser := 0.
var contact := .5
var lift := Vector2.ZERO
var side := Vector2.ZERO
var forward := Vector2.ZERO
var up := Vector2.ZERO
const SOLE := Vector3(-13.,-20.,0.)
var brake := 0.
var launch := 0.
var pivot := -1
var _age := 0.
var _last_t := 0.
var _last_x := INF
var _facing := 0
var carry := 0.
var _transfer := 0.
var _stop := false
var _guard := false
var _push := false
var _tension := 0.
var _stride_ratio := 1.
var _toe_drag := 0.
var _feet: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var heading:=Vector2.ZERO
var _at_stop:=Vector2.ZERO
var _target: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _from: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _swing := Vector2.ONE
var _dt := 0.

func _lift(i:int) -> void:
	_from[i]=_feet[i]
	_swing[i]=clampf(_dt/_recovery(),0.,1.)

func _recovery() -> float:
	return .124+.021*_tension+(.08*(1.-_stride_ratio) if _push else 0.)

# 以身体朝向旋转前的横版坐标保存鞋底。急停时先移空中脚，再收支撑脚。
# 换向时保留上一帧的支点，直到重心经过它或跨出解剖可达范围。
func transition(m,phase:String,t:float,dt:float) -> void:
	_dt=dt
	walk.advance(m,self,phase,t,dt)
	var world_x:float=m.global_position.x if m.is_inside_tree() else INF
	for i in 2: _swing[i]=minf(1.,_swing[i]+dt/_recovery())
	var guard:bool=m.role=="patrol" and phase=="reach"
	_guard=guard
	var held:bool=m.role=="patrol" and m.last_phase=="reach"
	var flat:bool=(guard or phase in ["idle","walk"]) and (held or m.last_phase in ["idle","walk"])
	var stop:bool=phase=="idle" or guard
	var changed:bool=_facing!=m.direction
	var starting:bool=(held or m.last_phase=="idle") and phase=="walk"
	_age+=dt
	if not m.initialized or not flat or dt>.18:
		pivot=-1
		_swing=Vector2.ONE
		_age=1.
		_tension=0.
		_transfer=0.
		carry=0.
		_stop=false
		_push=false
	elif changed or starting or (stop and m.last_phase=="walk") or (guard!=held and stop):
		_swing=Vector2.ONE
		_target.assign(_feet)
		_at_stop=heading
		if m.role!="" and stop and m.last_phase=="walk" and is_finite(world_x) and is_finite(_last_x):
			# 靠柜第一拍可能刚好跨完最后一点距离。急停时脚下仍留在上一块地板。
			var delta:float=(world_x-_last_x)/(m.global_basis.y.length()*m.root.basis.x.length())
			if absf(delta)<span*.5:
				for i in 2: _target[i].x-=delta
		pivot=0 if _feet[0].y<_feet[1].y else 1
		# 从站姿蹬地时先压住运动方向前方的脚。第一步还没有完整的动捕支撑期。
		if starting and absf(_feet[0].y-_feet[1].y)<1.:
			pivot=0 if (_feet[0].x-_feet[1].x)*m.direction>0. else 1
		_tension=m.burden
		_push=starting
		if not stop: _lift(1-pivot)
		# Let the pelvis travel over the landing ankle as the other foot
		# recovers. A second turn at rest must not introduce another stride.
		# 迟缓时重心稍滞后于支撑脚，输入和场景坐标仍立即响应。
		_transfer=-35.*(1.-_stride_ratio) if starting else 0.
		if stop and m.last_phase=="walk" and not changed:
			_transfer=clampf((_target[pivot].x*m.direction-13.)*.45,0.,32.)
		_age=dt
		_stop=stop
	var delay:=(1.-_stride_ratio)*.18 if _push else 0.
	if pivot>=0:
		if not stop:
			var dx:float=m.direction*4.*span*wrapf(t-_last_t,-.5,.5)
			# 起跑首帧可能仍按慢走的步长推进。场景已移动时用实际走过的距离修正。
			if is_finite(world_x) and is_finite(_last_x) and world_x!=_last_x:
				var moved:float=(world_x-_last_x)/maxf(.000001,m.global_basis.y.length()*m.UNIT)
				if moved*m.direction>0. and absf(moved)<120.: dx=moved
			for i in 2: _target[i].x-=dx
			if _age>.11+delay or absf(_target[pivot].x)>104.:
				_lift(pivot)
				# 抬脚前脚尖仍有短暂的推地过程，不能立即获得躯干的全部横向速度。
				_from[pivot].x-=clampf(dx*.52,-14.,14.)
				pivot=-1
		elif _age>.32: pivot=-1
	# 松开脚以后躯干仍有惯性，不能在换支点那帧瞬间抬高骨盆。
	var pulse:=sin(PI*minf(1.,_age/(.20+.054*_tension+delay)))
	var weight_shift:=smoothstep(0.,.125,_age)*(1.-smoothstep(.137,.31,_age))
	carry=_transfer*weight_shift
	brake=0. if _push else pulse*(1.+.28*_tension)
	launch=pulse if _push else 0.
	_facing=m.direction
	_last_t=t
	_last_x=world_x
	if walk.active:
		# 步行的支撑期由鞋跟到前掌的滚动决定，不能套用跑步的定时松脚。
		pivot=walk.pinned()
		_swing=Vector2.ONE

func _settle(i:int) -> float:
	return clampf((_age-(.15 if pivot==i else 0.))/.15,0.,1.)

func _rest_heading(m,i:int) -> float:
	var target:float=m.root.rotation.y+.14*(i*2-1)*(1.-m.pace)
	if m.role=="" or not _stop or pivot<0: return target
	return lerp_angle(_at_stop[i],target,smoothstep(0.,1.,_settle(i)))

func _pin(m,i:int,hip_yaw:float) -> Vector3:
	var sign_id:=i*2-1
	var yaw:float=m.root.rotation.y
	var turn:=Basis(Vector3.UP,yaw+hip_yaw)
	var hip:Vector3=turn*m.joints["Thigh"+str(sign_id)].position+Basis(Vector3.UP,yaw)*Vector3(m.hips.position.x,0,m.hips.position.z)
	var aim:=_target[i]
	var rotation:=Basis(Vector3.UP,yaw+.14*sign_id*(1.-m.pace))
	# 在跑步腾空段刹停时，先让离地较低的脚在原横坐标落地。
	if pivot==i:
		# 靴跟或前掌已接地，停步时鞋心回落到同一平面。
		aim.y=0. if m.role!="" else aim.y*(1.-smoothstep(0.,.058,_age))
	if _stop:
		var f:=_settle(i)
		var spread:=49. if _guard else 24.
		var settle:=Vector3(-spread*sign_id*m.direction,ANKLE,29.*sign_id)
		var goal:=Basis(Vector3.UP,yaw)*settle+rotation*SOLE
		var travel:=aim.distance_to(goal)
		if m.role!="":
			travel=maxf(travel,absf(angle_difference(_at_stop[i],yaw))*20.)
			rotation=Basis(Vector3.UP,_rest_heading(m,i))
		aim=aim.lerp(goal,smoothstep(0.,1.,f))
		aim.y+=sin(f*PI)*minf(11.,travel*.20)
	elif i!=pivot:
		return Vector3.INF
	var local:=turn.inverse()*(aim-rotation*SOLE-hip)
	if Vector2(local.x,local.z).length()>141.:
		# 支点脱离后本次转身不再拉回，避免在不可达帧强行折髋。
		if i==pivot:
			_lift(i)
			pivot=-1
		return Vector3.INF
	return local

# 脱离支点后先抬脚，经由上一次实际脚位渐入新的摆腿轨迹。
# 空中脚随重心走，不能继续锁在人物身后的地面上。
func _recover(m,i:int,hip_yaw:float) -> Vector3:
	var yaw:float=m.root.rotation.y
	var turn:=Basis(Vector3.UP,yaw+hip_yaw)
	var rotation:=Basis(Vector3.UP,yaw+.14*(i*2-1)*(1.-m.pace))
	var start:=_from[i]-rotation*SOLE-Basis(Vector3.UP,yaw)*Vector3(m.hips.position.x,0,m.hips.position.z)
	start=turn.inverse()*start-m.joints["Thigh"+str(i*2-1)].position
	var goal:=Vector3(forward[i],up[i]+ANKLE,-side[i]*LEG)
	var landing:=start.lerp(goal,smoothstep(0.,1.,_swing[i]))
	landing.y+=sin(_swing[i]*PI)*21.
	if _push:
		# 起步时前后脚在镜头上重合，摆腿稍微外展，鞋帮从支撑脚旁边绕出。
		landing.z+=sin(_swing[i]*PI)*(i*2-1)*(16.+_tension*2.)
	return landing

# 同时调整步相周期和接地距离，保持落脚时鞋底相对地面静止。
func walking_cycle(nominal:float,pace:float,thirsty:bool) -> float:
	_stride_ratio=lerpf(1.,pace,.72)
	_toe_drag=(1.-pace)*.8 if thirsty else 0.
	return nominal*_stride_ratio

func strain_scale(m,i:int) -> float:
	return (1.-_toe_drag)*m.strain.clearance[i]*(1.-.16*m.burden-.18*m.creeping)

func stride(cycle: float,height: float,slope:=0.) -> void:
	span=cycle*461./(4.*height)
	riser=slope*461./(2.*height)
	contact=minf(.5,48.*_stride_ratio/maxf(span,1.))

func place(m,phase: String,t: float,pace: float,height: float,weight: float) -> void:
	var stairs:=phase in ["up","down"]
	var through:=phase in ["in","out"]
	var planted:=float(-m.direction)
	var hip_yaw: float=m.hips.rotation.y
	var stride_span:=34. if through else span
	var pins: Array[Vector3]=[Vector3.INF,Vector3.INF]
	for i in 2:
		if walk.active and phase=="walk":
			pins[i]=walk.ankle(m,self,i)
			var horizontal:=Vector2(pins[i].x,pins[i].z)
			height=minf(height,pins[i].y+sqrt(maxf(0.,219.4**2-horizontal.length_squared())))
			continue
		var sign_id:=i*2-1
		var cycle:=fposmod(t+(.5 if i==0 else 0.),1.)
		var stance:=contact if phase=="walk" else .5
		var arc:=clampf((cycle-stance)/(1.-stance),0.,1.)
		lift[i]=sin(PI*arc)*pace
		var back:=2.*cycle/stance-1. if cycle<=stance else cos(PI*arc)
		var dx:float=back*stride_span*2.*stance-m.hips.position.x
		if not through:
			# 扣除髋部的前后摆和相机看到的透视缩短量，支撑期鞋底留在原位。
			var yaw: float=WALK_YAW*planted
			var drift: float=(sin(yaw+hip_yaw)-sin(yaw))*22.*sign_id+sin(yaw)*m.hips.position.z*pace
			dx=(dx-drift)/cos(yaw+hip_yaw)
		forward[i]=lerpf((24.+25.*m.guard_ready)*sign_id*planted,dx,pace)
		# 床沿坐起时髋部向后，双脚仍踩在原处。
		if m.bed_rest>0.: forward[i]-=m.hips.position.x
		side[i]=(m.shift-7.*sign_id*(1.-pace))/LEG
		up[i]=lift[i]*((52. if stairs else 32.)-7.*weight)
		if phase=="walk" and cycle>stance:
			# In the last approach the knee opens sooner so the foot
			# already leads the torso as the guard braces, without
			# moving a planted foot or altering the simulation clock.
			forward[i]-=m.guard_ready*lift[i]*55.
			var measured:float=m.gait.frame[7 if i==1 else 10]
			up[i]*=lerpf(.41,.83,measured)*(1.+m.gait.run*.89)*(1.-.38*m.guard_ready)
			# 只改变摆腿离地高度，支撑脚、周期和实际位移都保持不变。
			up[i]*=(1.-_toe_drag)*m.strain.clearance[i]
		if stairs: up[i]-=back*riser
		if pivot>=0:
			pins[i]=_pin(m,i,hip_yaw)
		if _swing[i]<1.: pins[i]=_recover(m,i,hip_yaw)
		if pins[i].is_finite():
			forward[i]=pins[i].x
			up[i]=pins[i].y-ANKLE
			var inside:=219.4*219.4-pins[i].x*pins[i].x-pins[i].z*pins[i].z
			height=minf(height,pins[i].y+sqrt(maxf(0.,inside)))
			continue
		# 先按两条腿的可达范围压低髋关节，再反解膝盖，避免跨步时脚跟悬空。
		var safe:=sqrt(maxf(0.,219.4*219.4-forward[i]*forward[i]))
		height=minf(height,ANKLE+safe*cos(side[i])+up[i])
	m.hips.position.y=height
	if walk.active and phase=="walk":
		# 先扣掉世界高度，再把髋至踝的完整向量转入倾斜后的局部空间。
		# 只旋转水平横距会让骨盆每侧倾一度，靴底就滑出约四个单位。
		var inverse:Basis=(m.root.basis.orthonormalized()*m.hips.basis).transposed()
		for i in 2:
			pins[i]=inverse*(pins[i]-Vector3.UP*height)+Vector3.UP*height
			forward[i]=pins[i].x
			up[i]=pins[i].y-ANKLE
	for i in 2:
		var tag:=str(i*2-1)
		var thigh: Node3D=m.joints["Thigh"+tag]
		var shin: Node3D=m.joints["Leg"+tag]
		var boot: Node3D=m.joints["Boot"+tag]
		if pins[i].is_finite(): side[i]=-atan2(pins[i].z,height-pins[i].y)
		var dy: float=(height-ANKLE-up[i])/cos(side[i])
		var flex:=acos(clampf(Vector2(forward[i],dy).length()/LEG,.05,1.))
		var angle:=atan2(forward[i],dy)-flex
		thigh.rotation=Vector3(side[i],0.,angle)
		shin.rotation.z=2.*flex
		boot.rotation=Vector3(-side[i],.14*(i*2-1)*(1.-pace)-hip_yaw,-angle-2.*flex+lift[i]*(.11+.13*m.gait.run))
		if pins[i].is_finite() or (m.role!="" and phase in ["idle","reach"]):
			# 站稳后仍要抵消整条腿的旋转。分别相减欧拉角会让一侧鞋跟斜埋进地面。
			var angle_y:=.14*(i*2-1)*(1.-pace)-hip_yaw
			if m.role!="" and _stop and pivot>=0: angle_y=_rest_heading(m,i)-m.root.rotation.y-hip_yaw
			boot.basis=(thigh.basis*shin.basis).inverse()*Basis(Vector3.UP,angle_y)
			if walk.active and phase=="walk":
				boot.basis=(thigh.basis*shin.basis).transposed()*walk.shoe[i]
		_feet[i]=m.root.basis.orthonormalized()*(m.hips.transform*thigh.transform*shin.transform*boot.transform*SOLE)
		if m.role!="":
			var axis:Vector3=m.root.basis.orthonormalized()*(m.hips.basis*thigh.basis*shin.basis*boot.basis).z
			heading[i]=atan2(axis.x,axis.z)
