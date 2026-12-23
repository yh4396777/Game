extends SceneTree
## 注入店级、资金、日期与邮局关系。交易、生产、跨日和签收走正式入口。
const Session=preload("res://core/session.gd")
const Device=preload("res://shop/device.gd")
const Lines=preload("res://shop/order_lines.gd")
const Advice=preload("res://shop/transfer_advice.gd")
const Supply=preload("res://shop/supplies.gd")
const Plans=preload("res://shop/facility_catalog.gd")
const Prices=preload("res://shop/street_prices.gd")
var failures:=0

func ok(value:bool,what:String)->void:
	if not value:
		failures+=1
		printerr(what)

func done(why:String)->void:
	ok(why=="",why)

func fresh()->Session:
	var s:=Session.new()
	s.new_game(6)
	s.day.day=12
	s.flow.rank=3
	s.flow.stage="trading"
	s.flow.acknowledged=11
	s.inv.opening_kit=false
	s.market.flags.shop_rank=3
	s.day.cash=2000
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	return s

func advance(s:Session)->void:
	s.prepare_counter()
	done(s.trade.open(s.day,s.market.orders))
	s.market.opened(s)
	for j in s.trade.queue.size():
		done(s.trade.start_service())
		s.trade.greet(s)
		var g:Dictionary=s.trade.current()
		if g.has("pickup"):
			var order:Dictionary=s.market.orders[g.pickup]
			var selection:={}
			for it in s.inv.owned():
				if it.kind=="raincoat" and selection.size()<order.qty: done(Lines.choose(s.inv,order,selection,0,it.id))
			done(s.market.submit(s,g.pickup,selection,selection.size()<order.qty))
		elif g.get("important",false):
			if g.id=="rain": done(s.trade.answer_rain(s.day,0))
			done(s.trade.conclude(s.day))
		else: done(s.trade.dismiss(s.day))
	s.flow.close(s)
	ok(s.flow.ack(s),"确认报告")
	s.body.consume(100,1500)
	done(s.close_day())

func rain(send:bool,marked:bool,qty:int)->void:
	var s:=fresh()
	s.market.partners.clerk={"source":"布料","count":0,"misses":0,"next":12}
	var o:Dictionary=s.market.partner_offer(s,"clerk")
	done(s.market.execute(s,"accept:"+o.id))
	var cart:=[]
	for i in qty: cart.append("raincoat")
	done(Supply.checkout(s,cart,s.flow.supply_serial))
	var paid:int=2000+o.deposit-s.day.cash
	advance(s)
	s.level=1
	s.feet=Vector2(Supply.DELIVERY_X,615)
	for row in s.flow.deliveries.duplicate(): done(Supply.collect(s,row.uid))
	var uid:String=s.inv.list_at("bag")[0].id
	if marked: done(s.market.toggle_tag(s,o.id,uid))
	var before:=Lines.stock(s.inv,Lines.rows(o)[0])
	var draft:=[{"uid":uid,"port":"R"}]
	var rows:Array=s.coast.quote(s,draft)
	var warnings:=Advice.shipping(s,rows)
	if send: done(s.coast.sail(s,draft,rows,s.day.day))
	var after:=Lines.stock(s.inv,Lines.rows(o)[0])
	var ship:int=s.coast.voyage.rows[0].signed if send else 0
	while s.day.day<=o.due and failures==0: advance(s)
	print("RAIN ",[send,marked,qty,paid,o.total,o.deposit,before,after,warnings,ship,s.market.kept,s.market.broken,s.market.partners.clerk.next,s.day.cash-2000])
	ok(s.market.kept==int(after>=2) and s.market.broken==int(after<2),"邮局实结")
	ok(s.day.cash==2000-paid+ship-15*int(send)+o.total*s.market.kept,"邮局现金")

func fan(high:bool,wheel:bool,days:int)->void:
	var s:=fresh()
	for i in days:
		var initial:int=s.day.cash
		var b=s.bench
		done(b.buy(s,"fan_a"))
		var d:Dictionary=b.rack.values()[0]
		if wheel:
			done(b.buy(s,"swing"))
			done(b.turn(s,d.id,4.4))
			for slot in ["screw","cover"]: done(b.detach(s,d.id,slot))
			done(b.install(s,d.id,b.box.keys()[0],"swing"))
			for slot in ["cover","screw"]: done(b.install(s,d.id,d.original[slot],slot))
			done(b.turn(s,d.id,-4.4))
		Device.listen(d,int(high))
		done(b.pack(s,d.id))
		var draft:=[{"uid":d.id,"port":"T"}]
		var rows:Array=s.coast.quote(s,draft)
		var quote:int=s.coast.price(s,rows[0],s.flow.rank)
		done(s.coast.sail(s,draft,rows,s.day.day))
		advance(s)
		var bill:Dictionary=s.coast.receipt
		print("FAN ",[i+1,high,wheel,rows[0].urgent,rows[0].current,quote,bill.cost,bill.value-bill.cost,s.day.cash-initial])
		ok(s.day.cash-initial==quote-15-16-5*int(wheel),"台扇实结")
		done(s.coast.collect(s,"T",s.coast.trips))
	print("FAN net ",s.day.cash-2000)

func map_products()->void:
	var s:=fresh()
	var outputs:={}
	var needs:={}
	for plan in Plans.PLANS:
		if plan=="tailor": continue
		for line in Plans.lines_for(plan,3):
			var spec:=Plans.recipe(line,3)
			for k in spec.out:
				if not outputs.has(k): outputs[k]=[]
				outputs[k].append(Plans.title(plan))
			for k in spec.need:
				if not needs.has(k): needs[k]=[]
				if Plans.title(plan) not in needs[k]: needs[k].append(Plans.title(plan))
	for k in outputs:
		var ports:=[]
		for port in s.coast.PORTS.values():
			if k in port.needs: ports.append(port.name)
		var bonds:=[]
		for bond in s.local_trade.BONDS.values():
			if bond.needs.any(func(row):return k in row): bonds.append(bond.name)
		var partners:=[]
		for p in s.market.PARTNERS.values():
			if p.cycle.any(func(row):return k==row[0]): partners.append(p.name)
		print("DATA ",JSON.stringify([k,s.inv.info(k).name,outputs[k],needs.get(k,[]),Prices.ERRANDS.values().any(func(a):return k in a),bonds,partners,ports,Supply.STOCK.get(k,0)]))

func _initialize()->void:
	map_products()
	rain(false,false,2)
	rain(true,false,2)
	rain(true,true,3)
	fan(false,false,1)
	fan(true,false,7)
	fan(true,true,1)
	print("Failures ",failures)
	quit(int(failures>0))
