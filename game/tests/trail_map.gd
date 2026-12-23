extends SceneTree
## 使用真实视口事件，测试档与玩家存档隔离。
const Main = preload("res://main.gd")
const Copy = preload("res://tests/visible_copy.gd")
var g
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, reason: String) -> void:
	checks += 1
	if not value:
		push_error(reason)
		failed += 1

func key(code: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.pressed = down
		ev.keycode = code
		ev.physical_keycode = code
		root.push_input(ev,true)

func button(id: String) -> Button:
	for b in g.panel._choices:
		if b.get_meta("intent","")==id: return b
	return null

func click(at: Vector2, code := MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = code
		ev.position = at
		ev.global_position = at
		ev.pressed = down
		root.push_input(ev,true)

func press(id: String) -> void:
	var b := button(id)
	check(b != null, "缺少动作 " + id)
	if b: click(b.get_global_transform() * (b.size * .5))

func shot(label: String) -> void:
	check(Copy.leak(g.panel).is_empty(), label + " 不暴露内部编号")
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var folder := OS.get_environment("FOG_TRAIL_SHOTS")
	if folder=="": folder=ProjectSettings.globalize_path("res://../build/trail-map").simplify_path()
	DirAccess.make_dir_recursive_absolute(folder)
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"保存图 "+label)

func review(large: bool) -> void:
	g.command("new")
	g._apply_access({"large":large,"ink":large,"quiet_motion":true})
	var s = g.s
	s.flow.stage = "trading"
	s.flow.rank = 2
	s.inv.opening_kit = false
	s.day.day = 4
	s.day.hour = 18
	s.day.shop = "closed"
	s.flow.acknowledged = 4
	s.day.pressure = 3 if large else 0
	if large: s.harbor.rewards.append({"kind":"custom","q":100,"day":2})
	s.level = 1
	s.feet = Vector2(305,615)
	g._sync(true)
	for n in 20: g.step(1./60.)
	await process_frame
	key(KEY_M)
	check(not g.panel.visible and g.notice.text=="还没捡到旧纸图。","开局 M 不展开地图或泄露信息")
	key(KEY_P)
	check(g.panel.page=="mobile" and not button("atlas"),"开局手机无旧纸图")
	key(KEY_ESCAPE)
	key(KEY_E)
	check(g.panel.page=="night","临街门按 E")
	if g.panel.page!="night": return
	check(button("depart/trail")!=null and button("mark/exit")==null,"只有沿街出发")
	await shot("door-large" if large else "door")
	key(KEY_ESCAPE)
	check(s.day.raid=="fresh" and not g.panel.visible,"离开不消耗当晚")
	s.flow.acknowledged = 0
	key(KEY_E)
	check(not button("depart/trail") and not g.panel.shortcuts.has(KEY_E),"未确认报告禁止出发")
	key(KEY_ESCAPE)
	s.flow.acknowledged = 4
	key(KEY_E)
	key(KEY_TAB)
	check(g.panel.page=="pack","出发前可整理背包")
	key(KEY_ESCAPE)
	check(g.panel.page=="night" and s.day.raid=="fresh","从背包回到铺门")
	if large:
		check(button("aid")!=null and button("claim")!=null, "保留求助和待领物")
		press("claim")
		check(s.harbor.rewards.is_empty() and not button("claim"),"鼠标领取且消除动作")
		key(KEY_E)
	else: press("depart/trail")
	check(s.away() and s.harbor.roaming and s.harbor.trail.at=="shop", "进入连续主图")
	if not s.away(): return
	var t = s.harbor.trail
	for n in 24: g.step(1./60.)
	var suffix := "-large" if large else ""
	var shop_markers:bool=g.world.markers
	var light:bool=s.lit()
	var echo:int=s.echo_left()
	var rounds:int=s.inv.count_kind("pellet")
	for code in [KEY_H,KEY_K,KEY_Q,KEY_T,KEY_L]:
		key(code)
		g.step(1./60.)
		check(not g.notice.visible and not g.panel.visible and g.world._focus_id=="" and not g.world._focus_rect.has_area(),"夜探无现场文字 "+OS.get_keycode_string(code)+suffix)
	if light!=s.lit(): key(KEY_L)
	check(g.world.markers==shop_markers and s.echo_left()==echo and s.inv.count_kind("pellet")==rounds,"空街没有目标时不扣弹药或回声，H 不改变店内设置")
	key(KEY_M)
	check(not g.panel.visible and not g.notice.visible and t.stories.maps().is_empty(),"出发不送图，空手按 M 没有现场提示")
	key(KEY_P)
	check(not button("atlas"),"未拾取时在街上也不显示入口")
	key(KEY_M)
	check(g.panel.page=="mobile","无图在手机按 M 保留当前页")
	key(KEY_ESCAPE)
	for id in t.SEGMENTS: t.arrive(id)
	key(KEY_M)
	check(not g.panel.visible,"逛遍街区仍须亲手拾取")
	pick("laundry","story_coat")
	var snapshot: Dictionary = t.dump()
	key(KEY_M)
	check(g.panel.page=="night" and g.panel.arg=="papers" and button("back")!=null,"M 翻看捡到的旧纸图")
	if g.panel.page!="night": return
	check(g.panel._choices.size()==1 and not g.panel.shortcuts.has(KEY_E),"仅一张时只可收起")
	check(page_is("lanes"),"无其他地段进度与文字")
	await shot("yard"+suffix)
	click(Vector2(813,453))
	key(KEY_3)
	key(KEY_E)
	key(KEY_RIGHT)
	check(page_is("lanes") and t.dump()==snapshot and s.harbor.marked=="","不能选点、翻出未收集的图或传送")
	if large: key(KEY_M)
	else: press("back")
	check(not g.panel.visible and s.away(),"关闭地图仍在途中")
	s.feet = Vector2(t.HOME_X,615)
	s.level = 1
	g._sync(true)
	Main.Actions.interact(g,"exit")
	check(s.away() and t.at=="laundry","其他街段即使同坐标也不能回店")
	pick("chain","story_oar")
	pick("forge","story_punch")
	pick("booth","story_ticket")
	pick("plaza","story_lost")
	pick("trestle","story_knot")
	check(t.stories.maps().size()==6,"拾取六张")
	t.arrive("laundry")
	g._sync(true)
	snapshot = t.dump()
	key(KEY_M)
	check(page_is("signal"),"最近拾取优先，和脚下街段无关")
	await shot("mast"+suffix)
	press("previous_paper")
	check(page_is("heights"),"鼠标翻至前一张")
	await shot("hill"+suffix)
	key(KEY_LEFT)
	check(page_is("market"),"左键翻页")
	await shot("rail"+suffix)
	key(KEY_PAGEUP)
	check(page_is("works"),"向上翻页")
	await shot("mill"+suffix)
	key(KEY_LEFT)
	check(page_is("harbor"),"按拾取顺序回看")
	await shot("wharf"+suffix)
	key(KEY_RIGHT)
	check(page_is("works"),"右键翻页")
	press("next_paper")
	check(page_is("market") and snapshot==t.dump(),"翻页不改存档")
	click(Vector2(772,397),MOUSE_BUTTON_WHEEL_DOWN)
	check(page_is("heights"),"滚轮向下翻一张")
	click(Vector2(772,397),MOUSE_BUTTON_WHEEL_UP)
	check(page_is("market"),"滚轮翻回")
	key(KEY_ESCAPE)
	for edge in t.EDGES:
		if edge.latch!="": t.opened[edge.latch]=true
	key(KEY_P)
	press("atlas")
	check(page_is("signal"),"手机翻看同一张，打开捷径不改变纸图")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","收图回手机")
	key(KEY_P)
	var binds := Main.KeyMap.dump()
	check(Main.KeyMap.rebind(KEY_M,KEY_U)=="","改绑翻图")
	key(KEY_M)
	check(not g.panel.visible,"改键后原键不生效")
	key(KEY_U)
	check(button("back")!=null and button("back").text.begins_with("U"),"新地图键显示和操作一致")
	key(KEY_U)
	g.panel.show_keys=false
	key(KEY_U)
	check(button("back")!=null and button("back").text=="收起" and button("next_paper").text=="下一张","隐藏键位提示")
	key(KEY_U)
	g.panel.show_keys=true
	Main.KeyMap.restore(binds)
	t.arrive(t.HOME)
	s.feet = Vector2(t.HOME_X+96,615)
	s.level=1
	g._sync(true)
	Main.Actions.interact(g,"exit")
	check(s.away(),"未走近铺门仍不能回店")
	s.feet = Vector2(t.HOME_X,615)
	t.road = {"line":0,"index":29}
	Main.Actions.interact(g,"exit")
	check(s.away(),"从铺门乘车到长街后不能在同坐标直接回店")
	t.road.clear()
	g._sync(true)
	key(KEY_E)
	check(not s.away(),"铺门按 E 回店")
	key(KEY_M)
	check(page_is("signal") and not button("depart/trail"),"回店后仍能看图，不会误入出发页")
	key(KEY_ESCAPE)
	key(KEY_P)
	await shot("phone"+suffix)
	key(KEY_M)
	check(page_is("signal"),"店内手机 M 可翻图")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","Esc 回到手机")
	press("atlas")
	check(page_is("signal"),"在店内从手机翻阅")
	key(KEY_M)
	check(g.panel.page=="mobile","店内收图也回到手机")
	key(KEY_ESCAPE)

func page_is(zone: String) -> bool:
	var row: Dictionary = g.s.harbor.trail.stories.map_for(zone)
	if row.is_empty() or not g.panel.card or g.panel.arg!="papers": return false
	return g.panel.card.accessibility_name=="%s。%s。%s"%[row.title,row.source,row.note]

# 只布置角色与物件的相对位置，拾取、详情、收起均经真实输入入口。
func pick(place: String, id: String) -> void:
	var s = g.s
	var t = s.harbor.trail
	t.arrive(place)
	var spot: Dictionary = t.stories.props(s)[id]
	s.level = spot.level
	s.feet = Vector2(spot.x,765-150*spot.level)
	g._sync(true)
	var before: int = t.stories.maps().size()
	key(KEY_E)
	check(g.panel.page=="field_detail" and t.stories.maps().size()==before+1, "按 E 拾取 "+id)
	key(KEY_ESCAPE)

func run() -> void:
	g = Main.new()
	g.sandbox = true
	root.add_child(g)
	g.set_process(false)
	for large in [false,true]: await review(large)
	g.queue_free()
	await create_timer(.25).timeout
	print("Trail map ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<110))
