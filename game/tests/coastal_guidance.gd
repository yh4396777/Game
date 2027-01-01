extends "res://tests/coastal.gd"
## 首次出海、空手访港、亲手带走裁缝的那件雨衣。没有船运清单或代售入口。
const Step=preload("res://tests/shop_gesture.gd")

func _wait(frames:=20)->void:
	for i in frames:
		if g.panel.page=="quay": g.panel.card.advance(.04)

func _clerk()->bool:
	s.prepare_counter()
	var t=s.trade
	var i:int=t.queue.find_custom(func(guest):return guest.get("neighbour")=="R")
	if i<0:
		check(false,"见过的邮差按约来店")
		return false
	t.queue.push_front(t.queue.pop_at(i))
	s.level=1
	s.feet=Vector2(524,615)
	check(t.open(s.day,s.market.orders)=="","开门营业")
	s.market.opened(s)
	check(t.start_service()=="","由柜台招呼")
	t.greet(s)
	check(s.local_trade.here(s,"R"),"邮差就在柜台")
	return s.local_trade.here(s,"R")

func _finish_shop()->void:
	for i in 16:
		if s.day.shop!="open": break
		s.trade.start_service()
		var who:Dictionary=s.trade.current()
		if who.id=="rain": s.trade.answer_rain(s.day,0)
		if who.get("important",false): s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	s.flow.close(s)
	check(s.flow.ack(s),"读过收银单")
	g._sync(true)

func _coat(large:bool)->void:
	start_sea(8,3,large,large)
	var tag:="-ink" if large else ""
	var c=s.coast
	s.flow.acknowledged=s.day.day-1
	s.flow.flags.street_R=true
	var cloth:String=s.inv.add("cloth","shelf",65,"布市")
	if not _clerk(): return
	var reason:String=s.trade.sell_group(s,[cloth],{cloth:s.trade.snapshot(s.inv,cloth)})
	check(reason=="" and s.local_trade.progress.get("R")==1,"第一次卖布给来店的邮差 "+reason)
	_finish_shop()
	s.body.consume(100,1500)
	check(s.close_day()=="","下次见面才能谈雨衣")
	var cord:String=s.inv.add("cord","bag",72,"线轴")
	var skin:String=s.inv.add("oilskin","shelf",72,"防雨")
	if "" in [cord,skin]:
		check(false,"备好棉绳和油布")
		return
	s.inv.items[cord].cost=6
	s.inv.items[skin].cost=12
	if not _clerk(): return
	var cash:int=s.day.cash
	var quote:Dictionary=s.local_trade.tailoring(s)
	reason=s.local_trade.sew_at_counter(s,quote)
	check(reason=="" and s.day.cash==cash-36 and not s.inv.items.has(cord) and not s.inv.items.has(skin),"亲手把两份料和工钱交给邮差 "+reason)
	var uid:String=s.trade.current().get("coat_received","")
	if uid=="":
		check(false,"拿到那一件")
		return
	var coat:Dictionary=s.inv.items[uid]
	check(coat.q==75 and coat.cost==54 and coat.loc=="bag" and s.inv.acquired_price(coat)<0,"成品成本和品质")
	check(not c.launch_ready(s) and c.offer(s,uid).is_empty(),"营业中不离柜出航")
	_finish_shop()
	snapshot("带上裁缝的雨衣")
	var extra:String=s.inv.add("grain","bag",75,"下一袋")
	var other:String=s.inv.add("cell","bag",81,"旧港")
	check("" not in [extra,other],"第二件和另一个港口的货也带在身上")
	cash=s.day.cash
	if not _visit("R") or not Trip.meet(g): return
	var table=g.panel.card.trade
	check(table.items.has(uid) and not c.voyage,"当面挑货，不预收运费")
	await shot("coat-ashore"+tag)
	if not Trip.offer(g,uid):
		check(false,"将背包里原件放到秋婶眼前")
		return
	var offer:Dictionary=table.quote
	check(offer.item==coat and offer.row.craft==280 and offer.row.special and offer.fare==15,"首件工艺价和泊位费")
	await shot("coat-offer"+tag)
	key(KEY_ESCAPE)
	check(c.seals.is_empty() and s.inv.items.has(uid) and cash==s.day.cash,"拿回无买卖")
	check(Trip.sell(g,uid),"同一件交到买家手上")
	if not c.voyage: return
	check(c.seals.get("R")==s.day.day and c.voyage.rows[0].uid==uid and s.day.cash==cash+offer.net,"当面付现盖印")
	check(not c.offer(s,extra) and c.sell(s,offer)!="","同一人不收第二件")
	check(table.gifts==["grape_seed","umbrella"],"手艺换来可选回礼")
	await shot("coat-gifts"+tag)
	key(KEY_RIGHT)
	key(KEY_E)
	check(c.voyage.gift.get("kind")=="umbrella" and c.take_gift(s,"grape_seed")!="","只接手里选的那一件")
	snapshot("带回礼停在苇湾")
	key(KEY_ESCAPE)
	if not _visit("L") or not Trip.meet(g): return
	check(not c.offer(s,other) and s.inv.items.has(other) and g.panel.card.trade._stage=="talk","小船本趟收足，别港不抢货")
	await shot("another-day"+tag)
	key(KEY_ESCAPE)
	if not _visit(""): return
	check(not c.voyage and c.receipt.route=="R" and c.receipt.cost==54 and c.receipt.marks=="R" and c.trips==1,"返港账上仍是同一份成本")
	check(s.day.cash==cash+offer.net and s.inv.items.has_all([extra,other]) and c.earned==offer.net,"回店不二次结算")
	snapshot("雨衣回单")

func _empty()->void:
	start_sea(8,2)
	s.feet=Vector2(1497,615)
	check(not s.coast.dock_open(s) and not s.coast.land(s,"","T") and not g.world.places.has("pilot"),"未修通舷梯不能出海")
	start_sea()
	var uid:String=s.inv.add("watch","shelf",79,"留在店里")
	if not _visit("T"): return
	var c=s.coast
	var hour:int=s.day.hour
	var pressure:int=s.day.pressure
	s.day.hour=19
	s.day.pressure=3
	s.flow.acknowledged=s.day.day
	check(s.enter("trail")!="" and not s.away() and not s.can_seek_aid() and s.close_day()!="" and s.day.day==8,"外港不能从店门出发、领救济或结束一天")
	s.day.hour=hour
	s.day.pressure=pressure
	s.flow.acknowledged=0
	if not Trip.meet(g):
		check(false,"能走到剧团领班跟前")
		return
	var desk=g.panel.card.trade
	check(not c.offer(s,uid) and not desk.items and not desk.quote and desk._stage=="talk","空手见人，只交谈")
	await shot("empty-hands")
	for old in ["coast","voyage/load:T:0","voyage/pick:T:"+uid,"voyage/sign","voyage/machine:T","voyage/walk:T"]:
		g.command(old)
		check(c.landing=="T" and g.panel.page=="quay" and s.inv.items.has(uid) and c.voyage.is_empty(),"旧命令无效 "+old)
	key(KEY_ESCAPE)
	if not _visit(""): return
	check(c.trips==0 and not c.receipt and s.day.cash==4000,"空手回家不报营业额")

func _charter(port:String)->void:
	var large:=port=="T"
	start_sea(8,7,large,large)
	var c=s.coast
	var kinds:={"R":"grain","T":"chime","L":"cell"}
	var ids:={}
	var route:=Coast.tide(s,s.day.day)
	for k in route: ids[k]=s.inv.add(kinds[k],"bag",83,"手作")
	for k in route:
		if not _visit(k): return
		check(c.service(s)=="" and not g.panel.card._sense(g.panel.card._scale()*Shore.GOODS.get_center()),"未挂旗时不先给长差")
		if not Trip.meet(g) or not Trip.sell(g,ids[k]):
			check(false,"顺潮送货 "+k)
			return
		key(KEY_ESCAPE)
	if not _visit("") or not _visit(port): return
	var job:="mail" if port=="R" else "fair"
	var conflict:="fair" if job=="mail" else "mail"
	check(c.charter(s,job)!="" and not c.mode,"站在船边不能远接")
	await shot("work-"+job)
	if not Trip.toward(g,Coast.WORK):
		check(false,"走到邮袋或片盒")
		return
	var table=g.panel.card.trade
	check(table.visible and table.job and table._deal==job and not c.mode,"先听条件，不自动认领")
	key(KEY_E)
	check(not c.mode,"连续按键不接下差事")
	_wait()
	check(("180 G" in table._talk and "剧团" in table._talk) if job=="mail" else ("135 G" in table._talk and "邮路" in table._talk),"说清报酬与不能兼得的另一份差事")
	await shot("offer-"+job)
	var pt:Vector2=table.box(job).get_center()
	Step.mouse(g,pt,true)
	g._background(true)
	g._background(false)
	Step.mouse(g,pt,false)
	check(not c.mode and c.charter(s,conflict)!="","失焦松手或错货均不能接差")
	key(KEY_ESCAPE)
	check(not table.visible and not c.mode and c.service(s)==job,"放下仍可重新听")
	key(KEY_E)
	_wait()
	if large: key(KEY_E)
	else:
		Step.mouse(g,pt,true)
		Step.mouse(g,pt,false)
	check(c.mode==job and c.service(s)=="" and c.charter(s,job)!="","亲手收下，不重复")
	await shot("agreed-"+job)
	key(KEY_ESCAPE)
	if not _visit(""): return
	snapshot("长差 "+job)

func run()->void:
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await _empty()
	for large in [false,true]: await _coat(large)
	for port in ["R","T"]: await _charter(port)
	check(checks>=132,"穿过全部场景")
	await _farewell("Coastal guidance")
