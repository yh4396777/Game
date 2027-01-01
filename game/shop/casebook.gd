extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## One bounded contact sheet per unresolved case. No framebuffer or player data.
var plate:Dictionary={}
var sale:Dictionary={}
var active:=false
var finished:=false
var evidence:=0
var solved_day:=0
var past:Array=[]
const SUBJECTS:=["watch","desk_fan","lamp","bottle","umbrella","crate","receiver","cup"]
const REWARD:=120

func dump()->Dictionary:
	return {"plate":plate.duplicate(true),"sale":sale.duplicate(true),"active":active,"finished":finished,
		"evidence":evidence,"solved_day":solved_day,"past":past.duplicate()}

func restore(data:Dictionary,s)->bool:
	if not data.has_all(dump().keys()): return false
	if not data.plate is Dictionary or not data.sale is Dictionary or not data.past is Array: return false
	if not data.active is bool or not data.finished is bool or data.active and data.finished: return false
	for k in ["evidence","solved_day"]:
		if not (data[k] is float or data[k] is int) or data[k]!=int(data[k]) or data[k]<0: return false
	if data.evidence>7 or data.solved_day>s.day.day: return false
	for id in data.past:
		if not id is String or not s.inv.issued(id): return false
	var p:Dictionary=data.plate
	if not p.is_empty():
		if not p.has_all(["uid","kind","origin","date","q","light","scene","witness","bird"]): return false
		if not p.uid is String or not s.inv.issued(p.uid) or p.kind not in SUBJECTS: return false
		if not p.witness is String or not p.origin is String or not p.bird is bool: return false
		if not (p.date is int or p.date is float) or p.date<1 or p.date>s.day.day or p.date!=int(p.date): return false
		if not (p.q is int or p.q is float) or p.q<1 or p.q>100 or p.q!=int(p.q): return false
		var snapshot:=preload("res://shop/window_display.gd").new()
		if not snapshot.restore({"light":p.light,"placements":p.scene,"delivered":0,"accepted":false}): return false
		if snapshot.placements.get(p.uid,{}).get("kind")!=p.kind: return false
		for id in snapshot.placements:
			if not s.inv.issued(id): return false
	elif data.active or data.finished or not data.sale.is_empty(): return false
	if not data.sale.is_empty():
		if not data.sale.get("buyer") is String: return false
		for k in ["date","cost"]:
			var n=data.sale.get(k)
			if not (n is int or n is float) or n!=int(n) or n<0: return false
		if data.sale.date>s.day.day: return false
	plate=p.duplicate(true)
	sale=data.sale.duplicate(true)
	evidence=int(data.evidence)
	active=data.active
	finished=data.finished
	solved_day=int(data.solved_day)
	past=data.past.duplicate()
	return true

static func reflection(row:Dictionary,scene:Dictionary)->bool:
	for sign in scene.values():
		if sign.kind=="bird_neon" and sign.y<row.y and absf(sign.x-row.x)<34 and absf(sign.z-row.z)<45: return true
	return false

func expose(s)->void:
	if active or (finished and s.day.day<=solved_day): return
	var scene:Dictionary=s.display.placements
	var best:=""
	var weight:=-1
	for uid in scene:
		var prop:Dictionary=scene[uid]
		# Complex repaired devices must never be reconstructed from a thumbnail.
		if uid in past or prop.kind not in SUBJECTS or s.inv.items[uid].has("device"): continue
		var score:=100-SUBJECTS.find(prop.kind)
		if prop.kind=="watch" and reflection(prop,scene): score+=50
		if score>weight: best=uid; weight=score
	if best=="": return
	if not finished and not plate.is_empty():
		if plate.bird or weight<150 or ready(s): return
	var row:Dictionary=s.inv.items[best]
	var witness:String=s.trade.queue.front().name if not s.trade.queue.is_empty() else "第一班车的司机"
	plate={"uid":best,"date":s.day.day,"kind":row.kind,"q":int(row.q),"origin":row.origin,
		"light":s.display.light,"scene":scene.duplicate(true),"witness":witness,
		"bird":row.kind=="watch" and reflection(scene[best],scene)}
	evidence=0
	sale.clear()
	finished=false
	s.day.record("第一位客人带了相机。拍立得留在了橱窗边。")

func sold(s,item:Dictionary,buyer:String)->void:
	if not finished and item.id==plate.get("uid",""):
		sale={"buyer":buyer,"date":s.day.day,"cost":int(item.get("cost",0))}

func ready(s)->bool:
	return not plate.is_empty() and not active and not finished and s.day.day>=int(plate.date)+15

func witness_description()->String:
	if plate.bird: return "我记得特别清楚，表面映着一只倒过来的红鸟。"
	return "它旁边那道光，是从%s打过来的。"%("左边" if plate.light<45 else ("右边" if plate.light>55 else "正上方"))

func dialogue(s)->Array:
	var line:="%s我路过这儿，橱窗里那件%s，跟母亲年轻时用的一模一样。您还留着那天的照片吗？"%[Relative.when(plate.date,s.day.day),s.inv.info(plate.kind).name]
	return [0,"broker","橱窗前的客人",line,witness_description()+"想拍给她看。找到原件付您 %d G，只查到去向也给 35 G。"%REWARD,"还真留了张。你记得什么细节？"]

# The same wear is recognisable on the print and the stock, even after a sale.
static func mark(uid:String)->String:
	var point:=["右上","左上","左下","右下","背面","侧边","顶端","底部"]
	var trace:=["双划痕","小凹痕","弧形印","墨点","旧胶痕","白漆点","锈斑","星形印","褪色花纹","磨痕","一抹红漆","细裂纹","蓝漆点","浅刮痕","一圈油印","斜划痕"]
	var n:=posmod(uid.to_int()*71,point.size()*trace.size())
	return point[n%point.size()]+trace[n/point.size()]

func clues(s)->Array:
	var item:Dictionary=s.inv.items.get(plate.uid,{})
	var trail:="库存里没找到，查查旧记录。"
	if s.inv.is_owned_location(item.get("loc")):
		trail="在%s中。"%{"shelf":"薄柜","bag":"背包","kitchen":"副柜","store":"仓库"}.get(item.loc,"店内货柜")
	elif not sale.is_empty(): trail="%s，%s买走了原件。"%[Relative.when(int(sale.date),s.day.day),sale.buyer]
	elif s.bench.rack.has(plate.uid): trail="原件还在二楼手作台。"
	elif s.bench.outside.has(plate.uid): trail="经手作台交给了"+s.bench.outside[plate.uid].get("holder","原主")+"。"
	for bell in s.harbor.lines.bells.values():
		if bell.serial==plate.uid: trail+=" 在%s的吊绳上。"%s.harbor.lines.SITES[bell.site].name
	return [witness_description()+" 当时"+plate.witness+"刚进店。", "背面的铅笔字　%s\n成色 %d，%s。"%[preload("res://core/stock_text.gd").source(plate.origin),int(plate.q),mark(plate.uid)],trail]

# 同款优先。不借用第二件同样的磨痕迫使玩家猜编号。
func samples(s)->Array:
	if not plate: return []
	var ids:=[plate.uid]
	var traces:=[mark(plate.uid)]
	for item in s.inv.owned():
		if ids.size()>=3: break
		if item.kind==plate.kind and mark(item.id) not in traces:
			ids.append(item.id)
			traces.append(mark(item.id))
	for id in plate.scene:
		if ids.size()>=3: break
		if mark(id) not in traces:
			ids.append(id)
			traces.append(mark(id))
	ids.sort()
	return ids

# 比对只取出当时那一联记录。结账前再查一遍，收据和实物必须仍相符。
func offer(s,uid:String)->Dictionary:
	if not active or finished or evidence!=7 or uid!=plate.uid: return {}
	var item:Dictionary=s.inv.items.get(uid,{})
	var bench:Dictionary=s.bench.rack.get(uid,{})
	var outside:Dictionary=s.bench.outside.get(uid,{})
	var buying:=item.is_empty() and bench.is_empty() and outside.is_empty() and not sale.is_empty()
	var found:bool=buying or s.inv.is_owned_location(item.get("loc")) or not bench.is_empty()
	if not found and not item.is_empty(): return {}
	return {"photo":plate,"stock":item,"device":bench,"outside":outside,"bill":sale,"buying":buying,
		"cost":int(sale.cost) if buying else 0,"fee":REWARD if found else 35,"date":s.day.day,"trail":clues(s)[2]}.duplicate(true)

func resolve(s,uid:String)->String:
	if not active or finished or evidence!=7: return "先核实照片、来源和证词。"
	if uid!=plate.uid: return "痕迹对不上。再看一眼照片背面。"
	if not s.inv.items.has(uid) and not s.bench.rack.has(uid) and not s.bench.outside.has(uid) and not sale.is_empty():
		# The buyer lends the sold original back, with its exact stock number.
		var cost:=int(sale.cost)
		if s.day.cash<cost: return "赎回原件还差 %d G。"%(cost-s.day.cash)
		var item:={"id":uid,"kind":plate.kind,"origin":plate.origin,"q":int(plate.q),"loc":"bag",
			"cost":cost,"home":"","rot":0}
		if not s.inv.reclaim(item): return "背包和货柜都满了，原主替你留着。"
		s.harbor.lines.reconcile(s)
		s.day.post(-cost,"采购","赎回 · "+sale.buyer,plate.kind,1)
		sale.clear()
	var found:bool=s.inv.is_owned_location(s.inv.items.get(uid,{}).get("loc")) or s.bench.rack.has(uid)
	if not found and s.inv.items.has(uid): return "先把原件带回店里。"
	var fee:=REWARD if found else 35
	s.day.post(fee,"尾款","旧照寻物 · "+s.inv.info(plate.kind).name,plate.kind,1)
	past.append(uid)
	finished=true
	active=false
	solved_day=s.day.day
	s.day.record("旧照寻物 · "+s.inv.info(plate.kind).name+(" 客人拍了照，原件留店。" if found else " 只找到了旧记录。"))
	return "「这就拍好了，您收着。」" if found else "「知道它去了哪儿，也算个交代。」"
