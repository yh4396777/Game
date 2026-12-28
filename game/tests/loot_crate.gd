extends "res://tests/opening_016.gd"
## 走到旧街木箱，所有测试和截图只操作沙盒会话。
const OUTPUT := "res://../build/loot-crate"
const Crate = preload("res://ui/loot_crate.gd")

func capture(label:String) -> void:
	if not snap: return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(OUTPUT).simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	ok(root.get_texture().get_image().save_png(path.path_join(label + ".png")) == OK, "保存实机 " + label)

func mouse(at:Vector2, button:=MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)

func play() -> void:
	snap = DisplayServer.get_name() != "headless" and "--shots" in OS.get_cmdline_user_args()
	g = Game.new()
	g.sandbox = true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.instant = true
	for i in 175: g.step(1./60.)
	await pickup_gear()
	travel("door")
	travel("well")
	for i in 134: g.step(1./60.)
	visit_stall()
	travel("opening_box","pack")
	var p = g.panel.pack
	p.set_process(false)
	var inv = g.s.inv
	ok(inv.list_at("opening_box").size() == 8, "八件开局用品")
	ok(p._crate != null, "夜间货箱显示实物")
	await capture("01-closed")
	p._process(.102)
	await capture("02-hinge")
	p._process(.36)
	await capture("03-open")
	ok(p._crate.phase == 1., "箱盖已打开")
	key(KEY_RIGHT)
	ok(p._focus_id() != "", "方向键聚焦")
	p._process(.16)
	await capture("04-focus")
	key(KEY_ENTER)
	ok(p._held != "", "键盘提起")
	key(KEY_ESCAPE)
	ok(g.panel.page == "pack" and p._held == "" and inv.list_at("opening_box").size() == 8, "取消拿取")
	key(KEY_ESCAPE)
	ok(g.panel.page == "", "取消返回")
	var closing = g.overlay.get_children().filter(func(child):return child is Crate.Closing)
	ok(closing.size()==1,"关闭时只留箱壳")
	if closing:
		closing[0].set_process(false)
		closing[0]._process(.105)
		await capture("05-close")
		closing[0]._process(.18)
	await process_frame
	g.show_page("pack","opening_box")
	p = g.panel.pack
	p.set_process(false)
	var grid: Dictionary = p._grids.opening_box
	mouse(grid.area.position + Vector2(30,30))
	ok(p._crate.phase==1. and p._selected!="" and inv.list_at("opening_box").size()==8,"箱盖动作中可直接选物")
	mouse(p._take.get_center())
	ok(inv.list_at("bag").size()==8 and inv.list_at("opening_box").is_empty(),"鼠标全取只提交一次")
	p._process(.10)
	ok(not p._crate.transfers.is_empty(),"已提交物品移动")
	await capture("06-transfer")
	p._process(.25)
	ok(p._crate.transfers.is_empty(),"入包结束")
	await capture("07-emptied")
	mouse(p._close.get_center())
	ok(g.panel.page=="","鼠标关闭立即返回")
	g.panel.quiet_motion=true
	g.show_page("pack","opening_box")
	p = g.panel.pack
	p.set_process(false)
	ok(p._crate.phase == 1., "减弱动态不翻盖")
	var source = inv.list_at("bag")[0]
	ok(inv.move(source.id,"opening_box") == "", "放回一件")
	key(KEY_F)
	ok(inv.list_at("bag").size()==8 and p._crate.transfers.is_empty(),"键盘全取无动画")
	key(KEY_TAB)
	ok(g.panel.page=="","Tab 返回")
	g.panel.quiet_motion=false
	g.show_page("pack","trail_box_shop")
	ok(not g.panel.visible,"篷布辊不能按箱子打开")
	var roadside := "trail_box_fish"
	ok(Crate.Receptacles.kind(roadside)=="crate","鱼行后街保留木箱开法")
	var torch: String = inv.add("flashlight","bag",45,"夜探")
	var cargo: String = inv.add("screw",roadside,45,"路边")
	ok(g.s.away() and torch != "" and cargo != "", "野外箱子和手电筒")
	g.show_page("pack",roadside)
	p = g.panel.pack
	p.set_process(false)
	ok(p._crate!=null and p._windows[roadside].open and not p._crate.lit, "路边旧箱")
	key(KEY_L)
	ok(g.s.lit() and g.panel.page=="", "开灯后既有操作返回现场")
	g.show_page("pack",roadside)
	p = g.panel.pack
	p.set_process(false)
	p._process(.4)
	ok(p._crate.lit and g.s.lit(), "手电照进箱底")
	await capture("08-trail")
	key(KEY_L)
	g.show_page("pack",roadside)
	p = g.panel.pack
	p.set_process(false)
	p._process(.4)
	ok(not p._crate.lit and not g.s.lit(), "熄灯")
	p._center_on(cargo)
	mouse(p._pointer,MOUSE_BUTTON_RIGHT)
	ok(not p._menu.is_empty(),"右键物品菜单")
	key(KEY_ESCAPE)
	ok(p._menu.is_empty() and g.panel.page=="pack" and inv.items[cargo].loc==roadside,"关闭菜单不取物")
	var extra: String = inv.add("wood",roadside,45,"路边")
	ok(extra != "", "箱中放入大件")
	key(KEY_F)
	ok(inv.items[cargo].loc=="bag","沿街取物即时结算")
	ok(inv.items[extra].loc==roadside and not p._crate.transfers.has(extra) and p._warning,"背包不够，原件留在箱中")
	key(KEY_ESCAPE)
	ok(inv.items[cargo].loc=="bag" and g.panel.page=="","动效中离开不重复结算")
	g.show_page("pack","ground_"+roadside)
	ok(g.panel.pack._crate==null,"地面物品不显示箱盖")
	key(KEY_ESCAPE)
	g.queue_free()
	await process_frame
	print("Loot crate: %d checks, %d failed" % [n,fail])
	quit(int(fail > 0))
