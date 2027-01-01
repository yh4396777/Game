extends Node3D
## Articulated solid volumes in metres. The pattern coordinates are measured
## in the wardrobe study, and provide UVs only. No camera-facing surfaces.
const PAINT = preload("res://art/keeper_study.png")
const UNIT := 1.7/461.0
const TORCH_SIDE := -1
const Profile = preload("res://world/tailor.gd")
const Attitude = preload("res://world/keeper_attitude.gd")
var finish := ShaderMaterial.new()
var complexion := ShaderMaterial.new()
var surface := ShaderMaterial.new()
var joints := {}
var root: Node3D
var hips: Node3D
var spine: Node3D
var head: Node3D
var satchel: Node3D
var rucksack: Node3D
var clock := 0.0
var facing_goal := 0.0
var initialized := false
var last_phase := ""
var direction := -1
var bend := 0.0
var pace := 0.0
var glance := 0.0
var previous_time := -1.0
var shift := 0.0
var chest_yaw := 0.0
var role := ""
var examining := false
var playing_echo := false
var study_kind := ""
var torch_pitch := .09
var steps := preload("res://world/steps.gd").new()
var strain:=preload("res://world/keeper_strain.gd").new()
var gait := preload("res://world/gait_capture.gd").new()
var step_phase := .25
var burden := 0.
var chill := 0.
var fatigue := 0.
var creeping := 0.
var posture := Vector4.ZERO
var _frames:MeshInstance3D
var _hair:MeshInstance3D
var _neck_y:=0.
var _follow:=0.
var rhythm := 1.
var start_offset := 0.
var seated:=0.
var bed_rest:=0.
var vault:=0.
var transit:=""
var transit_dir:=1
var elevation:=0.
var impact:=0.
var speaking:=false
var greeting:=0.
var attention:=0.
var grasp:=Vector2.ZERO
var stride_turn := 0.
var yaw_speed := 0.
var bag_speed := 0.
var parcel: Node3D
var station
var _idle_time:=0.
var _hungry:=false
var _dry:=false
var _rest_arm:={}
var _gesture_release:=0.
var _hand_target:=Vector3.ZERO
var attitude:Attitude
var tools:=preload("res://world/field_tools.gd").new()
var field_load:=preload("res://world/field_load.gd").new()

func set_stride(cycle: float,height: float,rise:=0.) -> void:
	# 客人的身形分别缩放了横向和身高。用实际脚下横向单位抵消行进距离。
	if role!="": cycle*=UNIT/root.basis.x.length()
	steps.stride(cycle,height,rise)

func condition(s,sneak:=false,outside:=false,air:=INF) -> void:
	var temperature: float=s.day.temperature
	if outside: temperature=s.day.outside if is_inf(air) else air
	posture.y=1.-smoothstep(3.,13.,temperature)
	if role!="": return
	if s.flow.modern and not attitude: attitude=Attitude.new()
	if attitude: attitude.observe(s,sneak)
	strain.observe(s)
	tools.observe(s)
	var carried:bool=s.flow.modern and (s.flow.stage!="intro" or s.flow.flags.has("bag"))
	satchel.visible=carried or not s.flow.modern
	if carried and not rucksack:
		var gear=preload("res://world/opening_gear.gd")
		rucksack=gear.pack(self,true)
		spine.add_child(rucksack)
		rucksack.position=gear.BACK
	if rucksack: rucksack.visible=carried
	field_load.observe(self,s)
	if s.has_method("wearing_glasses"): wear_glasses(s.wearing_glasses())
	posture.x=smoothstep(.06,.9,float(s.inv.weight())/s.inv.LIMIT)
	posture.z=clampf((3.-s.run.health)*.5 if s.away() else s.day.pressure*.24,0.,1.)
	_hungry=s.flow.modern and s.body.hungry()
	_dry=s.flow.modern and s.body.thirsty()
	if s.flow.modern:
		posture.z=maxf(posture.z,clampf((1.0-s.body.pace())*2.0+s.body.illness*.18,0.,1.))
	posture.w=float(sneak and s.away())

func blocked_load(s,access:Dictionary) -> void:
	if role=="": field_load.blocked(self,s,access)

const Cast=preload("res://world/cast_faces.gd")
var guest_name := ""
var appearance:=""
var weave := Vector3.ONE
var clearance:=0.
var carriage:=0.
var rest_elbow:=0.
var shoulder_tilt:=0.
var arm_follow:=0.
var receiving:=false
var guard_ready:=0.
var approaching:=0.
const COATS := [Vector3(.61,.77,.92),Vector3(.88,.68,.56),Vector3(.62,.73,.71),Vector3(1.02,.84,.87),Vector3(.78,.68,.94),Vector3(.78,.79,.68)]

func as_guest(id: String,identity:="",look:="") -> void:
	if look=="": look=identity
	if look=="tao": id="tao"
	if (role==id and identity==guest_name and appearance==look) or id not in ["tao","vendor","buyer","patrol"]: return
	if role!=id: _redress(id)
	guest_name=identity
	appearance=look
	Cast.bind_head(self,id,look)
	Cast.dress(finish,look,id)
	Profile.Guests.fit(self,look)
	var index:=look.hash()
	# Low rolled shoulders for labourers, chin carried higher by office staff.
	# Leave space for a flared coat even with the near arm swinging back.
	var cut:Array=Profile.Guests.CUTS.get(look,[0,0,0])
	clearance=.06+smoothstep(6.,22.,float(cut[2]))*.047+maxf(0.,cut[1])*.004
	if look in ["bar","collector","baker","tailor","family","lan"]: clearance=maxf(.145,clearance)
	# Resting palm clearance measured against the posed hem and thighs.
	if look in ["tao","dealer","announcer","rain","rain_return"]: clearance=maxf(.115,clearance)
	carriage=.06 if look in ["porter","dockworker","vendor","collector","engineer"] else (-.026 if look in ["broker","steward","office"] else .0)
	rest_elbow=.052*float(index%5)
	shoulder_tilt=.011*(float(index%7)-3.)
	rhythm=(.75 if id=="tao" else (1.13 if id=="patrol" else .91))+.03*(index%6)
	start_offset=float(index%179)*.23
	weave=Vector3.ONE.lerp(COATS[index%COATS.size()],.56) if id in ["buyer","vendor"] else (Vector3(.82,.92,1.09) if id=="tao" else Vector3(.71,.82,.91))
	Profile.Anatomy.guest(self,look)
	initialized=false

func _redress(id: String) -> void:
	for mat in [surface,finish,complexion]:
		mat.set_shader_parameter("lei_actor",false)
	attitude=null
	field_load.clear()
	_rest_arm.clear()
	_gesture_release=0.
	role=id
	parcel=null
	rucksack=null
	for part in root.get_children():
		root.remove_child(part)
		part.queue_free()
	joints.clear()
	surface.set_shader_parameter("canvas",preload("res://art/people.png") if role in ["tao","patrol"] else preload("res://art/residents.png"))
	Profile.dress(self)
	head.scale=Vector3(.90 if id=="patrol" else .95,1.06,.96)
	initialized=false

func _init(initial_role:="") -> void:
	surface.shader = preload("res://world/keeper.gdshader")
	surface.set_shader_parameter("canvas",PAINT)
	finish.shader=surface.shader
	finish.set_shader_parameter("canvas",preload("res://art/wardrobe.png"))
	complexion.shader=surface.shader
	complexion.set_shader_parameter("canvas",preload("res://art/vic.png"))
	for mat in [surface,finish,complexion]:
		mat.set_shader_parameter("paper_tooth",preload("res://art/anatomy/oiled_hide.png"))
	root = Node3D.new()
	add_child(root)
	root.scale = Vector3.ONE*UNIT
	if initial_role!="":
		as_guest(initial_role)
		return
	Profile.dress(self)
	_frames=head.get_node("Glasses")
	_hair=head.get_node_or_null("Salt")
	_neck_y=head.position.y
	complexion.set_shader_parameter("uncovered_eye",preload("res://art/keeper_face.png"))
	head.scale=Vector3(.99,.961,1.)
	perform("idle",0,-1,0,false,false)
	initialized=false

func wear_glasses(worn:bool) -> void:
	if not is_instance_valid(_frames) or _frames.visible==worn: return
	_frames.visible=worn
	complexion.set_shader_parameter("bare_eyes",not worn)

func joint(parent: Node3D,id: String,x: float,y: float,z: float) -> Node3D:
	var node := Node3D.new()
	node.name=id
	parent.add_child(node)
	var p := Vector3(x-193,487-y,z)
	node.position = p-parent.get_meta("pivot",Vector3.ZERO)
	node.set_meta("pivot",p)
	joints[id]=node
	return node

func lighting(ambient: Color,key: Color,offset: float) -> void:
	surface.set_shader_parameter("skylight",Vector3(ambient.r,ambient.g,ambient.b))
	surface.set_shader_parameter("lamp",Vector3(key.r,key.g,key.b))
	surface.set_shader_parameter("offset",offset)
	complexion.set_shader_parameter("skylight",Vector3(ambient.r,ambient.g,ambient.b)*.92)
	complexion.set_shader_parameter("lamp",Vector3(key.r,key.g,key.b)*.75)
	complexion.set_shader_parameter("offset",offset)
	finish.set_shader_parameter("skylight",Vector3(ambient.r,ambient.g,ambient.b)*weave)
	finish.set_shader_parameter("lamp",Vector3(key.r,key.g,key.b)*weave)
	finish.set_shader_parameter("offset",offset)

func _process(delta: float) -> void:
	# 无地图时允许独立展示服装。游戏中的动作由传入的场景时钟驱动。
	if previous_time<0.:
		clock+=delta
		_breathe(0.)

func _breathe(recoil: float) -> void:
	var t:=clock*rhythm+start_offset
	if steps.walk.active and role=="":
		# 原地循环的躯干只跟步相，不能在接缝叠上另一个呼吸周期。
		spine.rotation.z=bend-hips.rotation.z
		spine.rotation.y=chest_yaw
		head.rotation.z=glance
		head.rotation.x=.009*sin(step_phase*TAU)
		return
	var breath:=sin(t*(2.21+fatigue*.92))*(.008+.013*fatigue)
	var shiver:=chill*smoothstep(.3,.87,sin(t*1.97))*sin(38.*t)
	spine.rotation.z=bend+breath+.008*shiver
	spine.rotation.y=chest_yaw+.019*sin(.94*t)+.011*shiver
	head.rotation.z=glance+breath+.014*sin(.85*t)+.02*shiver
	head.rotation.x=sin(.66*t)*.034+.055*recoil

func _turn(phase: String,dt: float) -> void:
	var yaw:=lerpf(.20 if receiving else .39+.04*attention,steps.WALK_YAW,pace)
	if phase=="in": yaw=-1.05
	if phase=="out": yaw=.99
	facing_goal=PI-yaw if direction>0 else yaw
	if transit=="pipe": facing_goal=-PI*.5
	# 螺旋的世界坐标为 (cos θ, sin θ)，身体朝切线，反向下楼时转过半圈。
	if transit=="spiral": facing_goal=PI*.5*transit_dir-3.*PI*elevation
	if not initialized or dt>.18:
		root.rotation.y=facing_goal
		yaw_speed=0.
		bag_speed=0.
		initialized=true
	# 临界阻尼的解析解。保留角速度，反复换向时先收住上一拍，重包略迟。
	var rate:=24.-2.2*burden
	var delta_yaw:float=angle_difference(facing_goal,root.rotation.y)
	var slope:=yaw_speed+rate*delta_yaw
	var decay:=exp(-dt*rate)
	root.rotation.y=facing_goal+(delta_yaw+dt*slope)*decay
	yaw_speed=(yaw_speed-dt*rate*slope)*decay
	stride_turn=clampf(angle_difference(root.rotation.y,facing_goal),-.8,.8)

func perform(phase: String,stride: float,facing: int,reach: float,lit: bool,wet: bool,stamp:=-1.) -> void:
	if station: station.restore(self)
	if attitude: attitude.restore()
	for part in _rest_arm: part.basis=_rest_arm[part]
	_rest_arm.clear()
	var dt:=maxf(0.,stamp-previous_time) if stamp>=0. and previous_time>=0. else .033
	previous_time=stamp
	if stamp>=0.: clock+=dt
	var blend:=1.-exp(-22.*dt) if initialized else 1.
	var slow:=1.-exp(-8.*dt) if initialized else 1.
	direction=facing
	attention=lerpf(attention,float(speaking),1.-exp(-12.*dt))
	greeting=greeting+dt if speaking else 0.
	var eyelid:=absf(fposmod(clock*rhythm+start_offset+1.73,4.61)-2.3)
	complexion.set_shader_parameter("blink",1.-smoothstep(.008,.085,eyelid))
	var stairs:=phase in ["up","down"]
	var walking:=phase in ["walk","up","down","in","out","evade"]
	pace=lerpf(pace,float(walking),blend)
	guard_ready=lerpf(guard_ready,1. if role=="patrol" and phase=="reach" else approaching,blend)
	if walking: step_phase=stride
	# 站定时演员已重置步相。只保留骨架最后的摆腿，不让下一次蹬地多走半步。
	steps.transition(self,phase,stride,dt)
	# 路人和老雷的靴底共用承重轨迹。提篮、戒备和招呼仍用各自的上身表演。
	var flat_walk:=steps.walk.active and role==""
	var balance:Vector4=gait.balance(step_phase)*pace if flat_walk else Vector4.ZERO
	var running:=role=="" and phase=="walk" and not flat_walk
	var flight:=role=="" and phase in ["in","out","up","down"]
	gait.sample(phase,step_phase,pace,dt,initialized and last_phase=="walk",float(running) if role=="" else -1.)
	var keys:PackedFloat32Array=gait.frame
	var capture:float=gait.weight*(1.-.42*creeping)
	if flat_walk: capture=0.
	var near_side:=float(-facing)
	_turn(phase,dt)
	burden=lerpf(burden,posture.x,slow)
	chill=lerpf(chill,posture.y,slow)
	fatigue=lerpf(fatigue,posture.z,slow)
	creeping=lerpf(creeping,posture.w,slow)
	var t:=step_phase*TAU
	var swing:=cos(t)*pace
	var duck:=reach if phase=="evade" else 0.
	var recoil:=reach if phase=="hurt" else 0.
	var call:=reach if phase=="call" else 0.
	var pulse:=reach if phase=="pulse" else 0.
	var lean:=0. if phase in ["evade","hurt","call","pulse"] else clampf(reach,0.,1.)
	var study:=float(examining and not walking and lean<=0. and phase=="idle")
	var held_tool:=tools.use(self,phase,lean)
	strain.sample(self,phase,reach,dt)
	var free_hands:bool=held_tool=="" and not tools.lamp and role=="" and not station and transit=="" and phase=="idle" and not speaking and not examining and reach<=0. and not lit
	_idle_time=_idle_time+dt if free_hands and (_hungry or _dry) else 0.
	var quiet:=fposmod(_idle_time,26.)
	var stomach:=smoothstep(4.,4.67,quiet)*(1.-smoothstep(5.72,6.49,quiet)) if _hungry else 0.
	var lips:=smoothstep(11.,11.68,quiet)*(1.-smoothstep(12.19,12.94,quiet)) if _dry else 0.
	var incline:=.034+carriage+.095*stomach+.041*lips+(.12 if role=="tao" else .0)+(.16 if phase=="up" else .035*pace)
	if flat_walk: incline=.052+1.92*balance.w
	if flight: incline=.145 if phase=="up" else .077
	# A moving trunk leads the pelvis slightly even around heel strike.
	incline+=.135*guard_ready*(1.-lean)+capture*(.009+clampf(keys[1],-.046,.14)*.45)+steps.brake*.018+steps.launch*.039
	var load:=.125*burden+.065*fatigue+.056*chill+.18*creeping
	var relaxed:=1.-pace
	var lift:=sin(t)*pace
	var airborne:=sin(PI*clampf(elevation,0.,1.)) if transit=="drop" else 0.
	if transit=="drop": incline+=.12+.12*airborne
	elif transit=="heap": incline+=.14
	incline+=impact*.23
	bend=lerpf(bend,incline+load+(.235 if role=="patrol" else .32)*lean+.53*duck-.21*recoil+.09*study+.08*call+.18*pulse,blend)
	var eyes:=.015+.054*pace+.09*(stomach+lips) if role=="" else -.014
	if flat_walk: eyes=.012-1.23*balance.w
	eyes+=attention*(.084 if role=="" else -.116)
	glance=lerpf(glance,eyes+(-.16 if role=="patrol" else .23)*lean+.31*study-.26*duck-.07*call+(.18 if phase=="down" else 0.)-.52*load+capture*(keys[4]-.013),blend)
	shift=lerpf(shift,relaxed*(6.8+sin((clock+start_offset)*.85)*2.)*near_side,blend)
	hips.position.x=-steps.carry
	hips.position.z=shift+4.6*lift
	if flat_walk:
		hips.position.x-=3.*pace+1.04*balance.x
		hips.position.z=shift+2.15*balance.y+2.5*lift
	# The pelvis passes its low point just after contact. Let the
	# shoulders follow through instead of freezing when input ends.
	arm_follow=lerpf(arm_follow,pace,1.-exp(-dt*11.))
	var dip:=13.*swing*swing+3.*pace
	if stairs: dip=24.*pace
	dip=lerpf(dip,3.5-keys[0]*.56,capture)+steps.brake*1.6+steps.launch*5.
	if flat_walk: dip=(238.-steps.walk.height())*pace+steps.launch*3.
	var height:=238.-6.*guard_ready-dip-duck*32.-recoil*17.-6.*burden-4.*fatigue-26.*creeping
	if transit=="drop":
		height-=30.*(1.-smoothstep(0.,.17,elevation))
	elif transit=="heap":
		height-=13.
	height-=impact*38.
	hips.rotation.y=lerpf(-.094*swing,-keys[2],capture)
	hips.rotation.x=0.
	hips.rotation.z=0.
	var twist:=lerpf(.15*swing,keys[2]-keys[3],capture)
	if flat_walk:
		# 承重侧髋部抬高，腰带向摆腿侧倾斜。胸廓沿相反方向绕脊柱转。
		hips.rotation.x=-.90*balance.z
		hips.rotation.z=-.018*pace-.48*balance.w
		hips.rotation.y=-.137*cos(t-.09)*pace
		twist=.117*cos(t-.21)*pace-hips.rotation.y
	elif flight:
		hips.rotation.y=-.034*swing
		twist=.057*swing
	chest_yaw=lerpf(chest_yaw,twist+near_side*((.06 if receiving else .20)*relaxed+.075*pace-.28*lean-.43*pulse)+.14*stride_turn+.27*near_side*guard_ready,blend)
	if flat_walk: chest_yaw=lerpf(chest_yaw,twist,pace)
	spine.rotation.x=shoulder_tilt*relaxed+shift*.005-.041*lift-.042*burden
	if flight: spine.rotation.x=-.012*lift-.042*burden
	# The upper body counter-rotates on each step. Compress the waist
	# slightly on the supporting side without moving the head and hands.
	spine.position.x=-1.-.088*steps.carry-2.3*sin(2.*t-.55)*pace
	spine.position.y=29.+1.25*cos(2.*t+.4)*pace
	if flat_walk:
		spine.rotation.x=.025*lift-hips.rotation.x-.042*burden
		spine.position.x=-1.-.088*steps.carry+.48*balance.x
	head.rotation.y=lerpf(head.rotation.y,near_side*((-.17 if receiving else -.35-.18*attention)*relaxed+.15*lean)-swing*.1+.62*stride_turn,blend)
	if flight: head.rotation.y*=.44
	# 皮带的滞后随包重改变；人物刹住后包仍有一个幅度很小的回摆。
	var bag_target:=swing*(.14-.078*burden)+.23*stride_turn+.072*steps.brake-.068*steps.launch
	var spring:=21.-5.*burden
	var drag:=.68*spring
	var frequency:=sqrt(spring*spring-drag*drag)
	var offset:=satchel.rotation.z-bag_target
	var co:=cos(frequency*dt)
	var si:=sin(frequency*dt)/frequency
	var decay:=exp(-drag*dt)
	satchel.rotation.z=bag_target+decay*(offset*co+(bag_speed+drag*offset)*si)
	bag_speed=decay*(bag_speed*co-(spring*spring*offset+drag*bag_speed)*si)
	satchel.scale=Vector3(1.+.12*burden,1.+.20*burden,1.+.26*burden)
	if rucksack: rucksack.rotation.z=.34*satchel.rotation.z
	_breathe(recoil)
	height-=strain.pose(self,lit or tools.lamp or held_tool!="")
	height-=field_load.pose(self,phase,reach,dt,lit or tools.lamp,held_tool!="")
	if role=="":
		var separation:=22.+4.5*pace if flat_walk else 22.
		joints.Thigh1.position.z=separation
		joints["Thigh-1"].position.z=-separation
	if bed_rest>0.:
		# 坐下先屈髋，重心落稳才低头。起身时先探身，再伸膝。
		spine.rotation.z+=.24*bed_rest+.32*sin(PI*bed_rest)
		head.rotation.z+=.36*smoothstep(.52,1.,bed_rest)
		hips.position.x+=82.*bed_rest
		height=lerpf(height,151.,bed_rest)
	steps.place(self,phase,step_phase,pace,height,burden)
	if role=="":
		head.position.y=_neck_y
		if flat_walk:
			# 腰和颈分担缓冲，头部与骨盆同相但起伏更小。
			var rise:float=(hips.position.y-230.+6.*burden+4.*fatigue+26.*creeping)*pace
			spine.position.y=29.-.24*rise
			head.position.y-=.16*rise
	if airborne>0.:
		for side in [-1,1]:
			var tag:=str(side)
			var fold:float=airborne*(.72+.27*side)
			joints["Thigh"+tag].rotation.z-=fold
			joints["Leg"+tag].rotation.z+=fold*1.45
			joints["Boot"+tag].rotation.z-=fold*.30
	if seated>0. or vault>0.:
		hips.position.y=lerpf(hips.position.y,133.,seated)-vault*30.
		spine.rotation.z+=.15*seated+.21*vault
		for side in [-1,1]:
			var suffix:=str(side)
			var thigh:Node3D=joints["Thigh"+suffix]
			var shin:Node3D=joints["Leg"+suffix]
			var boot:Node3D=joints["Boot"+suffix]
			var knee:float=1.50+.07*side
			thigh.rotation.z=lerpf(thigh.rotation.z,-1.53,seated)
			shin.rotation.z=lerpf(shin.rotation.z,knee,seated)
			thigh.rotation.z-=vault*(1.+.38*side)
			shin.rotation.z+=vault*(1.28-.14*side)
			boot.rotation.z=-thigh.rotation.z-shin.rotation.z+vault*.19
	var hand_free:bool=role=="" and not station and not stairs and transit=="" and lean<=.0 and not study and phase not in ["evade","hurt"]
	var torch_on:bool=lit and hand_free
	var grip:=float(study or held_tool!="" or (call>.06 and playing_echo))
	if role=="" or study_kind=="water" or is_instance_valid(parcel):
		var kind: String=study_kind if study else ("echo" if call>.06 and playing_echo else held_tool)
		preload("res://world/hand_props.gd").hold(self,kind,1)
	var follow:=cos(t-.09-TAU*1.5/90.)*pace if flat_walk else swing
	if role=="":
		_follow=follow if flat_walk else lerpf(_follow,follow,1.-exp(-dt*23.))
		if _hair: _hair.rotation.z=.009*_follow
	finish.set_shader_parameter("step_phase",_follow if role=="" else swing)
	finish.set_shader_parameter("wet",float(wet))
	complexion.set_shader_parameter("wet",float(wet)*.45)
	complexion.set_shader_parameter("torch",float(torch_on))
	surface.set_shader_parameter("wet",float(wet))
	surface.set_shader_parameter("torch",float(torch_on))
	var retarget:=flat_walk or running or flight
	var arms:=Vector3.ZERO
	if retarget:
		var arm_phase:=step_phase
		# 特殊梯段由 vertical_pose 按实物踏板重新落脚，手臂也要跟同一只脚。
		if stairs and transit in ["steps","heap","spiral"]:
			var count:=15 if transit=="spiral" else (12 if transit=="steps" else 6)
			arm_phase=(elevation*count-.5*transit_dir)*.5
		arms=gait.arms(arm_phase,running,flight,phase=="down",.34*burden+.2*chill+.36*creeping)
	for sign_id: int in [-1,1]:
		var tag:=str(sign_id)
		var a:=cos(t)*maxf(arm_follow,pace)*sign_id
		var step: float=steps.lift[0 if sign_id<0 else 1]
		var active:=sign_id==(-facing if role!="" else 1)
		var light_hand:=sign_id==TORCH_SIDE and (torch_on or (hand_free and tools.lamp))
		var equipped:=sign_id==1 and held_tool!=""
		var hold:=tools.pose(swing) if equipped else Vector3.ZERO
		joints["Light"+tag].visible=light_hand
		var arm:float
		var elbow:float
		if retarget:
			elbow=arms.y if sign_id==1 else arms.z
			elbow-=.12*burden+.17*creeping
			var center:=.42 if running else (.155 if flight else .107)
			arm=center-spine.rotation.z+arms.x*sign_id
		else:
			arm=a*(.43-.16*burden-.11*chill)+.055-bend*.67+.073*sign_id*near_side*relaxed
			elbow=-.19-rest_elbow*relaxed*(1. if sign_id<0 else .37)-.24*step-.09*sign_id*near_side*relaxed-.23*burden-.19*creeping
			var channel:=5 if sign_id==1 else 8
			var free:float=maxf(capture,arm_follow if phase=="idle" else 0.)*.75*(1.-.36*burden-.28*chill)
			arm=lerpf(arm,keys[channel]-.4*bend,free)
			elbow=lerpf(elbow,keys[channel+1]*.86,free)
			if stairs:
				arm-=.18
				elbow-=.45
		if speaking:
			var serve:=attention*relaxed
			var gesture:=sin(PI*clampf((greeting-.25)/1.42,0.,1.)) if sign_id<0 else 0.
			arm=lerpf(arm,-.12-.38*gesture,serve)
			elbow=lerpf(elbow,-.29-.62*gesture,serve)
		var warm:=chill*relaxed*(.48+.35*sin(clock*1.7))
		arm-=.22*warm
		elbow-=1.06*warm
		if strain.tired>0. and not light_hand and not equipped:
			# 喘气时双臂下垂，只有迈步时还保留一点对侧摆臂。
			arm=lerpf(arm,-spine.rotation.z+.12*a,strain.tired)
			elbow=lerpf(elbow,-.09-.12*step,strain.tired)
		if study:
			arm=-.18-.16*sign_id
			elbow=-1.84+.13*sign_id
		if role=="tao" and sign_id==1:
			arm=-bend+.13*a
			elbow=-.04
			joints.Hand1.get_node("Basket").rotation.z=lerpf(joints.Hand1.get_node("Basket").rotation.z,-arm-elbow-bend+.22*a,blend)
		if guard_ready>.001:
			# Lead hand protects the face. The rear elbow draws back for a strike.
			arm=lerpf(arm,-.98 if active else .12,guard_ready)
			elbow=lerpf(elbow,-1.51 if active else -1.59,guard_ready)
		elif pulse and sign_id==1:
			arm=lerpf(arm,-.93-bend,pulse)
			elbow=lerpf(elbow,-.38,pulse)
		elif call and sign_id==1:
			arm=lerpf(arm,-.24 if playing_echo else -.46,call)
			elbow=lerpf(elbow,-1.69 if playing_echo else -2.28,call)
		elif light_hand:
			arm=-.13
			elbow=-1.55-bend
		elif active and lean>0.:
			arm=lerpf(arm,-1.38-bend,lean)
			elbow=-.14-sin(PI*lean)*.54
		if equipped:
			arm=hold.x
			elbow=hold.y
		elif light_hand and not lit:
			arm=-.16+.08*swing
			elbow=-.67
		if bed_rest>0.:
			arm=lerpf(arm,-spine.rotation.z+.06*sign_id,bed_rest)
			elbow=lerpf(elbow,-.82-.12*sign_id,bed_rest)
		arm+=.82*duck*sign_id-.37*recoil
		elbow-=.68*duck+.77*recoil
		match transit:
			"pipe":
				# 手臂交替探向上一段管箍，重心随脚点起落。
				var grip_phase:float=sin(elevation*TAU*4.)*sign_id
				arm=-1.63+.64*grip_phase
				elbow=-1.03-.34*grip_phase
			"drop":
				arm=-.56-airborne*(.52+.59*sign_id)
				elbow=-.45
			"heap":
				arm-=.61+.29*a
				elbow-=.29
		var shoulder: Node3D=joints["Arm"+tag]
		var fore: Node3D=joints["Sleeve"+tag]
		var limb:=1. if pulse or (equipped and phase=="pulse") else (1.-exp(-dt*47.) if walking and phase==last_phase else blend)
		var free_swing:=retarget and not equipped and not light_hand and transit not in ["pipe","drop","heap"] and lean<=0.
		if free_swing:
			limb=1.-exp(-dt*(11. if flight else (28. if running else 25.)))
		# 袖筒绕过胸廓，前臂稍稍收回。摆到挎包附近时多留一点余量。
		var spread:=.26 if free_swing else .075
		if free_swing and sign_id==1 and satchel.visible:
			spread+=.075*smoothstep(-.16,.18,arms.x)
		if free_swing and flight and phase=="down": spread=.29
		shoulder.rotation.x=lerpf(shoulder.rotation.x,(-spread-clearance+.25*study+.13*warm)*sign_id,blend)
		shoulder.rotation.z=lerpf(shoulder.rotation.z,arm,limb)
		fore.rotation.x=lerpf(fore.rotation.x,(.17 if free_swing else 0.)*sign_id,blend)
		fore.rotation.z=lerpf(fore.rotation.z,elbow,limb)
		var hand: Node3D=joints["Hand"+tag]
		var wrist:=-.12+.39*call if active else .02
		if free_swing: wrist=-.027-.14*(arm-shoulder.rotation.z)
		if equipped:
			wrist=clampf(hold.z-PI*.5-spine.rotation.z-shoulder.rotation.z-fore.rotation.z,-.98,1.05)
		elif light_hand and lit:
			# 手腕补偿躯干与前臂的角度，抬灯时保持同一只手握持。
			var incline_light:=spine.rotation.z+shoulder.rotation.z+fore.rotation.z
			wrist=clampf(-PI*.5+torch_pitch*.87-incline_light,-.66,.66)
		hand.rotation.z=lerpf(hand.rotation.z,wrist,limb if equipped else blend)
		var curl:=.22+fatigue*.13
		if free_swing: curl=.64 if running else .41
		if transit=="pipe": curl=.88
		if active: curl=lerpf(curl,.04,lean)
		if light_hand or (sign_id==1 and (grip or role=="tao")): curl=.94
		elif sign_id==1: curl+=pulse*.65
		if sign_id==field_load.side: curl=lerpf(curl,.84,field_load.grip)
		var channel_id:=0 if sign_id>0 else 1
		grasp[channel_id]=lerpf(grasp[channel_id],curl,blend)
		for n in 4:
			var finger: Node3D=joints["Finger"+tag+"_"+str(n)]
			finger.rotation.x=lerpf(finger.rotation.x,sign_id*curl*(.78+.11*n),blend)
	complexion.set_shader_parameter("grip",grasp)
	last_phase=phase
	if station:
		_gesture_release=0.
		station.apply(self)
	elif strain.guard>0.:
		_gesture_release=0.
		strain.protect(self,lit or tools.lamp,held_tool!="",lips,quiet)
	elif field_load.grip>0.:
		_gesture_release=0.
		field_load.brace(self)
	elif stomach>0. or lips>0.:
		_gesture_release=stomach+lips
		_hand_target=Vector3(-48.,30.+2.*sin(quiet*5.),-16.)
		if lips>0.:
			var across:=lerpf(-20.,11.,smoothstep(11.53,12.29,quiet))
			_hand_target=head.transform*Vector3(-37.,11.,across)
		_rest_hand(_hand_target,_gesture_release)
	elif not hand_free or torch_on or tools.lamp or held_tool!="" or phase not in ["walk","idle"]:
		_gesture_release=0.
	elif _gesture_release>0.:
		_gesture_release=move_toward(_gesture_release,0.,dt*3.6)
		if _gesture_release>0.: _rest_hand(_hand_target,_gesture_release)
	if attitude: attitude.pose(self,phase,reach,lit or held_tool!="" or tools.lamp or strain.guard>0. or strain.tired>.1 or field_load.bracing,dt)

# Right palm follows the breathing torso, or wipes across the lower lip.
# Solve in chest space so turning never reverses which hand is used.
func _rest_hand(target:Vector3,weight:float,side:=-1) -> void:
	var arm:Node3D=joints["Arm"+str(side)]
	var sleeve:Node3D=joints["Sleeve"+str(side)]
	var palm:Node3D=joints["Hand"+str(side)]
	_rest_arm={arm:arm.basis,sleeve:sleeve.basis,palm:palm.basis}
	var upper:=sleeve.position.length()
	var lower:=palm.position.length()+17.
	var delta:=target-arm.position
	var axis:=delta.normalized()
	var d:=clampf(delta.length(),absf(upper-lower)+.1,upper+lower-.1)
	var along:=(upper*upper-lower*lower+d*d)/ (2.*d)
	var pole:=Vector3(.16,-1.,.75*side).slide(axis).normalized()
	var elbow:=axis*along+pole*sqrt(maxf(0.,upper*upper-along*along))
	var a:=Basis(Quaternion(sleeve.position.normalized(),elbow.normalized()))
	var b:=Basis(Quaternion(palm.position.normalized(),(a.inverse()*(delta-elbow)).normalized()))
	# 连续持物时消除反复插值累积的浮点误差，保持关节基正交。
	arm.basis=arm.basis.orthonormalized().slerp(a,weight)
	sleeve.basis=sleeve.basis.orthonormalized().slerp(b,weight)
	palm.basis=palm.basis.orthonormalized().slerp(Basis(Vector3.FORWARD,.1),weight)

func emitter() -> Node3D:
	return joints["Light"+str(TORCH_SIDE)]

func emitter_tip() -> Vector3:
	return emitter().to_global(Vector3(2,-36,6*TORCH_SIDE))
