extends SceneTree
## godot --headless --path game --script res://tests/first_week.gd
## 模拟查看开局柜包、移动至门口和配送箱、成功撤离，省去寻路、战斗和界面。
## 两条路线都从空店开始，钱、库存、订单和升级均走正式规则。第二条还完成来客委托。
const Session=preload("res://core/session.gd")
const Supply=preload("res://shop/supplies.gd")
const SEEDS:=[23,1,2,3,4,5,6,7,8,9,111,222,333,444,555,678]
const TRIPS:={2:"ferry",3:"depot",6:"depot"}
const ROOMS:={"ferry":["cold","galley","office"],"depot":["shipment","manifest","unload","sealed"]}
const LOOT:=["meal","water","cell","cord","tin","spring","cloth","grain","wood","wire","cup","lens","umbrella","scrap_radio","coil"]
const FOOD_COST:=Supply.STOCK.meal+Supply.STOCK.water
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
		var route:="送样＋拟音包裹" if commissions else "送样"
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
	s.flow.flags.bag=true
	s.flow.flags.cabinet=true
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
		if s.day.day!=date:
			check(false,"未能进入营业日")
			return {}
		if s.flow.deliveries:
			s.level=1
			s.feet.x=977
			for row in s.flow.deliveries.duplicate(): success(Supply.collect(s,row.uid))
			unload(s)
		if date==2: sample(s)
		counter(s)
		if date in [3,4]:
			var kind:="bulb" if date==3 else "lamp"
			var old:int=s.inv.count_kind(kind)
			var message:String=s.neighbours.buy(s,kind)
			check(s.inv.count_kind(kind)==old+1,"旧街摊 "+message)
		if commissions: commission(s)
		sample(s)
		unload(s)
		if TRIPS.has(date): resupply(s,TRIPS[date])
		sample(s)
		if s.flow.rank==1 and s.day.cash>=s.flow.COST[2]+FOOD_COST:
			success(s.flow.upgrade(s))
			check(s.flow.rank==2,"升级未生效")
			upgrade=date
		if s.flow.rank>=2 and s.day.cash>=FOOD_COST:
			var cart:=["meal","water"]
			if s.day.cash>122: cart.append_array(["raincoat","gloves","beer","beer"])
			success(Supply.checkout(s,cart,s.flow.supply_serial))
		var meals:int=s.inv.count_kind("meal")
		var drinks:int=s.inv.count_kind("water")
		check(meals>=1 and drinks>=1,"睡前缺餐水")
		success(s.close_day())
		check(s.day.day==date+1 and s.day.pressure<5,"跨日或压力异常")
		check(s.inv.count_kind("meal")==meals-1 and s.inv.count_kind("water")==drinks-1,"每晚扣一餐一水")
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
	return {"upgrade":upgrade,"cash":s.day.cash}

func counter(s:Session) -> void:
	var t=s.trade
	success(t.open(s.day,s.market.orders))
	s.market.opened(s)
	for _slot in t.queue.size():
		var g:Dictionary=t.current()
		if not g:
			check(false,"来客队列提前结束")
			return
		success(t.start_service())
		if g.get("important",false):
			success(t.conclude(s.day))
			continue
		if g.has("keepsake"): s.neighbours.accept(s,g.keepsake)
		if g.has("pickup"):
			success(t.collect(s))
			continue
		if g.seller:
			success(t.dismiss(s.day))
			continue
		# D4、D7 距下一班补给船还有两夜，只出售余量。
		var reserve:=2 if date in [4,7] else 1
		var spare:={"meal":s.inv.count_kind("meal")-reserve,"water":s.inv.count_kind("water")-reserve}
		var choices:Array=s.inv.owned()
		choices.sort_custom(func(a,b):return t.unit_offer(s.inv,a.id)>t.unit_offer(s.inv,b.id))
		var picks:=[]
		var total:=0
		for item in choices:
			var price:int=t.unit_offer(s.inv,item.id)
			if price<1 or total+price>g.budget: continue
			if item.kind in spare:
				if spare[item.kind]<=0 or price<9: continue
				spare[item.kind]-=1
			total+=price
			picks.append(item.id)
			if picks.size()>=int(g.get("qty",1)): break
		if picks and t.selection(s.inv,picks).error=="":
			var before:int=s.day.cash
			success(t.sell_group(s,picks))
			check(s.day.cash==before+total,"柜台实收")
		else:
			s.shortage()
			success(t.dismiss(s.day))
	s.flow.close(s)
	check(s.flow.ack(s),"打烊报告")

func sample(s:Session) -> void:
	var t=s.local_trade
	for k in t.BONDS:
		if t.progress.has(k) and not t.claimed.has(k): success(t.gift(s,k))
	if t.remaining(s)==0: return
	var best:=0
	var target:=""
	var uid:=""
	for k in ["L","R","T","M"]:
		if date==2 and k!="L": continue # 牛肉留给开门首客
		for item in t.stock(s,k):
			var value:int=t.quote(s,k,item)
			if value>best:
				target=k
				uid=item.id
				best=value
	if best==0: return
	var before:int=s.day.cash
	success(t.handover(s,target,uid,date,best))
	check(s.day.cash==before+best and not s.inv.items.has(uid) and t.remaining(s)==0,"送样扣货、入账与次数")

func unload(s:Session) -> void:
	# 存放不下就留在包里，下次搜集继续受格数与重量限制。
	for item in s.inv.list_at("bag"):
		if item.kind in ["meal","water"] and s.inv.move(item.id,"kitchen")=="": continue
		s.inv.move(item.id,"shelf")
	s.changed()

func resupply(s:Session,area:String) -> void:
	success(s.enter("street"))
	var h=s.harbor
	s.level=h.street_level(area)
	s.feet.x=h.STREET_DOORS[area]
	success(h.cross(s,"to_"+area))
	check(h.area==area,"前往补给点")
	for kind in LOOT:
		var cap:=3 if kind in ["meal","water"] else 1
		for room in ROOMS[area]:
			for item in s.inv.list_at(room):
				if item.kind==kind and cap>0 and s.inv.move(item.id,"bag")=="": cap-=1
	s.changed()
	s.level=1
	s.feet.x=h.BACK_DOORS[area]
	success(h.cross(s,"to_street"))
	s.finish(true)
	check(not s.away() and h.last_return.get("success",false),"成功带货回店")
	unload(s)

func commission(s:Session) -> void:
	var a=s.foley
	if a.accepted and not a.delivered:
		for n in [0,3,4,5]: a.draft.append(a.hit(s,n,n*1600,84))
		success(a.deliver(s))
	var p=s.parcel
	if p.accepted and not p.count and not p.unread and not p.due:
		success(p.place(s,"lunch",Vector2i(1,0),1))
		success(p.place(s,"ticket",Vector2i(1,1),0))
		success(p.place(s,"family",Vector2i(1,2),0))
		success(p.post(s))
