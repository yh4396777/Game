extends "res://tests/consumption_ui.gd"
## Real right-click menus, a counter transaction, station controls and save
## round trips. Items are supplied directly to isolate the interaction paths.
const Journal=preload("res://ui/journal.gd")
const Dialogue=preload("res://shop/visitor_dialogue.gd")
const Goods=preload("res://pack/consumables.gd")
const Supply=preload("res://shop/supplies.gd")

func _run() -> void:
	await _portable()
	_last_food()
	_fresh_batch()
	_held_goods()
	_wrappers()
	await _accessories()
	await _station()
	print("Water story 019 · %d checks, %d failed"%[checks,failed])
	quit(int(failed>0 or checks<303))

func _load_session(state):
	var copy=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(state.dump()))),"restore session")
	return copy

func _held_goods() -> void:
	var state=Session.new()
	_begin(state)
	var places:=["bag","kitchen","shelf","fridge","ground_tank"]
	var ids:=[]
	for loc in places:
		var uid:String=state.inv.add("milk",loc,40,"存货")
		check(uid!="","milk at "+loc)
		ids.append(uid)
	check(Supply.checkout(state,["milk"],0)=="","order milk")
	var eta:int=state.flow.deliveries[0].eta
	var increment:=int(Goods.LIFE/float(Goods.NIGHTS.milk[0]))
	for day in range(8,eta+1):
		state.day.shop="closed"
		state.flow.close(state)
		state.flow.ack(state)
		state.body.consume(200,1500)
		check(state.close_day()=="" and state.day.day==day+1,"real overnight %d"%day)
		state=_load_session(state)
		for i in places.size():
			var item:Dictionary=state.inv.items[ids[i]]
			check(item.loc==places[i] and item.age==mini(Goods.LIFE,(day-7)*increment),"age at "+places[i])
		var delivery:Dictionary=Supply.preview(state,state.flow.deliveries.front())
		check(delivery.age==maxi(0,state.day.day-eta)*increment,"delivery ages only after arrival")
	state.level=1
	state.feet=Vector2(Supply.DELIVERY_X,615)
	check(Supply.collect(state,1)=="" and state.flow.deliveries.is_empty(),"claim previously arrived milk")
	var milk:Array=state.inv.list_at("bag").filter(func(i):return i.kind=="milk" and not i.id in ids)
	check(milk.size()==1 and milk.front().age==increment,"claim does not reset shelf life")

func _wrappers() -> void:
	var state=Session.new()
	_begin(state)
	var inv=state.inv
	for kind in Goods.BOTTLES:
		if not Goods.WATER.has(kind) and not Goods.DRINKS.has(kind): continue
		var uid:String=inv.add(kind,"bag",65,"本店")
		var original:Dictionary=inv.items[uid]
		original.personal=true
		original.marked=true
		original.order_tags=["assigned"]
		original.cost=100
		check(inv.hold(uid)=="" and Goods.drink(inv,state.body,original.duplicate(true),original.ml)=="","finish "+kind)
		var empty:Dictionary=inv.items[uid]
		check(empty.kind==Goods.BOTTLES[kind][2] and empty.liquid=="" and inv.held=="" and inv.info(empty.kind).shape==inv.info(kind).shape,"same vessel and mask "+kind)
		for field in ["quality","proof","age","cost","marked","personal","order_tags"]:
			check(not empty.has(field),"empty "+kind+" clears "+field)
		for plan in ["chiller","cold_case"]:
			check(inv._accepts({"plan":plan,"tier":1},empty.kind),"matching wrapper accepted in "+plan)
		inv.remove(uid)

func _begin(state) -> void:
	state.new_game(617)
	state.flow.stage="trading"
	state.flow.rank=3
	state.inv.opening_kit=false
	state.day.day=8
	state.day.cash=4000
	state.market.flags.shop_rank=3
	state.market.morning(state)
	state.trade.generate(state.day,state.draw_seed,state.market.flags)

func _portable() -> void:
	_begin(s)
	root.add_child(panel)
	panel.setup(s.inv,"bag","随身包",T.FONT)
	panel.connect_actions(s,Callable())
	panel.changed.connect(func():commits+=1)
	var water:String=s.inv.add("water","bag",70,"街角")
	var tester:String=s.inv.add("tester_pro","bag",70,"街角")
	var cell:String=s.inv.add("test_cell","bag",60,"街角")
	var bottle:Dictionary=s.inv.items[water]
	bottle.quality=40.
	bottle.ml=400
	T.large=true
	panel._large=true
	await process_frame
	_menu(water,"test")
	await process_frame
	var modal:=panel._consumption
	_layout(modal)
	check(modal._change.visible and modal._drink.visible and modal._ok.disabled,"flat instrument choices")
	modal._drink.pressed.emit()
	await process_frame
	_layout(modal)
	check(modal._op=="drink" and modal._ok.text=="还是喝" and modal._risk.text.contains("没测过"),"unknown risk after changing action")
	_escape()
	check(bottle.ml==400 and commits==0,"return is free")
	_menu(water,"test")
	panel._consumption._drink.pressed.emit()
	panel._consumption._ok.pressed.emit()
	check(commits==1 and s.body.illness==1 and s.body.water==300 and bottle.ml==0,"T47 still drink from no-power prompt")
	check(s.body.remark(s.day.day,s)=="","do not repeat sickness after closing pack")
	var copy=_load_session(s)
	check(copy.body.remark(copy.day.day,copy)=="" and copy.body.water==300,"already said after reload")
	var game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	check(game.s.restore(copy.dump()),"restore into active session")
	game.show_page("journal")
	var book=game.panel.card.get_children().filter(func(node):return node is Journal).front()
	check(book.records.any(func(row):return row.title=="喝坏了肚子" and not row.body.contains("40")),"journal keeps experience, no hidden reading")
	game.queue_free()
	var fresh:String=s.inv.add("water","bag",65,"街角")
	_menu(fresh,"test")
	modal=panel._consumption
	modal._change.pressed.emit()
	await process_frame
	_layout(modal)
	check(modal._op=="cell" and s.inv.items.has(cell),"replacement requires confirmation")
	modal._ok.pressed.emit()
	check(s.inv.items[tester].battery.charge==10 and not s.inv.items.has(cell) and commits==2,"charge and battery custody")
	_menu(fresh,"test")
	modal=panel._consumption
	check(modal._ok.visible and not modal._change.visible and modal._preview.text.contains("9 格"),"post-test power")
	modal._ok.pressed.emit()
	modal._ok.pressed.emit()
	check(commits==3 and s.inv.items[tester].battery.charge==9 and s.inv.items[fresh].ml==500,"T44 one proof")
	copy=_load_session(s)
	check(copy.inv.items[tester].battery.charge==9 and copy.inv.items[fresh].proof==3,"T44 evidence persists")
	_menu(fresh,"test")
	panel._consumption._ok.pressed.emit()
	check(commits==3 and s.inv.items[tester].battery.charge==9,"T44 free review")
	T.large=false
	panel.queue_free()
	await process_frame

func _last_food() -> void:
	for key in ["beef","bread"]:
		var state=Session.new()
		_begin(state)
		var uid:String=state.inv.add(key,"bag",80,"在手")
		state.trade.queue=[{"id":"porter","name":"工人","kind":key,"budget":350,"story":false,"seller":false,
			"offers":[],"rate":100,"line":"有吃的吗？","more":"能填肚子的。","food":true}]
		check(state.trade.open(state.day)=="" and state.trade.start_service()=="","serve")
		check(state.trade.sell_group(state,[uid])=="","sell last food")
		state.flow.close(state)
		check(state.flow.ack(state),"single report")
		state.body.consume(0,1500)
		check(state.close_day()=="","new day")
		state=_load_session(state)
		var line:String=state.body.remark(state.day.day,state)
		check(("罐头" in line if key=="beef" else "全卖了" in line),"remark follows actual sale")
		check(state.body.remark(state.day.day,state)=="","one line per day")
	var hungry=Session.new()
	_begin(hungry)
	hungry.body.hunger=100
	check("卖" not in hungry.body.remark(8,hungry),"no invented transaction")
	hungry.body.thirst=4500
	check("换老板" in hungry.body.remark(9,hungry),"tonight's actual risk")
	var uid:String=hungry.inv.add("beef","bag",80,"手持")
	hungry.trade.teach()
	check(hungry.trade.open(hungry.day)=="" and hungry.trade.start_service()=="","counter")
	check(hungry.inv.hold(uid)=="","hold last can")
	var old:={uid:hungry.trade.snapshot(hungry.inv,uid)}
	var before:int=hungry.day.cash
	check(Goods.eat(hungry.inv,hungry.body,hungry.inv.items[uid].duplicate(true))=="","eat while selecting")
	check(hungry.trade.sell_group(hungry,[uid],old)!="" and hungry.day.cash==before and hungry.inv.items[uid].kind=="empty_beef","T32 stale quote cannot sell empty can")

func _fresh_batch() -> void:
	var state=Session.new()
	_begin(state)
	state.level=1
	state.feet=Vector2(1176,615)
	state.day.shop="closed"
	state.day.hour=18
	state.flow.acknowledged=state.day.day
	var f=state.facilities
	var parts:=[]
	check(f.buy(state,"stove")=="","buy stove")
	for kind in f.PLANS.stove[3]:
		for n in f.PLANS.stove[3][kind]: parts.append(state.inv.add(kind,"bag",50,"材料"))
	check(f.place(state,"stove",parts,1164,1,1,false)=="","place stove")
	var old:String=state.inv.add("bread","kitchen",50,"冷柜")
	var grain:=[]
	for n in 2: grain.append(state.inv.add("grain","bag",50,"材料"))
	check(f.start(state,"unit_1","bread",grain)=="","make bread")
	check(state.close_day()=="","overnight")
	state=_load_session(state)
	state.level=1
	state.feet=Vector2(1176,615)
	check(state.facilities.claim(state,"unit_1")=="","new bread")
	check(state.inv.items[old].age==420 and state.inv.owned().filter(func(i):return i.kind=="bread" and i.age==0).size()==2,"T36 old stock ages once, morning goods fresh")

func _accessories() -> void:
	var game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.panel.instant=true
	for n in Dialogue.ACCESSORIES.size():
		var kind:String=Dialogue.ACCESSORIES[n]
		game.command("new")
		var state=game.s
		var seed_state=Session.new()
		_begin(seed_state)
		check(state.restore(seed_state.dump()),"fresh accessory session")
		state.level=1
		state.feet=Vector2(624,615)
		game._sync(true)
		var trade=state.trade
		var talk:Dictionary=preload("res://story/chronicle.gd").by_id(kind).talk
		var npc:String=talk.speaker
		var rng:=RandomNumberGenerator.new()
		var guest:Dictionary=trade._ordinary(trade._guests().buyers[0],rng,8,false) if npc=="porter" else trade._regular(npc,rng,false)
		trade.memories.vendor={"date":7,"visits":n+floori(n/2.),"last":"skipped"}
		var vendor:Dictionary=trade._vendor(8,35)
		check(vendor.offers.size()==3 and vendor.offers[2].kind==kind,"peddler has "+kind)
		trade.queue=[vendor,guest.duplicate(true),guest]
		if kind=="memory_ring": trade.queue.append(trade._regular("john",rng,false))
		check(trade.open(state.day)=="" and trade.start_service()=="","seller enters")
		check(trade.buy(state.day,state.inv,2)=="","purchase accessory")
		var uid:String=state.inv.list_at("bag").filter(func(item):return item.kind==kind).front().id
		trade.dismiss(state.day)
		trade.start_service()
		trade.greet(state)
		check(trade.current().get("topic","")!=kind,"owning is not wearing")
		check(state.inv.equip(uid)=="","wear accessory")
		trade.dismiss(state.day)
		trade.start_service()
		game.show_page("dialog")
		check(trade.current().get("topic","")==kind and game.panel._active_answers.lines.has(talk.ask),"worn conversation "+kind)
		check(not trade.clues.has(kind),"ask before journal")
		game.show_page("more")
		check(trade.clues.has(kind),"heard "+kind)
		if kind=="memory_ring":
			trade.dismiss(state.day)
			trade.start_service()
			game.show_page("dialog")
			check(trade.current().get("topic","")=="ring_answer","bartender unlocked John's answer")
			game.show_page("more")
			check(trade.clues.has("ring_answer"),"John shared the history")
		check(state.inv.unequip(state.inv.equipped.find_key(uid))=="","take off")
		var copy=_load_session(state)
		check(copy.trade.clues.has(kind) and copy.inv.items[uid].loc=="bag","knowledge remains after taking off")
		game.show_page("journal")
		var book=game.panel.card.get_children().filter(func(node):return node is Journal).front()
		check(book.records.any(func(row):return row.art==kind),"journal illustration")
		game.panel.clear()
	game.queue_free()
	await process_frame

func _station_drag(game,first:int,last:int,cancel:=false) -> void:
	var table=game.panel.card.get_meta("water_table")
	var at:Vector2=table.global_position+Vector2(table.shelf.position.x+3,table.shelf.position.y+2)
	var to:Vector2=table.global_position+Vector2(table.shelf.end.x-1,table.shelf.end.y-8)
	var ids:Array=table.samples.keys()
	if first>0: at.x=table.seats[ids[first]].get_global_rect().position.x-3
	if last<ids.size(): to.x=table.seats[ids[last]].get_global_rect().get_center().x
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=at
	e.pressed=true
	root.push_input(e,true)
	var drag:=InputEventMouseMotion.new()
	drag.position=to
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag,true)
	if cancel: _key(KEY_ESCAPE)
	e.pressed=false
	e.position=to
	root.push_input(e,true)

func _station() -> void:
	var game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	game.panel.instant=true
	var state=game.s
	_begin(state)
	state.level=1
	state.feet=Vector2(1176,615)
	var f=state.facilities
	check(f.buy(state,"test_station")=="","permanent plan")
	var parts:=[]
	for kind in f.PLANS.test_station[3]:
		for n in f.PLANS.test_station[3][kind]: parts.append(state.inv.add(kind,"bag",50,"材料"))
	check(f.place(state,"test_station",parts,1164,1,1,false)=="","place station")
	var ids:=[]
	for i in 4: ids.append(state.inv.add("water","bag",50,"送样"))
	var empty:String=state.inv.add("empty_bottle","bag",50,"空瓶")
	state.inv.items[ids[0]].proof=3
	state.power.energy=2
	game.show_page("facilities","use:unit_1")
	game.command("facility/samples:unit_1:0")
	check(game.panel.arg=="samples:unit_1:0","open test list")
	check(not game.panel.card.get_meta("water_table").samples.has(empty),"empty bottles stay in the bag")
	_station_drag(game,0,4,true)
	check(game.panel.arg=="samples:unit_1:0" and game.panel.get_meta("test_selection").is_empty(),"escape cancels rectangle")
	_station_drag(game,0,2)
	check(game.panel.get_meta("test_selection").keys()==ids.slice(1,3),"drag to add exactly two bottles")
	check(game.panel.find_children("*","Label",true,false).any(func(l):return "检测后剩 0 点" in l.text),"preview energy remaining")
	_station_drag(game,0,4)
	check(game.panel.get_meta("test_selection").keys()==ids.slice(1,4) and state.power.energy==2 and "不重复计费" not in game.notice.text,"overlapping flags do not double charge")
	check(game.panel.find_children("*","Label",true,false).any(func(l):return "还差 1 点" in l.text),"show missing energy")
	game.command("facility/sample_page:unit_1")
	check(game.panel.get_meta("test_selection").size()==3,"T46 prior evidence takes no slot")
	state.inv.items[ids[1]].ml-=1
	game.command("facility/verify:unit_1")
	check(game.panel.get_meta("test_selection").is_empty() and state.power.energy==2,"T46 stale batch needs a fresh choice")
	game.command("facility/sample_page:unit_1")
	game.command("facility/verify:unit_1")
	check(state.power.energy==2 and state.inv.items[ids[1]].proof==0,"T46 no partial test")
	game.command("facility/sample:unit_1:"+ids.back())
	game.command("facility/verify:unit_1")
	check(state.power.energy==0 and state.inv.items[ids[1]].proof==3 and state.inv.items[ids[2]].proof==3 and state.inv.items[ids[3]].proof==0,"T46 paid only for two new proofs")
	var copy=_load_session(state)
	check(copy.power.energy==0 and copy.inv.items[ids[1]].proof==3,"T46 station evidence survives")
	game.queue_free()
	await process_frame
