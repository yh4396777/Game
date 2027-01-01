extends "res://tests/phone_016.gd"
## Real handset, board and contract controls with reproducible morning fixtures.
const Stock=preload("res://shop/supplies.gd")
const Food=preload("res://pack/consumables.gd")
const Plan=preload("res://shop/order_planning.gd")
var suffix:=""

func _morning(date:int) -> void:
	g.panel.clear()
	var s=g.s
	s.draw_seed=23
	s.flow.stage="trading"
	s.flow.rank=3 if date>=23 else (2 if date>=8 else 1)
	if date==15: s.inv.add("distilled","bag",50,"蒸馏样品")
	s.inv.opening_kit=false
	s.level=1
	s.feet=Vector2(624,615)
	s.day.day=date
	s.day.cash=225
	s.market.flags.shop_rank=s.flow.rank
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	g._sync(true)
	g.focus_lost=false
	g.paused=false
	g.notice.hide()

func _available(cmd:String) -> bool:
	return g.panel._choices.any(func(b):return b.get_meta("intent","")==cmd and b.is_visible_in_tree() and not b.disabled)

func _one_back(caption:String) -> void:
	var card:Control=g.panel.card
	var exits:=card.find_children("*","Button",true,false).filter(func(b):return b.get_meta("intent","")=="back")
	check(exits.size()==1 and exits[0].text==caption,"只保留一个返回入口 "+caption)

func _spoken(cmd:String)->String:
	for b in g.panel._choices:
		if b.get_meta("intent","")==cmd: return b.accessibility_description
	return ""

func _labels() -> String:
	var copy:=PackedStringArray()
	for label in g.panel.find_children("*","Label",true,false):
		if label.is_visible_in_tree(): copy.append(label.text)
	return "\n".join(copy)

func _board() -> void:
	g.panel.clear()
	g.world.request("board")
	for frame in 1200:
		g.step(1./60.)
		if g.world.goal=="": break
	check(g.panel.page=="market" and g.panel.arg=="counter","approach physical board")

func _weather() -> void:
	_morning(3)
	var s=g.s
	check(s.weather_name()=="暴雨","D3 storm fixture")
	key(KEY_J)
	check(g.panel.page=="bulletin" and on_screen("暴雨") and not on_screen("接雨") and not on_screen("集雨"),"D3 no roof or collector")
	await shot("d3news"+suffix)
	var u:Dictionary=s.facilities._gutter()
	s.facilities.units.intake=u
	s.facilities.expansions.roof=true
	g.show_page("bulletin")
	check(on_screen("接雨"),"installed collector")
	u.batch={"ml":2000}
	g.show_page("bulletin")
	check(not on_screen("接雨"),"full gutter")
	u.batch.clear()
	u.level=-1
	g.show_page("bulletin")
	check(not on_screen("接雨"),"stored collector")
	u.eta=4
	g.show_page("bulletin")
	check(not on_screen("接雨"),"in transit")
	s.facilities.units.clear()
	s.facilities.expansions.clear()

func _first_offer() -> void:
	_morning(8)
	var s=g.s
	_board()
	check(on_screen("码头的委托") and on_screen("2 天后到店取货") and on_screen("还差 1 瓶") and _available("market/offer"),"D8 visible first goal and controls")
	check(not _available("deal/accept:dock-2") and root.gui_get_focus_owner().get_meta("intent","")=="market/offer","订单板只进委托详情，不能跳过条款直接签单")
	_one_back("×")
	await shot("d8board"+suffix)
	hit("market/offer")
	check(_available("deal/accept:dock-2") and on_screen("失约退还定金"),"full terms only at next step")
	check(root.gui_get_focus_owner().get_meta("intent","")=="back","查看条款后再按回车不会误收定金")
	_one_back("再想想")
	await shot("d8terms"+suffix)
	s.flow.rank=2
	s.flow.flags.purchases={"day":8,"beer":Stock.DAILY}
	g.show_page("market","offer")
	check(on_screen("啤酒今日订购限额已用完") and _available("deal/accept:dock-2"),"daily quota is an advisory")
	s.flow.flags.erase("purchases")
	for i in Stock.LIMIT: s.flow.deliveries.append({"uid":i+1,"kind":"meal","eta":9,"cost":10})
	g.show_page("market","offer")
	check(on_screen("配送箱还要腾出") and on_screen("个空位") and _available("deal/accept:dock-2"),"full delivery bin never blocks contracting")
	s.flow.deliveries.clear()
	key(KEY_ESCAPE)
	check(s.market.orders.is_empty() and s.day.cash==225,"view without signing")
	s.market.flags["signed:dock-2"]=true
	s.market.introduce(s,"clerk","旧街")
	g.show_page("market","counter")
	check(not _available("market/partner:clerk"),"partner unavailable until tomorrow")
	s.market.partners.clerk.next=8
	g.show_page("market","counter")
	check(_available("market/partner:clerk") and on_screen("雨巷邮局的批购单"),"alternative preview")
	hit("market/partner:clerk")
	check(on_screen("现收定金") and _available("deal/accept:supply-clerk-8"),"partner goes to terms")
	s.market.partners.clear()
	s.trade.queue=[{"id":"first"}]
	s.market.flags.erase("signed:dock-2")
	g.show_page("market","counter")
	check(not _available("market/offer"),"do not reveal future contracts during first customer")

func _strike() -> void:
	for date in [13,14,15]:
		_morning(date)
		key(KEY_J)
		if date<15:
			check(on_screen("港务处通知，%d 天后起停运"%(16-date)) and not on_screen("咖啡") and not on_screen("诊所"),"停运通知不提前透露咖啡单和诊所单 "+_labels())
		else:
			check(on_screen("港务处通知，明天起停运") and on_screen("早班求购咖啡 3 袋，2 天后取") and not on_screen("已约好") and not on_screen("诊所"),"公开求购有期望取货时间，尚未约好")
			check(not on_screen("食堂还差") and not on_screen("断桥延误"),"停运公告不提前泄露食堂断供")
		if date==13: await shot("d13news"+suffix)
	await shot("d15news"+suffix)
	_board()
	hit("market/offer")
	check(on_screen("还差 3 袋") and not on_screen("合格 0 袋") and on_screen("预计3 天后到，赶不上取货") and _available("deal/accept:coffee"),"D15 expected closure delays tomorrow's shipment")
	check(on_screen("废线夜市") and on_screen("300 G") and on_screen("余 60 G"),"能看到夜市的来由、三袋货款和扣除补货后的差额")
	var quote:Dictionary=g.s.market.offer(g.s)
	g.s.records.counter.coffee_bought=2
	check("还缺 2 袋" in "".join(Plan.estimate(g.s,quote).notes),"已拿过的寄卖货不能再买")
	g.s.records.counter.coffee_bought=0
	await shot("d15offer"+suffix)
	g.s.flow.rank=2
	g.show_page("suppliers")
	hit("supplier/0")
	hit("page/supply:1")
	hit("add_cart/coffee")
	hit("cart_qty/coffee")
	key(KEY_3)
	key(KEY_ENTER)
	check(g.panel.get_meta("cart",[]).count("coffee")==3,"写下三袋咖啡才核交期")
	hit("page/cart")
	check(on_screen("停运延误，预计3 天后到"),"D15 cart shares the contract warning")
	await shot("d15cart"+suffix)
	g.panel.set_meta("cart",[])
	_morning(16)
	var s=g.s
	var log_size:int=s.day.log.size()
	key(KEY_J)
	var copy:=_labels()
	check(copy.count("港货新单预计2 天后到")==1 and copy.count("食堂")==1 and not "港口供货延迟" in copy and not "断桥延误" in copy,"D16 one message with eta: "+copy)
	check(not on_screen("诊所") and not on_screen("密封容器"),"尚未收到诊所订单，不预报用量")
	check(s.day.log.size()==log_size and Stock.arrival(s,["coffee"])==18,"J is read-only and states actual port date")
	await shot("d16news"+suffix)
	var uid:String=s.inv.add("coffee","shelf",50,"店内")
	check(uid!="","coffee fixture")
	_board()
	hit("market/offer")
	check(on_screen("合格 1 袋　还差 2 袋") and on_screen("明天到店取货") and on_screen("预计2 天后到，赶不上取货") and on_screen("失约退还定金"),"D16 coffee real shortage, deadline, delayed arrival and refund")
	check(_available("deal/accept:coffee"),"can choose to take risk")
	check(on_screen("补 2 袋共 200 G"),"夜市只算实际缺少的两袋")
	s.day.raid="closed"
	check("夜市下次开摊已过交期" in "".join(Plan.estimate(s,s.market.offer(s)).notes),"没有剩余夜探机会时停止推荐夜市")
	s.day.raid="fresh"
	await shot("d16offer"+suffix)
	for i in 2: check(s.inv.add("coffee","shelf",50,"店内")!="","coffee top-up")
	g.show_page("market","offer")
	check(on_screen("已备齐") and on_screen("3 袋") and not on_screen("还差") and not on_screen("赶不上"),"stocked contract needs no delayed order")
	_morning(17)
	key(KEY_J)
	check(on_screen("港货新单预计明天到") and not on_screen("港口供货延迟") and not on_screen("诊所"),"D17 continued strike, no duplicated first-day notice")
	_morning(18)
	key(KEY_J)
	check(not on_screen("新单预计") and not on_screen("港口停工"),"no stale reminders when contracts are open")

func _clinic() -> void:
	_board()
	hit("market/offer")
	check(on_screen("整瓶蒸馏水 水质≥90") and on_screen("逐瓶验水") and on_screen("还差 8 瓶") and not on_screen("验质合格 0") and on_screen("空密封容器"),"clinic evidence and intact packaging")
	check(on_screen("交货收款") and _labels().count("2400 G")==1 and not on_screen("定金"),"one amount due on delivery")
	check(on_screen("1 瓶待验") and on_screen("蒸馏水") and not on_screen("工业净水设备") and on_screen("230 G") and on_screen("还差 5 G"),"一瓶样品不能代替生产线，容器缺钱单列，不预告未见设备")
	await shot("clinic"+suffix)
	var s=g.s
	var machine:={"name":"蒸馏设备","plan":"distiller","tier":1,"level":1,"x":823,"dir":1,"mirror":false,"batch":{}}
	s.facilities.units.still=machine
	g.show_page("market","offer")
	check(on_screen("试做蒸馏水") and not on_screen("能源券") and not on_screen("最多出") and _available("deal/accept:clinic"),"未试做的机型不预报总产量和原料")
	s.facilities.production.train("still",machine,"distill")
	g.show_page("market","offer")
	check(on_screen("未投料") and on_screen("原水 ×2") and on_screen("能源券") and not on_screen("首批") and on_screen("还差 5 G"),"已学配方只报手头的材料缺口，容器报价保留")
	await shot("clinic-capacity"+suffix)
	machine.tier=2
	g.show_page("market","offer")
	check(on_screen("原水 ×4") and not on_screen("最多出"),"二级上机要四瓶，不推演交货前的第二炉")
	machine.batch={"began":17,"last":18,"left":0,"finished":18,"line":"distill","lots":1,"paused":false,"basis":0}
	var before:Dictionary=machine.duplicate(true)
	g.show_page("market","offer")
	check(on_screen("托盘上 4 瓶") and on_screen("1 瓶待验") and on_screen("还差 8 瓶") and not on_screen("可领") and machine==before,"托盘上的四瓶与待验样品不冲抵验收缺口")
	await shot("clinic-tray"+suffix)
	machine.batch.clear()
	machine.tier=3
	s.day.day=19
	g.show_page("market","offer")
	check(not on_screen("加速") and on_screen("未投料") and on_screen("明天到店取货"),"三级空机不能直接承诺加急")
	var energy:int=s.power.energy
	s.power.energy=s.facilities.Catalog.BOOST_COST
	machine.batch={"began":19,"last":19,"left":1,"line":"distill","lots":1,"paused":false,"basis":0}
	g.show_page("market","offer")
	check(on_screen("已投料 4 瓶") and on_screen("加速耗储能 %d 点"%s.facilities.Catalog.BOOST_COST) and not on_screen("首批"),"只有可以加速的在制批次给出真实耗电")
	s.power.energy-=1
	g.show_page("market","offer")
	check(not on_screen("加速") and on_screen("已投料"),"少一点电也不能承诺加速")
	s.power.energy=energy
	s.day.day=18
	s.facilities.units.erase("still")
	s.facilities.production.learned.erase("still")
	g.show_page("market","offer")
	hit("deal/accept:clinic")
	for item in g.s.inv.list_at("bag"):
		if item.kind=="distilled": g.s.inv.remove(item.id)
	g.show_page("market","counter:clinic")
	check(not _available("market/tags:clinic"),"no empty tagging screen")
	g.panel.clear()
	g.world.active=true
	for n in 50: g.step(1./60.)
	var board:Rect2=g.world._objects.board
	check(not board.has_point(Vector2(g.s.feet.x,board.get_center().y)),"board clear of keeper with matching hotspot")
	if g.world.closeup.visible:
		var view=g.world.closeup
		check(view._notice_board.visible and g.world.at_pointer(g.world.stage.to_local(view._pins.board))=="board","projected board has a visible interactive surface")
	else:
		check(g.world.at_pointer(board.get_center())=="board","side view board target")
	await shot("board-wall"+suffix)
	var id:String=g.s.inv.add("sealed_container","shelf",80,"店内")
	g.show_page("market","counter:clinic")
	check(id!="" and _available("market/tags:clinic"),"a matching package enables tagging")
	g.s.market.orders.erase("clinic")

func _lab() -> void:
	_morning(23)
	var s=g.s
	for proof in [0,2,3,3,3,3]:
		var id:String=s.inv.add("water_large","shelf",70,"店内")
		check(id!="","water fixture")
		if id!="": s.inv.items[id].merge({"quality":88.0,"proof":proof,"ml":1000},true)
	_board()
	check(on_screen("验质合格 4000 mL　还差 1000 mL"),"D23 preview counts only qualifying evidence")
	hit("market/offer")
	check(on_screen("饮用水 水质≥85") and on_screen("5000 mL") and on_screen("验质合格 4000 mL　还差 1000 mL") and not on_screen("88.0") and not on_screen("赶不上"),"D23 confirmed stock and gap, no hidden quality")
	await shot("d23offer"+suffix)
	hit("deal/accept:lab")
	check(s.market.orders.has("lab") and s.day.cash==725 and on_screen("4000 / 5000 mL"),"deposit only after signing with shortage")

func _fresh_food() -> void:
	_morning(25)
	var s=g.s
	s.market.orders.clear()
	s.flow.rank=2
	_board()
	hit("market/offer")
	check(on_screen("3 天后到店取货") and on_screen("常温过夜") and on_screen("取货那天") and not on_screen("明早"),"D25 baking and freshness fit the real pickup date")
	check(on_screen("苹果（新鲜）") and on_screen("鲜奶（新鲜）") and on_screen("还差 4 个") and on_screen("还差 2 瓶"),"both ingredients have a shortage")
	await shot("d25offer"+suffix)
	var eta:=Stock.arrival(s,["apple","milk"])
	s.day.day=28
	var milk:=Stock.preview(s,{"uid":31,"kind":"milk","cost":18,"eta":eta})
	var apple:=Stock.preview(s,{"uid":32,"kind":"apple","cost":8,"eta":eta})
	check(eta==26 and Food.factor(milk)==0 and Food.factor(apple)<1,"fresh requirement rules out goods held at ambient temperature since D26")
	s.facilities.units.stove={"name":"蒸煮锅","plan":"stove","tier":1,"x":823,"level":1,"dir":1,"mirror":false,"batch":{}}
	g.show_page("market","offer")
	check(on_screen("试做") and on_screen("常温过夜") and on_screen("3 天后到店取货") and not on_screen("3 天后出锅") and _available("deal/accept:street-1"),"交期属于约定，未做过的汤没有出锅日")
	s.facilities.production.train("stove",s.facilities.units.stove,"soup")
	g.show_page("market","offer")
	check(on_screen("未投料") and on_screen("包里缺") and not on_screen("最多出"),"手头没料，不假定开工")
	await shot("stove"+suffix)
	s.facilities.units.stove.tier=3
	g.show_page("market","offer")
	check(on_screen("未投料") and not on_screen("够做") and not on_screen("可领"),"空锅升到三级不代表手边有三批原料")
	s.facilities.units.erase("stove")
	s.facilities.production.learned.erase("stove")

func _sourcing() -> void:
	_morning(8)
	var s=g.s
	s.trade.queue=[]
	s.market.orders.clear()
	s.market.flags.erase("signed:dock-2")
	g.show_page("market","counter")
	hit("market/offer")
	hit("deal/accept:dock-2")
	check(_available("order_source/dock-2"),"signed order points to actual supplier")
	check(s.market.orders["dock-2"].total>Stock.STOCK.beer+Stock.FREIGHT,"small dock orders cover freight")
	await shot("source-board"+suffix)
	var balance:int=s.day.cash
	hit("order_source/dock-2")
	check(_available("add_cart/beer") and s.day.cash==balance and not g.panel.get_meta("cart",[]),"source link only opens correct catalog page")
	await shot("source-beer"+suffix)
	hit("add_cart/beer")
	check(Plan.buy_error(g.panel,"beer",false)!="","第一件已进清单，限制重复购买")
	key(KEY_ESCAPE)
	check(g.panel.page=="market" and g.panel.arg=="counter:dock-2" and s.day.cash==balance,"return to original board without paying")
	hit("order_source/dock-2")
	check(g.panel.page=="cart" and g.panel.get_meta("cart",[])==["beer"],"no repeated purchase")
	key(KEY_ESCAPE)
	check(g.panel.page=="market" and g.panel.arg=="counter:dock-2","return from pending basket")
	s.market.orders.clear()
	g.command("order_source/dock-2")
	check(g.panel.page=="market","reject stale order source")

func _pending() -> void:
	_morning(8)
	var s=g.s
	g.panel.set_meta("cart",[])
	s.market.flags.erase("signed:dock-2")
	s.trade.queue.clear()
	var offer:Dictionary=s.market.offer(s)
	var bundled:Dictionary=Plan.estimate(s,offer,["tester"])
	check("拼入清单加 16 G" in "".join(bundled.notes) and "186 G" in "".join(bundled.notes) and "预计2 天后到" in "".join(bundled.notes),"多一件检测器，拼箱共用运费，按慢货到港")
	var o:Dictionary=offer.duplicate(true)
	o.due=9
	var delayed:Dictionary=Plan.estimate(s,o,["tester"])
	check("赶不上取货" in "".join(delayed.notes) and not delayed.links,"不能用单买的交期替合单作承诺")
	check(s.market.execute(s,"accept:"+offer.id)=="" and Stock.checkout(s,["beer"],s.flow.supply_serial)=="","签单与付运费")
	g.show_page("market","counter:"+offer.id)
	check(on_screen("啤酒在途 1 瓶") and on_screen("0 / 1 瓶") and not _available("order_source/"+offer.id),"已付款不能当场交付，也无需重复购买")
	check(on_screen("2 天后取货") and on_screen("预计明天到"),"码头取货与在途配送分别按实际日期倒数")
	await shot("transit-order"+suffix)
	s.day.day=9
	g.show_page("market","counter:"+offer.id)
	check(on_screen("明天取货") and on_screen("已到 1 瓶") and not on_screen("预计明天到"),"次日改为明天来取，已到的配送改为领货")
	hit("order_source/"+offer.id)
	check(g.panel.page=="supply_log" and s.flow.deliveries.size()==1,"跳转到货单，不会凭空入库")
	key(KEY_ESCAPE)
	check(g.panel.arg=="counter:"+offer.id,"查看完货单可回原订单")
	s.flow.deliveries.clear()
	s.market.orders.clear()

func _inn() -> void:
	_morning(8)
	var s=g.s
	s.market.partners.clear()
	s.market.introduce(s,"keeper","雨衣")
	s.market.partners.keeper.next=8
	var order:Dictionary=s.market.partner_offer(s,"keeper")
	var id:String=order.id
	var start:int=s.day.cash
	g.show_page("market","partner:keeper")
	check(order.total==83 and on_screen("旧街已检水") and on_screen("30 G") and on_screen("余 53 G") and on_screen("港口未检水") and on_screen("77 G"),"三瓶已检水现在就能补，港口未检水还要运费")
	s.flow.flags.local_purchases={"day":8,"water":3}
	var partial:=Plan.estimate(s,order)
	check("今日余 1" in "".join(partial.notes) and "仍缺 2" in "".join(partial.notes),"按旧街当天余量算缺口")
	s.flow.flags.erase("local_purchases")
	await shot("inn-contract"+suffix)
	hit("deal/accept:"+id)
	check(s.day.cash==start+order.deposit,"定金只收一次")
	check(g.panel.get_meta("order_row","")==id,"签完返回订单板，选中刚签的单")
	check(_available("order_source/"+id) and not _available("order_source/"+id+":alt"),"没有检测手段时优先已检水")
	var tester:String=s.inv.add("tester_basic","bag",50,"货栈")
	check(tester!="","便携检测器")
	g.show_page("market","counter:"+id)
	await shot("inn-source"+suffix)
	hit("order_source/"+id+":alt")
	check(g.panel.page=="supply" and _available("add_cart/water"),"第二来源直达港口水")
	key(KEY_KP_4)
	var page:=g.panel.get_child(0) as Handset
	check(page and page.writing_count() and "最多 3 件" in page._entry.issue and on_screen("限3件"),"委托缺三瓶，进货时按缺口限制，未检信息仍在")
	key(KEY_ESCAPE)
	check(g.panel.page=="supply" and not g.panel.get_meta("cart",[]),"先收起数量，未替客人订水")
	key(KEY_ESCAPE)
	check(g.panel.arg=="counter:"+id and not g.panel.get_meta("cart",[]),"返回保留原订单且未下单")
	hit("order_source/"+id)
	check(g.panel.page=="local_stock","直达旧街水")
	for n in 3: hit("local_buy/water:8:"+str(4-n))
	var cost:int=3*Stock.LOCAL.water.cost
	check(s.day.cash==start+order.deposit-cost and not _available("local_buy/water:8:1"),"已够三瓶，即使摊上还有一瓶也停止引导购买")
	await shot("inn-stocked"+suffix)
	g.command("local_buy/water:8:1")
	check(s.day.cash==start+order.deposit-cost and Stock.local_left(s,"water")==1,"旧按键不能重复扣款")
	key(KEY_ESCAPE)
	check(g.panel.arg=="counter:"+id and on_screen("3 / 3 瓶") and not _available("order_source/"+id),"补齐后返回原单，直接标记实物")
	s.day.day=order.due
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	s.trade.queue=[s.trade._pickup(order)]
	check(s.trade.open(s.day,s.market.orders)=="" and s.trade.start_service()=="","交货日开门接待旅店取货人")
	g.panel.set_meta("order_items",{})
	var available:int=s.day.cash
	s.day.cash=3
	g.show_page("market","pickup:"+id+":0:0")
	check(g.panel._choices.any(func(b):return b.get_meta("intent","")=="order_decline/"+id and "现退 3 G" in b.text and "欠退 14 G" in b.text),"失约先退现有现金，再列欠退余额")
	s.day.cash=available
	g.show_page("market","pickup:"+id+":0:0")
	for item in s.inv.owned():
		if item.kind=="water" and item.origin=="旧街摊": hit("order_item/"+item.id)
	await shot("inn-delivery"+suffix)
	hit("order_submit/"+id)
	check(not s.market.orders.has(id) and s.day.cash==start+53,"实收定金加尾款，扣进货费后多 53 G")

func _city_offer() -> void:
	_morning(8)
	var s=g.s
	s.day.shop="closed"
	s.day.hour=18
	s.flow.acknowledged=8
	s.harbor.shortcuts.office=true
	check(s.enter("office")=="","银厦采购单现场")
	var point:Array=s.harbor.City.SITES.office.event
	s.level=point[1]
	s.feet=Vector2(point[0],765-150*s.level)
	s.run.grace=5.
	g._sync(true)
	for i in 20: g.step(1./30)
	key(KEY_E)
	var city=s.harbor.city
	check("保温壶 2 只" in city.preview and "98 G" in city.preview and "3 天后到店取货" in city.preview and "声望" not in city.preview,"采购单对应实收和交期，不沿用旧声望扣罚")
	for i in 17: g.step(1./30)
	key(KEY_B)
	check(g.panel.page=="pack" and city.preview=="","开包中止报价")
	key(KEY_ESCAPE)
	for i in 5: g.step(1./30)
	key(KEY_E)
	check(city.preview!="" and not s.market.orders.has("city-office-8"),"回到采购处只重读，不误签")
	for i in 17: g.step(1./30)
	await shot("city-offer"+suffix)
	if DisplayServer.get_name()=="headless": key(KEY_E)
	else:
		check(g.world._focus_rect.has_area(),"报价单上的接单按钮可点击")
		click(g.world._focus_rect.get_center())
	var order:Dictionary=s.market.orders.get("city-office-8",{})
	check(order.get("due")==11 and order.get("total")==98 and order.get("deposit")==0 and s.day.cash==225,"签单时不收钱")
	s.finish(true)
	s.day.day=11
	var rep:int=s.day.rep
	s.market.resolve_due(s,order)
	check(not s.market.orders.has("city-office-8") and s.day.rep==rep and s.market.debt==0,"现代城区单未交货不扣旧声望、不退虚构定金")

func _machine(plan:String)->Dictionary:
	return {"name":Plan.Catalog.title(plan),"plan":plan,"tier":3,"x":1164,"level":1,"dir":1,"mirror":false,"batch":{}}

func _prepare(recipe:String,where:="bag")->Array:
	var ids:=[]
	var need:Dictionary=Plan.Catalog.LINES[recipe][0]
	for kind in need:
		for i in need[kind]:
			var uid:String=g.s.inv.add(kind,where,65,"店内")
			check(uid!="","备实料 "+kind)
			ids.append(uid)
	return ids

func _work_soup()->void:
	g.command("new")
	_morning(28)
	var s=g.s
	var f=s.facilities
	for i in 3: s.inv.upgrade_bag()
	s.trade.queue.clear()
	var stove:=_machine("stove")
	f.units.unit_1=stove
	f.production.train("unit_1",stove,"soup")
	var ids:=_prepare("fish_soup")
	var o:Dictionary=s.market.offer(s)
	check(o.id=="street-1" and o.deposit==64 and o.due==31,"热汤交期定金按来客原约")
	check(not "够做" in "".join(Plan.estimate(s,o).notes),"只做过肉汤，不能凭鱼冒算一锅")
	f.production.train("unit_1",stove,"fish_soup")
	var stock:Dictionary=s.inv.dump().duplicate(true)
	_board()
	check(on_screen("够做 2 份") and "够做 2 份" in _spoken("market/offer"),"预览只读这次包里够做的一锅")
	hit("market/offer")
	check(on_screen("未投料") and on_screen("够做 2 份") and on_screen("3 天后到店取货") and on_screen("失约退还定金 64 G"),"手边一份鱼只够一锅，交期与退定金保留")
	check(_labels().count("常温过夜")==1 and not on_screen("首批") and not on_screen("可领"),"保鲜只提醒一遍，不占未来的托盘")
	await shot("stove-supplied"+suffix)
	key(KEY_ESCAPE)
	check(not s.market.orders and s.inv.dump()==stock and s.day.cash==225 and not stove.batch,"放下委托不领定金、不投料")
	s.inv.items[ids.front()].marked=true
	check(not "够做" in "".join(Plan.estimate(s,o).notes),"留用的鱼不算空锅备料")
	s.inv.items[ids.front()].erase("marked")
	g.show_page("market","offer")
	hit("deal/accept:"+o.id)
	check(s.day.cash==289 and s.market.orders.has(o.id) and not stove.batch,"签字只收定金，汤仍未投料")
	s.feet.x=f.approach(stove)
	check(f.start(s,"unit_1","fish_soup",ids)=="","到炉旁实际投下鱼和水")
	g.show_page("market","counter:"+o.id)
	check(on_screen("已投料 2 份") and "已投料 2 份" in _spoken("market/counter:"+o.id) and on_screen("已收定金 64 G") and not on_screen("未投料"),"街坊订单只看这台机器里的鱼汤")
	await shot("stove-started"+suffix)
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("market","counter:"+o.id)
	check(on_screen("托盘上 2 份") and not on_screen("已投料") and not on_screen("已备齐"),"托盘已做好，不能替代现货")
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("market","counter:"+o.id)
	check(on_screen("不够新鲜") and not on_screen("托盘上 2 份"),"托盘过夜的汤不能再当新鲜货")
	await shot("stove-overnight"+suffix)

func _work_now()->void:
	g.command("new")
	_morning(22)
	var s=g.s
	var f=s.facilities
	for i in 3: s.inv.upgrade_bag()
	var water:={"kind":"distilled","qty":8,"min_q":90}
	var roof:=_machine("distiller")
	roof.level=4
	f.units.unit_1=roof
	f.production.train("unit_1",roof,"distill")
	for i in 4: check(s.inv.add("raw","bag",60,"店内")!="","原水")
	check(s.inv.add("energy","bag",60,"店内")!="","蒸馏材料")
	var state:Dictionary=s.inv.dump().duplicate(true)
	var today:=Plan._production(s,water,8,24)
	s.day.day=24
	s.draw_seed=57
	check(today==Plan._production(s,water,8,26) and "够做 4 瓶" in "".join(today) and not "酸雨" in "".join(today),"工期内是否会有酸雨不能改变今天空机的报价")
	check(s.inv.dump()==state and not roof.batch,"看一眼不预扣四瓶原水和一张券")
	s.day.day=23
	roof.batch={"line":"distill","lots":1,"began":22,"last":23,"left":1,"paused":false,"basis":0}
	s.power.energy=f.Catalog.BOOST_COST
	var paused:="".join(Plan._production(s,water,8,25))
	check(s.weather_name()=="酸雨" and "酸雨暂停" in paused and "已投料 4 瓶" in paused and "加速" not in paused,"看今日屋顶停机，不看昨日批次标志")
	var indoor:=_machine("purifier")
	indoor.batch=roof.batch.duplicate(true)
	f.units.unit_2=indoor
	var mixed:="".join(Plan._production(s,water,8,25))
	check(mixed.count("已投料")==1 and "已投料 8 瓶" in mixed and "其中 4 瓶酸雨暂停" in mixed,"室内设备照走，不能把两台都说成停工")
	f.units.erase("unit_2")
	roof.batch.paused=true
	s.day.day=24
	var clear:="".join(Plan._production(s,water,8,26))
	check("酸雨" not in clear and "已投料 4 瓶" in clear and "加速耗储能" in clear,"酸雨过后不延用昨天的停机状态")

func _work_spring()->void:
	g.command("new")
	_morning(28)
	var s=g.s
	var f=s.facilities
	for i in 3: s.inv.upgrade_bag()
	var job:={"kind":"kit","qty":6,"min_q":55}
	var table:=_machine("reclaim")
	table.return_spring=false
	f.units.unit_1=table
	s.feet.x=f.approach(table)
	f.production.train("unit_1",table,"kits")
	_prepare("kits")
	check("够做 2 件" in "".join(Plan._production(s,job,6,31)),"一批料只算两包")
	table.return_spring=true
	f.production.learned.erase("unit_1")
	check("试做" in "".join(Plan._production(s,job,6,31)),"改装后不沿用老配方报价")
	f.production.train("unit_1",table,"kits")
	check("够做 3 件" in "".join(Plan._production(s,job,6,31)),"改装后同一批料按实机三包算")
	s.power.energy=1
	check(f.auto_set(s,"unit_1","kits",6)=="" and not table.batch,"先挂空柜补货牌")
	var empty:="".join(Plan._production(s,job,6,31))
	check("柜里缺" in empty and "够做" not in empty,"牌上指定副柜，不借包里的备用料")
	_prepare("kits","kitchen")
	var full:="".join(Plan._production(s,job,6,31))
	check("补货柜" in full and "够做 3 件" in full and "未投料" in full and not table.batch and s.power.energy==1,"柜料备好还没开机，不把它算成已做")

func run() -> void:
	for large in [false,true]:
		g=Main.new()
		g.sandbox=true
		root.add_child(g)
		g.set_process(false)
		g.command("new")
		g.panel.quiet_motion=true
		g.panel.instant=true
		g.panel.large_type=large
		suffix="-large" if large else ""
		await process_frame
		await _city_offer()
		await _work_soup()
		_work_now()
		_work_spring()
		g.command("new")
		await _weather()
		await _first_offer()
		await _strike()
		await _clinic()
		await _lab()
		await _fresh_food()
		await _sourcing()
		await _pending()
		await _inn()
		g.queue_free()
		await process_frame
	print("Order guidance 019 ",checks," checks, ",errors," failed")
	if DisplayServer.get_name()!="headless": await create_timer(.3).timeout
	quit(int(errors>0))
