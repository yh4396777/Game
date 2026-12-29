extends RefCounted
## Learning and deliberate practice use the shop clock. Discoveries in the
## world award experience only after their own one-shot action succeeds.
const Workshop = preload("res://shop/workshop.gd")
const Inventory = preload("res://pack/inventory.gd")
const Landed = preload("res://shop/landed_goods.gd")
const SUPPLIES := ["wire","lens","cell","wax","cord","spring","tin"]
const SALVAGE := ["scrap_radio","umbrella","clock"]
const PARTS := ["coil","bulb","oilskin","kit","patch"]
const GOODS := ["lamp","raincoat","lantern","flask","receiver","compass","chime","musicbox","sailboat","glass_ship","satchel","travel_set","flashlight","echo"]
const FITTINGS := {"lamp":"每次练习 +2 点","chime":"预知首位散客需求"}
# rank, stock consumed by one batch, recoverable subset. An assembly always
# loses at least one ingredient when opened, even at the highest skill rank.
const RECIPES := {
	"coil":[0,{"wire":2},["wire"]],
	"flashlight":[0,{"lens":1,"cell":1,"screw":1},["lens","cell"]],
	"echo":[0,{"tin":1,"coil":1,"spring":1},["tin","spring"]],
	"bulb":[0,{"lens":1,"wire":1},["lens"]],
	"oilskin":[0,{"cloth":1,"wax":1},["cloth"]],
	"kit":[0,{"tin":1,"screw":1,"wire":1},["tin","screw"]],
	"patch":[0,{"cloth":1,"cord":1},["cord"]],
	"chime":[0,{"cup":1,"lens":1,"wire":1},["cup","lens"]],
	"satchel":[0,{"oilskin":1,"cord":1,"screw":1},["oilskin","cord"]],
	"repair":[0,{"scrap_radio":1,"kit":1},["screw"]],
	"receiver":[0,{},["screw"]],
	"lamp":[1,{"bulb":1,"cell":1,"tin":1},["bulb","tin"]],
	"raincoat":[1,{"oilskin":1,"patch":1,"cord":1},["oilskin","patch"]],
	"lantern":[1,{"bulb":1,"cell":1,"oilskin":1,"cord":1},["bulb","cord"]],
	"flask":[1,{"cup":1,"tin":1,"patch":1},["cup","tin"]],
	"compass":[1,{"coil":1,"lens":1,"tin":1},["coil","lens"]],
	"musicbox":[1,{"spring":1,"tin":1,"coil":1,"screw":1},["spring","coil"]],
	"sailboat":[1,{"wood":1,"oilskin":1,"cord":1},["oilskin","cord"]],
	"glass_ship":[2,{"sailboat":1,"lens":2,"wax":1},["sailboat","lens"]],
	"travel_set":[2,{"satchel":1,"flask":1,"compass":1},["flask","compass"]]
}
const SCRAP := {
	"scrap_radio":["coil","screw"], "umbrella":["oilskin","cord"], "clock":["lens","spring"]
}
const NAMES := {"pick":"撬锁","assembly":"组装","warm":"保温"}
const RANKS := ["入门","熟练","精通"]
const THRESHOLDS := [0,2,5]
const PICK_SECONDS := [5,3,2]
const UPGRADES := ["补窗缝","挂门帘","加隔层"]
var progress := {}
var studied := {}
var layers := 0
var installed := {}
var saw_lock:=false

func dump() -> Dictionary:
	return {"progress":progress.duplicate(),"studied":studied.duplicate(),"layers":layers,"installed":installed.duplicate(),"saw_lock":saw_lock}

func restore(data: Dictionary) -> bool:
	if not data.get("saw_lock") is bool: return false
	saw_lock=data.saw_lock
	if not data.get("progress") is Dictionary or not data.get("studied") is Dictionary: return false
	if not _whole(data.get("layers")) or data.layers > UPGRADES.size(): return false
	for key in data.progress:
		if key not in NAMES or not _whole(data.progress[key]) or data.progress[key] > 5: return false
	for key in data.studied:
		if key not in data.progress or not _whole(data.studied[key]): return false
	if data.layers > 0 and not data.progress.has("warm"): return false
	var fixed = data.get("installed")
	if not fixed is Dictionary: return false
	for kind in fixed:
		if not FITTINGS.has(kind) or not fixed[kind] is String or not data.progress.has("assembly"): return false
	installed = fixed.duplicate()
	progress.clear()
	studied.clear()
	for key in data.progress: progress[key] = int(data.progress[key])
	for key in data.studied: studied[key] = int(data.studied[key])
	layers = int(data.layers)
	return true

func _whole(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0 and int(value) == value

var disabled:=false

func knows(key: String) -> bool:
	return (not disabled or key=="pick") and progress.has(key)

func rank(key: String) -> int:
	if disabled and key!="pick": return 0
	if not knows(key): return -1
	return 2 if progress[key] >= THRESHOLDS[2] else (1 if progress[key] >= THRESHOLDS[1] else 0)

func practice(key: String) -> void:
	if knows(key): progress[key] = mini(5, int(progress[key])+1)

func can_rehearse(s) -> bool:
	return saw_lock and s.flow.modern and s.flow.stage=="trading" and not s.flow.report and not s.ending and s.bench.available(s)

func learn_pick(s) -> String:
	if not can_rehearse(s) or knows("pick"): return "练习锁已经开过了。"
	# 老锁配的那副针只随首次开锁收进包。练习、试转、实开都不磨损工具。
	if s.inv.add("lockpick","bag",70,"手作台 · 练习锁")=="": return "背包里腾出一格，再来收针。"
	progress.pick=0
	studied.pick=s.day.day
	s.bench._note(s,"学会撬锁 · 练习锁上的开锁针组已收进背包。")
	return ""

func pick_time() -> int:
	return PICK_SECONDS[rank("pick")] if knows("pick") else 0

func insulation() -> int:
	return 0 if disabled else 2*layers

func _study(s, key: String, first: bool) -> String:
	if key=="pick" and s.flow.modern: return "撬锁得拿手作台上的练习锁试。"
	if key not in NAMES: return "这页已经撕掉了"
	if first == knows(key): return "把手册翻到这页再看一眼。"
	if rank(key) == 2: return "已经精通"
	if studied.get(key,0) == s.day.day: return "今天已练过这一项"
	studied[key] = s.day.day
	if first: progress[key] = 0
	else:
		practice(key)
		if installed.has("lamp"): practice(key)
	s.day.advance_hour()
	s.day.record(("学会" if first else "练习") + " · " + NAMES[key])
	return ""

func materials(key: String) -> Dictionary:
	if key=="assembly":
		var result := {"screw":2 if rank(key)<1 else 1, "metal":1}
		if rank(key)<2: result.cloth = 1
		return result
	if key=="warm" and layers<3:
		return {"cloth":1 if layers==0 else 2,"wood":1 if layers<2 else 2}
	return {}

func _free(item: Dictionary) -> bool:
	return Inventory.owned_address(item.get("loc","")) and item.get("order","")=="" and item.get("home","")=="" and not item.has("device")

func available(s, kinds: Array, best := false, manual := false) -> Array:
	var parts: Array = []
	var separate: Array = []
	for item in s.inv.owned():
		if not _free(item) or item.kind not in kinds: continue
		# 只在逐件挑选时列出蓝印油布，普通方子和自动备料不用它。
		if Landed.special_oilskin(item):
			if manual: separate.append(item)
			continue
		parts.append(item)
	parts.sort_custom(func(a,b):
		if best and a.q!=b.q: return a.q>b.q
		if a.get("cost",0)!=b.get("cost",0): return a.get("cost",0)<b.get("cost",0)
		return a.q<b.q if a.q!=b.q else a.id<b.id)
	return parts+separate

func inputs(key: String) -> Dictionary:
	if key in ["warm","receiver"]: return materials("assembly" if key=="receiver" else "warm")
	return RECIPES[key][1].duplicate() if key in RECIPES else {}

func output(key: String) -> String:
	return "receiver" if key=="repair" else key

func preview(s,key: String,best := false) -> Dictionary:
	if key=="assembly": key = "receiver"
	var plan := {"error":"","ids":[],"quality":0,"cost":0,"label":"","missing":{}}
	if key!="warm" and key not in RECIPES:
		plan.error = "手册里没这张方子。"
		return plan
	var skill := "warm" if key=="warm" else "assembly"
	if not knows(skill): plan.error = "先学习"+NAMES[skill]
	if key == "warm":
		if layers>=3:
			plan.error = "三处都已完工"
			return plan
		plan.label = UPGRADES[layers]
		if rank(key) < layers: plan.error = "需要"+RANKS[layers]
	else:
		plan.label = s.inv.info(output(key)).name
		var level: int = RECIPES[key][0]
		if knows(skill) and rank(skill)<level: plan.error = "需要"+RANKS[level]+"组装"
		if key=="echo" and s.inv.owned().any(func(item): return item.kind=="echo"): plan.error = "已有回声匣"
	var needs := inputs(key)
	var total := 0
	for part in available(s,needs.keys(),best):
		if needs[part.kind]<=0: continue
		plan.ids.append(part.id)
		needs[part.kind] -= 1
		total += int(part.q)
		plan.cost += int(part.get("cost",0))
	for kind in needs:
		if needs[kind]<=0: continue
		plan.missing[kind] = needs[kind]
		if plan.error=="": plan.error = "还缺%s × %d" % [s.inv.info(kind).name,needs[kind]]
	if plan.error=="":
		plan.quality = roundi(float(total)/plan.ids.size())
	return plan

func _make(s,key: String) -> String:
	if key=="assembly": return _work(s,"join:receiver")
	if key!="warm": return "手册里没这张方子。"
	var plan := preview(s,key)
	if plan.error!="": return plan.error
	for id in plan.ids: s.inv.remove(id)
	layers += 1
	s.day.temperature += 2
	s.day.record("%s完工 · 室温升至 %d°C" % [plan.label,s.day.temperature])
	practice(key)
	s.day.advance_hour()
	return ""

func salvage(kind: String) -> Array:
	if SCRAP.has(kind): return SCRAP[kind]
	if kind in RECIPES and kind!="repair": return RECIPES[kind][2]
	return []

func returns(s,id: String) -> Array:
	var item: Dictionary = s.inv.items.get(id,{})
	if not _free(item): return []
	var kinds := salvage(item.kind)
	var goods := []
	for i in kinds.size():
		# One cash basis, even when the total cannot be divided evenly.
		var basis := int(item.get("cost",0))
		var cost := floori(float(basis)/kinds.size()) + int(i<basis%kinds.size())
		goods.append({"kind":kinds[i],"cost":cost,"q":maxi(1,int(item.q)-8)})
	return goods

func _work(s,action: String) -> String:
	if not knows("assembly"): return "先学习组装"
	var op := action.get_slice(":",0)
	var key := action.get_slice(":",1)
	var ids := []
	var goods := []
	var verb := ""
	var label := ""
	match op:
		"join":
			if key not in RECIPES: return "手册里没这张方子。"
			var plan := preview(s,key,action.get_slice(":",2)=="best")
			if plan.error!="": return plan.error
			var signature := action.get_slice(":",3)
			if signature!="" and signature!=",".join(plan.ids): return "刚才备的料对不上了。"
			ids = plan.ids
			goods.append({"kind":output(key),"q":plan.quality,"cost":plan.cost})
			verb = "翻新" if key=="repair" else "组装"
			label = "%s  %d 分" % [plan.label,plan.quality]
		"strip","fit":
			var item: Dictionary = s.inv.items.get(key,{})
			if not _free(item): return "这件不在手边，或是已经答应留给别人了。"
			ids = [key]
			label = s.inv.info(item.kind).name
			if op=="strip":
				goods = returns(s,key)
				if goods.is_empty(): return "无法拆解"
				verb = "拆解"
			else:
				if not FITTINGS.has(item.kind) or installed.has(item.kind): return "不能重复安装"
				verb = "安装"
				installed[item.kind] = key
		_: return "手册里没这道工序。"
	# Allocate against the freed footprints, committing either every output
	# or none. Disassembly can require more slots than the original object.
	var before: Dictionary = s.inv.dump()
	for id in ids: s.inv.remove(id)
	var refs := ",".join(ids)
	var origin := "%s · 第 %d 天 · %s" % [verb,s.day.day,refs]
	for good in goods:
		var slot := ""
		for dest in ["shelf","store","bag","kitchen"]:
			slot = s.inv.add(good.kind,dest,good.q,origin)
			if slot!="": break
		if slot=="":
			s.inv.restore(before)
			return "地方不够，原件还在。"
		s.inv.items[slot].cost = good.cost
		s.inv.items[slot].material = refs
	if op=="join" or (op=="strip" and before.items[key].kind in SALVAGE):
		practice("assembly")
	s.day.record("%s · %s" % [verb,label])
	s.day.advance_hour()
	return ""

func execute(s,action: String) -> String:
	var err := Workshop._check_time(s.day)
	if err!="": return err
	var key := action.get_slice(":",1)
	match action.get_slice(":",0):
		"learn": return _study(s,key,true)
		"train": return _study(s,key,false)
		"make": return _make(s,key)
		"join","strip","fit": return _work(s,action)
	return "这页已经撕掉了"
