extends RefCounted
## 亲手领过合格成品，才可让这台设备照原样续做。柜子是进出料的唯一交接处。
const C=preload("res://shop/facility_catalog.gd")
const Orders=preload("res://shop/order_lines.gd")
const Grid=preload("res://pack/grid.gd")
const BINS:=["cabinet","locker"]
var learned:={}
var links:={}
var date:=0
var received:={}
var bakery:=preload("res://shop/dock_bakery.gd").new()

static func eligible(unit:Dictionary,line:String)->bool:
	if unit.plan=="tailor" or not C.PLANS.has(unit.plan) or not C.can_produce(unit.plan,line,unit.tier): return false
	# 仅自动处理常规整批。整机、原件、拆件及需要专门决定的工艺仍由店主处理。
	return line not in ["catch","echo","radio","umbrella","craft","travel_set","receiver","airgun","pellets"] and C.LINES[line][1].size()==1

func train(id:String,unit:Dictionary,line:String)->void:
	if not eligible(unit,line): return
	var recipes:Array=learned.get_or_add(id,[])
	recipes.erase(line)
	recipes.append(line)

static func _bins(units:Dictionary)->Array[String]:
	var list:Array[String]=["kitchen"]
	for key in units:
		if units[key].level>=0 and units[key].plan in BINS: list.append(key)
	return list

static func _machine_order(ids:Array)->Array:
	# JSON 保存会对键排序，unit_10 不能在读档后越过 unit_2 抢到原料。
	ids.sort_custom(func(a,b):return int(a.trim_prefix("unit_"))<int(b.trim_prefix("unit_")))
	return ids

func manages(id:String)->bool:
	if links.has(id) or (id!="" and id==bakery.station): return true
	for rule in links.values():
		if rule.bin==id: return true
	return false

func _access(s,id:String)->String:
	var f=s.facilities
	if not s.flow.modern or s.flow.stage!="trading" or s.ending: return "现在不能调整补货。"
	if s.day.shop=="open" or s.flow.report: return "打烊后再调补货。"
	if not f.near(s,id) and not f.remote(s,id): return "走到机器旁再调补货。"
	if not links.has(id) and f.units[id].batch: return "先领走托盘里的这批货。"
	return ""

# 纸上填的是成品件数，既不按批次折算，也不因换柜或升级替店主修改。
# 空柜给出绝对上限。实际能否摆得下还要在本次扣料前用 _fits 逐格核对。
static func _maximum(size:Vector2i,shape:String)->int:
	var footprint:=Grid.cells(shape).size()
	return floori(float(size.x*size.y)/footprint)

static func _bounds(s,id:String,line:String,bin_id:String)->Vector2i:
	var out:Dictionary=C.machine_recipe(s.facilities.units[id],line).out
	var kind:String=out.keys()[0]
	return Vector2i(out[kind],_maximum(s.inv.dimensions(bin_id),s.inv.info(kind).shape))

static func quantity_issue(target:int,bounds:Vector2i)->String:
	if target<bounds.x: return "一批至少 %d 件"%bounds.x
	if target>bounds.y: return "空柜最多放 %d 件"%bounds.y
	return ""

func info(s,id:String,line:String,bin_id:String,target:int,refuel:bool)->Dictionary:
	var f=s.facilities
	if not s.flow.modern or not learned.has(id) or f.units[id].level<0: return {}
	var active:=links.has(id)
	if active:
		var rule:Dictionary=links[id]
		line=rule.line
		bin_id=rule.bin
		target=rule.target
		refuel=rule.refuel
	elif line=="": line=learned[id].back()
	var bins:=_bins(f.units)
	if not line in learned[id] or not bin_id in bins or target<0: return {}
	var bounds:=_bounds(s,id,line,bin_id)
	var issue:=quantity_issue(target,bounds) if target else ""
	var q:=_quote(s,id,line,bin_id,target if issue=="" else 0,refuel,true)
	return {"line":line,"active":active,"bin":bin_id,"max":bounds.y,"bins":bins,"refuel":refuel,
		"learned":learned[id].duplicate(),"status":q.status,"reason":_access(s,id),"issue":issue,
		"stock":q.stock,"amount":q.amount,"lots":q.lots,"target":target,
		"usable":q.usable,"ready":q.ready,"voucher":q.voucher,
		"inputs":q.ids if q.ready else [],"coupon":q.coupon if q.ready else "","energy":s.power.energy}

func enable(s,id:String,line:String,target:int,bin_id:String,refuel:bool)->String:
	if links.has(id): return "已经在自动补货。"
	if not learned.has(id) or line not in learned[id]: return "这台机器还没做过这件货。"
	if bin_id not in _bins(s.facilities.units): return "重新选个柜子。"
	var issue:=quantity_issue(target,_bounds(s,id,line,bin_id))
	if issue!="": return issue
	var err:=_access(s,id)
	if err!="": return err
	links[id]={"line":line,"target":target,"bin":bin_id,"refuel":refuel}
	var u:Dictionary=s.facilities.units[id]
	s.day.record("%s · 自动补货到%s"%[u.name,s.inv.bin_name(bin_id)])
	_try_start(s,id)
	return ""

func disable(s,id:String)->String:
	if not links.has(id): return "这台机器没开自动补货。"
	var err:=_access(s,id)
	if err!="": return err
	links.erase(id)
	var u:Dictionary=s.facilities.units[id]
	u.batch.erase("auto")
	s.day.record("%s · 停止自动补货%s"%[u.name,"，这批做完留在托盘上" if u.batch else ""])
	return ""

static func _protected(s,item:Dictionary)->bool:
	if item.get("home","")!="" or item.id in s.inv.equipped.values() or item.id==s.inv.held: return true
	if preload("res://shop/landed_goods.gd").special_oilskin(item): return true
	if item.get("marked",false) or item.get("personal",false) or item.get("lock",false): return true
	if item.get("order","")!="" or item.get("order_tags",[]) or s.trade.held_for(item.id)!="": return true
	if item.has("device") or item.has("part") or item.has("battery") or item.has("inlay") or item.has("sewn"): return true
	return s.display.placements.has(item.id) or s.inv.field.state(item.kind)!=""

static func _reserve(s,bin_id:String,need:Dictionary,gap:Dictionary={})->Dictionary:
	# 按实际余量先留够一天，再逐行分配订单。未验的水只能候补，不能假定可喝。
	var keep:={}
	if not s.market.orders and not need.has("meal") and not need.has("water"): return keep
	var stock:Array=s.inv.owned()
	stock.sort_custom(func(a,b):
		if (a.loc==bin_id)!=(b.loc==bin_id): return a.loc!=bin_id
		return a.id<b.id)
	var meal:bool=need.has("meal")
	var ml:int=int(s.body.WATER) if need.has("water") else 0
	var untested:=[]
	for it in stock:
		if not meal and ml<=0: break
		if it.home!="" or s.trade.held_for(it.id)!="" or it.get("order_tags",[]) or it.get("order","")!="": continue
		if meal and it.kind=="meal" and _full(s,it):
			keep[it.id]="留一份口粮"
			meal=false
		if ml<=0 or it.get("liquid","")!="water": continue
		if s.inv.proof_floor(it)>=60:
			keep[it.id]="饮水留 %d mL"%s.body.WATER
			ml-=it.ml
		elif it.proof==0 and it.kind not in ["raw","rainwater"]:
			untested.append(it)
	for it in untested:
		if ml<=0: break
		keep[it.id]="留作饮水，待验"
		ml-=it.ml
	if ml>0: gap.water=ml
	if meal: gap.meal=1
	if s.market.orders:
		var available:=stock.filter(func(it):return it.get("order_tags",[]) or it.get("order","")!="" or not _protected(s,it))
		for entry in Orders.allocation(s.inv,s.market.orders,available,keep,true):
			for id in entry.ids: keep[id]="订单留货"
	return keep

static func _full(s,it:Dictionary)->bool:
	if s.inv.fresh_factor(it)<=0 or it.get("refilled",false): return false
	if it.get("liquid","")!="": return it.ml==it.capacity
	return true

static func _fits(s,bin_id:String,ids:Array,kind:String,amount:int)->bool:
	# 用本批扣料后的实际空格预排一次。中途被占时，整批成品留在托盘。
	var occupied:Dictionary=s.inv.occupied(bin_id)
	for cell in occupied.keys():
		if occupied[cell] in ids: occupied.erase(cell)
	var shape:String=s.inv.info(kind).shape
	for n in amount:
		var pos:=Grid.first_fit(s.inv.dimensions(bin_id),occupied,shape)
		if pos.x<0: return false
		for cell in Grid.cells(shape,pos.z): occupied[cell+Vector2i(pos.x,pos.y)]=true
	return true

# 报价和实际投料共用同一个筛子。半瓶、过期、给街坊留的货不能在柜前算够数。
static func _usable(s,it:Dictionary,material:String,keep:Dictionary,excluded:Dictionary={})->bool:
	if not _full(s,it): return false
	if keep.has(it.id) or _protected(s,it):
		excluded[material]=keep.get(it.id,"有些料留着要用")
		return false
	return it.get("liquid","")!="water" or it.capacity==500

func _quote(s,id:String,line:String,bin_id:String,target:int,refuel:bool,show_inputs:=false)->Dictionary:
	var f=s.facilities
	var u:Dictionary=f.units[id]
	var spec:=C.machine_recipe(u,line)
	var kind:String=spec.out.keys()[0]
	var amount:int=spec.out[kind]
	var items:Array=s.inv.list_at(bin_id)
	var stock:=0
	for it in items:
		if it.kind==kind and _full(s,it): stock+=1
	var q:={"stock":stock,"amount":amount,"target":target,"voucher":false,"lots":1,"ids":[],"status":"","ready":false,"coupon":"","usable":{}}
	if u.batch:
		if u.batch.line==line: q.lots=u.batch.lots
		if not u.batch.left:
			q.status="成品坏了，先清空托盘" if f.tray(s,id).spoiled else "成品留在托盘里，柜内要腾地方"
		else:
			q.status=f.state(id,s)+" · 还要 %d 晚"%u.batch.left
		return q
	var gap:={}
	var keep:={}
	if show_inputs:
		# 缺电时也能看见柜里的实料。只读计数，不预扣，也不借用另一只柜。
		keep=_reserve(s,bin_id,spec.need,gap)
		for key in spec.need: q.usable[key]=0
		var coupons:=0
		for item in items:
			if item.kind=="energy" and not keep.has(item.id) and not _protected(s,item): coupons+=1
			var material:String=f.ingredient(item.kind,spec.need)
			if spec.need.has(material) and _usable(s,item,material,keep):
				q.usable[material]+=1
		# 配方要用掉的券不能再拿来供电。
		q.voucher=coupons>int(spec.need.get("energy",0))
	if target<=0: return q
	var pending:=0
	for key in links:
		if links[key].bin==bin_id and f.units[key].batch: pending+=f.output(key).out.get(kind,0)
	if stock+pending+amount>q.target:
		q.status="另有 %d 件在做"%pending if pending else ("已备足" if stock>=q.target else "再用掉 %d 件就补一批"%(stock+amount-q.target))
		return q
	if f._pause_reason(u,s.weather_name())!="":
		q.status="酸雨暂停"
		return q
	if s.power.energy<1 and not refuel:
		q.status="缺 1 点储能"
		return q
	if not show_inputs: keep=_reserve(s,bin_id,spec.need,gap)
	# 先用快过期的货，再用低品级材料，保留好货给柜台。
	items.sort_custom(func(a,b):
		var life_a:float=s.inv.fresh_factor(a)
		var life_b:float=s.inv.fresh_factor(b)
		if life_a!=life_b: return life_a<life_b
		if (a.kind=="distilled")!=(b.kind=="distilled"): return b.kind=="distilled"
		return a.q<b.q if a.q!=b.q else a.id<b.id)
	# 先扣除同柜在制品，再试一次能放下几批。缺料或腾不开柜格时缩小到可开的整批。
	var capacity:=mini(C.lot_capacity(u,line),floori(float(q.target-stock-pending)/amount))
	for lots in range(capacity,0,-1):
		q.lots=lots
		q.ids.clear()
		q.coupon=""
		var order:=C.machine_recipe(u,line,lots)
		_pack_order(s,q,bin_id,items,keep,gap,order.need,kind)
		if q.ready:
			q.status="明早开工" if links.has(id) else "现在做 %d 件"%(lots*amount)
			break
	return q

func _pack_order(s,q:Dictionary,bin_id:String,items:Array,keep:Dictionary,gap:Dictionary,need:Dictionary,kind:String)->void:
	var f=s.facilities
	var left:=need.duplicate()
	var excluded:={}
	for it in items:
		var material:String=f.ingredient(it.kind,need)
		if left.get(material,0)<=0 or not _usable(s,it,material,keep,excluded): continue
		q.ids.append(it.id)
		left[material]-=1
		if not left[material]: left.erase(material)
	if left:
		var missing:String=left.keys()[0]
		var prefix:String=excluded[missing]+"，另备" if excluded.has(missing) else "柜里缺"
		q.status=prefix+C.material_name(s.inv,missing)+" ×%d"%left[missing]
		if missing=="water" and gap.has(missing):
			q.status="预留饮水还差 %d mL，另备 %d 瓶投料"%[gap.water,left.water]
		elif missing=="meal" and gap.has(missing):
			q.status="算上自留的一份，还缺口粮 ×%d"%(left.meal+gap.meal)
		return
	var spent:Array=q.ids.duplicate()
	if s.power.energy<1:
		for item in items:
			if item.kind=="energy" and item.id not in spent and not keep.has(item.id) and not _protected(s,item):
				q.coupon=item.id
				spent.append(item.id)
				break
		if q.coupon=="":
			q.status="缺电，柜里再放 1 张能源券"
			return
	if not _fits(s,bin_id,spent,kind,q.amount*q.lots):
		q.status="柜里放不下整批成品"
		return
	q.basis=f.input_basis(s.inv,q.ids)
	if q.basis<0 or q.basis>f.MAX_BASIS:
		q.status="这批料算不出成本，换一批再试"
		return
	q.ready=true

func _try_start(s,id:String)->void:
	var rule:Dictionary=links[id]
	var u:Dictionary=s.facilities.units[id]
	if u.batch: return
	var q:=_quote(s,id,rule.line,rule.bin,rule.target,rule.refuel)
	if not q.ready: return
	# 水线只收同种整瓶，原瓶逐只跟随这批，不分装、不改编号。
	var batch:={"line":rule.line,"lots":q.lots,"left":C.machine_recipe(u,rule.line,q.lots).days,"began":s.day.day,
		"last":s.day.day,"paused":false,"basis":q.basis,"auto":true}
	if rule.line in C.WATER_LINES:
		batch.vessels=q.ids.filter(func(uid):return s.inv.items[uid].kind!="energy")
	if batch.left==0: batch.finished=s.day.day
	if q.coupon!="":
		s.inv.remove(q.coupon)
		s.power.energy+=5
		s.day.record("%s · 自动兑 1 张能源券，储能 +5"%u.name)
	for uid in q.ids: s.inv.remove(uid)
	s.power.energy-=1
	u.batch=batch
	s.day.record("%s · 自动做 %d 批，储能 −1"%[u.name,q.lots])

func morning(s)->void:
	if date>=s.day.day or not links: return
	date=s.day.day
	received.clear()
	var f=s.facilities
	# 所有机器统一先交货，再按安装顺序取料。已结算的成品不会在同一夜继续加工。
	var machines:=_machine_order(links.keys())
	for id in machines:
		var u:Dictionary=f.units[id]
		if not u.batch or u.batch.left: continue
		var tray:Dictionary=f.tray(s,id)
		if tray.spoiled: continue
		var dest:String=links[id].bin
		var spec:Dictionary=f.output(id)
		var err:String=f._grant(s,spec.out,spec.quality,u.name,u.batch,C.list_text(s.inv,spec.need),dest)
		if err!="":
			s.day.record("%s · %s放不下，整批留在托盘"%[u.name,s.inv.bin_name(dest)])
			continue
		u.batch={}
		for k in spec.out: received[k]=int(received.get(k,0))+int(spec.out[k])
		s.day.record("%s · %s送入%s"%[u.name,C.list_text(s.inv,spec.out),s.inv.bin_name(dest)])
	for id in machines: _try_start(s,id)

# 早班车取走一整箱后，仅按已经授权的后厨面包补货单再看一次缺口。
func after_cart(s)->void:
	for id in _machine_order(links.keys()):
		if links[id].bin=="kitchen" and links[id].line=="bread": _try_start(s,id)

func dump()->Dictionary:
	return {"learned":learned.duplicate(true),"links":links.duplicate(true),"date":date,"received":received.duplicate(),"bakery":bakery.dump()}

func restore(data:Dictionary,units:Dictionary,today:int)->bool:
	if data.size()!=5 or not data.get("learned") is Dictionary or not data.get("links") is Dictionary or not data.get("received") is Dictionary: return false
	if not _integer(data.get("date"),0,today): return false
	var bins:=_bins(units)
	for id in data.learned:
		var lines=data.learned[id]
		if not units.has(id) or not lines is Array or lines.is_empty(): return false
		for line in lines:
			if not line is String or lines.count(line)!=1 or not eligible(units[id],line): return false
	for id in units:
		var u:Dictionary=units[id]
		if u.batch.has("auto") and not is_same(u.batch.auto,true): return false
		if not data.links.has(id) and u.batch.has("auto"): return false
	var rules:Dictionary=data.links.duplicate(true)
	var items:Dictionary=preload("res://core/content.gd").table("items") if rules else {}
	for id in rules:
		var rule=rules[id]
		if not data.learned.has(id) or not rule is Dictionary or rule.size()!=4 or not rule.get("refuel") is bool: return false
		if rule.get("line") not in data.learned[id] or rule.get("bin") not in bins: return false
		var u:Dictionary=units[id]
		var out:Dictionary=C.machine_recipe(u,rule.line).out
		var kind:String=out.keys()[0]
		var size:=C.KITCHEN_SIZE if rule.bin=="kitchen" else C.cabinet_size(units[rule.bin].plan,units[rule.bin].tier)
		if not _integer(rule.get("target"),out[kind],_maximum(size,items[kind].shape)): return false
		if u.level<0 or (u.batch and (not u.batch.has("auto") or u.batch.line!=rule.line or u.batch.lots*out[kind]>rule.target)): return false
		rule.target=int(rule.target)
	var counts:Dictionary=data.received.duplicate()
	if counts and data.date==0: return false
	for kind in counts:
		if not _integer(counts[kind],1,10000) or not C.LINES.values().any(func(row):return row[1].has(kind)): return false
		counts[kind]=int(counts[kind])
	if not bakery.restore(data.get("bakery"),units,data.learned,today): return false
	learned=data.learned.duplicate(true)
	links=rules
	date=int(data.date)
	received=counts
	return true

static func _integer(v,low:int,high:int)->bool:
	return (v is int or v is float) and is_finite(v) and v>=low and v<=high and int(v)==v
