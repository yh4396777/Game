extends SceneTree
## godot --headless --path game --script res://tests/first_week.gd
## 模拟查看开局柜包、移动至门口和配送箱、成功撤离，省去寻路、战斗和界面。
## 两条路线都从空店开始，钱、库存、订单和升级均走正式规则。第二条还完成来客委托。
const Session=preload("res://core/session.gd")
const Contacts=preload("res://shop/street_contacts.gd")
const Supply=preload("res://shop/supplies.gd")
const SEEDS:=[23,1,2,3,4,5,6,7,8,9,111,222,333,444,555,678]
const TRIPS:={2:"ferry",3:"depot",4:"apartment",5:"ferry",6:"depot",7:"apartment",8:"ferry"}
const ROOMS:={"apartment":["tank","tools","closet","fridge","locker"],"ferry":["cold","galley","office"],"depot":["shipment","manifest","unload","sealed"]}
const LOOT:=["tin","spring","water_large","water","water_small","meal","milk","juice","cell","cord","cloth","grain","clock","screw","wire","cup","lens","scrap_radio","coil","wood"]
const FOOD_COST:=Supply.STOCK.meal+Supply.STOCK.water_large+Supply.FREIGHT
var failures:=0
var reloads:=0
var context:=""
var date:=1

func check(ok:bool,label:String) -> void:
	if ok: return
	failures+=1
	printerr("FAIL %s D%d  %s"%[context,date,label])

func success(error:String) -> void:
	check(error=="",error)

func _initialize() -> void:
	for commissions in [false,true]:
		var route:="到店＋拟音包裹" if commissions else "到店"
		var reached:=0
		var cash:=0
		var minimum:=2147483647
		var latest:=0
		for seed_id in SEEDS:
			context="%s seed=%d"%[route,seed_id]
			var result:=week(seed_id,commissions)
			if result.is_empty(): continue
			if result.upgrade>0: reached+=1
			latest=maxi(latest,result.upgrade)
			cash+=result.cash
			minimum=mini(minimum,result.cash)
		context=route
		check(reached>=(SEEDS.size() if commissions else 14),"首周 Lv.2 覆盖不足")
		print("%s   Lv.2 %d/%d，最迟 D%d，结余平均 %.1f G，最低 %d G"%[route,reached,SEEDS.size(),latest,float(cash)/SEEDS.size(),minimum])
	check(reloads==2*7*SEEDS.size(),"缺少跨日存读档")
	print("First week · %d reloads, %d failed"%[reloads,failures])
	quit(int(failures>0))

func week(seed_id:int,commissions:bool) -> Dictionary:
	date=1
	var s:=Session.new()
	s.new_game(seed_id)
	check(s.day.cash==0 and s.inv.owned().is_empty(),"空店开局")
	s.flow.do_step(s,"mobile")
	s.flow.flags.read_tip=true
	s.flow.do_step(s,"bag")
	success(s.enter())
	for key in ["well","stall"]: s.flow.do_step(s,key)
	for item in s.inv.list_at("opening_box"): success(s.inv.move(item.id,"bag"))
	success(s.finish(true))
	for key in ["prints","till","shelf"]: s.flow.do_step(s,key)
	for item in s.inv.list_at("bag"):
		if item.kind in ["beef","water","cup"]: success(s.inv.move(item.id,"shelf"))
	s.flow.do_step(s,"sign")
	success(s.close_day())
	var opening:int=s.day.cash
	check(opening==100 and s.flow.rank==1,"开业金与初始等级")
	var upgrade:=0
	for day in range(2,9):
		date=day
		for unit in s.inv.owned():
			if unit.kind.begins_with("empty_") or s.inv.fresh_factor(unit)==0:
				if unit.loc!="bag" and s.inv.move(unit.id,"bag")!="": continue
				success(s.inv.discard(unit.id))
		if s.day.day!=date:
			check(false,"未能进入营业日")
			return {}
		if s.flow.deliveries:
			s.level=1
			s.feet.x=preload("res://shop/supplies.gd").DELIVERY_X
			for row in s.flow.deliveries.duplicate():
				var receipt:=Supply.collect(s,row.uid)
				if receipt=="随身包装不下，改放售货柜。":
					check(row in s.flow.deliveries,"首次领取失败货物仍在箱中")
					receipt=Supply.collect(s,row.uid,true)
				success(receipt)
				check(row not in s.flow.deliveries,"配货只签收一次")
			unload(s)
		counter(s,commissions)
		if commissions: commission(s)
		unload(s)
		if TRIPS.has(date): resupply(s,TRIPS[date])
		restock(s)
		if s.flow.rank==1 and s.day.cash>=s.flow.COST[2]:
			success(s.flow.upgrade(s))
			check(s.flow.rank==2,"升级未生效")
			upgrade=date
		if s.flow.rank>=2 and s.day.cash>=FOOD_COST and s.inv.count_kind("water_large")==0 and date<8:
			var cart:=["meal","water_large"]
			if s.day.cash>FOOD_COST+96: cart.append_array(["raincoat","gloves","beer","beer"])
			success(Supply.checkout(s,cart,s.flow.supply_serial))
		var goods=preload("res://pack/consumables.gd")
		for kind in ["meal","water_large","water","water_small","milk","juice"]:
			for item in s.inv.owned():
				if item.kind!=kind or s.inv.fresh_factor(item)<=0: continue
				if kind=="meal" and s.body.food<80: success(goods.eat(s.inv,s.body,item.duplicate(true)))
				elif kind!="meal" and s.body.water<1500: success(goods.drink(s.inv,s.body,item.duplicate(true)))
		var meals:int=s.inv.count_kind("meal")
		var drinks:int=s.inv.count_kind("water")
		success(s.close_day())
		check(s.day.day==date+1 and s.ending.is_empty(),"主动吃喝并生还")
		check(s.inv.count_kind("meal")==meals and s.inv.count_kind("water")==drinks,"不再自动扣餐水")
		var clone:=Session.new()
		if not clone.restore(JSON.parse_string(JSON.stringify(s.dump()))):
			check(false,"读取跨日存档")
			return {}
		reloads+=1
		check(clone.day.cash==s.day.cash and clone.flow.rank==s.flow.rank and clone.inv.items.size()==s.inv.items.size(),"读档资产")
		check(clone.local_trade.dump()==s.local_trade.dump(),"街坊合作存档")
		s=clone
	check(s.market.rent==0 and s.market.debt==0,"积欠租金或定金")
	check(s.day.cash+int(upgrade>0)*s.flow.COST[2]>opening,"扣除营业支出后未回本")
	check(s.local_trade.progress.get("L",0)>=3 and s.market.partners.has("engineer"),"广播室未转入批购")
	if commissions:
		check(s.foley.delivered>0 and s.parcel.unread,"录音交付与包裹签收")
		check(upgrade in [4,5],"完成委托后应在 D4 或 D5 升级")
	else:
		check(not s.foley.accepted and not s.parcel.accepted,"到店路线未接额外委托")
	return {"upgrade":upgrade,"cash":s.day.cash}

func counter(s:Session,commissions:bool) -> void:
	s.level=1
	s.feet=Vector2(524,615)
	s.prepare_counter()
	var t=s.trade
	success(t.open(s.day,s.market.orders))
	s.market.opened(s)
	for _slot in t.queue.size():
		var g:Dictionary=t.current()
		if not g:
			check(false,"来客队列提前结束")
			return
		success(t.start_service())
		t.greet(s)
		if g.get("important",false):
			if g.id=="rain": success(t.answer_rain(s.day,0))
			success(t.conclude(s.day))
			continue
		if g.has("keepsake"):
			if commissions and g.keepsake in ["foley","parcel"]:
				t.hear(s.day)
				if g.keepsake=="foley": check(s.neighbours.try_sound(s),"先试拉卷闸门")
				check(s.neighbours.accept(s,g.keepsake),"听完托事再答应")
			success(t.dismiss(s.day))
			continue
		if g.has("pickup"):
			check(false,"未签约的路线出现取货来客")
			return
		if g.seller:
			success(t.dismiss(s.day))
			continue
		if g.has("neighbour"):
			var a=s.local_trade
			if a.can_collect(s): a.collect_at_counter(s)
			var stock:Array=a.stock(s,g.neighbour)
			if not stock:
				success(t.dismiss(s.day))
				continue
			stock.sort_custom(func(i,j):return a.quote(s,g.neighbour,i)>a.quote(s,g.neighbour,j))
			var uid:String=stock[0].id
			var amount:int=a.quote(s,g.neighbour,stock[0])
			var cash:int=s.day.cash
			success(t.sell_group(s,[uid],{uid:t.snapshot(s.inv,uid)}))
			check(s.day.cash==cash+amount and not s.inv.items.has(uid) and a.dates.get(g.neighbour)==date,"街坊当面付钱、原件离柜")
			continue
		# D4、D7 距下一班补给船还有两夜，只出售余量。
		var reserve:=2 if date in [4,7] else 1
		var spare:={"water_large":0,"water_small":0,"milk":0,"juice":0,"meal":s.inv.count_kind("meal")-reserve,"water":s.inv.count_kind("water")-reserve}
		var choices:Array=s.inv.owned()
		choices.sort_custom(func(a,b):return t.unit_offer(s.inv,a.id)>t.unit_offer(s.inv,b.id))
		var picks:=[]
		var total:=0
		for item in choices:
			var price:int=t.unit_offer(s.inv,item.id)
			if price<1: continue
			if t.queue.any(func(guest):return guest.has("neighbour") and s.local_trade.eligible(guest.neighbour,item)): continue
			var bundle:Dictionary=t.selection(s.inv,picks+[item.id],{},s)
			if bundle.price>g.budget: continue
			if item.kind in spare:
				if spare[item.kind]<=0 or price<9: continue
				spare[item.kind]-=1
			total=bundle.price
			picks.append(item.id)

		if picks and t.selection(s.inv,picks).error=="":
			var before:int=s.day.cash
			success(t.sell_group(s,picks))
			check(s.day.cash==before+total,"柜台实收")
		else:
			s.shortage()
			success(t.dismiss(s.day))
	s.flow.close(s)
	check(s.flow.ack(s),"打烊报告")

func street_buy(s:Session,kind:String) -> void:
	s.level=1
	s.feet=Vector2(s.neighbours.CART_X,615)
	var old:int=s.inv.count_kind(kind)
	var price:int=s.neighbours.STOCK[kind]
	var balance:int=s.day.cash
	var quote:Dictionary=s.neighbours.ask(s,kind)
	check(not quote.is_empty() and quote.get("amount",0)==-price,"老纪的摊前报价")
	var message:String=s.neighbours.exchange(s,quote)
	check(s.inv.count_kind(kind)==old+1 and s.day.cash==balance-price,"旧街摊 "+message)

func restock(s:Session)->void:
	var a=s.local_trade
	if a.stage("L")>=3 or a.stock(s,"L"): return
	var goods:String=["cup","bulb","lamp"][a.stage("L")]
	if goods in s.neighbours.STOCK and s.day.cash>=s.neighbours.STOCK[goods]: street_buy(s,goods)

func unload(s:Session) -> void:
	# 存放不下就留在包里，下次搜集继续受格数与重量限制。
	for item in s.inv.list_at("bag"):
		if (item.kind in ["meal","water"] or s.inv.fresh_factor(item)==0) and s.inv.move(item.id,"kitchen")=="": continue
		s.inv.move(item.id,"shelf")
	s.changed()

func travel_to(s:Session,target:String) -> void:
	s.harbor.marked=target
	for n in s.harbor.ROUTES.size():
		if s.harbor.area==target: return
		var id:String=s.harbor.next_gate(s)
		var place:Array=preload("res://world/locations.gd").get_map(s).get(id,[])
		if place.is_empty(): break
		s.level=place[1]
		s.feet=Vector2(place[0],765-s.level*150)
		success(s.harbor.cross(s,id))
	check(s.harbor.area==target,"路线可达 "+target)

func resupply(s:Session,area:String) -> void:
	if date==2:
		success(s.enter("trail"))
		for k in Contacts.visitors(s):
			s.feet=Vector2(Contacts.SPOTS[k],615)
			check(Contacts.accept(s,k),"首夜把店址告诉"+k)
		check(s.flow.flags.has("street_L") and s.local_trade.progress.is_empty(),"只认人，不代卖")
		s.feet=Vector2(388,615)
		s.finish(true)
		return
	success(s.enter("walk_"+area))
	var h=s.harbor
	travel_to(s,area)
	check(h.area==area,"前往补给点")
	if area=="depot" and s.local_trade.stage("T")<3 and s.inv.count_kind("desk_fan")==0:
		travel_to(s,"factory")
		for item in s.inv.list_at("lathe"):
			if item.kind in ["desk_fan","coil"] and s.inv.count_kind(item.kind)==0: s.inv.move(item.id,"bag")
		travel_to(s,area)
	for kind in LOOT:
		var cap:=3 if kind in ["meal","water"] else 1
		if kind=="meal": cap=mini(cap,4-s.inv.count_kind("meal"))
		if kind in ["screw","cord","cloth"]: cap=3
		if kind not in ["meal","water","water_small","water_large","milk","juice"]: cap-=s.inv.count_kind(kind)
		for room in ROOMS[area]:
			if cap<=0: break
			var candidates:Array=s.inv.list_at(room)
			if kind not in ["water_large","water_small","water"]: # 未检测水质不参与挑选
				candidates.sort_custom(func(a,b):return a.q>b.q)
			for item in candidates:
				if item.kind==kind and cap>0 and s.inv.move(item.id,"bag")=="": cap-=1
	s.changed()
	travel_to(s,"street")
	s.finish(true)
	check(not s.away() and h.last_return.get("success",false),"成功带货回店")
	unload(s)

func commission(s:Session) -> void:
	var a=s.foley
	if a.accepted and not a.delivered:
		if s.neighbours.unread(s,"foley"): s.trade.clues["read:foley"]=s.day.day
		for n in [0,3,4,5]: a.draft.append(a.hit(s,n,n*1600,84))
		success(preload("res://tests/foley_visit.gd").deliver(s))
	var p=s.parcel
	if p.accepted and not p.count and not p.unread and not p.due:
		success(p.place(s,"lunch",Vector2i(1,0),1))
		success(p.place(s,"ticket",Vector2i(1,1),0))
		success(p.place(s,"family",Vector2i(1,2),0))
		success(p.post(s))
