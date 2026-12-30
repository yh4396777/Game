extends "res://tests/street_salvage.gd"
## 真正搜出之后再看这件料。测试订单只在对照时挂入，出门和分料用同一局的原件。
const Goods=preload("res://shop/landed_goods.gd")
const Sort=preload("res://shop/sorting.gd")

func _note(p,item:Dictionary,compact:=false)->String:
	var plan:Dictionary=p._detail_plan(item,compact)
	return plan.first+"".join(plan.lines)

func _focus(p,id:String)->void:
	p._center_on(id)
	click(p._pointer)
	p._process(.2)
	check(p._focus_id()==id and p._held=="","鼠标选中实物，不移走")

func _promise(s,id:String,title:String,q:int,days:=1)->void:
	s.market.orders[id]={"id":id,"name":title,"kind":"cloth","qty":1,"min_q":q,"due":s.day.day+days}

func _addresses()->void:
	var s:=Session.new()
	s.new_game(163)
	s.flow.stage="trading"
	s.flow.rank=3
	s.day.shop="closed"
	s.trade.queue.clear()
	var offers=s.local_trade
	check(offers.demand_hint(s,"cloth")=="" and offers.demand_hint(s,"wire")=="","等级不能替街坊留地址")
	s.flow.flags.street_R=true
	check("雨巷邮局" in offers.demand_hint(s,"cloth"),"亲自收下地址后能认出收货人")
	offers.dates.R=s.day.day
	check(offers.demand_hint(s,"cloth")=="","今天这趟已经收过货")
	s.market.partners.engineer={}
	check("旧港广播室" in offers.demand_hint(s,"wire"),"此前收货或修理相识也算")
	s.market.partners.clear()
	var kind:String=s.coast.preferred(s,"T",s.day.day)
	check(offers.demand_hint(s,kind)=="","未有签收记录的港口不能猜行情")
	s.coast.stamps.T=1
	check("潮声剧场" in offers.demand_hint(s,kind),"当前可发船，已签收过的地方可以核对急收")
	s.day.shop="open"
	check(offers.demand_hint(s,kind)=="","现在不能签船单，不催急收")

func _compare(s,p,item:Dictionary,kept:int)->void:
	var stock:Dictionary=s.inv.dump()
	check("雨巷邮局" not in _note(p,item),"未见过邮差不预报地址")
	s.flow.flags.street_R=true
	check("雨巷邮局" in _note(p,item),"认识后在焦点物看收货去处")
	_promise(s,"sew","裁缝",60)
	var previous:Dictionary=s.market.orders.duplicate(true)
	var salvage:=Salvage.use_for(s,item,"canvas")
	check("裁缝" in salvage and ("还差 1 件" in salvage if kept==60 else "至少要 60 分" in salvage),"拆件按带回分给门槛或合格数量")
	for compact in [false,true]:
		var text:=_note(p,item,compact)
		check("品相 60" in text and "带回后 %d 分"%kept in text and "裁缝" in text and "60 分" in text,"未拿前看原分、带回分与已接单的门槛")
		check(("防潮内衬" in text)==(kept==60),"现有背包决定是否写防潮")
		check("雨巷邮局" not in text and "基价" not in text,"眼前有承诺时只比较这张单")
		check(p._detail_plan(item,true).lines.size()<=2,"在大字底栏留出两扇窗口的货格")
	s.flow.flags.erase("street_R")
	check(s.inv.dump()==stock and s.market.orders==previous,"查看不扣分、不占料、不代接单")
	_promise(s,"bench","家具行",51,2)
	var paired:=_note(p,item)
	check(("裁缝" in paired)==(kept==60) and ("家具行" in paired)==(kept==54),"同一件优先满足带回后仍达标的一张单")
	check(("裁缝" in Salvage.use_for(s,item,"canvas"))==(kept==60),"原机和箱柜看的是同一笔承诺")
	s.market.orders.bench.original="P80000"
	check("家具行" not in _note(p,item) and "家具行" not in Salvage.use_for(s,item,"canvas"),"同名但指定另一件原货的订单不能算")
	s.market.orders.erase("bench")
	s.market.orders.sew.due=s.day.day
	check("裁缝" not in _note(p,item) and "裁缝" not in Salvage.use_for(s,item,"canvas"),"不拿已经赶不上的承诺催玩家")
	s.market.orders.sew.due=s.day.day+1
	var spare:String=s.inv.add("cloth","shelf",60,"店里现货")
	check(spare!="" and "裁缝" not in _note(p,item),"店里现货已足不重复催货")
	_promise(s,"mend","补衣铺",51,2)
	s.market.orders.mend.original=spare
	var saved:=_note(p,item)
	check("裁缝" in saved and "补衣铺" not in saved,"另单指定了柜里的那件，同一件现货不能两头许")
	check("裁缝" in Salvage.use_for(s,item,"canvas"),"拆取时同样先留原件")
	s.market.orders.mend.due=s.day.day
	check("裁缝" not in _note(p,item) and "裁缝" not in Salvage.use_for(s,item,"canvas"),"已过交期的单不再挤占店里同一种货")
	s.market.orders.mend.due=s.day.day+2
	s.market.orders.mend.original=""
	s.inv.items[spare].order_tags=["sew"]
	check("裁缝" not in _note(p,item) and "补衣铺" in _note(p,item) and "补衣铺" in Salvage.use_for(s,item,"canvas"),"高品相已留裁缝，另一张单还差料")
	s.inv.remove(spare)
	s.market.orders.clear()
	_promise(s,"smock","裁衣店",1)
	s.market.orders.smock.lines=[{"kind":"cord","qty":1,"min_q":40},{"kind":"cloth","qty":2,"min_q":1}]
	check("裁衣店还差 2 件" in _note(p,item) and "还差 2 件" in Salvage.use_for(s,item,"canvas"),"同单分行，普通料只报缺件数")
	s.market.orders.clear()
	check("裁缝" not in _note(p,item),"没有接过不出现名字")

func _canvas_order()->void:
	start(3)
	var s=g.s
	g._apply_access({"large":true,"ink":true,"show_keys":false,"quiet_motion":true})
	g.world.markers=false
	g.notice.hide()
	var loc:String=s.harbor.trail.current().bin
	var stock:Array=s.inv.list_at(loc)
	if stock.size()!=1:
		check(false,"铺门的布辊上有余料")
		return
	var piece:Dictionary=s.inv.items[stock[0].id]
	piece.q=60
	var original:=piece.duplicate(true)
	_promise(s,"sew","裁缝",60)
	approach(loc)
	if not on_item(loc):
		check(false,"走近布辊再看")
		return
	var labels:Array=g.panel.find_children("*","Label",true,false)
	for line in ["带回后 54 分","裁缝至少要 60 分"]:
		check(labels.any(func(l):return l.is_visible_in_tree() and line in l.text and l.get_line_count()==1),"大字拆取逐行比较 "+line)
	var air:float=s.run.remaining
	await shot("canvas-order")
	key(KEY_ESCAPE)
	check(s.inv.items[original.id]==original and s.run.remaining==air,"先不裁，原件和滤罐还在")

func _round_trip(lined:bool)->void:
	start(2)
	var s=g.s
	var inv=s.inv
	g._apply_access({"large":lined,"ink":lined,"show_keys":false,"quiet_motion":true})
	g.world.markers=false
	if lined: check(inv.upgrade_bag()=="","对照防潮内衬")
	g.notice.hide()
	cross_edge(1,"laundry")
	var box:String=s.harbor.trail.current().bin
	var uid:String=inv.add("cloth",box,60,"晾衣巷余料")
	check(uid!="","放入固定品相的一块布")
	if uid=="": return
	var item:Dictionary=inv.items[uid]
	var before:=item.duplicate(true)
	approach(box)
	var p=g.panel.pack
	check(p!=null and p.search!=null,"自行走到旧料自取盒")
	if not p or not p.search: return
	p._center_on(uid)
	check(inv.field.concealed(uid) and p._focus_id()!=uid and "带回后" not in _note(p,item),"没翻出来不报带回分")
	for i in 240:
		if not inv.field.concealed(uid): break
		g.step(.05)
	_focus(p,uid)
	var kept:=60 if lined else 54
	_compare(s,p,item,kept)
	_promise(s,"sew","裁缝",60)
	var mode:="lined" if lined else "plain"
	await shot("before-"+mode)
	key(KEY_ESCAPE)
	check(not g.panel.visible and item==before,"收起后货留原处")
	key(KEY_E)
	p=g.panel.pack
	if not p: return
	check(not inv.field.concealed(uid),"同夜不重搜")
	_focus(p,uid)
	var fill:=[]
	for n in 70:
		var part:String=inv.add("screw","bag",52,"挤占空格")
		if part=="": break
		fill.append(part)
	var full:Dictionary=inv.dump()
	key(KEY_E)
	check(p._warning and inv.dump()==full and item==before,"满包按拿取不动这块布")
	for id in fill: inv.remove(id)
	_focus(p,uid)
	key(KEY_E)
	check(item.loc=="bag" and item.home==box and item.q==60,"选中后只拿这一件，过门前不扣分")
	settle(230)
	_focus(p,uid)
	check("带回后 %d 分"%kept in _note(p,item) and "裁缝" in _note(p,item),"装进包后仍是同一个承诺和带回分")
	await shot("carried-"+mode)
	key(KEY_MENU)
	key(KEY_ESCAPE)
	p._menu_action("move")
	check(item.loc=="bag","取消放回后旧指令失效")
	_focus(p,uid)
	key(KEY_E)
	check(item==before and "带回后 %d 分"%kept in _note(p,item),"放回原格再看不损耗")
	_focus(p,uid)
	key(KEY_E)
	s.market.orders.clear()
	key(KEY_ESCAPE)
	restore_probe("在途原件")
	cross_edge(-1,"shop")
	approach("exit")
	check(not s.away() and inv.items[uid].q==kept and inv.items[uid].landed_from==box and Goods.land(s)==0,"过门只按原件核一次品相")
	check(not Sort.quote(s,uid,"pack") and s.close_day()=="","当晚不能分料，过夜后再来")
	s.day.temperature=8
	var quotes:=[]
	for use in Sort.USES:
		var plan:=Sort.quote(s,uid,use)
		check(plan and plan.error=="" and plan.parts[0].id==uid and plan.parts[0].q==kept,"同一件料给出 "+use+" 报价")
		quotes.append(plan)
	if not quotes[1]: return
	check(Sort.commit(s,quotes[1])=="" and not inv.items.has(uid),"决定裁成布贴")
	check(inv.owned().any(func(i):return i.kind=="patch" and i.q==kept),"成品沿用带回分")
	check(Sort.commit(s,quotes[0])!="" and Sort.commit(s,quotes[2])!="","不能再交旧货行或补窗")
	check(not s.harbor.trail.due(box,s.day.day),"复访晾衣巷不会重发同一盒")

func _names()->void:
	start(8)
	var s=g.s
	g._apply_access({"large":true,"ink":true,"show_keys":false,"quiet_motion":true})
	g.world.markers=false
	place("berth",s.harbor.trail.SEGMENTS.berth.box,Sections.sections.berth.box)
	var rope:Array=s.inv.list_at(Goods.BERTH)
	check(rope.size()==1 and Goods.title(rope[0],"棉绳")=="系缆绳","引船桩现场认得原绳")
	if not rope: return
	var uid:String=rope[0].id
	var original:Dictionary=rope[0].duplicate(true)
	key(KEY_E)
	if not on_item(Goods.BERTH):
		check(false,"走到绞盘前")
		return
	use_key(true)
	settle(92)
	use_key(false)
	key(KEY_TAB)
	var p=g.panel.pack
	if not p:
		check(false,"随身包能打开")
		return
	_focus(p,uid)
	var carried:Dictionary=s.inv.items[uid]
	check(carried.home==Goods.BERTH and p._detail_plan(carried,true).title=="系缆绳" and not Goods.special_cord(carried),"在途绳名不变，未提前算收货")
	await shot("hawser")
	check(Goods.title({"kind":"cord","loc":"bag","home":"closet"},"棉绳")=="棉绳","普通绳仍用通称")
	check(p._primary(uid)=="put_back","只有站在原绞盘旁才有放回动作")
	for lost in [false,true]:
		_focus(p,uid)
		if lost: click(p._pointer,MOUSE_BUTTON_RIGHT)
		else: key(KEY_MENU)
		check(p._menu and p._menu[0][0]=="put_back","右键和键盘菜单都能放回小件")
		if lost: p.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		else: key(KEY_ESCAPE)
		p._menu_action("put_back")
		check(p._menu.is_empty() and carried.loc=="bag","收起和失焦都作废上一次放回动作")
	var count:int=s.inv.items.size()
	for by_mouse in [false,true]:
		_focus(p,uid)
		if by_mouse:
			click(p._pointer,MOUSE_BUTTON_RIGHT)
			await shot("hawser-menu")
			click(p._menu_origin+Vector2(80,24))
		else: key(KEY_E)
		check(s.inv.items[uid]==original and s.inv.field.loose.get(Goods.BERTH)==uid,"放回原绳、原格和原朝向，仍是解下的绳")
		check("系缆绳" in p._hint,"放回后确认的是同一条绳")
		key(KEY_ESCAPE)
		restore_probe("原绞盘旁的散绳")
		key(KEY_E)
		if not on_item(Goods.BERTH):
			check(false,"原绞盘旁能看见放下的绳")
			return
		check(button("salvage_quiet")==null,"已经解开的绳没有慢拆")
		if not by_mouse: await shot("hawser-loose")
		var air:float=s.run.remaining
		if by_mouse: press("salvage_take")
		else: key(KEY_E)
		check(not g.panel.visible and s.inv.items[uid].loc=="bag" and s.inv.items.size()==count,"轻拿已经解开的绳，不增货")
		check(s.run.remaining==air,"这条绳不必再解一次")
		if s.inv.items[uid].loc!="bag": return
		if not by_mouse:
			key(KEY_TAB)
			p=g.panel.pack
			if not p:
				check(false,"重拾后能再看一眼这件货")
				return
	s.finish(true)
	check(Goods.special_cord(s.inv.items[uid]) and Goods.title(s.inv.items[uid],"棉绳")=="系缆绳","带回后才记来源")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	_addresses()
	await _canvas_order()
	await _round_trip(false)
	await _round_trip(true)
	await _names()
	g.queue_free()
	await create_timer(.2).timeout
	print("Field decision ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<162))
