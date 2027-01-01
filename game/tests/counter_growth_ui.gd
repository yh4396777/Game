extends "res://tests/street_prices.gd"
## 同一批夜探实物从主柜、柜台到打烊单。点选和撤销都走真实输入。
const SaleGrid=preload("res://ui/sale_grid.gd")
const Style=preload("res://ui/theme.gd")

func _menu_key(pack,uid:String,action:String)->void:
	pack._center_on(uid)
	key(KEY_MENU)
	var row:=_row(pack,action)
	check(row>=0,"键盘可找到 "+action)
	if row<0:
		key(KEY_ESCAPE)
		return
	for i in row: key(KEY_DOWN)
	key(KEY_ENTER)

func _placard(s,uid:String,old:String)->void:
	g.show_page("pack","shelf")
	await process_frame
	var pack=g.panel.pack
	_press(pack,old)
	check(not pack._menu.is_empty() and _row(pack,"feature")==-1,"同类旧库存不能挂新货牌")
	key(KEY_ESCAPE)
	_press(pack,uid)
	var row:=_row(pack,"feature")
	check(row>=0 and _row(pack,"select")>=0 and _row(pack,"sale")>=0,"夜探优质现货的三种牌")
	await shot("retail-menu")
	key(KEY_ESCAPE)
	check(not s.flow.flags.has("placard"),"取消不挂牌")
	_press(pack,uid)
	if row>=0: click(pack.get_global_transform()*(pack._menu_origin+Vector2(71,24+48*row)))
	check(Prices.active(s,s.day.day).get("uid")==uid,"鼠标挂牌绑定昨夜实物")
	await shot("retail-sign")
	_menu_key(pack,uid,"plain")
	check(not s.flow.flags.has("placard"),"键盘摘牌")
	_menu_key(pack,uid,"feature")
	check(Prices.active(s,s.day.day).get("mode")=="feature","键盘重新挂新货牌")
	key(KEY_ESCAPE)
	check(not g.panel.visible,"返回店铺")

func _serve(s,uid:String)->void:
	s.trade.queue.clear()
	s.trade.vendor=false
	WalkIns._advertise(s)
	check(s.trade.queue.size()==1 and s.trade.queue[0].id=="tailor","招来裁缝")
	if s.trade.queue.is_empty(): return
	var guest:Dictionary=s.trade.queue[0]
	WalkIns._repeat(s,guest)
	check(guest.get("lot")==3 and Prices.lot_pay(guest)==28,"第三次买布，三件多付 28 G")
	check(s.trade.open(s.day,s.market.orders)=="","开门")
	s.market.opened(s)
	# 让打烊单同时有订单、进货、询价未成交与夜探实物四种信息。
	s.day.post(160,"尾款","街坊")
	s.day.post(-35,"进货","旧街")
	Prices.observe(s,WalkIns._buyer(s,"porter","gloves"))
	var cash:int=s.day.cash
	g._sync(true)
	g._serve_counter()
	for i in 10:
		if g.panel._responses: break
		key(KEY_ENTER)
	check(g.panel._responses and "28 G" in g.panel._spoken,"来意说明整批加价")
	await shot("retail-dialog")
	key(KEY_1)
	check(g.panel.page=="retail","回答后选货")
	if g.panel.page!="retail": return
	var grid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	check(root.gui_get_focus_owner()==grid,"选货页有键盘焦点")
	key(KEY_RIGHT)
	key(KEY_SPACE)
	check(g.panel.sale_ids==[uid] and not grid._quote.has("lot_pay"),"键盘首选原价")
	key(KEY_ESCAPE)
	check(g.panel.page=="dialog" and g.panel.sale_ids.is_empty() and s.inv.items.has(uid) and s.day.cash==cash,"取消不扣货，不入账")
	key(KEY_1)
	check(g.panel.page=="retail","再进选货页")
	if g.panel.page!="retail": return
	grid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	var points:Array[Vector2]=[]
	for id in s.flow.counter_book.arrivals:
		var item:Dictionary=s.inv.items[id]
		points.append(grid._clip.position+grid._grid_point(item)+Vector2.ONE*grid._grids.shelf.step*.5-Vector2(0,grid._scroll))
	await shot("retail-stock")
	click(points[0])
	click(points[1])
	check(g.panel.sale_ids.size()==2 and not grid._quote.has("lot_pay"),"凑齐前不加价")
	await shot("retail-progress")
	click(points[2])
	var total:int=grid._quote.price
	check(grid._quote.get("lot_pay")==28 and total==3*s.trade.offer_amount(s.inv,uid)+28,"凑齐三件只加一次价")
	await shot("retail-bonus")
	click(points[2],MOUSE_BUTTON_RIGHT)
	check(g.panel.sale_ids.size()==2 and not grid._quote.has("lot_pay"),"撤回一件取消加价")
	click(points[2])
	var baseline:int=3*int(s.trade.price_for(s.inv,uid,guest,false))
	check(s.flow.counter_book.extra(s.day.day)=="","撤回预览不记加价")
	click(SaleGrid.CONFIRM.get_center())
	check(s.day.cash==cash+total and not s.inv.items.has(uid),"按报价真实收款和交货")
	check(g.panel.page=="report" and on_screen("昨夜带回") and on_screen("3 件"),"最后一笔销售自动进入当日夜货报告")
	if g.panel.page!="report": return
	check(s.flow.counter_book.sold_ids.size()==3 and s.flow.counter_book.familiar("tailor","cloth")==3,"实物逐件记，复购按天记")
	check(Rect2(0,0,1600,900).encloses(g.panel.card.get_global_rect()),"大字打烊单不越屏")
	check(on_screen("街坊凑单 28 G") and on_screen("主柜陈列 %d G"%(total-28-baseline)),"打烊时两笔加价与实收一致")
	await shot("retail-report")
	hit("ack")
	check(s.flow.report.is_empty() and s.day.cash==cash+total,"收起报告不重复入账")

func _visit_shift(mode:String)->void:
	g.command("new")
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":4,"last_sale":5,"shelf":true,"till":true}
	s.flow.acknowledged=5
	s.day.day=6
	s.day.hour=8
	s.day.cash=400
	s.level=1
	s.feet=Vector2(624,615)
	s.inv.opening_kit=false
	s.market.flags.shop_rank=3
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	s.trade.queue.clear()
	s.trade.vendor=false
	check(s.facilities._grant(s,{"kit":9},85,"分拣台",{"basis":63},"螺丝、铜线、布料","shelf")=="","满主柜九包修理包")
	WalkIns.prepare(s)
	check(s.trade.queue.size()==1 and s.trade.queue.front().get("shift_limit")==9,"一位街坊代买")
	if s.trade.queue.size()!=1: return
	check(s.trade.open(s.day,s.market.orders)=="","成批收货开门")
	s.market.opened(s)
	g._sync(true)
	g._serve_counter()
	for i in 10:
		if g.panel._responses: break
		key(KEY_ENTER)
	check(g.panel._responses and "12 G" in g.panel._spoken,"代买说清货和钱")
	if mode=="large": await shot("shift-dialog")
	key(KEY_1)
	check(g.panel.page=="retail","代买开始选货")

func _shift(mode:String)->void:
	await _visit_shift(mode)
	if g.panel.page!="retail": return
	var s=g.s
	var cash:int=s.day.cash
	var grid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	check(root.gui_get_focus_owner()==grid and grid._next_lot==2,"整批从空选开始，有键盘焦点")
	click(grid._filter_rect.get_center())
	check(not grid._filter,"能查看未参与代买的货")
	click(grid._all_rect.get_center())
	check(not grid._grids.has("shelf"),"折起主柜")
	var displayed:=0
	for bay in s.facilities.sections(s.inv): displayed+=bay.kinds.count("kit")
	check(displayed==9,"九包修理包逐件摆上主柜")
	key(KEY_END)
	check(grid._writing() and g.panel.sale_ids.is_empty(),"末尾键只开始写件数")
	key(KEY_2)
	key(KEY_ENTER)
	check(grid._grids.has("shelf") and grid._quote.get("lot_pay")==12 and grid._next_lot==4,"键盘写两件后看得到选货")
	key(KEY_ESCAPE)
	check(g.panel.page=="dialog" and g.panel.sale_ids.is_empty() and s.inv.count_kind("kit")==9 and s.day.cash==cash,"按返回撤回，钱货都还在")
	key(KEY_1)
	grid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	if mode=="normal": await shot("shift-empty")
	key(KEY_RIGHT)
	key(KEY_SPACE)
	check(g.panel.sale_ids.size()==1 and not grid._quote.has("lot_pay"),"保留单件选择")
	var first:String=g.panel.sale_ids.front()
	for pair in [[KEY_2,12],[KEY_KP_4,28],[KEY_6,48]]:
		click(SaleGrid.UNITS.get_center())
		key(pair[0])
		check(grid._writing() and first in g.panel.sale_ids and s.day.cash==cash,"编辑中不移走手挑的包")
		key(KEY_KP_ENTER)
		check(grid._quote.get("lot_pay")==pair[1],"按写下的件数计加价 "+str(pair[1]))
	check(grid._next_lot==9 and "32 G" in grid._batch_line(),"六件到九件只显示差额")
	await shot("shift-"+mode)
	key(KEY_KP_9)
	key(KEY_ENTER)
	check(grid._quote.get("lot_pay")==80 and grid._next_lot==0,"满仓九包只取最高加价")
	var at:Vector2=grid._clip.position+grid._grid_point(s.inv.items[first])+Vector2.ONE*grid._grids.shelf.step*.5
	_pointer(at,true)
	grid.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_pointer(at,false)
	check(grid._quote.items.size()==9 and s.day.cash==cash,"中断拖拽不改选，不入账")
	click(at,MOUSE_BUTTON_RIGHT)
	check(grid._quote.items.size()==8 and grid._quote.get("lot_pay")==48,"右键留下一包，按八件实收")
	var total:int=grid._quote.price
	if mode=="large":
		s.inv.items[g.panel.sale_ids.front()].marked=true
		key(KEY_ENTER)
		check(g.panel.page=="retail" and s.day.cash==cash and g.panel.sale_ids.size()==7,"报价过期要先重新挑")
		await shot("shift-stale")
		total=grid._quote.price
	if mode=="ink": click(SaleGrid.CONFIRM.get_center())
	else: key(KEY_ENTER)
	check(g.panel.page=="report" and s.day.cash==cash+total and s.inv.items.has(first),"按所选成交，背包可留一件")
	check(s.flow.report.rows["商品销售"]==total and on_screen("街坊凑单 48 G"),"打烊单只收一次")
	for i in 10: g.step(1./60.)
	displayed=0
	for bay in s.facilities.sections(s.inv): displayed+=bay.kinds.count("kit")
	check(displayed==s.inv.count_kind("kit"),"柜上只剩下没有卖的货")
	if mode=="normal": await shot("shift-report")
	hit("ack")
	check(s.day.cash==cash+total,"确认报告不重复入账")
	g.panel.clear()

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.quiet_motion=true
	await process_frame
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":2,"last_sale":3,"shelf":true,"till":true}
	s.flow.acknowledged=3
	s.day.day=4
	s.day.hour=8
	s.day.cash=400
	s.level=1
	s.feet=Vector2(624,615)
	s.inv.opening_kit=false
	s.market.flags.shop_rank=3
	s.market.morning(s)
	var candidates:Array=Prices.ERRANDS.keys().filter(func(who):return "cloth" in Prices.ERRANDS[who])
	s.draw_seed=candidates.size()+candidates.find("tailor")-s.day.day
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	var guest:=WalkIns._buyer(s,"tailor","cloth")
	s.flow.counter_book.customers={"tailor":{"cloth":{"date":3,"days":1}}}
	s.trade.level=2
	WalkIns._repeat(s,guest)
	check(guest.get("lot")==2 and Prices.lot_pay(guest)==12,"初次复购时两件多付 12 G")
	s.trade.level=3
	s.flow.counter_book.customers.tailor.cloth.days=2
	s.flow.counter_book.night=s.day.day-1
	var uid:=""
	for i in 3:
		var id:String=s.inv.add("cloth","shelf",64,"晾衣巷公寓")
		if i==0: uid=id
		s.flow.counter_book.arrivals[id]="cloth"
	var old:String=s.inv.add("cloth","shelf",45,"旧街")
	for i in 48:
		if not s.inv.add(["cup","apple","soap","screw","bread"][i%5],"shelf",50+i%7,"旧街"): break
	g.panel.large_type=true
	Style.large=true
	g._sync(true)
	await process_frame
	g.show_page("shop_rank")
	await process_frame
	check(on_screen("主柜散客") and on_screen("还差"),"扩店前能读出新增收入和还差多少")
	for label in g.panel.find_children("*","Label",true,false):
		if "主柜散客" in label.text: check(label.get_line_count()==1,"主柜加价在大字号下一行完整显示")
	await shot("retail-upgrade")
	g.panel.clear()
	for id in s.flow.counter_book.arrivals: check(s.inv.move(id,"bag")=="","取下昨晚的货")
	preload("res://tests/shop_gesture.gd").by_sign(g)
	await process_frame
	check(("还在包里" in g.grip.accessibility_name) and ("布料" in g.grip.accessibility_name),"在背包里也能得知陈列用途")
	await shot("retail-bag")
	g.grip.cancel(g)
	for id in s.flow.counter_book.arrivals: check(s.inv.move(id,"shelf")=="","把新货再摆上柜")
	preload("res://tests/shop_gesture.gd").by_sign(g)
	await process_frame
	check(("昨夜新货" in g.grip.accessibility_name) and ("布料" in g.grip.accessibility_name) and not "右键" in g.grip.accessibility_name and not "散客" in g.grip.accessibility_name,"开张前只说昨夜实货")
	await shot("retail-gate")
	g.grip.cancel(g)
	check(s.day.shop=="fresh" and not s.flow.flags.has("placard"),"转身去挂价牌不算开门")
	await _placard(s,uid,old)
	preload("res://tests/shop_gesture.gd").by_sign(g)
	await process_frame
	check(("新货原价" in g.grip.accessibility_name) and not ("右键" in g.grip.accessibility_name),"再次查看门牌只显示实际价牌")
	await shot("retail-posted")
	g.grip.cancel(g)
	await _serve(s,uid)
	for mode in ["normal","large","ink"]: await _shift(mode)
	g.queue_free()
	await process_frame
	print("Counter growth UI · ",checks," checks, ",errors," failed")
	quit(int(errors>0))
