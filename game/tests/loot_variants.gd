extends "res://tests/loot_crate.gd"
## 同一晚从现场打开五种容器。固定动画进度截取实际库存格与盖板。
const TrailRun = preload("res://raid/trail_run.gd")
const EXAMPLES := {"laundry":"parcel","pump":"locker","annex":"safe","rooftank":"bin","fish":"crate"}
const GRIPS := {"parcel":Vector2(.5,.68),"locker":Vector2(.755,.495),"safe":Vector2(.52,.5),"bin":Vector2(.43,.866)}

func point(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)

func pull_variant(p, loc: String, kind: String) -> void:
	var r: Rect2 = p._windows[loc].rect.grow(7)
	var from: Vector2 = r.position+r.size*GRIPS[kind]
	var to := from+Vector2(0,75 if kind in ["safe","locker"] else -93)
	point(from,true)
	p._process(.34)
	ok(p._crate.pulling and p._crate.phase==0.,"抓住 "+kind)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.global_position = to
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	ok(p._crate.phase>0. and p._held=="","实物随指针动 "+kind)
	point(to,false)
	ok(not p._crate.pulling and p._held=="" and p._selected=="","松开不误取 "+kind)
	p._process(.95)
	ok(p._crate.phase==1.,"松开后继续打开 "+kind)

func avenue() -> void:
	var s = g.s
	var trail = s.harbor.trail
	trail.arrive("pump")
	TrailRun.Roads.enter(s,0,true)
	trail.road.index=7
	var loc := TrailRun.Roads.bin_id(trail.road)
	TrailRun.populate(s)
	s.feet.x = TrailRun.places(s)[loc][0]
	g._sync(true)
	travel(loc,"pack")
	if g.panel.page!="pack": return
	var p = g.panel.pack
	var expected := TrailRun.Receptacles.kind(loc)
	ok(p._crate.kind==expected and p._crate.tint==TrailRun.Receptacles.tint(loc),"长街款式与现场相同")
	ok(p._container_title(loc,"")==TrailRun.Receptacles.label(loc),"长街名牌")
	await capture("avenue")
	key(KEY_ESCAPE)
	g.show_page("pack","ground_"+loc)
	ok(not g.panel.pack._crate and g.panel.pack._other_hold()==loc,"散落物回原容器")
	key(KEY_ESCAPE)

func visit(zone: String) -> void:
	var s = g.s
	s.harbor.trail.arrive(zone)
	var row: Dictionary = s.harbor.trail.current()
	s.level = TrailRun.Layout.sections[zone].box
	s.feet = Vector2(row.box,765-150*s.level)
	TrailRun.populate(s)
	g._sync(true)
	for i in 22: g.step(1./60.)
	travel(row.bin,"pack")
	if g.panel.page!="pack": return
	var p = g.panel.pack
	p.set_process(false)
	var kind: String = EXAMPLES[zone]
	var inv = s.inv
	var items: Array = inv.list_at(row.bin)
	ok(p._crate and p._crate.kind==kind and not items.is_empty(),zone+" 样式和物资")
	if not p._crate or items.is_empty(): return
	var item: Dictionary = items[0]
	# 测试实物和其他库存一起进入翻找队列。
	key(KEY_ESCAPE)
	var id:String=inv.add("cell",row.bin,80,"巡夜")
	g.interact(row.bin)
	p=g.panel.pack
	p.set_process(false)
	await capture(kind+"-closed")
	var mid: float = {"safe":.45,"parcel":.21,"locker":.24}.get(kind,.36)
	p._process(mid*p._crate.opening_time)
	await capture(kind+"-latch")
	p._process((.66-mid)*p._crate.opening_time)
	await capture(kind+"-hinge")
	p._process(.5)
	ok(p._crate.phase==1. and inv.items[item.id].loc==row.bin,"打开不预取物资")
	key(KEY_F)
	ok(inv.items[item.id].loc==row.bin and p._page_items().is_empty(),"跳过开盖也要翻找 "+kind)
	for frame in 300:
		if p.search.current(inv)=="": break
		g.step(.1)
	ok(p._page_items().size()==inv.list_at(row.bin).size(),"依次认出实物 "+kind)
	await capture(kind+"-open")
	# Inspect a physical object from the same container, then put it back.
	# Closing inspection must not take anything or re-arm the original grip.
	ok(id!="","实物能放入 "+kind)
	if id!="":
		var original:Dictionary=inv.items[id].duplicate(true)
		p._center_on(id)
		mouse(p._pointer)
		key(KEY_V)
		ok(g.panel.page=="inspect" and g.panel.get_child(0)._model_view!=null,"从容器检视电池 "+kind)
		if g.panel.page=="inspect":
			key(KEY_TAB)
			key(KEY_ESCAPE)
		p=g.panel.pack
		p.set_process(false)
		ok(g.panel.page=="pack" and g.panel.arg==row.bin and p._selected==id,"检视后仍在原格 "+kind)
		ok(p._crate.kind==kind and p._crate.phase==1. and not p._crate.pulling and inv.items[id]==original,"盖板保持打开，物件不转移 "+kind)
		inv.remove(id)
	key(KEY_ESCAPE)
	ok(g.panel.page=="" and inv.items[item.id].loc==row.bin,"取消不取物")
	for child in g.overlay.get_children():
		if child is Crate.Closing and not child.is_queued_for_deletion(): child._process(.30)
	await process_frame
	if kind in GRIPS:
		g.interact(row.bin)
		p = g.panel.pack
		p.set_process(false)
		pull_variant(p,row.bin,kind)
		key(KEY_ESCAPE)
		ok(inv.items[item.id].loc==row.bin,"拖动没有结算 "+kind)
		g.interact(row.bin)
		p = g.panel.pack
		p.set_process(false)
		if kind=="locker":
			var box: Rect2 = p._windows[row.bin].rect.grow(7)
			var at: Vector2 = box.position+box.size*GRIPS.locker
			point(at,true)
			p.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			point(at,false)
			ok(not p._crate.pulling and p._crate.phase==1.,"失焦结束拉动")
			key(KEY_ESCAPE)
			g.interact(row.bin)
			p = g.panel.pack
			p.set_process(false)
			var screw: String = inv.add("screw",row.bin,50,"测试")
			p._pointer=at
			var cell: Vector2i = p._cell(row.bin)
			ok(inv.move(screw,row.bin,cell.x,cell.y)=="","拉手下放一枚螺丝")
			mouse(at)
			ok(not p._crate.pulling and p._selected==screw,"物品和拉手重叠时先选物品")
			inv.remove(screw)
		else:
			p._center_on(item.id)
			mouse(p._pointer)
			ok(not p._crate.pulling and p._selected==item.id,"物品先于盖板响应")
		key(KEY_ESCAPE)
	g.interact(row.bin)
	p = g.panel.pack
	p.set_process(false)
	p._process(.05)
	if kind in ["safe","locker"]: key(KEY_F)
	else: mouse(p._take.get_center())
	ok(p._crate.phase==1. and inv.items[item.id].loc=="bag","重开已搜过的箱子可直接全取 "+kind)
	key(KEY_TAB)
	ok(g.panel.page=="" and inv.items[item.id].loc=="bag","转移中收起只结算一次")
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	g.interact(row.bin)
	ok(g.panel.pack._crate.phase==1. and inv.list_at(row.bin).is_empty(),"减弱动态直接打开空箱")
	key(KEY_ESCAPE)
	g._apply_access({"show_keys":false})

func play() -> void:
	snap = DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	g = Game.new()
	g.sandbox = true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.world.markers=false
	g._apply_access({"show_keys":false})
	var s = g.s
	s.flow.stage = "trading"
	s.flow.rank = 2
	s.inv.opening_kit = false
	s.day.day = 8
	s.day.hour = 18
	s.day.shop = "closed"
	s.flow.acknowledged = 8
	s.level = 1
	s.feet = Vector2(305,615)
	g._sync(true)
	ok(s.enter("trail")=="","出发")
	for zone in EXAMPLES: await visit(zone)
	await avenue()
	g.queue_free()
	await process_frame
	print("Loot variants ",n," checks, ",fail," failed")
	quit(int(fail>0 or n<66))
