extends SceneTree
## 跑、停、反向在同一节拍器上采样。实测脚底坐标而非步相开关。
const Rig=preload("res://world/keeper_3d.gd")
const Locomotion=preload("res://world/locomotion.gd")
var failures:=0
var g
var stamp:=.0
var peak_turn:=0.
var launch_slip:=0.
var rest_drift:=0.
var minimum_gap:=INF
var worst_dip:=0.
var idle_flip:=0.
var pinned:=0
var checks:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func soles(k) -> Array:
	var feet:=[]
	for id in ["Boot-1","Boot1"]:
		feet.append(k.to_local(k.joints[id].to_global(k.steps.SOLE))*108./1.7)
	return feet

func measure(k,rate:float,sign_id:int,fast:bool,load:float) -> void:
	k.initialized=false
	k.position.x=0.
	k.posture.x=load
	var dt:=1./rate
	var mode:=Locomotion.RUN if fast else Locomotion.WALK
	k.steps.walking=mode==Locomotion.WALK
	var cycle:=Locomotion.cycle(mode,false)
	var speed:=Locomotion.speed(mode,false)
	k.set_stride(Locomotion.CYCLE,108.)
	for n in int(rate*.5):
		stamp+=dt
		k.perform("idle",.25,sign_id,0.,false,false,stamp)
	var before:=soles(k)
	var seed:=Locomotion.start(sign_id)
	var dx:=0.
	var ref:int=-1
	for segment in 6:
		var walk:=segment in [0,1,3]
		var facing:=-sign_id if segment in [1,2,3,4] else sign_id
		k.set_stride(cycle if walk else Locomotion.CYCLE,108.)
		var count:=roundi(rate*(.43 if walk else .58))
		for i in range(count):
			stamp+=dt
			var prev_yaw:float=k.root.rotation.y
			var dist:float=dt*speed if walk else 0.
			seed=fposmod(seed+dist/cycle,1.) if walk else .25
			dx+=dist*facing
			# 与 Actor.travel 相同，停稳起步按朝向选支撑脚，运动中转向保留步相。
			if i==0 and segment in [0,3]: seed=Locomotion.start(facing)+dist/cycle
			k.position.x=dx*1.7/108.
			k.perform("walk" if walk else "idle",seed,facing,0.,false,false,stamp)
			var feet:=soles(k)
			var yaw_speed:=absf(angle_difference(prev_yaw,k.root.rotation.y))/dt
			peak_turn=maxf(peak_turn,yaw_speed)
			var gap:float=feet[0].distance_to(feet[1])
			minimum_gap=minf(gap,minimum_gap)
			for pt in feet: worst_dip=minf(worst_dip,pt.y)
			if segment==0 and (i+1)*dt<=.045:
				if i==0:
					var d0:float=absf(feet[0].x+dx-before[0].x)
					var d1:float=absf(feet[1].x+dx-before[1].x)
					ref=0 if d0<d1 else 1
				launch_slip=maxf(launch_slip,absf(feet[ref].x+dx-before[ref].x))
				if k.steps.pivot>=0: pinned+=1
			if not walk:
				if segment==5 and i==0: idle_flip=maxf(idle_flip,maxf(feet[0].distance_to(before[0]),feet[1].distance_to(before[1])))
				if i/rate>.4:
					for j in 2: rest_drift=maxf(rest_drift,before[j].distance_to(feet[j]))
				before=feet
			check(feet[0].is_finite() and feet[1].is_finite(),"finite feet")

func row(label:String,commands:Array) -> void:
	var view=g.world.building
	var size:=Vector2i(206,337)
	var montage:=Image.create_empty(size.x*4,size.y*2,false,Image.FORMAT_RGB8)
	for i in 8:
		g.step(1./60.,commands[i],Locomotion.RUN)
		g.step(1./60.,commands[i],Locomotion.RUN)
		await process_frame
		await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		var foot:Vector2=view.camera.unproject_position(view.player_body.global_position)/Vector2(view.view.size)
		var origin:=Vector2i(foot*Vector2(frame.get_size()))-Vector2i(size.x>>1,size.y-26)
		origin=origin.clamp(Vector2i.ZERO,frame.get_size()-size)
		montage.blit_rect(frame,Rect2i(origin,size),Vector2i(i%4,i>>2)*size)
	var path:=OS.get_environment("FOG_MOTION_SHOTS")
	if path=="": path=ProjectSettings.globalize_path("res://../build/motion-study").simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	check(montage.save_png(path.path_join(label+".png"))==OK,"frame strip")

func capture() -> void:
	g=load("res://main.gd").new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.world.markers=false
	g.s.feet=Vector2(562,465)
	g.s.level=2
	g.world.follow=true
	g._sync(true)
	for i in 30: g.step(1./30.)
	for i in 4: await process_frame
	await row("start",[1,1,1,1,1,1,1,1])
	await row("turn",[-1,-1,-1,-1,-1,-1,-1,-1])
	await row("brake",[0,0,0,0,0,0,0,0])
	for i in 18: g.s.inv.add("metal","bag",70,"test")
	for i in 20: g.step(1./60.)
	await row("load",[-1,-1,-1,-1,1,1,1,1])
	g.queue_free()
	await process_frame

func idle_study(k) -> void:
	k._hungry=true
	k._dry=true
	k._idle_time=0.
	k.previous_time=0.
	var hand:Node3D=k.joints["Hand-1"]
	var before:=Vector3.ZERO
	for i in 795:
		k.perform("idle",0.,1,0.,false,false,float(i)/60.)
		var pos:Vector3=k.spine.to_local(hand.to_global(Vector3(0.,-17.,0.)))
		if i>0: check(pos.distance_to(before)<12.,"no idle jump")
		before=pos
		if i==300: check(pos.distance_to(Vector3(-48.,30.,-16.))<4.,"stomach")
		if i==720: check(k.head.to_local(k.spine.to_global(pos)).distance_to(Vector3(-37.,11.,0.))<10.,"mouth")
	k._idle_time=11.93
	k.perform("idle",0.,1,0.,false,false,13.25)
	var held:Vector3=hand.global_position
	k.perform("walk",.1,1,0.,false,false,13.266)
	check(held.distance_to(hand.global_position)<.08,"soft gesture interruption")
	k.perform("idle",0.,1,0.,true,false,14.)
	check(k._rest_arm.is_empty() and k._idle_time==0.,"torch frees the wrist")

func run() -> void:
	var k:=Rig.new()
	root.add_child(k)
	for hz in [30.,60.,120.]:
		for facing in [-1,1]:
			for fast in [true,false]:
				for load in [0.,1.]: measure(k,hz,facing,fast,load)
	print("peak yaw=",peak_turn," launch slip=",launch_slip," rest drift=",rest_drift," min gap=",minimum_gap," dip=",worst_dip," idle turn first step=",idle_flip," launch pins=",pinned)
	check(peak_turn<25.,"turn acceleration")
	check(launch_slip<.25 and pinned>42,"planted launch")
	check(worst_dip>-.35 and rest_drift<.1 and idle_flip<3.,"ground contact")
	check(minimum_gap>7.5,"boots clear one another")
	idle_study(k)
	k.free()
	if DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args(): await capture()
	print("Motion study ",checks," checks, ",failures," failed")
	quit(int(failures>0))
