extends SceneTree
## 键盘事件送进 InputMap，再按固定帧率驱动游戏入口。存档只在内存中。
const Main=preload("res://main.gd")
const Keys=preload("res://ui/keymap.gd")
const DT:=1./60.
var g
var checks:=0
var failed:=0
var held:={}

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)

func key(code:Key,down:bool) -> void:
	if down: held[code]=true
	else: held.erase(code)
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=down
	ev.shift_pressed=held.has(KEY_SHIFT)
	ev.ctrl_pressed=held.has(KEY_CTRL)
	ev.alt_pressed=held.has(KEY_ALT)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func tap(code:Key) -> void:
	key(code,true)
	key(code,false)

func click(at:Vector2,button:=MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=at
		ev.global_position=at
		ev.button_index=button
		ev.pressed=down
		root.push_input(ev,true)

func travel(speed:float,label:String,frames:=12) -> void:
	var start:float=g.halls.place if g.halls.visible else g.s.feet.x
	for i in frames: g._process(DT)
	var end:float=g.halls.place if g.halls.visible else g.s.feet.x
	var actual:float=(end-start)/(DT*frames)
	check(absf(actual-speed)<.05,label+"（预期 %.2f，实测 %.2f）"%[speed,actual])

func shot(label:String) -> void:
	for i in 3: await process_frame
	for node in g.panel.card.find_children("*","Control",true,false):
		if node is Label or node is Button:
			check(Rect2(0,0,1600,900).encloses(node.get_global_rect()),label+" "+node.text)
	var out:=OS.get_environment("FOG_CONTROLS_SHOTS")
	if DisplayServer.get_name()=="headless" or out=="": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(label+".png"))==OK,label)

func help_pages() -> void:
	for large in [false,true]:
		g._apply_access({"large":large,"quiet_motion":true,"ink":large})
		var suffix:="-large" if large else ""
		g.panel.set_meta("help_section",0)
		tap(KEY_F1)
		check(g.panel.page=="help","F1 打开场景操作")
		await shot("help"+suffix)
		for b in g.panel._choices:
			if b.text=="夜探":
				click(b.get_global_rect().get_center())
				break
		check(g.panel.get_meta("help_section",0)==3,"查看夜探操作")
		await shot("night"+suffix)
		tap(KEY_F1)
		check(not g.panel.visible,"F1 关闭操作")
		tap(KEY_ESCAPE)
		g.command("keymap")
		await shot("keys"+suffix)
		tap(KEY_ESCAPE)
		tap(KEY_ESCAPE)
	g._apply_access({})

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	g.command("new")
	g.world.building.opening.stop()
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=4
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=4
	s.level=2
	s.feet=Vector2(505,465)
	g._sync(true)
	travel(0,"站稳")
	key(KEY_D,true)
	travel(51.,"默认走路",180)
	check(g.world.building.keeper.steps.walking and absf(g.world.player.stride-.25)<.001,"三秒走两轮")
	key(KEY_SHIFT,true)
	travel(332,"按住 Shift")
	check(not g.world.building.keeper.steps.walking,"跑姿")
	key(KEY_SHIFT,false)
	travel(51.,"松开 Shift")
	key(KEY_ALT,true)
	travel(415,"单独按住 Alt")
	key(KEY_ALT,false)
	key(KEY_D,false)
	travel(0,"释放停步")
	key(KEY_A,true)
	travel(-51.,"向左行走")
	key(KEY_SHIFT,true)
	g._background(true)
	travel(0,"失焦")
	g._background(false)
	tap(KEY_ESCAPE)
	travel(0,"恢复后没有残留移动")
	key(KEY_A,false)
	key(KEY_SHIFT,false)
	check(Keys.rebind(KEY_SHIFT,KEY_G)=="" and Keys.rebind(KEY_ALT,KEY_Y)=="" and Keys.rebind(KEY_D,KEY_X)=="","改绑移动和两档跑")
	g._apply_access(JSON.parse_string(JSON.stringify(g._options())))
	key(KEY_D,true)
	travel(0,"旧移动键失效")
	key(KEY_D,false)
	key(KEY_X,true)
	key(KEY_SHIFT,true)
	travel(51.,"自定义移动，旧跑键失效")
	key(KEY_SHIFT,false)
	key(KEY_G,true)
	travel(332,"改绑跑步")
	key(KEY_G,false)
	key(KEY_Y,true)
	travel(415,"改绑加速跑")
	key(KEY_Y,false)
	key(KEY_X,false)
	Keys.restore({})
	s.feet=Vector2(486,465)
	g._sync(true)
	travel(0,"工坊前站稳",42)
	var target:Vector2=g.world.stage.to_global(g.world._objects.build.get_center())
	click(target)
	check(g.world.goal=="build","点选工坊")
	travel(332,"点选沿用跑速",6)
	key(KEY_ALT,true)
	travel(415,"点选途中加速",6)
	key(KEY_ALT,false)
	click(target,MOUSE_BUTTON_RIGHT)
	travel(0,"右键取消寻路")
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="","夜探")
	g._sync(true)
	travel(0,"进入街区",42)
	check(not g.world.transitioning(),"过门淡出后再量步幅和耗气")
	key(KEY_D,true)
	var air:float=s.run.remaining
	travel(118.,"装罐后步行快过静步",32)
	check(is_equal_approx(g.world.player.nominal_cycle,96.) and is_equal_approx(air-s.run.remaining,32.*DT),"快步按长步幅落脚，耗气仍按实际秒数")
	key(KEY_SHIFT,true)
	travel(332.,"夜街按住跑步",10)
	key(KEY_SHIFT,false)
	key(KEY_ALT,true)
	travel(415.,"夜街按住加速跑",10)
	key(KEY_ALT,false)
	travel(118.,"松开回到快步",10)
	key(KEY_D,false)
	key(KEY_CTRL,true)
	key(KEY_A,true)
	travel(0,"Ctrl+A 不移动")
	key(KEY_CTRL,false)
	travel(0,"先松开 Ctrl 不补走")
	key(KEY_A,false)
	check(not g.world.quiet,"Ctrl+A 不改变静步")
	key(KEY_ALT,true)
	tap(KEY_TAB)
	check(not g.panel.visible,"Alt+Tab 不打开背包")
	key(KEY_ALT,false)
	tap(KEY_CTRL)
	check(g.world.quiet,"Ctrl 切换静步")
	key(KEY_D,true)
	key(KEY_SHIFT,true)
	travel(82,"静步优先于跑步")
	key(KEY_SHIFT,false)
	key(KEY_ALT,true)
	travel(82,"静步优先于加速跑")
	key(KEY_ALT,false)
	key(KEY_D,false)
	tap(KEY_CTRL)
	check(not g.world.quiet and Keys.rebind(KEY_CTRL,KEY_U)=="","关闭并改绑静步")
	tap(KEY_CTRL)
	check(not g.world.quiet,"原静步键失效")
	tap(KEY_U)
	check(g.world.quiet,"新静步键")
	tap(KEY_U)
	Keys.restore({})
	await help_pages()
	g.queue_free()
	await process_frame
	print("Keeper controls ",checks," checks, ",failed," failed")
	quit(int(failed>0))
