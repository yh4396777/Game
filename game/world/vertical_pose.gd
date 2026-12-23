extends "res://world/station_pose.gd"
## 和操作台共用偏轴视锥反投影、两节手臂 IK 和手掌的握轴。只叠加在当帧的
## 行走姿势之上，暂停重绘、松手、转身时先还原，存档脚点和动作时钟不变。
const Ways=preload("res://world/vertical_props.gd")
const BOOT:=Vector3(-13,-20,0)
const HEIGHT:=150.

func align(building,map) -> void:
	var k=building.keeper
	var kind:String=map.vertical_kind
	var landing:bool=kind=="" and map.landing_impact>0. and map.player._phase=="idle"
	var origin:=Vector2(map.vertical_x,765.-HEIGHT*minf(map.s.level,map.s.level+map.stair))
	if landing and map.player.position.distance_squared_to(origin+Ways.MAT)>.01: return
	if not landing and kind not in ["lift","escalator","pipe","drop","steps","heap","spiral"]: return
	if k.station or k.seated>0. or k.vault>0.: return
	plane=building
	facing=k.direction
	var progress:float=map.vertical_progress
	var foot:Vector2=map.player.position
	var h:=progress*HEIGHT
	var weight:=smoothstep(0.,.105,progress)*smoothstep(0.,.105,1.-progress)
	for part:Node3D in k.joints.values(): saved[part]=part.transform
	var shoes:Array[Vector2]=[]
	for side:int in HANDS:
		var shoe:=foot+Vector2(6*side,0)
		match kind:
			"":
				shoe=origin+Ways.MAT+Vector2(6*side,0)
			"pipe":
				shoe=origin+_pipe_sole(side,h)
			"lift":
				shoe=origin+Ways.cab(progress)+Vector2(7*side,0)
			"escalator":
				shoe=origin+Ways.incline(progress)+Vector2(4*side,0)
			"steps","heap","spiral":
				shoe=origin+_tread(side,progress,kind)
			"drop":
				# 收腿离开上层，提前伸膝找地。落地后的减速继续交给骨盆压低。
				var fold:=sin(PI*smoothstep(.03,.99,progress))
				shoe+=Vector2(4.+3.*side,-10.-4.*side)*fold
		shoes.append(shoe)
	_plant(k,shoes,kind,weight)
	if kind=="pipe":
		var hands:=Vector2.ZERO
		for side:int in HANDS:
			var rung:=_pipe_hand(side,h)
			var strength:=1.-.69*rung.z
			_reach(k,side,origin+Vector2(rung.x,rung.y),-62.+rung.z*43.,weight)
			hands[0 if side>0 else 1]=strength
		k.complexion.set_shader_parameter("grip",k.grasp.lerp(hands,weight))
	elif kind in ["lift","escalator","spiral"]:
		# 下行时扶手仍在坡上侧，乘客换近镜头的另一只手向身后扶稳。
		var goal:=Ways.handle(facing,progress)
		var side:=-facing
		var depth:=54.
		if kind=="escalator":
			goal=Ways.belt_grip(progress)
			weight*=smoothstep(.02,.12,1.-progress)
		elif kind=="spiral":
			# 外侧手腕随螺旋走到柱后，切换上下行才换手，横向转折不换。
			side=map.stair
			goal=Ways.spiral_grip(progress,side)
			var angle:=progress*3.*PI
			depth=sin(angle)*54.+cos(angle)*23.*side
			facing=-side
		_reach(k,side,origin+goal,depth,weight)
		var hands:Vector2=k.grasp
		var idx:=0 if side>0 else 1
		hands[idx]=lerpf(hands[idx],.93,weight)
		k.complexion.set_shader_parameter("grip",hands)
	plane=null

func _reach(k,side:int,pt:Vector2,z:float,weight:float) -> void:
	if weight<=0.: return
	t=.55
	_grip(k,side,_rig_point(k,pt,z),weight)

# 一只手扣在管箍上时，另一只手松指、离管、探向隔一道的同侧抓箍。
static func _pipe_hand(side:int,h:float) -> Vector3:
	var phase:=(h+82.-8.)/24.
	var parity:=0 if side<0 else 1
	var i:=clampi(2*floori((phase-parity)/2.)+parity,parity+2,8+parity)
	var u:=smoothstep(.5,1.5,phase-i) if i<8 else 0.
	var release:=sin(PI*u)
	var p:=Ways.rung(i).lerp(Ways.rung(i+2),u)
	return Vector3(p.x-4.*side*release,p.y,release)

static func _pipe_sole(side:int,h:float) -> Vector2:
	var a:=Vector2(-side*6.,0)
	var start:=0. if side<0 else 6.
	for i in range(0 if side<0 else 1,8,2):
		var b:=Ways.footrest(i) if i<6 else Vector2(-side*6.,-HEIGHT)
		var end:=6. if i==0 else (141. if i==6 else (HEIGHT if i==7 else -b.y-12.))
		if h<=end:
			var u:=smoothstep(start,end,h)
			return a.lerp(b,u)+Vector2(-side*3.,-2.)*sin(PI*u)
		start=141. if i==5 else -b.y+12.
		a=b
	return a

static func _tread(side:int,p:float,kind:String) -> Vector2:
	var count:=15 if kind=="spiral" else (12 if kind=="steps" else 6)
	var phase:=p*count
	var offset:=0 if side<0 else 1
	var i:=2*floori((phase-offset)/2.)+offset
	var lo:=maxf(0.,i)/count
	var hi:=minf(count,i+2)/count
	var a:=Ways.spiral(lo) if kind=="spiral" else Ways.incline(lo)
	var b:=Ways.spiral(hi) if kind=="spiral" else Ways.incline(hi)
	var t0:=0. if i<0 else i+.5
	var t1:=float(count) if i+2>count else i+1.5
	var u:=smoothstep(t0,t1,phase)
	return a.lerp(b,u)+Vector2(side*3.,-sin(u*PI)*6.)

func _plant(k,shoes:Array[Vector2],kind:String,weight:float) -> void:
	var heading:Basis=k.root.basis.orthonormalized()
	var ankles:Array[Vector3]=[]
	var tilts:=Vector2.ZERO
	var height:float=k.hips.position.y
	if kind=="pipe": height=lerpf(height,177.+6.*cos(TAU*(k.elevation*HEIGHT-11.)/24.),weight)
	for side:int in HANDS:
		var thigh:Node3D=k.joints["Thigh"+str(side)]
		var hip:=_where(k,thigh)
		var index:=0 if side<0 else 1
		var shoe:=shoes[index]
		# 踏板只画出一条水平棱。相机向下看时转动脚踝，使鞋跟和前掌
		# 同落在穿过这条棱的视平面上；保留靴子的真实宽度和侧缘厚度。
		var line:Vector3=k.to_local(plane.point(shoe.x,shoe.y,0.))
		var across:Vector3=k.to_local(plane.point(shoe.x+100.,shoe.y,0.))-line
		var normal:Vector3=(k.to_local(plane.camera.global_position)-line).cross(across)
		tilts[index]=clampf(atan2(-normal.dot(heading.x),normal.y),-.29,.29)
		var centre:=heading*Basis(Vector3.BACK,tilts[index])*BOOT
		var ankle:=_rig_point(k,shoe,hip.z+centre.z)-centre
		ankles.append(ankle)
		# 两脚先共同限制骨盆高度。不拉长腿骨凑踏板，也不改变角色的世界位置。
		var span:=Vector2(ankle.x-hip.x,ankle.z-hip.z)
		height=minf(height,ankle.y+sqrt(maxf(0.,219.5*219.5-span.length_squared())))
	k.hips.position.y=height
	for side:int in HANDS:
		var id:=str(side)
		var thigh:Node3D=k.joints["Thigh"+id]
		var shin:Node3D=k.joints["Leg"+id]
		var boot:Node3D=k.joints["Boot"+id]
		var delta:=ankles[0 if side<0 else 1]-_where(k,thigh)
		var pole:Vector3=heading*Vector3(-1,0,.26*side)
		var flex:=sqrt(maxf(0.,shin.position.length_squared()-.25*delta.length_squared()))
		var knee:=delta*.5+pole.slide(delta.normalized()).normalized()*flex
		thigh.basis=_aim(k.hips,k,shin.position,knee)
		shin.basis=_aim(thigh,k,boot.position,delta-knee)
		boot.basis=(k.hips.basis*thigh.basis*shin.basis).inverse()*Basis(Vector3.BACK,tilts[0 if side<0 else 1])
