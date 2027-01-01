extends "res://tests/phone_016.gd"
## Input replay. Start from controlled mornings, use real generated visitors and
## move the selected visit to the head of the line to avoid unrelated sales.
const Journal=preload("res://ui/journal.gd")
const Trade=preload("res://shop/trade.gd")
const KeyMap=preload("res://ui/keymap.gd")
const Session=preload("res://core/session.gd")
const WalkIns=preload("res://shop/walk_ins.gd")

func _day(date:int,rank:=7):
	g.panel.clear()
	g._freeze(false)
	g.command("new")
	g.panel.instant=true
	g.panel.quiet_motion=true
	var s=g.s
	s.draw_seed=23
	s.flow.stage="trading"
	s.flow.rank=rank
	s.inv.opening_kit=false
	s.day.day=date
	s.day.cash=800
	s.level=1
	s.feet=Vector2(624,615)
	s.market.flags.shop_rank=rank
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	g._sync(true)
	g.focus_lost=false
	g.paused=false
	g.notice.hide()
	g.countdown=0.
	g.voice.quiet=0.
	g.world.goal=""
	return s

func _restore(s):
	var clone=Session.new()
	check(clone.restore(JSON.parse_string(JSON.stringify(s.dump()))),"restore D%d"%s.day.day)
	return clone

func _read() -> void:
	for i in 16:
		if g.panel._responses and (not g.panel._flow or not g.panel._flow.reading): return
		key(KEY_ENTER)
	check(false,"no replies on "+g.panel.page)

func _choose(action:String) -> void:
	var idx:int=g.panel._active_answers.get("actions",[]).find(action)
	check(idx>=0,"missing reply %s in %s %s"%[action,g.panel.page,g.panel._active_answers])
	if idx>=0: key(KEY_1+idx)

func _approach(place:String) -> void:
	g.world.request(place)
	for i in 1200:
		g.step(1./60.)
		if g.world.goal=="": break
	check(g.world.goal=="","walk to "+place)

func _open(target:String) -> bool:
	var s=g.s
	var found:=false
	var requested:=func(v):return v.get("topic","")==target if target in ["strike","water","number"] else v.id==target
	for seed in range(1,181):
		var t=Trade.new()
		t.generate(s.day,seed,s.market.flags,s.market.orders)
		if target=="first": t.teach()
		s.trade=t
		s.draw_seed=seed
		s.prepare_counter()
		if t.queue.find_custom(requested)<0: continue
		found=true
		break
	check(found,"no generated visit D%d %s"%[s.day.day,target])
	if not found: return false
	preload("res://tests/shop_gesture.gd").open(g)
	check(s.day.shop=="open" and not g.panel.visible,"open the shop for "+target)
	# Only move the test subject after opening has matched the final stock.
	var at:int=s.trade.queue.find_custom(requested)
	check(at>=0,"target in final queue "+target)
	if at<0: return false
	s.trade.queue.push_front(s.trade.queue.pop_at(at))
	return s.day.shop=="open"

func _till() -> bool:
	_approach("till")
	check(g.panel.page=="dialog" and g.s.trade.serving,"start dialogue at counter "+g.panel.page)
	if g.panel.page!="dialog": return false
	_read()
	return true

func _replay() -> void:
	var s=g.s
	var guest:Dictionary=s.trade.current()
	var before:=[guest.budget,s.day.cash,s.day.log.size(),s.inv.owned().size(),s.trade.clues.duplicate(),s.trade.rain_reply,s.trade.worker_heard]
	_choose("repeat_line")
	_read()
	check(g.panel.page=="dialog" and s.trade.current()==guest and g.panel._spoken==guest.line,"replay last request "+guest.id)
	check(before==[guest.budget,s.day.cash,s.day.log.size(),s.inv.owned().size(),s.trade.clues,s.trade.rain_reply,s.trade.worker_heard],"replay has no side effects "+guest.id)

func _book():
	key(KEY_J)
	check(g.panel.page=="bulletin","J opens current news")
	hit("journal")
	for node in g.panel.card.get_children():
		if node is Journal: return node
	check(false,"open journal via bulletin")
	return null

func _entry(book,title:String) -> String:
	for row in book.records:
		if row.title==title: return row.body
	return ""

func _visible_cue() -> String:
	var cue:=""
	for node in g.panel._flow.get_children():
		if node is Label and node.is_visible_in_tree(): cue+=node.text.replace("\n","")
	return cue

func _messages() -> void:
	var first=_day(1,1)
	key(KEY_P)
	hit("page/mail")
	check(not on_screen("听说你开店了") and not first.flow.flags.has("reply"),"no early AM01")
	for answer in 3:
		var s=_day(2,1)
		key(KEY_P)
		hit("page/mail")
		check(on_screen("听说你开店了") and not on_screen("听说你准备开杂货铺"),"only AM01")
		hit("draft_sms/%d"%answer)
		check(not s.flow.flags.has("reply"),"选中还没发出")
		hit("sms/%d"%answer)
		var f:Dictionary=s.flow.flags
		check(f.get("reply")==answer and not f.get("asked_port",true) and not f.has("port"),"reply without registration %d"%answer)
		var before:int=s.day.log.size()
		g.command("sms/%d"%((answer+1)%3))
		check(f.get("reply")==answer and s.day.log.size()==before,"no changing or repeating SMS")
		hit("ask_port")
		check(on_screen("682-3017") and not f.has("port"),"learn number before dialing")
		if answer==2: await shot("messages")
		hit("register_port/6823017")
		check(f.has("port") and s.shop_level()==1 and on_screen(s.trade.LEVELS[2]) and not on_screen("Lv.2"),"register without unlocking")
		g.panel.clear()
		key(KEY_P)
		hit("page/mail")
		check(on_screen(s.flow.AMOS[answer]),"read chosen reply in saved thread")
		g.panel.clear()
		var book=_book()
		if not book: return
		var note:=_entry(book,"阿莫斯")
		check("682-3017" in note and s.flow.AMOS[answer] in note and "拨过" in _entry(book,"港口供货人"),"journal separates dialing and reply")
		var saved=_restore(s)
		check(saved.flow.flags.get("reply")==answer and saved.flow.flags.has("port") and saved.flow.flags.get("asked_port",false),"persist AM01")

func _rain() -> void:
	for answer in 3:
		var s=_day(4)
		g.panel.large_type=answer==2
		if not _open("rain") or not _till(): return
		check(s.trade.current().name in _visible_cue() and "老雷" in _visible_cue(),"name and greeting remain above replies")
		check(g.panel._slip.position.y>=496,"reply strip below countertop")
		for button in g.panel._flow._buttons:
			check(button.get_rect().end.y<=g.panel._flow.size.y,"all four rain responses fit")
		if answer==2: await shot("rain-large")
		_replay()
		g.command("dismiss")
		check(s.trade.current().id=="rain" and s.trade.rain_reply<0,"no skipping rain")
		_choose("rain_answer/%d"%answer)
		_read()
		check(["望风","脾气臭","长话短说"][answer] in g.panel._spoken,"the stranger answers the question before offering a clue")
		check(s.trade.rain_reply==answer and s.trade.rain_return==8 and "黑市" in g.panel._spoken,"D4 rain clue %d"%answer)
		check("地下黑市问问" in _visible_cue(),"complete clue remains above replies")
		g.command("rain_answer/%d"%((answer+1)%3))
		check(s.trade.rain_reply==answer,"one rain answer only")
		if answer==1: await shot("rain")
		_choose("conclude")
		check(not s.trade.serving,"end rain")
		var book=_book()
		if not book: return
		check(s.trade.RAIN_REPLIES[answer] in _entry(book,"黑雨衣"),"journal remembers selected answer")
		var saved=_restore(s)
		for date in [7,8]:
			saved.day.day=date
			saved.day.shop="fresh"
			saved.market.morning(saved)
			saved.trade.generate(saved.day,saved.draw_seed,saved.market.flags,saved.market.orders)
			var returning:Array=saved.trade.queue.filter(func(v):return v.id=="rain_return")
			check(returning.is_empty() if date==7 else returning.size()==1 and saved.trade.RAIN_MEMORY[answer] in returning[0].line,"rain return D%d choice %d"%[date,answer])
	g.panel.large_type=false

func _family() -> void:
	for accept in [false,true]:
		var s=_day(3)
		g._apply_access({"speaker":false,"quiet_motion":true,"instant":true} if not accept else {"quiet_motion":true,"instant":true})
		if not _open("dockworker") or not _till(): return
		check((s.trade.current().name in _visible_cue())==accept,"honor saved hidden name and show default name")
		_replay()
		check(not s.trade.worker_heard and not s.market.orders.has("worker"),"only hears family after asking")
		if not accept:
			_choose("dismiss")
			check(not s.trade.worker_heard and not s.market.orders.has("worker") and not s.trade.serving,"skip loses family branch")
			continue
		_choose("more")
		_read()
		check(s.trade.worker_heard and not s.market.orders.has("worker") and "5 G" in g.panel._spoken and "「" not in g.panel._spoken,"the guest states his own budget, no promise yet")
		await shot("family")
		check("worker_order" not in g.panel._active_answers.actions,"first meeting introduces the family, even at a high shop level")
		_choose("dismiss")
		var prior:Dictionary=s.trade.memories.dockworker
		s=_day(5)
		s.trade.memories.dockworker=prior
		s.trade._worker_met=true
		s.trade.worker_heard=true
		s.inv.add("meal","bag",65,"柜里的口粮")
		_meet(s.trade._worker_visit(5,s.market.flags))
		check("热汤" in g.panel._spoken and "worker_order" not in g.panel._active_answers.actions,"he explains what happened before asking again")
		_choose("more")
		_read()
		check("早班" in g.panel._spoken,"an early shift is his reason to reserve")
		await shot("family-return")
		_choose("worker_order")
		g.command("worker_order")
		check(s.market.orders.get("worker",{}).get("due")==6 and s.day.cash==800,"family one promise due tomorrow")
		var saved=_restore(s)
		saved.day.day=6
		saved.day.shop="fresh"
		saved.market.morning(saved)
		saved.trade.generate(saved.day,saved.draw_seed,saved.market.flags,saved.market.orders)
		check(saved.trade.queue.filter(func(v):return v.get("pickup")=="worker").size()==1,"one family pickup on D6")

func _ordinary() -> void:
	for row in [[5,"water","冒泡的管道"],[16,"strike","停下的吊车"],[9,"dealer","旧货买家"]]:
		var s=_day(row[0])
		var who:String=row[1]
		if not _open(who) or not _till(): continue
		var visitor:Dictionary=s.trade.current()
		if who=="dealer": check(visitor.name=="？？？" and "？？？" in _visible_cue(),"anonymous dealer")
		if who=="strike": check(visitor.get("food",false) and visitor.budget==350,"food 350")
		if who=="water": check(visitor.water_min==60,"drinking grade")
		_replay()
		check(not s.trade.clues.has(who),"no clue before asking "+who)
		_choose("more")
		_read()
		check(s.trade.clues.get(who)==s.day.day,"hear "+who)
		_replay()
		if who=="dealer":
			check(s.trade.current().name=="旧货买家" and "旧货买家" in _visible_cue(),"identity revealed")
			var before:=JSON.stringify(s.inv.dump())
			g.voice.quiet=0.
			_choose("goods")
			check(g.panel.page=="retail" and g.notice.visible and "破烂" in g.notice.text,"dealer quip only when inspecting selection")
			await shot("dealer")
			key(KEY_ESCAPE)
			_read()
			g.notice.hide()
			g.voice.quiet=0.
			_choose("goods")
			check(not g.notice.visible and s.day.cash==800 and JSON.stringify(s.inv.dump())==before,"no repeat and no implicit sale")
			key(KEY_ESCAPE)
			_read()
		_choose("dismiss")
		check(not s.trade.serving,"dismiss "+who)
		var book=_book()
		if not book: return
		check(_entry(book,row[2])!="","journal learned "+who)

func _meet(guest:Dictionary) -> void:
	var s=g.s
	s.trade.queue=[guest]
	check(s.trade.open(s.day)=="" and s.trade.start_service()=="","start a controlled visit")
	g.show_page("dialog")
	_read()

func _tao_order() -> void:
	for phase in ["first","untested","repeat"]:
		var s=_day(16 if phase=="first" else 9,3)
		var t=s.trade
		var id:String=s.inv.add("water","bag",85,"未开封的瓶装水")
		var bottle:Dictionary=s.inv.items[id]
		bottle.quality=85.
		bottle.proof=0 if phase=="untested" else 3
		if phase!="first":
			t.memories.tao={"visits":1,"last":"sold","kind":"water","date":5,"asked":true}
			t._tao_bought=true
		_meet(t._tao(s.market.flags))
		check(s.market.offer(s,true).is_empty(),"没有听到陶叔提出预订前，不能下单")
		_choose("more")
		_read()
		if phase!="repeat":
			check("market/tao" not in g.panel._active_answers.actions and s.market.execute(s,"accept:tao")!="","初见或无合格存货不预订 "+phase)
			_choose("dismiss")
			continue
		check("market/tao" in g.panel._active_answers.actions and on_screen("上次的水挺好"),"老顾客提过预订再给留水选项")
		await shot("tao-order")
		_choose("market/tao")
		check(g.panel.page=="market" and s.market.orders.is_empty(),"核对预订前没有收款")
		key(KEY_ESCAPE)
		_read()
		check(g.panel.page=="more" and not s.market.orders.has("tao"),"先不预订，回到原话")
		_choose("market/tao")
		hit("deal/accept:tao")
		_read()
		check(s.market.orders.get("tao",{}).get("due")==11 and "说定了" in g.panel._spoken,"听完条款才收下预订，陶叔当面确认")
		_choose("dismiss")

func _clue_visits() -> void:
	var s=_day(4,3)
	s.flow.flags.lost=true
	s.flow.flags.sale_days=0
	for day in [4,8,9]:
		s.day.day=day
		s.flow.flags.sale_days=2 if day==9 else 0
		s.trade=Trade.new()
		s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
		check(s.trade.queue.any(func(v):return v.id=="rain")==bool(day==9),"丢失眼镜后，从开店经历触发黑雨衣 D%d"%day)
	for found in [false,true]:
		s=_day(12,3)
		s.market.flags.confirmed=true
		s.harbor.driver_found=found
		s.trade=Trade.new()
		s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
		var visits:Array=s.trade.queue.filter(func(v):return v.id=="cen")
		check(visits.size()==1,"阿岑核实原件后再来")
		if visits.is_empty(): continue
		_meet(visits[0])
		check("原件" in g.panel._spoken,"压痕先交代来历")
		_choose("more")
		_read()
		check(("三楼" in g.panel._spoken)!=found and ("去南堤" in g.panel._active_answers.lines[0])!=found,"已经见过老梁，不再要求重找")
		_choose("conclude")

func _shop_talk() -> void:
	for answer in ["open","night"]:
		var s=_day(2,1)
		g.panel.large_type=answer=="night"
		_meet(s.trade._tao({}))
		check("另一份给谁？" in g.panel._active_answers.lines,"Tao mentions both meals before Vic asks")
		var ask:int=g.panel._active_answers.actions.find("more")
		if ask<0: return
		click(g.panel._choices[ask].get_global_rect().get_center())
		check(g.panel.page=="more" and on_screen("老梁") and on_screen("明天"),"Tao explains the second meal, then asks about tomorrow")
		check("market/tao" not in g.panel._active_answers.actions,"no promise before the shop can take orders")
		await shot("tao-"+answer)
		key(KEY_TAB)
		key(KEY_TAB)
		check(g.panel.page=="more" and g.panel._responses,"Tao's question survives a pack interruption")
		_choose("reply/"+answer)
		_read()
		var response:String=g.panel._spoken
		check(("下工早" if answer=="open" else "窗牌") in response and response!=g.panel._said,"Tao answers Vic instead of repeating Vic's reply")
		check(not g.panel._active_answers.actions.has("more") and not g.panel._active_answers.actions.has("reply/open"),"one question per visit")
		_choose("repeat_line")
		_read()
		check(g.panel._spoken==response and s.market.flags.reply==answer,"replay the guest's answer only")
		var place:Dictionary=g.panel.speech_position()
		g.panel.clear()
		g.panel.reopen_speech(place,g.show_page)
		check(g.panel._spoken==response and s.trade.current().answer==answer,"return to the same guest after the answer")
		_choose("dismiss")
	g.panel.large_type=false
	var starter=_day(3,1)
	_meet(starter.trade._story("dockworker","meal",5,4))
	_choose("more")
	_read()
	check("worker_order" not in g.panel._active_answers.actions,"a new shop can offer a meal without making a promise")
	_choose("goods")
	check(g.panel.page=="retail","open shop inventory")
	key(KEY_ESCAPE)
	check(g.panel.page=="more" and g.panel._responses and g.panel._active_answers.actions[g.panel._flow.focus]=="goods","cancel brings back the same question and row")
	_physical(KEY_C,true)
	check(g.panel.look.active() and not g.panel.card.visible,"按住镜头键看人，不能远程关店")
	key(KEY_ESCAPE)
	_physical(KEY_C,false)
	check(g.panel.page=="more" and g.panel._responses and g.panel.card.visible and starter.day.shop=="open","收回视线仍是原来的问题")
	_choose("dismiss")
	var visit=_day(7,3)
	var lead:=WalkIns._inquiry(visit,WalkIns.INQUIRIES[0],false)
	_meet(lead)
	check(lead.offer_label in g.panel._active_answers.lines and lead.ask_label==g.panel._active_answers.lines[0],"an inquiry leads with a question about the product")
	await shot("counter-inquiry")
	_choose("more")
	_read()
	check(g.panel._spoken==lead.more,"a question reveals its own source")
	check("booking" not in g.panel._active_answers.actions and "我记下了，有了再聊。" in g.panel._active_answers.lines,"no advance payment for an inquiry")
	_choose("dismiss")
	check(visit.market.orders.is_empty() and visit.day.cash==800,"no promise after dismissal")
	var back=_day(9,3)
	var cloth:String=back.inv.add("cloth","shelf",45,"雨巷旧柜")
	var returning:=WalkIns._inquiry(back,WalkIns.INQUIRIES[0],true)
	_meet(returning)
	back.trade.queue.append(back.trade._tao({}))
	back.trade.total=back.trade.queue.size()
	check("booking" not in g.panel._active_answers.actions and returning.offer_label in g.panel._active_answers.lines,"the returning buyer is here to buy the actual cloth")
	_choose("goods")
	check(g.panel.page=="retail" and back.inv.items.has(cloth) and back.day.cash==800 and not g.notice.visible,"no reward during selection")
	g.panel.sale_ids.assign([cloth])
	g.panel.set_meta("sale_versions",{cloth:back.trade.snapshot(back.inv,cloth)})
	g.command("sell_group")
	check(not back.inv.items.has(cloth) and back.day.cash>800 and g.notice.visible and "袖子" in g.notice.text,"buyer responds to the sale after payment")

func _journal() -> void:
	var s=_day(5)
	s.flow.flags.lost=true
	g.panel.large_type=true
	var book=_book()
	if not book: return
	var clue:=_entry(book,"丢失的墨镜")
	check("当前线索" not in clue and "地下黑市" in clue and "3,000" not in clue,"unknown asking price")
	for title in ["黑雨衣","留下的口粮","阿莫斯","港口供货人","小贩的名片","旧货买家","喝坏了肚子","冒泡的管道"]:
		check(_entry(book,title)=="","not learned "+title)
	await shot("journal")
	var before:int=s.day.log.size()
	click(book.locate.get_global_rect().get_center())
	check(book.on_map,"locate clue without travelling")
	key(KEY_ESCAPE)
	check(g.panel.page=="journal" and not book.on_map and not s.away() and s.day.log.size()==before,"Esc only closes map")
	g.panel.clear()
	s.flow.flags.seen_glasses=true
	s.flow.flags.reply=1
	s.flow.flags.asked_port=true
	s.flow.flags.port=true
	s.trade.clues.number=4
	s.trade.clues.water=5
	s.market.flags.bad_drink=5
	book=_book()
	if not book: return
	check("3,000 G" in _entry(book,"丢失的墨镜"),"known price")
	check("682-3017" in _entry(book,"小贩的名片") and "682-3017" in _entry(book,"港口供货人") and "682-3017" in _entry(book,"阿莫斯"),"keep the actual sources after calling")
	var groups:=[]
	for row in book.records:
		if groups.is_empty() or row.group!=groups.back(): groups.append(row.group)
	check(groups==["主线","支线","人物","城市"],"four journal sections in order")
	g.panel.clear()
	s.flow.flags.bought_glasses=true
	book=_book()
	if not book: return
	check("买回" in _entry(book,"丢失的墨镜") and "3,000" not in _entry(book,"丢失的墨镜"),"recovered original")
	g.panel.large_type=false

func _physical(code:Key,down:bool,repeat:=false) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=down
	ev.echo=repeat
	root.push_input(ev,true)

func _keys() -> void:
	var s=_day(8)
	_approach("board")
	check(g.panel.page=="market" and g.world.nearby()=="board","at board")
	key(KEY_ESCAPE)
	for code in [KEY_E,KEY_V]:
		if code!=KEY_E:
			KeyMap.restore({str(KEY_E):code})
			_physical(KEY_E,true)
			_physical(KEY_E,false)
			check(not g.panel.visible and KeyMap.key(KEY_E)==code,"disabled original binding")
		_physical(code,true)
		check(g.panel.page=="market" and g.panel.arg=="counter","physical use")
		key(KEY_ESCAPE)
		_physical(code,true,true)
		_physical(code,true)
		check(not g.panel.visible,"held E across window close")
		_physical(code,false)
		_physical(code,true)
		check(g.panel.page=="market","E rearmed")
		g._background(true)
		g._background(false)
		key(KEY_ESCAPE)
		_physical(code,true)
		check(g.panel.page=="market","focus changes reset held key")
		_physical(code,false)
		key(KEY_ESCAPE)
	KeyMap.restore({})
	key(KEY_TAB)
	check(g.panel.page=="pack","Tab opens inventory")
	key(KEY_TAB)
	check(not g.panel.visible,"Tab closes inventory")
	key(KEY_P)
	check(g.panel.page=="mobile","P phone")
	key(KEY_P)
	key(KEY_J)
	check(g.panel.page=="bulletin","J journal")
	key(KEY_J)
	check(not g.panel.visible,"J closes")
	s.day.shop="closed"
	s.flow.close(s)
	g.show_page("report")
	key(KEY_ESCAPE)
	key(KEY_J)
	check(g.panel.page=="report" and not s.flow.report.is_empty(),"no bypass of closing report")
	hit("ack")
	check(s.flow.report.is_empty() and g.panel.page!="report","report acknowledgement")

func _first_and_voice() -> void:
	var s=_day(2,1)
	if not _open("first"): return
	s.body.thirst=4500
	s.body.hunger=200
	s.body.illness=2
	g.notice.hide()
	g._arrival_bell=false
	g.step(.1)
	check(s.body.spoken.is_empty() and not g.notice.visible,"no commentary while first visit waiting")
	if not _till(): return
	_replay()
	g.step(.1)
	check(s.body.spoken.is_empty() and not g.notice.visible,"no commentary during conversation")
	g.command("dismiss")
	check(s.trade.current().get("id")=="first" and s.trade.serving,"first may decline sale, not skip")
	_choose("no_stock")
	check(not s.trade.serving and s.day.cash==800,"first ends without a forced sale")
	s=_day(5)
	s.body.thirst=4500
	s.body.hunger=200
	s.body.illness=2
	g.voice.quiet=2.
	g.step(.1)
	check(s.body.spoken.is_empty(),"cooldown suppresses all incidental lines")
	g.voice.quiet=0.
	key(KEY_P)
	g.step(.1)
	check(s.body.spoken.is_empty(),"no automatic commentary over phone")
	key(KEY_P)
	g.voice.walking=4.
	g.step(.1,1)
	check(g.notice.visible and "换老板" in g.notice.text and not s.market.flags.has("vic-winded"),"fatal thirst takes priority over illness, hunger and movement")
	await shot("thirst")
	var saved=_restore(s)
	check(saved.body.remark(5,saved)=="" and saved.body.spoken==s.body.spoken,"one line across save and restore")
	for invalid in [0,5.5,6,"5"]:
		var body:Dictionary=s.body.dump()
		body.spoken.thirst=invalid
		check(not saved.body.restore(body,5),"reject invalid last-spoken day %s"%str(invalid))
	s.body.consume(100,1500)
	s.body.thirst=100
	s.body.hunger=20
	check(s.body.remark(5,s)=="" and s.body.remark(6,s)==s.body.ILLNESS_LINES[2] and s.body.remark(6,s)=="","no repeated symptoms, next day illness takes priority")


func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	await process_frame
	await _messages()
	await _rain()
	await _family()
	await _ordinary()
	await _shop_talk()
	await _tao_order()
	_clue_visits()
	await _journal()
	_keys()
	await _first_and_voice()
	print("Conversation paths ",checks," checks, ",errors," failed")
	quit(int(errors!=0))
