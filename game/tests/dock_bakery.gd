extends "res://tests/production_ui.gd"
## 隔离会话。从柜台买家留下的收货票走到早班车和停供，再读回同一局。
const Walk=preload("res://shop/walk_ins.gd")
const Bakery=preload("res://shop/dock_bakery.gd")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for mode in ["normal","large","ink"]:
		check(await trial(mode),"试送和常供 "+mode)
	check(daily(),"自动烘烤、清早发车、同版续玩")
	g.queue_free()
	await process_frame
	print("Dock bakery ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<130))

func tug(distance:float,blur:=false)->void:
	var handle:Control=g.panel.card.get_node("WagonHandle")
	var start:=handle.get_global_rect().get_center()
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=start
	event.global_position=start
	root.push_input(event,true)
	var motion:=InputEventMouseMotion.new()
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	motion.position=start-Vector2(distance,0)
	motion.global_position=motion.position
	motion.relative=Vector2(-distance,0)
	root.push_input(motion,true)
	check(handle.wagon.position.x<handle.home,"推车跟手")
	if blur: handle.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	event.pressed=false
	event.position=motion.position
	event.global_position=motion.position
	root.push_input(event,true)

func trial(mode:String)->bool:
	_reset()
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":mode!="normal","show_keys":false})
	g.panel.show_keys=false
	var s=g.s
	var f=s.facilities
	var a=f.production.bakery
	var id:=_build_at("stove",1164)
	_at(1164)
	var use:="use:"+id
	var cart:="facility/dock_open:"+id
	var send:="facility/dock_send:"+id
	var choice:="facility/dock_size:"+id+":"
	var terms:="facility/dock_terms:"+id+":2"
	var start:="facility/dock_start:"+id
	var stop:="facility/dock_stop:"+id
	for tier in [1,2]: check(f.upgrade(s,id,supply(C.upgrade_cost("stove",tier)))=="","烤炉升级")
	check(f.start(s,id,"bread",supply({"grain":6}),{},3)=="","开三批")
	g.show_page("facilities",use)
	_fit("在炉"+mode)
	await _picture("baking-"+mode)
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities",use)
	hit("facility/claim:"+id)
	check(not _has("dock_open:"+id),"没卖过，没收货票")
	g.command(cart)
	check(g.panel.arg==use,"不能跳到伙房")
	g.panel.clear()
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":5,"last_sale":s.day.day-1,"till":true,"shelf":true}
	s.flow.acknowledged=s.day.day-1
	s.inv.opening_kit=false
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	s.trade.queue=[]
	s.trade.total=0
	s.trade.vendor=false
	s.trade.buyers=0
	var ids:=[]
	for it in s.inv.list_at("bag"):
		if it.kind=="bread":
			check(s.inv.move(it.id,"shelf")=="","自制面包上柜")
			ids.append(it.id)
	Walk.prepare(s)
	if not s.trade.queue or not s.trade.queue.front().has("shift_limit"): return false
	check(s.trade.open(s.day,s.market.orders)=="","开门")
	s.market.opened(s)
	check(s.trade.start_service()=="","接客")
	s.trade.greet(s)
	check(s.trade.sell_group(s,ids)=="","一笔六个")
	check(s.trade.last_cart.get("count")==6 and a.source!="","成交才递票")
	s.day.shop="fresh"
	var age:int=s.day.day
	var seen:={}
	for date in range(age+1,age+32):
		s.day.day=date
		seen[Bakery.demand(s)]=date
		check(Bakery.broadcast(s)==Bakery.broadcast(s),"广播可再听")
	if not seen.has_all([2,4,6]): return false
	s.day.day=seen[6]
	check(f._grant(s,{"bread":6},82,"烤炉",{"basis":120},"谷物","kitchen")=="","六个入后厨")
	g.show_page("facilities",use)
	_fit("票"+mode)
	await _picture("ticket-"+mode)
	hit(cart)
	_fit("半车"+mode)
	check(_has("dock_size:"+id+":6"),"旺日多送")
	key(KEY_ESCAPE)
	check(g.panel.arg==use and root.gui_get_focus_owner().get_meta("intent","")==cart,"Esc回票")
	key(KEY_ENTER)
	hit(choice+"6")
	_fit("整车"+mode)
	await _picture("cart-"+mode)
	var cash:int=s.day.cash
	var q:Dictionary=g.panel.card.get_meta("cart_quote")
	var first:String=q.pieces.front().id
	tug(39)
	tug(106,true)
	check(not a.trips and s.day.cash==cash,"松手复位，失焦不发车")
	click(Vector2(700,255),MOUSE_BUTTON_RIGHT)
	g.command(send)
	check(s.day.cash==cash and g.panel.arg==use,"撤销不收费")
	hit(cart)
	hit(choice+"6")
	s.inv.items[first].marked=true
	hit(send)
	check(s.day.cash==cash and not a.trips and s.inv.items.has(first),"报价失效")
	s.inv.items[first].erase("marked")
	s.market.orders.trial={"id":"trial","kind":"bread","name":"街坊","min_q":1,"qty":1,"due":s.day.day+1}
	check(a.quote(s,id,6).available==5 and a.send(s,id,q)!="","订单优先")
	s.market.orders.erase("trial")
	g.show_page("facilities",use)
	hit(cart)
	hit(choice+"6")
	if mode=="normal": tug(106)
	elif mode=="large":
		for b in g.panel._choices:
			if b.get_meta("intent","")==send: b.grab_focus()
		key(KEY_ENTER)
	else: hit(send)
	g.command(send)
	check(a.trips==1 and s.day.cash==cash+180 and s.inv.count_kind("bread")==0,"首车收款和脚钱")
	check(s.day.receipts[-2].basis==120 and s.day.receipts[-1].amount==-12,"售出记账")
	_fit("签收"+mode)
	var porter=g.panel.card.find_child("Porter",true,false)
	check(porter!=null,"签收后脚夫接车")
	if porter:
		var wagon=porter.get_parent()
		var pickup_x:float=wagon.position.x
		if mode=="normal":
			porter._process(.43)
			check(wagon.position.x<pickup_x,"脚夫拉动车把")
			await _picture("haul-"+mode)
			porter._process(1.)
		check(is_equal_approx(wagon.position.x,porter.rest) and not porter.is_processing(),"静态与动画落点一致")
	await _picture("signed-"+mode)
	key(KEY_ESCAPE)
	hit(cart)
	check(not g.panel.card.find_child("Porter",true,false) and a.trips==1 and s.day.cash==cash+180,"回看收货票不再发车")
	key(KEY_ESCAPE)
	s.day.day+=1
	check(f._grant(s,{"bread":2},82,"烤炉",{"basis":42},"谷物","bag")=="","二车在手")
	g.show_page("facilities",use)
	hit(cart)
	hit(send)
	check(a.trips==2 and s.day.cash==cash+232,"第二车")
	_fit("常供入口"+mode)
	var card:Control=g.panel.card
	var exits:=card.find_children("*","Button",true,false).filter(func(b):return b.get_meta("intent","")=="back")
	check(exits.size()==1 and exits[0].text=="×" and exits[0].has_focus(),"收货票只有一处返回炉边")
	await _picture("second-"+mode)
	if exits: click(exits[0].get_global_rect().get_center())
	check(g.panel.arg==use and a.station=="" and s.day.cash==cash+232,"点叉只回炉边")
	hit(cart)
	hit(terms)
	_fit("常供复核"+mode)
	check(root.gui_get_focus_owner().get_meta("intent","")=="back","谈常供默认再想想")
	await _picture("terms-"+mode)
	key(KEY_ESCAPE)
	g.command(start)
	check(a.station=="","放弃常供")
	hit(terms)
	hit(start)
	g.command(start)
	check(a.station==id and f.stow(s,id)!="","早班车关联烤炉")
	check(f._grant(s,{"bread":4},82,"烤炉",{"basis":72},"谷物","kitchen")=="","常供原料")
	cash=s.day.cash
	a.morning(s)
	check(s.day.cash==cash,"签约当日不开车")
	s.day.day+=1
	a.morning(s)
	a.morning(s)
	check(s.day.cash==cash+116 and a.trips==3,"次晨只送一次")
	s.day.day+=1
	s.market.morning(s)
	a.morning(s)
	check(s.day.cash==cash+116 and not s.day.receipts,"缺货停一趟")
	g.show_page("facilities",use)
	hit(cart)
	_fit("缺货"+mode)
	await _picture("late-"+mode)
	var state:Dictionary=JSON.parse_string(JSON.stringify(f.dump()))
	check(f.restore(state,s.day.day),"常供恢复")
	for key in a.dump():
		var bad:=state.duplicate(true)
		bad.production.bakery.erase(key)
		check(not f.restore(bad,s.day.day),"拒读缺失 "+key)
	for pair in [["source",""],["trips",1],["checked",s.day.day-1],["station","unit_999"],["count",5],["shipped",s.day.day+1]]:
		var bad:=state.duplicate(true)
		bad.production.bakery[pair[0]]=pair[1]
		check(not f.restore(bad,s.day.day),"拒读无效 "+pair[0])
	hit(terms)
	hit(stop)
	check(a.station=="","停止常供")
	return true

func daily()->bool:
	_reset()
	var s=g.s
	var f=s.facilities
	var id:=_build_at("stove",1164)
	_at(1164)
	check(f.upgrade(s,id,supply(C.upgrade_cost("stove",1)))=="","添一层炉架")
	var a=f.production.bakery
	f.production.train(id,f.units[id],"bread")
	a.referred(s,"porter")
	for date in [7,8]:
		s.day.day=date
		check(f._grant(s,{"bread":2},70,"炉",{"basis":34},"谷物","kitchen")=="","准备早班")
		check(a.send(s,id,a.quote(s,id,2))=="","试单")
	check(a.schedule(s,id,a.quote(s,id,2),true)=="","签约")
	for i in 8: check(s.inv.add("grain","kitchen",70,"头天的谷子")!="","备两天的料")
	s.power.energy=4
	check(f.auto_set(s,id,"bread",4)=="","后厨补到四个")
	for date in [9,10]:
		s.day.shop="closed"
		s.flow.acknowledged=s.day.day
		s.body.consume(100,1500)
		check(s.close_day()=="","真实天亮")
		check(s.day.day==date and s.market.balance(s).balanced,"结算平账")
		check(a.shipped==date and a.count==4 and s.inv.count_kind("bread")==0,"每日装一车")
		var t:=Session.new()
		if not t.restore(JSON.parse_string(JSON.stringify(s.dump()))):
			check(false,"整局同版读档 "+t.restore_issue)
			return false
		s=t
		f=s.facilities
		a=f.production.bakery
		var cash:int=s.day.cash
		a.morning(s)
		check(s.day.cash==cash,"读档不重发")
	return a.trips==4 and s.power.energy==2
