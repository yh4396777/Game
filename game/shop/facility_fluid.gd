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
			result.error="背包内容已变化，请重新选择"
			return result
		seen[uid]=true
		if item.kind=="energy" and recipe.need.has("energy"):
			result.energy.append(uid)
			continue
		if not accepts(line,item):
			result.error="材料与配方不符"
			return result
		if item.kind in EMPTY:
			empty.append(uid)
			continue
		var amount=amounts.get(uid,item.ml)
		if not amount is int or amount<=0 or amount>item.ml:
			result.error="请核对瓶中剩余量"
			return result
		result.take[uid]=amount
		result.total+=amount
		if amount==item.ml and item.capacity==500: spent.append(uid)
	for uid in amounts:
		if not result.take.has(uid):
			result.error="来源已变化，请重新选择"
			return result
	result.vessels=empty+spent.slice(0,maxi(0,count-empty.size()))
	if result.total<count*500: result.error="还缺 %d mL 原水"%(count*500-result.total)
	elif result.total>count*500: result.error="超出 %d mL，请调整用量"%(result.total-count*500)
	elif result.vessels.size()<count: result.error="还缺 %d 只 500 mL 配套空瓶"%(count-result.vessels.size())
	elif empty.size()>count: result.error="配套空瓶过多"
	elif result.energy.size()!=recipe.need.get("energy",0): result.error="需要能源券 ×1"
	return result

static func consume(inv,receipt:Dictionary) -> void:
	for uid in receipt.take:
		if uid in receipt.vessels: continue
		var item:Dictionary=inv.items[uid]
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
