extends SceneTree
const Main=preload("res://main.gd")
const Store=preload("res://core/save_store.gd")
var g
var errors:=0
var checks:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,msg:String) -> void:
	checks+=1
	if not ok:
		push_error(msg)
		errors+=1

func click(at:Vector2,button:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=button
	for state in [true,false]:
		e.pressed=state
		root.push_input(e,true)

func hit(cmd:String) -> void:
	for b in g.panel._choices:
		if b.get_meta("intent","")==cmd and b.is_visible_in_tree() and not b.disabled:
			click(b.get_global_rect().get_center())
			return
	check(false,"No active button "+cmd+" on "+g.panel.arg)

func key(code:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	for state in [true,false]:
		e.pressed=state
		root.push_input(e,true)

func shot(label:String) -> void:
	if DisplayServer.get_name()=="headless": return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+label+".png")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.quiet_motion=true
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.day.day=2
	s.day.cash=900
	s.level=1
	s.feet=Vector2(977,615)
	s.market.flags.shop_rank=1
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	g._sync(true)
	await process_frame
	key(KEY_P)
	check(g.panel.page=="mobile","P opens handset")
	hit("page/mail")
	hit("page/mail:notices")
	key(KEY_ESCAPE)
	check(g.panel.page=="mail" and g.panel.arg=="","notices to inbox")
	hit("sms/1")
	check(s.flow.flags.get("reply")==1,"text answer")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","return from messages")
	hit("phone")
	hit("pad:0")
	hit("pad:1")
	hit("pad:#")
	check(g.panel.page=="phone" and g.panel.arg=="01","food contact")
	hit("phone")
	key(KEY_5)
	key(KEY_2)
	key(KEY_BACKSPACE)
	g._background(true)
	g._background(false)
	for k in [KEY_7,KEY_3,KEY_0,KEY_9,KEY_1,KEY_4,KEY_ENTER]: key(k)
	check(s.flow.flags.has("port") and g.panel.page=="suppliers","register number survives interruption")
	hit("page/shop_rank")
	hit("upgrade_shop/1")
	g.command("upgrade_shop/1")
	check(s.shop_level()==2 and s.day.cash==400,"one upgrade")
	hit("page/management")
	hit("industry/staff")
	check(g.panel.page=="industry" and g.panel.arg=="staff","staff")
	key(KEY_ESCAPE)
	check(g.panel.page=="management","return from management")
	hit("page/mobile")
	g.panel.large_type=true
	hit("page/suppliers")
	await shot("suppliers016")
	hit("supplier/0")
	await shot("big016")
	hit("add_cart/meal")
	hit("add_cart/meal")
	hit("add_cart/water")
	check(s.day.cash==400 and s.flow.deliveries.is_empty(),"no pre-charge")
	hit("page/cart")
	hit("remove_cart/meal")
	await shot("cart016")
	click(Vector2(1042,240),MOUSE_BUTTON_RIGHT)
	check(g.panel.page=="supply","right click back")
	hit("page/cart")
	hit("checkout/0")
	g.command("checkout/0")
	check(s.day.cash==376 and s.flow.deliveries.size()==2,"only two orders")
	check(g.panel.page=="supply_log","manifest")
	hit("phone_close")
	check(not g.panel.visible,"put away")
	key(KEY_P)
	hit("page/bulletin")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","handset journal returns to home")
	key(KEY_P)
	key(KEY_J)
	check(g.panel.page=="bulletin","J")
	key(KEY_J)
	key(KEY_TAB)
	check(g.panel.page=="pack","Tab")
	key(KEY_TAB)
	var store=Store.new("mobile016_"+str(Time.get_ticks_usec()))
	check(store.save(g._snapshot()),"save phone")
	var data:Dictionary=store.load_latest()
	var clone=preload("res://core/session.gd").new()
	check(clone.restore(data) and clone.flow.flags.has("port") and clone.flow.deliveries.size()==2,"load phone")
	g.show_page("delivery")
	g.command("receive/1")
	check(s.flow.deliveries.size()==2,"early collection blocked")
	s.day.shop="closed"
	s.flow.close(s)
	g.show_page("report")
	g._background(true)
	g._background(false)
	check(g.panel.page=="report" and not g.paused,"report interruption")
	g.command("ack")
	check(s.close_day()=="","next day")
	s.feet=Vector2(977,615)
	s.level=1
	g._sync(true)
	g.interact("delivery")
	hit("receive/1")
	g.command("receive/1")
	await shot("delivery016")
	hit("receive_stock/2")
	g.command("receive_stock/2")
	check(s.inv.list_at("kitchen").size()==1 and s.inv.list_at("shelf").is_empty(),"delivery goes to ordinary bin only")
	check(s.inv.count_kind("meal")==1 and s.inv.count_kind("water")==1 and s.flow.deliveries.is_empty(),"claim once")
	print("Handset ",checks," checks, ",errors," failed")
	g.queue_free()
	await process_frame
	# Allow the mixer to release pending WAV playback before the test process exits.
	if DisplayServer.get_name()!="headless": await create_timer(.3).timeout
	quit(int(errors>0))
