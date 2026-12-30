extends "res://tests/shop_landmarks.gd"
## 一份已成交、昨晚订货、街坊来过的隔离样本。开始后不再搬人物或改柜中物。
## 同一个清晨收到来信和整箱到货，只靠键鼠和楼梯走回四件实物。
func _phone_only(label:String)->void:
	for b in g.panel._choices:
		var action:String=b.get_meta("intent","")
		if action.begins_with("desk/") or action.begins_with("go_stock/") or action in ["counter_bench","try_shutter","neighbours","neighbours/foley","coast"]:
			check(false,label+" 有现场动作 "+action)

func _leave(spot:Vector2,label:String)->void:
	press("phone_close")
	_walk(9)
	check(not g.panel.visible and g.s.feet==spot and g.world.goal=="",label+" 收起没挪步")

func _stop(reason:String)->void:
	check(false,reason)
	g.queue_free()
	quit(1)

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.world.building.opening.stop()
	g.panel.clear()
	g.notice.hide()
	var opts:=OS.get_cmdline_user_args()
	g._apply_access({"show_keys":false,"quiet_motion":false,"large":"--large" in opts,"ink":"--ink" in opts})
	g.panel.instant=true
	g.world.markers=false
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=4
	s.market.flags.shop_rank=4
	s.flow.flags={"mobile":true,"read_tip":true,"read_shop_sms":true,"bag":true,"till":true,"shelf":true,"sign":true,"port":true,"sale_days":2,"last_sale":3}
	s.day.shop="closed"
	s.day.cash=1000
	s.day.day=3
	s.day.hour=18
	s.inv.opening_kit=false
	var cord:String=s.inv.add("cord","bag",72,"旧街")
	if Stock.checkout(s,["meal","water"],s.flow.supply_serial)!="": return _stop("整箱订货")
	s.day.day=s.flow.deliveries.front().eta
	s.day.hour=8
	s.day.shop="fresh"
	s.flow.acknowledged=s.day.day-1
	s.trade.clues["met:foley"]=2
	s.trade.clues["asked:foley"]=3
	s.trade.queue.clear()
	_start_at(391,2)
	await process_frame
	var feet:Vector2=s.feet
	var cash:int=s.day.cash
	var cargo:Array=s.flow.deliveries.duplicate(true)
	var m=g.world
	check(not m.markers and not m.show_keys and m.places.has("handbench") and not m.places.has("shutter_pull"),"关提示，未读前不能试卷闸")
	key(KEY_P)
	if not button("letter/foley"): return _stop("先让人看见街坊的来信")
	_phone_only("来信")
	await shot("01-message")
	press("letter/foley")
	_phone_only("试听前")
	check(not button("draft_letter/foley"),"先听过才回信")
	await shot("02-letter")
	_leave(feet,"读信")
	check(m.places.has("shutter_pull") and not s.neighbours.tried(s),"来信让人想到楼下的拉环")
	key(KEY_P)
	if not button("page/supply_log"): return _stop("读信后能找回货到的运单")
	await shot("03-arrival")
	press("page/supply_log")
	_phone_only("收货")
	check(g.panel.page=="supply_log" and cargo==s.flow.deliveries,"看运单不收货")
	await shot("04-waybill")
	_leave(feet,"看运单")
	key(KEY_P)
	if button("page/shop_rank"):
		press("page/shop_rank")
		_phone_only("看店")
		await shot("05-rank")
	_leave(feet,"看店")
	_walk(50)
	await shot("06-bench")
	if not Gesture.walk(g,"handbench"): return _stop("走到手作台脚边")
	_walk(28)
	key(KEY_E)
	check(g.panel.page=="desk" and s.level==2,"到灯下才开手作")
	await shot("07-work")
	key(KEY_ESCAPE)
	check(not g.panel.visible and s.inv.items.has(cord) and m.goal=="","停工不扣绳")
	if not Gesture.walk(g,"shutter_pull"): return _stop("走楼梯到拉环旁")
	_walk(72)
	await shot("08-shutter")
	Gesture.button(g,KEY_E,true)
	_walk(14)
	Gesture.button(g,KEY_E,false)
	_walk(14)
	check(not s.neighbours.tried(s) and s.day.shop=="fresh","轻碰没试成")
	Gesture.button(g,KEY_E,true)
	_walk(48)
	await shot("09-pull")
	Gesture.button(g,KEY_E,false)
	_walk(103)
	check(s.neighbours.tried(s) and not s.foley.accepted and s.day.shop=="fresh" and s.day.cash==cash,"试拉后没接活、没开店")
	await shot("10-rest")
	if not Gesture.walk(g,"till"): return _stop("走回理货台")
	_walk(30)
	key(KEY_E)
	_walk(16)
	var paper=g.panel.counter_tools
	if not paper or not paper._spots.has("notes"): return _stop("柜台上能找回听过的那件事")
	await shot("11-notes")
	var at:Vector2=paper._spots.notes.get_center()
	Gesture.mouse(g,at,true)
	Gesture.move(g,Vector2(19,12))
	Gesture.mouse(g,Vector2(19,12),false)
	check(g.panel.page=="counter_stock","拖出松手不误接单")
	click(at)
	check(g.panel.page=="neighbours" and g.panel.arg=="foley","点开听过的卷闸委托")
	await shot("12-request")
	key(KEY_ESCAPE)
	check(g.panel.page=="counter_stock" and not s.foley.accepted,"合上托付单")
	paper=g.panel.counter_tools
	if not paper or not paper._spots.has("freight"): return _stop("理货台上还有另一份海运运单")
	check(not paper._spots.notes.intersects(paper._spots.freight),"托付单与海运单不抢同一个触点")
	at=paper._spots.freight.get_center()
	Gesture.mouse(g,at,true)
	Gesture.move(g,Vector2(19,12))
	Gesture.mouse(g,Vector2(19,12),false)
	check(g.panel.page=="counter_stock","运单拖出松手不翻开")
	click(at)
	check(g.panel.page=="coast","翻的是海运单，不是手机的进货回执")
	await shot("12-sea")
	key(KEY_ESCAPE)
	check(g.panel.page=="counter_stock" and s.flow.deliveries==cargo,"放下海运单，不动燕子箱里的货")
	key(KEY_V)
	check(g.panel.page=="coast","键盘重新翻海运单")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	_walk(64)
	if g.panel.visible: return _stop("从理货台回店")
	_to(1212)
	_walk(24)
	check(m.places.has("delivery") and not Stock.delivery_near(s) and s.flow.deliveries==cargo,"到大窗仍未收货")
	await shot("13-window")
	_to(1321)
	_walk(26)
	await shot("14-eaves")
	_point("delivery")
	if g.panel.page!="delivery": return _stop("点击燕子箱")
	await shot("15-box")
	key(KEY_ESCAPE)
	_walk(24)
	check(s.flow.deliveries==cargo,"开箱退出没带走货")
	key(KEY_E)
	var box=g.panel.get_node("DeliveryBox")
	var water:Dictionary=box.rows[2]
	click(box.clip.position+box._origin(water)+(Vector2(box._cells(water)[0])+Vector2(.5,.5))*box.step-Vector2(0,box.top))
	press("receive_stock/2")
	key(KEY_ESCAPE)
	_walk(24)
	check(Marks.arrived(s)==1 and s.inv.list_at("kitchen").size()==1 and s.day.cash==cash,"只有水进柜")
	key(KEY_E)
	press("receive/1")
	if g.panel.visible: key(KEY_ESCAPE)
	_to(1212)
	_walk(24)
	check(not m.places.has("delivery") and s.flow.deliveries.is_empty() and s.inv.items.has(cord),"领空无动作，绳还在")
	await shot("16-shut")
	key(KEY_P)
	check(not button("page/supply_log") and not s.foley.accepted,"取完后货到提醒消失")
	_leave(s.feet,"收货后复查")
	check(s.day.cash==cash and not m.markers and not m.show_keys,"全程未重复付款、未开提示")
	g.queue_free()
	await create_timer(.3).timeout
	print("West Lane errands ",checks," checks, ",failed," failed")
	quit(int(failed>0))
