extends SceneTree
## v0.19 counter and delivery integration. No user saves or slot changes.
const Session=preload("res://core/session.gd")
const Food=preload("res://pack/consumables.gd")
const Lines=preload("res://shop/order_lines.gd")
const Main=preload("res://main.gd")
const Grid=preload("res://ui/sale_grid.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		push_error("trade 019 "+label)
		failures+=1

func _initialize() -> void:
	run.call_deferred()

func trading(day:=23):
	var s=Session.new()
	s.new_game(72)
	s.day.day=day
	s.day.cash=100
	s.flow.stage="trading"
	s.flow.rank=3
	s.trade.event_driven=true
	s.market.flags.shop_rank=3
	s.market.morning(s)
	return s

func water(s,quality:float,proof:int,ml:=500,loc:="bag") -> Dictionary:
	var uid:String=s.inv.add("water_large" if ml>500 else "water",loc,44,"街角")
	check(uid!="","bottle placed")
	var bottle:Dictionary=s.inv.items[uid]
	bottle.quality=quality
	bottle.proof=proof
	bottle.ml=ml
	return bottle

func customer(s,minimum:=60,budget:=100) -> void:
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.trade.queue=[{"id":"keeper","name":"街坊","kind":"water","story":false,"seller":false,
		"line":"家里断水了。","more":"能喝的。","offers":[],"rate":100,"water_min":minimum,"budget":budget}]
	check(s.trade.open(s.day,s.market.orders)=="" and s.trade.start_service()=="","visit")

func reload_game(s):
	var copy=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))),"save / reload "+str(s.day.day))
	return copy

func required_fields() -> void:
	var s=trading()
	var data:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	check(Session.new().restore(data),"current ledger and empty optional tables load")
	for section in ["day","trade","market","industry"]:
		for field in data[section]:
			var incomplete:Dictionary=data.duplicate(true)
			incomplete[section].erase(field)
			check(not Session.new().restore(incomplete),"reject missing "+section+"."+field)
	s.market.accounts.push_front(s.market.balance(s))
	s.market._trace({"kind":"cup","q":50,"origin":"旧港"},"路人",s.day.day)
	check(Session.new().restore(s.dump()),"complete sales and account records")
	for field in ["balanced","buyers","sales"]:
		var incomplete:Dictionary=s.dump()
		incomplete.market.accounts[0].erase(field)
		check(not Session.new().restore(incomplete),"reject incomplete account "+field)
	for field in ["day","material"]:
		var incomplete:Dictionary=s.dump()
		incomplete.market.best.cup.erase(field)
		check(not Session.new().restore(incomplete),"reject incomplete quality record "+field)

func quotes() -> void:
	var s=trading()
	customer(s,-1)
	var a:=water(s,5,0)
	var b:=water(s,99,0)
	check(s.trade.unit_offer(s.inv,a.id)==s.trade.unit_offer(s.inv,b.id) and s.trade.unit_offer(s.inv,b.id)>0,"T49 unknown evidence")
	s.trade.queue[0].water_min=60
	check(s.trade.offer_amount(s.inv,b.id)==0,"unknown cannot meet drinking requirement")
	b.proof=1
	check(s.trade.unit_offer(s.inv,b.id)==40,"basic result uses lowest tier")
	s.trade.queue[0].water_min=75
	check(s.trade.unit_offer(s.inv,b.id)==0,"basic cannot meet premium threshold")
	b.proof=2
	check(s.trade.unit_offer(s.inv,b.id)==120,"known pure result")
	var first:String=s.trade.visit_key()
	s=reload_game(s)
	check(s.trade.visit_key()==first and s.trade.unit_offer(s.inv,b.id)==120,"T05 visit locked")
	s=trading()
	customer(s,60)
	a=water(s,68,1,7)
	b=water(s,69,1,6)
	var tiny:Dictionary=s.trade.selection(s.inv,[a.id])
	check(tiny.price==0 and tiny.error!="" and s.trade.sell_group(s,[a.id])!="","T51 tiny sale rejected")
	check(s.trade.selection(s.inv,[a.id,b.id,a.id]).price==1,"T51 aggregate before flooring")
	check(s.trade.sell_group(s,[a.id,b.id])=="" and s.day.cash==101,"T51 exact grouped proceeds")
	s.flow.close(s)
	check(s.flow.report.units==2 and s.flow.report.net==1 and s.flow.report.count==1,"T20 unique receipt")
	s=reload_game(s)
	check(s.flow.ack(s) and not s.flow.ack(s) and s.day.cash==101,"T20 ack is not payment")

func lab() -> void:
	var s=trading()
	check(s.market.execute(s,"accept:lab")=="" and s.day.cash==600,"lab deposit")
	check(s.market.execute(s,"accept:lab")!="" and s.day.cash==600,"no repeat deposit")
	var o:Dictionary=s.market.orders.lab
	var bottles:=[]
	for i in 4: bottles.append(water(s,91,2,1000,"shelf" if i<2 else "kitchen"))
	var final:=water(s,88,0,1000)
	check(s.market.toggle_tag(s,o.id,final.id)=="" and Lines.stock(s.inv,o)==4000,"T53 tags do not certify water")
	s.power.energy=1
	check(Food.test_batch(s.inv,[final.duplicate(true)],s.power)=="" and Lines.stock(s.inv,o)==5000,"T53 certified stock")
	check(Food.drink(s.inv,s.body,final.duplicate(true),200)=="" and Lines.stock(s.inv,o)==4800,"T53 current millilitres")
	s=reload_game(s)
	check(s.power.energy==0 and Lines.stock(s.inv,o)==4800 and s.market.tagged(s.inv.items[final.id],"lab"),"T59 partial volume and tag persist")
	s.day.day=24
	s.market.morning(s)
	s.trade.generate(s.day,72,s.market.flags,s.market.orders)
	check(s.trade.open(s.day,s.market.orders)=="","T03 open")
	for i in 10:
		if s.trade.current().get("pickup")=="lab": break
		s.trade.start_service()
		if s.trade.current().get("important",false): s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	s.trade.start_service()
	check(s.trade.current().get("pickup")=="lab","pickup occupies visit")
	var draft:={}
	for bottle in bottles+[final]: check(Lines.choose(s.inv,o,draft,0,bottle.id)=="","select bottle")
	check("200" in s.market.submit(s,o.id,draft) and s.day.cash==600,"short order does not collect")
	var spare:=water(s,85,3,250)
	Lines.choose(s.inv,o,draft,0,spare.id)
	check("分装" in s.market.submit(s,o.id,draft) and s.inv.items.has(spare.id),"cannot overdeliver")
	Food.drink(s.inv,s.body,spare.duplicate(true),50)
	check(s.market.submit(s,o.id,draft)!="" and s.inv.items.has(spare.id),"stale draft rejected")
	draft.erase(spare.id)
	Lines.choose(s.inv,o,draft,0,spare.id)
	check(s.market.submit(s,o.id,draft)=="" and s.day.cash==2900 and s.market.orders.is_empty(),"T53 collect 2300 exactly once")
	check(s.market.submit(s,o.id,draft)!="" and s.day.cash==2900,"duplicate submission")
	check(s.trade.report(s).net==2300 and s.trade.report(s).completed==1,"T20 deposit not recounted")

func evidence() -> void:
	var s=trading()
	var o:Dictionary=s.market.offer(s)
	var a:=water(s,80,3)
	var b:=water(s,90,2,500,"shelf")
	var jug:String=s.inv.add("bottle","kitchen",50,"旧街")
	var target:Dictionary=s.inv.items[jug]
	check(Lines.stock(s.inv,o)==500,"T52 no paper averaging")
	check(Food.pour(s.inv,a.duplicate(true),target.duplicate(true),500)=="","T52 first transfer")
	check(Food.pour(s.inv,b.duplicate(true),target.duplicate(true),500)=="" and Lines.stock(s.inv,o)==0,"T52 mixed needs proof")
	s.power.energy=1
	check(Food.test_batch(s.inv,[target.duplicate(true)],s.power)!="" and s.power.energy==1,"T52 water in a cabinet is out of reach")
	check(s.inv.move(jug,"bag")=="" and s.inv.items[jug].ml==1000,"T52 bring the original jug to the station")
	check(Food.test_batch(s.inv,[s.inv.items[jug].duplicate(true)],s.power)=="" and Lines.stock(s.inv,o)==1000,"T52 real blend reaches 85")
	var two:={"lines":[{"kind":"water","qty":1,"min_q":60},{"kind":"water","qty":1,"min_q":60}]}
	var full:=water(s,89,3)
	var draft:={}
	check(Lines.choose(s.inv,two,draft,0,full.id)=="" and Lines.choose(s.inv,two,draft,1,full.id)!="","same UID cannot serve two rows")
	check(Lines.check(s.inv,two,draft).error!="" and Lines.check(s.inv,two,draft).counts==[1,0],"all rows required")
	Food.drink(s.inv,s.body,full.duplicate(true),1)
	check(Lines.stock(s.inv,two.lines[0])==0,"by-bottle contracts require full packages")

func appointments() -> void:
	var s=trading()
	customer(s,-1)
	check(s.market.offer_booking(s,s.trade.current()).is_empty(),"第一次上门不能直接预订")
	s.trade.memories.keeper={"date":s.day.day-1,"visits":1,"last":"sold","kind":"water"}
	var machine:Dictionary=s.market.offer_booking(s,s.trade.current())
	var a:=water(s,80,0)
	check(Lines.valid(s.inv,machine) and Lines.amount(s.inv,machine,a)==1,"only explicit utility-water contracts waive proof")
	s.trade.queue[0].water_min=60
	var drinking:Dictionary=s.market.offer_booking(s,s.trade.current())
	check(Lines.amount(s.inv,drinking,a)==0,"ordinary water bookings require proof")
	s.trade.queue[0].kind="meal"
	s.trade.queue[0].both=true
	var pair:Dictionary=s.market.offer_booking(s,s.trade.current())
	check(Lines.rows(pair).size()==2 and Lines.valid(s.inv,pair),"two requested categories retained on booking")
	var meal:String=s.inv.add("meal","bag",80,"街坊")
	var selected:={}
	check(Lines.choose(s.inv,pair,selected,0,meal)=="" and Lines.check(s.inv,pair,selected).error!="","food alone cannot discharge a combined order")
	a.proof=1
	check(Lines.choose(s.inv,pair,selected,1,a.id)=="" and Lines.check(s.inv,pair,selected).error=="","certified drink completes pair")

func stack_tags() -> void:
	var s=trading()
	var o:={"id":"cards","kind":"card","qty":1,"min_q":1}
	s.market.orders.cards=o
	var a:String=s.inv.add("card","bag",70,"码头")
	var b:String=s.inv.add("card","bag",70,"街坊")
	check(s.inv.merge_stack(a,b)=="" and s.inv.stack(a).size()==2,"stack fixture")
	check(s.market.toggle_tag(s,o.id,a)=="" and s.inv.stack(a)==[a],"mark one card, separate its UID")
	check(s.market.locked(s,o).size()==1 and Lines.stock(s.inv,o)==2,"sibling stock unaffected")
	check(s.inv.merge_stack(a,b)!="","different reservations cannot stack")
	check(s.market.toggle_tag(s,o.id,a)=="" and s.inv.merge_stack(a,b)=="","unmark before merging again")
	for i in 200:
		if s.inv.add("card","bag",70,"码头")=="": break
	check(s.market.toggle_tag(s,o.id,a)!="" and s.inv.stack(a).size()==2 and s.market.locked(s,o).is_empty(),"no partial tag when split would overfill bag")

func visits() -> void:
	var s=trading(4)
	s.trade.generate(s.day,72,s.market.flags,s.market.orders)
	s.trade.open(s.day,s.market.orders)
	s.trade.start_service()
	check(s.trade.early_close(s.day)=="" and s.trade.current().id=="rain","T03 ordinary leaves, mandatory arrives")
	s.trade.start_service()
	check(s.trade.dismiss(s.day)!="" and s.trade.early_close(s.day)!="" and s.trade.conclude(s.day)!="","T05 no bypass")
	check(s.trade.answer_rain(s.day,2)=="" and s.trade.answer_rain(s.day,0)!="","one answer")
	s=reload_game(s)
	check(s.trade.conclude(s.day)=="" and s.day.shop=="closed","T03 end after last node")
	s.flow.close(s)
	check(s.flow.report.arrived==2,"cancelled guests do not count")
	s.day.day=8
	s.trade.generate(s.day,72,s.market.flags,s.market.orders)
	check(s.trade.queue.any(func(g):return g.id=="rain_return" and "别急着骂" in g.line),"revisit remembers tone")
	s=trading(23)
	for i in 10:
		var id:="guest%d"%i
		s.market.orders[id]={"id":id,"name":"街坊","total":80,"deposit":20,"kind":"cup","min_q":1,"qty":1,"due":24}
	check(s.market.offer(s).due==25,"full calendar moves next appointment")
	s.day.day=24
	s.trade.generate(s.day,72,s.market.flags,s.market.orders)
	check(s.trade.queue.size()==10 and s.trade.queue.all(func(g):return g.has("pickup")),"T05 all ten commitments preserved")

func worker() -> void:
	for kept in [false,true]:
		var s=trading(3)
		var t=s.trade
		t.generate(s.day,72,s.market.flags,s.market.orders)
		t.open(s.day,s.market.orders)
		for i in 10:
			if t.current().get("id")=="dockworker": break
			t.dismiss(s.day)
		t.start_service()
		check(t.current().get("id")=="dockworker" and s.market.execute(s,"accept:worker")!="","listen before promising food")
		t.greet(s)
		t.hear(s.day)
		var meal:String=s.inv.add("meal","bag",62,"街口")
		check(not meal.is_empty() and s.market.execute(s,"accept:worker")!="","cannot take an order on the first visit, even with food")
		t.dismiss(s.day)
		if s.day.shop=="open": t.early_close(s.day)
		s.day.day=5
		s.day.hour=7
		s.day.shop="fresh"
		s.market.morning(s)
		t.generate(s.day,72,s.market.flags,s.market.orders)
		var returning:int=t.queue.find_custom(func(g):return g.get("returning_worker",false))
		check(returning>=0,"the worker comes back after a missed meal")
		if returning<0: return
		t.queue.push_front(t.queue.pop_at(returning))
		t.open(s.day,s.market.orders)
		t.start_service()
		t.greet(s)
		check(s.market.execute(s,"accept:worker")!="","hearing the first visit cannot commit today")
		t.hear(s.day)
		check(s.market.execute(s,"accept:worker")=="" and s.market.execute(s,"accept:worker")!="","one food promise")
		t.dismiss(s.day)
		if s.day.shop=="open": t.early_close(s.day)
		s.day.day=6
		s.day.hour=7
		s.day.shop="fresh"
		s.market.morning(s)
		t.generate(s.day,72,s.market.flags,s.market.orders)
		t.open(s.day,s.market.orders)
		for i in 10:
			if t.current().get("pickup")=="worker": break
			t.start_service()
			if t.current().get("id")=="rain":
				t.answer_rain(s.day,1)
				t.conclude(s.day)
			else: t.dismiss(s.day)
		t.start_service()
		var selection:={}
		if kept:
			check(Lines.choose(s.inv,s.market.orders.worker,selection,0,meal)=="","pledged meal")
		check(s.market.submit(s,"worker",selection,not kept)=="" and s.day.cash==(105 if kept else 100),"worker pickup")
		s=reload_game(s)
		s.day.day=8
		s.trade.generate(s.day,72,s.market.flags,s.market.orders)
		check(s.trade.queue.any(func(g):return g.id=="dockreturn")==kept,"delivery determines worker return")

func off_hours() -> void:
	var s=trading(2)
	s.trade.generate(s.day,72,s.market.flags,s.market.orders)
	s.trade.teach()
	check(not s.coast.unlocked(s) and not s.coast.available(s),"D2 tutorial comes before local trade")
	s.trade.open(s.day,s.market.orders)
	s.trade.start_service()
	s.trade.dismiss(s.day)
	check(s.coast.unlocked(s) and not s.coast.available(s),"D2 defer samples to off hours")
	s=trading(8)
	var uid:String=s.inv.add("beer","bag",71,"旧港")
	var beer:Dictionary=s.inv.items[uid]
	var o:Dictionary=s.market.offer(s)
	check(o.kind=="beer" and s.market.execute(s,"accept:"+o.id)=="","bottled order")
	beer.order=o.id
	check(not Session.new().restore(s.dump()),"reject a hard reservation in a tagged inventory")
	beer.erase("order")
	check(s.market.toggle_tag(s,o.id,uid)=="","tag the bottle")
	s=reload_game(s)
	beer=s.inv.items[uid]
	check(not beer.has("order") and s.market.tagged(beer,o.id),"a soft tag survives reload")
	beer.personal=true
	s.feet=Vector2(1497,615)
	s.level=1
	check(s.coast.land(s,"","R"),"reach Reed Bay")
	s.coast.foot=s.coast.MEET
	var quote:Dictionary=s.coast.offer(s,uid)
	check(quote and "自留" in quote.row.warning,"tagged, personally kept item may still be offered")
	var cash:int=s.day.cash
	check(Food.drink(s.inv,s.body,beer.duplicate(true),1)=="","sample bottle partly consumed")
	check(s.coast.sell(s,quote)!="" and s.day.cash==cash and s.inv.items.has(uid),"incomplete package invalidates the buyer quote")
	check(not s.market.pickup_ready(s,o) and s.market.tagged(beer,o.id),"no partial bottles in contract stock")
	var bread:String=s.inv.add("bread","bag",71,"旧港")
	s.inv.items[bread].age=Food.LIFE
	check(not s.coast.free_stock(s,s.inv.items[bread]),"spoiled goods excluded from off-hours handover")
	var cup:String=s.inv.add("cup","shelf",50,"旧港")
	check(s.coast.offer(s,cup).is_empty() and s.day.cash==cash,"goods left at home unavailable in port")
	s.coast.foot=s.coast.BOARD
	check(s.coast.land(s,"R","") and not s.coast.voyage and s.inv.items.has(cup),"walk away without remote sale")
	customer(s)
	s=reload_game(s)
	check(s.trade.report(s).net==0 and s.trade.report(s).count==0,"pre-opening samples and deposits excluded from trading session")

func coffee() -> void:
	var s=trading(16)
	check(s.market.execute(s,"accept:coffee")=="" and s.day.cash==200,"coffee deposit")
	var o:Dictionary=s.market.orders.coffee
	var list:=[]
	for i in 3:
		var uid:String=s.inv.add("coffee","shelf",40,"街坊")
		check(s.market.toggle_tag(s,"coffee",uid)=="","mark original coffee")
		list.append(uid)
	s.trade.generate(s.day,72,s.market.flags,s.market.orders)
	s.trade.queue=[s.trade.coffee_guest()]
	s.trade.open(s.day,s.market.orders)
	s.trade.start_service()
	var one:Dictionary=s.trade.selection(s.inv,list.slice(0,1))
	check(one.price==180 and one.error=="" and s.day.cash==200,"ordinary visitor accepts one bag without changing contract")
	check(s.trade.sell_group(s,list)=="" and s.day.cash==740,"sell marked coffee for 540")
	check(Lines.stock(s.inv,o)==0 and s.market.orders.coffee.due==17,"coffee sold without changing due date")
	s.day.day=17
	s.day.hour=7
	s.day.shop="fresh"
	s.market.morning(s)
	s.trade.generate(s.day,72,s.market.flags,s.market.orders)
	s.trade.open(s.day,s.market.orders)
	for i in 10:
		if s.trade.current().get("pickup")=="coffee": break
		s.trade.start_service()
		if s.trade.current().get("important",false): s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	s.trade.start_service()
	check(s.trade.current().get("pickup")=="coffee","pickup still arrives when stock is empty")
	var broken=reload_game(s)
	broken.day.cash=27
	check(broken.market.submit(broken,"coffee",{},true)=="" and broken.day.cash==0,"refund available cash")
	check(broken.market.refunds.get("coffee")==73 and broken.market.debt==73,"unpaid refund belongs to coffee order")
	broken=reload_game(broken)
	check(broken.market.submit(broken,"coffee",{},true)!="" and broken.market.debt==73,"cannot refund a second time")
	broken.day.post(100,"零售","客人")
	check(broken.market.execute(broken,"pay")=="" and broken.day.cash==27 and broken.market.refunds.is_empty(),"settle only the remaining balance")
	var selection:={}
	for i in 3:
		var replacement:String=s.inv.add("coffee","shelf",50,"替代品")
		check(Lines.choose(s.inv,o,selection,0,replacement)=="","select replacement")
		if i==1: check("还差 1" in s.market.submit(s,"coffee",selection) and s.day.cash==740,"two coffees short one")
	check(s.market.submit(s,"coffee",selection)=="" and s.day.cash==1000,"three replacements collect 260")
	check(s.market.orders.is_empty() and s.market.flags.coffee_result=="kept","completed contract removed")

func multiline() -> void:
	for date in [14,18]:
		var s=trading(date)
		var clinic:bool=date==18
		var sample:=""
		if clinic:
			check(s.market.offer(s).is_empty(),"clinic needs a real source")
			sample=s.inv.add("distilled","bag",60,"蒸馏样品")
		var o:Dictionary=s.market.offer(s)
		check(o.id==("clinic" if clinic else "repair") and o.lines.size()==2,"named two-row order")
		check(s.market.execute(s,"accept:"+o.id)=="" and s.day.cash==100+o.deposit,"multi-row deposit")
		var selected:={}
		for n in o.lines.size():
			var line:Dictionary=o.lines[n]
			for j in line.qty:
				var uid:String=sample if clinic and n==0 and j==0 else s.inv.add(line.kind,"shelf" if n==0 else "kitchen",60,"配货")
				check(uid!="","stock for both rows")
				if clinic and n==0:
					check(Lines.amount(s.inv,line,s.inv.items[uid])==0,"distilled water requires independent proof")
					s.inv.items[uid].proof=2
				check(Lines.choose(s.inv,o,selected,n,uid)=="","select row from real stock")
			if n==0: check(Lines.check(s.inv,o,selected).error!="","cannot submit only the first row")
		check(Lines.check(s.inv,o,selected).error=="" and s.market.pickup_ready(s,o),"all rows ready")
		s=reload_game(s)
		s.day.day=o.due
		s.market.morning(s)
		s.trade.generate(s.day,72,s.market.flags,s.market.orders)
		s.trade.open(s.day,s.market.orders)
		for i in 10:
			if s.trade.current().get("pickup")==o.id: break
			s.trade.start_service()
			if s.trade.current().get("important",false): s.trade.conclude(s.day)
			else: s.trade.dismiss(s.day)
		s.trade.start_service()
		check(s.market.submit(s,o.id,selected)=="" and s.day.cash==100+o.total,"physical multi-row delivery")
		check(s.inv.owned().is_empty() and s.market.orders.is_empty(),"both lines consumed once")

func tap_grid(grid,point:Vector2) -> void:
	var mouse:=InputEventMouseButton.new()
	mouse.position=point
	mouse.button_index=MOUSE_BUTTON_LEFT
	for down in [true,false]:
		mouse.pressed=down
		grid._gui_input(mouse)

func bin_action(grid,id:String,op:String) -> void:
	var row:Rect2=grid._headers[id]
	grid._scroll_by(row.position.y-grid._scroll-40.)
	tap_grid(grid,row.get_center()+grid._clip.position-Vector2(0,grid._scroll))
	tap_grid(grid,grid._bin_actions()[op].get_center())

func cabinets() -> void:
	var game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	var s=game.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.day.day=9
	s.day.cash=5000
	s.market.flags.shop_rank=3
	s.level=1
	s.feet=Vector2(732,615)
	var f=s.facilities
	check(f.buy(s,"cabinet")=="","cabinet blueprint")
	var materials:=[]
	for kind in f.PLANS.cabinet[3]:
		for i in f.PLANS.cabinet[3][kind]: materials.append(s.inv.add(kind,"bag",70,"木工房"))
	check(f.place(s,"cabinet",materials,720,1,1,false)=="","place sales cabinet")
	if not f.units.has("unit_1"):
		game.queue_free()
		return
	var id:="unit_1"
	var a:=water(s,85,3,500,id)
	check(s.inv.sale_locations()==["bag","shelf","kitchen",id] and s.inv.sellable(a),"cabinet enters retail room")
	game._sync(true)
	game.show_page("counter_stock")
	var grid=game.panel.get_children().filter(func(node):return node is Grid).front()
	check(grid._bin_actions().is_empty(),"no cabinet editing controls in normal inventory")
	tap_grid(grid,grid._filter_rect.get_center())
	check(grid._managing and grid._bin_actions().size()==4,"single toolbar for selected cabinet")
	bin_action(grid,id,"up")
	check(s.inv.sale_locations()==["bag","shelf",id,"kitchen"],"ordinary cabinet moves above secondary cabinet")
	bin_action(grid,id,"up")
	check(s.inv.sale_locations()==["bag","shelf",id,"kitchen"],"bag and main shelf are fixed")
	bin_action(grid,id,"name")
	check(is_instance_valid(grid._name_edit),"cabinet name input")
	if is_instance_valid(grid._name_edit): grid._name_edit.text_submitted.emit("明日订单")
	await process_frame
	check(s.inv.bin_name(id)=="明日订单" and s.inv.bin_name()!="明日订单","cabinet-specific name")
	bin_action(grid,id,"private")
	check(not s.inv.bin_enabled(id) and not s.inv.sellable(a),"mark cabinet for personal use")
	tap_grid(grid,grid._filter_rect.get_center())
	check(id not in grid._locations and grid._stock.is_empty(),"personal cabinet hidden outside management")
	grid._manager(true)
	bin_action(grid,id,"private")
	grid._manager(false)
	check(s.inv.sellable(a) and grid._stock.size()==1,"re-enable cabinet without moving items")
	game.command("back")
	var copy=reload_game(s)
	check(copy.inv.sale_locations()==["bag","shelf",id,"kitchen"] and copy.inv.bin_name(id)=="明日订单","order and name persisted")
	check(copy.inv.items.has(a.id) and copy.inv.items[a.id].loc==id,"cabinet stock persisted")
	var line:={"kind":"water","qty":1,"ml":500,"min_q":85}
	check(f.place(s,id,[],1162,1,1,false)=="","move stocked cabinet out of sales room")
	check(not s.inv.sellable(a) and id not in s.inv.sale_locations(),"non-sales room excluded")
	check(Lines.stock(s.inv,line)==500 and s.inv.items[a.id].loc==id,"owned storage still counts for contract")
	s.feet.x=1174
	check(f.place(s,id,[],720,1,1,false)=="","return cabinet to sales room")
	check(s.inv.sellable(a) and s.inv.sale_locations()[2]==id,"moving back restores sale eligibility and order")
	customer(s)
	var b:=water(s,70,1)
	game.show_page("retail")
	grid=game.panel.get_children().filter(func(node):return node is Grid).front()
	grid._select([b.id,a.id])
	check(grid._quote.items.size()==2,"cabinet selection")
	# Inject an invalidated location after preview to exercise commit-time validation.
	var versions:Dictionary=game.panel.get_meta("sale_versions").duplicate(true)
	f.units[id].x=1162
	s.inv.sync_cabinets(f.units)
	var cash:int=s.day.cash
	check(s.trade.sell_group(s,[b.id,a.id],versions)!="" and s.day.cash==cash,"lost eligibility cancels whole sale")
	grid._refresh()
	check(id not in grid._locations and game.panel.sale_ids==[b.id] and s.inv.items.has(a.id),"only stale selection is removed")
	game.queue_free()
	await process_frame

func counter_ui() -> void:
	var game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	var s=game.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.day.day=3
	s.day.cash=100
	s.market.flags.shop_rank=2
	s.level=1
	s.feet=Vector2(624,615)
	game._sync(true)
	var a:=water(s,70,1,500)
	var b:=water(s,60,1,500,"shelf")
	game.show_page("counter_stock")
	var grid=game.panel.get_children().filter(func(node):return node is Grid).front()
	check(grid._read_only and grid._stock.size()==2 and not grid._eligible(a.id),"non-trading stock view")
	check(root.gui_get_focus_owner()==grid,"keyboard focus on stock view")
	var opened:=InputEventKey.new()
	opened.pressed=true
	opened.keycode=KEY_DOWN
	root.push_input(opened,true)
	opened.keycode=KEY_ENTER
	root.push_input(opened,true)
	check(game.panel.page=="pack" and game.panel.arg=="bag","键盘从库存打开随身包")
	game.command("back")
	check(game.panel.page=="counter_stock","取用后回到理货台")
	grid=game.panel.get_children().filter(func(node):return node is Grid and node.is_visible_in_tree()).front()
	var pt:Vector2=grid._grid_point(b)+grid._clip.position+Vector2(17,17-grid._scroll)
	tap_grid(grid,pt)
	check(game.panel.page=="pack" and game.panel.arg=="shelf" and s.inv.items[b.id].loc=="shelf","鼠标查货打开原柜，不自动拿取")
	game.command("back")
	game.command("back")
	customer(s)
	game.show_page("dialog")
	game.show_page("retail")
	grid=game.panel.get_children().filter(func(node):return node is Grid).front()
	check(root.gui_get_focus_owner()==grid,"keyboard focus on retail")
	check(not grid._grids.has("kitchen") and grid._grids.has("bag") and grid._grids.has("shelf"),"only empty retail bins start folded")
	grid._remember()
	check(not s.inv.window_layout.sale.folded.has("kitchen"),"default collapse is not an explicit preference")
	var c:=water(s,63,1,500,"kitchen")
	grid._refresh()
	check(grid._grids.has("kitchen"),"new stock reopens an automatically folded cabinet")
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed=true
	wheel.position=Vector2(1588,891)
	grid._gui_input(wheel)
	check(grid._scroll==0,"wheel outside stock cannot scroll it")
	var key:=InputEventKey.new()
	key.keycode=KEY_RIGHT
	key.pressed=true
	root.push_input(key,true)
	check(grid._cursor==a.id,"keyboard inspects first item in the bag")
	key.keycode=KEY_A
	key.ctrl_pressed=true
	root.push_input(key,true)
	check(game.panel.sale_ids==[a.id],"select-all respects keyboard focus without a mouse")
	key.ctrl_pressed=false
	key.keycode=KEY_SPACE
	root.push_input(key,true)
	check(game.panel.sale_ids.is_empty(),"keyboard toggles the item without submitting")
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	press.position=grid._clip.position+grid._grids.bag.area.position+Vector2(3,1)
	grid._gui_input(press)
	var motion:=InputEventMouseMotion.new()
	motion.position=grid._clip.get_rect().end-Vector2(16,2)
	grid._gui_input(motion)
	for step in 180: grid._process(1./60.)
	press.pressed=false
	press.position=motion.position
	grid._gui_input(press)
	check(grid._scroll>0 and game.panel.sale_ids==[a.id,b.id,c.id],"drag across three sections keeps the original cell while scrolling")
	check(grid._quote.price==120 and grid._quote.error!="","over budget cannot submit")
	grid._trim()
	check(game.panel.sale_ids==[a.id,b.id] and s.day.cash==100,"trim in reverse section order")
	grid._trim()
	check(game.panel.sale_ids==[a.id,b.id,c.id],"undo trim")
	grid._select([c.id],true)
	check(grid._quote.price==80,"T50 two selected")
	var old:Dictionary=game.panel.get_meta("sale_versions").duplicate(true)
	game.command("trade_pack")
	check(game.panel.page=="pack","T50 independent pack")
	Food.drink(s.inv,s.body,a.duplicate(true),200)
	check(s.trade.sell_group(s,[a.id,b.id],old)!="" and s.day.cash==100,"T50 old quote invalid")
	game.command("back")
	check(game.panel.page=="retail" and game.panel.sale_ids==[b.id] and s.trade.serving,"T50 retain remaining selection")
	grid=game.panel.get_children().filter(func(node):return node is Grid).front()
	check("余量" in grid._stale,"show the reason for stale bottle quote")
	grid._select([a.id])
	check(grid._quote.price==64 and s.trade.current().budget==100,"T50 fixed budget and new quote")
	game.command("sell_group")
	game.command("sell_group")
	check(s.day.cash==164 and not s.inv.items.has(a.id) and not s.inv.items.has(b.id),"T06 only one settlement")
	game.queue_free()

func run() -> void:
	required_fields()
	quotes()
	evidence()
	lab()
	appointments()
	stack_tags()
	visits()
	worker()
	off_hours()
	coffee()
	multiline()
	await cabinets()
	counter_ui()
	await process_frame
	print("Trade 019 ",checks," checks, ",failures," failed")
	quit(int(failures>0 or checks<233))
