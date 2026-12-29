extends RefCounted
const Relative = preload("res://core/relative_time.gd")
## 现场估价只读库存、设备和运单。清单可以撤销，签收时仍按实物复核。
const Stock=preload("res://shop/supplies.gd")
const Lines=preload("res://shop/order_lines.gd")
const Food=preload("res://pack/consumables.gd")
const Catalog=preload("res://shop/facility_catalog.gd")
const Fluid=preload("res://shop/facility_fluid.gd")

static func _has_tester(s) -> bool:
	return s.facilities.units.values().any(func(u):return u.plan=="test_station" and u.level>=0 and not u.has("eta")) or s.inv.owned().any(func(i):return i.kind in Food.TESTERS)

# 数量按采购包装折算。已付款且能按时到的运单不再采购，未领、未验均不算合格现货。
static func _need(s,order:Dictionary,line:Dictionary,basket:Array) -> Dictionary:
	var missing:=maxi(0,Lines.target(line)-Lines.stock(s.inv,line))
	var qty:=ceili(missing/500.) if line.has("ml") else missing
	var plan:={"qty":qty,"incoming":0,"ready":0,"eta":0,"cart":0,"left":qty,"test":0}
	var kind:String=line.kind
	if not qty or not Stock.STOCK.has(kind) or line.has("original"): return plan
	if kind=="water" and line.min_q>60: return plan
	if kind=="water" and not line.get("allow_untested",false):
		for item in s.inv.owned():
			if item.kind!="water" or item.proof!=0 or item.get("refilled",false) or item.ml!=item.capacity or not Lines.owned(s.inv,item): continue
			plan.test+=1
		if plan.test and _has_tester(s):
			plan.left=maxi(0,plan.left-plan.test)
			if plan.left==0: return plan
	for row in s.flow.deliveries:
		if row.kind!=kind or row.eta>order.due: continue
		var item:=Stock.preview(s,row)
		if kind!="water" and item.q<line.min_q: continue
		if Food.factor(item)<=0 or line.get("fresh",false) and (Food.factor(item)<1 or row.eta<order.due): continue
		if row.eta<=s.day.day: plan.ready+=1
		else:
			plan.incoming+=1
			plan.eta=maxi(plan.eta,row.eta)
		plan.left-=1
		if plan.left==0: break
	if plan.left and kind in basket and Stock.arrival(s,basket)<=order.due:
		if not line.get("fresh",false) or Stock.arrival(s,basket)==order.due:
			plan.cart=mini(plan.left,basket.count(kind))
	return plan

static func buy_error(p,kind:String,local:bool) -> String:
	var key:String=p.get_meta("sourcing_order","")
	if key=="": return ""
	var s=p.s
	if not s.market.orders.has(key): return "订单已结束"
	var order:Dictionary=s.market.orders[key]
	for line in Lines.rows(order):
		if line.kind!=kind: continue
		var need:=_need(s,order,line,p.get_meta("cart",[]))
		if not need.qty: return "现货已够"
		if not need.left and need.test: return "先验现货"
		if not need.left: return "已订足量"
		if need.cart>=need.left: return "清单已够"
		if local and kind=="water" and line.min_q>60: return "仅饮用级"
	return ""

static func _remaining(order:Dictionary,cost:int) -> String:
	var diff:int=order.total-cost
	return "货款扣去补货费，余 %d G"%diff if diff>=0 else "倒贴 %d G"%(-diff)

static func _coffee(s,order:Dictionary,qty:int,cash:int,notes:Array) -> void:
	var desk=s.records.counter
	var left:int=desk.COFFEE_LIMIT-desk.coffee_bought
	var night:int=s.day.day+int(s.day.raid!="fresh")
	if left<=0:
		notes.append("烘焙铺寄在废线夜市的咖啡卖完了。")
	elif night>=order.due:
		notes.append("夜市下次开摊已过交期")
	else:
		var cost:int=desk.COFFEE_PRICE*mini(left,qty)
		var intro:="接单后，" if not s.market.orders.has(order.id) else ""
		notes.append(intro+"夜里能去废线夜市找旧货商，烘焙铺在他那儿寄卖。")
		var detail:="还缺 %d 袋"%(qty-left) if left<qty else _remaining(order,cost)
		if cost>cash: detail="还差 %d G"%(cost-cash)
		notes.append("补 %d 袋共 %d G　%s"%[mini(qty,left),cost,detail])

# 不读取水的隐藏品质。整瓶蒸馏水的未检数只用于估算上限。
static func _untested(s,line:Dictionary) -> int:
	var n:=0
	for it in s.inv.owned():
		if not Lines.owned(s.inv,it) or it.kind!="distilled" or it.ml!=it.capacity or it.get("refilled",false): continue
		if it.proof<2 and s.inv.proof_floor(it)<line.min_q: n+=1
	return n

static func _testing(s,count:int) -> String:
	var portable:=false
	var charges:=0
	for it in s.inv.owned():
		if Food.TESTERS.get(it.kind,0)>=2:
			portable=true
			charges+=int(it.get("battery",{}).get("charge",0))
	var station:bool=s.facilities.units.values().any(func(u):return u.plan=="test_station" and u.level>=0 and not u.has("eta"))
	if not station and not portable: return "逐瓶验水，用普通或专业便携检测器，也能用固定水质检测台。"
	var available:=charges+(int(s.power.energy) if station else 0)
	if available<count: return "电量不够验完，还缺 %d 格。%s"%[count-available,"拿能源券给检测台充电。" if station else "给检测器换块电池。"]
	return "逐瓶验水，别拆瓶分装。"

# 用同一批次推进逻辑推演连续开工。计算上限时假定及时领货、及时补料。
static func _possible(s,id:String,line:String,kind:String,due:int,fresh:bool) -> Dictionary:
	var unit:Dictionary=s.facilities.units[id]
	var trial:=unit.duplicate(true)
	var made:=0
	var first:=0
	var ready:=0
	var start:int=s.day.day
	if trial.batch:
		var active:Dictionary=s.facilities.forecast(s,id)
		if not active or not active.day: return {"made":0,"first":0,"ready":0}
		start=active.day
		if trial.batch.line==line and start<=due and (not fresh or start==due):
			ready=int(active.spec.out[kind])
			first=start
			made+=ready
	var lots:=Catalog.lot_capacity(unit,line)
	var recipe:=Catalog.machine_recipe(unit,line,lots)
	if recipe.days==0: return {"made":made,"first":first,"ready":ready}
	if fresh: start=maxi(start,due-int(recipe.days))
	trial.batch={"line":line,"lots":lots,"left":recipe.days,"last":start,"paused":false}
	for date in range(start,due):
		var weather:=preload("res://world/climate.gd").forecast(date,posmod(s.draw_seed,65521))
		if s.facilities._advance_batch(trial,date+1,weather):
			made+=int(recipe.out[kind])
			if not first: first=date+1
			trial.batch={"line":line,"lots":lots,"left":recipe.days,"last":date+1,"paused":false}
	return {"made":made,"first":first,"ready":ready}

static func _craft_source(kind:String,name:String,quality:int) -> String:
	for tier in [1,2,3]:
		for plan in Catalog.PLANS:
			if plan=="tailor": continue
			for recipe in Catalog.lines_for(plan,tier):
				var spec:=Catalog.recipe(recipe,tier)
				if spec.out.has(kind) and spec.quality>=quality:
					return "%s　%s Lv.%d　每批 %d 件，需 %d 晚"%[name,Catalog.title(plan),tier,spec.out[kind],spec.days]
	return "%s　需另寻品质 ≥ %d 的现货"%[name,quality]

static func _production(s,line:Dictionary,qty:int,due:int) -> Array:
	var kind:String=line.kind
	var water:=kind=="distilled"
	var unit_name:=Lines.unit(line).strip_edges()
	var pending:=mini(qty,_untested(s,line)) if water else 0
	var name:String="蒸馏水" if water else s.inv.info(kind).name
	if pending==qty: return ["整瓶蒸馏水　%d 瓶待验"%pending,_testing(s,qty)]
	var made:=0
	var ready:=0
	var first:=0
	var first_active:=0
	var can_boost:=false
	var machine:=""
	var materials:=""
	for id in s.facilities.units:
		var unit:Dictionary=s.facilities.units[id]
		if unit.level<0 or unit.has("eta") or not Catalog.PLANS.has(unit.plan) or unit.plan=="tailor": continue
		for line_id in Catalog.lines_for(unit.plan,unit.tier):
			var spec:=Catalog.machine_recipe(unit,line_id)
			if not spec.out.has(kind) or not water and spec.quality<line.min_q: continue
			if water and unit.tier==3: can_boost=true
			var projection:=_possible(s,id,line_id,kind,due,line.get("fresh",false))
			if not machine: machine=Catalog.PLANS[unit.plan][0]
			made+=int(projection.made)
			ready+=int(projection.ready)
			if projection.ready and (first_active==0 or first_active>projection.first): first_active=projection.first
			if projection.first and (first==0 or first>projection.first):
				first=projection.first
				machine=Catalog.PLANS[unit.plan][0]
				var lots:=mini(Catalog.lot_capacity(unit,line_id),ceili(float(qty-pending)/spec.out[kind]))
				if lots>1: spec=Catalog.machine_recipe(unit,line_id,lots)
				var shortfalls:Dictionary=Fluid.shortfall(s.inv,line_id,unit.tier) if water else s.facilities.outstanding(s,spec.need,s.facilities.available(s,spec.need))
				var action:="同做 %d 批"%lots if lots>1 else "开工"
				materials=action+"还缺 "+Catalog.list_text(s.inv,shortfalls) if shortfalls else ""
			break
	var notes:=[]
	var pending_text:="%d 瓶待验　"%pending if pending else ""
	if not machine:
		notes.append(pending_text+("蒸馏设备和工业净水设备都能用，得备原水和能源券。" if water else _craft_source(kind,name,line.min_q)))
	elif not made and not can_boost:
		notes.append(pending_text+"%s赶不及，得另找现成的%s"%[machine,name])
	else:
		var gap:=maxi(0,qty-pending-made)
		var end:="　还缺 %d %s"%[gap,unit_name] if gap else ""
		var method:="交货前按常规生产"
		if line.get("fresh",false): method="%s　%s出锅"%[machine,Relative.when(due,s.day.day)]
		notes.append(pending_text+"%s，最多出 %d %s%s"%[method,made,unit_name,end])
		if gap and can_boost: notes.append("三级设备加速　每批耗储能 %d 点　酸雨停机时除外"%Catalog.BOOST_COST)
		elif ready: notes.append("已投料 %d %s　首批%s可领"%[ready,unit_name,Relative.when(first_active,s.day.day)])
		elif materials!="": notes.append(materials)
		else: notes.append("%s　首批最早%s可领"%[machine,Relative.when(first,s.day.day)])
	if water: notes.append(_testing(s,qty))
	return notes

static func _local(s,line:Dictionary,n:int,order:Dictionary,cash:int,only:bool) -> Dictionary:
	var k:String=line.kind
	if k not in Stock.LOCAL or line.min_q>(60 if k=="water" else 50): return {}
	if line.get("fresh",false) and order.due>s.day.day: return {}
	var left:=Stock.local_left(s,k)
	var label:String="已检水" if k=="water" else s.inv.info(k).name
	if not left: return {"text":"旧街%s　今日售罄"%label}
	if Stock.stock_bin(s,k)=="": return {"text":"旧街%s　需先腾出副柜"%label}
	var qty:=mini(n,left)
	var cost:int=Stock.LOCAL[k].cost*qty
	var detail:=_remaining(order,cost) if only else "今日余 %d"%left
	if qty<n: detail="今日余 %d，仍缺 %d%s"%[left,n-qty," 瓶" if k=="water" else Lines.unit(line)]
	if cost>cash: detail="还差 %d G"%(cost-cash)
	var text:="旧街%s ×%d　%d G　%s"%[label,qty,cost,detail]
	if cost>cash and cash<Stock.LOCAL[k].cost: return {"text":text}
	return {"text":text,"link":{"page":"local_stock","kind":k,"label":"旧街 · "+label}}

static func _pending(today:int,need:Dictionary,name:String,k:String,result:Dictionary) -> void:
	var unit:=Lines.unit({"kind":k})
	if need.test: result.notes.append("瓶装水　%d 瓶待验"%need.test)
	if need.ready:
		result.links.append({"page":"supply_log","kind":k,"label":"查"+name+"运单"})
		result.notes.append("%s已到 %d%s　一楼配送箱领取"%[name,need.ready,unit])
	if need.incoming:
		var test:="　取货后验质" if k=="water" else ""
		result.notes.append("%s在途 %d%s　预计%s到%s"%[name,need.incoming,unit,Relative.when(need.eta,today),test])

# 明细页、已签订单的快捷入口及购物时的数目限制都按同一张运单计算。
static func estimate(s,order:Dictionary,basket:Array=[]) -> Dictionary:
	var result:={"links":[],"notes":[],"risk":false}
	var notes:Array=result.notes
	var links:Array=result.links
	var terms:Dictionary=s.market.spirits_terms(s,order)
	if terms:
		notes.append(terms.note)
		result.risk=true
		result.wait_for_stock=terms.wait
	var cash:int=s.day.cash
	if not s.market.orders.has(order.id) and not terms.get("wait",false): cash+=order.deposit
	var lines:=Lines.rows(order)
	var purchases:=[]
	var needs:=[]
	var unique:=lines.size()==1
	var fresh:="常温过夜就不收了，最好取货当天送到。"
	for line in lines:
		if line.get("fresh",false) and s.day.day<order.due and not fresh in notes:
			notes.append(fresh)
			result.risk=true
		var need:=_need(s,order,line,basket)
		if not need.qty: continue
		var k:String=line.kind
		var name:String=s.inv.info(k).name
		_pending(s.day.day,need,name,k,result)
		if not need.left: continue
		if line.has("original"):
			notes.append("限原件交货")
			continue
		if k=="water" and line.min_q>60:
			notes.append("按量交货　先验质，再分装" if line.has("ml") else "整瓶交货　须逐瓶验质")
			continue
		if k=="spirits" and terms: continue
		if k not in Stock.STOCK or (60 if k in Stock.INSPECTED else 50)<line.min_q:
			notes.append_array(_production(s,line,need.left,order.due))
			result.risk=true
			continue
		if line.get("fresh",false) and Stock.arrival(s,basket+[k])<order.due and s.day.day<order.due: continue
		needs.append({"line":line,"need":need,"name":name})
		for n in need.left-need.cart: purchases.append(k)
	if not needs: return result
	var combined:=basket+purchases
	var eta:=Stock.arrival(s,combined)
	var slots:int=Stock.LIMIT-s.flow.deliveries.size()
	var delay:="港口新单" if basket.is_empty() else "合单"
	var expense:=0
	var has_port:=false
	var blocked:=""
	var port_links:=[]
	var in_cart:=0
	var test_needed:=false
	for row in needs:
		var k:String=row.line.kind
		var need:Dictionary=row.need
		var name:String=row.name
		var wanted:int=need.left-need.cart
		in_cart+=need.cart
		if wanted>0:
			var local:=_local(s,row.line,wanted,order,cash,unique and not need.cart)
			if local:
				notes.append(local.text)
				if local.has("link"): links.append(local.link)
		if s.flow.rank<2 or not Stock.allowed(s,k): continue
		if eta>order.due:
			if order.id=="coffee":
				notes.append("%s预计%s到，赶不上取货。"%[delay,Relative.when(eta,s.day.day)])
				_coffee(s,order,need.left,cash,notes)
			elif not blocked: blocked="%s预计%s到，赶不上取货。"%[delay,Relative.when(eta,s.day.day)]
			result.risk=true
			continue
		has_port=true
		expense+=Stock.STOCK[k]*int(need.left)
		var quota:=maxi(0,Stock.remaining(s,k)-basket.count(k))
		if quota<wanted:
			blocked="%s今日订购限额已用完。"%name if not quota else "%s今天还能订 %d 件，还差 %d 件。"%[name,quota,wanted-quota]
		if k=="water" and not row.line.get("allow_untested",false) and not _has_tester(s):
			test_needed=true
			continue
		if wanted and quota and slots>basket.size():
			port_links.append({"page":"supply","label":"港口 · 未检水" if k=="water" else "去订"+name,"kind":k})
	if has_port and slots<combined.size(): blocked="配送箱还要腾出 %d 个空位。"%(combined.size()-slots)
	if blocked:
		notes.append(blocked)
		result.risk=true
	elif has_port:
		var shared:=basket.size()>in_cart
		var cost:=expense+(0 if shared else Stock.FREIGHT)
		var total:=Stock.cost(combined)+Stock.FREIGHT
		var price:="拼入清单加 %d G"%cost if shared else "含运费 %d G"%cost
		if in_cart: price="清单已选 %d 件"%in_cart if not purchases else "清单已选 %d 件，待补 %d 件"%[in_cart,purchases.size()]
		if unique and needs[0].line.kind=="water": price="港口未检水　"+price
		elif not unique and needs.size()==1: price=needs[0].name+"　"+price
		var detail:="整单付 %d G"%total if shared or in_cart else _remaining(order,cost)
		if purchases and in_cart: detail="补齐共 %d G"%total
		if not unique and needs.size()<lines.size() and not shared and not in_cart: detail="今日余 %d 件"%Stock.remaining(s,needs[0].line.kind)
		if total>cash: detail="整单还差 %d G"%(total-cash)
		if test_needed: detail="另需检测器" if unique and not shared else detail+"　另需验水"
		notes.append("%s　预计%s到　%s"%[price,Relative.when(eta,s.day.day),detail])
	links.append_array(port_links)
	if in_cart and not port_links: links.append({"page":"cart","label":"核对采购清单","kind":needs[0].line.kind})
	return result
