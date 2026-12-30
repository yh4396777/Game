extends "res://tests/street_salvage.gd"
## 从开店木箱出发，用店里真正收到的现金出第二趟。只省去移动和等客动画。
const Prices=preload("res://shop/street_prices.gd")
const Walk=preload("res://shop/walk_ins.gd")
const Sort=preload("res://shop/sorting.gd")
const Air=preload("res://raid/air.gd")
const Supply=preload("res://shop/supplies.gd")
const SaleGrid=preload("res://ui/sale_grid.gd")

func copy(s):
	var other:=Session.new()
	check(other.restore(JSON.parse_string(JSON.stringify(s.dump()))),"同一局完整续玩 "+other.restore_issue)
	return other

func opening(seed_id:int):
	var s:=Session.new()
	s.new_game(seed_id)
	s.flow.do_step(s,"mobile")
	s.flow.flags.read_tip=true
	s.flow.do_step(s,"bag")
	check(s.enter()=="","去旧街")
	for step in ["well","stall"]: s.flow.do_step(s,step)
	for item in s.inv.list_at("opening_box"): check(s.inv.move(item.id,"bag")=="","搬开店货")
	check(s.finish(true)=="","带开店用料回家")
	for step in ["prints","till","shelf"]: s.flow.do_step(s,step)
	for item in s.inv.list_at("bag"): check(s.inv.move(item.id,"shelf")=="","开店摆货")
	s.flow.do_step(s,"sign")
	check(s.close_day()=="" and s.day.day==2,"首营业日")
	s.prepare_counter()
	check(s.trade.open(s.day,s.market.orders)=="","首次翻牌")
	s.market.opened(s)
	for i in s.trade.total:
		s.trade.start_service()
		s.trade.greet(s)
		var sold:=false
		for it in Walk.stock(s):
			if s.trade.selection(s.inv,[it.id]).error!="": continue
			check(s.trade.sell_group(s,[it.id])=="","首次交易")
			sold=true
			break
		if not sold: s.trade.dismiss(s.day)
	s.flow.close(s)
	check(s.flow.ack(s) and s.flow.flags.sale_days==1,"只做过一天买卖")
	return s

func take_home(s)->String:
	var cash:int=s.day.cash
	check(s.enter("trail")=="" and s.day.cash==cash,"免费出发")
	var raw:Dictionary=s.inv.list_at(s.harbor.trail.current().bin).front()
	check(s.inv.move(raw.id,"bag")=="","拆下门口的料")
	check(not s.flow.counter_book.premium(raw,s.day.day+1),"还在途中")
	s.finish(true)
	check(s.flow.counter_book.premium(s.inv.items[raw.id],3)==12,"只在成功过门后认货")
	check(s.close_day()=="" and s.day.day==3,"首夜归来")
	return raw.id

func produce(s,uid:String,sorting:bool)->String:
	var ids:=[]
	if sorting:
		var quote:=Sort.quote(s,uid,"pack")
		check(quote.get("extra")==30 and Sort.commit(s,quote)=="","分料裁布")
		check(Sort.commit(s,quote)!="","不能重复裁")
		for item in s.inv.owned():
			if item.kind=="patch": ids.append(item.id)
	else:
		var recipe:=Craft.quote(s,"patch")
		check(Craft.make(s,"patch",false,recipe.ticket,ids)=="","手作台裁布")
	check(ids.size()==1 and not s.inv.items.has(uid),"一块料换一件货")
	if not ids: return ""
	var product:String=ids[0]
	check(s.flow.counter_book.sources=={product:uid} and s.flow.counter_book.premium(s.inv.items[product],s.day.day)==30,"只给成品记一次工钱")
	return product

func sell(s,id:String)->int:
	check(s.inv.move(id,"shelf")=="","布料或手作摆上主柜")
	var piece:Dictionary=s.inv.items[id]
	check(Prices.feature(s,piece,s.day.day) and Prices.pricing(s),"第一个成交日后新货能挂牌")
	if s.day.day==3: check(Prices.sign(s,"sale",id,s.day.day)!="","不提前开放九折")
	s.prepare_counter()
	var roster:Array=s.trade.queue.duplicate(true)
	s.prepare_counter()
	check(s.trade.queue==roster,"反复看营业牌不重抽")
	check(s.trade.open(s.day,s.market.orders)=="","第二次翻牌")
	s.market.opened(s)
	var pay:=0
	var bonus:=30 if piece.kind=="patch" else 12
	for i in s.trade.total:
		s.trade.start_service()
		s.trade.greet(s)
		var guest:Dictionary=s.trade.current()
		if guest.get("important",false):
			if guest.id=="rain": s.trade.answer_rain(s.day,0)
			s.trade.conclude(s.day)
			continue
		var quote:Dictionary=s.trade.selection(s.inv,[id,id])
		if pay or quote.error!="" or not quote.has("premiums"):
			s.trade.dismiss(s.day)
			continue
		check(quote.premiums=={id:bonus},"按一件主柜实物加价")
		var snapshot:={id:s.trade.snapshot(s.inv,id)}
		var before:int=s.day.cash
		check(s.inv.move(id,"bag")=="" and s.trade.sell_group(s,[id],snapshot)!="","移到包里，原报价失效")
		check(s.day.cash==before and s.flow.counter_book.premiums.is_empty(),"预览和过期确认不记账")
		check(s.trade.selection(s.inv,[id]).price==quote.price-bonus,"包内仍可普通成交")
		check(s.inv.move(id,"shelf")=="" and s.trade.sell_group(s,[id])=="","实收")
		pay=s.day.cash-before
		check(pay==quote.price and s.trade.sell_group(s,[id])!="" and s.day.cash==before+pay,"重复提交不重复入账")
	s.flow.close(s)
	check(pay>0 and s.flow.report.rows["商品销售"]==pay and s.flow.counter_book.premiums=={id:bonus},"首次夜货能找到有预算的买家 "+str(s.draw_seed)+" "+str(roster.map(func(b):return b.id+"/"+b.kind)))
	var line:String=s.flow.counter_book.summary(s)
	check(line.contains("%d G"%bonus) and line.contains("%d G"%pay) and s.flow.counter_book.night_sales==pay,"打烊列实收及其中加价")
	return pay

func chain()->void:
	var range_raw:=[]
	var range_made:=[]
	for seed_id in range(1,17):
		var s=opening(seed_id)
		var raw:=take_home(s)
		var fast=copy(s)
		var bid:=Sort.quote(fast,raw,"sell")
		check(bid.coins>=Supply.LOCAL.meal.cost and Sort.commit(fast,bid)=="" and Sort.commit(fast,bid)!="","当天收料能换一餐")
		var sold=copy(s)
		range_raw.append(sell(sold,raw))
		var id:=produce(s,raw,seed_id%2==0)
		if id=="": continue
		s=copy(s)
		var pay:=sell(s,id)
		range_made.append(pay)
		check(pay>=Air.FEE+Supply.LOCAL.meal.cost and pay>range_raw.back(),"加工增值足够换芯再吃一餐")
		var bad:Dictionary=s.dump()
		bad.flow.counter_book.premiums[id]=60
		check(not Session.new().restore(bad),"伪造加价拒读")
		bad=s.dump()
		bad.flow.counter_book.night_sales=30
		check(not Session.new().restore(bad),"账目只有加价没有货款，拒读")
		s=copy(s)
		check(s.flow.ack(s),"收账")
		var receipt:={}
		var earned:int=s.day.cash
		check(Supply.local_buy(s,"meal",3,Supply.local_left(s,"meal"),receipt)=="","用营业收入买口粮")
		check(s.body.Goods.eat(s.inv,s.body,s.inv.items[receipt.uid])=="" and s.body.food==s.body.FOOD,"亲手吃饱")
		var before:int=s.day.cash
		check(before==earned-Supply.LOCAL.meal.cost,"实扣一餐")
		check(s.enter("trail",2)!="" and not s.away() and s.day.cash==before,"昨天的换芯单无效")
		check(s.enter("trail",3)=="" and s.run.remaining==Air.BASE+Air.BONUS and s.day.cash==before-Air.FEE,"营业收入换芯再出门")
		check(preload("res://pack/return_load.gd").bare_limit(s)==14000 and s.day.cash>=earned-pay,"卖一件抵一餐和换芯，水管限重随饱腹提高")
		s=copy(s)
		Air.start(s,true)
		check(s.enter("trail",3)!="" and s.day.cash==before-Air.FEE,"续玩不重复扣款")
		s.finish(false)
		check(not s.flow.counter_book.sources and not s.flow.counter_book.premiums and s.day.cash==before-Air.FEE,"撤回无新货、不退换芯款")
	print("D3 main counter, 16 seeds, cloth ",range_raw.min(),"–",range_raw.max()," G, patch ",range_made.min(),"–",range_made.max()," G")

func next_evening():
	var s=opening(7)
	var uid:=take_home(s)
	sell(s,uid)
	check(s.flow.ack(s) and Air.offered(s),"实际跑过一趟后，摊主才提供换芯")
	return copy(s)

func boundaries()->void:
	var s=opening(7)
	var cash:int=s.day.cash
	check(not Air.offered(s) and s.enter("trail",2)!="" and not s.away() and s.day.cash==cash,"首日旧街不算用过夜探滤罐")
	check(s.enter("trail")=="" and s.run.breathe(Air.BASE),"第一次耗尽")
	s.finish(false)
	check(s.flow.counter_book.night>0 and not Air.offered(s),"撤回后当天不能换芯重开")
	check(s.close_day()=="","撤回后过夜")
	s.prepare_counter()
	check(s.trade.open(s.day,s.market.orders)=="","撤回后照常营业")
	s.market.opened(s)
	for i in s.trade.total:
		s.trade.start_service()
		s.trade.greet(s)
		if s.trade.current().get("important",false):
			if s.trade.current().id=="rain": s.trade.answer_rain(s.day,0)
			s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	s.flow.close(s)
	check(s.flow.ack(s) and Air.offered(copy(s)),"撤回也实际使用过，次晚续玩可换芯")
	s=next_evening()
	s.day.cash=Air.FEE-1
	check(s.enter("trail",3)!="" and s.day.cash==27 and not s.away(),"差一枚金币，不扣也不出发")
	s.day.cash=Air.FEE
	var spare:String=s.inv.add("spare_filter","bag",80,"手作台")
	check(not Air.offered(s) and s.enter("trail",3)!="" and s.inv.items.has(spare),"包里的实物优先，不叠加购买")
	check(s.enter("trail")=="" and s.day.cash==28 and not s.inv.items.has(spare) and s.run.remaining==Air.BASE+Air.BONUS,"普通出发只装一次手作滤芯")
	s=opening(4)
	var uid:=take_home(s)
	var old:String=s.inv.add("cloth","bag",75,"旧料")
	var book=s.flow.counter_book
	check(not book.premium(s.inv.items[old],3) and not book.premium(s.inv.items[uid],4),"老货和过夜的货无加价")
	for flag in ["personal","marked","order","order_tags"]:
		var piece:Dictionary=s.inv.items[uid].duplicate()
		piece[flag]=["预留"] if flag=="order_tags" else ("订单" if flag=="order" else true)
		check(not book.premium(piece,3),"受保护物件不算夜货 "+flag)
	var fine:String=s.inv.add("industrial_part","shelf",97,"港区")
	book.arrivals[fine]="industrial_part"
	book.sources[fine]=fine
	var buyer:=Walk._match(s,[s.inv.items[fine]],{})
	check(buyer.get("kind")=="industrial_part" and buyer.budget>=s.trade.price_for(s.inv,fine,buyer),"贵重原料也能找到买得起一件的街坊")

func at_door(s,mode:String)->void:
	g.command("new")
	g.panel.clear()
	g.s=s
	g.world.s=s
	g.hud.s=s
	g.panel.s=s
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	s.feet=Vector2(305,615)
	s.level=1
	g._sync(true)
	settle()
	key(KEY_E)

func stall(mode:String)->void:
	var s=next_evening()
	at_door(s,mode)
	var before:int=s.day.cash
	check(button("filter_offer/3")!=null and button("depart/trail")!=null,"临街门保留普通出发")
	await shot(mode+"-door")
	press("filter_offer/3")
	check(button("back") and button("back").has_focus(),"换芯默认先不换")
	await shot(mode+"-filter")
	key(KEY_ENTER)
	g.command("filter_depart/3")
	check(not s.away() and s.day.cash==before and g.panel.page=="night","回车取消后不认旧确认")
	press("filter_offer/3")
	g._background(true)
	g.command("filter_depart/3")
	g._background(false)
	check(s.day.cash==before and not s.away(),"失焦不扣款")
	press("filter_depart/3")
	g.command("filter_depart/3")
	check(s.away() and s.run.remaining==Air.BASE+Air.BONUS and s.day.cash==before-Air.FEE,"鼠标确认一次")

func desk_flow(mode:String)->void:
	var s=opening(7)
	at_door(s,mode)
	var before:int=s.day.cash
	check(button("filter_offer/2")==null and button("depart/trail")!=null,"首晚只显示免费出发")
	await shot(mode+"-first-door")
	g.command("filter_offer/2")
	g.command("filter_depart/2")
	check(not s.away() and g.panel.arg!="filter" and s.day.cash==before,"未开通换芯，直接操作也不能扣款")
	press("depart/trail")
	check(s.away() and s.run.remaining==Air.BASE and s.day.cash==before,"首晚免费推门")
	if not s.away(): return
	settle()
	var row:Dictionary=s.harbor.trail.current()
	var uid:String=s.inv.list_at(row.bin).front().id
	place("shop",row.box,1)
	key(KEY_E)
	await shot(mode+"-source")
	use_key(true)
	settle(91)
	use_key(false)
	check(s.inv.items[uid].loc=="bag","按住拆下布条")
	s.finish(true)
	check(s.close_day()=="","次晨")
	g._sync(true)
	g.show_page("desk","make:0:patch")
	await shot(mode+"-recipe")
	g.show_page("desk","sort:0:"+uid)
	await shot(mode+"-sort")
	press("desk/sort:0:"+uid+":pack")
	await shot(mode+"-sew")
	key(KEY_ESCAPE)
	check(s.inv.items.has(uid),"撤销保留原料")
	press("desk/sort:0:"+uid+":pack")
	press("desk_do/sort:"+uid+":pack")
	g.panel.clear()
	if not s.flow.counter_book.sources: return
	var id:String=s.flow.counter_book.sources.keys().front()
	preload("res://tests/shop_gesture.gd").by_sign(g)
	await shot(mode+"-bag")
	g.grip.cancel(g)
	check(s.inv.move(id,"shelf")=="","摆上主柜")
	preload("res://tests/shop_gesture.gd").by_sign(g)
	await shot(mode+"-gate")
	g.grip.cancel(g)
	s.prepare_counter()
	var customers:Array=s.trade.queue.filter(func(b):return b.kind=="patch" and not b.story)
	check(not customers.is_empty(),"主柜布贴有买家")
	if not customers: return
	# 已在 chain 跑过完整名单，这里单独复看最后一单的键鼠与日结。
	s.trade.queue=[customers.front()]
	s.trade.vendor=false
	s.trade.total=1
	s.trade.buyers=1
	check(s.trade.open(s.day,s.market.orders)=="","柜台开门")
	s.market.opened(s)
	s.trade.start_service()
	s.trade.greet(s)
	g.show_page("retail")
	await process_frame
	var grid=g.panel.get_children().filter(func(c):return c is SaleGrid).front()
	var item:Dictionary=s.inv.items[id]
	var point:Vector2=grid._clip.position+grid._grid_point(item)+Vector2.ONE*grid._grids.shelf.step*.5-Vector2(0,grid._scroll)
	click(point)
	check(grid._quote.get("premiums",{}).get(id)==30,"本笔预览")
	await shot(mode+"-quote")
	click(point,MOUSE_BUTTON_RIGHT)
	check(not s.flow.counter_book.premiums and s.inv.items.has(id),"鼠标撤回未收钱")
	click(point)
	var pay:int=grid._quote.price
	before=s.day.cash
	click(SaleGrid.CONFIRM.get_center())
	check(s.day.cash==before+pay and g.panel.page=="report" and s.flow.counter_book.premiums.get(id)==30,"打烊实收")
	await shot(mode+"-report")
	if g.panel.page=="report": press("ack")
	# 同一笔营业收入留在手里或换包。两条分支都亲自带同一地点的下一块料过门。
	var saved=copy(s)
	var cash:int=s.day.cash
	key(KEY_P)
	press("page/shop_rank")
	await shot(mode+"-upgrade")
	press("review_upgrade/pack:0")
	check(s.day.cash==cash and s.inv.bag_tier==0,"换包先看价，仍能留着今天的营业款")
	press("upgrade_pack/0")
	check(s.day.cash==cash-180 and s.inv.bag_tier==1,"营业款投入帆布背包")
	press("phone_close")
	var scores:=[]
	var sales:=[]
	for branch in [saved,s]:
		check(branch.enter("trail")=="" and branch.run.remaining==Air.BASE,"次晚默认不换芯")
		var cloth:Dictionary=branch.inv.list_at(branch.harbor.trail.current().bin).front()
		var q:int=cloth.q
		check(branch.inv.move(cloth.id,"bag")=="","再带回一块布")
		branch.finish(true)
		var kept:int=branch.inv.items[cloth.id].q
		check(kept==(floori(.9*q) if branch==saved else q),"按实际背包结算")
		check(branch.close_day()=="" and branch.day.day==4,"再次开店")
		var again=copy(branch)
		check(again.inv.items[cloth.id].q==kept and again.flow.counter_book.premium(again.inv.items[cloth.id],4)==12,"次晨品相和新货身份都在")
		scores.append(kept)
		var next:=produce(again,cloth.id,true)
		sales.append(sell(again,next))
	check(scores[1]>scores[0],"同一趟换包确实保住品相")
	check(sales[1]>sales[0],"同一趟跨过品相档，真实成交价提高")
	if mode=="normal": print("D4 same cloth, standard ",scores[0]," -> ",sales[0]," G, lined ",scores[1]," -> ",sales[1]," G")

func run()->void:
	chain()
	boundaries()
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for mode in ["normal","large","ink"]:
		await desk_flow(mode)
		await stall(mode)
	g.queue_free()
	await process_frame
	print("Night counter · ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<400))
