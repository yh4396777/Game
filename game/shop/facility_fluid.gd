extends RefCounted
## A bottle is either kept at its source, emptied and reused, or supplied empty.
## Build one receipt from the live objects. The draft never owns a second bottle.
const C=preload("res://shop/facility_catalog.gd")
const Goods=preload("res://pack/consumables.gd")
const EMPTY:=["empty_bottle","empty_jug"]

static func accepts(line:String,item:Dictionary) -> bool:
	if line not in C.WATER_LINES or item.get("loc")!="bag" or item.get("home","")!="": return false
	if item.kind in EMPTY: return item.get("capacity")==500 and item.get("ml",-1)==0
	return item.get("liquid")=="water" and (item.kind==("rainwater" if line=="strain" else "raw") or item.get("refilled",false))

static func quote(inv,line:String,tier:int,ids:Array,amounts:Dictionary={}) -> Dictionary:
	var recipe:=C.recipe(line,tier)
	var count:int=recipe.out.values()[0]
	var result:={"error":"","total":0,"required":count*500,"take":{},"vessels":[],"energy":[]}
	var empty:=[]
	var spent:=[]
	var seen:={}
	for uid in ids:
		var item:Dictionary=inv.items.get(uid,{})
		if seen.has(uid) or item.get("id")!=uid or item.get("loc")!="bag" or item.get("home","")!="":
			result.error="包里这几样动过了，再选一次。"
			return result
		seen[uid]=true
		if item.kind=="energy" and recipe.need.has("energy"):
			result.energy.append(uid)
			continue
		if not accepts(line,item):
			result.error="这批用雨水。" if line=="strain" else "这批用原水。"
			return result
		if item.kind in EMPTY:
			empty.append(uid)
			continue
		var amount=amounts.get(uid,item.ml)
		if not amount is int or amount<=0 or amount>item.ml:
			result.error="瓶里只剩 %d mL，调小用量吧。"%item.ml
			return result
		result.take[uid]=amount
		result.total+=amount
		if amount==item.ml and item.capacity==500: spent.append(uid)
	for uid in amounts:
		if not result.take.has(uid):
			result.error="原先选的水瓶不在了，再挑一瓶。"
			return result
	result.vessels=empty+spent.slice(0,maxi(0,count-empty.size()))
	if result.total<count*500: result.error="还缺 %d mL %s"%[count*500-result.total,"雨水" if line=="strain" else "原水"]
	elif result.total>count*500: result.error="超出 %d mL，请调整用量"%(result.total-count*500)
	elif result.vessels.size()<count: result.error="还缺 %d 只 500 mL 空瓶"%(count-result.vessels.size())
	elif empty.size()>count: result.error="多选了 %d 只空瓶。"%(empty.size()-count)
	elif result.energy.size()!=recipe.need.get("energy",0): result.error="需要能源券 ×1"
	return result

# 分装过的水按实际余量计算。自动选料仍只用整瓶，不擅自抽取半瓶。
static func shortfall(inv,line:String,tier:int) -> Dictionary:
	var need:Dictionary=C.recipe(line,tier).need
	var kind:="rainwater" if line=="strain" else "raw"
	var ml:int=need[kind]*500
	var vessels:int=need[kind]
	var coupons:int=need.get("energy",0)
	for item in inv.list_at("bag"):
		if item.get("home","")!="": continue
		if item.kind=="energy": coupons-=1
		if not accepts(line,item): continue
		ml-=item.ml
		if item.capacity==500: vessels-=1
	var missing:={}
	var bottles:=maxi(0,ceili(ml/500.))
	if bottles: missing[kind]=bottles
	if vessels>bottles: missing.empty_bottle=vessels-bottles
	if coupons>0: missing.energy=coupons
	return missing

static func basis(inv,receipt:Dictionary) -> int:
	var total:=0
	for uid in receipt.take:
		if uid not in receipt.vessels: total+=Goods.portion(inv.items[uid],receipt.take[uid])
	for uid in receipt.vessels+receipt.energy:
		total+=Goods.material_cost(inv.items[uid])
	return total

static func consume(inv,receipt:Dictionary) -> void:
	for uid in receipt.take:
		if uid in receipt.vessels: continue
		var item:Dictionary=inv.items[uid]
		if item.has("cost") and item.ml>receipt.take[uid]:
			item.cost-=Goods.portion(item,receipt.take[uid])
			item.material="分装余量"
		item.ml-=receipt.take[uid]
		if item.ml==0: Goods._empty(inv,item)
		Goods._touch(item)
	for uid in receipt.vessels+receipt.energy: inv.remove(uid)

static func catch_rain(batch:Dictionary,tier:int,weather:String) -> void:
	var per_day:int=C.recipe("catch",tier).out.rainwater*500
	var old:int=batch.get("ml",0)
	var addition:=mini(per_day*(2 if weather=="暴雨" else 1),per_day*2-old)
	if addition<=0: return
	var quality:=42. if weather=="雨天" else 35.
	batch.ml=old+addition
	batch.quality=(batch.get("quality",0.)*old+quality*addition)/batch.ml
	batch.proof=0
