extends "res://tests/facilities.gd"
## Start with a funded shop and construction materials. All order ingredients
## must be bought and collected. No finished contract item is injected.
const Lines=preload("res://shop/order_lines.gd")

func run()->void:
	for date in [34,52,70,88,106,124]:
		check(_contract(date),"late contract "+str(date))
	_workshop_offers()
	_components()
	print("Late workshop ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<150))

func _start(day:int):
	var s=Session.new()
	s.new_game(23)
	s.day.day=day
	s.day.cash=30000
	s.flow.rank=6
	s.flow.stage="trading"
	s.market.flags.shop_rank=6
	s.inv.opening_kit=false
	for i in 3: s.inv.upgrade_bag()
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	return s

func _install(s,plan:String,n:int)->String:
	var f=s.facilities
	if not f.known.has(plan): check(f.buy(s,plan)=="","unlock "+plan)
	var x:int=[1164,875,538,777][n]
	var err:String=f.place(s,plan,goods(s,C.PLANS[plan][3]),x,1 if n<2 else 2,1,false)
	check(err=="","mount "+plan+" "+err)
	if err!="": return ""
	var id:String=f.units.keys().back()
	walk(s,id)
	for tier in [1,2]:
		err=f.upgrade(s,id,goods(s,C.upgrade_cost(plan,tier)))
		check(err=="",plan+" upgrade "+err)
		if err!="": return ""
	return id

func _advance(s)->bool:
	if s.trade.open(s.day,s.market.orders)!="": return false
	s.market.opened(s)
	for n in s.trade.total:
		if s.trade.start_service()!="": return false
		s.trade.greet(s)
		if s.trade.current().get("important",false):
			if s.trade.conclude(s.day)!="": return false
		elif s.trade.dismiss(s.day)!="": return false
	s.flow.close(s)
	if not s.flow.ack(s): return false
	s.body.consume(100,1500)
	return s.close_day()==""

func _load(s):
	var restored=Session.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(s.dump()))),"reload D%d"%s.day.day)
	return restored

func _launch(s,id:String,line:String)->bool:
	walk(s,id)
	var ids:=[]
	var spec:=C.recipe(line,3)
	for kind in spec.need:
		var wanted:int=spec.need[kind]
		for row in s.inv.list_at("bag"):
			if row.kind==kind and wanted>0:
				ids.append(row.id)
				wanted-=1
		if wanted!=0: return false
	var err:String=s.facilities.start(s,id,line,ids)
	check(err=="",line+" start "+err)
	return err==""

func _contract(date:int)->bool:
	var s=_start(date-2)
	var machines:=[]
	var press:=""
	var cart:=[]
	# Prepare the lead time before accepting. The notice and grade are checked on the real day.
	var number:=1+floori((date-25)/36.)%3
	var ship:=((date-34)%36)==0
	var second:=("compass" if ship else "coil") if number%2 else ("musicbox" if ship else "cell")
	var primary:="glass_ship" if ship else "receiver"
	for n in number:
		var id:=_install(s,"mill" if ship else "bench",n)
		if id=="": return false
		machines.append(id)
	if second=="compass":
		press=_install(s,"equipment",number)
		if press=="": return false
	for line in [primary,second]:
		if line in C.LINES:
			var inputs:=C.recipe(line,3).need as Dictionary
			for k in inputs:
				for n in number*inputs[k]: cart.append(k)
		else:
			for n in number+(1 if second=="coil" else 3): cart.append(second)
	var before_supplies:int=s.day.cash
	var result:=Stock.checkout(s,cart,s.flow.supply_serial)
	check(result=="","materials D%d "%date+result)
	if result!="" or not _advance(s) or not _advance(s): return false
	s=_load(s)
	var proposal:Dictionary=s.market.offer(s)
	if proposal.is_empty(): return false
	check(proposal.total-(before_supplies-s.day.cash)>=600*number and proposal.total<=3500,"commission covers purchased materials and freight "+str(date))
	check(proposal.lines[0].kind==primary and proposal.lines[0].qty==number and proposal.lines[1].kind==second,"rare lines "+str(date))
	if s.market.execute(s,"accept:"+proposal.id)!="": return false
	s.level=1
	s.feet=Vector2(Stock.DELIVERY_X,615)
	for row in s.flow.deliveries.duplicate():
		result=Stock.collect(s,row.uid)
		check(result=="","take "+row.kind+" "+result)
		if result!="": return false
	for id in machines:
		if not _launch(s,id,primary): return false
	for n in 3:
		if press!="" and n<number and not _launch(s,press,"compass"): return false
		if not _advance(s): return false
		s=_load(s)
		for id in s.facilities.units:
			var batch:Dictionary=s.facilities.units[id].batch
			if batch and not batch.left:
				walk(s,id)
				if s.facilities.claim(s,id)!="": return false
		if n==1 and second=="musicbox":
			for id in machines:
				if not _launch(s,id,"musicbox"): return false
	return _deliver(s,proposal,date,primary,second)

func _deliver(s,proposal:Dictionary,date:int,primary:String,second:String)->bool:
	var draft:={}
	if s.trade.open(s.day,s.market.orders)!="": return false
	s.market.opened(s)
	for n in s.trade.total:
		if s.trade.start_service()!="": return false
		s.trade.greet(s)
		if s.trade.current().get("pickup","")!=proposal.id:
			if s.trade.dismiss(s.day)!="": return false
			continue
		for i in 2:
			var line:Dictionary=proposal.lines[i]
			var needed:int=line.qty
			for item in s.inv.owned():
				if Lines.amount(s.inv,line,item)==0: continue
				if Lines.choose(s.inv,proposal,draft,i,item.id)!="": return false
				needed-=1
				if needed==0: break
			if needed: return false
		var before:int=s.day.cash
		if s.market.submit(s,proposal.id,draft)!="": return false
		check(s.day.cash-before==proposal.total-proposal.deposit,"one final payment")
		check(s.market.submit(s,proposal.id,draft)!="","reject replay")
		print("D",date," to D",s.day.day," ",primary," + ",second," delivered, ",proposal.total," G")
		return true
	return false

func _workshop_offers()->void:
	for turn in 3:
		for index in [1,2,4,5,7,10,11]:
			var date:int=25+turn*36+index*3
			var s=_start(date)
			var basic:Dictionary=s.market.offer(s)
			var job:Array=s.market.WORKSHOP_JOBS[index]
			var id:=_install(s,job[0],0)
			if id=="": continue
			var proposal:Dictionary=s.market.offer(s)
			check(proposal.kind==job[3][0] and proposal.name==basic.name and proposal.id==basic.id,"same announcement slot "+str(date))
			check(proposal.total==job[6] and proposal.due==date+3 and proposal.deposit==roundi(proposal.total*.2),"fixed workshop quote")
			check(Lines.valid(s.inv,proposal) and proposal.lines[1].kind==job[4+turn%2][0],"rotating supply")
			if proposal.kind=="soup": check(proposal.lines[0].fresh,"soup must be delivered fresh")
			s.facilities.units[id].level=-1
			check(s.market.offer(s)==basic,"stored facilities do not advertise")
			s.facilities.units[id].level=1
			check(s.market.execute(s,"accept:"+proposal.id)=="","workshop contract")
			s.facilities.units[id].level=-1
			check(s.market.orders[proposal.id]==proposal and s.market.offer(s).is_empty(),"no reroll on storing")
	for index in [1,2,4,5,7,10,11]:
		check(_local_handoff(index),"production, inventory and pickup "+str(index))

func _local_handoff(index:int)->bool:
	var date:=25+index*3
	var s=_start(date-1 if index==2 else date)
	var job:Array=s.market.WORKSHOP_JOBS[index]
	var id:=_install(s,job[0],0)
	if id=="": return false
	var line:String={1:"soup",2:"chime",4:"parts",5:"soup",7:"distill",10:"lamp",11:"boat"}[index]
	var spec:=C.recipe(line,3)
	var side:Dictionary={"kind":job[4][0],"qty":job[4][1]}
	var cargo:=[]
	for kind in spec.need:
		for n in spec.need[kind]: cargo.append(kind)
	for n in side.qty: cargo.append(side.kind)
	if index==7: cargo.append_array(["tester_pro","test_cell"])
	# The lens takes two nights to arrive. Order one ahead of the chime notice.
	if Stock.checkout(s,cargo,s.flow.supply_serial)!="": return false
	if index==2 and not _advance(s): return false
	var offer:Dictionary=s.market.offer(s)
	if s.market.execute(s,"accept:"+offer.id)!="": return false
	for elapsed in 3:
		if not _advance(s): return false
		s=_load(s)
		if elapsed==2:
			walk(s,id)
			if s.facilities.claim(s,id)!="": return false
		elif 2-elapsed==spec.days:
			s.level=1
			s.feet=Vector2(Stock.DELIVERY_X,615)
			for parcel in s.flow.deliveries.duplicate():
				if Stock.collect(s,parcel.uid)!="": return false
			if not _launch(s,id,line): return false
	if index==7:
		const Food=preload("res://pack/consumables.gd")
		var bag:Array=s.inv.list_at("bag")
		var meter:Dictionary=bag.filter(func(i):return i.kind=="tester_pro").front()
		var cell:Dictionary=bag.filter(func(i):return i.kind=="test_cell").front()
		check(Lines.stock(s.inv,offer.lines[0])==0,"untested water cannot fulfil the lot")
		if Food.replace_cell(s.inv,meter,cell)!="": return false
		for bottle in bag:
			if bottle.kind=="distilled" and Food.test_portable(s.inv,bottle,s.inv.items[meter.id])!="": return false
		check(s.inv.items[meter.id].battery.charge==6,"each of four bottles examined")
	for requirement in offer.lines:
		if Lines.stock(s.inv,requirement)<requirement.qty: return false
	return _deliver(s,offer,date,line,side.kind)

func _components()->void:
	var s=_start(28)
	for plan in ["still","press","reclaim","equipment"]:
		var active=_start(28)
		var id:=_install(active,plan,0)
		if id=="": continue
		for line in C.lines_for(plan,3):
			if line in C.PLANS[plan][4]: continue
			var spec:=C.recipe(line,3)
			walk(active,id)
			check(active.facilities.start(active,id,line,goods(active,spec.need))=="","component "+line)
			for n in spec.days:
				active.day.day+=1
				active.facilities.next_day(active,"晴天")
			check(active.facilities.claim(active,id)=="","collect "+line)
			if line=="echo": check(active.echo_left()==5,"five loops")
	for date in [14,15,16,17]:
		s.day.day=date
		check(Stock.arrival(s,["coffee"])==(15 if date==14 else 18),"announced port delay")
