extends "res://tests/first_week.gd"
## 复用首周的真实过街、进货与存档路径。只固定开店前的日期、资格和个别来客。
const Prices=preload("res://shop/street_prices.gd")
const Walk=preload("res://shop/walk_ins.gd")
const Goods=preload("res://pack/consumables.gd")
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	super.check(ok,label)

func shop(rank:=3,roll:=23,today:=16)->Session:
	var s:=Session.new()
	s.new_game(roll)
	s.flow.stage="trading"
	s.flow.rank=rank
	s.flow.acknowledged=today-1
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":13,"last_sale":today-1,"till":true,"shelf":true}
	s.day.day=today
	s.day.hour=8
	s.day.cash=800
	s.inv.opening_kit=false
	s.market.flags.shop_rank=rank
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	return s

func restore(s:Session)->Session:
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))),"同版读档 "+copy.restore_issue)
	return copy

func set_queue(s:Session,visitors:Array)->void:
	s.trade.queue=visitors
	s.trade.vendor=visitors.any(func(g):return g.seller)
	s.trade.buyers=visitors.size()-int(s.trade.vendor)
	s.trade.total=visitors.size()

func open_shop(s:Session)->void:
	success(s.trade.open(s.day,s.market.orders))
	s.market.opened(s)
	success(s.trade.start_service())
	s.trade.greet(s)

func sleep(s:Session)->void:
	s.body.consume(100,1500)
	success(s.close_day())
	check(not s.ending and s.day.shop=="fresh","跨夜营业")

func stable(s:Session)->void:
	s.prepare_counter()
	var before:Array=s.trade.queue.duplicate(true)
	for i in 3:
		s.prepare_counter()
		check(s.trade.queue==before,"同样的陈列重复备客不改变名单")
		check(s.trade.total==before.size() and s.trade.total<=10,"名额与队列一致")
		check(s.trade.buyers+int(s.trade.vendor)==s.trade.total,"商贩另计")

func haul(s:Session,returned:bool,room:="closet",kind:="cloth")->String:
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.day.hour=18
	success(s.enter("walk_apartment"))
	travel_to(s,"apartment")
	var stock:Array=s.inv.list_at(room).filter(func(it):return it.kind==kind)
	if stock.is_empty():
		check(false,"公寓 "+room+" 有 "+kind)
		return ""
	var uid:String=stock[0].id
	success(s.inv.move(uid,"bag"))
	travel_to(s,"street")
	s.finish(returned)
	check(not s.away(),"夜探结束")
	return uid

func fresh_arrival()->bool:
	context="昨夜进货"
	var lost:=shop()
	var abandoned:=haul(lost,false)
	check(not lost.flow.counter_book.arrivals and lost.inv.items[abandoned].loc=="closet","撤离失败不能用来挂牌")
	var s:=shop()
	var old:=s.inv.add("cloth","bag",55,"旧库存")
	var uid:=haul(s,true)
	if uid=="": return false
	check(s.flow.counter_book.arrivals=={uid:"cloth"},"只记带回来的货号")
	success(s.inv.move(old,"shelf"))
	success(s.inv.move(uid,"shelf"))
	check(Prices.sign(s,"feature",old,17)!="","旧货同款不能冒充")
	success(Prices.sign(s,"feature",uid,17))
	sleep(s)
	s=restore(s)
	var d:int=s.day.day
	check(Prices.active(s,d).get("uid")==uid,"夜里挂牌，开门前读档有效")
	var bad:=s.dump()
	bad.flow.flags.placard.erase("uid")
	check(not Session.new().restore(bad),"拒读未绑定实物的新货牌")
	bad=s.dump()
	bad.flow.counter_book.sold_ids[uid]=true
	check(not Session.new().restore(bad),"拒读仍在柜上的已售货")
	bad=s.dump()
	bad.flow.counter_book.night=d+1
	check(not Session.new().restore(bad),"拒读未来的回港记录")
	for flag in ["marked","personal","order_tags"]:
		s.inv.items[uid][flag]=["reserved"] if flag=="order_tags" else true
		check(not Prices.active(s,d),"自留、预订或标记后禁招客 "+flag)
		s.inv.items[uid].erase(flag)
	success(s.inv.move(uid,"bag"))
	check(not Prices.active(s,d) and s.inv.items[old].loc=="shelf","同款旧货不顶替下架实物")
	success(s.inv.move(uid,"shelf"))
	var unsold:=restore(s)
	unsold.day.shop="closed"
	unsold.flow.acknowledged=d
	sleep(unsold)
	check(not Prices.active(unsold,d+1) and Prices.sign(unsold,"feature",uid,d+1)!="","没卖完的新货次日也不能续挂")
	success(Prices.sign(s,"plain",uid,d))
	check(not Prices.active(s,d),"摘牌")
	success(Prices.sign(s,"feature",uid,d))
	var base:=Walk._buyer(s,"baker","grain")
	base.story=true
	set_queue(s,[base])
	stable(s)
	var guests:Array=s.trade.queue.filter(func(g):return g.get("advert",false))
	if guests.size()!=1:
		check(false,"新货牌只招一位")
		return false
	var guest:Dictionary=guests.front()
	check(guest.kind=="cloth" and guest.placard.uid==uid,"新货招来点名布料的客人")
	check(Prices.multiplier(s.inv,s.inv.items[uid],"cloth",guest)==1.,"新货牌不打折")
	check(Prices.quote_note(s.inv,s.inv.items[uid],guest).contains("原价") and not Prices.quote_note(s.inv,s.inv.items[old],guest).contains("原价"),"只在挂牌实物上说原价")
	var missed:=restore(s)
	success(missed.inv.move(uid,"bag"))
	missed.prepare_counter()
	check(not missed.trade.queue.any(func(g):return g.get("advert",false)),"开店前撤货会重排")
	set_queue(s,[guest])
	open_shop(s)
	var cash:int=s.day.cash
	var quote:=s.trade.selection(s.inv,[uid])
	check(quote.price>0 and quote.error=="","能买得起")
	success(s.trade.sell_group(s,[uid]))
	check(s.day.cash==cash+quote.price and not s.inv.items.has(uid) and s.inv.items.has(old),"按原价交真货")
	check(s.flow.counter_book.sold_ids=={uid:true} and s.flow.counter_book.summary(s).contains("布料"),"打烊能追回昨夜那件")
	s.flow.close(s)
	check(s.flow.ack(s),"确认首个打烊单")
	s=restore(s)
	check(not Prices.active(s,d),"已卖掉的新货不再挂牌")
	sleep(s)
	check(not Prices.posted(s,s.day.day) and s.flow.counter_book.summary(s)=="","再过一天不重复介绍")
	check(Prices.sign(s,"feature",old,s.day.day)!="","旧库存不能续挂")
	return true

func stale_arrival()->bool:
	context="临期货过夜"
	var s:=shop()
	var uid:=haul(s,true,"fridge","milk")
	if uid=="": return false
	success(s.inv.move(uid,"shelf"))
	s.inv.items[uid].age=Goods.LIFE-1
	success(Prices.sign(s,"feature",uid,17))
	sleep(s)
	check(s.inv.fresh_factor(s.inv.items[uid])==0,"挂牌后隔夜变质")
	check(not Prices.active(s,s.day.day),"变质货不能继续招客")
	stable(s)
	check(not s.trade.queue.any(func(g):return g.get("advert",false)),"过期不产生新客")
	return true

func repeat_sales()->bool:
	context="真实复购"
	var s:=shop()
	for n in 3:
		var ids:=[]
		for i in 4: ids.append(s.inv.add("cloth","shelf",60,"批货"))
		if n==0:
			set_queue(s,[Walk._buyer(s,"tailor","cloth")])
		else:
			# 有过成交的同一裁缝要通过正式货架匹配回店，不直接灌复购天数。
			set_queue(s,[])
			Walk.prepare(s)
			check(s.trade.queue.size()==1 and s.trade.queue[0].id=="tailor","整柜同款只邀一位回头客")
		if s.trade.queue.size()!=1: return false
		var g:Dictionary=s.trade.queue[0]
		check(g.get("lot",1)==n+1,"按历史成交日给份数")
		open_shop(s)
		var frozen:Array=s.trade.queue.duplicate(true)
		s.prepare_counter()
		check(s.trade.queue==frozen,"开门后名单冻结")
		s=restore(s)
		var unit:=s.trade.offer_amount(s.inv,ids.front())
		var pay:int=[0,12,28][n]
		var cash:int=s.day.cash
		var single:=s.trade.selection(s.inv,[ids[0],ids[0]])
		check(single.price==unit and single.error=="" and not single.has("lot_pay"),"单件照收，重复货号不能凑数")
		if n>0:
			var short:=s.trade.selection(s.inv,ids.slice(0,n))
			check(short.price==n*unit and short.error=="","差一件不加钱")
			var bad:=s.dump()
			bad.trade.queue[0].lot=4
			check(not Session.new().restore(bad),"拒读伪造份数")
			bad=s.dump()
			bad.trade.queue[0].repeat_buy=false
			check(not Session.new().restore(bad),"拒读没有回头客的奖励")
			bad=s.dump()
			bad.flow.counter_book.customers={}
			check(not Session.new().restore(bad),"拒读从没买过的复购报价")
			bad=s.dump()
			bad.trade.queue[0].lot=3 if n==1 else 2
			check(not Session.new().restore(bad),"拒读与历史天数不符的整批份数")
			var second:=restore(s)
			success(second.trade.sell_group(second,[ids.front()]))
			check(second.day.cash==cash+unit,"复购也能只卖一件")
		var quote:=s.trade.selection(s.inv,ids)
		check(quote.price==unit*4+pay and quote.get("lot_pay",0)==pay,"超过门槛整单只加一次")
		var stamps:={}
		for key in ids: stamps[key]=s.trade.snapshot(s.inv,key)
		success(s.inv.move(ids[0],"bag"))
		check(s.trade.sell_group(s,ids,stamps)!="" and s.day.cash==cash and s.inv.count_kind("cloth")==4,"旧报价失效无损失")
		success(s.inv.move(ids[0],"shelf"))
		success(s.trade.sell_group(s,ids))
		check(s.trade.sell_group(s,ids)!="" and s.day.cash==cash+quote.price,"实际收齐且阻止重复结算")
		check(s.flow.counter_book.familiar("tailor","cloth")==n+1 and not s.flow.counter_book.familiar("tailor","screw"),"同日多件只算一天，按人和货记")
		s.flow.close(s)
		check(s.flow.ack(s),"关店")
		sleep(s)
		s=restore(s)
	var bad:=s.dump()
	bad.flow.counter_book.customers.tailor.cloth.days=4
	check(not Session.new().restore(bad),"拒读越界成交日")
	bad=s.dump()
	bad.flow.counter_book.customers.tailor.cloth.date=s.day.day+1
	check(not Session.new().restore(bad),"拒读未来成交")
	bad=s.dump()
	bad.flow.counter_book.erase("customers")
	check(not Session.new().restore(bad),"拒读缺失的复购账")
	return true

func ranks()->bool:
	context="扩店货架"
	for rank in [3,7]:
		for roll in [1,2,3,4,9,23,111,678]:
			var s:=shop(rank,roll,16 if roll<5 else 23+roll%8)
			for kind in ["screw","cloth","wire","wood","cord","spring","cup","metal","cell","grain","gloves","tin","lens","oilskin"]:
				var uid:=s.inv.add(kind,"shelf",60,"上架")
				if uid=="": uid=s.inv.add(kind,"kitchen",60,"上架")
				check(uid!="","完整备货 "+kind)
			var appointments:=[]
			for guest in s.trade.queue:
				if guest.seller or guest.story or guest.has("pickup") or guest.get("important",false) or guest.has("purpose") or guest.has("concert") or guest.has("keepsake"): appointments.append(guest.duplicate(true))
			stable(s)
			for guest in appointments:
				check(guest in s.trade.queue,"保留约访、剧情与独立需求 "+str(guest.id))
			var available:={}
			for guest in s.trade.queue:
				var has_goods:=s.inv.owned().any(func(it):
					var price:=s.trade.price_for(s.inv,it.id,guest)
					return price>0 and price<=guest.budget)
				if has_goods: available[guest.kind]=true
				if guest.get("shop_visit",false):
					check(has_goods,"扩店来客有货可卖")
					check(s.trade.queue.filter(func(g):return g.id==guest.id).size()==1,"同一客人不重复招来")
			# 特殊话题和预约可能占满十位，不能要求把剧情人物一律换成买家。
			if s.trade.queue.size()<10: check(available.size()>=2,"有名额时保留可买现货的客人")
	return true

func expansion()->bool:
	context="同货架扩店"
	for rank in range(3,8):
		var s:=shop(rank)
		var fixed:=[]
		for pair in [["engineer","wood"],["collector","metal"]]:
			var visit:=Walk._buyer(s,pair[0],pair[1])
			visit.story=true
			fixed.append(visit)
		set_queue(s,fixed.duplicate(true))
		# 两位原有客人，六位街坊各有一件可买的不同现货。杯子放副柜，先匹配主柜专用货。
		for kind in ["wood","metal","oilskin","kit","spring","clock","grain","cup"]:
			var uid:=s.inv.add(kind,"kitchen" if kind=="cup" else "shelf",50,"备货")
			check(uid!="","摆入 "+kind)
		stable(s)
		check(s.trade.queue.slice(0,2)==fixed,"原有生意仍在")
		var distinct:={}
		for g in s.trade.queue:
			check(not distinct.has(g.kind),"每种货只匹配一次")
			distinct[g.kind]=true
			check(s.inv.owned().any(func(it):
				var payment:=s.trade.price_for(s.inv,it.id,g)
				return payment>0 and payment<=g.budget),"有匹配且预算足够的实物")
		check(distinct.size()==rank+1,"扩店到 %d 级，可成交品类 %d"%[rank,distinct.size()])
	return true

func upgrade_before_open()->bool:
	context="开门前扩店"
	var s:=shop(2)
	s.day.cash=s.flow.COST[3]
	var uid:=s.inv.add("cloth","shelf",70,"布料")
	var buyer:=Walk._buyer(s,"tailor","cloth")
	s.flow.counter_book.customers={"tailor":{"cloth":{"days":2,"date":14}}}
	Walk._repeat(s,buyer)
	check(buyer.lot==2 and s.trade.display_bonus(s.inv,s.inv.items[uid],buyer)==4,"扩店前报价")
	set_queue(s,[buyer])
	success(s.flow.upgrade(s))
	check(s.trade.level==3 and s.day.cash==0,"开门前扩店只扣一次钱")
	check(s.trade.queue.any(func(g):return g.id=="tailor" and g.get("lot")==3),"未开门的熟客按新店级凑单")
	check(s.trade.display_bonus(s.inv,s.inv.items[uid],buyer)==14,"当天陈列已按新店级加价")
	stable(s)
	restore(s)
	return true

func _initialize()->void:
	for scenario in [fresh_arrival,stale_arrival,repeat_sales,ranks,expansion,upgrade_before_open]:
		check(scenario.call()==true,"完整演练 "+scenario.get_method())
	print("Retail growth ",checks," checks, ",failures," failed")
	quit(int(failures>0 or checks<300))
