extends RefCounted
## One UID follows the physical vessel. A transaction receives a deep copy of the
## selected item and rechecks it before changing the live object in the pack.
const FOOD := {
	"cracker":[15,0], "apple":[20,100], "grape":[20,100], "bread":[35,0],
	"peach":[36,120], "beef":[60,50], "meal":[100,0], "soup":[45,300], "dinner":[100,200], "paste":[50,0]
}
# Integer ticks divide evenly for every ambient, cold and upgraded cold lifetime.
const LIFE := 1680
const NIGHTS := {
	"meat":[2,6], "fish":[1,4], "vegetable":[3,8], "apple":[4,10], "grape":[4,10],
	"bread":[4,7], "soup":[2,5], "dinner":[2,5], "juice":[2,5], "milk":[2,4], "paste":[15,30]
}
const WATER := {"water":70., "water_small":70., "water_large":70., "raw":40., "rainwater":45., "distilled":96.}
# Capacity, tare and the empty vessel occupying exactly the same cells.
const BOTTLES := {
	"water":[500,40,"empty_bottle"], "water_small":[330,30,"empty_bottle"],
	"water_large":[1500,50,"empty_tall"], "raw":[500,100,"empty_jug"],
	"distilled":[500,40,"empty_bottle"], "rainwater":[500,40,"empty_bottle"],
	"juice":[400,30,"empty_bottle"], "milk":[400,30,"empty_bottle"],
	"soda":[330,15,"empty_can"], "nutrition":[500,40,"empty_bottle"],
	"beer":[500,200,"bottle"], "spirits":[500,300,"bottle"], "wine":[750,150,"bottle"],
	"bottle":[1000,280,"bottle"], "flask":[1000,495,"flask"],
	"empty_bottle":[500,40,"empty_bottle"], "empty_tall":[1500,50,"empty_tall"],
	"empty_jug":[500,100,"empty_jug"], "empty_can":[330,15,"empty_can"]
}
const DRINKS := {
	"water":[0,500], "soda":[10,330], "juice":[20,400], "milk":[30,400], "nutrition":[40,500],
	"beer":[0,500], "spirits":[0,500], "wine":[0,750]
}
const TESTERS := {"tester_basic":1,"tester":2,"tester_pro":3}
const PRECISION := ["未检测","能否饮用","水质等级","水质等级与读数"]
const GRADES := ["污染水","原水","饮用水","优质水","极纯水"]
const BOUNDS := [0,20,60,75,90]

static func build_catalog(catalog:Dictionary) -> void:
	# Refilled drinks keep the bottle's original mask, not the default product mask.
	for drink in DRINKS:
		for empty in ["empty_bottle","empty_tall","empty_jug","bottle","flask"]:
			var entry:Dictionary=catalog[drink].duplicate(true)
			entry.shape=catalog[empty].shape
			entry.sources=[]
			catalog[drink+"@"+empty]=entry

static func fresh(item:Dictionary) -> void:
	var kind:String=item.kind
	if BOTTLES.has(kind):
		var model:Array=BOTTLES[kind]
		item.capacity=model[0]
		item.tare=model[1]
		item.vessel=model[2]
		item.liquid="water" if WATER.has(kind) else (kind if DRINKS.has(kind) else "")
		item.ml=item.capacity if item.liquid!="" else 0
		if item.liquid=="water":
			item.quality=WATER[kind]
			item.proof=0
	if NIGHTS.has(kind): item.age=0
	if kind=="test_cell": item.charge=10
	if BOTTLES.has(kind) or NIGHTS.has(kind) or TESTERS.has(kind) or kind=="test_cell":
		item.revision=0

static func _integer(value, high:int) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=0 and value<=high and int(value)==value

static func validate(item:Dictionary, all:Dictionary, serial:int, installed:Dictionary) -> bool:
	for key in ["revision","ml","capacity","tare","proof","age","aged_day","charge","vessel_price"]:
		if item.has(key):
			if not _integer(item[key],2147483647): return false
			item[key]=int(item[key])
	var kind:String=item.kind
	if (TESTERS.has(kind) or kind=="test_cell" or NIGHTS.has(kind.get_slice("@",0))) and not item.has("revision"): return false
	if not item.get("refilled",false) is bool or item.get("refilled",false)!=("@" in kind): return false
	if BOTTLES.has(kind) or "@" in kind:
		if not item.has_all(["ml","capacity","tare","vessel","liquid","revision"]): return false
		var target:String=kind.get_slice("@",1) if "@" in kind else str(BOTTLES[kind][2])
		if item.vessel!=target or item.capacity<=0 or item.ml>item.capacity: return false
		var vessel_ok:=false
		for model in BOTTLES.values():
			if model==[item.capacity,item.tare,item.vessel]:
				vessel_ok=true
				break
		if not vessel_ok: return false
		if BOTTLES.has(kind) and kind!=item.vessel and BOTTLES[kind]!=[item.capacity,item.tare,item.vessel]: return false
		var expected:String=kind.get_slice("@",0)
		if WATER.has(expected): expected="water"
		if not DRINKS.has(expected): expected=""
		if item.liquid!=expected or (item.ml==0)!=(expected==""): return false
		if expected=="water":
			if not (item.get("quality") is float or item.get("quality") is int): return false
			if not is_finite(item.quality) or item.quality<0 or item.quality>100 or not _integer(item.get("proof"),3): return false
			item.quality=float(item.quality)
	elif item.has("liquid") or item.has("ml") or item.has("capacity") or item.has("vessel") or item.has("tare"): return false
	if item.get("liquid","")!="water" and (item.has("quality") or item.has("proof")): return false
	if item.has("age")!=NIGHTS.has(kind.get_slice("@",0)): return false
	if NIGHTS.has(kind.get_slice("@",0)) and not _integer(item.get("age"),LIFE): return false
	if item.has("charge")!=(kind=="test_cell"): return false
	if kind=="test_cell" and not _integer(item.get("charge"),10): return false
	if item.has("battery"):
		if not TESTERS.has(kind) or not item.battery is Dictionary: return false
		var b:Dictionary=item.battery
		if b.has("loc") or b.has("home") or b.has("battery") or not _integer(b.get("revision"),2147483647): return false
		if b.has("cost") and not _integer(b.cost,2147483647): return false
		if not b.has_all(["id","kind","q","origin","charge"]) or b.kind!="test_cell" or not b.id is String: return false
		var n:=str(b.id).trim_prefix("P").to_int()
		if n<1 or n>serial or b.id!="P%05d"%n or all.has(b.id) or installed.has(b.id): return false
		if not _integer(b.charge,10) or not _integer(b.q,100) or b.q==0 or not b.origin is String: return false
		b.charge=int(b.charge)
		b.q=int(b.q)
		installed[b.id]=true
	return true

static func _tier(quality:float) -> int:
	for i in range(4,0,-1):
		if quality>=BOUNDS[i]: return i
	return 0

static func grade(quality:float) -> String:
	return GRADES[_tier(quality)]

static func proof_floor(item:Dictionary) -> float:
	if item.get("liquid","")!="water" or item.ml==0: return -1.
	match int(item.proof):
		1: return 60. if item.quality>=60 else 0.
		2: return BOUNDS[_tier(item.quality)]
		3: return floorf(item.quality*10.)/10.
	return -1.

static func proof(item:Dictionary) -> String:
	match int(item.get("proof",0)):
		1: return "达到饮用级" if item.quality>=60 else "未达饮用级"
		2: return grade(item.quality)
		3: return "%s %.1f"%[grade(item.quality),proof_floor(item)]
	return "未检测"

static func warning(item:Dictionary) -> String:
	if item.get("liquid","")!="water": return ""
	if item.proof==0: return "这水没测过，喝下去可能会生病。"
	if item.quality>=60: return ""
	if item.proof>1 and item.quality<20: return "这玩意儿喝下去，今晚有得受。"
	return "这水没达到饮用级，还是喝吗？"

static func freshness(item:Dictionary) -> String:
	if not item.has("age"): return "长期保存" if FOOD.has(item.kind) or item.get("ml",0)>0 else ""
	var age:int=item.age
	if age>=LIFE: return "已变质"
	if age>=LIFE*3/4: return "临期"
	if age>=LIFE/4: return "正常"
	return "新鲜"

static func factor(item:Dictionary) -> float:
	var age:int=item.get("age",0)
	if age>=LIFE: return 0.
	if age>=LIFE*3/4: return .6
	if age>=LIFE/4: return .9
	return 1.

static func base_value(item:Dictionary, price:float) -> float:
	var drink:String=item.get("liquid","")
	if drink=="water":
		var known:=proof_floor(item)
		# Price is per 500 mL. Unmeasured qualities are indistinguishable.
		var rate:float=10. if known<0 else [5.,10.,40.,80.,120.][_tier(known)]
		return rate*item.ml/500.
	if drink!="": return price*factor(item)*item.ml/DRINKS[drink][1]
	return price*factor(item)

static func overnight(inv,day:int,cold:Dictionary={}) -> void:
	for item in inv.items.values():
		if not item.has("age") or item.get("aged_day",-1)>=day: continue
		var life:Array=NIGHTS[item.kind.get_slice("@",0)]
		var level:int=cold.get(item.loc,0) if item.loc!="bag" else 0
		var nights:int=life[0] if level==0 else life[1]*(2 if level>=2 else 1)
		item.age=mini(LIFE,item.age+int(LIFE/float(nights)))
		item.aged_day=day
		_touch(item)

static func _touch(item:Dictionary) -> void:
	item.revision=int(item.get("revision",0))+1

static func _current(inv,sample:Dictionary) -> bool:
	if not sample.has("id") or inv.items.get(sample.id,{})!=sample or not inv.is_owned_location(sample.loc): return false
	return inv.field.departed==0 or sample.loc=="bag"

static func _reset_goods(item:Dictionary) -> void:
	for key in ["order","order_tags","marked","personal","cost","material","quality","proof","age","aged_day"]:
		item.erase(key)

static func _empty(inv,item:Dictionary) -> void:
	_reset_goods(item)
	item.kind=item.vessel
	item.liquid=""
	item.origin="回收容器"
	item.erase("refilled")
	if item.has("vessel_price"): item.cost=item.vessel_price
	if inv.held==item.id: inv.held=""

static func eat(inv,body,sample:Dictionary) -> String:
	if not _current(inv,sample): return "这份吃的动过了，重新挑一份吧。"
	if not FOOD.has(sample.kind): return "这种原料不能直接吃。"
	if factor(sample)==0.: return "已经变质，不能食用。"
	var effect:Array=FOOD[sample.kind]
	if sample.kind in ["beef","peach"]:
		# Both cans have an identical mask and every personal store accepts both.
		var can:Dictionary=inv.items[sample.id]
		_reset_goods(can)
		can.kind="empty_beef"
		can.origin="回收容器"
		if inv.held==can.id: inv.held=""
		_touch(can)
	else: inv.remove(sample.id)
	body.consume(effect[0],effect[1],0)
	return ""

static func drink(inv,body,sample:Dictionary,amount:int=-1) -> String:
	if not _current(inv,sample): return "再看看手里这瓶还剩多少。"
	if sample.get("ml",0)<=0 or not DRINKS.has(sample.liquid): return "瓶里已经空了。"
	if factor(sample)==0.: return "饮品已经变质。"
	var item:Dictionary=inv.items[sample.id]
	var severity:=0
	if item.liquid=="water": severity=2 if item.quality<20 else (1 if item.quality<60 else 0)
	var ratio:float=[1.,.75,.5][severity]
	if amount==-1:
		if body.water>=body.WATER: return "已经不渴了。还想喝的话，挑个分量吧。"
		amount=mini(item.ml,ceili((body.WATER-body.water)/ratio))
	if amount<=0 or amount>item.ml: return "这瓶还有 %d 毫升，喝多少？"%item.ml
	var effects:Array=DRINKS[item.liquid]
	item.ml-=amount
	if item.ml==0: _empty(inv,item)
	_touch(item)
	body.consume(float(effects[0])*amount/effects[1],amount*ratio,severity)
	return ""

static func pour_error(inv,source:Dictionary,target:Dictionary) -> String:
	if not _current(inv,source) or not _current(inv,target): return "瓶子动过了，重新挑两只吧。"
	if source.id==target.id: return "再找一只瓶子接着。"
	if source.get("ml",0)<=0: return "这瓶已经倒空了。"
	if not target.has("capacity") or target.vessel=="empty_can": return "这个装不住，换个能拧紧的瓶子。"
	if target.ml>=target.capacity: return "那瓶已经满了，换一只吧。"
	if factor(source)==0. or factor(target)==0.: return "不能混入已变质的饮品。"
	if target.ml>0 and source.liquid!=target.liquid: return "两瓶装的东西不一样，找只空瓶吧。"
	return ""

# 买来的空瓶另存瓶价。倒水、再分装或只拿部分水加工时，瓶价留在原瓶。
static func material_cost(item:Dictionary) -> int:
	return int(item.get("cost",item.get("vessel_price",0)))

static func portion(item:Dictionary,ml:int) -> int:
	var cost:=maxi(0,material_cost(item)-int(item.get("vessel_price",0)))
	if ml==item.ml: return cost
	return floori(float(cost)*ml/item.ml)

static func pour(inv,source:Dictionary,target:Dictionary,amount:int) -> String:
	var error:=pour_error(inv,source,target)
	if error!="": return error
	amount=mini(amount,mini(source.ml,target.capacity-target.ml))
	if amount<=0: return "要倒几毫升？"
	if target.loc=="bag" and source.loc!="bag" and inv.weight()+amount>inv.LIMIT: return "倒进去背包会超出 %d 克。"%(inv.weight()+amount-inv.LIMIT)
	var a:Dictionary=inv.items[source.id]
	var b:Dictionary=inv.items[target.id]
	var old:int=b.ml
	var old_quality:float=b.get("quality",0.)
	var old_age:int=b.get("age",0)
	var last_aged:int=maxi(a.get("aged_day",-1),b.get("aged_day",-1))
	var tracked:bool=a.has("cost") or old>0 and b.has("cost")
	var share:=portion(a,amount)
	var total:=material_cost(b)+share
	if tracked and (total<0 or total>2147483647): return "这两瓶的进货价算不清，先分开放。"
	if old==0 and b.has("cost"): b.vessel_price=b.cost
	_reset_goods(b)
	if tracked:
		b.cost=total
		b.material="分装饮品"
		if a.has("cost") and amount<a.ml:
			a.cost-=share
			a.material="分装余量"
	b.kind=a.liquid+"@"+b.vessel
	b.origin="自行分装"
	b.refilled=true
	b.liquid=a.liquid
	b.ml+=amount
	if a.liquid=="water":
		b.quality=a.quality if old==0 or a.quality==old_quality else (old*old_quality+amount*a.quality)/b.ml
		b.proof=a.proof if old==0 else 0
	if a.has("age"):
		b.age=maxi(a.age,old_age)
		if last_aged>=0: b.aged_day=last_aged
	a.ml-=amount
	if a.ml==0: _empty(inv,a)
	_touch(a)
	_touch(b)
	return ""

static func replace_cell(inv,instrument:Dictionary,cell:Dictionary) -> String:
	if not _current(inv,instrument) or not _current(inv,cell): return "把检测器和电池放在手边再换。"
	if not TESTERS.has(instrument.kind) or cell.kind!="test_cell": return "便携检测器得装检测电池。"
	var tester:Dictionary=inv.items[instrument.id]
	var old:Dictionary=tester.get("battery",{})
	if old.is_empty() and tester.loc=="bag" and cell.loc!="bag" and inv.weight()+inv.grams_of(cell)>inv.LIMIT:
		return "装上电池，背包会超出 %d 克。"%(inv.weight()+inv.grams_of(cell)-inv.LIMIT)
	var battery:Dictionary=cell.duplicate(true)
	var address:Array=inv.field.sources.get(cell.id,[]).duplicate()
	inv.remove(cell.id)
	if not old.is_empty():
		old.merge({"x":cell.x,"y":cell.y,"loc":cell.loc,"rot":0,"home":""},true)
		inv.items[old.id]=old
	for key in ["loc","x","y","rot","mirror","home","order","order_tags","personal","marked","lock"]:
		battery.erase(key)
	tester.battery=battery
	if inv.field.departed: inv.field.socket(inv,tester,old,address)
	_touch(tester)
	return ""

static func test_portable(inv,sample:Dictionary,instrument:Dictionary) -> String:
	if not _current(inv,sample) or not _current(inv,instrument): return "重新拿好这瓶水和检测器再测。"
	if sample.get("liquid","")!="water" or not TESTERS.has(instrument.kind): return "拿便携检测器测一瓶水。"
	var level:int=TESTERS[instrument.kind]
	if sample.proof>=level: return ""
	var tester:Dictionary=inv.items[instrument.id]
	if not tester.has("battery"): return "测一瓶水用 1 格电，先装一块检测电池。"
	if tester.battery.get("charge",0)<=0: return "测一瓶水用 1 格电。电池空了，换一块吧。"
	tester.battery.charge-=1
	inv.items[sample.id].proof=level
	_touch(inv.items[sample.id])
	_touch(tester)
	return ""

static func test_batch(inv,samples:Array,power:Dictionary) -> String:
	var pending:={}
	for sample in samples:
		if not _current(inv,sample): return "有瓶水动过了，重新挑一批再测。"
		if sample.loc!="bag" or sample.get("liquid","")!="water" or sample.get("ml",0)<=0:
			return "把要验的水带到台上。"
		if sample.proof<3: pending[sample.id]=true
	if pending.size()>power.get("energy",0): return "需要 %d 点能源，现有 %d 点。"%[pending.size(),power.get("energy",0)]
	if pending.is_empty(): return ""
	power.energy-=pending.size()
	for id in pending:
		inv.items[id].proof=3
		_touch(inv.items[id])
	return ""
