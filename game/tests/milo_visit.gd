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
		hit("back")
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
	_pointer(center,true)
	_drag(center-Vector2(48,7))
	check(book.busy(),"按住手册")
	g._background(true)
	g._background(false)
	check(not book.busy() and not book._page.back and card.beat.stage=="lamps","失焦松手，手册还扣着")
	_pointer(center-Vector2(48,7),false)
	if large: key(KEY_ENTER)
	else: click(center)
	if not _to("drawing"): return
	check(book._page.back and book._slip.visible and book._compare!=large,"翻开手册，未挪开票")
	await shot("compare"+suffix)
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
	hit("back")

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

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	await process_frame
	await _meeting(false)
	await _meeting(true)
	g.panel.clear()
	g.audio.end_run()
	g.queue_free()
	await process_frame
	print("milo_visit %d checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)
