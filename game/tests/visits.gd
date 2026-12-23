extends SceneTree
## No filesystem saves. Exercise the same sale, day and pickup paths as the register.
const Session = preload("res://core/session.gd")
const Store = preload("res://core/save_store.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	for test in [_visits,_regulars,_pickup,_important,_quota,_worker]:
		if test.call()!=true: check(false,"aborted "+test.get_method())
	print("Visits: %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))

func check(ok: bool, message: String) -> void:
	if ok: passed+=1
	else:
		failed+=1
		push_error(message)

func session(date := 1) -> Session:
	var s := Session.new()
	s.day.day=date
	s.start(2)
	return s

func copy(s: Session) -> Session:
	var data: Dictionary = JSON.parse_string(JSON.stringify(s.dump()))
	var loaded := Session.new()
	check(Store.new("qa_visit_no_io")._valid(data) and loaded.restore(data),"load visit")
	check(s.trade.dump()==loaded.trade.dump(),"visit roundtrip")
	return loaded

func _visits() -> bool:
	var s := session()
	var t=s.trade
	check(t.level==0 and t.arrived==0 and t.served==0,"unopened tutorial")
	check(t.open(s.day)=="" and t.level_name()=="街边杂货铺","open")
	s.market.opened(s)
	t.start_service()
	t.serving=false
	t.start_service()
	check(t.arrived==1 and t.served==1,"return to same guest")
	var bottle: String=s.market.options(s,"water")[0].id
	check(s.sell(bottle)=="" and s.sell(bottle)!="" and s.day.cash==68,"one sale")
	check(t.arrived==2 and t.served==1 and t.total>=3,"count only real visits")
	check(t.early_close(s.day)=="" and t.early_close(s.day)!="" and t.queue.is_empty(),"close once")
	check(s.market.misses.is_empty() and s.day.rep==50 and s.day.cash==68,"close without penalties")
	check(s.day.wait_until(18)=="" and s.enter("street")=="","free to leave")
	return true

func _regulars() -> bool:
	var s := session()
	var id: String = s.inv.add("beef","shelf",35,"食品站")
	var t=s.trade
	var regulars: Dictionary = t.regulars()
	check(regulars.has_all(["john","bar","office","broker","engineer","collector"]), "original regulars")
	check(t.hold(s.inv,id,"office")!="","regular quality")
	check(t.hold(s.inv,id,"bar")=="" and t.held_for(id)=="酒吧老板","hold specific can")
	t.open(s.day)
	t.start_service()
	check(t.quote(s.inv,id)==0 and s.sell(id)!="" and s.inv.items.has(id),"no competing buyer")
	t.early_close(s.day)
	s.day.wait_until(22)
	s.close_day()
	s=copy(s)
	t=s.trade
	t.open(s.day)
	if t.current().id=="tao": t.dismiss(s.day)
	check(t.current().id=="bar","held for next available visit")
	t.start_service()
	check(t.quote(s.inv,id)==105 and s.sell(id)=="" and t.held_for(id)=="" and s.day.cash==165,"bar premium and release")
	var names:={}
	for date in range(2,2 + regulars.size()):
		var day=Session.Day.new()
		day.day=date
		day.exposure=8
		var visitors:=Session.Trade.new()
		visitors.generate(day,3)
		for g in visitors.queue:
			if g.get("regular",false): names[g.id]=true
	check(names.has_all(regulars.keys()),"all registered regulars can enter")
	return true

func _pickup() -> bool:
	var s:=session()
	var o: Dictionary=s.market.offer(s)
	s.market.execute(s,"accept:"+o.id)
	for n in 2:
		s.day.wait_until(22)
		s.close_day()
	s=copy(s)
	var t=s.trade
	check(t.open(s.day,s.market.orders)=="" and t.current().pickup==o.id,"due pickup before repeat guest")
	t.start_service()
	var before: int=s.day.cash
	check(t.collect(s)!="" and s.day.cash==before and s.market.orders.has(o.id),"not enough stock")
	for n in o.qty:
		s.inv.add(o.kind,"shelf",77,"备货")
		s.market.execute(s,"lock:"+o.id)
	check(t.collect(s)=="" and t.collect(s)!="" and s.market.kept==1,"one pickup")
	check(s.day.cash==before+o.total-o.deposit and s.inv.count_kind(o.kind)==0,"balance only")
	return true

func _important() -> bool:
	var s:=session(6)
	var o: Dictionary=s.market.offer(s)
	s.market.execute(s,"accept:"+o.id)
	var t=s.trade
	t.open(s.day)
	var before:int=s.day.cash
	check(t.early_close(s.day)=="" and t.closing and t.queue.size()==1,"necessary guest moved up")
	check(t.tick(s.day,90)=="" and t.patience>0 and t.current().important,"no timeout")
	check(t.early_close(s.day)!="" and t.dismiss(s.day)!="" and t.conclude(s.day)!="","no skip")
	t.start_service()
	s=copy(s)
	t=s.trade
	check(t.conclude(s.day)=="" and s.day.shop=="closed" and not t.closing,"story then auto-close")
	check(s.day.cash==before and s.market.orders.has(o.id),"order still pending")
	s.day.wait_until(22)
	s.close_day()
	var festival: Array=t.queue.filter(func(g):return g.id=="bar")
	check(festival.size()==1 and festival[0].qty==2 and festival[0].kind=="wine" and festival[0].budget==375,"change of demand")
	return true

func _worker() -> bool:
	for help in [false,true]:
		var s:=session(3)
		var t=s.trade
		t.open(s.day)
		t.dismiss(s.day)
		t.start_service()
		check(t.current().id=="dockworker" and t.current().priority==4,"optional side story")
		if help:
			check(s.sell(s.market.options(s,"meal")[0].id)=="" and s.day.cash==65,"affordable meal")
		else: check(t.dismiss(s.day)=="" and s.day.cash==60,"direct skip")
		if s.day.shop=="open": t.early_close(s.day)
		for n in 2:
			s.day.wait_until(22)
			s.close_day()
		check(t.queue.any(func(g):return g.id=="dockreturn" and g.priority==3)==help,"follow-up remembers choice")
	return true

func _quota() -> bool:
	var d:=Session.Day.new()
	d.day=6
	d.exposure=5
	var orders:={"book":{"id":"book","kind":"cloth","name":"码头","min_q":1,"qty":2,"deposit":3,"total":14,"due":6}}
	var flags:={"confirmed":true}
	var t:=Session.Trade.new()
	for seed_id in 20:
		t=Session.Trade.new()
		t.generate(d,seed_id,flags,orders)
		if t.total==7: break
	check(t.total==7 and t.queue.size()==7,"fixed quota")
	check(t.queue.filter(func(g): return g.priority==1).size()==2,"two reserved story slots")
	check(t.queue.filter(func(g): return g.priority==2).size()==1,"one reserved pickup")
	check(t.queue.filter(func(g): return g.priority>2).size()==4,"four remaining slots")
	t.open(d,orders)
	t.start_service()
	check(t.early_close(d)=="" and t.queue.size()==2,"early close retains both stories")
	for j in 2:
		t.start_service()
		check(t.conclude(d)=="" and d.shop==("open" if j==0 else "closed"),"close only after final scene")
	d.day+=1
	d.shop="fresh"
	t.generate(d,2,flags,orders)
	check(not t.queue.any(func(g): return g.get("important",false)),"played stories do not repeat")
	return true
