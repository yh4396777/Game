extends "res://tests/consumption_ui.gd"
## Appendix E. The sample, guest quote and contents of the fridge are fixtures.
## Use the shop, pack, street and order screens for the choices and settlements.
const Store=preload("res://core/save_store.gd")
const Food=preload("res://pack/consumables.gd")
const Lines=preload("res://shop/order_lines.gd")
var g
var stock:=[]
var last:=""
var tester:=""
var spare:=""
var store
var route:=""

func _walk(id:String,page:="") -> void:
	g.world.request(id)
	for frame in 1200:
		g.step(1./60.)
		if g.world.goal=="": break
	check(g.panel.page==page,route+" walk "+id+" -> "+page+" got "+g.panel.page+" "+g.notice.text)

func _button(action:String) -> Button:
	for b in g.panel._choices:
		if b.get_meta("intent","")==action and b.is_visible_in_tree(): return b
	return null

func _press(action:String) -> void:
	var b:=_button(action)
	check(b!=null and not b.disabled,route+" "+action+" in "+g.panel.page+" "+g.panel.arg)
	if b and not b.disabled: b.pressed.emit()

func _bottle(loc:String,proof:int,ml:=1000) -> String:
	var id:String=s.inv.add("water_large",loc,70,"送样")
	check(id!="","room for "+loc)
	if id!="":
		s.inv.items[id].merge({"quality":88.0,"proof":proof,"ml":ml},true)
	return id

func _totals(state) -> Array:
	var values:=[state.day.day,state.day.cash,state.day.shop,state.day.raid,state.flow.acknowledged,
		state.body.thirst,state.body.water,state.trade.current().get("id",""),state.trade.current().get("budget",0),
		state.inv.items[tester].battery.charge,state.market.orders.keys(),state.market.debt]
	for uid in stock+[last,spare]:
		var water:Dictionary=state.inv.items.get(uid,{})
		values.append([water.get("loc",""),water.get("ml",0),water.get("proof",0),
			water.get("quality",0.),water.get("order_tags",[])])
	return values

func _persist(label:String,resume:=false) -> void:
	var before:=_totals(s)
	var saved:bool=store.save(g._snapshot())
	check(saved,route+" save "+label+" "+store.warning)
	if not saved: return
	for read in 2:
		var copy:=Session.new()
		var ok:bool=copy.restore(store.load_latest())
		check(ok and _totals(copy)==before,route+" restore "+label+" "+store.warning)
	if resume:
		check(s.restore(store.load_latest()) and _totals(s)==before,"resume "+label)
		g._sync(true)

func _amount()->int:
	return Lines.stock(s.inv,s.market.orders.lab)

func _sample() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.instant=true
	g.panel.quiet_motion=false
	s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.inv.opening_kit=false
	s.day.day=23
	s.day.cash=100
	s.market.flags.shop_rank=3
	s.level=1
	s.feet=Vector2(624,615)
	s.body.water=1300
	s.body.thirst=3000
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.trade.queue=[{"id":"keeper","name":"街坊","kind":"water","story":false,"seller":false,
		"line":"家里断水了，你这儿还有能喝的吗？","more":"能喝的。","offers":[],"rate":100,
		"water_min":60,"budget":100,"preference":.625}]
	s.trade.scarce=false
	s.trade.demand=""
	stock.clear()
	for i in 4: stock.append(_bottle("shelf" if i<2 else "kitchen",3))
	last=_bottle("bag",0)
	tester=s.inv.add("tester_pro","bag",60,"送样")
	var cell:String=s.inv.add("test_cell","bag",60,"送样")
	s.inv.items[cell].charge=1
	check(Food.replace_cell(s.inv,s.inv.items[tester],s.inv.items[cell])=="","install last cell")
	g._sync(true)
	g.hud.refresh(false)
	check(g.hud._last[0]=="口渴" and g.hud._last[3]==23 and g.hud._last[4]==100 and g.hud.get_node("mobile").visible and g.hud.get_node("bag").visible,"D23 essentials and two shortcuts")
	_walk("board","market")
	check(not g.hud.get_node("bag").visible and not g.hud.get_node("mobile").visible,"desks hide both HUD shortcuts")
	_press("market/offer")
	_press("deal/accept:lab")
	check(s.day.cash==600 and s.market.orders.has("lab"),"deposit")
	_key(KEY_ESCAPE)
	_persist("D23",true)

func _visit(sell:bool) -> void:
	_key(KEY_TAB)
	panel=g.panel.pack
	await process_frame
	_menu(last,"orders")
	var row:=panel._menu.find_custom(func(entry):return entry[0]=="tag/lab")
	check(row>=0,"lab tag in menu")
	if row>=0: _tap(panel._menu_origin+Vector2(87,24+48*row))
	_key(KEY_TAB)
	_walk("board","market")
	var entry:=_button("market/counter:lab")
	check(entry and "4000 / 5000" in entry.accessibility_name and s.market.tagged(s.inv.items[last],"lab"),"reminder is not evidence")
	_key(KEY_ESCAPE)
	_walk("sign")
	preload("res://tests/shop_gesture.gd").hold(g)
	check(s.day.shop=="open" and not g.panel.visible,"拉牌开店，不弹菜单")
	_walk("till","dialog")
	g.panel._responses_view()
	g.command("goods")
	var grid=_grid()
	if not grid: return
	grid._select([last])
	check(grid._grids.keys().front()=="bag" and not grid._eligible(last) and g.panel.sale_ids.is_empty(),"unknown water shown but ineligible")
	_key(KEY_TAB)
	panel=g.panel.pack
	await process_frame
	_menu(last,"test")
	check(is_instance_valid(panel._consumption),"professional meter prompt")
	if not is_instance_valid(panel._consumption): return
	panel._consumption._ok.pressed.emit()
	_key(KEY_TAB)
	grid=_grid()
	if not grid: return
	grid._select([last])
	check(s.trade.current().id=="keeper" and s.trade.current().budget==100 and grid._quote.price==100,"certified quote")
	check("88.0" in Food.proof(s.inv.items[last]) and s.inv.items[tester].battery.charge==0 and _amount()==5000,"last charge")
	_persist("D23 quote")
	_key(KEY_TAB)
	panel=g.panel.pack
	await process_frame
	_menu(last,"drink")
	panel._consumption._set_amount(200)
	panel._consumption._ok.pressed.emit()
	_key(KEY_TAB)
	grid=_grid()
	if not grid: return
	check(g.panel.sale_ids.is_empty() and "余量" in grid._stale and _amount()==4800,"200 mL invalidates quote")
	check(not s.body.thirsty() and s.body.thirst==2250 and s.inv.items[last].ml==800 and s.inv.items[last].proof==3,"hydration and evidence")
	grid._select([last])
	check(grid._quote.price==80 and s.inv.items[tester].battery.charge==0,"reprice once")
	_persist("D23 reprice")
	if sell:
		grid._submit()
	else:
		_key(KEY_ESCAPE)
		_key(KEY_SPACE)
	check(s.day.cash==(680 if sell else 600) and s.inv.items.has(last)!=sell and _amount()==(4000 if sell else 4800),"customer choice")
	check(g._closing and s.enter("street")!="","wait for last customer")
	for i in 300:
		g.step(1./60.)
		if not g._closing: break
	check(g.panel.page=="report" and s.enter("street")!="","report gate")
	_press("ack")
	check(s.flow.can_leave(s)=="" and s.day.raid=="fresh","one trip available")
	check(g.hud._last[0]=="" and g.hud._last[4]==s.day.cash,"HUD clears thirst and reflects the transaction")
	_persist("D23 report",true)

func _grid():
	var matches:Array=g.panel.get_children().filter(func(n):return n is Sale)
	check(matches.size()==1,route+" retail grid in "+g.panel.page+" "+g.notice.text)
	return matches.front() if matches else null

func _trip(sell:bool,certified:bool) -> void:
	_walk("door","night")
	_press("depart/trail")
	if not s.away(): return
	_walk("trail_laundry")
	_walk("path_site")
	spare=_bottle("fridge",3 if certified else 0,1000 if sell else 200)
	_walk("fridge","pack")
	if not g.panel.pack: return
	panel=g.panel.pack
	await process_frame
	check(s.inv.field.concealed(spare),"刚打开冰箱还没认出送样瓶")
	for n in 300:
		if g.panel.pack!=panel or not s.inv.field.concealed(spare): break
		panel._process(.1)
		g.step(.1)
	check(g.panel.pack==panel and not s.inv.field.concealed(spare) and s.inv.items[spare].loc=="fridge","翻到原瓶，仍待取出")
	if g.panel.pack!=panel: return
	_menu(spare,"move")
	_key(KEY_ESCAPE)
	_walk("to_street")
	_walk("trail_shop")
	_walk("exit")
	check(not s.away() and s.inv.items[spare].loc=="bag" and s.flow.can_leave(s)!="","brought sample home, no second trip")
	if not certified and not sell:
		_key(KEY_TAB)
		panel=g.panel.pack
		await process_frame
		_menu(spare,"pour")
		panel._center_on(last)
		_tap(panel._pointer)
		panel._consumption._ok.pressed.emit()
		_key(KEY_TAB)
		check(s.inv.items[last].ml==1000 and s.inv.items[last].proof==0,"unmeasured top-up loses evidence")
	check(_amount()==(5000 if certified else 4000),"only certified stock counts")
	_persist("D23 return",true)
	_walk("bed","sleep")
	_press("settle/safe")
	for frame in 240:
		if not g.overnight.visible: break
		g.step(1./60.)
	check(s.day.day==24 and s.day.raid=="fresh" and s.body.thirst==2250 and s.body.thirsty() and s.market.orders.has("lab"),"morning")
	_persist("D24 morning",true)

func _pickup(sell:bool,certified:bool) -> void:
	_walk("sign")
	preload("res://tests/shop_gesture.gd").hold(g)
	check(s.day.shop=="open" and not g.panel.visible,"拉牌开店，不弹菜单")
	for i in 12:
		_walk("till","dialog")
		g.panel._responses_view()
		if s.trade.current().get("pickup")=="lab": break
		if s.trade.current().get("important",false): g.command("conclude")
		else:
			g.command("back")
			_walk("sign","shutter")
			_press("shut")
	check(s.trade.current().get("pickup")=="lab","actual pickup on D24")
	g.command("collect_order")
	for id in stock: _press("order_item/"+id)
	if not sell and certified: _press("order_item/"+last)
	var sample:=last if not sell and not certified else spare
	if not _button("order_item/"+sample): _press("market/pickup:lab:0:1")
	var option:=_button("order_item/"+sample)
	check(option and option.disabled!=certified,"evidence check at pickup")
	if certified: _press("order_item/"+spare)
	var confirm:=_button("order_submit/lab")
	check(confirm and confirm.disabled!=certified,"exact volume required")
	var before:int=s.day.cash
	var action:="order_submit/lab" if certified else "order_decline/lab"
	_press(action)
	g.command(action)
	check(s.day.cash==before+(2300 if certified else -500) and not s.market.orders.has("lab") and s.market.debt==0,"one balance or refund")
	for id in stock+[spare]:
		check(s.inv.items.has(id)!=certified,"custody "+id)
	check(s.inv.items.has(last)==(not sell and not certified),"original bottle custody")
	_persist("D24 pickup",true)
	print(route," D23 600 -> ",before," G, D24 ",s.day.cash," G, battery ",s.inv.items[tester].battery.charge)

func _run() -> void:
	panel.free()
	var saved:=KeyMap.dump()
	KeyMap.restore({})
	for variant in 4:
		var sell:=variant%2==0
		var certified:=variant<2
		route=("sell" if sell else "keep")+(" verified" if certified else " unknown")
		store=Store.new("bottle-"+str(Time.get_ticks_usec()))
		spare=""
		_sample()
		if not failed: await _visit(sell)
		if not failed: await _trip(sell,certified)
		if not failed: _pickup(sell,certified)
		g.queue_free()
		await process_frame
		await create_timer(.2).timeout
		if failed: break
	KeyMap.restore(saved)
	check(checks>=382,"all four routes reached the pickup and both reloads")
	print("Last bottle 019 ",checks," checks, ",failed," failed")
	quit(1 if failed else 0)
