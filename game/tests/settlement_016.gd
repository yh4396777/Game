extends SceneTree
const Lines=preload("res://shop/order_lines.gd")
const Session=preload("res://core/session.gd")
const Stock=preload("res://shop/supplies.gd")
const Climate=preload("res://world/climate.gd")
var failed:=0
var checks:=0

func check(test:bool,what:String) -> void:
	checks+=1
	if not test:
		push_error(what)
		failed+=1

func reload_game(s):
	var restored=Session.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(s.dump()))),"snapshot "+str(s.day.day))
	return restored

func _initialize() -> void:
	for path in ["keep","replace","refund","debt"]: coffee(path)
	held_pickup()
	weather()
	visits()
	print("Settlement ",checks," checks, ",failed," failed")
	quit(int(failed>0))

func coffee(path:String) -> void:
	var s=Session.new()
	s.new_game(23)
	s.flow.stage="trading"
	s.flow.rank=4
	s.day.day=16
	s.day.cash=500
	s.market.flags.shop_rank=4
	s.market.morning(s)
	check(s.market.execute(s,"accept:coffee")=="" and s.day.cash==600,"100 deposit")
	var marked:=[]
	for place in ["bag","kitchen","shelf"]:
		marked.append(s.inv.add("coffee",place,52,"旧街"))
		check(s.market.execute(s,"lock:coffee")=="","mark "+place)
	s.trade.generate(s.day,23,s.market.flags,s.market.orders)
	check(s.trade.open(s.day,s.market.orders)=="","open")
	for i in 10:
		if s.trade.current().is_empty() or s.trade.current().id=="coffee_rush": break
		s.trade.start_service()
		if s.trade.current().id=="rain": check(s.trade.answer_rain(s.day,0)=="","rain story")
		if s.trade.current().get("important",false): s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	check(s.trade.current().get("id")=="coffee_rush","buyer")
	s.trade.start_service()
	s=reload_game(s)
	if path=="keep": s.trade.dismiss(s.day)
	else:
		check(s.trade.sell_group(s,marked)=="" and s.day.cash==1140,"marked sale 540")
		check(s.market.orders.has("coffee") and s.market.locked(s,s.market.orders.coffee).is_empty(),"no stale refs")
		check(s.trade.sell_group(s,marked)!="" and s.day.cash==1140,"no duplicate sale")
	if s.day.shop=="open": s.trade.early_close(s.day)
	s.flow.close(s)
	s=reload_game(s)
	check(s.flow.ack(s) and not s.flow.ack(s),"report once")
	if path=="replace":
		s.harbor.shortcuts.subway=true
		check(s.enter("subway")=="" and s.away(),"go to market")
		s.feet=Vector2(760,765)
		s.level=0
		for i in 3:
			var offer:Dictionary=s.records.counter.quotes(s)[0]
			var prior:int=s.inv.count_kind("coffee")
			check(offer.kind=="coffee" and offer.amount==-100,"替换咖啡报价")
			s.records.counter.deal(s,offer.id,offer.amount)
			check(s.inv.count_kind("coffee")==prior+1 and s.records.counter.coffee_left(s)==2-i,"replace")
			s=reload_game(s)
		s.finish(true)
		check(s.day.cash==840 and s.inv.count_kind("coffee")==3,"300 replenishment")
	elif path=="debt":
		s.day.post(-1110,"采购","补货")
	check(s.close_day()=="" and s.day.day==17,"morning")
	check(s.trade.queue.any(func(g):return g.get("pickup")=="coffee"),"customer arrived")
	var order:Dictionary=s.market.orders.coffee
	check(s.trade.open(s.day,s.market.orders)=="","pickup day")
	check(s.trade.early_close(s.day)=="" and s.trade.current().get("pickup")=="coffee","early close retains pickup")
	s.trade.start_service()
	var selection:={}
	for item in s.inv.owned():
		if item.kind=="coffee": check(Lines.choose(s.inv,order,selection,0,item.id)=="","submit "+item.id)
	var amount:int=s.day.cash
	check(s.market.submit(s,"coffee",{})!="" and s.day.cash==amount,"empty draft never dispatches marked goods")
	check(s.market.submit(s,"coffee",selection,path in ["refund","debt"])=="","resolve "+path)
	check(s.market.submit(s,"coffee",selection,true)!="","duplicate refund blocked")
	s=reload_game(s)
	check(not s.market.resolve_due(s,order) and not s.market.orders.has("coffee"),"once")
	check(s.day.cash=={"keep":860,"replace":1100,"refund":1040,"debt":0}[path],"balance "+path+" "+str(s.day.cash))
	if path=="debt":
		check(s.market.debt==70,"70 pending")
		s.day.post(105,"零售","余额")
		s.market.settle(s)
		s.market.settle(s)
		check(s.market.debt==0 and s.day.cash==35,"pay pending once")

func held_pickup() -> void:
	var s=Session.new()
	s.new_game(24)
	s.flow.stage="trading"
	s.flow.rank=1
	s.day.day=5
	var o:={"id":"water","name":"码头","kind":"water","due":5,"total":62,"deposit":15,"qty":2,"min_q":40}
	s.market.orders.water=o
	var guest:String=s.inv.add("water","bag",41,"旧街")
	var personal:String=s.inv.add("water","shelf",42,"自用")
	check(s.trade.hold(s.inv,guest,"bar")=="","hold for regular")
	s.inv.set_mark([personal],"personal",true)
	var weak:String=s.inv.add("water","kitchen",32,"低品质")
	var better:String=s.inv.add("water","kitchen",82,"好货")
	var ordinary:String=s.inv.add("water","shelf",75,"现货")
	for id in [guest,personal,better,ordinary]: s.inv.items[id].proof=2
	s.inv.items[weak].quality=28.
	s.inv.items[weak].proof=2
	check(s.market.toggle_tag(s,"water",ordinary)=="" and s.market.tagged(s.inv.items[ordinary],"water"),"mark explicit unit")
	s.market.flags.shop_rank=1
	s.trade.generate(s.day,24,s.market.flags,s.market.orders)
	check(s.trade.open(s.day,s.market.orders)=="" and s.trade.start_service()=="","pickup starts")
	s=reload_game(s)
	check(Lines.stock(s.inv,o)==4 and s.market.locked(s,o).size()==1,"quality evidence and tags are independent")
	var branch=reload_game(s)
	var selected:={}
	for id in [ordinary,better]: check(Lines.choose(s.inv,o,selected,0,id)=="","explicit selection")
	check(s.market.submit(s,"water",selected)=="" and s.inv.items.has(guest) and s.inv.items.has(personal) and s.inv.items.has(weak) and not s.inv.items.has(better),"fulfil without consuming holds")
	branch.inv.remove(better)
	branch.inv.remove(ordinary)
	check(Lines.stock(branch.inv,o)==2 and branch.market.locked(branch,o).is_empty(),"live count updates when stock disappears")
	var missing=reload_game(branch)
	missing.inv.remove(personal)
	check(Lines.stock(missing.inv,o)==1 and missing.market.submit(missing,"water",selected)!="","stale delivery cannot pay")
	check(missing.market.submit(missing,"water",{},true)=="" and missing.trade.held_for(guest)!="" and missing.inv.items.has(guest),"refund preserves held unit")
	selected.clear()
	for id in [guest,personal]: check(Lines.choose(branch.inv,o,selected,0,id)=="","explicit alternate")
	check(branch.market.submit(branch,"water",selected)=="" and not branch.inv.items.has(guest) and not branch.inv.items.has(personal) and branch.trade.held_for(guest)=="","soft holds fulfil a contract when chosen")
	reload_game(branch)

func weather() -> void:
	var s=Session.new()
	s.new_game(2)
	var names:={}
	for date in range(1,57):
		s.day.day=date
		var label:String=s.weather_name()
		names[label]=true
		for h in [7.,13.,18.,21.]:
			var air:Dictionary=Climate.sample(s,h)
			check((air.rain>0)==(label in ["雨天","暴雨","酸雨"]),"rain "+label)
	check(names.size()==7,"all weather")
	s.day.day=16
	s.flow.stage="trading"
	s.flow.rank=2
	s.day.cash=64
	check(Stock.checkout(s,["water","meal"],0)!="" and s.flow.deliveries.is_empty() and s.day.cash==64,"basket atomic")
	check(Stock.checkout(s,["water"],0)=="" and s.day.cash==0 and s.flow.deliveries[0].eta==18,"port delay and one 50 G freight fee")
	var data:Dictionary=s.dump()
	data.flow.serial=0
	check(not Session.new().restore(data),"reject duplicate delivery")
	data=s.dump()
	data.flow.flags.reply=12
	check(not Session.new().restore(data),"reject bad reply")
	data.flow.erase("stage")
	check(not Session.new().restore(data),"reject broken flow")

func visits() -> void:
	for rank in range(1,8):
		var s=Session.new()
		s.new_game(508)
		s.flow.stage="trading"
		s.flow.rank=rank
		s.market.flags.shop_rank=rank
		for date in range(2,58):
			s.day.day=date
			s.day.shop="fresh"
			s.market.morning(s)
			s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
			check(s.trade.total in [rank+2,rank+3] and s.trade.queue.size()==s.trade.total,"count")
			for g in s.trade.queue:
				if not g.has("rate"): continue
				check(g.qty==1 and g.rate>=65 and g.rate<=180,"open quantity")
				var price:Array=s.trade._guests().prices.get(g.id,[])
				if not price.is_empty(): check(g.budget>=price[0] and g.budget<=price[1],"budget "+g.id)
			if date==23:
				var copy=reload_game(s)
				check(copy.trade.queue==s.trade.queue,"quotes survive saves")
