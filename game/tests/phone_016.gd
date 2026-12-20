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

func on_screen(fragment:String) -> bool:
	for label in g.panel.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and fragment in label.text: return true
	return false

func key(code:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	for state in [true,false]:
		e.pressed=state
		root.push_input(e,true)

func shot(label:String) -> void:
	var leak:=preload("res://tests/visible_copy.gd").leak(g.panel)
	check(leak.is_empty(),label+" 暴露内部编号 "+leak)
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
	s.feet=Vector2(preload("res://shop/supplies.gd").DELIVERY_X,615)
	s.market.flags.shop_rank=1
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	g._sync(true)
	await process_frame
	key(KEY_P)
	check(g.panel.page=="mobile","P opens handset")
	hit("phone")
	for k in [KEY_5,KEY_7,KEY_3,KEY_0,KEY_9,KEY_1,KEY_4,KEY_ENTER]: key(k)
	check(s.flow.flags.has("port") and not s.flow.flags.has("reply") and g.panel.arg=="5730914","hand dial before SMS")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	# 另一条路径从没打过电话的第二天开始。
	s.flow.flags.erase("port")
	s.day.log.pop_back()
	check(preload("res://ui/handset.gd").has_port_message({"reply":0}),"old SMS keeps number")
	hit("page/mail")
	hit("page/mail:notices")
	key(KEY_ESCAPE)
	check(g.panel.page=="mail" and g.panel.arg=="","notices to inbox")
	hit("sms/1")
	g.command("register_port/5730914")
	check(s.flow.flags.get("reply")==1 and not s.flow.flags.has("port") and not on_screen("573-0914"),"reply does not give number")
	hit("page/mobile")
	hit("page/mail")
	check(g.panel.arg=="" and g.panel.page=="mail","reopen SMS from physical home key")
	g.panel.large_type=true
	hit("ask_port")
	check(on_screen("573-0914") and not s.flow.flags.has("port"),"ask for number without calling")
	await shot("asked017")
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
	check(s.flow.flags.has("port") and g.panel.page=="phone" and g.panel.arg=="5730914" and on_screen("Lv.2"),"register number survives interruption")
	await shot("contact017")
	var log_size:int=s.day.log.size()
	hit("phone")
	await shot("dial017")
	hit("pad:5730914")
	hit("pad:#")
	g.panel.large_type=false
	check(s.day.log.size()==log_size and g.panel.arg=="5730914","redial without second registration")
	check(g.panel._choices.all(func(b):return b.get_meta("intent","")!="page/suppliers"),"hide suppliers until Lv.2")
	g.command("page/suppliers")
	g.command("supplier/0")
	check(g.panel.page=="phone" and s.shop_level()==1,"registration does not unlock suppliers")
	hit("page/shop_rank")
	hit("upgrade_shop/1")
	g.command("upgrade_shop/1")
	check(s.shop_level()==2 and s.day.cash==400,"one upgrade")
	s.industry.jobs["legacy"]={}
	hit("page/management")
	s.industry.jobs.erase("legacy")
	check(not on_screen("员工") and not on_screen("技能"),"removed staff and skill apps")
	check(g.panel._choices.all(func(b):return b.get_meta("intent","")!="industry/queue"),"legacy jobs cannot expose the production queue")
	key(KEY_ESCAPE)
	check(g.panel.page=="shop_rank","return from management")
	hit("page/mobile")
	g.panel.large_type=true
	hit("page/suppliers")
	await shot("suppliers016")
	hit("supplier/4")
	hit("page/supply:1")
	for kind in ["satchel","patch"]:
		check(on_screen(s.inv.info(kind).name) and g.panel._choices.any(func(b):return b.get_meta("intent","")=="add_cart/"+kind and not b.disabled),"旧街制衣 "+kind)
	key(KEY_ESCAPE)
	hit("supplier/2")
	for page in [1,2]: hit("page/supply:"+str(page))
	check(on_screen(s.inv.info("kit").name) and g.panel._choices.any(func(b):return b.get_meta("intent","")=="add_cart/kit" and not b.disabled),"旧城区电子市场 kit")
	key(KEY_ESCAPE)
	hit("supplier/0")
	await shot("big016")
	hit("add_cart/meal")
	hit("add_cart/meal")
	hit("add_cart/water")
	check(s.day.cash==400 and s.flow.deliveries.is_empty(),"no pre-charge")
	hit("page/cart")
	hit("remove_cart/meal")
	s.day.cash=73
	g.show_page("cart")
	var blocked:=false
	for b in g.panel._choices:
		if b.get_meta("intent","")=="checkout/0":
			blocked=b.disabled and "还差 1 G" in b.text and "74 G" in b.text
	check(blocked,"insufficient balance blocks checkout and preserves the total")
	await shot("cart-short")
	hit("add_cart/meal")
	s.day.cash=400
	hit("remove_cart/meal")
	await shot("cart016")
	click(Vector2(1042,240),MOUSE_BUTTON_RIGHT)
	check(g.panel.page=="supply","right click back")
	hit("page/cart")
	hit("checkout/0")
	g.command("checkout/0")
	check(s.day.cash==326 and s.flow.deliveries.size()==2,"only two orders")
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
	check(clone.restore(data) and clone.flow.flags.has("port") and clone.flow.flags.get("asked_port",false) and clone.flow.deliveries.size()==2,"load phone")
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
	s.feet=Vector2(preload("res://shop/supplies.gd").DELIVERY_X,615)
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
	await _soup_from_counter()
	s.market.introduce(s,"clerk","旧街")
	g.show_page("phone")
	for k in [KEY_0,KEY_5,KEY_ENTER]: key(k)
	check(g.panel.arg=="05" and g.panel._choices.all(func(b):return b.get_meta("intent","")!="market/buyers"),"05 does not show the customers' board")
	for use_key in [true,false]:
		hit("market/freight")
		check(g.panel.arg=="freight" and g.panel._choices.all(func(b):return b.get_meta("intent","")!="market/counter"),"ship schedule has no shortcut into customer orders")
		if use_key: key(KEY_ESCAPE)
		else: hit("back")
		check(g.panel.page=="phone" and g.panel.arg=="05","return to the call")
	s.flow.flags.lost=true
	g.show_page("bulletin")
	check(not on_screen("3,000 G"),"no price before inspecting original")
	g.panel.clear()
	s.day.raid="away"
	s.harbor.area="subway"
	s.feet=Vector2(653,615)
	g._sync(true)
	g.interact("shades")
	check(g.panel.page=="shades" and s.flow.flags.has("seen_glasses") and not s.flow.flags.has("bought_glasses"),"seeing is not buying")
	g.show_page("bulletin")
	check(on_screen("3,000 G"),"journal now has price")
	print("Handset ",checks," checks, ",errors," failed")
	g.queue_free()
	await process_frame
	# Allow the mixer to release pending WAV playback before the test process exits.
	if DisplayServer.get_name()!="headless": await create_timer(.3).timeout
	quit(int(errors>0))

func _soup_from_counter() -> void:
	var s=g.s
	g.panel.clear()
	g.panel.large_type=false
	s.feet=Vector2(569,615)
	g._sync(true)
	g.interact("counter_phone")
	check(g.panel.page=="phone" and s.shop_level()==2,"counter phone opens the Lv.2 dialler")
	for digit in ["0","1","#"]: hit("pad:"+digit)
	hit("supplier/0")
	check(g.panel.page=="supply" and g.panel.get_meta("supplier_index")==0,"named supplier")
	hit("add_cart/water")
	for page in [1,2]: hit("page/supply:"+str(page))
	hit("add_cart/meat")
	hit("page/cart")
	var before:int=s.day.cash
	hit("checkout/2")
	g.command("checkout/2")
	check(s.day.cash==before-96 and s.flow.deliveries.size()==2 and s.flow.deliveries[0].eta==4,"one charge and freight from phone")
	hit("phone_close")
	_sleep()
	s.level=1
	s.feet=Vector2(preload("res://shop/supplies.gd").DELIVERY_X,615)
	g._sync(true)
	g.interact("delivery")
	await process_frame
	hit("receive/3")
	hit("receive/4")
	var ingredients:={}
	for item in s.inv.list_at("bag"):
		if item.kind in ["water","meat"]: ingredients[item.kind]=item.id
	check(ingredients.size()==2 and s.flow.deliveries.is_empty(),"both items actually delivered")
	if ingredients.size()!=2: return
	g.panel.clear()
	# Supply the extra 10 G and stove construction parts for this production fixture.
	var f=s.facilities
	s.day.post(10,"其他","零钱")
	check(f.buy(s,"stove")=="","buy stove plan")
	var parts:=[]
	for kind in f.PLANS.stove[3]:
		for n in f.PLANS.stove[3][kind]: parts.append(s.inv.add(kind,"bag",50,"材料"))
	s.feet=Vector2(1176,615)
	check(f.place(s,"stove",parts,1164,1,1,false)=="","install stove")
	g._sync(true)
	g.interact("unit_1")
	hit("facility/fill:unit_1:soup")
	hit("facility/slot:"+ingredients.meat)
	hit("facility/slot:"+ingredients.water)
	check(s.inv.items.has_all(ingredients.values()),"selection leaves ownership alone")
	hit("facility/commit:unit_1")
	check(f.units.unit_1.batch.get("left")==1 and not s.inv.items.has(ingredients.meat) and not s.inv.items.has(ingredients.water),"consume the exact delivery")
	g.panel.clear()
	_sleep()
	s.level=1
	s.feet=Vector2(1176,615)
	g._sync(true)
	g.interact("unit_1")
	hit("facility/claim:unit_1")
	g.command("facility/claim:unit_1")
	var soup:Array=s.inv.list_at("bag").filter(func(i):return i.kind=="soup")
	check(soup.size()==2 and soup.all(func(i):return i.age==0) and f.units.unit_1.batch.is_empty(),"one fresh batch on D5")
	g.panel.clear()

func _sleep() -> void:
	g.s.day.shop="closed"
	g.s.flow.close(g.s)
	g.show_page("report")
	hit("ack")
	g.s.body.consume(200,1500)
	check(g.s.close_day()=="","cross day")
