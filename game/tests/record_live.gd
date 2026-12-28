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

func _shot(label:String) -> void:
	if not capture: return
	var directory:=ProjectSettings.globalize_path("res://../build/outlook-check").simplify_path()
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
	s.harbor._arrive(s,"subway")
	s.level=0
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
	desk.close()
	s.harbor._arrive(s,"depot")
	s.level=2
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
	s.finish(true)
	_check(s.records.owns(s,"seat"),"actual extraction")
	s.level=2
	s.feet=Vector2(820,465)
	g._sync(true)
	_advance(5)
	_key(KEY_E)
	_check(desk.visible and desk.page=="shop","E opens gramophone")
	desk._act("engineer")
	_check(s.records.flags.has("heard"),"hear B side without owning a player")
	await _shot("workshop")
	desk.close()
	g.queue_free()
	await create_timer(.3).timeout
	print("record live failures = ",errors)
	quit(int(errors>0))
