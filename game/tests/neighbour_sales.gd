extends "res://tests/conversation_paths_019.gd"
## 固定来客日与库存。街头认人另见 trail_walk、first_week。这里不凭预设购买记录获得进度。
const GearCheck=preload("res://shop/device.gd")
const SaleGrid=preload("res://ui/sale_grid.gd")
const Local=preload("res://shop/street_trade.gd")
const GOODS:={"L":["cup","coil","lamp","receiver"],"R":["cloth","cord","satchel","raincoat"],"T":["tin","spring","sailboat","desk_fan"]}

func _morning(k:String,day:=12,rank:=7):
	var s=_day(day,rank)
	g._apply_access({"show_keys":false,"instant":true,"quiet_motion":true,"large":false,"ink":false})
	g.world.markers=false
	s.flow.acknowledged=day-1
	if k!="": s.flow.flags["street_"+k]=true
	s.day.cash=8000
	return s

func _goods(s,kind:String,loc:="shelf",grade:=83)->String:
	var uid:String=s.inv.add(kind,loc,grade,"西巷")
	check(uid!="","放入"+kind)
	if uid!="" and kind in ["receiver","desk_fan"]:
		var item:Dictionary=s.inv.items[uid]
		var device:=GearCheck.make(item)
		if kind=="receiver": device.freq=936
		GearCheck.listen(device,1)
		item.device=device
	return uid

func _queue(s,k:String,real:=false)->bool:
	var t=s.trade
	var target:Dictionary=Local.BONDS[k]
	var find:=func(q):return q.get("neighbour")==k
	s.prepare_counter()
	s.prepare_counter()
	var at:int=t.queue.find_custom(find)
	if at<0:
		check(false,"未排到 %s %s D%d %s"%[k,s.local_trade.progress,s.day.day,t.queue.map(func(v):return v.id+":"+v.kind)])
		return false
	check(t.queue.filter(find).size()==1 and t.queue.size()<=10 and t.total==t.queue.size(),"门牌重看不重复排队")
	t.queue.push_front(t.queue.pop_at(at))
	check(t.queue[0].id==target.partner and t.queue[0].name==Local.Contacts.Cast.name_for(target.partner),"来的人和见过的同名同职")
	check(t.open(s.day,s.market.orders)=="","开门")
	s.market.opened(s)
	if real:
		s.level=1
		s.feet=Vector2(624,615)
		g._sync(true)
		if not _till(): return false
		for n in 76: g.step(1./60.)
	else:
		s.level=1
		s.feet=Vector2(524,615)
		check(t.start_service()=="","当面接待")
		t.greet(s)
	check(s.local_trade.here(s,k),"本人在收银台 "+k+" "+str(s.feet))
	return true

func _next_morning(s)->void:
	for j in 12:
		if s.day.shop!="open": break
		s.trade.start_service()
		var guest:Dictionary=s.trade.current()
		if guest.id=="rain": s.trade.answer_rain(s.day,0)
		if guest.get("important",false): s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	s.flow.close(s)
	check(s.flow.ack(s),"读过日结")
	s.body.consume(100,1500)
	check(s.close_day()=="","新一天")

func _rejects(s,k:String,uid:String)->void:
	var t=s.trade
	var a=s.local_trade
	var old:int=s.day.cash
	var row:Dictionary=s.inv.items[uid]
	var stamp:={uid:t.snapshot(s.inv,uid)}
	var recorded:Dictionary=a.dump()
	check(t.sell_group(s,[uid])!="","未报价不成交")
	check(t.sell(s.day,s.inv,uid,true)!="","柜台代售不能替街坊成交")
	s.feet.x=310
	check(t.sell_group(s,[uid],stamp)!="" and not a.here(s,k),"离柜不能确认")
	s.feet.x=524
	row.marked=true
	check(t.sell_group(s,[uid],stamp)!="","刚自留的货不再交出")
	row.erase("marked")
	row.q+=1
	check(t.sell_group(s,[uid],stamp)!="","同一价格档换成色仍得重新过目")
	row.q-=1
	check(s.inv.items.has(uid) and s.day.cash==old and a.dump()==recorded,"撤回不扣货不记账")
	var capture:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	for field in ["id","neighbour","neighbour_round"]:
		var bad:Dictionary=capture.duplicate(true)
		bad.trade.queue[0][field]={"id":"porter","neighbour":"X","neighbour_round":8}[field]
		check(not Session.new().restore(bad),"来客坏档拒读 "+field)
	var duplicate:Dictionary=capture.duplicate(true)
	duplicate.trade.queue.append(duplicate.trade.queue.front().duplicate(true))
	check(not Session.new().restore(duplicate),"同人重复排队拒读")

func _deal(s,k:String,uid:String)->bool:
	var t=s.trade
	var a=s.local_trade
	var value:int=a.quote(s,k,s.inv.items[uid])
	var before:int=s.day.cash
	var stamp:={uid:t.snapshot(s.inv,uid)}
	check(t.unit_offer(s.inv,uid)==value and value>0,"口头价和收银单同价 "+k)
	var error:String=t.sell_group(s,[uid],stamp)
	check(error=="" and s.day.cash==before+value and not s.inv.items.has(uid),"当面成交 "+k+" "+error)
	check(t.sell_group(s,[uid],stamp)!="" and s.day.cash==before+value,"同次确认只能进一次账")
	return error==""

func _chain(k:String)->void:
	var s=_morning(k)
	var a=s.local_trade
	for step in 4:
		var uid:=_goods(s,GOODS[k][step])
		if not _queue(s,k): return
		if step==0: _rejects(s,k,uid)
		check(a.progress.get(k,0)==step,"听完还没买 "+k)
		check(_restore(s).local_trade.here(s,k),"同档读回仍是同一位")
		if step==3:
			var below:=_goods(s,GOODS[k][step],"bag",68)
			if k=="L": s.inv.items[below].device.freq=910
			check(not a.eligible(k,s.inv.items[below]) and s.trade.unit_offer(s.inv,below)==0,"普通货不能换介绍信 "+k)
			s.inv.remove(below)
		if not _deal(s,k,uid): return
		check(a.progress.get(k)==step+1 and a.dates.get(k)==s.day.day and a.stock(s,k).is_empty(),"本日只记一笔且只记本人 "+k)
		check(a.claimed.has(k) and s.inv.count_kind(Local.BONDS[k].gift)==1,"回礼只拿一次 "+k)
		check(a.collect_at_counter(s)!="","买家走后不远程补领")
		check(s.market.partners.has(Local.BONDS[k].partner)==(step>=1),"第二次起有批购地址 "+k)
		check((s.coast.referral(s,k)==Local.BONDS[k].name)==(step==3),"第四笔才有介绍信 "+k)
		if k!="R" and step==3: check(s.bench.outside.get(uid,{}).get("holder")==Local.BONDS[k].name,"交割设备登记到收货单位")
		check(_restore(s).local_trade.dump()==a.dump(),"这笔生意读回不重复记账")
		if step<3: _next_morning(s)

func _not_the_buyer()->void:
	var s=_morning("")
	var cup:=_goods(s,"cup")
	s.prepare_counter()
	check(not s.trade.queue.any(func(v):return v.has("neighbour")),"不认识也没约好，不能凭一只杯子找上门")
	s.flow.flags.street_L=true
	var ordinary:=WalkIns._buyer(s,"porter","cup")
	s.trade.queue=[ordinary]
	check(s.trade.open(s.day)=="","接待普通客人")
	s.feet=Vector2(524,615)
	s.trade.start_service()
	s.trade.greet(s)
	check(s.trade.sell_group(s,[cup])=="" and not s.inv.items.has(cup),"普通柜台照常买杯")
	check(s.local_trade.progress.is_empty() and s.local_trade.claimed.is_empty(),"旁人买杯不替工程师作证")
	check(not s.local_trade.has_method("handover") and not s.local_trade.has_method("gift") and not s.local_trade.has_method("tailor"),"旧远程入口已移除")
	for op in ["voyage/gift:L","voyage/send:L:"+cup,"voyage/deal:L","voyage/tailor","neighbour_sew","neighbour_gift"]:
		var cash:int=s.day.cash
		g.command(op)
		check(s.day.cash==cash and not s.local_trade.progress,"旧命令和离柜请求不结账 "+op)

func _sell_in_person(k:String,large:bool)->void:
	var s=_morning(k)
	g._apply_access({"show_keys":false,"instant":true,"quiet_motion":true,"large":large,"ink":large})
	var uid:=_goods(s,GOODS[k][0])
	var alt:=_goods(s,Local.BONDS[k].needs[0][1])
	if not _queue(s,k,true): return
	check(g.panel._active_answers.actions.has("goods"),"问完有可达的看货回答")
	var tag:=k+("-large" if large else "")
	await shot("guest-"+tag)
	var t=s.trade
	var a=s.local_trade
	var cash:int=s.day.cash
	_choose("goods")
	if g.panel.page!="retail":
		check(false,"进入看货界面")
		return
	var grid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	key(KEY_RIGHT)
	key(KEY_SPACE)
	check(g.panel.sale_ids.size()==1 and t.current().neighbour==k,"方向键挑一件")
	key(KEY_ESCAPE)
	check(g.panel.page=="dialog" and s.day.cash==cash and s.inv.items.has_all([uid,alt]) and not a.progress,"取消不算买卖")
	_choose("goods")
	grid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	for id in [alt,uid]:
		var pt:Vector2=grid._grid_point(s.inv.items[id])+grid._clip.position+Vector2.ONE*grid._grids.shelf.step*.5-Vector2(0,grid._scroll)
		click(grid.get_global_transform()*pt)
		check(g.panel.sale_ids==[id],"鼠标换货只留刚点的一件 "+str(g.panel.sale_ids))
	var value:int=a.quote(s,k,s.inv.items[uid])
	grid.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	g._background(true)
	g.command("sell_group")
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	check(s.day.cash==cash and not a.progress and s.inv.items.has_all([uid,alt]),"失焦时残留的确认命令不收钱")
	await shot("price-"+tag)
	key(KEY_ENTER)
	check(a.progress.get(k)==1 and not s.inv.items.has(uid) and s.inv.items.has(alt) and s.day.cash==cash+value,"按确认只成交眼前这件 "+k)
	if a.progress.get(k)!=1: return
	g.command("sell_group")
	check(s.day.cash==cash+value and a.progress.get(k)==1,"重复收银无效")

func _post_takes_materials(large:bool)->void:
	var s=_morning("R",8)
	var tag:="-large" if large else ""
	var first:=_goods(s,"cloth")
	if not _queue(s,"R") or not _deal(s,"R",first): return
	_next_morning(s)
	g._apply_access({"show_keys":false,"instant":true,"quiet_motion":true,"large":large,"ink":large})
	var a=s.local_trade
	var plain:=_goods(s,"oilskin")
	var cord:=_goods(s,"cord")
	var cash:int=s.day.cash
	var old:Dictionary=a.tailoring(s)
	check(not a.tailor_here(s) and a.sew_at_counter(s,old)!="","一早备料，还没来不能换")
	if not _queue(s,"R",true): return
	check(a.tailor_here(s) and a.sew_at_counter(s,old)!="","旧的备料单不能当本次确认")
	await shot("clerk"+tag)
	_choose("more")
	_read()
	if not check_sew("询问随身现衣"): return
	await shot("coat"+tag)
	_choose("neighbour_leave")
	_read()
	check(g.panel.page=="dialog" and s.inv.items.has_all([plain,cord]) and s.day.cash==cash,"问价后先不换")
	_choose("more")
	_read()
	if not check_sew("问完还可以再谈"): return
	var quote:Dictionary=a.tailoring(s)
	s.inv.items[plain].marked=true
	_choose("neighbour_sew")
	check(s.inv.items.has_all([plain,cord]) and s.day.cash==cash,"原料刚改为自留，不能照旧换衣")
	s.inv.items[plain].erase("marked")
	s.inv.items[plain].q+=1
	check(a.sew_at_counter(s,quote)!="" and s.day.cash==cash,"换料后旧单失效")
	g.notice.hide()
	_read()
	_choose("more")
	_read()
	if not check_sew("重新过目"): return
	g._background(true)
	g.command("neighbour_sew")
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	check(s.day.cash==cash and s.inv.items.has_all([plain,cord]),"失焦不能点收")
	quote=a.tailoring(s)
	if large: _choose("neighbour_sew")
	else: hit("neighbour_sew")
	var coat:String=s.trade.current().get("coat_received","")
	check(coat!="" and s.day.cash==cash-a.STITCH_FEE and not s.inv.items.has(plain) and not s.inv.items.has(cord),"换衣，材料工钱同一次扣")
	if coat=="": return
	check(s.inv.items[coat].kind=="raincoat" and s.inv.items[coat].q==a.COAT_GRADE and s.inv.items[coat].loc=="bag","拿到裁缝做好的雨衣")
	check(s.trade.unit_offer(s.inv,coat)==0 and not a.tailor_here(s) and a.sew_at_counter(s,quote)!="","不能把同一件雨衣当场回售或重领")
	g.command("neighbour_sew")
	check(s.day.cash==cash-a.STITCH_FEE and a.progress.R==1,"换衣不冒充邮局买货")
	var copy=_restore(s)
	check(copy.trade.current().get("coat_received")==coat and not copy.local_trade.tailor_here(copy),"读档后同一人没有第二件")
	await shot("coat-taken"+tag)
	g.notice.hide()
	_read()
	_choose("dismiss")
	check(not a.tailor_here(s) and s.inv.items.has(coat),"离店仍可自用雨衣")

func check_sew(label:String)->bool:
	var ok:bool=g.panel.page=="more" and "neighbour_sew" in g.panel._active_answers.get("actions",[]) and "36 G" in g.panel._spoken
	check(ok,label+" "+g.panel.page+str(g.panel._active_answers))
	return ok

func _unclaimed()->void:
	var s=_morning("L",8)
	var row:=_goods(s,"cup")
	if not _queue(s,"L"): return
	var filler:=[]
	for loc in ["bag","shelf","store","kitchen"]:
		for i in 360:
			var uid:String=s.inv.add("screw",loc,i%100+1,"旧货行")
			if uid=="": break
			filler.append(uid)
	if not _deal(s,"L",row): return
	check(s.local_trade.progress.get("L")==1 and not s.local_trade.claimed.has("L"),"没地方搁坏收音机，保留到再见面")
	for id in filler: s.inv.remove(id)
	var a=s.local_trade
	var pending=_restore(s)
	check(not pending.local_trade.claimed.has("L") and not pending.local_trade.can_collect(pending),"收款后另存，回礼仍由本人保管")
	check(a.collect_at_counter(s)!="" and s.inv.count_kind("scrap_radio")==0,"人已走，不向空柜台拿回礼")
	_next_morning(s)
	if not _queue(s,"L",true): return
	check("neighbour_gift" in g.panel._active_answers.actions and a.can_collect(s),"没带可卖物，也能拿回上次那台坏收音机")
	await shot("take-gift")
	_choose("neighbour_gift")
	check(s.inv.count_kind("scrap_radio")==1 and a.claimed.get("L")==s.day.day,"再会时本人交货")
	g.command("neighbour_gift")
	check(not a.can_collect(s) and s.inv.count_kind("scrap_radio")==1 and a.progress.L==1,"收机不再记一笔生意")
	var copy=_restore(s)
	check(copy.local_trade.collect_at_counter(copy)!="" and copy.inv.count_kind("scrap_radio")==1,"拿到回礼再读档不复领")

func _ordinary_or_busy()->void:
	var s=_morning("R",7)
	var cloth:=_goods(s,"cloth")
	var t=s.trade
	var before:Dictionary=s.local_trade.dump()
	var occupied:={"id":"clerk","name":"邮差","kind":"water","qty":1,"min_q":1,"priority":5,"budget":105,
		"story":false,"seller":false,"offers":[],"topic":"water","line":"有水吗？","more":"送完信才顾上喝水。"}
	t.queue=[occupied]
	t.total=1
	t.vendor=false
	WalkIns._neighbours(s)
	check(t.queue==[occupied] and not t.queue[0].has("neighbour"),"另有谈话约定时，同一个人不出现两次")
	var ordinary:=WalkIns._buyer(s,"clerk","cloth")
	t.queue=[ordinary]
	check(t.open(s.day)=="","邮差今天为私事进店")
	s.feet=Vector2(524,615)
	t.start_service()
	t.greet(s)
	check(t.sell_group(s,[cloth])=="" and not s.inv.items.has(cloth) and s.local_trade.dump()==before,"邮差买私货，单位不凭空认账")
	_next_morning(s)
	_goods(s,"grain")
	if not _queue(s,"R"): return
	var balance:int=s.day.cash
	check(t.dismiss(s.day)=="" and s.day.cash==balance and s.local_trade.dump()==before,"本人进店仍能拒绝，钱货不动")
	_next_morning(s)
	check(_queue(s,"R"),"拒绝后仍有机会再谈")

func _coat_refusals()->void:
	var s=_morning("R",8)
	var uid:=_goods(s,"cloth")
	if not _queue(s,"R") or not _deal(s,"R",uid): return
	_next_morning(s)
	var low:=_goods(s,"oilskin","shelf",64)
	var high:=_goods(s,"oilskin","bag",92)
	var cord:=_goods(s,"cord")
	if not _queue(s,"R"): return
	var a=s.local_trade
	var offer:Dictionary=a.tailoring(s)
	check(low in offer.ids and high not in offer.ids,"同类普通料先用低品相的一份")
	s.day.cash=a.STITCH_FEE-1
	check(a.sew_at_counter(s,offer)!="" and s.day.cash==a.STITCH_FEE-1 and s.inv.items.has_all([low,high,cord]),"少一块工钱不收料")
	s.day.cash=80
	for i in 80:
		if s.inv.add("screw","bag",i+1,"旧货行")=="": break
	check(a.sew_at_counter(s,offer)!="" and s.day.cash==80 and not s.inv.count_kind("raincoat") and s.inv.items.has_all([low,high,cord]),"雨衣装不下，材料和钱一起退回")

# 通过翻开营业牌走到收银台。营业后保留当天先后顺序，等其他人离店再招呼街坊。
func _in_line()->void:
	var s=_morning("L",11,2)
	var t=s.trade
	var uid:=_goods(s,"cup")
	_goods(s,"bread")
	_goods(s,"water")
	var find:=func(guest):return guest.get("neighbour")=="L"
	var sign=preload("res://tests/shop_gesture.gd")
	sign.open(g)
	var position:int=t.queue.find_custom(find)
	check(s.day.shop=="open" and position>0,"营业牌开门，街坊在其他来客之后 "+str(t.queue.map(func(v):return v.id)))
	if position<1: return
	var total:int=t.queue.size()
	var cash:int=s.day.cash
	check(g.world.goal=="till","翻牌后步行到柜台")
	for i in position+1:
		for n in 240:
			if g.panel.page=="dialog": break
			g.step(1./60.)
		check(g.panel.page=="dialog" and t.serving and t.queue.size()==total-i,"递次轮到排队客人 "+str(i)+" "+g.panel.page)
		if g.panel.page!="dialog": return
		_read()
		if i<position:
			check(not s.local_trade.here(s,"L") and t.current().get("neighbour")!="L","等候的人不能越过当前来客")
			if "dismiss" in g.panel._active_answers.actions:
				_choose("dismiss")
			elif t.current().get("important",false) and "more" in g.panel._active_answers.actions:
				_choose("more")
				_read()
				_choose("conclude")
			else:
				check(false,"前一笔须保留正式谈话 "+str(g.panel._active_answers))
				return
		else:
			check(s.local_trade.here(s,"L") and t.current().id=="engineer","轮到本人才能交出")
			await shot("line-engineer")
			_choose("goods")
			if g.panel.page!="retail":
				check(false,"按排队顺序到选货")
				return
			key(KEY_RIGHT)
			key(KEY_SPACE)
			check(g.panel.sale_ids==[uid],"轮到本人看中搪瓷杯")
			var amount:int=t.unit_offer(s.inv,uid)
			key(KEY_ENTER)
			check(s.day.cash==cash+amount and s.local_trade.progress.get("L")==1 and not s.inv.items.has(uid),"店门、排队、交谈、实物、收钱连续完成")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	await process_frame
	await _in_line()
	_not_the_buyer()
	_ordinary_or_busy()
	_coat_refusals()
	for k in ["L","R","T"]: _chain(k)
	for k in ["L","R","T"]: await _sell_in_person(k,k=="T")
	await _post_takes_materials(false)
	await _post_takes_materials(true)
	await _unclaimed()
	g.panel.clear()
	g.audio.end_run()
	g.queue_free()
	await process_frame
	print("neighbour_sales %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)
