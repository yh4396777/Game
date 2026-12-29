extends "res://tests/first_week.gd"
## 复用首周的真实过街、进货与存档路径。只固定开店前的日期、资格和个别来客。
const Prices=preload("res://shop/street_prices.gd")
const Walk=preload("res://shop/walk_ins.gd")
const Goods=preload("res://pack/consumables.gd")
const Grade=preload("res://raid/find_grade.gd")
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

# 箱里的品种和成色固定，过门、摆柜、询价到交割都走正式路径。
const COLLECTIBLES:={"tide_chronometer":220,"pilot_lantern":180,"harbor_compass":200}

func find_piece(s:Session,kind:String)->String:
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.day.hour=18
	success(s.enter("trail"))
	var uid:=s.inv.add(kind,"trail_box_pump",90,"老泵房 · 工具箱")
	check(uid!="","箱里放得下 "+kind)
	if uid=="": return ""
	success(s.inv.move(uid,"bag"))
	check(not s.inv.sellable(s.inv.items[uid]),"途中不计柜台销售")
	s.finish(true)
	sleep(s)
	date=s.day.day
	return uid

func find_sales()->bool:
	context="首夜藏品"
	var early:=shop(1,7,2)
	early.flow.flags.sale_days=1
	var first:=find_piece(early,"tide_chronometer")
	if first=="": return false
	success(early.inv.move(first,"shelf"))
	early.prepare_counter()
	var collectors:Array=early.trade.queue.filter(func(g):return g.id=="collector")
	check(collectors.size()==1 and not collectors.front().regular and collectors.front().no_booking,"主柜只招来一次现货买卖，不提前带出熟客剧情")
	for kind in COLLECTIBLES:
		context="主柜藏品 "+kind
		var s:=shop()
		var uid:=find_piece(s,kind)
		if uid=="": return false
		var price:int=COLLECTIBLES[kind]
		var mode:String={"tide_chronometer":"","pilot_lantern":"sale","harbor_compass":"feature"}[kind]
		var piece:Dictionary=s.inv.items[uid]
		check(Grade.rank_of(piece)==5 and s.inv.base_value(piece)==price,"藏品按图鉴原价")
		check(not Walk._match(s,[piece],{}),"背包内不招客")
		success(s.inv.move(uid,"shelf"))
		for mark in ["marked","personal","order_tags"]:
			piece[mark]=["reserved"] if mark=="order_tags" else true
			check(not Prices.can_tag(s,piece) and not Walk._match(s,[piece],{}),"留用的藏品不招客 "+mark)
			piece.erase(mark)
		check(not Walk._match(s,[piece],{"collector":true}),"当天已有来意，收藏家不重复出现")
		if mode!="": success(Prices.sign(s,mode,uid,date))
		set_queue(s,[])
		Walk.prepare(s)
		if s.trade.queue.size()!=1: return false
		stable(s)
		s=restore(s)
		var unit:Dictionary=s.inv.items[uid]
		check(unit.loc=="shelf" and Grade.rank_of(unit)==5 and s.inv.base_value(unit)==price,"主柜待售续玩保持藏品估价")
		open_shop(s)
		s=restore(s)
		var buyer:=s.trade.current()
		check(buyer.id=="collector" and buyer.kind==kind and buyer.regular and buyer.no_booking and not buyer.has("lot"),"收藏家看中单件现货")
		var offer:=s.trade.selection(s.inv,[uid])
		var expected:=roundi(price*2.*1.14*1.6*(.9 if mode=="sale" else 1.))
		check(offer.error=="" and offer.price==expected and offer.price<=buyer.budget,"品相、陈列、客人和折扣各算一次")
		var versions:={uid:s.trade.snapshot(s.inv,uid)}
		var cash:int=s.day.cash
		s.inv.items[uid].q=30
		check(Grade.rank_of(s.inv.items[uid])==5 and s.trade.unit_offer(s.inv,uid)<expected,"同种不同成色仍是同档")
		check(s.trade.sell_group(s,[uid],versions)!="" and s.day.cash==cash and s.inv.items.has(uid),"过时报价不可收款")
		s.inv.items[uid].q=90
		success(s.trade.sell_group(s,[uid,uid],versions))
		check(not s.inv.items.has(uid) and s.day.cash==cash+expected,"只交出选中实物并实收报价")
		check(s.trade.sell_group(s,[uid])!="" and s.day.cash==cash+expected,"重复收款无效")
		s.flow.close(s)
		check(s.flow.report.rows["商品销售"]==expected and s.flow.counter_book.night_sales==0,"打烊不叠加原料加价")
		check(s.flow.ack(s),"确认打烊单")
		s=restore(s)
		check(not s.inv.items.has(uid) and s.day.cash==cash+expected,"售后续玩没有货款或实物回滚")
	return true

func find_buyback()->bool:
	for kind in ["cloth","tide_chronometer","pilot_lantern","harbor_compass"]:
		context="废线夜市回购 "+kind
		var s:=shop()
		var uid:=find_piece(s,kind)
		if uid=="": return false
		s.day.shop="closed"
		s.flow.acknowledged=s.day.day
		s.day.hour=18
		success(s.enter("trail"))
		s.harbor.trail.arrive("tunnel")
		s.level=s.harbor.TrailRun.Layout.base("tunnel")
		s.feet=Vector2(s.harbor.trail.current().door,765-150*s.level)
		s.harbor.TrailRun._land(s)
		success(s.harbor.cross(s,"path_site"))
		s.level=0
		s.feet=Vector2(760,765)
		var counter=s.records.counter
		check(counter.near(s) and counter._takes(s.inv.items[uid]),"面对旧货商能询价")
		for refused in ["industrial_part","disc_seat","star_tide","patch","compass"]:
			check(not counter._takes({"kind":refused}),"档次不扩大旧有收购范围 "+refused)
		var amount:int=counter._pay(s,s.inv.items[uid])
		var cash:int=s.day.cash
		counter.deal(s,uid,amount+1)
		check(s.inv.items.has(uid) and s.day.cash==cash,"错价不收货")
		for i in 2: counter.deal(s,uid,amount)
		check(not s.inv.items.has(uid) and s.day.cash==cash+amount and counter.lots.has(uid),"夜市一次收款留下回条")
		if not counter.lots.has(uid): return false
		for key in ["find_source","find_grade"]:
			var bad:Dictionary=counter.dump()
			bad.lots[uid].unit[key]=5 if key=="find_grade" else "trail_box_pump"
			check(not counter.get_script().new().restore(bad,s),"回条含废弃字段拒读 "+key)
		s=restore(s)
		counter=s.records.counter
		if not counter.lots.has(uid): return false
		var cost:int=counter.buyback(s,counter.lots[uid].unit)
		check(cost>amount,"赎回多付手续费")
		for i in 2: counter.deal(s,uid,-cost)
		if not s.inv.items.has(uid): return false
		var piece:Dictionary=s.inv.items[uid]
		check(not counter.lots.has(uid) and piece.kind==kind and piece.cost==cost and s.day.cash==cash+amount-cost,"赎回原号和品种，不重复扣款")
		check(not s.flow.counter_book.sources.has(uid),"赎回后不再是免费原料")
		s=restore(s)
		if not s.inv.items.has(uid): return false
		check(s.records.counter._pay(s,s.inv.items[uid])==amount,"赎回再卖没有套利")
		s.records.counter.deal(s,uid,amount)
		check(not s.inv.items.has(uid) and s.day.cash==cash+2*amount-cost and s.day.cash<cash+amount,"重复买卖正常收取手续费")
	return true

func shift_sales()->bool:
	for kind in Prices.SHIFT_GOODS:
		context="成批上柜 "+kind
		var s:=shop()
		set_queue(s,[])
		success(s.facilities._grant(s,{kind:9},85,"店里出品",{"basis":63},"备料","bag"))
		var ids:Array=s.inv.list_at("bag").filter(func(i):return i.kind==kind).map(func(i):return i.id)
		if ids.size()!=9: return false
		success(s.inv.move(ids[0],"shelf"))
		var retail:=s.inv.add(kind,"shelf",85,"旧货行")
		Walk.prepare(s)
		check(not s.trade.queue.any(func(g):return g.has("shift_limit")),"普通进货不能替半批招客")
		s.inv.remove(retail)
		for id in ids.slice(1): success(s.inv.move(id,"shelf"))
		for flag in ["personal","marked","order_tags","order"]:
			s.inv.items[ids[1]][flag]={"order_tags":["test"],"order":"test"}.get(flag,true)
			check(Prices.batch_stock(s).size()==8,"留货不算进整批 "+flag)
			s.inv.items[ids[1]].erase(flag)
		stable(s)
		if s.trade.queue.size()!=1: return false
		var g:Dictionary=s.trade.queue.front()
		check(g.get("shift_limit")==9 and not g.has("lot"),"代买和原复购不叠加")
		if g.get("shift_limit")!=9: return false
		success(s.inv.move(ids[0],"bag"))
		s.prepare_counter()
		check(s.trade.queue.front().get("shift_limit")==8,"开门前取下一件，街坊只买现货")
		success(s.inv.move(ids[0],"shelf"))
		s.prepare_counter()
		s=restore(s)
		open_shop(s)
		s=restore(s)
		for invalid in [1,10,3.5,"9"]:
			var bad:=s.dump()
			bad.trade.queue.front().shift_limit=invalid
			check(not Session.new().restore(bad),"拒绝无效代买份数")
		var bad:=s.dump()
		bad.trade.queue.front().erase("shift_limit")
		check(not Session.new().restore(bad),"代买缺份数不能猜回单件")
		bad=s.dump()
		bad.trade.queue.front().budget=0
		check(not Session.new().restore(bad),"代买缺款不能付款")
		bad=s.dump()
		bad.trade.queue.append(bad.trade.queue.front().duplicate(true))
		check(not Session.new().restore(bad),"同日不重复代买")
		bad=s.dump()
		bad.trade.queue.front().story=true
		check(not Session.new().restore(bad),"剧情客不套成批价")
		var unit:=s.trade.unit_offer(s.inv,ids[0])
		var cash:int=s.day.cash
		var stamps:={}
		for id in ids: stamps[id]=s.trade.snapshot(s.inv,id)
		for n in range(1,10):
			var quote:=s.trade.selection(s.inv,ids.slice(0,n)+[ids[0]],stamps,s)
			var pay:int=[0,0,12,12,28,28,48,48,48,80][n]
			check(quote.error=="" and quote.get("lot_pay",0)==pay and quote.price==unit*n+pay,"同一货号不重复收，整单只加最高一档 "+str(n))
		s.market.orders.trial={"id":"trial","kind":kind,"name":"街坊","min_q":1,"qty":1,"due":s.day.day+1}
		check(Prices.batch_stock(s).size()==8 and s.trade.sell_group(s,ids,stamps)!="","订单即使没打标签也要留足")
		s.market.orders.erase("trial")
		s.inv.items[ids[2]].marked=true
		check(s.trade.sell_group(s,ids,stamps)!="" and s.day.cash==cash and s.inv.count_kind(kind)==9,"确认前被标记，整单不交货")
		s.inv.items[ids[2]].erase("marked")
		success(s.inv.move(ids[4],"bag"))
		check(s.trade.sell_group(s,ids,stamps)!="" and s.day.cash==cash,"留一份夜里用，旧报价作废")
		var single:=restore(s)
		success(single.trade.sell_group(single,[ids.front()]))
		check(single.day.cash==cash+unit and single.inv.count_kind(kind)==8 and not single.flow.counter_book.lot_pay,"只卖一件")
		success(s.inv.move(ids[4],"shelf"))
		var total:=unit*9+80
		success(s.trade.sell_group(s,ids))
		check(s.trade.sell_group(s,ids)!="" and s.day.cash==cash+total and s.inv.count_kind(kind)==0,"整批实收一次")
		check(s.day.receipts.back().basis==63 and s.day.receipts.back().qty==9,"九件成本只合计一次")
		s.flow.close(s)
		check(s.flow.report.rows["商品销售"]==total and s.flow.counter_book.lot_pay==80,"打烊单加价包含在实收里")
		s=restore(s)
		check(s.flow.counter_book.lot_pay==80 and s.day.cash==cash+total,"同版恢复打烊单")
	var mixed:=shop()
	set_queue(mixed,[])
	success(mixed.facilities._grant(mixed,{"kit":2},55,"分拣台",{"basis":14},"螺丝","shelf"))
	var red:=mixed.inv.add("harbor_compass","shelf",90,"旧港")
	Walk.prepare(mixed)
	check(red!="" and mixed.trade.queue.any(func(g):return g.id=="collector") and mixed.trade.queue.any(func(g):return g.has("shift_limit")),"收藏家与修理包买家可以同日进店")
	return true

func _initialize()->void:
	for scenario in [fresh_arrival,stale_arrival,repeat_sales,ranks,expansion,upgrade_before_open,find_sales,find_buyback,shift_sales]:
		check(scenario.call()==true,"完整演练 "+scenario.get_method())
	print("Retail growth ",checks," checks, ",failures," failed")
	quit(int(failures>0 or checks<300))
