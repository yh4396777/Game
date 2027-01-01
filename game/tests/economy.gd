extends SceneTree
## Economic regression tests use in-memory sessions. The multi-day runs cross
## actual map thresholds but treat travelling and successful returns as inputs.
const Session = preload("res://core/session.gd")
const Store = preload("res://core/save_store.gd")
const Panels = preload("res://ui/panels.gd")
const Workshop = preload("res://shop/workshop.gd")
const Supplies = preload("res://shop/supplies.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool,what: String) -> void:
	if value: passed+=1
	else:
		failed+=1
		push_error("Economy: "+what)

func _run() -> void:
	for case in [_orders,_cash,_forecast,_draws,_plans,_stock_projection,_lines,_automation,_clerks,_contracts,_margins,_freight,_screens,_runs]:
		if case.call()!=true: _check(false,"Interrupted "+case.get_method())
	await process_frame
	print("Economy: %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))

func _session(day := 1,seed_value := 2) -> Session:
	var s := Session.new()
	s.day.day=day
	s.start(seed_value)
	return s

func _clone(s: Session) -> Session:
	var data: Dictionary = JSON.parse_string(JSON.stringify(s.dump()))
	_check(Store.new("qa_ledger_no_io")._valid(data),"save validation d%d" % s.day.day)
	var copy := Session.new()
	_check(copy.restore(data),"JSON roundtrip")
	return copy

func _night(s: Session) -> void:
	if s.day.hour<22: s.day.wait_until(22)
	_check(s.close_day()=="","settle")
	_check(s.market.accounts[0].balanced and s.day.cash>=0,"cash reconciliation")

func _orders() -> bool:
	var s := _session(16)
	var m = s.market
	s.trade._tao_due=16
	_check(s.trade.open(s.day)=="" and s.trade.start_service()=="","Tao service")
	var bottle: String = s.inv.add("water","shelf",80,"day 16")
	s.inv.items[bottle].cost=12
	_check(s.trade.suggested(s.inv,s.inv.items[bottle])==50,"premium water")
	var proposal: Dictionary = m.offer(s,true)
	_check(proposal.total==44 and proposal.deposit==9,"fixed Tao price")
	_check(m.execute(s,"accept:tao")=="" and m.execute(s,"accept:tao")!="" and s.day.cash==69,"one deposit")
	_check(m.execute(s,"lock:tao")=="" and s.inv.count_kind("water")==2,"reserve exact lot")
	_check(m.risks(s,[s.inv.items[bottle]])==[{"name":"陶叔","due":proposal.due,"before":0,"after":1}],"selling promised water preview")
	_check(m.execute(s,"donate")=="" and m.execute(s,"donate")=="" and m.execute(s,"donate")!="","bounded relief")
	s.day.rep=71
	var copy := _clone(s)
	_finish_visits(copy)
	copy.day.wait_until(22)
	_check(copy.market.execute(copy,"deliver:tao")=="" and copy.day.cash==104 and copy.day.rep==74,"late delivery old price")
	_check(copy.market.execute(copy,"deliver:tao")!="","no duplicate")
	_night(copy)
	_check(not copy.day.scarce and copy.market.sold_lines.water.sold==44 and copy.market.sold_lines.water.cost==12,"recognize full sale once")
	_check(copy.market.accounts[0].income==44 and copy.market.kept==1,"deposit plus balance")
	return true

func _cash() -> bool:
	var s := _session(5)
	s.day.post(-59,"采购","测试")
	_night(s)
	_check(s.market.rent==49 and s.market.overdue==1 and s.day.cash==0,"grace")
	s.day.sign=true
	_night(s)
	_check(s.market.overdue==2 and s.day.exposure==0,"stall")
	s.day.post(60,"零售","测试")
	_check(s.market.execute(s,"pay")=="" and s.day.cash==11 and s.day.exposure==0,"no reroll on repayment")
	_night(s)
	_check(s.day.exposure==2,"restored next morning")
	var broken: Dictionary = s.dump()
	broken.market.accounts[0].receipts[0].erase("balance")
	_check(not Store.new("qa_ledger_no_io")._valid(broken),"reject truncated historical receipt")
	s.day.post(10,"零售","测试")
	broken=s.dump()
	broken.day.receipts[0].qty=-3
	_check(not Store.new("qa_ledger_no_io")._valid(broken),"reject impossible current receipt")
	var t := _session(1)
	var o: Dictionary = t.market.offer(t)
	_check(t.market.execute(t,"accept:"+o.id)=="","dock deposit")
	for j in 2: t.inv.add("cloth","shelf",80,"test")
	t.market.execute(t,"lock:"+o.id)
	t.day.post(-t.day.cash,"采购","测试")
	for j in 3: _night(t)
	_check(t.market.debt==o.deposit and t.inv.count_kind("cloth")==2 and t.day.rep==44,"refund shortfall")
	var copy := _clone(t)
	copy.day.post(10,"零售","测试")
	copy.market.execute(copy,"pay")
	_check(copy.day.cash==10-o.deposit and copy.market.debt==0 and copy.market.broken==1,"refund once")
	return true

func _forecast() -> bool:
	var s := _session(19)
	var m = s.market
	_check(m.campaign(20).kind=="wood" and m.campaign(25).kind=="medicine" and m.campaign(30).kind=="cloth","next events")
	_night(s)
	_check(s.day.demand=="wood" and s.trade.demand=="wood","commodity draw")
	var copy := _clone(s)
	for i in 2: s.inv.add("wood","shelf",35,"dock")
	var queue: Array = s.trade.queue.duplicate(true)
	m.execute(s,"relieve:wood")
	m.execute(s,"relieve:wood")
	_check(queue==s.trade.queue and s.day.demand=="wood","no same-day reroll")
	_night(s)
	_night(copy)
	_check(s.day.demand=="" and copy.day.demand=="wood","community relief shortens event")
	var premium := _session(16)
	var ordinary := Session.new()
	ordinary.day.day=16
	ordinary.market.given=2
	ordinary.start(2)
	_check(ordinary.trade.queue==premium.trade.queue and not ordinary.day.scarce,"water premium does not create buyers")
	return true

func _plans() -> bool:
	var s := _session()
	var m = s.market
	for q in [80,90,92]: s.inv.add("water","shelf",q,"dock")
	m.orders.test={"id":"test","name":"试单","kind":"water","min_q":80,"qty":2,"deposit":0,"total":80,"due":4}
	for i in 2: m.execute(s,"lock:test")
	m.history=[{"water:1":2},{"water:1":2},{"water:1":2}]
	_check(m.gap(s)[0].need==3,"5 water minus 2 life and 2 locked")
	m.history=[{"water:1":1,"water:80":1}]
	var rows: Array=m.stock_plan(s)
	_check(rows[0].q==80 and rows[0].need==1 and rows[1].need==2,"one item cannot fill two buckets")
	m.history=[]
	m.execute(s,"target:wood:1")
	_check(m.gap(s)[0].kind=="wood","manual target")
	s.trade.open(s.day)
	m.opened(s)
	var history: Array=m.history.duplicate(true)
	m.opened(s)
	_check(m.history==history,"one request history per opening")
	s.trade.start_service()
	var alternative: String=s.inv.add("cup","shelf",56,"dock")
	s.sell(alternative)
	_check(m.misses.size()==1 and m.misses[0].kind=="water" and m.history==history,"substitution retains unmet request")
	s.shortage()
	s.shortage()
	_check(m.misses.size()==2,"shortage idempotence")
	return true

func _stock_session() -> Session:
	var s:=Session.new()
	s.new_game(23)
	s.flow.stage="trading"
	s.flow.rank=2
	s.day.day=5
	s.market.reserve={"meal":0,"water":0}
	for i in s.inv.owned(): s.inv.remove(i.id)
	return s

func _stock_projection() -> bool:
	var s:=_stock_session()
	s.market.history=[{"cloth:80":1,"cloth:1":1}]
	for n in 3: _check(s.inv.add("cloth","shelf",90,"同批")!="","stock graded cloth")
	var rows:Array=s.market.stock_plan(s,true)
	_check(rows.size()==2 and rows[0].q==80 and rows[0].usable==2 and rows[0].need==0 and rows[1].usable==1 and rows[1].need==1,"surplus premium unit appears only in the lower grade")

	s=_stock_session()
	s.market.targets={"cloth":2}
	var due:int=s.day.day+1
	s.market.orders.test={"id":"test","name":"码头","kind":"cloth","min_q":45,"qty":2,"deposit":10,"total":50,"due":due}
	for eta in [due-1,due,due+1]:
		s.flow.supply_serial+=1
		s.flow.deliveries.append({"uid":s.flow.supply_serial,"kind":"cloth","eta":eta,"cost":4})
	var row:Dictionary=s.market.stock_plan(s,true).front()
	_check(row.usable==0 and row.need==2 and row.arrivals.size()==1 and row.arrivals.get(due+1)==1,"only shipments on or before the deadline cover the contract")
	s.flow.deliveries.clear()
	for n in 2: _check(s.inv.add("cloth","shelf",50,"合格现货")!="","stock contract cloth")
	row=s.market.stock_plan(s,true).front()
	_check(row.usable==0 and row.need==2 and row.arrivals.is_empty(),"unmarked contract precedes retail")
	_check(s.market.locked(s,s.market.orders.test).is_empty() and s.inv.count_kind("cloth")==2,"forecast never marks or consumes stock")
	_check(s.market.execute(s,"lock:test")=="" and s.inv.add("cloth","bag",50,"余货")!="","mark one unit explicitly")
	row=s.market.stock_plan(s,true).front()
	_check(row.usable==1 and row.need==1 and s.market.locked(s,s.market.orders.test).size()==1,"an existing mark covers one unit exactly once")

	s=_stock_session()
	s.market.targets={"grain":3}
	_check(s.industry._plant(s,0,s.inv.add("grain_seed","bag",60,"种子"))=="","plant grain")
	_check(s.industry._irrigate(s,0,s.inv.add("raw","bag",60,"灌溉"),false)=="","water the plot")
	row=s.market.stock_plan(s,true).front()
	_check(row.arrivals.is_empty(),"unharvested field is not a confirmed delivery")
	s.industry._grow(s)
	row=s.market.stock_plan(s,true).front()
	_check(row.usable==0 and row.need==3 and row.arrivals.get(s.day.day)==3,"mature crop awaits collection")
	_check(s.industry._collect(s)==3,"collect ripe crop")
	row=s.market.stock_plan(s,true).front()
	_check(row.usable==3 and row.need==0 and row.arrivals.is_empty(),"collected harvest leaves the pending list")

	s=_stock_session()
	s.market.reserve.water=2
	s.market.history=[{"water:80":1}]
	s.level=1
	s.feet=Vector2(preload("res://shop/supplies.gd").DELIVERY_X,615)
	for uid in [1,2]:
		_check(s.inv.add("water","shelf",80,"优质水")!="","stock premium water")
		s.flow.deliveries.append({"uid":uid,"kind":"water","eta":s.day.day,"cost":14})
	s.flow.supply_serial=2
	for taken in 3:
		row=s.market.stock_plan(s,true).front()
		_check(row.usable==taken and row.need==2-taken and row.arrivals.get(s.day.day,0)==2-taken,"standard delivery frees premium reserve, collected %d"%taken)
		if taken<2: _check(Supplies.collect(s,taken+1)=="","claim one bottle")
	return true

func _draws() -> bool:
	# Sample the seeded morning allocator without altering the shop, stock or
	# customer service state. Exclude the story slot from assortment counts.
	var s:=_session()
	var ratios:={4:[1.0,0.0,0.0],11:[0.6,0.4,0.0],19:[0.4,0.35,0.25]}
	for date in ratios:
		s.day.day=date
		var hits:={1:0,40:0,80:0}
		var copies:=0
		for tier in 7:
			s.day.exposure=[0,2,3,4,5,7,8][tier]
			var vendors:=0
			var available:=0
			var valid:=true
			for n in 320:
				var t:=Session.Trade.new()
				t.generate(s.day,1000+n)
				vendors+=int(t.vendor)
				if t.queue.any(func(g): return g.priority>=5): available+=1
				valid=valid and t.level==tier+1 and t.total in [tier+3,tier+4]
				valid=valid and t.queue[0].story and t.queue.size()==t.total and t.total==t.buyers+int(t.vendor)
				for g in t.queue:
					if g.story or g.get("regular",false): continue
					if g.seller:
						valid=valid and g.offers.size()==3
						for lot in g.offers:
							valid=valid and lot.kind not in ["water","meal","raw"] and t.purchase_price(lot.kind,lot.q)==lot.price
						continue
					valid=valid and ((g.min_q==1 and g.qty==1) or (g.min_q==40 and g.qty in [1,2]) or (g.min_q==80 and g.qty in [2,3]))
					hits[g.min_q]+=1
					copies+=1
			_check(valid,"draw rules d%d tier%d" % [date,tier])
			_check(available>0 and absf(float(vendors)/available-[0.20,0.25,0.25,0.25,0.30,0.30,0.35][tier])<0.08,"vendor chance when a slot remains")
		for i in 3:
			_check(absf(float(hits[[1,40,80][i]])/copies-ratios[date][i])<0.04,"category ratio d%d group%d" % [date,i])
	return true

func _lines() -> bool:
	var s := _session(8)
	var a = s.industry
	a.levels.brewery=2
	for q in [92,48]:
		var id: String=s.inv.add("grain","shelf",q,"港口")
		s.inv.items[id].cost=38
	s.market.orders.late={"id":"late","name":"试单","kind":"spirits","min_q":40,"qty":1,"deposit":0,"total":80,"due":9}
	_check(a.execute(s,"schedule:spirits:40:need")=="","set contract mode")
	_check(a.execute(s,"cycle")!="" and s.day.hour==7,"do not start late order")
	a.execute(s,"schedule:spirits:40:all")
	_check(a.execute(s,"cycle")=="" and s.day.hour==8 and a.running(s,"brewery"),"scheduled two-night batch")
	_check(a.execute(s,"cycle")!="" and s.inv.count_kind("grain")==0,"no second batch")
	_night(s)
	var copy := _clone(s)
	_check(copy.market.supply(copy,"spirits",80).ready==10 and copy.inv.count_kind("spirits")==0,"not deliverable day 9")
	_night(copy)
	_check(copy.inv.count_kind("spirits")==2 and copy.day.rep==44 and copy.market.broken==1,"day 10 separate grades and single default")
	_check(copy.market.options(copy,"spirits",80).size()==1,"92 and 48 stay separate")
	return true

func _automation() -> bool:
	var s := _session(8)
	var a = s.industry
	a.levels.brewery=1
	s.day.waterworks=true
	s.market.legend["许澄"]=true
	var id := "legend_scientist"
	_check(a.execute(s,"hire:"+id)=="" and a.execute(s,"repeat:"+id)=="","schedule a paid scientist")
	for i in 3: s.inv.add("grain","shelf",80,"farm")
	for i in 3: s.inv.add("raw","bag",75,"tank")
	a.execute(s,"schedule:beer:40:all")
	a.execute(s,"schedule:water:1:need")
	_night(s)
	_check(a.jobs.brewery.size()==2 and s.inv.count_kind("grain")==1 and s.inv.count_kind("water")==2,"technician and life demand")
	_check(s.day.cash==46 and s.day.hour==8 and s.inv.count_kind("raw")==2,"one payroll and one hour for two lines")
	var copy := _clone(s)
	copy.industry.dawn(copy)
	_check(copy.day.cash==46 and copy.day.hour==8 and copy.inv.count_kind("raw")==2,"dawn not replayed")
	copy.day.post(-46,"采购","测试")
	_night(copy)
	_check(copy.inv.count_kind("beer")==2 and not copy.industry.on_duty("scientist") and copy.day.cash==0,"no overdraft")
	_check(copy.industry.jobs.brewery.size()==1 and copy.industry.stopped.has("scientist"),"fall back to real capacity")
	return true

func _clerks() -> bool:
	var s := _session(5)
	var a = s.industry
	s.market.legend["沈棠"]=true
	a.execute(s,"hire:legend_clerk")
	s.day.post(50,"零售","试算前期收入")
	_night(s)
	_check(a.execute(s,"shift:legend_clerk")=="","day six shift")
	s.trade.queue=[{"id":"porter","name":"工人","seller":false,"story":false,"budget":70,"kind":"water","qty":1,"min_q":40,"offers":[]}]
	s.trade.open(s.day)
	var id: String=s.inv.add("water","shelf",80,"test")
	_check(s.delegate_sale()=="" and s.inv.items.has(id),"authorization required")
	s.market.execute(s,"delegate")
	_check(s.delegate_sale()=="" and s.inv.items.has(id),"water reserve respected")
	s.inv.add("water","kitchen",1,"test")
	_check(s.delegate_sale()=="water" and s.day.cash==88 and a.sales==1,"authorized delegated sale")
	_check(s.sell(id)!="" and s.day.cash==88,"competing sale cannot repeat")
	return true

func _contracts() -> bool:
	var s := _session()
	for rep in [29,30,69,70]:
		s.day.rep=rep
		var c: Dictionary=s.market.offer(s)
		_check((c.deposit>0)==(rep>=30) and c.total==(15 if rep>=70 else 14),"deposit and price tiers")
	s.day.rep=50
	s.trade.open(s.day)
	s.trade.start_service()
	var offer: Dictionary=s.market.offer(s)
	s.market.execute(s,"accept:"+offer.id)
	var id: String=s.inv.add("cloth","shelf",90,"test")
	s.market.execute(s,"lock:"+offer.id)
	_check(s.protected_sale(id) and s.sell(id)=="" and s.market.orders.has(offer.id),"selling locked stock does not dismiss promise")
	_check(s.market.locked(s,offer).is_empty(),"replenishment needed")
	return true

func _margins() -> bool:
	var sample := _session()
	_check(sample.trade.purchase_price("grain",80)==38,"same grain price for both recipes")
	_check(sample.trade.accepts({"id":"baker"},"grain") and not sample.trade.accepts({"id":"clerk"},"grain"),"stable occupation preference")
	for kind in ["beer","spirits"]:
		var s := _session(8)
		s.industry.levels.brewery=1
		s.day.post(100,"零售","试算周转金")
		var short_batch: bool=kind=="beer"
		var count := 2 if short_batch else 1
		for day in 2:
			if short_batch or day==0:
				s.trade.queue=[{"id":"vendor","name":"推销员","kind":"","seller":true,"story":false,"offers":[{"kind":"grain","price":38,"q":80}]}]
				s.trade.open(s.day)
				s.trade.start_service()
				_check(s.trade.buy(s.day,s.inv,0)=="" and s.inv.count_kind("grain")==1,"purchase actual lot")
				s.trade.dismiss(s.day)
				s.industry.execute(s,"auto:"+kind+":best")
				_check(s.industry.execute(s,"submit")=="","start "+kind)
			_night(s)
		_check(s.inv.count_kind(kind)==count and s.day.cash==160-38*count,"inventory carries cost, no sale yet")
		var guest := {"id":"baker","name":"面包师","kind":kind,"seller":false,"story":false,"qty":1,"min_q":40,"budget":80,"offers":[]}
		s.trade.queue=[guest,guest] if short_batch else [guest]
		s.trade.open(s.day)
		for i in count:
			s.trade.start_service()
			_check(s.sell(s.market.options(s,kind)[0].id)=="","sell batch "+kind)
		_night(s)
		var totals: Dictionary = s.market.sold_lines[kind]
		_check(totals.sold-totals.cost==(20 if short_batch else 38),"settled gross profit "+kind)
	return true

func _finish_visits(s: Session) -> void:
	for i in s.trade.queue.size():
		if s.trade.current().get("important",false):
			s.trade.start_service()
			_check(s.trade.conclude(s.day)=="","complete necessary story")
		else:
			_check(s.trade.dismiss(s.day)=="","dismiss ordinary visitor")

func _screens() -> bool:
	var s := _session(8)
	s.day.waterworks=true
	s.industry.levels.brewery=2
	s.inv.add("grain","bag",80,"test")
	s.industry.execute(s,"schedule:beer:1:all")
	s.trade.open(s.day)
	s.market.opened(s)
	s.shortage()
	_finish_visits(s)
	s.day.post(-3,"采购","测试","cloth",1)
	_night(s)
	var p = Panels.new()
	root.add_child(p)
	p.setup(s,null)
	s.market._trace(s.market.options(s,"meal")[0],"陶叔",s.day.day)
	for arg in ["counter","books","gaps","totals:0:1","shortages","margins","forecast","goals","workdays","offer","stock","canteen","freight","freight:lumber","archive"]:
		p.view("market",arg)
		_check(p.card!=null and p.card.get_rect().end.y<900,"screen "+arg)
		if arg=="canteen":
			var children:Array=p.card.get_children()
			var controls:Array=children.filter(func(n):return n is Button)
			_check(children.any(func(n):return n is Label and "小满" in n.text and "伞" in n.text),"食堂有人有事")
			_check(controls.size()==1 and controls.front().get_meta("intent","")=="back","没有托付时只合上食堂画面")
		else: _check(p.card.get_child_count()>=4,"screen details "+arg)
	for arg in ["line:brewery","line:clinic","line:waterworks","automation","rota"]:
		p.view("industry",arg)
		_check(p.card!=null and p.card.get_child_count()>8,"line "+arg)
	p.free()
	return true

func _freight() -> bool:
	var fresh := _session()
	_check(fresh.market.execute(fresh,"freight:lumber:3")!="" and fresh.day.cash==60,"no early cargo")
	var s := _session(4)
	_check(s.market.execute(s,"freight:craft:6")!="" and s.market.inbound.is_empty(),"freight credit refused")
	for key in s.market.FREIGHT:
		var trial := _session(5)
		trial.day.post(600,"零售","试算周转金")
		var bid: Dictionary = trial.market.waybill(trial,key)
		var action: String="freight:"+key+":6"
		_check(trial.market.execute(trial,action)=="" and trial.day.cash==660-bid.total,"pay for "+key)
		_check(trial.market.execute(trial,action)!="" and trial.day.cash==660-bid.total,"one crate per ship")
		_night(trial)
		var cost := 0
		var counts := {}
		for item in trial.inv.list_at("freight"):
			counts[item.kind]=int(counts.get(item.kind,0))+1
			cost+=item.cost
			_check(item.q==bid.q,"locked grade")
		_check(trial.market.inbound.is_empty() and counts==trial.market.FREIGHT[key] and cost==bid.total,"physical contents and cost "+key)
	s.day.post(50,"零售","试算前期收入")
	var offer: Dictionary=s.market.waybill(s,"lumber")
	_check(s.market.execute(s,"freight:lumber:6")=="" and offer.total==25,"fixed lumber cost")
	_night(s)
	s=_clone(s)
	_check(s.market.inbound==offer or JSON.stringify(s.market.inbound)==JSON.stringify(offer),"paid manifest survives save")
	_check(s.inv.list_at("freight").is_empty(),"not yet in port")
	_night(s)
	s=_clone(s)
	_check(s.market.execute(s,"freight:lumber:9")!="" and s.inv.count_kind("metal")==0,"uncollected stock cannot be used")
	s.day.wait_until(18)
	s.enter("street")
	_cross(s,"depot")
	var p:=Panels.new()
	root.add_child(p)
	p.setup(s,null)
	p.view("pack","shipment")
	_check(p.pack._other_hold()=="freight","freight at the ship")
	p.pack._swap_hold()
	_check(p.arg=="freight" and p.pack._other_hold()=="shipment","open prepaid crate")
	p.pack._take_all()
	p.free()
	_check(s.inv.count_kind("metal")==2,"physically carry prepaid goods")
	s.finish(false)
	_check(s.inv.list_at("freight").size()==8 and s.inv.count_kind("metal")==0,"failed departure restores manifest")
	_night(s)
	s.day.wait_until(18)
	s.enter("street")
	_cross(s,"depot")
	_loot(s,"freight","cash")
	s.finish(true)
	_check(s.inv.count_kind("metal")==2 and s.inv.list_at("freight").is_empty(),"successful cargo withdrawal")
	s.market._arrival(s)
	_check(s.inv.list_at("freight").is_empty(),"never mint duplicate prepaid goods")
	return true

func _runs() -> bool:
	for first in ["store","sign","waterworks"]:
		for trip in ["stay","fail","water","raw"]:
			_opening(first,trip)
	for seed_value in [2,8]:
		for style in ["cash","survival","quality","orders","people"]:
			var stats := _play(style,seed_value,true)
			print("36d ",style," seed ",seed_value," ",stats)
			_check(stats.days>=31 and stats.review,"day 30 summary and continued "+style)
			_check(stats.has("at30") and stats.at30.pressure<5 and stats.at30.debt==0,"day 30 playable and solvent "+style)
			_check(stats.days==36 or (style=="cash" and stats.pressure==5),"only a survival ending may truncate play")
			_check(stats.cash>=0 and stats.min_cash>=0 and stats.wages>0,"solvent "+style)
			if style=="orders":
				_check(stats.deliveries>0 and stats.brewed>3,"order and brewing play")
				_check(stats.planted>0 and stats.freight>0 and stats.brew_sales>0,"paid freight through the farm and brewery")
			if style=="people": _check(stats.reunion,"driver story")
			if seed_value==2 and style=="survival":
				_check(_play(style,seed_value,false)==stats,"no economic effect from reloading")
			if style=="orders":
				var staffed:=_play(style,seed_value,true,30,true)
				print("30d rota seed ",seed_value," ",staffed)
				_check(staffed.wages>stats.wages and staffed.days==30 and staffed.review,"daily paid shift through day 30")
	for style in ["closed","home","late","lost"]:
		var stats := _play(style,2,false,7)
		if style=="closed": _check(stats.buyers==0 and stats.days==7,"no opening")
		elif style=="home": _check(stats.trips==0 and stats.pressure==5,"no supply")
		elif style=="late": _check(stats.first_trip==4 and stats.days==7,"stay then recover")
		else: _check(stats.first_trip==1 and stats.days==7,"lose first trip")
	return true

func _opening(first: String,trip: String) -> void:
	var s := _session()
	var d = s.day
	_check(s.trade.open(d)=="" and not s.trade.vendor,"teaching day one")
	s.market.opened(s)
	s.trade.start_service()
	_check(s.sell(s.market.options(s,"water")[0].id)=="" and d.cash==68,"Tao and water")
	while d.shop=="open": s.trade.dismiss(d)
	d.wait_until(18)
	s.enter("street")
	_cross(s,"apartment")
	for room in ["tools","fridge","tank"]:
		for i in s.inv.list_at(room):
			if i.kind in ["meal","wood","screw","metal","raw"]: s.inv.move(i.id,"bag")
	s.finish(true)
	_night(s)
	_check(not s.trade.vendor and s.inv.count_kind("water")==0 and s.inv.count_kind("meal")==3,"survive once")
	_check(Workshop.build(d,s.inv,first)=="" and d.hour==8,"first building")
	if first=="waterworks":
		s.industry.execute(s,"auto:water:best")
		_check(s.industry.execute(s,"submit")=="" and d.hour==9 and s.market.options(s,"water")[0].q==65,"water now")
	d.wait_until(18)
	if trip!="stay":
		s.enter("street")
		_cross(s,"ferry")
		var room := "galley" if trip=="raw" else "cold"
		for i in s.inv.list_at(room):
			if i.kind==("raw" if trip=="raw" else "water"):
				_check(s.inv.move(i.id,"bag")=="","take second night supplies")
				break
		s.finish(trip!="fail")
	_night(s)
	_check(d.pressure==int(first!="waterworks" and trip!="water"),"second night "+first+" "+trip)
	_check(not s.trade.vendor and s.trade.buyers in ([4,5] if first=="sign" else [3,4]),"exposure after settlement")
	_check(s.inv.capacity("store")==(96 if first=="store" else 0),"warehouse size")

func _cross(s: Session,target: String) -> void:
	s.feet.x=s.harbor.STREET_DOORS[target]
	s.harbor.cross(s,"to_"+target)
	_check(s.harbor.area==target,"cross to "+target)

func _play(style: String,seed_value: int,reload_mid: bool,days := 36,repeat_shift := false) -> Dictionary:
	var s := _session(1,seed_value)
	var stats := {"days":0,"first_trip":0,"trips":0,"buyers":0,"sales":0,"min_cash":60,
		"dry":0,"wages":0,"rent":0,"haul":0,"quality":0,"delegated":0,"brewed":0,"planted":0,"freight":0}
	for date in range(1,days+1):
		if s.day.pressure>=5: break
		var d = s.day
		_check(d.day==date,"date drift")
		_prepare(s,style,repeat_shift)
		if s.industry.used.get("brewery")==date: stats.brewed+=1
		if style!="closed": _counter(s,style,stats)
		if style=="orders": _schedule_supply(s,stats)
		if d.hour<18: d.wait_until(18)
		if style!="home" and (style!="late" or date>3): _expedition(s,style,stats)
		if s.inv.count_kind("water")==0: stats.dry+=1
		if style=="people" and s.harbor.registered and not s.market.flags.get("reunion",false):
			s.market.execute(s,"message")
			s.market.execute(s,"supper")
		_night(s)
		if style=="cash" and date>=30 and OS.get_cmdline_user_args().has("--audit"):
			var close_logs: Array=d.log.filter(func(line):return "夜结 ·" in line)
			print("cash ",seed_value,"  ",close_logs.back()," 余额 ",s.day.cash," 券")
		var bill: Dictionary=s.market.accounts[0]
		for line in bill.receipts:
			stats.min_cash=mini(stats.min_cash,int(line.balance))
			if line.category=="工资": stats.wages-=line.amount
			if line.category=="付租": stats.rent-=line.amount
			if line.category=="托运": stats.freight-=line.amount
			if line.category=="代售": stats.delegated+=1
		stats.days+=1
		if date==30:
			# close_day also executes dawn. Read the ledger before the next payroll.
			stats.at30={"cash":bill.cash,"pressure":s.day.pressure,"debt":s.market.rent+s.market.debt,
				"sales":stats.sales,"buyers":stats.buyers,"rent":stats.rent,"wages":stats.wages,"dry":stats.dry,
				"haul":stats.haul,"kept":s.market.kept,"broken":s.market.broken,"trips":stats.trips,
				"freight":stats.freight,"brewed":stats.brewed,"idle":s.market.idle.duplicate(true)}
		if date in [6,17,30] and reload_mid and d.pressure<5: s=_clone(s)
	stats.merge({"cash":s.day.cash,"debt":s.market.rent+s.market.debt,"deliveries":s.market.kept,
		"broken":s.market.broken,"pressure":s.day.pressure,"review":not s.market.review.is_empty(),
		"reunion":s.market.flags.get("reunion",false),"idle":s.market.idle,
		"brew_sales":int(s.market.sold_lines.get("beer",{}).get("sold",0))})
	return stats

func _schedule_supply(s: Session,stats: Dictionary) -> void:
	var a=s.industry
	var d=s.day
	if d.day>=3 and d.day%3==0 and d.day<30:
		var kind: String="lumber" if d.day==3 else "grain"
		var bid: Dictionary=s.market.waybill(s,kind)
		if d.cash>=bid.total+50 and s.inv.count_kind("grain_seed")<2 and s.inv.count_kind("beer")<5:
			s.market.execute(s,"freight:%s:%d" % [kind,bid.arrival])
	for n in 2:
		if a.fields[n].is_empty():
			var seed_items: Array=s.market.options(s,"grain_seed")
			if seed_items.is_empty(): continue
			if a.execute(s,"plant:%d:%s" % [n,seed_items[0].id])=="": stats.planted+=1
		for source in ["raw","water"]:
			var stock: Array=s.market.options(s,source)
			if source=="water" and stock.size()<=4: continue
			if not stock.is_empty() and a.execute(s,"water:%d:%s" % [n,stock[0].id])=="": break

func _prepare(s: Session,style: String,repeat_shift := false) -> void:
	var d = s.day
	var a = s.industry
	if d.day==2 and style!="orders":
		Workshop.build(d,s.inv,{"cash":"sign","quality":"store"}.get(style,"waterworks"))
	if d.day==5:
		var pool: Array=a.candidates(s)
		var person: Dictionary=pool[0]
		for row in pool:
			if row.role=="clerk": person=row
		a.execute(s,"hire:"+person.id)
		if person.role=="clerk": a.execute(s,"delegate")
		if repeat_shift: a.execute(s,"repeat:"+person.id)
	if d.day==6 and not repeat_shift and not a.crew.is_empty(): a.execute(s,"shift:"+a.crew.keys()[0])
	if d.day>=4:
		if style=="orders" and not a.level(s,"brewery"): a.execute(s,"build:brewery")
		if not d.sign: Workshop.build(d,s.inv,"sign")
		if not d.waterworks: Workshop.build(d,s.inv,"waterworks")
	if d.waterworks:
		if d.day>=8 and a.automation.is_empty(): a.execute(s,"schedule:water:1:all")
		if a.execute(s,"auto:water:best")=="": a.execute(s,"submit")
	if style=="orders":
		if d.day>=8 and a.level(s,"brewery") and not a.automation.has("brewery"): a.execute(s,"schedule:beer:40:all")
		if a.execute(s,"auto:beer:best")=="": a.execute(s,"submit")
		var o: Dictionary=s.market.offer(s)
		if not o.is_empty() and s.market.options(s,o.kind,o.min_q).size()>=o.qty and s.market.execute(s,"accept:"+o.id)=="":
			for j in o.qty: s.market.execute(s,"lock:"+o.id)
			_check(s.market.execute(s,"deliver:"+o.id)=="","deliver order")

func _counter(s: Session,style: String,stats: Dictionary) -> void:
	var d = s.day
	var t = s.trade
	if t.open(d)!="": return
	s.market.opened(s)
	stats.buyers+=t.buyers
	var remaining: int=t.queue.size()
	for j in remaining:
		var g: Dictionary=t.current()
		if s.delegate_sale()!="":
			stats.sales+=1
			continue
		t.start_service()
		if g.get("important",false):
			_check(t.conclude(d)=="","complete important story")
			continue
		if g.seller:
			for n in range(g.offers.size()-1,-1,-1):
				var deal: Dictionary=g.offers[n]
				if d.cash-int(deal.price)<50: continue
				if (deal.kind in ["wood","screw","metal"] and d.day<8) or (style=="quality" and deal.q>=80):
					t.buy(d,s.inv,n)
			t.dismiss(d)
			continue
		var best := ""
		var value := 0
		var reserve := 1 if style=="cash" else (4 if style=="survival" else 3)
		for i in s.inv.owned():
			if i.get("order","")!="" or i.kind=="flashlight": continue
			if i.kind in ["meal","water"] and s.inv.count_kind(i.kind)-t.batch(s.inv,i.id).size()<reserve: continue
			if i.kind in ["screw","wood","metal","raw"] and d.day<8: continue
			if style=="quality" and i.q>=80: continue
			if style=="orders" and i.kind=="cloth" and d.day<=3: continue
			if style=="orders" and (i.kind in ["grain","grain_seed"] or i.kind=="beer" and d.day<=9): continue
			var price: int=t.quote(s.inv,i.id)
			if price>value:
				value=price
				best=i.id
		if best!="" and s.sell(best)=="": stats.sales+=1
		else:
			s.shortage()
			t.dismiss(d)
	_check(d.shop=="closed","shop consumed one queue")

func _expedition(s: Session,style: String,stats: Dictionary) -> void:
	var date: int=s.day.day
	if date>4 and date%3==2 and s.day.days_left(s.inv)>=2: return
	for i in s.inv.list_at("bag"):
		if i.kind=="flashlight": continue
		var places := ["kitchen","store"] if i.kind in ["meal","water"] else ["shelf","store"]
		for target in places:
			if s.inv.move(i.id,target)=="": break
	_check(s.enter("street")=="","depart")
	if stats.first_trip==0: stats.first_trip=date
	stats.trips+=1
	if s.harbor.tide(date)=="low": _loot(s,"shore",style)
	var area := "apartment" if date==1 else ("ferry" if date%3==2 else "depot")
	_cross(s,area)
	if area=="depot" and style=="people" and not s.harbor.registered:
		s.harbor.inspect(s,"shelter")
		s.harbor.inspect(s,"shelter")
	var rooms: Array={"apartment":["tools","fridge","tank","closet"],"ferry":["cold","galley","office"],
		"depot":["shipment","freight","unload","manifest","sealed"]}[area]
	for room in rooms: _loot(s,room,style)
	s.changed()
	var success := date!=1 or style!="lost"
	for i in s.inv.list_at("bag"):
		if i.home!="" and success:
			stats.haul+=1
			if i.q>=80: stats.quality+=1
	s.finish(success)
	_check(s.inv.extra_slots==0,"trip slots cleared")

func _loot(s: Session,room: String,style: String) -> void:
	for i in s.inv.list_at(room):
		if style=="orders" and room!="freight":
			if s.day.day<=4 and i.kind not in ["grain","meal","water","cloth","wood","screw","metal"]: continue
			if s.day.day>4 and i.kind not in ["meal","water"] and s.inv.count_kind(i.kind)>3: continue
		s.inv.move(i.id,"bag")
