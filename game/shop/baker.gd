extends RefCounted
## 面包师记下的是还欠老雷的两只面包。兑付时拿当晚出炉的，之后跟店里的面包一起计鲜度。
const Folk=preload("res://raid/road_folk.gd")
const ORIGIN:="红砖渠 · 面包师"
var known:=false
var batch:={}

func introduce(s) -> bool:
	if known or not Folk.baker_here(s): return false
	known=true
	return true

func quote(s) -> Dictionary:
	if not known or not Folk.baker_here(s): return {}
	if batch:
		if batch.day>=s.day.day: return {}
		return {"take":true,"day":s.day.day,"batch":batch.duplicate()}
	# 跟手作台一样只取包里未许人的店货，保留订单所需的最后一份和这趟还没带回的谷物。
	var grain:Dictionary=load("res://shop/handcraft.gd").spare(s,"grain")
	if not grain: return {}
	return {"take":false,"day":s.day.day,"grain":grain.duplicate(true)}

func commit(s,shown:Dictionary) -> String:
	if not shown or shown!=quote(s):
		return "面包没拿到，再问问面包师吧。" if shown.get("take") else "这份谷物没交出去。看看包里还有没有闲粮。"
	if not shown.take:
		var grain:Dictionary=shown.grain
		batch={"day":s.day.day,"id":grain.id,"q":grain.q,"cost":int(grain.get("cost",0))}
		s.inv.remove(grain.id)
		s.day.record("给红砖渠的面包师留了一份谷物。明晚起，能去渠边找他拿两只面包。")
	else:
		# 两只都能装下才交割。和夜市买的货一样，撤回也归老雷，不挤占沿街补给。
		var trial=s.inv.get_script().new()
		if not trial.restore(s.inv.dump()): return "先理一理背包。面包还在我这儿。"
		var share:=floori(batch.cost/2.)
		for price in [share,batch.cost-share]:
			var uid:String=trial.add("bread","bag",batch.q,ORIGIN)
			if uid=="": return "两只面包装不下。腾出些地方再来，我给你留着。"
			trial.items[uid].material="谷物"
			trial.items[uid].cost=price
			trial.field.protected[uid]=true
		if not s.inv.restore(trial.dump()): return "先理一理背包。面包还在我这儿。"
		batch.clear()
		s.day.record("从红砖渠的面包师手里接过两只面包，装进了背包。")
	s.changed()
	return ""

func dump() -> Dictionary:
	return {"known":known,"batch":batch.duplicate()}

func restore(data:Variant,yards:Dictionary,day:int) -> bool:
	if not data is Dictionary or not data.get("known") is bool or not data.get("batch") is Dictionary: return false
	if data.known and yards.get("sluice",0)!=Folk.Yards.SITES.sluice.work.size(): return false
	var order:Dictionary=data.batch.duplicate()
	if order:
		if not data.known or order.size()!=4 or not order.get("id") is String or order.id.is_empty(): return false
		for key in ["day","q","cost"]:
			var n=order.get(key)
			if not (n is int or n is float) or not is_finite(n) or n<0 or n>2147483647 or int(n)!=n: return false
			order[key]=int(n)
		if order.day<2 or order.day>day or order.q<1 or order.q>100: return false
	known=data.known
	batch=order
	return true

func valid(s) -> bool:
	if known and (not s.flow.modern or s.flow.stage!="trading"): return false
	if not batch: return true
	if batch.day>s.day.day or (batch.day==s.day.day and s.day.raid=="fresh"): return false
	return s.inv.issued(batch.id) and not s.inv.items.has(batch.id)
