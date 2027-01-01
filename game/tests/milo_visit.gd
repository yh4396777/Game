extends "res://tests/conversation_paths_019.gd"
## 真实柜台和床头两条路径。只固定开门日、第一客的答复和排队顺序。
const Order=preload("res://shop/order_lines.gd")
const Lines=preload("res://story/pickup_lines.gd")
var suffix:=""

func _start(large:bool):
	var s=_day(3,1)
	g._apply_access({"show_keys":false,"instant":true,"quiet_motion":true,"large":large,"ink":large})
	g.world.markers=false
	suffix="-large" if large else ""
	s.flow.flags.merge({"sign":true,"mobile":true,"bag":true,"till":true,"shelf":true,"prints":true},true)
	s.inv.field.mark("open_plate",s.inv.issue(),"installed")
	s.flow.acknowledged=2
	s.trade.memories.first={"date":2,"visits":1,"last":"skipped","asked":large,"kind":"meal"}
	s.pickup.schedule(s)
	s.prepare_counter()
	g._sync(true)
	var i:int=s.trade.queue.find_custom(func(q):return q.get("scene_id","")=="raincoat")
	check(i>=0,"老丁走后，米洛来问价")
	if i<0: return
	s.trade.queue.push_front(s.trade.queue.pop_at(i))
	check(s.trade.open(s.day,s.market.orders)=="","开门")
	s.day.hour=8
	g._sync(true)
	_approach("till")
	for n in 85: g.step(1./60.)
	check(g.panel.page=="pickup_visit" and g.world.closeup.visible,"站到柜台跟米洛说话")
	return s

func _to(stage:String,n:=0)->bool:
	for step in 35:
		if g.panel.page!="pickup_visit": break
		var card=g.panel.get_child(0)
		if card.beat.stage==stage and card.beat.i==n: return true
		if card._asks: break
		key(KEY_SPACE)
	check(false,"没走到 %s-%d，停在 %s %s"%[stage,n,g.panel.page,g.panel.get_child(0).beat if g.panel.page=="pickup_visit" else g.s.feet])
	return false

func _drag(at:Vector2)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=at
	ev.global_position=at
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(ev,true)

func _hover(at:Vector2)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=at
	ev.global_position=at
	ev.relative=Vector2(4,1)
	root.push_input(ev,true)

func _pad(button:JoyButton)->void:
	var event:=InputEventJoypadButton.new()
	event.button_index=button
	for down in [true,false]:
		event.pressed=down
		root.push_input(event,true)

func _backward()->void:
	var ev:=InputEventKey.new()
	ev.keycode=KEY_TAB
	ev.shift_pressed=true
	for down in [true,false]:
		ev.pressed=down
		root.push_input(ev,true)

func _rows(card,expected:Array)->void:
	var lines:Array=card._printed.lines
	check(lines.size()==expected.size(),"实物行数 "+str(expected)+" "+str(lines.size()))
	if lines.size()!=expected.size() or lines.is_empty(): return
	var stage:String=card.beat.stage
	var serial:int=card._serial
	var path:Array=card.path.duplicate()
	var visitor=card._gloss
	var place:Transform2D=card._projection()
	for j in lines.size():
		var mark:Dictionary=lines[j]
		var at:Vector2=place*card._printed.center(j)
		_hover(at)
		check(mark.zh==expected[j] and visitor.line==expected[j] and visitor.accessibility_name==expected[j],"原字 "+str(mark.text)+" "+visitor.line)
		check(visitor.visible and not visitor.get_rect().has_point(at) and not visitor.get_rect().intersects(card._speech.get_rect()),"译文避开原字和字幕 "+str(mark.text))
		for k in range(j):
			var other:Dictionary=lines[k]
			# 还原到行自身的纸面坐标。屏幕外接矩形会把斜纸两行的空隙也算成字。
			var footprint:Rect2=mark.place.affine_inverse()*other.place*other.rect
			check(not mark.rect.intersects(footprint),"实物字不重叠 "+str(mark.text)+" "+str(other.text)+" "+str(mark.rect)+" "+str(footprint))
	_hover(Vector2(55,73))
	check(visitor.line=="" and not visitor.visible,"移出纸面译文全收")
	for j in lines.size():
		key(KEY_TAB if j%2 else KEY_T)
		check(visitor.index==j and visitor.line==expected[j],"键盘逐行 "+expected[j])
	_pad(JOY_BUTTON_Y)
	check(visitor.index==0 and visitor.line==expected.front(),"手柄逐行")
	_backward()
	check(visitor.index==lines.size()-1 and visitor.line==expected.back(),"反向逐行")
	check(card.beat.stage==stage and card._serial==serial and card.path==path,"读原件不替答")
	_hover(Vector2(45,74))

func _meeting(large:bool)->void:
	var s=_start(large)
	if not s or not _to("start"): return
	await shot("counter"+suffix)
	check(not s.pickup.photograph(s),"不能在柜台偷按拍照")
	var before:int=s.day.cash
	check(s.pickup.resolve(s,"raincoat","ordered")!="" and before==s.day.cash,"没谈价不能收定金")
	if large: key(KEY_ENTER)
	else: hit("respond/count")
	if not _to("berth"): return
	check(("老丁说" in g.panel.get_child(0).beat.row[2])==large,"只提亲耳听到的话")
	if not _to("berth",5): return
	hit("respond/"+("thumb" if large else "sleeve"))
	if not _to("seven",4): return
	await shot("book"+suffix)
	var face=g.panel.get_child(0)
	var front:=["西岸康复院","义肢科　训练记录","米洛","右手　2082 年"]
	_rows(face,front)
	click(face._book._page.pivot,MOUSE_BUTTON_WHEEL_UP)
	check(face._book._page.near and face.beat.stage=="seven","未说好前只能凑近看封面")
	click(face._book._page.pivot)
	check(not face._book._page.back and face.beat.stage=="seven","封面挡住下一句")
	_rows(face,front)
	key(KEY_TAB)
	await shot("milo-front"+suffix)
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	check(not face._book._page.near and not face._gloss.visible,"缩回封面清除译文")
	if large:
		hit("respond/recall")
	else:
		hit("respond/fetch")
		check(not g.panel.visible and not s.trade.serving and s.pickup.at_counter(s).get("stage")=="fetch","让米洛等一会儿")
		key(KEY_E)
		if not _to("fetch"): return
		hit("respond/pictured")
		check(not g.panel.visible and not s.pickup.at_counter(s).pictured,"没取到画，不能凭空亮出手机")
		check(_saved_stage(s,"fetch"),"等候上楼时可续玩")
		_approach("family_print")
		check(s.level==2 and g.panel.page=="family_print","从柜台走到床头，仍有米洛等候")
		if g.panel.page!="family_print": return
		var notes=g.panel.get_child(0)
		check(not notes._snap.visible,"住院单正面不能拍")
		notes._take()
		check(not s.pickup.at_counter(s).pictured,"必须翻面")
		key(KEY_SPACE)
		check(notes._snap.visible and notes._paper.back,"翻到背面能拍")
		await shot("old-drawing")
		hit("snap_notes")
		check(notes._comparison.visible and s.pickup.at_counter(s).pictured and not s.pickup.photograph(s),"拍照只成功一次")
		await shot("taken")
		key(KEY_ESCAPE)
		check(not notes._comparison.visible and notes._paper.back,"收起手机还能看纸")
		key(KEY_ESCAPE)
		check(_saved_stage(s,"pictured"),"拍照下楼前可续玩")
		check(not notes._home.photo_lifted,"住院单放回原处")
		_approach("till")
		if not _to("pictured"): return
		key(KEY_BACKSPACE)
		check(s.pickup.at_counter(s).pictured,"回看不会抹掉已拍的照片")
	if not _to("lamps",1): return
	var card=g.panel.get_child(0)
	var book=card._book
	var center:Vector2=book._page.pivot
	check(card._direct and g.panel._choices.is_empty(),"手册翻页不再给同一动作的答句")
	_pointer(center,true)
	_drag(center-Vector2(48,7))
	check(book.busy(),"按住手册")
	key(KEY_T)
	key(KEY_1)
	check(not card._gloss.visible and card.beat.stage=="lamps","抬起手册不能透读或替答")
	g._background(true)
	g._background(false)
	check(not book.busy() and not book._page.back and card.beat.stage=="lamps","失焦松手，手册还扣着")
	_pointer(center-Vector2(48,7),false)
	if large: key(KEY_ENTER)
	else:
		_pointer(center,true)
		_drag(center-Vector2(266,9))
		_pointer(center-Vector2(266,9),false)
	if not _to("drawing"): return
	check(book._page.back and book._slip.visible and book._compare!=large,"翻开手册，未挪开票")
	await shot("compare"+suffix)
	var stamps:=["西岸　2082 年"]
	if not large: stamps.append("东岸　2083 年")
	_rows(card,stamps)
	_hover(book._slip.position)
	check(not card._gloss.visible,"票上不浮现下面的字")
	var pin:Vector2=book._sheet()*book.COVER.get_center()
	click(pin,MOUSE_BUTTON_WHEEL_UP)
	check(book._page.near and book._slip.position.distance_to(book._sheet()*book.COVER.get_center())<.05 and book._slip.scale.x>1.2,"领货票和底下那张纸一起放大")
	_rows(card,stamps)
	key(KEY_T)
	await shot("milo-stamp"+suffix)
	key(KEY_Z)
	if not large:
		click(book.PHONE,MOUSE_BUTTON_WHEEL_UP)
		check(book._enlarged=="phone" and not book._page.near,"只放大对照照片")
		_rows(card,stamps)
		_hover(card._printed.center(1))
		await shot("milo-phone")
		click(book.PHONE,MOUSE_BUTTON_WHEEL_DOWN)
	check(card.beat.stage=="drawing" and card.beat.i==0,"查看纸上的字不会提前敲笔")
	if not _to("drawing",1): return
	if large: hit("respond/metal")
	else:
		var tip:Vector2=book.BENCH-Vector2(24,3)
		_pointer(tip,true)
		_drag(tip+Vector2(-56,12))
		_pointer(tip+Vector2(-56,12),false)
		check(not book.busy() and book._tail==book.BENCH and card.beat.stage=="drawing","笔没敲到，放回原处")
		_pointer(tip,true)
		_drag(tip+book.LEDGE-book.BENCH)
		_pointer(tip+book.LEDGE-book.BENCH,false)
	if not _to("metal"): return
	check(book._tail==book.LEDGE,"铅笔落到收银机包角")
	await shot("tap"+suffix)
	hit("respond/wood")
	if not _to("wood"): return
	var at:Vector2=book._slip.position
	check(g.panel._choices.is_empty() and card._direct,"不重复放挪票按钮")
	var stamp:Vector2=card._printed.center(0)
	_pointer(at,true)
	_drag(stamp)
	key(KEY_T)
	check(not card._gloss.visible and book._covered(stamp) and book.lettering().lines.size()==stamps.size()-1,"实票盖住章时不读背后的字")
	g._background(true)
	g._background(false)
	_pointer(stamp,false)
	check(book._slip.position==at and not book.busy() and card.beat.stage=="wood","失焦归还票据")
	_pointer(at,true)
	_drag(at+Vector2(47,15))
	check(book.busy() and book._slip.position.x>at.x,"票跟着手走")
	_pointer(at+Vector2(47,15),false)
	check(book._slip.position==at and card.beat.stage=="wood","没拉开，票回原处")
	_pointer(at,true)
	_drag(at+Vector2(250,16))
	key(KEY_ESCAPE)
	_pointer(at+Vector2(250,16),false)
	check(g.panel.visible and book._slip.position==at and card.beat.stage=="wood","取消不揭开")
	key(KEY_ESCAPE)
	check(not g.panel.visible,"留在柜台")
	check(_saved_stage(s,"wood"),"领货票遮住半页时可续玩")
	key(KEY_E)
	if not _to("wood"): return
	await shot("covered"+suffix)
	if large: key(KEY_ENTER)
	else:
		_pointer(at,true)
		_drag(at+Vector2(251,8))
		_pointer(at+Vector2(251,8),false)
	if not _to("float"): return
	check(not g.panel.get_child(0)._book._slip.visible,"红漂露出")
	await shot("revealed"+suffix)
	if not _to("float",4): return
	hit("respond/loop")
	if not _to("loop",6): return
	hit("respond/coffee")
	hit("respond/bread")
	if not _to("terms"): return
	await shot("terms"+suffix)
	hit("respond/deposit")
	key(KEY_ESCAPE)
	check(s.day.cash==before and not s.market.orders.has("milo"),"收定金前可以改主意")
	if not _to("terms"): return
	if large:
		hit("respond/pass")
		hit("respond/@declined")
		check(s.pickup.coffee=="declined" and not s.market.orders.has("milo") and s.day.cash==before,"拒单不收钱，米洛仍然查单")
	else:
		hit("respond/deposit")
		hit("respond/@ordered")
		check(s.pickup.coffee=="ordered" and s.day.cash==before+100 and s.market.orders.milo.total==360 and s.market.orders.milo.due==4,"三袋，收100，明天补260")
	if g.panel.visible: key(KEY_ESCAPE)
	_approach("family_print")
	check(g.panel.page=="family_print","之后还可以看住院单")
	if g.panel.page!="family_print": return
	key(KEY_SPACE)
	hit("compare_notes")
	check(g.panel.get_child(0)._comparison.visible,"重新拿原件与米洛的画比照")
	if large: key(KEY_T)
	await shot("revisit"+suffix)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)

	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	if not large:
		for path in ["refund","debt"]:
			var clone=Session.new()
			check(clone.restore(snapshot.duplicate(true)),"定金收好后可续玩")
			if clone.pickup.coffee!="ordered": continue
			if _dispatch(clone,path):
				var line:String=Lines.scene(clone,"shipmates").start[0][2]
				check(("没退" in line)==(path=="debt"),"欠款没有抹掉 "+line)
		if not _dispatch(s,"kept"): return
	if not _next_day(s): return
	var slot:int=s.trade.queue.find_custom(func(row):return row.get("scene_id")=="shipmates")
	check(slot>=0,"米洛回来送磅单")
	if slot<0: return
	s.trade.queue.push_front(s.trade.queue.pop_at(slot))
	check(s.trade.open(s.day,s.market.orders)=="","回访那天开门")
	g._sync(true)
	_approach("till")
	if not _to("start"): return
	var greeting:String=g.panel.get_child(0).beat.row[2]
	check(("别家" in greeting) if large else ("一班一袋" in greeting),"没订咖啡的人不谈交货")
	if not _to("start",1): return
	await shot("weigh"+suffix)
	var weight=g.panel.get_child(0)
	var cargo:=["七号仓","船名","黎明四号","货物","废铜","总重","3.5 吨"]
	_rows(weight,cargo)
	click(weight._printed.center(4))
	key(KEY_Z)
	check(weight._book._enlarged=="weigh" and weight.beat.i==1,"单据不穿透听下去")
	_rows(weight,cargo)
	_hover(weight._printed.center(4))
	await shot("cargo"+suffix)
	key(KEY_Z)
	if not _to("start",3): return
	key(KEY_1)
	if not _to("road"): return
	check("晾衣巷" in g.panel.get_child(0).beat.row[2],"还没见移交签，只能先找到衣裳")
	for i in 3: key(KEY_SPACE)
	check(s.pickup.returned_on==s.day.day,"过磅联带回来了")

func _saved_stage(s,stage:String)->bool:
	var restored=Session.new()
	return restored.restore(JSON.parse_string(JSON.stringify(s.dump()))) and restored.pickup.at_counter(restored).get("stage")==stage

func _next_day(s)->bool:
	for i in 6:
		if s.day.shop!="open": break
		if s.trade.current().get("scene_id")=="peaches":
			s.trade.start_service()
			s.pickup.resolve(s,"peaches","shop")
			s.trade.dismiss(s.day)
		elif s.trade.current().get("id")=="rain":
			s.trade.start_service()
			check(s.trade.answer_rain(s.day,0)=="" and s.trade.conclude(s.day)=="","邱平仍单独来店")
		else: s.trade.early_close(s.day)
	s.flow.close(s)
	s.flow.ack(s)
	var why:String=s.close_day()
	check(why=="","次晨 "+why+" "+str(s.trade.current().get("id")))
	return why==""

func _dispatch(s,path:String)->bool:
	if not _next_day(s): return false
	check(s.trade.open(s.day,s.market.orders)=="","取货当天开门")
	s.trade.early_close(s.day)
	check(s.trade.current().get("pickup")=="milo","接待预约取货的米洛")
	if s.trade.current().get("pickup")!="milo": return false
	s.trade.start_service()
	var selection:={}
	if path=="kept":
		for i in 3:
			var id:String=s.inv.add("coffee","shelf",74,"检货")
			check(Order.choose(s.inv,s.market.orders.milo,selection,0,id)=="","选第 %d 袋咖啡"%(i+1))
	elif path=="debt":
		s.day.post(46-s.day.cash,"采购","补货")
	var cash:int=s.day.cash
	check(s.market.submit(s,"milo",selection,path!="kept")=="","预约当面交货 "+path)
	check(s.day.cash==cash+260 if path=="kept" else s.day.cash==maxi(0,cash-100),"只收尾款或退实际可退款")
	check(s.market.submit(s,"milo",selection,true)!="","不能重复退订")
	return true

func _bid(outcome:String,large:bool)->void:
	var s=_day(17,7)
	g._apply_access({"show_keys":false,"instant":true,"quiet_motion":true,"large":large,"ink":large})
	g.world.markers=false
	s.flow.flags.merge({"sign":true,"mobile":true,"bag":true,"till":true,"shelf":true},true)
	s.flow.acknowledged=16
	s.inv.field.mark("open_plate",s.inv.issue(),"installed")
	s.pickup.call_on=16
	s.pickup.learned=true
	var owned:=outcome!="absent"
	if owned:
		s.water_book.reel=s.inv.add(s.water_book.REEL,"shelf",78,s.water_book.ORIGIN)
		check(s.water_book.has_reel(s),"原带在铺里")
	s.pickup.schedule(s)
	s.prepare_counter()
	var i:int=s.trade.queue.find_custom(func(q): return q.get("scene_id","")=="offer")
	check(i>=0,"安德烈来问原带")
	if i<0: return
	s.trade.queue.push_front(s.trade.queue.pop_at(i))
	check(s.trade.open(s.day,s.market.orders)=="","开门等安德烈")
	s.day.hour=8
	g._sync(true)
	_approach("till")
	if not _to("start",9): return
	hit("respond/quote")
	if not _to("quote"): return
	var card=g.panel.get_child(0)
	var leaf=card._offer
	var start:Vector2=leaf.pivot
	var initial:int=s.day.cash
	var original:String=s.water_book.reel
	var path:Array=card.path.duplicate()
	var rect:=Rect2(Vector2.ZERO,leaf.dimensions)
	check(not leaf.back and card._direct and g.panel._choices.is_empty(),"翻面只看纸")
	var front:=["声音素材收购单","地方声音馆","第十一卷","感官记录原带","一盘","现付","现付 4,800 G"]
	var back:=["分发清单","南岸","三家康复院","新兵营","东、西两岸","晴天版","雨声另存"]
	for ink in card._offer_inks:
		for line in ink.lines:
			check(rect.grow(-38).encloses(line.place*line.rect),"报价条目不压纸边 "+line.text)
	if outcome!="absent":
		_rows(card,front)
		await shot("bid-front-"+outcome)
		click(start,MOUSE_BUTTON_WHEEL_UP)
		_rows(card,front)
		_hover(card._projection()*card._printed.center(6))
		await shot("bid-price-"+outcome)
		check(card._offer.near and card._gloss.visible,"放大后价格译文")
		_pointer(start,true)
		_drag(start+Vector2(249,14))
		key(KEY_ENTER)
		key(KEY_2)
		key(KEY_T)
		check(leaf._moving() and not leaf.back and not card._gloss.visible and card.path==path,"松手前不偷读，不替答")
		key(KEY_ESCAPE)
		_pointer(start,false)
		check(g.panel.visible and card.beat.stage=="quote" and not leaf._moving(),"取消还在报价前")
		leaf._stilled=false
		key(KEY_R)
		check(leaf._moving(),"键盘翻页尚未落稳")
		g._background(true)
		g._background(false)
		leaf._stilled=true
		check(not leaf._moving() and not leaf.back and card.path==path,"失焦中断翻页")
		_pointer(start,true)
		_drag(start+Vector2(72,-28))
		_pointer(start+Vector2(72,-28),false)
		check(card.path==path and not leaf.back,"拖得不够就退回本页")
		_pointer(start,true)
		_drag(start-Vector2(288,14))
		_pointer(start-Vector2(288,14),false)
	else: _pad(JOY_BUTTON_A)
	if not _to("reverse"): return
	check(leaf.back and card.path.size()==path.size()+1,"实际翻稳才读去向")
	if outcome!="absent":
		_rows(card,back)
		_hover(card._projection()*card._printed.center(4))
		await shot("bid-distribution-"+outcome)
		key(KEY_R)
		check(not leaf.back and card.path==path and not card._gloss.visible,"反翻报价不接受价格")
		key(KEY_SPACE)
		check(leaf.back and card.beat.stage=="reverse","再翻只推进一句")
	if not _to("terms"): return
	hit("respond/bid")
	if not _to("bid"): return
	key(KEY_R)
	if not _to("terms"): return
	check(initial==s.day.cash and s.water_book.has_reel(s)==owned and s.pickup.offer=="","复看报价不扣带、不入账")
	if outcome=="sold":
		hit("respond/sell")
		if not _to("sell"): return
		check("管不着" in card._speech.text and "4,800 G" in g.panel._choices[1].accessibility_name,"签前保留后果与价钱")
		var commit:Vector2=g.panel._choices[1].get_global_rect().get_center()
		_pointer(start,true)
		_drag(commit+Vector2(245,0))
		key(KEY_2)
		_pointer(commit+Vector2(245,0),false)
		check(s.day.cash==initial and s.water_book.has_reel(s) and card.beat.stage=="sell" and not card._offer.back,"翻页松在成交答话上也不能成交")
		_rows(card,front)
		await shot("bid-confirm")
		click(start,MOUSE_BUTTON_RIGHT)
		check(card.beat.stage=="terms" and s.water_book.has_reel(s),"确认可以反悔")
		hit("respond/sell")
		hit("respond/@sold")
		g.command("visit_done/sold")
		check(s.day.cash==initial+4800 and not s.inv.items.has(original) and s.water_book.sold,"收款一次，交出原件")
	elif outcome=="kept":
		hit("respond/keep")
		if not _to("keep",1): return
		hit("respond/@kept")
		check(s.day.cash==initial and s.water_book.has_reel(s) and s.inv.items.has(original),"拒绝保留原件")
	else:
		hit("respond/absent")
		hit("respond/@absent")
		check(s.day.cash==initial and not s.water_book.sold,"无原带无收款")
	check(s.pickup.offer==outcome,"安德烈来访 "+outcome)

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	await process_frame
	await _meeting(false)
	await _meeting(true)
	await _bid("sold",false)
	await _bid("kept",true)
	await _bid("absent",false)
	g.panel.clear()
	g.audio.end_run()
	g.queue_free()
	await process_frame
	print("milo_visit %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)
