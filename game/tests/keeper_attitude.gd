extends SceneTree
## 一对同节拍的老雷。逐帧比较原始步态，确认抬腕、扫视让出关节后没有残留。
## --resolution 1280x720 --audio-driver Dummy --script res://tests/keeper_attitude.gd -- --shots
## 设置 FOG_ATTITUDE_SHOTS 指向输出目录。四帧均出自店内的真实柜台镜头。
const Keeper=preload("res://world/keeper_3d.gd")
const Session=preload("res://core/session.gd")
const Map=preload("res://world/map.gd")
const T=preload("res://ui/theme.gd")
var passed:=0
var failed:=0
var s:=Session.new()
var k:=Keeper.new()
var ref:=Keeper.new()
var shots:=""

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,message:String) -> void:
	if ok: passed+=1
	else:
		failed+=1
		push_error(message)

func step(count:int,phase:="idle",reach:=0.,lit:=false,reduced:=false) -> void:
	for frame in count:
		var time:=maxf(0.,k.previous_time)+1./60.
		for actor in [k,ref]:
			T.reduced=reduced or actor==ref
			actor.condition(s)
			actor.perform(phase,fposmod(time*1.62,1.),-1,reach,lit,false,time)
		T.reduced=false

func same(ids:Array) -> bool:
	for id in ids:
		var a:Node3D=k.joints[id]
		var b:Node3D=ref.joints[id]
		if not a.global_transform.is_equal_approx(b.global_transform): return false
	return true

func released(why:String) -> void:
	check(k.attitude.gesture=="" and same(["Hand-1","Hand1","Boot-1","Boot1"]) and k.head.global_transform.is_equal_approx(ref.head.global_transform),why)

func stop() -> void:
	step(46,"walk")
	step(23)

func _motion() -> void:
	stop()
	check(k.attitude.gesture=="scan" and not same(["Sleeve1"]) and absf(k.head.rotation.y-ref.head.rotation.y)>.33,"停步后义臂收住、抬颏扫视")
	check(same(["Boot1","Boot-1","Hand-1"]),"扫视不动脚和空闲侧")
	step(1,"idle",0.,false,true)
	released("减弱动态立即还原")
	stop()
	released("连续走停不重复扫视")
	var clearance:=INF
	for frame in 510:
		step(1)
		var p:=k.spine.to_local(k.joints["Hand-1"].global_position)
		clearance=minf(clearance,Vector2(p.x,p.z).length())
		if k.attitude.gesture=="watch" and k.attitude.age>=.72: break
	check(clearance>45.,"抬腕途中手腕在躯干外侧")
	var wrist:Node3D=k.joints["Sleeve-1"]
	var face:=wrist.to_global(Vector3(-2,-65,-21))
	var eyes:=k.head.to_global(Vector3(-30,35,0))
	var to_eyes:=face.direction_to(eyes)
	var dial:=to_eyes.dot(-wrist.global_basis.z.normalized())
	var sight:=to_eyes.dot(k.head.global_basis.x.normalized())
	print("watch normal=%.3f gaze=%.3f"%[dial,sight])
	check(k.attitude.gesture=="watch" and dial>.8 and sight>.8,"表面朝向眼睛，视线落在右腕")
	check(same(["Boot1","Boot-1","Hand1"]),"看表时不改变支撑脚与义臂")
	step(1,"idle",0.,true)
	released("中途开灯")
	check(k.emitter().visible,"灯跟随原持灯手")
	step(840)
	released("不连续看表")
	for phase in ["walk","up","pulse","hurt","evade","call","examine","reach"]:
		step(14,"idle",0.,true)
		# 换日重置冷却，确保每次都从实际触发的动作中断。
		s.day.day+=1
		stop()
		check(k.attitude.gesture=="scan",phase+" 前已开始扫视")
		for actor in [k,ref]:
			actor.transit="pipe" if phase=="up" else ""
			actor.examining=phase=="examine"
			actor.study_kind="water" if actor.examining else ""
		step(15 if phase=="walk" else 1,"idle" if phase in ["examine","reach"] else phase,.65 if phase in ["pulse","hurt","evade","call","reach"] else 0.)
		released(phase+" 让出关节")
		for actor in [k,ref]:
			actor.transit=""
			actor.examining=false
			actor.study_kind=""

func _frame(m:Map,id:String) -> void:
	if shots=="": return
	# 等候和接客用相同的柜台近景，保持姿态时钟不动，等待各层视口完成。
	m.closeup._approach=1.
	m.lens.cut(m,0.,true)
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var path:=shots.path_join(id+".png")
	if m.closeup.caster.attitude.gesture!=id or image.get_size()!=Vector2i(1280,720) or image.save_png(path)!=OK:
		check(false,"动作或截图错误 "+path)
	else: print("saved ",path)

func _waiting(m:Map) -> void:
	m.markers=false
	for kind in ["meal","meal","water","water"]: s.inv.add(kind,"shelf",85,"开店")
	m.facing=1
	m.player.pose(m.facing,true)
	for frame in 46:
		m.player.position.x=m.places.till[0]-129.+frame*1.6
		m.player.travel("walk",1.6)
		m.lens.cut(m,1./60.,true)
	m.player.travel("idle",0.)
	for frame in 23: m.lens.cut(m,1./60.,true)
	await _frame(m,"scan")
	for frame in 570:
		m.lens.cut(m,1./60.,true)
		var mood=m.closeup.caster.attitude
		if mood.gesture=="watch" and mood.age>=.72: break
	await _frame(m,"watch")
	m.facing=-1

func _counter() -> void:
	if not InputMap.has_action("harbor_left"): InputMap.add_action("harbor_left")
	var m:=Map.new()
	root.add_child(m)
	s.day.shop="open"
	m.setup(s)
	m.refresh(true)
	s.trade.event_driven=true
	if shots!="": await _waiting(m)
	for guest in ["broker","dockworker"]:
		s.trade.serving=false
		s.trade.queue=[{"id":guest,"seller":false,"kind":"meal"}]
		s.trade.patience=45.
		s.trade.arrived+=1
		check(s.trade.start_service()=="","实际接待 "+guest)
		for frame in 25: m.closeup.update_stage(m,1./60.,true)
		var actor=m.closeup.caster
		check(m.closeup.visitor.visible and not m.closeup.visitor.attitude,"访客不继承老雷动作")
		if guest=="broker":
			check(actor.attitude.gesture=="bargain" and actor.head.rotation.z<-.08,"压价客进场抬颏")
			await _frame(m,"bargain")
		else:
			check(actor.attitude.gesture=="","未听完前不抢话")
			s.trade.hear(s.day)
			for frame in 46: m.closeup.update_stage(m,1./60.,true)
			check(actor.attitude.gesture=="listen" and actor.head.rotation.z>.10,"听完港工后俯身点头")
			await _frame(m,"listen")
		for frame in 180: m.closeup.update_stage(m,1./60.,true)
		check(actor.attitude.gesture=="","同次到访不重复")
	s.trade.queue.clear()
	s.trade.serving=false
	m.queue_free()
	await process_frame

func _trail() -> void:
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	check(s.enter("trail")=="","夜探出门")
	step(510)
	s.run.patrols=[{"gone":false,"floor":s.level,"x":s.feet.x+121.}]
	stop()
	released("近处巡逻阻止闲动作")
	s.run.patrols.clear()
	stop()
	check(k.attitude.gesture=="scan","安全落脚才扫视")
	s.run.encounter.cycle="carry"
	step(1)
	released("抱箱优先")
	k.as_guest("buyer","broker","broker")
	step(1)
	check(not k.attitude,"改扮访客时丢弃旧关节引用")

func _run() -> void:
	var prior:=T.reduced
	if "--shots" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		shots=OS.get_environment("FOG_ATTITUDE_SHOTS")
		if shots=="": shots="user://attitude"
		if DirAccess.make_dir_recursive_absolute(shots)!=OK:
			push_error("无法创建截图目录 "+shots)
			quit(1)
			return
		root.size=Vector2i(1280,720)
	s.new_game(305)
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=9
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=9
	s.level=1
	s.feet=Vector2(305,615)
	for actor in [k,ref]:
		root.add_child(actor)
		actor.set_stride(85.,108.)
	_motion()
	await _counter()
	_trail()
	T.reduced=prior
	k.queue_free()
	ref.queue_free()
	await process_frame
	if shots!="": await RenderingServer.frame_post_draw
	print("keeper_attitude passed=%d failed=%d"%[passed,failed])
	quit(int(failed>0 or passed<36))
