extends SceneTree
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
	while not s.trade.current().is_empty() and s.trade.current().id!="coffee_rush":
		s.trade.start_service()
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
			check(offer.kind=="coffee" and offer.amount==-100 and s.records.counter.deal(s,offer.id,offer.amount).begins_with("咖啡已入包"),"replace")
			s=reload_game(s)
		s.finish(true)
		check(s.day.cash==840 and s.inv.count_kind("coffee")==3,"300 replenishment")
	elif path=="debt":
		s.day.post(-1110,"采购","补货")
	check(s.close_day()=="" and s.day.day==17,"morning")
	check(s.trade.queue.any(func(g):return g.get("pickup")=="coffee"),"customer arrived")
	var order:Dictionary=s.market.orders.coffee
	check(s.market.resolve_due(s,order)==(path in ["keep","replace"]),"resolve "+path)
	s=reload_game(s)
	check(not s.market.resolve_due(s,order) and not s.market.orders.has("coffee"),"once")
	check(s.day.cash=={"keep":860,"replace":1100,"refund":1040,"debt":0}[path],"balance "+path+" "+str(s.day.cash))
	if path=="debt":
		check(s.market.debt==70,"70 pending")
		s.day.post(105,"零售","余额")
		s.market.settle(s)
		s.market.settle(s)
		check(s.market.debt==0 and s.day.cash==35,"pay pending once")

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
	s.day.cash=14
	check(Stock.checkout(s,["water","meal"],0)!="" and s.flow.deliveries.is_empty() and s.day.cash==14,"basket atomic")
	check(Stock.checkout(s,["water"],0)=="" and s.flow.deliveries[0].eta==18,"port delay")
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
