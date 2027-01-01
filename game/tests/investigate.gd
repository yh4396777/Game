extends SceneTree
## Godot --path game --resolution 1280x720 --script res://tests/investigate.gd
## 只走试玩主控，用独立沙盒；不打开、写入或删除任何玩家存档。
const Main = preload("res://main.gd")
const Store = preload("res://core/save_store.gd")
const STEP := 1.0/30.0
var game
var directory := ""
var count := 0
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("截图需要带渲染的 Godot 窗口。")
		quit(1)
		return
	root.size = Vector2i(1280,720)
	directory=OS.get_environment("FOG_TRAIL_SHOTS")
	if not directory: directory=ProjectSettings.globalize_path("res://../build/v4-story").simplify_path()
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		push_error("无法创建截图目录")
		quit(1)
		return
	game = Main.new()
	game.sandbox = true
	game.saves = Store.new("qa_case_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	root.add_child(game)
	game.set_process(false)
	var done = await _story()
	for n in [1,2]:
		var path: String = game.saves.prefix+"_manual%d.json" % n
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path)!=OK:
			push_error("清理调查测试槽失败")
			failed=true
	game.queue_free()
	await create_timer(0.3).timeout
	if not done or failed:
		push_error("调查路线没有完成，已输出 %d 张。" % count)
		quit(1)
		return
	print("Results: %d story frames, 0 failed" % count)
	quit()

func _check(ok: bool, description: String) -> bool:
	if not ok:
		failed = true
		push_error("调查路线中断 · "+description+" · 当前界面 "+game.panel.page)
	return ok

func _frame(name: String) -> void:
	await create_timer(0.23).timeout
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	if not _check(shot.get_size()==Vector2i(1280,720),"窗口尺寸"): return
	if not _check(shot.save_png(directory.path_join(name+".png"))==OK,name): return
	count += 1
	print("FRAME ",name)

func _press(control, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	control._input(ev)
	if key==KEY_CTRL:
		ev.pressed=false
		control._input(ev)

func _advance(seconds: float) -> void:
	for frame in roundi(seconds/STEP): game.step(STEP)

func _travel(id: String, page: String, approach := 0.0) -> bool:
	var w = game.world
	w.request(id)
	for frame in 1500:
		game.step(STEP)
		if game.panel.visible or w.goal=="": break
		if approach>0 and w.stair==0 and game.s.level==w.places[id][1] and absf(w.player.position.x-w.places[id][0])<approach:
			return _check(page=="",id+" 途中")
	if id.begins_with("to_"): return _check(game.s.harbor.area==id.trim_prefix("to_"),"换区 "+id)
	if id=="boat": return _check(game.s.harbor.area=="pier","到达候船室")
	if id=="sail": return _check(game.s.harbor.area=="depot","渡船到南堤")
	return _check(w.nearby()==id and game.panel.page==page,"前往 "+id+" / "+page)

func _drag(control, point: Vector2, action := "move") -> void:
	var screen: Vector2 = control.get_global_transform_with_canvas()*point
	if action=="move":
		var motion := InputEventMouseMotion.new()
		motion.position = screen
		motion.global_position = screen
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
		return
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = action=="press"
	if button.pressed: button.button_mask = MOUSE_BUTTON_MASK_LEFT
	button.position = screen
	button.global_position = screen
	root.push_input(button,true)

func _dial(control) -> bool:
	control.set_process(false)
	var f: int = game.s.tuning
	var center: Vector2 = control.KNOB
	var a := PI-0.035
	var start := center+Vector2.RIGHT.rotated(a)*120
	_drag(control,Vector2(921,236),"press")
	_drag(control,Vector2(921,236),"release")
	if not _check(game.s.tuning==f,"点击刻度不能跳频"): return false
	_drag(control,start,"press")
	_drag(control,center+Vector2.RIGHT.rotated(a+0.092)*120)
	if not _check(game.s.tuning==f+4,"旋钮跨 ±π"): return false
	_drag(control,start)
	if not _check(game.s.tuning==f,"旋钮反转"): return false
	_drag(control,center)
	_drag(control,start)
	if not _check(game.s.tuning==f,"经过轴心不跳频"): return false
	for n in range(1,33):
		var p := start-center
		var pointer := center+p.rotated((936-f)*control.RADIO_STEP*n/32)
		_drag(control,pointer)
		if n==32: _drag(control,pointer,"release")
	return _check(game.s.tuning==936 and not control.drag,"鼠标调频")

func _operate(name: String) -> bool:
	var control = game.panel.get_child(0)
	control.set_process(false)
	var car: bool = control.kind=="trunk"
	var pivot: Vector2 = control.TAIL if car else control.LOCK_PLATE
	var start := Vector2(192,0)
	_drag(control,Vector2(241,213),"press")
	_drag(control,pivot+start)
	_drag(control,pivot+start,"release")
	if not _check(not control.drag and control.phase==0.0,"必须从握把起手"): return false
	_drag(control,pivot+start,"press")
	control._process(1.2)
	if not _check(control.phase==0.0,"按住不自动转动"): return false
	var turn: float = control.TAIL_TURN if car else control.TURN
	_drag(control,pivot+start.rotated(-0.2))
	control._process(0.3)
	if not _check(control.phase==0.0,"反方向不计进度"): return false
	_drag(control,pivot+start,"release")
	_drag(control,pivot+start,"press")
	_drag(control,pivot+start.rotated(turn*0.55))
	control._process(0.4)
	await _frame(name)
	_drag(control,pivot+start.rotated(turn+0.02))
	if car:
		_drag(control,pivot+start.rotated(turn+0.02)-Vector2(0,61))
	else:
		_drag(control,pivot+start.rotated(turn+0.02),"release")
	control._process(0.5)
	if not _check(control.stage==1,"第一道动作完成"): return false
	if car:
		var end := pivot+start.rotated(turn+0.02)
		control._process(0.1)
		if not _check(control.phase>0.0,"下压转上提不必二次按下"): return false
		_drag(control,end-Vector2(0,123))
		control._process(0.31)
		await _frame("09b-lift")
		_drag(control,end-Vector2(0,193))
		_drag(control,end-Vector2(0,193),"release")
	else:
		var lever: Vector2 = control.LEVER
		_drag(control,lever+Vector2(304,0),"press")
		_drag(control,lever+Vector2(304,0).rotated(0.43))
		control._process(0.32)
		await _frame("12b-handle")
		_drag(control,lever+Vector2(304,0).rotated(0.72))
		_drag(control,lever+Vector2(304,0).rotated(0.72),"release")
	control._process(0.54)
	return _check(game.panel.page=="pack",name+" 未打开容器")

func _click(control, where: Vector2) -> void:
	_drag(control,where,"press")
	_drag(control,where,"release")

func _inspect_marker() -> bool:
	var w=game.world
	game.step(STEP,1)
	if not _check(w.nearby()=="trunk" and w.destination<0,"走近后停止"): return false
	for z in [0.8,1.3]:
		w.camera(z-w.zoom)
		_advance(.65)
		await _frame("08a-near" if z<1 else "08b-near")
		if not _check(w._focus_id=="" and not w._focus_rect.has_area(),"夜探没有悬浮交互提示"): return false
		if not _check(w.at_pointer(w.pin("trunk"))=="trunk","物件仍可直接命中"): return false
		if not _check(w.at_pointer(w.pin("fridge"))=="","不命中离屏物品"): return false
	var shop_markers:bool=w.markers
	_press(game,KEY_H)
	game.step(STEP)
	if not _check(w.markers==shop_markers and w.nearby()=="trunk" and w._focus_rect==Rect2(),"H 不改变店铺标记，夜探仅命中物件"): return false
	w.camera(1-w.zoom)
	return true

func _beam() -> bool:
	game.step(STEP,1)
	_advance(.75)
	await _frame("06b-dark")
	var dark := root.get_texture().get_image()
	_press(game,KEY_F)
	_advance(.32)
	if not _check(game.beam.field.visible and game.s.lit(),"手电照明"): return false
	await _frame("06c-beam")
	var bright := root.get_texture().get_image()
	var mat: ShaderMaterial=game.beam.material_light
	var source: Vector2=mat.get_shader_parameter("source")
	var axis: Vector2=mat.get_shader_parameter("axis")
	var unit: float=mat.get_shader_parameter("unit")
	var gain := 0.0
	for n in range(41,141):
		var sample := Vector2i((source+axis*n*unit)*.8)
		if Rect2i(0,0,1280,720).has_point(sample):
			gain+=bright.get_pixelv(sample).get_luminance()-dark.get_pixelv(sample).get_luminance()
	print("BEAM source ",source," axis ",axis," sampled gain ",gain/100)
	if not _check(gain>1.0,"手电实际像素亮度"): return false
	game.step(.18,-1)
	_advance(.34)
	var left: Vector2=mat.get_shader_parameter("axis")
	if not _check(left.x<0 and axis.x>0 and source.distance_to(mat.get_shader_parameter("source"))>5,"转身后光束与光源"): return false
	await _frame("06d-turn")
	_press(game,KEY_L)
	game.step(STEP)
	return _check(not game.s.lit() and not game.beam.field.visible,"关闭手电")

func _pick_route() -> bool:
	var s=game.s
	if not _check(game.saves.manual_save(1,game._snapshot()),"开柜前写入沙盒"): return false
	var c=game.panel.get_child(0)
	c.set_process(false)
	await _frame("11b-choice")
	_click(c,c.PICK_SLOT.get_center())
	if not _check(c._picking(),"鼠标选撬锁"): return false
	game.command("unbolt/pick")
	if not _check(not s.unlocked,"不能跳过手势"): return false
	var hub: Vector2=c.LOCK_PLATE
	var start:=Vector2.UP.rotated(-.675)*139
	var end:=start.rotated(1.38)
	var half: float=s.skills.pick_time()*.5
	_drag(c,hub+start,"press")
	_drag(c,hub+start.rotated(-.29))
	_drag(c,hub+start.rotated(-.29),"release")
	if not _check(c.phase==0 and not c.held and c._miss>0 and s.skills.progress.pick==0,"按错归零"): return false
	await _frame("11c-miss")
	_drag(c,hub+start,"press")
	_drag(c,hub+end)
	c._process(half*.56)
	_drag(c,hub+end,"release")
	if not _check(c.phase==0 and not c.held and not s.unlocked and s.skills.progress.pick==0,"松手中断"): return false
	_drag(c,hub+start,"press")
	_drag(c,hub+end)
	var remaining: float=s.run.remaining
	_advance(half)
	c._process(half+.02)
	if not _check(c._return_arc and c.phase==.5 and s.run.remaining<remaining-2,"刻印变向与夜探计时"): return false
	await _frame("11d-seal")
	_drag(c,hub+start)
	_advance(half)
	c._process(half+.02)
	_drag(c,hub+start,"release")
	if not _check(c.stage==1 and not s.unlocked,"手柄仍未按下"): return false
	var lever: Vector2=c.LEVER
	var hand:=Vector2(272,0)
	_drag(c,lever+hand,"press")
	_drag(c,lever+hand.rotated(.68))
	_drag(c,lever+hand.rotated(.68),"release")
	c._process(.42)
	if not _check(s.unlocked and s.skills.progress.pick==1 and game.panel.page=="pack","撬锁成功"): return false
	game.command("unbolt/pick")
	if not _check(s.skills.progress.pick==1,"熟练度只算一次"): return false
	await _frame("11e-open")
	if not _check(game.saves.manual_save(2,game._snapshot()),"开柜后写入沙盒"): return false
	game._restore_slot(2)
	if not _check(game.paused and game.s.unlocked and game.s.skills.progress.pick==1,"读档保留开柜和熟练度"): return false
	game.command("back")
	game._restore_slot(1)
	if not _check(game.paused and not game.s.unlocked and game.s.skills.progress.pick==0 and game.s.key_in_bag(),"读档恢复铜钥匙与技能"): return false
	game.command("back")
	game.interact("locker")
	c=game.panel.get_child(0)
	await process_frame
	await RenderingServer.frame_post_draw
	_click(c,c.PICK_SLOT.get_center())
	if not _check(not c.keyed,"切换技能"): return false
	_click(c,c.KEY_SLOT.get_center())
	return _check(c.keyed,"切回钥匙")

func _story() -> bool:
	var s = game.s
	_advance(0.9)
	await _frame("01-bedroom")
	if not _travel("build","build"): return false
	game.command("skills/pick")
	if not _check(game.panel.page=="skills","手艺笔记"): return false
	await _frame("02-skills")
	game.command("skill/learn:pick")
	if not _check(s.skills.knows("pick") and s.skills.pick_time()==5,"学习撬锁"): return false
	game.command("back")
	game.command("back")
	_press(game,KEY_T)
	game.command("wait/18")
	game.command("confirm/18")
	if not _check(s.day.hour==18,"傍晚"): return false
	if not _travel("door","",435.0): return false
	await _frame("03-follow")
	if not _travel("door","",32.0): return false
	await _frame("04-door")
	if not _travel("door","night"): return false
	_advance(0.6)
	await _frame("05-routes")
	game.panel.large_type=true
	game.panel.show_keys=false
	game.panel.quiet_motion=true
	game.command("routes/ferry")
	await _frame("05a-map")
	game.panel.large_type=false
	game.panel.show_keys=true
	game.panel.quiet_motion=false
	game.command("depart/street")
	_press(game,KEY_CTRL)
	if not _check(s.away() and game.world.quiet,"夜探"): return false
	_advance(0.9)
	await _frame("05b-street")
	if not _travel("to_apartment",""): return false
	_advance(1.0)
	await _frame("06-apartment")
	if not await _beam(): return false
	if not _travel("radio","radio"): return false
	var radio = game.panel.get_child(0)
	if not _dial(radio): return false
	if not _check(s.broadcast and s.tuning==936,"收听港务台"): return false
	await _frame("07-radio")
	game.command("back")
	if not _travel("trunk","",11): return false
	await _frame("08-car")
	if not await _inspect_marker(): return false
	if not _travel("trunk","trunk"): return false
	if not await _operate("09-trunk"): return false
	await _frame("10-key")
	_press(game.panel.pack,KEY_F)
	if not _check(s.key_in_bag(),"拿到钥匙"): return false
	game.command("back")
	_advance(0.7)
	await _frame("11-open-trunk")
	if not _travel("locker","lock"): return false
	if not await _pick_route(): return false
	s=game.s
	if not await _operate("12-lock"): return false
	if not _check(s.skills.progress.pick==0,"铜钥匙路线不加撬锁熟练度"): return false
	var box: String = s.inv.list_at("locker")[0].id
	game.command("inspect/"+box)
	if not _check(game.panel.page=="inspect","查看饭盒"): return false
	await _frame("13-lunch")
	var lunch = game.panel.get_child(0)
	if not _check(not s.lid_read() and not lunch._reading() and not lunch._options.has("text"),"未翻面不暴露文字"): return false
	_drag(lunch,lunch.CLIP,"press")
	_drag(lunch,lunch.CLIP-Vector2(0,120))
	_drag(lunch,lunch.CLIP-Vector2(0,120),"release")
	lunch._process(0.41)
	if not _check(s.market.flags.get("lid",false),"翻看盒盖"): return false
	await _frame("14-letter")
	if not _check(lunch._options.is_empty() and not lunch._gloss.visible,"饭盒内只见原文"): return false
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	wheel.position=lunch.get_global_transform_with_canvas()*lunch._sheet().get_center()
	root.push_input(wheel,true)
	if not _check(lunch._zoom and not lunch._gloss.visible,"滚轮放大"): return false
	await _frame("14b-zoom")
	_drag(lunch,lunch._pose2d()*lunch._ink.center(2))
	if not _check(lunch._gloss.line=="靠窗那一份先别收。","只看这一行"): return false
	await _frame("14c-text")
	_drag(lunch,Vector2(210,305))
	if not _check(not lunch._gloss.visible,"离开原文"): return false
	_press(lunch,KEY_Z)
	_press(lunch,KEY_TAB)
	if not _check(not lunch._zoom and "小满" in lunch._gloss.line,"键盘逐行读"): return false
	_click(lunch,Vector2(19,510))
	if not _check(game.panel.pack._selected==box,"关窗回到饭盒"): return false
	_press(game.panel.pack,KEY_F)
	game.command("back")
	if not _travel("exit",""): return false
	_advance(1.15)
	await _frame("15-exit")
	var progress: float=s.run.exit_time
	var remaining: float=s.run.remaining
	var patrols: Array=s.run.patrols.duplicate(true)
	if not _check(progress>0.98 and progress<2,"撤离中"): return false
	_press(game,KEY_B)
	_advance(3.5)
	if not _check(progress==s.run.exit_time and remaining==s.run.remaining and patrols==s.run.patrols,"整理时冻结撤离、巡逻、倒计时"): return false
	await _frame("15b-paused")
	_press(game,KEY_B)
	game.step(.05)
	if not _check(is_equal_approx(progress+.05,s.run.exit_time),"撤离接续"): return false
	# 首夜到这里还在潜行。先松开潜行，再走出撤离区，按实际位置核对。
	if game.world.quiet: _press(game,KEY_CTRL)
	for n in 18:
		game.step(STEP,1)
		if absf(game.world.player.position.x-s.run.exit_x)>=48.: break
	if not _check(s.away() and absf(game.world.player.position.x-s.run.exit_x)>=48. and s.run.exit_time==0,"离开出口清零，脚下 %.1f，出口 %.1f，撤离 %.2f" % [game.world.player.position.x,s.run.exit_x,s.run.exit_time]): return false
	if not _travel("exit",""): return false
	game.step(s.run.HOLD-s.run.exit_time-.03)
	if not _check(s.away(),"未满两秒不结算"): return false
	game.step(.04)
	if not _check(not s.away() and s.day.hour==22 and s.inv.count_kind("clue")==1,"撤离归店"): return false
	await _frame("16-return")
	if game.world.follow or game.world.closeup.visible: game.command("camera")
	_advance(0.9)
	await _frame("17-midnight")
	game.command("settle")
	game.command("wait/18")
	game.command("confirm/18")
	if not _check(s.day.day==2 and s.day.hour==18,"次日晚"): return false
	if not _travel("door","night"): return false
	await _frame("18-tide")
	game.command("depart/street")
	if not _travel("boat",""): return false
	_advance(1)
	await _frame("19-pier")
	if not _travel("to_street",""): return false
	if not _check(s.harbor.boat(s.day.day) and s.level==2,"取消保留船班"): return false
	if not _travel("boat",""): return false
	if not game.world.follow: game.command("camera")
	_advance(1)
	await _frame("20-shelter")
	if not _travel("sail","",50): return false
	await _frame("21-boarding")
	if not _travel("sail",""): return false
	_advance(0.8)
	if not _check(s.inv.list_at("shipment").size()==2 and s.run.remaining<475,"渡船补给及时间"): return false
	await _frame("22-depot")
	return true
