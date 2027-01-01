extends "res://tests/till_view.gd"
const Tools=preload("res://ui/counter_tools.gd")
const Device=preload("res://shop/device.gd")
const Shelf=preload("res://ui/counter_shelf.gd")
const Props=preload("res://ui/counter_props.gd")

func _move_to(where:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=where
	e.global_position=where
	root.push_input(e,true)

func _inspect_tools()->void:
	var s=g.s
	var radio:String=s.inv.add("receiver","bag",80,"旧货行")
	check(radio!="","收音机进包")
	if radio=="": return
	var d:Dictionary=Device.make(s.inv.items[radio])
	d.freq=936
	check(Device.listen(d,1).sound=="radio","收听港务台")
	s.inv.items[radio].device=d
	check(Tools.receiver(s)==radio,"窗边用修好的同一台机器")
	g.show_page("counter_stock")
	var h=g.panel.counter_tools
	check(h!=null and not h._spots.has("bench"),"一楼理货台没有二楼的工具箱")
	if not h: return
	await _capture("space-01-closed")
	var at:Vector2=h._spots.drawer.get_center()
	_pointer(at,true)
	_move_to(at+Vector2(0,97))
	h.interrupt()
	_pointer(at+Vector2(0,100),false)
	check(not h._opened,"拖开一半失焦回原处")
	key(KEY_D)
	check(h._opened,"键盘拉开抽屉")
	h._process(.5)
	await _capture("space-02-drawer")
	key(KEY_1)
	check(h.mode=="cash","零钱与账款")
	key(KEY_ESCAPE)
	check(h.mode=="" and h._opened,"从现金返回抽屉")
	s.day.post(15,"商品销售","甜面包")
	click(h._spots.paper.get_center())
	check(h.mode=="paper","点开存根")
	await _capture("space-03-ledger")
	key(KEY_ESCAPE)
	click(h._spots.glass.get_center())
	check(s.bench.antique.loupe and not h._opened,"放大镜出柜")
	key(KEY_R)
	check(h.mode=="radio","打开窗边收音机")
	for i in 7: key(KEY_RIGHT)
	check(h._frequency==936 and h._broadcast().contains("明"),"调到港务台")
	await _capture("space-04-broadcast")
	key(KEY_ESCAPE)
	var at_counter:Vector2=s.feet
	key(KEY_W)
	for action in ["counter_bench","desk/rack","desk/make","hands/"+radio]:
		g.command(action)
		check(g.panel.page=="counter_stock" and g.world.goal=="" and s.feet==at_counter,"旧工位入口不能越过楼板 "+action)
	await _capture("space-04-counter")
	key(KEY_ESCAPE)
	check(not g.panel.visible,"合上理货簿仍在柜台边")
	check(preload("res://tests/shop_gesture.gd").walk(g,"handbench"),"沿楼梯到台灯下")
	key(KEY_E)
	check(g.panel.page=="desk" and s.level==2,"二楼台灯下操作工位")
	key(KEY_ESCAPE)
	check(not g.panel.visible and g.world.nearby()=="handbench","收起工位簿仍在灯下")
	check(preload("res://tests/shop_gesture.gd").walk(g,"till"),"沿原路回柜边")
	g.panel.clear()
	s.inv.remove(radio)
	check(Tools.receiver(s)=="","机器离店不能再收听")

func _select_from_shelf()->void:
	var uid:=_open_shop()
	var cash:int=g.s.day.cash
	click(g.world.closeup._pins.till)
	_frames(78)
	if not _standing("tailor"): return
	var h=g.panel.counter_tools
	click(h._spots.drawer.get_center())
	check(h._opened,"说完话能拉开抽屉")
	key(KEY_ESCAPE)
	check(not h._opened and g.panel.page=="dialog","关好抽屉不送客")
	click(Tools.SHELF.get_center())
	_frames(24)
	var grid=root.gui_get_focus_owner()
	check(grid is SaleGrid and grid._shelf.active,"从左边实物架选货")
	if not grid is SaleGrid or not grid._shelf.active: return
	var rack=grid._shelf
	rack.update(grid,.6)
	var i:int=rack._slots.find_custom(func(it):return it.id==uid)
	check(i>=0,"顾客想买的布料")
	if i<0: return
	var pt:Vector2=rack._position(i).get_center()
	_pointer(pt,true)
	_move_to(Vector2(910,597))
	grid.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_pointer(Vector2(910,597),false)
	check(g.panel.sale_ids.is_empty(),"拖货失焦不拿不卖")
	_pointer(pt,true)
	_move_to(Vector2(910,597))
	_pointer(Vector2(910,597),false)
	check(g.panel.sale_ids==[uid],"放到台上的是这块布")
	_move_to(pt)
	await _capture("space-05-shelf")
	if grid._tray.is_empty(): return
	click(grid._tray[0].get_center(),MOUSE_BUTTON_RIGHT)
	check(grid._comparing,"右键细看")
	await _capture("space-06-check")
	key(KEY_ENTER)
	check(not grid._comparing and g.s.day.cash==cash,"放回柜面不成交")
	key(KEY_S)
	check(not rack.active and g.panel.sale_ids==[uid],"货簿接手同一单")
	key(KEY_S)
	var price:int=grid._quote.price
	click(SaleGrid.KEYS.get_center())
	check(g.s.day.cash==cash+price and not g.s.inv.items.has(uid),"原件成交")
	_frames(39)
	await _capture("space-07-exchange")
	_frames(220)
	if not _standing("baker"): return
	var other=_goods()
	if not other: return
	for kind in ["apple","bread","milk"]:
		for item in other._stock:
			if item.kind==kind:
				other._click(item.id,false)
				break
	key(KEY_Q)
	await _capture("space-08-compare")
	key(KEY_RIGHT)
	check(other._compare_at==1,"比较下一件")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(g.panel.page=="dialog" and g.s.day.cash==cash+price,"退回客人时只成交一单")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g._apply_access({"instant":true,"show_keys":false,"large":true,"ink":true})
	await process_frame
	g.world.markers=false
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.acknowledged=3
	s.flow.flags={"mobile":true,"bag":true,"shelf":true,"till":true,"read_tip":true,"sale_days":2,"last_sale":3}
	s.level=1
	s.feet=Vector2(509,615)
	s.day.day=4
	s.day.hour=8
	s.day.cash=400
	s.inv.opening_kit=false
	g._sync(true)
	_frames(24)
	await _inspect_tools()
	g.panel.clear()
	await _select_from_shelf()
	await _bulk()
	g.queue_free()
	await process_frame
	print("Counter space · ",checks," checks, ",errors," failed")
	quit(int(errors>0))

func _bulk()->void:
	g.panel.clear()
	g._apply_access({"instant":true,"large":false,"ink":false,"show_keys":false})
	var s=preload("res://core/session.gd").new()
	g.s=s
	g.panel.s=s
	g.world.s=s
	s.new_game(771)
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":4,"last_sale":5,"shelf":true,"till":true}
	s.flow.acknowledged=5
	s.day.day=6
	s.day.hour=8
	s.day.cash=400
	s.level=1
	s.feet=Vector2(509,615)
	s.inv.opening_kit=false
	s.market.flags.shop_rank=3
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	s.trade.queue.clear()
	s.trade.vendor=false
	check(s.facilities._grant(s,{"bread":6},96,"蒸烤炉",{"basis":60},"谷物","shelf")=="","放六个自制面包上主柜")
	WalkIns.prepare(s)
	var guest:Dictionary=s.trade.queue.front() if s.trade.queue else {}
	check(guest.get("shift_limit")==6,"六只整单来取")
	if not guest.has("shift_limit"): return
	check(s.trade.open(s.day,s.market.orders)=="","营业")
	s.market.opened(s)
	g._sync(true)
	g.world.markers=false
	_frames(100)
	g._serve_counter()
	_frames(60)
	if not _standing(guest.id): return
	click(Tools.SHELF.get_center())
	_frames(30)
	var grid=root.gui_get_focus_owner()
	if not grid is SaleGrid or not grid._shelf.active:
		check(false,"转身选一整批")
		return
	check("6" in grid._batch_line(),"先看客人最多取几只")
	click(SaleGrid.UNITS.get_center())
	key(KEY_KP_6)
	check(grid._writing() and grid._quote.items.is_empty() and s.day.cash==400,"转身手填只核价，不代选也不收钱")
	key(KEY_KP_ENTER)
	check(grid._quote.items.size()==6 and s.day.cash==400 and s.inv.count_kind("bread")==6,"一次装袋只选六只，不收钱")
	await _capture("space-09-lot")
	key(KEY_BACKSPACE)
	check(grid._quote.items.size()==5,"从整单抽出一只")
	key(KEY_6)
	key(KEY_ENTER)
	check(grid._quote.items.size()==6 and s.day.cash==400,"改回六只后再决定收钱")
	var quote:int=grid._quote.price
	click(SaleGrid.KEYS.get_center())
	_frames(25)
	await _capture("space-10-loaves")
	check(s.day.cash==400+quote and not s.inv.count_kind("bread"),"整单按实际报价交割")
	g.command("sell_group")
	check(s.day.cash==400+quote and s.facilities.production.bakery.source!="","顾客留了伙房票，连点不重复")
	_frames(220)
	check(g.panel.page=="report","最后一位走完能正常查账")

