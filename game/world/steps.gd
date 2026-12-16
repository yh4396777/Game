extends RefCounted
## 步相来自场景的实际位移。角色的模型空间从头顶到脚底共 461 单位。
## 每个周期有两次着地，每只支撑脚从身前移动到身后各半步。
const LEG := 220.
const ANKLE := 20.
const WALK_YAW := .30
var span := 90.
var riser := 0.
var lift := Vector2.ZERO
var side := Vector2.ZERO
var forward := Vector2.ZERO
var up := Vector2.ZERO

func stride(cycle: float,height: float,slope:=0.) -> void:
	span=cycle*461./(4.*height)
	riser=slope*461./(2.*height)

func place(m,phase: String,t: float,pace: float,height: float,weight: float) -> void:
	var stairs:=phase in ["up","down"]
	var through:=phase in ["in","out"]
	var planted:=float(-m.direction)
	var hip_yaw: float=m.hips.rotation.y
	var stride_span:=34. if through else span
	for i in 2:
		var sign_id:=i*2-1
		var cycle:=fposmod(t+(.5 if i==0 else 0.),1.)
		var arc:=clampf((cycle-.5)*2.,0.,1.)
		lift[i]=sin(PI*arc)*pace
		var back:=4.*cycle-1. if cycle<=.5 else cos(PI*arc)
		var dx:=back*stride_span
		if not through:
			# 扣除髋部的前后摆和相机看到的透视缩短量，支撑期鞋底留在原位。
			var yaw: float=WALK_YAW*planted
			var drift: float=(sin(yaw+hip_yaw)-sin(yaw))*22.*sign_id+sin(yaw)*m.hips.position.z*pace
			dx=(dx-drift)/cos(yaw+hip_yaw)
		forward[i]=lerpf(24.*sign_id*planted,dx,pace)
		side[i]=(m.shift-7.*sign_id*(1.-pace))/LEG
		up[i]=lift[i]*((52. if stairs else 32.)-7.*weight)
		if stairs: up[i]-=back*riser
		# 先按两条腿的可达范围压低髋关节，再反解膝盖，避免跨步时脚跟悬空。
		var safe:=sqrt(maxf(0.,219.4*219.4-forward[i]*forward[i]))
		height=minf(height,ANKLE+safe*cos(side[i])+up[i])
	m.hips.position.y=height
	for i in 2:
		var tag:=str(i*2-1)
		var thigh: Node3D=m.joints["Thigh"+tag]
		var shin: Node3D=m.joints["Leg"+tag]
		var boot: Node3D=m.joints["Boot"+tag]
		var dy: float=(height-ANKLE-up[i])/cos(side[i])
		var flex:=acos(clampf(Vector2(forward[i],dy).length()/LEG,.05,1.))
		var angle:=atan2(forward[i],dy)-flex
		thigh.rotation=Vector3(side[i],0.,angle)
		shin.rotation.z=2.*flex
		boot.rotation=Vector3(-side[i],.14*(i*2-1)*(1.-pace)-hip_yaw,-angle-2.*flex+lift[i]*.22)
