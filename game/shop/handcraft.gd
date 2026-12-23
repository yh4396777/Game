extends RefCounted
## 工位旁的小件台。按实物编号复核，试排能放进背包后才一次提交。
const Inventory=preload("res://pack/inventory.gd")
const Orders=preload("res://shop/order_lines.gd")
const RECIPES:={
	"patch":["cloth"],
	"gloves":["patch","cord"],
	"kit":["screw","wire","cloth"],
	"packaging":["cloth","cord"],
	"flashlight":["tin","lens","wire","cell"]
}
const USE:={
	"patch":"加一根棉绳，能接着缝手套。也能留着包保温壶。",
	"gloves":"放进背包就能戴，也能留给来买手套的客人。",
	"kit":"旧机的坏件拆到托盘上，用一包就能补焊一件。",
	"packaging":"垫好衬布，扎紧棉绳。食品包装台做套餐时用得上。",
	"flashlight":"装在背包里，走夜路时打开，能照到更远的地方。"
}

static func known(s)->bool:
	if not s.flow.modern or s.flow.stage!="trading": return false
	if s.bench.handmade or s.flow.flags.get("hand_hint",false): return true
	if s.flow.acknowledged<2: return false
	for item in s.inv.items.values():
		if item.kind in ["cloth","cord","patch","wire","screw","tin","lens","cell"] and item.home=="" and s.inv.is_owned_location(item.loc): return true
	return false

static func hint(s)->String:
	if not known(s) or s.bench.handmade: return ""
	for item in s.inv.list_at("bag"):
		if s.flow.counter_book.arrivals and not s.flow.counter_book.arrivals.has(item.id): continue
		if not _free(s,item) or _promised(s,item): continue
		var reason:String={
			"cloth":"布料能裁成布贴。","cord":"棉绳配布料，能扎成包装。","patch":"布贴加棉绳能缝手套。",
			"wire":"铜线能做修理包。","screw":"螺丝能做修理包。","tin":"铁皮盒能做手电。",
			"lens":"玻璃片能做手电。","cell":"干电池能做手电。"
		}.get(item.kind,"")
		if reason!="": return reason+"手机「店铺」的经营管理里，手作台能做小件。"
	return ""

static func _free(s,item:Dictionary)->bool:
	if not Orders.owned(s.inv,item) or item.id==s.inv.held or s.trade.held_for(item.id)!="": return false
	if item.get("order","")!="" or item.get("order_tags",[]) or item.get("marked",false) or item.get("personal",false) or item.get("lock",false): return false
	if item.has("inlay") or item.has("battery") or s.inv.fresh_factor(item)<=0: return false
	return true

static func _promised(s,item:Dictionary)->bool:
	# 即使没盖订单戳，也不把履约仅剩的材料裁掉。
	return not preload("res://shop/transfer_advice.gd").gaps(s,[item.id]).is_empty()

static func quote(s,kind:String,fine:=false)->Dictionary:
	var plan:={"kind":kind,"ids":[],"missing":[],"held":[],"quality":0,"cost":0,"ticket":"","error":""}
	if not known(s) or not RECIPES.has(kind):
		plan.error="还没备好做小件的材料。"
		return plan
	var sum:=0
	var stamps:=[]
	var all_items:Array=s.inv.owned()
	for part in RECIPES[kind]:
		var chosen:={}
		var present:=false
		for item in all_items:
			if item.kind!=part: continue
			present=true
			if not _free(s,item) or _promised(s,item): continue
			if chosen.is_empty() or (item.q>chosen.q if fine else item.q<chosen.q): chosen=item
		if chosen.is_empty():
			plan.missing.append(part)
			if present: plan.held.append(part)
			continue
		plan.ids.append(chosen.id)
		sum+=chosen.q
		plan.cost+=int(chosen.get("cost",0))
		stamps.append([chosen.id,chosen.loc,chosen.q,int(chosen.get("cost",0))])
	if plan.missing: return plan
	plan.quality=roundi(float(sum)/plan.ids.size())
	plan.ticket=str(hash([s.day.day,kind,stamps]))
	if not s.bench.available(s): plan.error=s.bench._closed_reason(s)
	elif s.flow.report: plan.error="先看完今天的账。"
	elif plan.cost>2147483647: plan.error="材料成本太高，换一份。"
	return plan

static func make(s,kind:String,fine:bool,ticket:String,received:Array)->String:
	var plan:=quote(s,kind,fine)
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
	s.bench.handmade=true
	s.bench._note(s,"手作台 · "+trial.items[id].material+"做成"+trial.info(kind).name+"，放进背包。")
	received.append(id)
	return ""
