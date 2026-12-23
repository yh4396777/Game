extends "res://tests/first_week.gd"
## 接着送样首周经营到第 30 夜。第 9 日起比较不挂牌和给陈列数量最多的一类货打九折。
const Prices=preload("res://shop/street_prices.gd")
const Food=preload("res://pack/consumables.gd")
const Walk=preload("res://shop/walk_ins.gd")
var continuation:Session
var last_haul:Dictionary={}
var route:=""

func resupply(s:Session,area:String)->void:
	var owned:={}
	for item in s.inv.owned(): owned[item.id]=true
	super.resupply(s,area)
	last_haul={}
	for item in s.inv.owned():
		if not owned.has(item.id): last_haul[item.id]=item.kind
	if date==8: continuation=s

func counter(s:Session,commissions:bool)->void:
	var for_sale:={}
	for item in s.inv.owned():
		if last_haul.get(item.id)==item.kind and s.inv.sellable(item): for_sale[item.id]=item.kind
	var start:int=s.day.cash
	var rank:int=s.flow.rank
	super.counter(s,commissions)
	var sold:=[]
	for id in for_sale:
		if not s.inv.items.has(id): sold.append(for_sale[id])
	if date>2:
		print("HAUL ",JSON.stringify([s.draw_seed,route,date,rank,last_haul.size(),for_sale.size(),sold.size(),s.day.cash-start,sold]))

func tag(s:Session)->String:
	if not Prices.pricing(s): return ""
	var groups:={}
	for item in s.inv.list_at("shelf"):
		if not Prices.can_tag(s,item): continue
		var kind:=Prices.kind_of(s.inv,item)
		if not groups.has(kind): groups[kind]=[]
		groups[kind].append(item.id)
	if not groups: return ""
	var kinds:=groups.keys()
	kinds.sort()
	var key:String=kinds[0]
	for k in kinds:
		if groups[k].size()>groups[key].size(): key=k
	success(Prices.sign(s,"sale",groups[key][0],date))
	return key

func consume(s:Session)->void:
	for kind in ["meal","water_large","water","water_small","milk","juice"]:
		for item in s.inv.owned():
			if item.kind!=kind or s.inv.fresh_factor(item)<=0: continue
			if kind=="meal" and s.body.food<80: success(Food.eat(s.inv,s.body,item.duplicate(true)))
			elif kind!="meal" and s.body.water<1500: success(Food.drink(s.inv,s.body,item.duplicate(true)))

## 假设新规则。先按旧货估价挑昨晚的新货，再用真实预算和顾客偏好找一位买家。
## 兼顾食水和订单，绝不预读明早谁会收哪件货来挑货。
func special(s:Session,mode:int)->void:
	var extra:=mode!=33
	var stock:=[]
	for it in s.inv.owned():
		if last_haul.get(it.id)!=it.kind or it.kind in ["meal","water","water_small","water_large","milk","juice"]: continue
		if not s.inv.sellable(it) or not s.inv.stockable(it) or it.get("personal",false) or it.get("marked",false) or it.get("order_tags",[]) or s.trade.held_for(it.id)!="": continue
		if not Prices.ERRANDS.values().any(func(goods):return it.kind in goods): continue
		stock.append(it)
	if not stock: return
	stock.sort_custom(func(a,b):return s.trade.suggested(s.inv,a)>s.trade.suggested(s.inv,b))
	var queue:Array=s.trade.queue
	var used:={}
	var slot:=-1
	for j in queue.size():
		var g:Dictionary=queue[j]
		used[g.id]=true
		if Walk._ordinary(g) and not g.get("regular",false) and not g.get("street_pick",false) and not g.has("lead_return") and not g.has("intro_job") and g.kind!=s.day.demand:
			slot=j
	if (not extra and slot<0) or (extra and queue.size()>=10): return
	var buyer:=Walk._match(s,[stock[0]],used)
	if not buyer: return
	# 同一天、同一名额的对照。随机抽未在店内的街坊，再从其日常采购清单等概率抽一项。
	if mode>=35:
		var ids:=Prices.ERRANDS.keys().filter(func(id):return not used.has(id))
		var rng:=RandomNumberGenerator.new()
		rng.seed=hash([s.draw_seed,s.day.day,mode,"control"])
		var who:String=ids[rng.randi_range(0,ids.size()-1)]
		var kinds:Array=Prices.ERRANDS[who]
		var want:String=kinds[rng.randi_range(0,kinds.size()-1)]
		buyer=Walk._buyer(s,who,want)
		if want=="water": buyer.water_min=60
		Walk.Dialogue.prepare(buyer,s.trade.memories.get(who,{}),s.day.day,s.market.flags.get("city_events",{}),s.trade._catalog())
	buyer.no_booking=true
	buyer.street_pick=true
	if extra:
		queue.append(buyer)
		s.trade.total+=1
		s.trade.buyers+=1
	else: queue[slot]=buyer

## 同一晚结算前只改店级，隔天照原策略接客。只测柜台，不把扩建费当收入。
func size_trial(s:Session)->void:
	var state:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	for variant in [1,2,3,4,5,6,7,31,32,33,34,35,36,37,38,39,40,41,42]:
		var tier:int=variant if variant<10 else 3
		var clone:=Session.new()
		check(clone.restore(state.duplicate(true)),"店级对照读档")
		clone.flow.rank=tier
		success(clone.close_day())
		var before:int=clone.day.cash
		clone.prepare_counter()
		if variant>=33: special(clone,variant)
		if variant in [31,32]:
			# 仅在桥接函数内复用现成的两种匹配强度。此前排队、剧情及实际成交记忆不变。
			var f:Dictionary=clone.flow.flags
			var actual:int=f.sale_days
			f.sale_days=8 if variant==31 else 5
			preload("res://shop/walk_ins.gd")._bridge(clone)
			f.sale_days=actual
		var count:int=clone.trade.queue.size()
		var units:int=clone.inv.owned().filter(func(item):return clone.inv.sellable(item)).size()
		var prior:=route
		route="tier"+str(variant)
		date+=1
		counter(clone,false)
		date-=1
		route=prior
		print("SIZE ",JSON.stringify([s.draw_seed,date+1,variant,units,count,clone.trade.served,clone.day.cash-before]))

## 检查重复试机能否代替更复杂的经营。升到三级前送旅店，之后发剧场。
func fan_route(s:Session)->String:
	if s.coast.receipt:
		if s.coast.collect(s,"T",s.coast.trips,true)!="": return "满柜"
	if s.local_trade.stage("T")<3 or s.day.cash<31 or not s.coast.available(s): return "未备妥"
	if not s.bench.rack: success(s.bench.buy(s,"fan_a"))
	var d:Dictionary=s.bench.rack.values()[0]
	preload("res://shop/device.gd").listen(d,1)
	var packed:String=s.bench.pack(s,d.id)
	if packed=="柜子和背包都放不下，机器还在工位上。": return "待装箱"
	success(packed)
	if s.flow.rank<3:
		var pay:int=s.local_trade.quote(s,"T",s.inv.items[d.id])
		success(s.local_trade.handover(s,"T",d.id,date,pay))
		return "旅店"
	var draft:=[{"uid":d.id,"port":"T"}]
	var quote:Array=s.coast.quote(s,draft)
	success(s.coast.sail(s,draft,quote,date))
	return "剧场"

func play(s:Session,policy:String)->void:
	route=policy
	for n in range(9,31):
		date=n
		check(s.day.day==date,"日期")
		var opening:int=s.day.cash
		for unit in s.inv.owned():
			if unit.kind.begins_with("empty_") or s.inv.fresh_factor(unit)==0:
				if unit.loc!="bag" and s.inv.move(unit.id,"bag")!="": continue
				success(s.inv.discard(unit.id))
		var label:=tag(s) if policy=="sale" else ""
		if policy=="fan": label=fan_route(s)
		var extra:int=s.day.cash-opening
		counter(s,false)
		var revenue:int=s.day.cash-opening-extra
		var misses:=0
		var records:Array=s.flow.flags.get("turnover",[])
		if records and records[0].date==date:
			for v in records[0].miss.values(): misses+=int(v)
		unload(s)
		var bag_fee:=0
		if policy=="bag" and s.inv.bag_tier==0 and s.day.cash>=180:
			var offer:Dictionary=s.inv.bag_offer()
			if s.inv.upgrade_bag()=="":
				bag_fee=offer.price
				check(s.day.post(-bag_fee,"升级",offer.name),"升级背包")
				s.changed()
		resupply(s,["depot","apartment","ferry"][date%3])
		consume(s)
		var reserve:=s.day.cash as int
		if policy in ["meal","fan","bag"] and s.body.forecast().hunger>=200:
			for j in 2:
				if s.body.food>=100: break
				var meals:Array=s.inv.owned().filter(func(x):return x.kind=="meal" and s.inv.fresh_factor(x)>0)
				if not meals:
					if Supply.local_buy(s,"meal",date,Supply.local_left(s,"meal"))!="": break
					meals=s.inv.owned().filter(func(x):return x.kind=="meal" and s.inv.fresh_factor(x)>0)
				success(Food.eat(s.inv,s.body,meals[0].duplicate(true)))
		var paid:int=reserve-s.day.cash
		var cost:=0
		if s.flow.rank<7 and s.day.cash>=s.flow.COST[s.flow.rank+1]+31*int(policy=="fan"):
			cost=s.flow.COST[s.flow.rank+1]
			success(s.flow.upgrade(s))
		var risks:=s.body.forecast()
		if policy=="meal" and date in [15,22,29] and risks.causes.is_empty(): size_trial(s)
		var expected:int=s.coast.voyage.rows[0].signed if s.coast.voyage and not risks.causes else 0
		success(s.close_day())
		cost+=bag_fee
		check(s.day.cash==opening+extra+revenue-cost-paid+expected,"现金核对")
		print("DATA ",JSON.stringify([s.draw_seed,policy,date,label,opening,revenue,cost,s.day.cash,s.flow.rank,misses,paid,extra,expected,risks]))
		if s.ending: break
		if date in [15,22,30]:
			var copy:=Session.new()
			check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))),"月内读档")
			s=copy

func _initialize()->void:
	for seed_id in SEEDS:
		route="week"
		last_haul={}
		context=str(seed_id)
		var summary:=week(seed_id,false)
		check(continuation.day.day==9 and continuation.day.cash==summary.cash,"第 9 日分流")
		var start:Dictionary=JSON.parse_string(JSON.stringify(continuation.dump()))
		var baseline:=last_haul.duplicate()
		for policy in ["plain","sale","meal","fan","bag"]:
			last_haul=baseline.duplicate()
			var s:=Session.new()
			check(s.restore(start.duplicate(true)),"复制同一进度")
			play(s,policy)
	print("Checks failed ",failures)
	quit(int(failures>0))
