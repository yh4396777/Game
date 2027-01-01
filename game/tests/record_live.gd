extends SceneTree
## 完整主场景输入，固定步长复现灯光、接触和回稳。-- --shots 另存画面。
var g
var errors:=0
var capture:=false

func _initialize() -> void:
	_test.call_deferred()

func _check(ok:bool,label:String) -> void:
	if ok: return
	push_error(label)
	errors+=1

func _key(k:Key) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=k
	ev.pressed=true
	g._input(ev)

func _advance(count:int) -> void:
	for frame in count: g._process(1./60.)

func _settle_scene()->void:
	for frame in 60:
		_advance(1)
		if frame>=9 and g.world._fade<=0. and not g.world._curtain.visible: break
	_check(g.world._fade<=0. and not g.world._curtain.visible,"等场景转场完成再对照桌面")

func _ring(down:bool) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=KEY_ENTER
	ev.pressed=down
	root.push_input(ev,true)

func _delivery(desk,name:String,recipient:String)->void:
	var stage=desk.controls.get_node_or_null("Visitors")
	_check(stage!=null and stage.passing and stage.holding==recipient,"当面交出"+name)
	if not stage or not stage.sleeve: return
	stage.set_process(false)
	var start:float=stage.sleeve.position.x
	for i in 30: stage._process(1./60.)
	var contact:float=stage.sleeve.position.x
	_check(stage.hand_targets.size()==2,"两人都伸手接住"+name)
	var worst:=0.
	for actor in stage.hand_targets:
		var side:=-1 if actor==stage.actors.vic else 1
		var wrist:Node3D=actor.joints["Hand"+str(side)]
		var local:=wrist.position+wrist.position.normalized()*17.
		var world:Vector3=wrist.get_parent().to_global(local)
		var err:float=world.distance_to(stage.hand_targets[actor])*stage.SCALE
		worst=maxf(worst,err)
	_check(worst<2.,"手指与"+name+"接触，误差 %.2f px"%worst)
	print("Workshop ",name," max contact error %.2f px"%worst)
	await _shot(name)
	for i in 37: stage._process(1./60.)
	_check(start<contact and contact<stage.sleeve.position.x,"从老雷手里接走"+name)

func _shot(label:String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,_check)
	if not capture: return
	var directory:=OS.get_environment("FOG_TRAIL_SHOTS")
	if directory=="": directory=ProjectSettings.globalize_path("res://../build/outlook-check").simplify_path()
	DirAccess.make_dir_recursive_absolute(directory)
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(directory.path_join(label+".png"))==OK,"shot "+label)

func _timing() -> void:
	if not OS.get_cmdline_user_args().has("--timing"): return
	for frame in 12:
		g.world.update_view(1./60.,true)
		await process_frame
	var samples:=[]
	var meshes:int=preload("res://world/guest_tailor.gd").fitted.size()
	var t:=Time.get_ticks_usec()
	for frame in 90:
		g.world.update_view(1./60.,true)
		await process_frame
		var end:=Time.get_ticks_usec()
		samples.append((end-t)*.001)
		t=end
	samples.sort()
	print("Live ferry with Xiaoman and patrol, 90 frames p50=%.1f p95=%.1f ms, cached sets=%d"%[samples[45],samples[85],meshes])
	_check(preload("res://world/guest_tailor.gd").fitted.size()==meshes,"no per-frame tailored mesh allocation")

func _test() -> void:
	capture=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots")
	g=preload("res://main.gd").new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	s.day.hour=18
	s.day.shop="closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.harbor.shortcuts.ferry=true
	_check(s.enter("ferry")=="","enter ferry")
	# The arrival window starts once the curtain has cleared.
	g._sync(true)
	for frame in 30:
		if g.world._fade<=0. and not g.world._curtain.visible: break
		_advance(1)
	var arrival:float=s.run.grace
	_advance(ceili(arrival*60.))
	_check(s.run.health==3 and s.run.grace<.001,"safe arrival expires")
	s.feet.x=557
	g.world.facing=1
	s.run.patrols[0].x=632.
	g._sync(true)
	g.beat_hud._process(.01)
	_advance(15)
	_check(s.run.patrols[0].state=="alert","telegraph")
	_check(g.world.building._residents.any(func(a):return a.visible and a._guest_id=="xiaoman"),"Xiaoman present")
	await _timing()
	await _shot("before-hit")
	_key(KEY_K)
	_advance(11)
	_check(g.world.building.keeper.last_phase=="pulse" and s.run.patrols[0].marks==2,"impact")
	await _shot("contact")
	_advance(18)
	_key(KEY_Q)
	_advance(34)
	_check(s.run.patrols[0].points==1,"timed response")
	_key(KEY_E)
	_check(g.panel.page=="handover" and not s.run.carrying(),"review the actual box first")
	g.command("handover/"+g.panel.arg)
	_advance(22)
	var clip=g.world.building._handover
	_check(clip!=null and clip.cargo and clip.contact and clip.error_px<2.,"both hands on the crate")
	if clip: print("Handover max contact error %.2f px"%clip.error_px)
	await _shot("handover")
	_advance(29)
	_check(s.harbor.searched.get("handed",0)==1,"delivery recorded")
	_key(KEY_K)
	_advance(48)
	_check(s.run.cleared==1 and s.run.health==3,"encounter clear")
	await _shot("aftermath")
	# 测试直接切到夜市，给渡口交货回执留出本该在路上走完的时间。
	if g.notice.visible: _advance(ceili(g.countdown*60.)+1)
	s.harbor._arrive(s,"subway")
	s.level=0
	s.feet=Vector2(693,765)
	g._sync(true)
	_settle_scene()
	await _shot("dealer-shelf")
	s.feet=Vector2(760,765)
	var id:String=s.inv.add("cup","bag",52,"港口工具箱")
	g._sync(true)
	_advance(5)
	_key(KEY_E)
	var desk=g.record_desk
	_check(desk.visible and desk.page=="broker","E opens old dealer")
	var selected:int=s.records.counter.quotes(s).map(func(row):return row.id).find(id)
	desk._act("quote:"+str(selected))
	await _shot("dealer")
	desk._act("deal")
	_check(not s.inv.items.has(id),"sale from bag")
	s.day.cash=200
	var copper:int=s.records.counter.quotes(s).map(func(row):return row.id).find("buy")
	if copper>=0:
		desk._act("quote:"+str(copper))
		desk._act("deal")
	_check(s.records.counter.sold_on==s.records.counter.cycle(s),"铜印实物当场离开箱子")
	desk.close()
	s.feet.x=693.
	g._sync(true)
	_settle_scene()
	await _shot("dealer-sold")
	s.harbor._arrive(s,"depot")
	s.level=2
	s.feet=Vector2(530,465)
	g._sync(true)
	_settle_scene()
	await _shot("ticket-table")
	s.feet=Vector2(602,465)
	g._sync(true)
	_advance(24)
	_check(g.world.building._actors[3].model.appearance=="announcer","the announcer has a separate coat and face")
	await _shot("announcer")
	_key(KEY_E)
	_check(desk.visible and desk.page=="port","E opens ticket stack")
	desk._act("wipe")
	await _shot("manifest")
	desk._act("take:"+s.records.serial)
	desk.close()
	s.feet.x=530.
	g._sync(true)
	_settle_scene()
	await _shot("ticket-cleared")
	s.finish(true)
	_check(s.records.owns(s,"seat"),"actual extraction")
	s.level=2
	s.feet=Vector2(820,465)
	g._apply_access({"quiet_motion":false,"show_keys":false})
	g.world.markers=false
	g._sync(true)
	_advance(5)
	_key(KEY_E)
	_check(desk.visible and desk.page=="shop","E opens gramophone")
	desk._act("engineer")
	_check(not s.records.flags.has("heard") and "hall_bell" in desk.allowed and "guest:engineer" not in desk.allowed,"工程师还没到")
	_ring(true)
	_check(not s.records.flags.has("bell"),"键盘只按下还没响铃")
	_ring(false)
	_check(s.records.flags.has("bell"),"松手后拉响铃")
	desk._act("guest:engineer")
	var stage=desk.controls.get_node_or_null("Visitors")
	_check(stage!=null and desk.guest=="","人走近才能开口")
	if stage:
		stage.set_process(false)
		var start:float=stage.floor_at.engineer.x
		for i in 106: stage._process(1./60.)
		await _shot("workshop-arrival")
		_check(stage.floor_at.engineer.x<start and not stage.people.engineer.visible,"从楼道走来时不能抢先交易")
		for i in 100: stage._process(1./60.)
		_check(stage.people.engineer.visible and stage.people.bar.visible,"进门后能找到两位来客")
		await _shot("workshop-door")
	_check(not s.records.flags.has("heard") and "guest:engineer" in desk.allowed,"不能从工坊外层遥控工程师")
	desk._act("guest:engineer")
	_check("engineer" in desk.allowed and not s.records.flags.has("heard"),"先上前打招呼才有试听")
	await _shot("workshop-greeting")
	desk._act("engineer")
	_check(desk.sound.playing and not s.records.flags.has("heard") and not s.records.used.has("engineer"),"落针未完成，不写结局")
	var heard_until:=Time.get_ticks_msec()+15000
	while desk.needle.pending and Time.get_ticks_msec()<heard_until: await process_frame
	_check(s.records.flags.has("heard") and s.records.used.get("engineer")==s.day.day,"hear B side without owning a player")
	await _shot("workshop")
	var money:int=s.day.cash
	desk._act("guest_back")
	desk._act("guest:bar")
	desk._act("trade:sell")
	desk._act("bar_commit")
	await _delivery(desk,"workshop-contact","bar")
	_check(s.day.cash==money+240 and s.records.custody=="bar" and not s.inv.items.has(s.records.serial),"交出原件只结一次")
	desk._act("guest_back")
	s.records.flags.request=true
	s.records.contract=s.day.day
	var a:String=s.inv.add("meal","bag",74,"小满的饭")
	var b:String=s.inv.add("meal","bag",73,"司机那份")
	desk._refresh()
	desk._act("guest:xiaoman")
	desk._act("contract")
	await _delivery(desk,"workshop-meal","xiaoman")
	_check(a!="" and b!="" and s.day.cash==money+350 and not s.inv.items.has(a) and not s.inv.items.has(b),"交给小满的两份餐食只结一次")
	desk.close()
	# 另取旧磅房已签回条、准备摆桌的场景。站远一点，以免人物遮住餐票和第七只饭盒。
	s.day.raid="fresh"
	s.day.hour=18
	s.day.shop="closed"
	s.harbor.shortcuts.depot=true
	s.market.flags.canteen=true
	s.records.route="receipt"
	s.records.flags.license=true
	s.records.settled_on=s.records.trip
	s.records.flags.erase("request")
	s.records.flags.erase("filled")
	s.records.contract=-1
	for i in 2: s.inv.add("meal","bag",78,"本店")
	_check(s.enter("depot")=="","回到旧磅房")
	s.level=2
	s.feet=Vector2(530,465)
	for visitor in s.run.patrols:
		if visitor.floor==2:
			visitor.gone=true
			visitor.delay=0.
	s.records.service(s,"rack")
	_check(s.records.flags.has("rack") and not s.records.flags.has("turned"),"食堂先添一只饭盒")
	g._sync(true)
	_settle_scene()
	var present:Array=g.world.building._residents.filter(func(a):return a.visible and a._guest_id=="announcer")
	_check(present.size()==1 and present[0].position.y==465 and not g.world.watchers[2].visible,"楼道散场，同一位报幕人回秤旁")
	await _shot("meal-rack")
	s.feet.x=704.
	_check(s.records.pass_by(s)!="" and s.records.flags.has("turned"),"走到第七只再摆正")
	s.feet.x=530.
	g._sync(true)
	_settle_scene()
	await _shot("meal-turned")
	g.queue_free()
	await create_timer(.3).timeout
	print("record live failures = ",errors)
	quit(int(errors>0))
