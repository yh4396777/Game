extends "res://tests/phone_016.gd"
## Real handset, board and contract controls with reproducible morning fixtures.
const Stock=preload("res://shop/supplies.gd")
const Food=preload("res://pack/consumables.gd")
var suffix:=""

func _morning(date:int) -> void:
	g.panel.clear()
	var s=g.s
	s.draw_seed=23
	s.flow.stage="trading"
	s.flow.rank=1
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
	check(on_screen("码头的委托") and on_screen("第 10 日到店取货") and on_screen("还差 1 件") and _available("market/offer"),"D8 visible first goal and controls")
	await shot("d8board"+suffix)
	hit("market/offer")
	check(_available("deal/accept:dock-2") and on_screen("失约退还定金"),"full terms only at next step")
	s.flow.rank=2
	s.flow.flags.purchases={"day":8,"beer":Stock.DAILY}
	g.show_page("market","offer")
	check(on_screen("啤酒今日订购限额已用完") and _available("deal/accept:dock-2"),"daily quota is an advisory")
	s.flow.flags.erase("purchases")
	for i in Stock.LIMIT: s.flow.deliveries.append({"uid":i+1,"kind":"meal","eta":9,"cost":10})
	g.show_page("market","offer")
	check(on_screen("配送箱余位不足") and _available("deal/accept:dock-2"),"full delivery bin never blocks contracting")
	s.flow.deliveries.clear()
	s.flow.rank=1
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
			check(on_screen("3 袋咖啡") and on_screen("第 15 日起可接单，第 17 日取") and on_screen("港口 16 日停运") and not on_screen("诊所"),"coffee forecast without early clinic disclosure")
		else:
			check(on_screen("诊所第 18 日") and on_screen("第 20 日取") and on_screen("第 16 日起港口停运") and on_screen("第 17 日取"),"announced closure and separate clinic dates")
		if date==13: await shot("d13news"+suffix)
	await shot("d15news"+suffix)
	_board()
	hit("market/offer")
	check(on_screen("合格 0 件　还差 3 件") and on_screen("第 18 日到，赶不上取货") and _available("deal/accept:coffee"),"D15 expected closure delays tomorrow's shipment")
	await shot("d15offer"+suffix)
	g.s.flow.rank=2
	g.show_page("suppliers")
	hit("supplier/0")
	hit("page/supply:1")
	for n in 3: hit("add_cart/coffee")
	hit("page/cart")
	check(on_screen("改期至第18日"),"D15 cart shares the contract warning")
	await shot("d15cart"+suffix)
	g.panel.set_meta("cart",[])
	_morning(16)
	var s=g.s
	var log_size:int=s.day.log.size()
	key(KEY_J)
	var copy:=_labels()
	check(copy.count("第 18 日到")==1 and copy.count("食堂")==1 and not "港口供货延迟" in copy and not "断桥延误" in copy,"D16 one message with eta: "+copy)
	check(on_screen("8 瓶蒸馏水和 6 只空密封容器"),"clinic quantities and packaging")
	check(s.day.log.size()==log_size and Stock.arrival(s,["coffee"])==18,"J is read-only and states actual port date")
	await shot("d16news"+suffix)
	var uid:String=s.inv.add("coffee","shelf",50,"店内")
	check(uid!="","coffee fixture")
	_board()
	hit("market/offer")
	check(on_screen("合格 1 件　还差 2 件") and on_screen("第 17 日到店取货") and on_screen("第 18 日到，赶不上取货") and on_screen("失约退还定金"),"D16 coffee real shortage, deadline, delayed arrival and refund")
	check(_available("deal/accept:coffee"),"can choose to take risk")
	await shot("d16offer"+suffix)
	for i in 2: check(s.inv.add("coffee","shelf",50,"店内")!="","coffee top-up")
	g.show_page("market","offer")
	check(on_screen("合格 3 件") and not on_screen("还差") and not on_screen("赶不上"),"stocked contract needs no delayed order")
	_morning(17)
	key(KEY_J)
	check(on_screen("第 18 日到") and not on_screen("港口供货延迟") and on_screen("诊所第 18 日"),"D17 continued strike, no duplicated first-day notice")
	_morning(18)
	key(KEY_J)
	check(not on_screen("诊所第 18 日") and not on_screen("第 16 日起港口停运"),"no stale reminders when contracts are open")

func _clinic() -> void:
	_board()
	hit("market/offer")
	check(on_screen("整瓶蒸馏水") and on_screen("已证合格") and on_screen("空密封容器"),"clinic evidence and intact packaging")
	check(on_screen("交货收款") and _labels().count("2400 G")==1 and not on_screen("定金"),"one amount due on delivery")
	await shot("clinic"+suffix)
	hit("deal/accept:clinic")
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
	check(on_screen("已证合格 4000 mL　还差 1000 mL"),"D23 preview counts only qualifying evidence")
	hit("market/offer")
	check(on_screen("水 ≥ 85") and on_screen("5000 mL") and on_screen("已证合格 4000 mL　还差 1000 mL") and not on_screen("88.0") and not on_screen("赶不上"),"D23 confirmed stock and gap, no hidden quality")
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
	check(on_screen("第 28 日到店取货") and on_screen("常温过夜") and on_screen("取货那天") and not on_screen("明早"),"D25 baking and freshness fit the real pickup date")
	check(on_screen("苹果（新鲜）") and on_screen("鲜奶（新鲜）") and on_screen("还差 4 件") and on_screen("还差 2 件"),"both ingredients have a shortage")
	await shot("d25offer"+suffix)
	var eta:=Stock.arrival(s,["apple","milk"])
	s.day.day=28
	var milk:=Stock.preview(s,{"uid":31,"kind":"milk","cost":18,"eta":eta})
	var apple:=Stock.preview(s,{"uid":32,"kind":"apple","cost":8,"eta":eta})
	check(eta==26 and Food.factor(milk)==0 and Food.factor(apple)<1,"fresh requirement rules out goods held at ambient temperature since D26")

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
		await _weather()
		await _first_offer()
		await _strike()
		await _clinic()
		await _lab()
		await _fresh_food()
		g.queue_free()
		await process_frame
	print("Order guidance 019 ",checks," checks, ",errors," failed")
	if DisplayServer.get_name()!="headless": await create_timer(.3).timeout
	quit(int(errors>0))
