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
	check(s.trade.hold(s.inv,guest,"bar")=="" and s.market.pickup_notice(s,o)=="含给酒吧老板留的 1 件","only regular stock available")
	s.inv.set_mark([personal],"personal",true)
	var weak:String=s.inv.add("water","kitchen",32,"低品质")
	var better:String=s.inv.add("water","kitchen",82,"好货")
	var ordinary:String=s.inv.add("water","shelf",75,"现货")
	s=reload_game(s)
	check(s.market.pickup_ready(s,o) and s.market.pickup_notice(s,o)=="","ordinary stock first even at higher quality")
	check(s.market.execute(s,"lock:water")=="" and s.inv.items[ordinary].order=="water","manual order mark prefers unheld stock")
	var branch=reload_game(s)
	check(s.market.resolve_due(s,o) and s.inv.items.has(guest) and s.inv.items.has(personal) and s.inv.items.has(weak) and not s.inv.items.has(better),"fulfil without consuming holds")
	branch.inv.remove(better)
	branch.inv.remove(ordinary)
	var note:String=branch.market.pickup_notice(branch,o)
	check(note.contains("酒吧老板") and note.contains("自留") and branch.market.locked(branch,o).is_empty(),"preview combined holds without moving stock")
	var missing=reload_game(branch)
	missing.inv.remove(personal)
	check(not missing.market.pickup_ready(missing,o) and missing.market.pickup_notice(missing,o)=="","no hold warning for a refund")
	check(not missing.market.resolve_due(missing,o) and missing.trade.held_for(guest)!="" and missing.inv.items.has(guest),"refund preserves held unit")
	check(branch.market.resolve_due(branch,o) and not branch.inv.items.has(guest) and not branch.inv.items.has(personal) and branch.trade.held_for(guest)=="","soft holds fulfil a contract when necessary")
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
