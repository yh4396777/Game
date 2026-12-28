extends SceneTree
## 原地骨架叠加横版世界的实际位移。检查靴子网格，不用 IK 的目标点替代脚底。
const Keeper=preload("res://world/keeper_3d.gd")
const Motion=preload("res://world/locomotion.gd")
const Actor=preload("res://world/actor.gd")
const HEIGHT:=108.
const TOUCH:=.01
const TAGS:=["1","-1"] # 左、右
var checks:=0
var failed:=0
var rig:Keeper
var soles:Array[PackedVector3Array]=[]

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		if failed<=20: push_error(label)

func _vertices(joint:Node3D) -> PackedVector3Array:
	var points:=PackedVector3Array()
	for part:MeshInstance3D in joint.find_children("*","MeshInstance3D",true,false):
		var local:=joint.global_transform.affine_inverse()*part.global_transform
		for surface in part.mesh.get_surface_count():
			var verts:PackedVector3Array=part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			points.append_array(local*verts)
	return points

func _pose(phase:String,t:float,face:int,dt:float) -> void:
	rig.perform(phase,fposmod(t,1.),face,0.,false,false,maxf(0.,rig.previous_time)+dt)

func _steady(phase:String,face:int,period:float,count:int) -> void:
	rig.initialized=false
	for n in range(-count*2,0):
		_pose(phase,float(n)/count,face,period/count)

func _points(i:int,travel:float) -> PackedVector3Array:
	var boot:Node3D=rig.joints["Boot"+TAGS[i]]
	var tf:=boot.global_transform.scaled(Vector3.ONE/Keeper.UNIT)
	tf.origin.x+=travel
	return tf*soles[i]

func _walk(rate:int,face:int) -> void:
	var cycle:=Motion.cycle(Motion.WALK,false)
	var velocity:=Motion.speed(Motion.WALK,false)
	var count:=roundi(1.5*rate)
	var label:="walk %d Hz, facing %d"%[rate,face]
	rig.steps.walking=true
	rig.set_stride(cycle,HEIGHT)
	_steady("walk",face,1.5,count)
	var prior:Array[PackedVector3Array]=[PackedVector3Array(),PackedVector3Array()]
	var seam:Dictionary={}
	var slip:=0.
	var contact_error:=0.
	var unsupported:=0.
	var buried:=0.
	var shared:=0
	var worst_seam:=0.
	var landings:=0
	var was_down:=[false,false]
	var closest:=INF
	var hip_phase:=Vector2.ZERO
	var cloth_phase:=Vector2.ZERO
	var hair_phase:=Vector2.ZERO
	var hair:Node3D=rig.head.get_node_or_null("Salt")
	for frame in range(3*rate+1):
		var elapsed:=float(frame)/rate
		var phase:=elapsed*velocity/cycle
		_pose("walk",phase,face,1./rate)
		var ground:=INF
		var gap:=0.
		# 以一阶谐波测量相对骨盆的延迟，排除振幅和采样帧率的影响。
		if frame<2*count:
			var clock:=Vector2.from_angle(phase*TAU)
			hip_phase-=clock*rig.hips.rotation.y
			cloth_phase+=clock*float(rig.finish.get_shader_parameter("step_phase"))
			if hair: hair_phase+=clock*hair.rotation.z
		for i in 2:
			var points:=_points(i,face*elapsed*velocity*461./HEIGHT)
			var low:=INF
			var inner:=INF
			var planted:=false
			for index in points.size():
				var point:=points[index]
				low=minf(low,point.y)
				inner=minf(inner,point.z*(i*2-1)*face)
				if frame==0 or absf(point.y)>TOUCH: continue
				var before:=prior[i][index]
				# 滚过鞋尖时支点会改变，只有连续两帧接地的同一顶点才能量滑移。
				if absf(before.y)<=TOUCH:
					planted=true
					slip=maxf(slip,Vector2(point.x-before.x,point.z-before.z).length())
			if planted: shared+=1
			gap+=inner
			var beat:=fposmod(phase*16.+i*8.,16.)
			if beat<=11.: contact_error=maxf(contact_error,absf(low))
			if frame>0 and not was_down[i] and low<TOUCH: landings+=1
			was_down[i]=low<TOUCH
			ground=minf(ground,low)
			prior[i]=points
		closest=minf(closest,gap)
		unsupported=maxf(unsupported,ground)
		buried=maxf(buried,-ground)
		if frame%count==0:
			for id in ["Pelvis","Head","Boot1","Boot-1","Leg1","Leg-1","Hand1","Hand-1","Satchel"]:
				var node:Node3D=rig.joints[id]
				var tf:=node.global_transform.scaled(Vector3.ONE/Keeper.UNIT)
				if frame==0: seam[id]=tf
				else:
					var start:Transform3D=seam[id]
					worst_seam=maxf(worst_seam,start.origin.distance_to(tf.origin))
					check(start.basis.is_equal_approx(tf.basis),label+" 循环朝向 "+id)
	# 原动画按 60 Hz 编排，1.5 秒共 90 帧。
	var cloth_delay:=hip_phase.angle_to(cloth_phase)*90./TAU
	var hair_delay:=hip_phase.angle_to(hair_phase)*90./TAU
	print(label," contact=",contact_error," air=",unsupported," below=",buried," drift=",slip," gap=",closest," seam=",worst_seam," delay=",Vector2(cloth_delay,hair_delay))
	check(cloth_delay>=.99 and cloth_delay<=2.01,label+" 衣摆延迟")
	if hair: check(hair_delay>=.99 and hair_delay<=2.01,label+" 发梢延迟")
	check(closest>0.,label+" 靴子横向不交叠")
	check(shared>=3*rate and slip<.005,label+" 锁脚")
	check(contact_error<TOUCH and unsupported<TOUCH and buried<TOUCH,label+" 靴底与地面")
	check(worst_seam<.01,label+" 三秒接缝")
	check(is_equal_approx(3.*velocity/cycle,2.) and rig.steps.walk.active,label+" 3 秒两轮")
	check(landings==4,label+" 三秒内四次交替落地")

func _body_x(id:String) -> float:
	return rig.root.to_local(rig.joints[id].global_position).x

func _beats(face:int) -> void:
	rig.steps.walking=true
	rig.set_stride(Motion.CYCLE,HEIGHT)
	_steady("walk",face,1.5,96)
	var hip:=PackedFloat32Array()
	var head:=PackedFloat32Array()
	var knees:=PackedFloat32Array()
	var passing:=PackedFloat32Array()
	var advance:=PackedFloat32Array()
	var lean:=PackedFloat32Array()
	for n in 16:
		_pose("walk",n/16.,face,1.5/16.)
		var lead:=n/8
		var rear:=1-lead
		var beat:=n%8
		var label:="facing %d beat %d "%[face,n+1]
		var side:=1. if lead==0 else -1.
		hip.append(rig.hips.position.y)
		advance.append(-rig.hips.position.x)
		lean.append((rig.hips.basis*rig.spine.basis).get_euler().z)
		head.append(rig.head.global_position.y/Keeper.UNIT)
		knees.append(rig.joints["Leg"+TAGS[lead]].rotation.z)
		passing.append((_body_x("Boot"+TAGS[lead])-_body_x("Boot"+TAGS[rear])))
		for i in 2:
			var points:=_points(i,0.)
			var heel:=INF
			var ball:=INF
			var toe:=INF
			var low:=INF
			for j in points.size():
				var x:=soles[i][j].x
				var y:=points[j].y
				if x>=4.: heel=minf(heel,y)
				if x<=-24.: ball=minf(ball,y)
				if x<=-39.: toe=minf(toe,y)
				low=minf(low,y)
			if i==lead:
				check(absf(low)<TOUCH,label+"支撑侧贴地")
				if beat==0: check(heel<TOUCH and ball>3.,label+"脚跟先落")
				if beat in [1,2]: check(heel<TOUCH and ball<TOUCH,label+"全掌压地")
			elif beat<=3:
				check(absf(low)<TOUCH and heel>1.,label+"后脚前掌支撑")
				if beat==3: check(toe<TOUCH and heel>15.,label+"脚尖蹬地")
			else:
				check(low>5. and toe>5.,label+"摆动脚净空")
				if beat in [4,5]: check(rig.joints["Leg"+TAGS[i]].rotation.z>.6,label+"过腿屈膝")
				if beat==7: check(heel<ball and heel<17.,label+"脚跟准备落地")
		if beat==0:
			var shoulder_yaw:float=(rig.hips.basis*rig.spine.basis).get_euler().y
			check(side*rig.hips.rotation.y<-.04 and side*shoulder_yaw>.04,label+"肩髋反扭")
			check(passing[n]<-100.,label+"前后脚展开")
		if beat==2: check(side*rig.hips.position.z>3.,label+"重心移到支撑侧")
		if beat==4: check(-side*rig.hips.rotation.x>.015,label+"承重髋抬高")
	for n in [0,8]:
		check(hip[n]>hip[n+1] and hip[n+1]>hip[n+2] and hip[n+6]>hip[n]+5.,"承重下沉和上升")
		check(head[n]>head[n+2] and head[n+6]>head[n] and head[n+6]-head[n+2]<10.,"头部轻微同向起伏")
		check(knees[n+2]>knees[n]+.1,"承重屈膝")
		check(knees[n+2]<deg_to_rad(41.) and knees[n+3]<deg_to_rad(38.) and knees[n+6]<deg_to_rad(23.),"蹬地后支撑膝及时伸展")
		check(hip[n+2]>224. and hip[n+6]>hip[n+5],"腰胯抬起并越过支撑腿")
		check(advance[n+2]-advance[n]>4. and lean[n]-lean[n+3]>.042,"承重时骨盆前移，胸廓跟随")
		check(passing[n+4]<0. and passing[n+5]>0. and passing[n+7]>100.,"过腿与延伸")
	for n in 8:
		check(absf(hip[n]-hip[n+8])<.1 and absf(passing[n]-passing[n+8])<15.,"左右镜像 "+str(n+1))
	print("beats ",face," hip rise=",hip[6]-hip[2]," head rise=",head[6]-head[2]," passing=",Vector2(passing[4],passing[5]))

func _arms(phase:String,mode:int,face:int) -> void:
	var stairs:=phase!="walk"
	var run:=not stairs and mode!=Motion.WALK
	var cycle:=260./Actor.TREADS if stairs else Motion.cycle(mode,false)
	var rise:float=(1. if phase=="up" else -1.)*150./Actor.TREADS if stairs else 0.
	var period:=2.*(Actor.ASCEND if phase=="up" else Actor.DESCEND) if stairs else cycle/Motion.speed(mode,false)
	rig.steps.walking=not run
	rig.set_stride(cycle,HEIGHT,rise)
	const COUNT:=96
	_steady(phase,face,period,COUNT)
	var label:="%s mode %d facing %d"%[phase,mode,face]
	var min_elbow:=INF
	var max_elbow:=-INF
	var arc:=0.
	var peak:=0.
	var last:=Vector4.ZERO
	var cross_sum:=0.
	var contacts:=Vector2.ZERO
	for n in COUNT:
		var t:=float(n)/COUNT
		_pose(phase,t,face,period/COUNT)
		var angles:=Vector4(rig.joints.Arm1.rotation.z,rig.joints["Arm-1"].rotation.z,rig.joints.Sleeve1.rotation.z,rig.joints["Sleeve-1"].rotation.z)
		min_elbow=minf(min_elbow,minf(angles.z,angles.w))
		max_elbow=maxf(max_elbow,maxf(angles.z,angles.w))
		arc=maxf(arc,absf(angles.x-angles.y)*.5)
		if n>0:
			var change:Vector4=(angles-last).abs()
			peak=maxf(peak,change[change.max_axis_index()]*COUNT/period)
		last=angles
		# 每只手以自己的肩膀为原点，避免把转肩本身误判为摆臂。
		var hands:=(_body_x("Hand1")-_body_x("Arm1"))-(_body_x("Hand-1")-_body_x("Arm-1"))
		var feet:=_body_x("Boot-1")-_body_x("Boot1")
		cross_sum+=hands*feet
		if n==0: contacts.x=hands
		if n==COUNT/2: contacts.y=hands
	print(label," hands=",contacts," cross=",cross_sum/COUNT," elbows=",Vector2(min_elbow,max_elbow)," swing=",arc," rad/s=",peak)
	check(cross_sum>0. and contacts.x>2. and contacts.y< -2.,label+" 手臂与对侧腿同步")
	check(min_elbow>(-1.7 if run else -.75) and max_elbow<-.05,label+" 肘部保持弯曲")
	check(arc>.02 and arc<(.9 if run else .48) and peak<(15. if run else 6.),label+" 摆臂角度和速度")

func _hits(a:MeshInstance3D,b:MeshInstance3D,faces:Dictionary,trees:Dictionary) -> bool:
	var tf:=b.global_transform.affine_inverse()*a.global_transform
	var box:=b.mesh.get_aabb()
	if not box.intersects(tf*a.mesh.get_aabb()): return false
	var points:PackedVector3Array=tf*faces[a]
	var tree:TriangleMesh=trees[b]
	for i in range(0,points.size(),3):
		for j in 3:
			var p:=points[i+j]
			var q:=points[i+(j+1)%3]
			if p.is_equal_approx(q) or box.intersects_segment(p,q)==null: continue
			var ray:=q-p
			var hit:=tree.intersect_ray(p,ray.normalized())
			if hit and p.distance_squared_to(hit.position)<=ray.length_squared():
				print("intersection ",a.get_parent().name," ",b.get_parent().name," ",rig.hips.to_local(b.global_transform*hit.position))
				return true
	return false

func _limbs(face:int) -> void:
	# 用真实网格边与另一侧三角面相交检测，跳过相邻关节本身的拼接。
	var meshes:={}
	var faces:={}
	var trees:={}
	for tag in TAGS:
		for part in ["Thigh","Leg","Sleeve","Hand"]:
			var id:String=part+tag
			var node:MeshInstance3D=rig.joints[id].find_children("*","MeshInstance3D",false,false).front()
			meshes[id]=node
			faces[node]=node.mesh.get_faces()
			var tree:=TriangleMesh.new()
			check(tree.create_from_faces(faces[node]),"关节网格 "+id)
			trees[node]=tree
	print('triangles thigh=',faces[meshes.Thigh1].size()/3,' legs=',faces[meshes.Leg1].size()/3,' hand=',faces[meshes.Hand1].size()/3)
	var collisions:={}
	const count:=96
	for n in count:
		_pose("walk",float(n)/count,face,1.5/count)
		for pair in [["Thigh1","Thigh-1"],["Leg1","Leg-1"],["Sleeve1","Thigh1"],["Sleeve-1","Thigh-1"],["Hand1","Thigh1"],["Hand-1","Thigh-1"]]:
			var a:MeshInstance3D=meshes[pair[0]]
			var b:MeshInstance3D=meshes[pair[1]]
			if _hits(a,b,faces,trees) or _hits(b,a,faces,trees):
				var id:String="/".join(pair)
				if not collisions.has(id): collisions[id]=[]
				collisions[id].append(n+1)
	print("limbs ",face," ",collisions)
	check(collisions.is_empty(),"行走时双腿、袖口及手掌间距")

func _run() -> void:
	rig=Keeper.new()
	root.add_child(rig)
	for tag in TAGS:
		soles.append(_vertices(rig.joints["Boot"+tag]))
		check(not soles.back().is_empty(),"靴子网格 "+tag)
	for facing in [-1,1]:
		for hz in [30,60,120]: _walk(hz,facing)
		_beats(facing)
		for mode in [Motion.WALK,Motion.RUN,Motion.SPRINT]: _arms("walk",mode,facing)
		for phase in ["up","down"]: _arms(phase,Motion.WALK,facing)
		if "--intersections" in OS.get_cmdline_user_args():
			rig.steps.walking=true
			rig.set_stride(Motion.CYCLE,HEIGHT)
			_steady("walk",facing,1.5,96)
			_limbs(facing)
	rig.free()
	print("Walk cycle ",checks," checks, ",failed," failed")
	quit(int(failed>0))
