extends "res://tests/vertical_contacts.gd"
## 真实街面走同样的距离，不动场景时钟采集同机位的身体对照。
var photos:Image
var fit_distance:=0.
var fit_lift:=Vector2.ZERO
const CELL:=Vector2i(212,280)
const STATES:=["fit","wounded","hungry","tired"]
const STEP:=1./60.

func frame(row:int,column:int) -> void:
	if not photos: return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var view=g.world.building
	var frame_image:=root.get_texture().get_image()
	frame_image.convert(Image.FORMAT_RGB8)
	var p:Vector2=view.camera.unproject_position(view.player_body.global_position)/Vector2(view.view.size)
	var origin:=Vector2i(p*Vector2(frame_image.get_size()))-Vector2i(CELL.x>>1,CELL.y-29)
	photos.blit_rect(frame_image,Rect2i(origin,CELL),Vector2i(column,row)*CELL)

func exercise(row:int,walk:bool) -> void:
	var s=g.s
	var k=g.world.building.keeper
	var mode:int=g.Locomotion.WALK if walk else g.Locomotion.RUN
	var capture:=[25,51,78] if walk else [15,22,29]
	var label:String=STATES[row]
	s.body.hunger=100. if label=="hungry" else 0.
	s.body.stamina=18. if label=="tired" else 100.
	s.body.injury=int(label=="wounded")
	s.feet=Vector2(412,615)
	g.world.facing=1
	g._sync(true)
	for i in 56: g.step(STEP)
	var clear:=Vector2.ZERO
	var sole:=INF
	var start:float=s.feet.x
	for i in range(109 if walk else 42):
		g.step(STEP,1,mode)
		if i>12:
			# 慢走时滚动的靴尖仍承重。用离地净高，排除脚跟抬起的角度。
			clear=clear.max(k.steps.lift*24. if walk else k.steps.up)
			for foot in k.steps._feet: sole=minf(sole,foot.y)
		if i in capture: await frame(row,capture.find(i))
	if row==0:
		fit_distance=s.feet.x-start
		fit_lift=clear
	check(k.steps.walk.active==walk and clear.x>0. and clear.y>0.,label+" 两脚交替迈步")
	check(fit_distance>0. and absf(s.feet.x-start-fit_distance)<.1,label+" 同步速下行走距离一致")
	check(sole> -1.5 and sole<.5,label+" 支撑脚落地")
	if row==1: check(clear.x<fit_lift.x*.65 and absf(clear.y-fit_lift.y)<.5,label+" 伤侧抬脚低")
	for i in 58: g.step(STEP)
	await frame(row,3)
	var palm:Vector3=k.spine.to_local(k.joints["Hand-1"].to_global(Vector3(0,-17,0)))
	if row==1: check(palm.distance_to(Vector3(-49,82,-31))<4.,"护上身")
	if row==2: check(palm.distance_to(Vector3(-50,27,-17))<4.,"护腹")
	if row==3: check(k.hips.position.y<219 and k.spine.rotation.z>.33,"屈膝俯身")
	var a:Vector3=k.steps._feet[0]
	var b:Vector3=k.steps._feet[1]
	for i in 22: g.step(STEP)
	check(k.steps._feet[0].distance_to(a)<.45 and k.steps._feet[1].distance_to(b)<.45,label+" 停步时双脚不漂移")
	print("walk " if walk else "run ",label," lifts=",clear," ground=",sole," palm=",palm," hip=",k.hips.position.y," bend=",k.spine.rotation.z)
	for i in 33: g.step(STEP,-1,mode)
	await frame(row,4)
	for i in 46: g.step(STEP)
	await frame(row,5)
	check(k.direction==-1 and k.steps._feet[0].y> -1.5 and k.steps._feet[1].y> -1.5,label+" 反向停稳")

func busy() -> void:
	var s=g.s
	var k=g.world.building.keeper
	s.body.hunger=100.
	s.body.stamina=16.
	s.body.injury=2
	for i in 48: g.step(STEP)
	check(k.strain.guard>.9 and k.strain.tired>.9,"伤饿乏力并存")
	k.perform("walk",.2,1,0.,true,false,k.previous_time+STEP)
	check(k.emitter().visible and not k._rest_arm.has(k.joints["Arm-1"]) and k._rest_arm.has(k.joints.Arm1),"持灯时用另一手护肋")
	for phase in ["hurt","up","down","pulse","call","evade","idle"]:
		k.transit="pipe" if phase in ["up","down"] else ""
		k.perform(phase,.31,1,.5 if k.transit=="" else 0.,false,false,k.previous_time+STEP)
		check(k._rest_arm.is_empty() and k.strain.clearance==Vector2.ONE,phase+" 让出关节")
	# 三项同时生效，按实机投影检验管箍与梯面。
	ride("pump",1,false,true)
	ride("laundry",-1,false,false)
	check(samples.has_all(["pipe grip","pipe sole","steps sole"]),"握管和踩梯的取样完整")
	for key in samples:
		var measurement:Vector2=samples[key]
		check(measurement.x>15 and measurement.y<(.95 if key.ends_with("mesh") else .025),key+" 接触误差")
	s.body.consume(100,0)
	s.body.stamina=95.
	s.body.injury=0
	for i in 75: g.step(STEP)
	check(k.strain.guard==0. and k.strain.tired==0. and k._rest_arm.is_empty(),"恢复后放开双手")

func light_study() -> void:
	for setup in [["shop",366,1,"lamp"],["laundry",1158,1,"wall"],["forge",1058,1,"guard"],["beacon",760,1,"backlight"]]:
		g.world.bearings._trip=0
		place(setup[0],setup[1],setup[2])
		for i in 26: g.step(STEP)
		await shot(setup[3])
	g.world.zoom=1.35
	for setup in [["forge",1134,1,"foundry"],["laundry",1041,1,"wash"]]:
		g.world.bearings._trip=0
		place(setup[0],setup[1],setup[2])
		for i in 34: g.step(STEP)
		await shot(setup[3])

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.world.building.opening.stop()
	g.notice.hide()
	g.countdown=0.
	g.world.markers=false
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.flow.flags.merge({"till":true,"shelf":true},true)
	s.inv.opening_kit=false
	s.day.day=2
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=2
	check(s.enter("trail")=="" and s.harbor.roaming,"夜探出门")
	if "--shots" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		photos=Image.create_empty(CELL.x*6,CELL.y*4,false,Image.FORMAT_RGB8)
	for walk in [false,true]:
		for row in STATES.size(): await exercise(row,walk)
		if photos:
			var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
			if folder=="": folder="user://keeper-action"
			DirAccess.make_dir_recursive_absolute(folder)
			check(photos.save_png(folder.path_join("walking.png" if walk else "conditions.png"))==OK,"保存同机位动作")
	busy()
	if photos: await light_study()
	g.queue_free()
	await process_frame
	print("Keeper condition ",checks," checks, ",failed," failed")
	quit(int(failed>0))
