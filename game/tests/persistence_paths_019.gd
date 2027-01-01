extends "res://tests/phone_016.gd"
## Every reader, writer, preferences file and fault fixture lives in a
## process-private directory, including the actual title and retry screens.
const Session=preload("res://core/session.gd")
const Prefs=preload("res://core/preferences.gd")
const Stock=preload("res://shop/supplies.gd")
const Food=preload("res://pack/consumables.gd")
const Lines=preload("res://shop/order_lines.gd")
var folder:="qa_persistence_%d_%d/"%[OS.get_process_id(),Time.get_ticks_usec()]
var completed:=0

func _store(name:String):
	return Store.new(folder+name)

func _write(path:String,text:String) -> void:
	check(path.begins_with("user://"+folder),"private fixture")
	if not path.begins_with("user://"+folder): return
	var out:=FileAccess.open(path,FileAccess.WRITE)
	out.store_string(text)
	out.close()

func _envelope(payload:Dictionary) -> String:
	var serialized:=JSON.stringify(payload,"",true,true)
	return JSON.stringify({"payload":serialized,"digest":serialized.sha256_text()})

func _open_game(name:String,fresh:=true) -> void:
	g=Main.new()
	g.sandbox=fresh
	g.saves=_store(name)
	g._preferences=Prefs.new("user://"+folder+"settings.json")
	root.add_child(g)
	g.set_process(false)
	g.sandbox=false
	if fresh: g.command("new")
	g.panel.quiet_motion=true
	g.panel.instant=true
	g.focus_lost=false
	await process_frame

func _interrupt() -> void:
	# Drop the entire scene without the normal final save.
	g.sandbox=true
	g.queue_free()
	await process_frame

func _morning(s,date:int) -> void:
	s.draw_seed=93
	s.flow.stage="trading"
	s.flow.rank=3
	s.inv.opening_kit=false
	s.inv.upgrade_bag()
	s.inv.upgrade_bag()
	s.day.day=date
	s.day.cash=3000
	s.level=1
	s.feet=Vector2(1176,615)
	s.market.flags.shop_rank=s.flow.rank
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)

func _read(name:String):
	var reader=_store(name)
	var data:Dictionary=reader.load_latest()
	var copy=Session.new()
	check(not data.is_empty() and reader.warning=="" and copy.restore(data),"fresh reader "+name+" "+reader.warning)
	return copy

func _dialogue() -> void:
	await _open_game("speech")
	var s=g.s
	_morning(s,4)
	g._sync(true)
	g.show_page("mail")
	g.command("draft_sms/1")
	g.command("sms/1")
	g.command("ask_port")
	g.command("register_port/6823017")
	var contacts=_read("speech")
	check(contacts.flow.flags.has_all(["reply","asked_port","port"]),"SMS thread and number committed before leaving phone")
	var rain:int=s.trade.queue.find_custom(func(guest):return guest.id=="rain")
	check(rain>=0,"D4 generated rain guest")
	if rain>0: s.trade.queue.push_front(s.trade.queue.pop_at(rain))
	preload("res://tests/shop_gesture.gd").open(g)
	g.world.request("till")
	for i in 1200:
		g.step(1./60.)
		if g.world.goal=="": break
	check(s.trade.current().get("id")=="rain" and s.trade.serving,"D4 scheduled visitor")
	var quote:Dictionary=s.trade.current()
	var visit:String=s.trade.visit_key()
	g.panel._responses_view()
	g.command("rain_answer/1")
	var raw:Dictionary=_store("speech").load_latest()
	check(raw.get("reading",{}).get("page")=="more" and raw.trade.rain_reply==1,"reply and bookmark saved together")
	var count:int=s.day.log.size()
	g.command("rain_answer/2")
	check(s.trade.rain_reply==1 and s.day.log.size()==count,"one clue per visit")
	# Corrupt the next publication and reopen the healthy speaking turn.
	g.checkpoint()
	var damaged:String=g.saves.prefix+str(g.saves.sequence%2)+".json"
	_write(damaged,"{")
	await _interrupt()
	await _open_game("speech",false)
	check(g.opening.visible and g._has_resume and g.saves.can_repair(),"recoverable older turn")
	g._title_action("resume")
	check(g.panel.page=="save_error" and FileAccess.get_file_as_string(damaged)=="{","launch warns before moving damage")
	g.command("retry")
	check(g.panel.page=="more" and not g.paused and g.s.trade.visit_key()==visit,"repair reopens saved conversation instead of generic pause")
	check(g.s.trade.rain_reply==1 and g.s.trade.rain_return==8 and g.s.day.log.size()==count,"clue and callback deduplicated")
	check(g.s.trade.current().budget==quote.budget and g.s.trade.current().kind==quote.kind,"fixed quote preserved")
	var repaired:Dictionary=_store("speech").load_latest()
	check(repaired.get("reading",{}).get("page")=="more","repair does not erase UI progress")
	if g.panel.page=="more": g.panel._responses_view()
	g.command("conclude")
	var next=_read("speech")
	check(next.trade.visit_key()!=visit and next.trade.rain_reply==1 and next.trade.rain_return==8,"visitor advances once")
	await _interrupt()
	completed+=1

func _batch(s) -> Array:
	var f=s.facilities
	check(f.buy(s,"purifier")=="","blueprint")
	var materials:=[]
	for kind in f.PLANS.purifier[3]:
		for n in f.PLANS.purifier[3][kind]: materials.append(s.inv.add(kind,"bag",50,"材料"))
	check(f.place(s,"purifier",materials,1164,1,1,false)=="","install")
	var ids:=[]
	for kind in ["raw","raw","energy"]: ids.append(s.inv.add(kind,"bag",60,"蒸馏用"))
	check(f.start(s,"unit_1","distill",ids)=="" and f.start(s,"unit_1","distill",ids)!="","materials debited once")
	return ids

func _night() -> void:
	await _open_game("night")
	var s=g.s
	_morning(s,16)
	g._sync(true)
	var coffee:=[]
	for i in 3: coffee.append(s.inv.add("coffee","shelf",60,"街坊留货"))
	g.show_page("market","offer")
	g.command("deal/accept:coffee")
	g.command("deal/accept:coffee")
	check(_read("night").day.cash==3100 and s.day.cash==3100,"deposit exactly once")
	g.show_page("market","tags:coffee:0:0")
	g.command("order_item/"+coffee[0])
	var held=_read("night")
	check(Lines.has_tag(held.inv.items[coffee[0]],"coffee"),"wall tag immediately saved")
	g.panel.sale_ids.append(coffee[0])
	g.panel.set_meta("order_items",{coffee[0]:{"line":0,"version":Lines.stamp(s.inv.items[coffee[0]])}})
	var revision:int=g.saves.sequence
	g._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var interrupted:Dictionary=_store("night").load_latest()
	check(g.saves.sequence==revision+1 and not interrupted.has("sale_ids") and not interrupted.has("order_items"),"closing stores the committed inventory and discards UI drafts")
	check(interrupted.inventory.items[coffee[0]].loc=="shelf" and interrupted.day.cash==3100,"a highlighted item has not been handed over")
	g.panel.sale_ids.clear()
	g.panel.set_meta("order_items",{})
	var batch:=_batch(s)
	check(Stock.checkout(s,["cloth","wood"],0)=="" and Stock.checkout(s,["cloth","wood"],0)!="","manifest transaction id")
	s.day.shop="closed"
	s.flow.close(s)
	g.show_page("report")
	g.checkpoint()
	var report=_read("night")
	check(report.flow.report.date==16 and report.flow.acknowledged!=16,"pending report retained")
	check(report.facilities.units.unit_1.batch.vessels==batch.slice(0,2) and not report.inv.items.has(batch[0]),"one running batch owns both vessels")
	var conflict:Dictionary=report.dump()
	conflict.facilities.units.unit_1.batch.vessels[0]=coffee[0]
	var reject=_store("night")
	check(not reject.save(conflict) and coffee[0] not in reject.warning and "容器" in reject.warning and coffee[0] in str(reject.diagnostics) and _read("night").facilities.units.unit_1.batch.vessels[0]==batch[0],"conflicting tray UID diagnosed without overwriting live inventory")
	var before:int=s.day.cash
	g.command("ack")
	g.command("ack")
	var closed=_read("night")
	check(closed.flow.report.is_empty() and closed.day.receipts.is_empty() and closed.day.cash==before and not closed.flow.ack(closed),"ack clears detail without replay")
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	g.interact("door")
	g.command("depart/trail")
	var outside=_read("night")
	check(outside.away() and outside.inv.field.departed==16,"departure checkpoint")
	g.interact("exit")
	check(not g.panel.visible and g.grip.focus_id=="exit" and _read("night").away(),"门前只看见拉手和回店后果，保留出发存档")
	preload("res://tests/shop_gesture.gd").hold(g)
	var home=_read("night")
	check(home.day.raid=="returned" and home.finish(true)=="" and home.flow.can_leave(home)!="","return checkpoint, no second journey")
	s.level=2
	s.feet=Vector2(284,465)
	g._sync(true)
	g.interact("bed")
	g.command("settle/safe")
	g.command("settle/safe")
	var dawn=_read("night")
	check(dawn.day.day==17 and dawn.flow.settled==16 and dawn.body.last_sleep==16 and dawn.close_day()!="","sleep id and body advance once")
	check(dawn.facilities.units.unit_1.batch.left==0 and not dawn.inv.items.has(batch[0]),"output stays in one tray")
	await _interrupt()
	dawn.level=1
	dawn.feet=Vector2(1176,615)
	check(dawn.facilities.claim(dawn,"unit_1")=="" and dawn.inv.items.has_all(batch.slice(0,2)),"original bottles returned")
	dawn.feet=Vector2(Stock.DELIVERY_X,615)
	check(Stock.collect(dawn,1)=="" and _store("night").save(dawn.dump()),"save halfway through collection")
	var half=_read("night")
	check(half.flow.deliveries.size()==1 and half.flow.deliveries.front().uid==2 and Stock.collect(half,1)!="" and Stock.collect(half,2)=="","manifest cannot duplicate first item")
	half.feet=Vector2(1176,615)
	check(half.facilities.claim(half,"unit_1")!="" and half.inv.count_kind("distilled")==2,"cannot claim tray twice")
	check(half.trade.open(half.day,half.market.orders)=="","open for pickup")
	while half.trade.current().get("important",false):
		half.trade.start_service()
		if half.trade.conclude(half.day)!="": break
	check(half.trade.start_service()=="" and half.trade.current().get("pickup")=="coffee","coffee customer")
	var draft:={}
	for uid in coffee: check(Lines.choose(half.inv,half.market.orders.coffee,draft,0,uid)=="","choose physical coffee")
	var pay:int=half.day.cash
	check(_store("night").save(half.dump()),"commit speaking turn only")
	_bad_references(half.dump())
	var pickup=_read("night")
	check(pickup.trade.visit_key()==half.trade.visit_key() and pickup.trade.current().budget==260,"frozen appointment and balance")
	check(pickup.market.submit(pickup,"coffee",draft)=="" and _store("night").save(pickup.dump()),"submit once")
	var finished=_read("night")
	check(finished.market.submit(finished,"coffee",draft)!="" and finished.day.cash==pay+260 and finished.inv.count_kind("coffee")==0,"duplicate submit cannot grant cash")
	check(finished.market.flags.get("result:coffee")=="kept" and not finished.market.orders.has("coffee"),"story consequence committed with payment")
	completed+=1

func _bad_references(base:Dictionary) -> void:
	var store=_store("refs")
	check(store.save(base),"reference fixture")
	var payload:Dictionary=JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string(store.prefix+"1.json")).payload)
	payload.sequence=2
	var path:String=store.prefix+"0.json"
	var good:Dictionary=payload.state.duplicate(true)
	for issue in ["缺少订单","尾款不符","重复登记","已有结算记录","对话记录","手持物","睡眠结算","蓝图","标记的订单","原件"]:
		var state:Dictionary=good.duplicate(true)
		match issue:
			"缺少订单": state.trade.queue[0].pickup="missing"
			"尾款不符": state.trade.queue[0].budget+=1
			"重复登记": state.trade.queue.append(state.trade.queue[0].duplicate(true))
			"已有结算记录": state.market.flags["result:coffee"]="kept"
			"对话记录": state.reading={"day":17,"visit":0,"guest":"rain","page":"more"}
			"手持物": state.inventory.held="P99999"
			"睡眠结算": state.flow.settled=17
			"蓝图": state.facilities.tracked="drying_rack_missing"
			"标记的订单": state.inventory.items.values().front().order_tags=["missing-contract"]
			"原件": state.inventory.field.originals.erase("shades")
		payload.state=state
		var text:=_envelope(payload)
		_write(path,text)
		var probe=_store("refs")
		var backup:Dictionary=probe.load_latest()
		var diagnostic:String=probe.diagnostics.get(path,"")
		check(backup.get("run_id")==base.run_id and probe.sequence==1 and issue in diagnostic,"保留诊断 "+issue+" "+diagnostic)
		_check_copy(probe.warning,issue)
		if issue=="蓝图": check("drying_rack_missing" in diagnostic,"保留具体蓝图")
		if issue=="手持物": check("P99999" in diagnostic,"保留具体手持物")
		if issue=="标记的订单": check("missing-contract" in diagnostic,"保留具体订单")
		if issue=="原件": check("shades" in diagnostic,"保留具体原件")
		check(probe.auto_blocked() and not probe.save(base) and FileAccess.get_file_as_string(path)==text,"retain damaged reference "+issue)
	check(store.save(base)==false,"stale writer does not overwrite changed slot")
	completed+=1

func _measure() -> void:
	var s:=Session.new()
	s.new_game(802)
	_morning(s,8)
	var id:String=s.inv.add("water_large","bag",71,"货架")
	var bottle:Dictionary=s.inv.items[id]
	var sample:=bottle.duplicate(true)
	s.power.energy=3
	check(Food.test_batch(s.inv,[sample,sample],s.power)=="" and _store("measure").save(s.dump()),"test same bottle once")
	var fresh=_read("measure")
	var tested:Dictionary=fresh.inv.items[id].duplicate(true)
	check(tested.proof==3 and Food.test_batch(fresh.inv,[sample],fresh.power)!="" and fresh.power.energy==2,"stale request cannot consume another charge")
	check(Food.test_batch(fresh.inv,[tested],fresh.power)=="" and fresh.power.energy==2,"known reading is free")
	check(Food.drink(fresh.inv,fresh.body,tested,200)=="" and _store("measure").save(fresh.dump()),"partial drink")
	var full=_read("measure")
	check(Food.drink(full.inv,full.body,tested,200)!="" and full.inv.items[id].ml==1300 and full.body.water==200 and full.inv.items[id].proof==3,"replayed drink refused")
	completed+=1

func _interrupted_publish() -> void:
	var store=_store("crash")
	var competing=_store("crash")
	competing.load_latest()
	var s:=Session.new()
	s.new_game(47)
	_morning(s,5)
	check(store.save(s.dump()),"publish first frame")
	check(not competing.save(s.dump()) and competing.auto_blocked(),"two writers cannot both issue sequence one")
	check(not store.seal({"run_id":s.run_id,"day":5}) and not FileAccess.file_exists(store.prefix+".ending.pending"),"invalid ending cannot create a poisoned intent")
	_write(store.prefix+"0.json.tmp","{")
	check(_read("crash").day.cash==3000 and store.sequence==1,"partial temporary ignored")
	var first:String=store.prefix+"1.json"
	var good:=FileAccess.get_file_as_string(first)
	_write(first,"{")
	check(not store.save(s.dump()) and not FileAccess.file_exists(store.prefix+"0.json"),"active slot modified while running")
	_write(first,good)
	var current=_store("crash")
	check(current.load_latest().run_id==s.run_id,"reload after interrupted save")
	var stale=_store("crash")
	stale.load_latest()
	s.day.cash=2710
	check(current.save(s.dump()),"new progress")
	var alive:Dictionary=s.dump()
	s.die(["探索事故"])
	check(not stale.seal(s.ending) and _read("crash").day.cash==2710,"old writer cannot stamp newer branch")
	check(current.seal(s.ending) and current.seal(s.ending),"seal exactly once")
	var end:String=current.prefix+".ending"
	var newest:=FileAccess.get_file_as_string(end)
	var obsolete:Dictionary=JSON.parse_string(newest)
	obsolete.sequence=1
	obsolete.run_id="obsolete"
	_write(end+".pending",JSON.stringify(obsolete))
	for n in 2:
		var restart=_store("crash")
		check(restart.load_latest().is_empty() and restart.terminal.get("run_id")==s.run_id and FileAccess.get_file_as_string(end)==newest,"old pending cannot displace latest ending")
	_write(end+".pending",newest)
	_write(end,JSON.stringify(obsolete))
	var killed=_store("crash")
	check(killed.load_latest().is_empty() and killed.terminal.run_id==s.run_id and FileAccess.get_file_as_string(end)==newest,"newer pending completes publication")
	var next:=Session.new()
	next.new_game(994)
	check(killed.save(next.dump()) and not _store("crash").save(alive) and _read("crash").run_id==next.run_id,"a new reader cannot resurrect a dead run after restart")
	completed+=1

func _version_boundary() -> void:
	var store=_store("version")
	var s:=Session.new()
	s.new_game(911)
	_morning(s,5)
	var water:String=s.inv.add("water","bag",67,"库存")
	var stash:String=s.inv.add("screw","tools",81,"暂存")
	s.inv.items[stash].personal=true
	check(store.save(s.dump()) and store.save(s.dump()),"two current snapshots")
	var path:String=store.prefix+"0.json"
	var payload:Dictionary=JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string(path)).payload)
	payload.content=7
	payload.rules=3
	payload.erase("design")
	payload.state.flow.design="design-v0.18.0"
	payload.state.erase("body")
	payload.state.inventory.erase("field")
	payload.state.inventory.items[water].erase("ml")
	var original:=_envelope(payload)
	_write(path,original)
	var guarded=_store("version")
	var live:Dictionary=guarded.load_latest()
	check(guarded.sequence==1 and guarded.incompatible and guarded.auto_blocked(),"only the current sibling may load")
	check(live.inventory.items[water].ml==500 and live.inventory.items[stash].personal,"current stock is intact")
	check(not guarded.save(s.dump()) and FileAccess.get_file_as_string(path)==original,"never promote old progress")
	_write(store.prefix+"1.json",original)
	await _open_game("version",false)
	check(not g._has_resume and g.saves.auto_blocked() and g.opening.visible,"no continue for incompatible versions")
	g._title_action("begin")
	check(g.panel.page=="reset" and g.panel.card.get_children().any(func(n):return n is Label and "不兼容" in n.text),"explain before starting over")
	g.command("back")
	check(g.opening.visible and FileAccess.get_file_as_string(path)==original,"cancel keeps original bytes")
	g._title_action("begin")
	g.command("new")
	g.step(g.film.DURATION*.5)
	check(g.film.visible and FileAccess.get_file_as_string(path)==original,"片头未结束仍保留旧档")
	_write(path,original+"\n")
	g.step(g.film.DURATION-g.film.elapsed+.1)
	check(not g.film.visible and g.opening.visible and g.opening._group.visible and not g.panel.visible,"播放期间存档变化，回到可以操作的标题")
	check(FileAccess.get_file_as_string(path)==original+"\n" and g.saves.auto_blocked() and "变化" in g.notice.text,"外部变动保留原件并说明原因")
	await _interrupt()
	completed+=1

func _check_copy(note:String,issue:String)->void:
	var expected:String={
		"缺少订单":"取货人对应的订单","尾款不符":"尾款不符","重复登记":"重复登记",
		"已有结算记录":"已经结清","对话记录":"对话记录","手持物":"不在背包里",
		"睡眠结算":"就寝","蓝图":"蓝图","标记的订单":"标记的订单","原件":"原件",
		"recover":"手里拿着","plans":"蓝图","ending":"终局","writing":"手电筒"
	}[issue]
	check(expected in note,issue+" 说清哪项记录有问题 "+note)
	for internal in ["P99999","P99991","drying_rack_missing","missing-contract","shades","missing","unit_","coffee","sample_bad_plan"]:
		check(internal not in note,issue+" 只保留可辨认的原因 "+internal)

func _notice_shots(label:String)->void:
	var note:String=g.panel.arg
	var id:String=g.panel.page
	for large in [false,true]:
		g._apply_access({"large":large,"ink":large,"quiet_motion":true})
		g.show_page(id,note)
		await process_frame
		var visible:=""
		var foot:=INF
		for b:Button in g.panel._choices:
			foot=minf(foot,b.position.y)
			check(b.get_rect().end.y<=g.panel.card.size.y and b.get_rect().end.x<=g.panel.card.size.x,"操作在纸内 "+label)
			check(b.get_theme_font("font").get_string_size(b.text,0,-1,b.get_theme_font_size("font_size")).x<=b.size.x,"操作不截字 "+label)
		for text in g.panel.card.get_children():
			if text is Label:
				visible+=text.text
				check(text.get_rect().end.y<foot and text.get_minimum_size().y<=text.size.y+1.,"原因和补救不压操作 "+label)
		_check_copy(visible,label)
		var back=g.panel._choices.front()
		check(back.get_meta("intent")=="back" and back.has_focus(),"取消优先 "+label)
		_check_copy(back.accessibility_description,label)
		if label!="writing":
			check("改名留在原文件夹" in visible and "原文件夹" in g.panel._choices.back().accessibility_description,"受影响的原档去向 "+label)
		if id=="save_error":
			check("原档已保留" in visible if label=="recover" else "原存档未改动" in visible,"说明原档状态 "+label)
		else: check("不能" in visible,"重新开始不可撤回 "+label)
		await shot("save-"+label+("-large" if large else ""))

func _notice_fixture(slot:String,coexist:bool,reason:String)->String:
	var s:=Session.new()
	s.new_game(802)
	_morning(s,5)
	var store=_store(slot)
	check(store.save(s.dump()),"先写入本版原档 "+slot)
	var good:String=store.prefix+"1.json"
	var payload:Dictionary=JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string(good)).payload)
	payload.sequence=2
	match reason:
		"hand": payload.state.inventory.held="P99999"
		"plans": payload.state.facilities.tracked="drying_rack_missing"
		"ending":
			_write(store.prefix+".ending.pending","{")
			return store.prefix+".ending.pending"
	var path:String=store.prefix+"0.json" if coexist else good
	_write(path,_envelope(payload))
	return path

func _notice_scenes()->void:
	var broken:=_notice_fixture("twice",true,"hand")
	var both=_store("twice")
	var other:String=both.prefix+"1.json"
	var payload:Dictionary=JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string(other)).payload)
	payload.state.facilities.tracked="drying_rack_missing"
	_write(other,_envelope(payload))
	check(both.load_latest().is_empty() and both.auto_blocked(),"两份都损坏时不续读")
	check("P99999" in both.diagnostics.get(broken,"") and "drying_rack_missing" in both.diagnostics.get(other,""),"两份原档分别留诊断")
	for issue in ["蓝图","手持物"]: _check_copy(both.restart_notice(),issue)
	var path:=_notice_fixture("two",true,"hand")
	var damaged:=FileAccess.get_file_as_string(path)
	await _open_game("two",false)
	check(g._has_resume and g.saves.can_repair(),"另一份完好进度可继续")
	g._title_action("resume")
	check(g.panel.page=="save_error" and FileAccess.get_file_as_string(path)==damaged,"说明原因时不动原件")
	await _notice_shots("recover")
	g.command("back")
	check(g.saves.auto_blocked() and FileAccess.get_file_as_string(path)==damaged,"返回仍然暂停自动保存")
	await _interrupt()
	for reason in ["plans","ending"]:
		path=_notice_fixture(reason,false,reason)
		damaged=FileAccess.get_file_as_string(path)
		await _open_game(reason,false)
		check(not g._has_resume and g.saves.auto_blocked(),"读不了时不能跳过 "+reason)
		g._title_action("begin")
		check(g.panel.page=="reset","重新开始前说明原因 "+reason)
		await _notice_shots(reason)
		g.command("back")
		check(g.opening.visible and FileAccess.get_file_as_string(path)==damaged,"取消保留原件 "+reason)
		await _interrupt()
	await _open_game("pending")
	var state:Dictionary=g.s.dump().duplicate(true)
	state.world.torch="P99991"
	check(not g.saves.save(state),"丢失的手电筒不能写入")
	g._save_failure(g.saves.warning)
	await _notice_shots("writing")
	await _interrupt()

func run() -> void:
	if DirAccess.make_dir_absolute("user://"+folder)!=OK:
		quit(1)
		return
	await _dialogue()
	await _night()
	_measure()
	_interrupted_publish()
	await _version_boundary()
	await _notice_scenes()
	check(completed==6,"all persistence paths ran")
	if is_instance_valid(g): await _interrupt()
	var dir:=DirAccess.open("user://"+folder)
	for file in dir.get_files(): dir.remove(file)
	DirAccess.remove_absolute("user://"+folder)
	print("Persistence paths 019 ",checks," checks, ",errors," failed")
	quit(int(errors>0))
