extends RefCounted
## 工位旁的小件台。按实物编号复核，试排能放进背包后才一次提交。
const Inventory=preload("res://pack/inventory.gd")
const Orders=preload("res://shop/order_lines.gd")
const Gear=preload("res://pack/field_gear.gd")
const FILTER_SECONDS:=60
const MENDING:={"gloves":"patch","raincoat":"patch","fire_axe":"kit","slug_pistol":"kit"}
const RECIPES:={
	"patch":["cloth"],
	"spare_filter":["filter","cloth"],
	"gloves":["patch","cord"],
	"kit":["screw","wire","cloth"],
	"packaging":["cloth","cord"],
	"flashlight":["tin","lens","wire","cell"],
	"lockpick":["spring","wire"]
}
const USE:={
	"patch":"缝制手套，修补手套和雨衣",
	"spare_filter":"出门用掉一只，今晚的滤罐更耐用",
	"gloves":"戴着爬水管，能多背 3 kg",
	"kit":"补焊零件，修斧头和气枪",
	"packaging":"打包食品套餐",
	"flashlight":"照得远，也容易被巡逻的人发现",
	"lockpick":"带在包里，能反复撬锁"
}

# 记下实际带回的那件材料。日志、入口和工位共用同一份成品索引。
const DISCOVERY:={
	"cloth":"patch","filter":"spare_filter","cord":"packaging","patch":"gloves",
	"wire":"kit","screw":"kit","tin":"flashlight","lens":"flashlight","cell":"flashlight"
}

static func discovered(s)->String:
	return DISCOVERY.get(s.flow.flags.get("hand_hint",""),"")

static func known(s)->bool:
	if not s.flow.modern or s.flow.stage!="trading": return false
	if s.bench.handmade or s.flow.flags.has("hand_hint") or s.skills.knows("pick"): return true
	if s.flow.acknowledged<2: return false
	for item in s.inv.items.values():
		if item.kind in DISCOVERY and item.home=="" and s.inv.is_owned_location(item.loc): return true
	return false

static func shown(s,kind:String)->bool:
	if not RECIPES.has(kind) or not known(s): return false
	if kind=="lockpick": return s.skills.knows("pick")
	if s.bench.handmade or kind=="patch" or kind==discovered(s): return true
	# 首件完成后允许主动查阅样册。默认只摊开选中材料的相关做法。
	for part in RECIPES[kind]:
		if part=="cloth": continue
		if part=="wire" and kind=="flashlight": continue
		if s.inv.count_kind(part)>0: return true
	return false

static func first_material(s)->String:
	if not known(s) or s.bench.handmade: return ""
	for item in s.inv.list_at("bag"):
		if s.flow.counter_book.arrivals and not s.flow.counter_book.arrivals.has(item.id): continue
		if item.kind in DISCOVERY and _free(s,item) and not _promised(s,item): return item.kind
	return ""

static func hint(s,source:="")->String:
	if source=="": source=first_material(s)
	if source not in DISCOVERY: return ""
	var time:="明早" if s.day.hour>=22 else ""
	if source=="cord" and preload("res://shop/landed_goods.gd").hawser(s)!="":
		return time+"分料 · 系缆绳配布贴，能缝成系缆手套。"
	var action:String={"cloth":"能裁成","cord":"配布料能扎成","patch":"配棉绳能缝成","filter":"配布料能做"}.get(source,"能做")
	return time+"手作台 · "+s.inv.info(source).name+action+s.inv.info(DISCOVERY[source]).name+"。"

static func _free(s,item:Dictionary)->bool:
	if not Orders.owned(s.inv,item) or item.id==s.inv.held or s.trade.held_for(item.id)!="": return false
	if item.get("order","")!="" or item.get("order_tags",[]) or item.get("marked",false) or item.get("personal",false) or item.get("lock",false): return false
	if item.has("inlay") or item.has("battery") or s.inv.fresh_factor(item)<=0: return false
	return true

static func _promised(s,item:Dictionary)->bool:
	# 即使没盖订单戳，也不把履约仅剩的材料裁掉。
	return not preload("res://shop/transfer_advice.gd").gaps(s,[item.id]).is_empty()

static func spare(s,kind:String)->Dictionary:
	# 留高品质货给柜台。同品质按实物编号决定，存读后仍指向原件。
	var selected:={}
	for it in s.inv.list_at("bag"):
		if it.kind!=kind or not _free(s,it) or _promised(s,it): continue
		if selected.is_empty() or it.q<selected.q or (it.q==selected.q and it.id<selected.id):
			selected=it
	return selected

static func repair_offer(s,piece:Dictionary)->Dictionary:
	if not MENDING.has(piece.get("kind")) or not s.flow.modern or s.flow.stage!="trading": return {}
	if s.ending or s.flow.report or Gear.fee(s,piece)<=0: return {}
	var part:=spare(s,MENDING[piece.kind])
	if not part: return {}
	return {"piece":piece.duplicate(true),"part":part.duplicate(true)}

static func mend(s,offer:Dictionary)->String:
	var piece:Dictionary=s.inv.items.get(offer.get("piece",{}).get("id",""),{})
	if not offer or repair_offer(s,piece)!=offer: return "东西换过了，重新挑一次吧。"
	s.inv.remove(offer.part.id)
	piece.erase("uses_left")
	s.day.record("用%s修好了%s。"%[s.inv.info(offer.part.kind).name,s.inv.info(piece.kind).name])
	s.changed()
	return ""

# 手边同一种料可以逐件翻看。只允许选一个确实能消耗的原件，选中的货后来被
# 留用或移走时不能悄悄换下一件。绞盘原绳和蓝印油布保留专用分料做法。
static func options(s,part:String)->Array:
	const Goods=preload("res://shop/landed_goods.gd")
	var choices:=[]
	for item in s.inv.owned():
		if item.kind!=part or Goods.special_cord(item) or Goods.special_oilskin(item): continue
		if _free(s,item) and not _promised(s,item): choices.append(item)
	choices.sort_custom(func(a,b):return a.q<b.q if a.q!=b.q else a.id<b.id)
	return choices

static func quote(s,kind:String,fine:=false,picks:Dictionary={})->Dictionary:
	var plan:={"kind":kind,"ids":[],"missing":[],"held":[],"quality":0,"cost":0,"ticket":"","error":""}
	if not shown(s,kind):
		plan.error="还没备好做小件的材料。"
		return plan
	var sum:=0
	var stamps:=[]
	for part in RECIPES[kind]:
		var pieces:=options(s,part)
		if picks.has(part):
			pieces=pieces.filter(func(item):return item.id==picks[part])
		if not pieces:
			plan.missing.append(part)
			if s.inv.owned().any(func(item):return item.kind==part): plan.held.append(part)
			continue
		var chosen:Dictionary=pieces.back() if fine else pieces.front()
		plan.ids.append(chosen.id)
		sum+=chosen.q
		plan.cost+=int(chosen.get("cost",0))
		stamps.append([chosen.id,chosen.loc,chosen.kind,chosen.q,int(chosen.get("cost",0)),chosen.origin])
	if plan.missing: return plan
	plan.quality=roundi(float(sum)/plan.ids.size())
	plan.ticket=str(hash([s.day.day,kind,stamps]))
	if not s.bench.available(s): plan.error=s.bench._closed_reason(s)
	elif s.flow.report: plan.error="先看完今天的账。"
	elif plan.cost>2147483647: plan.error="材料成本太高，换一份。"
	return plan

static func make(s,kind:String,fine:bool,ticket:String,received:Array,picks:Dictionary={})->String:
	var plan:=quote(s,kind,fine,picks)
	if plan.error!="": return plan.error
	if ticket=="" or plan.ticket!=ticket: return "选好的料换过了，再挑一次吧。"
	var trial:=Inventory.new()
	if not trial.restore(s.inv.dump()): return "先理一理背包。"
	var names:=PackedStringArray()
	for id in plan.ids:
		names.append(trial.info(trial.items[id].kind).name)
		trial.remove(id)
	var reason:=trial.room_for(kind,"bag")
	if reason!="": return reason+"，材料还在原处。"
	var id:=trial.add(kind,"bag",plan.quality,"手作台")
	if id=="": return "放不下成品，材料还在原处。"
	trial.items[id].material="、".join(names)
	trial.items[id].cost=plan.cost
	if not s.inv.restore(trial.dump()): return "没能装进背包，材料还在原处。"
	s.flow.counter_book.made(s,plan.ids,id)
	s.bench.handmade=true
	s.bench._note(s,"手作台 · "+trial.items[id].material+"做成"+trial.info(kind).name+"，放进背包。")
	received.append(id)
	return ""
