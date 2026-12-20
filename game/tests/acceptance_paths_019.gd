extends "res://tests/consumption_ui.gd"
## Cross-system cases using the same inventory, including a real save between each water action.
const Food=preload("res://pack/consumables.gd")
const Lines=preload("res://shop/order_lines.gd")
const Labels=preload("res://ui/item_text.gd")
const Store=preload("res://core/save_store.gd")
var disk=Store.new("acceptance-"+str(Time.get_ticks_usec()))

func _day(date:int,draw:=true) -> void:
	s=Session.new()
	s.new_game(731)
	s.day.day=date
	s.day.cash=2000
	s.flow.rank=7
	s.flow.stage="trading"
	s.inv.opening_kit=false
	s.market.flags.shop_rank=7
	s.market.morning(s)
	if draw: s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)

func _reload(label:String) -> void:
	var before:Dictionary=s.dump()
	if not disk.save(before):
		check(false,"save "+label+" "+disk.warning)
		return
	for i in 2:
		var copy=Session.new()
		if not copy.restore(disk.load_latest()):
			check(false,"load "+label+" "+disk.warning)
			return
		check(copy.day.cash==s.day.cash and copy.day.day==s.day.day and copy.body.dump()==s.body.dump(),label+" day, funds and body")
		# JSON restores some nested integers as floats (battery revision 0.0).
		var same_items:bool=JSON.parse_string(JSON.stringify(copy.inv.items))==JSON.parse_string(JSON.stringify(s.inv.items))
		check(same_items and copy.inv.field.cycles==s.inv.field.cycles and copy.inv.field.originals==s.inv.field.originals,label+" contents, refresh and originals")
		check(copy.trade.queue==s.trade.queue,label+" fixed roster")
		s=copy

func _roster() -> bool:
	_day(8,false)
	s.trade.rain_reply=2
	s.trade.rain_return=8
	var order:={"id":"crate","name":"街坊","total":80,"deposit":20,"kind":"cup","min_q":1,"qty":1,"due":8}
	s.market.orders[order.id]=order
	for seed_value in 20:
		var rng:=RandomNumberGenerator.new()
		rng.seed=hash("%d:8"%seed_value)
		if rng.randi_range(2,3)==3:
			s.draw_seed=seed_value
			s.trade.generate(s.day,seed_value,s.market.flags,s.market.orders)
			break
	s.trade.teach()
	check(s.trade.queue.size()==10 and s.trade.queue.front().id=="first","T05 full draw")
	for id in ["rain_return","pickup-crate","notice"]:
		check(s.trade.queue.any(func(g):return g.id==id),"T05 retained "+id)
	var uid:String=s.inv.add("beef","bag",50,"开业储备")
	check(s.trade.open(s.day,s.market.orders)=="" and s.trade.start_service()=="","T05 first visit")
	var before:=[s.trade.visit_key(),s.trade.current().budget,s.trade.unit_offer(s.inv,uid)]
	s.trade.hear(s.day)
	s.trade.hear(s.day)
	_reload("T05 repeat")
	check(before==[s.trade.visit_key(),s.trade.current().budget,s.trade.unit_offer(s.inv,uid)] and before[2]>0,"T05 same visit, budget, quote")
	return true

func _unknown() -> bool:
	_day(23)
	s.trade.queue=[{"id":"keeper","name":"街坊","kind":"water","story":false,"seller":false,
		"line":"没测也行。","more":"拿来洗衣服。","offers":[],"rate":100,"water_min":-1,"budget":100}]
	check(s.trade.open(s.day,s.market.orders)=="" and s.trade.start_service()=="","T49 same visitor")
	var line:={"kind":"water","min_q":60,"ml":500}
	var last:=[]
	for quality in [0.,19.99,20.,59.99,60.,74.99,75.,89.99,90.,100.]:
		var uid:String=s.inv.add("water","bag",44,"码头")
		var b:Dictionary=s.inv.items[uid]
		b.quality=quality
		var info:Dictionary=s.inv.info(b.kind)
		var price:int=s.trade.unit_offer(s.inv,uid)
		var record:=[info.name,b.kind,info.shape,Labels.properties(info,b),Labels.detail(info,b),Food.proof(b),price]
		check(price>0 and (last.is_empty() or last==record),"T49 same name, icon key, hover, eligibility and price")
		check(Lines.stock(s.inv,line)==0 and Lines.amount(s.inv,line,b)==0,"T49 no false inventory credit")
		last=record
	return true

func _water_chain() -> bool:
	_day(2)
	disk=Store.new("acceptance-water-"+str(Time.get_ticks_usec()))
	var source:String=s.inv.add("water","bag",44,"码头")
	var target:String=s.inv.add("water","bag",44,"码头")
	var meter:String=s.inv.add("tester_pro","bag",60,"码头")
	var cell:String=s.inv.add("test_cell","bag",50,"码头")
	s.inv.items[source].quality=40.
	s.inv.items[target].quality=80.
	s.inv.items[target].ml=400
	check(Food.replace_cell(s.inv,s.inv.items[meter],s.inv.items[cell])=="","T59 fit cell")
	_reload("T59 untested")
	check(Food.test_portable(s.inv,s.inv.items[source],s.inv.items[meter])=="","T59 test")
	_reload("T59 tested")
	check(s.inv.items[meter].battery.charge==9 and s.inv.items[source].proof==3,"T59 one charge")
	check(Food.drink(s.inv,s.body,s.inv.items[source],400)=="","T59 partial drink")
	_reload("T59 drank")
	check(s.body.illness==1 and s.body.water==300 and s.inv.items[source].proof==3,"T59 symptoms and remaining evidence")
	check(Food.pour(s.inv,s.inv.items[source],s.inv.items[target],100)=="","T59 pour")
	_reload("T59 mixed")
	check(s.inv.items[target].quality==72 and s.inv.items[target].proof==0 and s.inv.items[target].ml==500,"T59 proof reset")
	s.day.shop="closed"
	s.day.hour=18
	s.flow.acknowledged=2
	s.harbor.shortcuts.apartment=true
	if s.enter("apartment")!="": return false
	var old:String=s.inv.list_at("fridge").front().id
	check(s.inv.move(old,"bag")=="" and s.inv.move(old,"fridge")=="","T59 activate one box")
	s.finish(true)
	_reload("T59 first visit")
	for d in range(2,5):
		s.day.shop="closed"
		s.flow.close(s)
		s.flow.ack(s)
		s.body.consume(100,1500)
		_reload("T59 before night "+str(d))
		if s.close_day()!="": return false
		_reload("T59 morning "+str(d+1))
		check(s.inv.items.has(old)==(d<4),"T59 exact reset day")
	check(s.inv.field.cycles.fridge.due==8 and s.inv.items[meter].battery.charge==9 and s.inv.items[target].quality==72,"T59 next cycle")
	return true

func _meal() -> bool:
	_day(4)
	for day in 3: check(s.body.sleep(day+1),"T27 accumulate")
	var water:String=s.inv.add("water_large","bag",50,"供应商")
	var soup:String=s.inv.add("soup","bag",55,"供应商")
	check(s.body.pace()==.6,"T27 double slow")
	check(Food.drink(s.inv,s.body,s.inv.items[water],1500)=="" and s.body.pace()==.8,"T27 half recovery")
	s.body.consume(100,0)
	check(s.body.status()=="" and s.body.pace()==1.,"T27 complete recovery")
	check(s.body.sleep(4),"T31 next day")
	s.day.day=5
	s.body.consume(80,600)
	s.market.orders.lunch={"kind":"soup","qty":1,"id":"lunch","min_q":1,"name":"街坊","total":45,"deposit":10,"due":6}
	check(s.market.toggle_tag(s,"lunch",soup)=="","T31 marked soup")
	root.add_child(panel)
	panel.setup(s.inv,"bag","随身包",T.FONT)
	panel.connect_actions(s,Callable())
	await process_frame
	panel._batch=[soup,water]
	_menu(soup,"eat")
	await process_frame
	if not is_instance_valid(panel._consumption): return false
	panel._consumption._ok.pressed.emit()
	await process_frame
	check(s.body.food==100 and s.body.water==900 and not s.inv.items.has(soup),"T31 consume whole soup")
	check(not panel._batch.has(soup) and s.market.locked(s,s.market.orders.lunch).is_empty() and s.inv.items.has(water),"T31 no stale selection or tag")
	return true

func _run() -> void:
	for test in [_roster,_unknown,_water_chain,_meal]:
		if await test.call()!=true: check(false,test.get_method()+" did not complete")
	panel.free()
	check(checks>=122,"all checkpoints reached")
	print("Acceptance paths 019 ",checks," checks, ",failed," failed")
	quit(int(failed>0))
