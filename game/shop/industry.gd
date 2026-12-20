extends RefCounted
## One session's workshop. Plans reference real items but never lock or spend
## them. Submitted batches contain their own final grades, costs and dates.
const Workshop = preload("res://shop/workshop.gd")
const Inventory = preload("res://pack/inventory.gd")
const Device = preload("res://shop/device.gd")
const STATIONS := {
	"waterworks":"供水台", "leafhouse":"烟草台", "brewery":"酒坊",
	"clinic":"药品台", "crafts":"藏品台", "customs":"定制台"
}
const COSTS := {
	"waterworks":Workshop.COSTS.waterworks, "leafhouse":{"screw":3,"wood":3,"metal":1},
	"brewery":{"screw":4,"wood":4,"metal":2}, "clinic":{"screw":4,"wood":2,"metal":3},
	"crafts":{"screw":4,"wood":3,"metal":4}, "customs":{"screw":5,"wood":3,"metal":4},
	"field":{"screw":2,"wood":2}, "store":Workshop.COSTS.store
}
const RECIPES := {
	"water":{"bench":"waterworks","source":"raw","nights":0},
	"tobacco":{"bench":"leafhouse","source":"leaf","nights":0},
	"beer":{"bench":"brewery","source":"grain","nights":1},
	"spirits":{"bench":"brewery","source":"grain","nights":2},
	"wine":{"bench":"brewery","source":"grape","nights":2},
	"medicine":{"bench":"clinic","source":"chem","nights":0},
	"craft":{"bench":"crafts","source":"relic","nights":1},
	"custom":{"bench":"customs","source":"design","nights":0}
}
const GROWTH := {"grain":1, "leaf":2, "grape":3}
const ROLES := {
	"doctor":["医生","满餐再减 1 点压力","耐心","林岚"],
	"farmer":["农夫","自动给缺水的地分水","精耕","周禾"],
	"scientist":["科学家","一台多 1 个批位","统筹","许澄"],
	"veteran":["退伍军人","夜探多 2 格背包","善整理","陈渡"],
	"clerk":["前台","代售授权的散客现货","会招呼","沈棠"]
}
const RANKS := ["普通","熟练","资深","传奇"]
const SALARY := [4,7,10,14]
const NAMES := ["邹宁","秦春","江平","严晓","吴书","蒋进","尹立","徐淼","冯白","宋安","马桐","田也","彭冬","尚小云","黎川"]
var levels := {}
var plans := {}
var jobs := {}
var used := {}
var fields := [{}, {}]
var crew := {}
var duty := {}
var sales := 0
var bonus_paid := false
var bonus_used := 0
var weekly_rescue := -1
var medicine := ""
var last_night := 0
var last_result := ""
var extra_plot := -1
var extra_week := -1
const GREENHOUSE := 7
var garden := {"found":false,"rounds":0,"water":{}}
var lab := ""
var loan := {}
var accounts := {"checked":0,"resolution":"","due":0}
var bookings := {}
var receipts := {}
var automation := {}
var shifts := {}
var stopped := {}
var last_auto := 0
const REPAIR_LIMITS := {"cost":[16,24,32,48,64],"quality":[1,40,60,80],"keep":[60,80,95]}
var repair := {"enabled":false,"quality":40,"cost":32,"keep":80,"note":""}

func dump() -> Dictionary:
	return {"levels":levels, "plans":plans, "jobs":jobs, "used":used, "fields":fields,
		"crew":crew, "duty":duty, "sales":sales, "bonus_paid":bonus_paid, "bonus_used":bonus_used,
		"weekly_rescue":weekly_rescue, "medicine":medicine, "last_night":last_night,
		"last_result":last_result, "extra_plot":extra_plot, "extra_week":extra_week,
		"garden":garden, "lab":lab, "loan":loan, "accounts":accounts,
		"bookings":bookings, "receipts":receipts, "automation":automation,
		"shifts":shifts,"stopped":stopped,"last_auto":last_auto,"repair":repair}.duplicate(true)

static func _number(value: Variant, minimum := 0, maximum := 2147483647) -> bool:
	return (value is int or value is float) and is_finite(value) and int(value)==value and value>=minimum and value<=maximum

static func _valid_product(item: Variant) -> bool:
	return item is Dictionary and Inventory.owned_address(item.get("loc")) and item.get("origin") is String and _number(item.get("q"),1,100) and _number(item.get("cost"))

static func _valid_water(entry: Variant, issued: Dictionary) -> bool:
	if not entry is Dictionary: return false
	if entry.is_empty(): return true
	if entry.get("kind") not in ["raw","water"] or not Inventory.owned_address(entry.get("loc")): return false
	var id = entry.get("id")
	if not id is String or issued.has(id) or not id.begins_with("P") or not id.substr(1).is_valid_int(): return false
	if entry.get("home")!="" or entry.get("order","")!="" or not entry.get("origin") is String: return false
	if not _number(entry.get("q"),1,100) or not _number(entry.get("rot"),0,3): return false
	if not _number(entry.get("cost",0)): return false
	issued[id] = true
	return true

func restore(data: Dictionary) -> bool:
	if data.is_empty(): return true
	var issued := {}
	var defaults := dump()
	for key in defaults:
		if not data.has(key): continue
		if defaults[key] is int:
			if not _number(data[key],-1): return false
		elif typeof(data[key])!=typeof(defaults[key]): return false
	for key in ["accounts","bookings","receipts"]:
		if data.has(key) and not data[key] is Dictionary: return false
	if data.has("accounts"):
		if not _number(data.accounts.get("checked"),0,7) or not _number(data.accounts.get("due")): return false
		if data.accounts.get("resolution") not in ["","meeting","copies"]: return false
	for key in data.get("bookings",{}):
		var pending = data.bookings[key]
		if not pending is Dictionary or not pending.get("name") is String or not pending.get("kind") is String: return false
		if not _number(pending.get("qty"),1,3) or not _number(pending.get("min_q"),1,100) or not _number(pending.get("budget")): return false
	if not data.get("receipts",{}).is_empty():
		if not _number(data.receipts.get("day"),1) or not _number(data.receipts.get("hour"),7,18) or not data.receipts.get("rows") is Array: return false
		for row in data.receipts.rows:
			if not row is Dictionary or row.get("kind") not in RECIPES or not _number(row.get("qty"),1,4): return false
	if data.has("loan"):
		if not data.loan is Dictionary: return false
		if not data.loan.is_empty() and (data.loan.get("donor") not in STATIONS or data.loan.get("target") not in STATIONS or not data.loan.get("used") is bool): return false
	if data.has("garden"):
		if not _valid_water(data.garden.get("water"),issued): return false
		if not data.garden.get("found") is bool or not _number(data.garden.get("rounds"),0,2): return false
	for key in ["levels","plans","jobs","used","crew","duty"]:
		if not data.get(key) is Dictionary: return false
	if not data.get("fields") is Array or data.fields.size() < 2 or data.fields.size() > 7: return false
	if data.get("extra_plot",-1)>=data.fields.size(): return false
	for field in data.fields:
		if not field is Dictionary: return false
		if field.is_empty(): continue
		if not GROWTH.has(field.get("kind")) or not field.get("scores") is Array or field.scores.is_empty(): return false
		if not _valid_water(field.get("water"),issued) or not field.get("ready") is Array: return false
		if not _number(field.get("cost")) or not field.get("seed") is String: return false
		if not field.get("source","") is String: return false
		if field.scores.size()>GROWTH[field.kind]+1 or field.ready.size()>4: return false
		if field.ready.is_empty() != (field.scores.size()<=GROWTH[field.kind]): return false
		for score in field.scores:
			if not _number(score,1,100): return false
		for crop in field.ready:
			if not _valid_product(crop) or crop.get("kind")!=field.kind: return false
	for key in data.levels:
		if key not in STATIONS or (data.levels[key] != 1 and data.levels[key] != 2): return false
	for key in data.plans:
		var plan = data.plans[key]
		if not plan is Dictionary or not plan.get("ids") is Array: return false
		if not RECIPES.has(plan.get("kind")) or RECIPES[plan.kind].bench != key: return false
		for id in plan.ids:
			if not id is String: return false
	for key in data.jobs:
		if key not in STATIONS or not data.jobs[key] is Array or data.jobs[key].is_empty(): return false
		for job in data.jobs[key]:
			if not job is Dictionary or not RECIPES.has(job.get("kind")) or RECIPES[job.kind].bench != key: return false
			if not _valid_product(job) or not _number(job.get("due"),1): return false
	for id in data.crew:
		var worker = data.crew[id]
		if not worker is Dictionary or worker.get("role") not in ROLES or worker.get("id") != id: return false
		if not _number(worker.get("rank"),0,3) or not _number(worker.get("pay"),1,14) or not _number(worker.get("start"),1): return false
		if not worker.get("traits") is Array or not worker.get("name") is String: return false
		for perk in worker.traits:
			if perk not in ["节俭","细心",ROLES[worker.role][2]]: return false
	for role in data.duty:
		if data.crew.get(data.duty[role],{}).get("role") != role: return false
	for role in data.get("shifts",{}):
		if data.crew.get(data.shifts[role],{}).get("role")!=role: return false
	for bench in data.get("automation",{}):
		var rule = data.automation[bench]
		if not rule is Dictionary or rule.get("kind") not in RECIPES or RECIPES[rule.kind].bench!=bench: return false
		if rule.get("mode") not in ["need","all"] or not _number(rule.get("min_q"),1,100): return false
	for key in data.get("stopped",{}):
		if not data.stopped[key] is String: return false
	if data.has("repair"):
		if not data.repair.get("note") is String or not data.repair.get("enabled") is bool: return false
		for field in REPAIR_LIMITS:
			if not _number(data.repair.get(field)) or int(data.repair[field]) not in REPAIR_LIMITS[field]: return false
			data.repair[field]=int(data.repair[field])
	var state := data.duplicate(true)
	for key in defaults:
		if state.has(key): set(key, int(state[key]) if get(key) is int else state[key])
	return true

static func grade(scores: Array) -> int:
	var total := 0
	for q in scores: total += int(q)
	return roundi(total / float(scores.size())) if not scores.is_empty() else 0

func stations_count() -> int:
	return levels.size() - int(levels.has("waterworks"))

func level(s, bench: String) -> int:
	return int(levels.get(bench, int(bench == "waterworks" and s.day.waterworks)))

func busy(s, bench: String) -> String:
	if level(s, bench) == 0: return "待建"
	if jobs.has(bench):
		var due := int(jobs[bench][0].due)
		return "待领 %d 件" % jobs[bench].size() if due <= s.day.day else "第 %d 天完工" % due
	if used.get(bench,0) == s.day.day or (bench == "waterworks" and s.day.made):
		return "今日已开工"
	if bench == "customs" and s.day.day < 8: return "第 8 天接单"
	return ""

func running(s,bench: String) -> bool:
	return jobs.has(bench) or used.get(bench,0)==s.day.day or (bench=="waterworks" and s.day.made)

func _build(s, key: String) -> String:
	var err := Workshop._check_time(s.day)
	if err != "": return err
	if not COSTS.has(key): return "没有这个项目"
	var label: String
	if key == "field":
		if fields.size() - int(extra_plot >= 0) >= 6: return "已有六块地"
		label = "后院添一块地"
	elif key == "store":
		if not s.inv.built: return "请先在地下室建仓"
		label = "仓库增一页 · 96 格"
	else:
		if level(s,key) >= 2: return "已升至二级"
		if level(s,key) > 0 and (jobs.has(key) or plans.has(key)): return "请先结清这一台的批次"
		if key == "waterworks" and not s.day.waterworks: return Workshop.build(s.day,s.inv,key)
		label = "%s · %d 级" % [STATIONS[key],level(s,key)+1]
	err = Workshop.consume_parts(s.inv,COSTS[key])
	if err != "": return err
	if key == "field": fields.append({})
	elif key == "store": s.inv.store_pages += 1
	else: levels[key] = level(s,key) + 1
	s.day.record("完工 · " + label)
	s.day.advance_hour()
	return ""

func _free(inv, id: String) -> bool:
	var item: Dictionary = inv.items.get(id,{})
	if item.has("part") or item.has("device"): return false
	if inv.fresh_factor(item)<=0 or (item.get("liquid")=="water" and item.get("ml",0)<500): return false
	return inv.is_owned_location(item.get("loc")) and item.get("order","") == "" and item.home == ""

func stock(inv, kinds: Array, top := false, minimum := 0) -> Array:
	var result := []
	for item in inv.owned():
		if item.kind in kinds and _free(inv,item.id) and item.q >= minimum: result.append(item)
	result.sort_custom(func(a,b):
		if top and a.q != b.q: return a.q > b.q
		if a.get("cost",0) != b.get("cost",0): return a.get("cost",0) < b.get("cost",0)
		if a.q != b.q: return a.q < b.q
		return a.id < b.id)
	return result

func _extra_capacity() -> int:
	if not on_duty("scientist"): return 0
	return maxi(0, 1 + int(_trait("scientist","统筹")) - bonus_used)

func _loan(s,target: String) -> String:
	if target not in STATIONS or duty.get("scientist")!="legend_scientist": return "请先给许澄排班"
	if not loan.is_empty():
		if loan.used: return "今天已经调配过一次"
		loan = {}
		return ""
	if busy(s,target)!="": return "请选择空闲工位"
	for donor in STATIONS:
		if donor!=target and not plans.has(donor) and busy(s,donor)=="":
			loan = {"donor":donor,"target":target,"used":false}
			return ""
	return "没有可借的空闲批位"

func _base(s,bench: String) -> int:
	return level(s,bench)+int(loan.get("target")==bench)-int(loan.get("donor")==bench)

func _extra_planned(s, except := "") -> int:
	var count := 0
	for bench in plans:
		if bench != except and plans[bench].ids.size() > _base(s,bench): count += 1
	return count

func capacity(s, bench: String) -> int:
	var base := _base(s,bench)
	if base <= 0: return 0
	return base + int(_extra_capacity() > _extra_planned(s,bench))

func plan_item(s, product: String, id: String) -> String:
	if not RECIPES.has(product): return "找不到配方"
	var recipe: Dictionary = RECIPES[product]
	var bench: String = recipe.bench
	var plan: Dictionary = plans.get(bench,{"kind":product,"ids":[]})
	if id in plan.ids and plan.kind == product:
		plan.ids.erase(id)
		if plan.ids.is_empty(): plans.erase(bench)
		return ""
	var err := busy(s,bench)
	if err != "": return err
	if plan.kind != product: return "同台只能做一类，先撤下原计划"
	if not _free(s.inv,id) or s.inv.items[id].kind != recipe.source: return "原料已移走或已预留"
	if plan.ids.size() >= capacity(s,bench): return "本台批位已满，点已选原料可以撤回"
	plan.ids.append(id)
	plans[bench] = plan
	return ""

func _auto_plan(s, product: String, mode: String) -> String:
	if not RECIPES.has(product) or mode not in ["best","80","40","0"]: return "无法选料"
	var recipe: Dictionary = RECIPES[product]
	var err := busy(s,recipe.bench)
	if err != "": return err
	if capacity(s,recipe.bench)==0: return "批位已借出"
	var candidates := stock(s.inv,[recipe.source],mode=="best",int(mode))
	if candidates.is_empty(): return "没有达标的自由原料，已保留原计划"
	var ids := []
	for item in candidates.slice(0,capacity(s,recipe.bench)): ids.append(item.id)
	plans[recipe.bench] = {"kind":product,"ids":ids}
	return ""

func validate(s) -> String:
	var err := Workshop._check_time(s.day)
	if err != "": return err
	if plans.is_empty(): return "先选一份原料"
	var taken := {}
	if _extra_planned(s) > _extra_capacity(): return "当班扩批名额不足"
	for bench in plans:
		var plan: Dictionary = plans[bench]
		err = busy(s,bench)
		if err != "": return STATIONS[bench] + " · " + err
		if plan.ids.is_empty() or plan.ids.size() > capacity(s,bench): return "请核对批位"
		for id in plan.ids:
			if taken.has(id): return "一件原料只能投入一次"
			if not _free(s.inv,id) or s.inv.items[id].kind != RECIPES[plan.kind].source:
				return "%s 的原料已移走或已预留" % STATIONS[bench]
			taken[id] = true
	return ""

func _submit(s) -> String:
	var err := validate(s)
	if err != "": return err
	bonus_used += _extra_planned(s)
	if not loan.is_empty() and not loan.used:
		if plans.has(loan.target) and plans[loan.target].ids.size()>level(s,loan.target):
			loan.used = true
			s.day.record("许澄 · 从%s调了一个批位给%s" % [STATIONS[loan.donor],STATIONS[loan.target]])
		else:
			loan = {}
	receipts = {"day":s.day.day,"hour":s.day.hour+1,"rows":[]}
	for bench in plans:
		var plan: Dictionary = plans[bench]
		var due: int = s.day.day + RECIPES[plan.kind].nights
		var batch := []
		for id in plan.ids:
			var item: Dictionary = s.inv.items[id]
			var origin := "%s · %s" % [STATIONS[bench],id]
			if plan.kind == "craft": origin += " · 匠人叶舟"
			var material: String=item.origin
			if item.get("material","")!="": material+=" · "+str(item.material)
			batch.append({"kind":plan.kind,"loc":item.loc,"q":item.q,"cost":item.get("cost",0),
				"due":due,"origin":origin,"material":material})
			s.inv.remove(id)
		jobs[bench] = batch
		receipts.rows.append({"kind":plan.kind,"qty":batch.size(),"due":due})
		used[bench] = s.day.day
		if bench == "waterworks": s.day.made = true
		s.day.record("开工 · %s × %d · 第 %d 天交货" % [s.inv.info(plan.kind).name,batch.size(),due])
	plans.clear()
	s.day.advance_hour()
	_collect(s)
	return ""

func _receive(inv, batch: Array) -> int:
	var received := 0
	while not batch.is_empty():
		var item: Dictionary = batch[0]
		var id := ""
		for dest in [item.loc,"shelf","store","kitchen"]:
			id = inv.add(item.kind,dest,int(item.q),item.origin)
			if id != "": break
		if id == "": break
		inv.items[id].cost = int(item.cost)
		inv.items[id].material = item.get("material","")
		batch.pop_front()
		received += 1
	return received

func _collect(s) -> int:
	var total := 0
	for bench in jobs.keys():
		var batch: Array = jobs[bench]
		if int(batch[0].due) > s.day.day: continue
		total += _receive(s.inv,batch)
		if batch.is_empty(): jobs.erase(bench)
	for i in fields.size():
		var field: Dictionary = fields[i]
		if field.is_empty() or field.ready.is_empty(): continue
		total += _receive(s.inv,field.ready)
		if field.ready.is_empty(): fields[i] = {}
	if total: s.day.record("工坊与后院 · 入库 %d 件" % total)
	return total

func _plant(s, index: int, id: String) -> String:
	if index < 0 or index >= fields.size() or not fields[index].is_empty(): return "请选择一块空地"
	if not _free(s.inv,id): return "这份种源已移走或已预留"
	var item: Dictionary = s.inv.items[id]
	var kind: String = item.kind.trim_suffix("_seed")
	if kind not in GROWTH or item.kind == kind: return "请选择种源"
	fields[index] = {"kind":kind,"scores":[item.q],"cost":item.get("cost",0),"seed":id,"source":item.origin,"ready":[],"water":{}}
	s.inv.remove(id)
	s.day.record("%d 号地 · 播下%s" % [index+1,s.inv.info(item.kind).name])
	return ""

func _irrigate(s, index: int, id: String, override: bool) -> String:
	if index == GREENHOUSE:
		if not garden.found or garden.rounds>=2: return "温室还不需要水"
		return _allocate(s,garden,id,override)
	if index < 0 or index >= fields.size() or fields[index].is_empty(): return "请先播种"
	var field: Dictionary = fields[index]
	if not field.ready.is_empty(): return "请先收获"
	return _allocate(s,field,id,override)

func _allocate(s, field: Dictionary, id: String, override: bool) -> String:
	if not field.water.is_empty():
		if id != "return": return "这块地已有水"
		if not s.inv.reclaim(field.water): return "缺少空格，水仍在地块"
		field.water = {}
		return ""
	if not _free(s.inv,id) or s.inv.items[id].kind not in ["water","raw"]: return "水已移走或已预留"
	var water: Dictionary = s.inv.items[id]
	if water.kind == "water" and not override and s.inv.count_kind("water") <= s.market.reserve.water:
		return "这瓶水属于生活预留，请确认后再分"
	field.water = water.duplicate(true)
	s.inv.remove(id)
	return ""

func _water_free(s) -> int:
	var count := 0
	for i in fields.size():
		var field: Dictionary = fields[i]
		if field.is_empty() or not field.ready.is_empty() or not field.water.is_empty(): continue
		for kind in ["raw","water"]:
			var options := stock(s.inv,[kind])
			if not options.is_empty() and _irrigate(s,i,options[0].id,false) == "":
				count += 1
				break
	return count

func _grow(s) -> void:
	if garden.found and not garden.water.is_empty() and garden.rounds < 2:
		garden.rounds += 1
		garden.water = {}
		if garden.rounds == 2:
			s.market.legend["周禾"] = true
			s.day.record("周禾把第一根木签放到了柜台。可以在招聘栏邀请她了。")
		else:
			s.day.record("周禾 · 这盆醒了。旁边的再等一晚。")
	var bonus := _trait("farmer","精耕")
	for index in fields.size():
		var field: Dictionary = fields[index]
		if field.is_empty() or field.water.is_empty(): continue
		field.scores.append(int(field.water.q))
		field.cost += int(field.water.get("cost",0))
		field.water = {}
		if field.scores.size() <= GROWTH[field.kind]: continue
		var amount := 4 if bonus else 3
		bonus = false
		var score := grade(field.scores)
		for j in amount:
			# Retain the full cash basis even when it is not divisible by yield.
			var cost := floori(float(field.cost)/amount) + int(j < int(field.cost) % amount)
			field.ready.append({"kind":field.kind,"q":score,"cost":cost,"loc":"shelf","material":field.get("source",""),
				"origin":"后院 %d 号地 · 种源 %s" % [index+1,field.seed]})
		s.day.record("收获 · %s %d 分 × %d" % [s.inv.info(field.kind).name,score,amount])

func _story(s,key: String) -> String:
	if key == "garden":
		if garden.found: return "已经找到旧地块"
		var deeds := stock(s.inv,["old_map"])
		if deeds.is_empty(): return "需要带回轮渡餐厅配餐台的旧温室地契"
		s.inv.remove(deeds[0].id)
		garden.found = true
		s.day.record("把地契交给周禾。盐水温室的两只空盆还在。")
		return ""
	if key not in ["records","witness"] or lab!="": return "实验楼已经亮灯"
	var err := Workshop._check_time(s.day)
	if err!="": return err
	var papers := stock(s.inv,["lab_record"])
	if papers.is_empty(): return "需要带回南堤仓库的停电记录"
	err = Workshop.consume_parts(s.inv,{"metal":1,"screw":1})
	if err!="": return err
	s.inv.remove(papers[0].id)
	lab = "许澄与值班员" if key=="records" else "许澄与见证人"
	s.market.legend["许澄"] = true
	s.skills.practice("assembly")
	s.day.record("远处亮起一扇窗。复电单上签着%s的名字。可以邀请许澄了。" % lab)
	s.day.advance_hour()
	return ""

func staff_limit(s) -> int:
	return 5 if s.day.exposure >= 8 else (3 if s.day.exposure >= 5 else 2)

func candidates(s) -> Array:
	if s.day.day < 5: return []
	var rng := RandomNumberGenerator.new()
	var group := floori((s.day.day - 5) / 3.0)
	rng.seed = hash("%d:staff:%d" % [s.draw_seed,group])
	var result := []
	var pool := NAMES.duplicate()
	for i in 3:
		var role: String = ROLES.keys()[rng.randi_range(0,4)]
		var person: String = pool.pop_at(rng.randi_range(0,pool.size()-1))
		var roll := rng.randi_range(0,99)
		var rank := 2 if roll >= 90 else (1 if roll >= 60 else 0)
		var choices := ["节俭","细心",ROLES[role][2]]
		var traits := []
		for j in rank+1: traits.append(choices.pop_at(rng.randi_range(0,choices.size()-1)))
		result.append({"id":"n%d_%d" % [group,i],"name":person,"role":role,"rank":rank,
			"traits":traits,"pay":SALARY[rank]-int("节俭" in traits)})
	for role in ROLES:
		var person: String = ROLES[role][3]
		var known: bool = (role=="veteran" and s.harbor.registered) or (role=="scientist" and lab!="") or (role=="farmer" and garden.rounds==2)
		if known or s.market.legend.get(person,false):
			result.append({"id":"legend_"+role,"name":person,"role":role,"rank":3,
				"traits":[ROLES[role][2],"细心"],"pay":SALARY[3]})
	return result

func _hire(s, id: String) -> String:
	if crew.has(id): return "已经签过约"
	if crew.size() >= staff_limit(s): return "雇员位已满，提升店铺评级可增加名额"
	for candidate in candidates(s):
		if candidate.id != id: continue
		candidate.start = s.day.day + 1
		crew[id] = candidate
		s.day.record("%s 已签约，明早到岗" % candidate.name)
		return ""
	return "这一批招聘已经结束"

func on_duty(role: String) -> bool:
	return duty.has(role)

func _trait(role: String, label: String) -> bool:
	return on_duty(role) and label in crew[duty[role]].traits

func _shift(s, id: String) -> String:
	if not crew.has(id) or crew[id].start > s.day.day: return "签约次晨才能排班"
	if s.day.shop != "fresh" or s.day.hour >= 12: return "请在开门前排班"
	if duty.size() >= staff_limit(s): return "当班岗位已满"
	var person: Dictionary = crew[id]
	if on_duty(person.role): return "这个岗位今天已有人"
	if s.day.cash < person.pay: return "不够支付今天的工资"
	duty[person.role] = id
	s.day.post(-int(person.pay),"工资",person.name)
	s.day.record("排班 · %s · 支付 %d G" % [person.name,person.pay])
	if person.role == "farmer":
		var count := _water_free(s)
		if count: s.day.record("农夫分水 · %d 块地" % count)
		var week := floori((s.day.day - 1)/7.0)
		if id == "legend_farmer" and extra_week != week and extra_plot < 0:
			extra_plot = fields.size()
			fields.append({})
			extra_week = week
	return ""

func forecast(s) -> String:
	var source := "风铃" if s.skills.installed.has("chime") else ""
	for role in duty:
		if _trait(role,"细心"): source = "细心"
	if source!="":
		for guest in s.trade.queue:
			if not guest.seller and not guest.story:
				return "%s · %s 想买%s" % [source,guest.name,s.inv.info(guest.kind).name]
	return ""

func _resolve(s,route: String) -> String:
	if s.day.day<5: return "第 5 天再来翻这本旧账"
	if accounts.resolution!="": return "这三笔已经核对过了"
	if int(accounts.checked)!=7: return "还没看完三笔记录"
	if route=="meeting":
		var err := Workshop._check_time(s.day)
		if err!="": return err
		s.day.advance_hour()
		accounts.due = s.day.day
		s.market.legend["沈棠"] = true
		s.day.record("沈棠 · 两位当面确认是代领。旧账已清，柜台多了一个信封。")
	elif route=="copies":
		accounts.due = s.day.day+1
		s.day.record("沈棠 · 两人分头找回执，约好明早来。")
	else: return "请选择核对方式"
	accounts.resolution = route
	return ""

func shortage(s,guest: Dictionary) -> void:
	if guest.has("purpose"): return
	if duty.get("clerk")!="legend_clerk" or guest.get("story",false) or guest.get("seller",false): return
	var date := str(s.day.day+1)
	if bookings.has(date) or guest.get("kind","")=="" or not guest.has_all(["name","budget"]): return
	var entry := guest.duplicate(true)
	entry.qty = int(guest.get("qty",1))
	entry.min_q = int(guest.get("min_q",1))
	bookings[date] = entry
	s.day.record("沈棠记下%s的缺货单。明天可在排班处决定是否接单。" % guest.name)

func _booking(s,choice: String) -> String:
	var key := str(s.day.day)
	if not bookings.has(key): return "今天没有待回的预订"
	if choice=="accept":
		var err: String = s.market.accept_booking(s,bookings[key])
		if err!="": return err
	elif choice!="decline": return "请决定是否接受"
	bookings.erase(key)
	return ""

func record_sale(s, delegated: bool) -> void:
	if not on_duty("clerk"): return
	if delegated: sales += 1
	if not bonus_paid and _trait("clerk","会招呼"):
		bonus_paid = true
		s.day.post(2,"招呼",crew[duty.clerk].name)
		s.day.record("前台 · 会招呼 · 实收加 2 G")

func bonus_slots() -> int:
	return 2 + int(_trait("veteran","善整理")) if on_duty("veteran") else 0

func recovery(inv, full: bool, commit := true) -> int:
	var amount := 0
	if full:
		if on_duty("doctor"): amount = 1 + int(_trait("doctor","耐心"))
		if _free(inv,medicine) and inv.items[medicine].kind == "medicine":
			amount += 1
			if commit: inv.remove(medicine)
	if commit: medicine = ""
	return amount

func rescue(day: int, commit := true) -> bool:
	var week := floori((day-1)/7.0)
	if duty.get("doctor","") != "legend_doctor" or weekly_rescue == week: return false
	if commit: weekly_rescue = week
	return true

func repair_plan(s) -> Dictionary:
	var result := {"rows":[],"reason":""}
	if not s.market.flags.get("radio_craft",false): result.reason="先亲手修好一台收音机"
	elif not on_duty("scientist") or crew[duty.scientist].rank<1: result.reason="需要熟练或以上的科学家当班"
	elif not level(s,"crafts"): result.reason="要有一张藏品台"
	elif busy(s,"crafts")!="": result.reason=busy(s,"crafts")
	elif plans.has("crafts"): result.reason="藏品台留给白天的排产"
	elif loan.get("target")=="crafts": result.reason="先归还藏品台借用的批位"
	if result.reason!="": return result
	var maker: String=crew[duty.scientist].name
	for order in s.stitch.orders:
		if order.maker==maker:
			result.reason=maker+"正在定制台赶工"
			return result
	var slots:=mini(level(s,"crafts"),capacity(s,"crafts"))
	if slots<=0:
		result.reason="藏品台的批位已借出"
		return result
	var kits:=stock(s.inv,["kit"])
	for old in stock(s.inv,["scrap_radio"]):
		if old.q>=repair.keep or old.q<repair.quality or s.trade.held_for(old.id)!="": continue
		for kit in kits:
			if kit.q<repair.quality or kit.q>=95 or s.trade.held_for(kit.id)!="": continue
			var cost:=int(old.get("cost",0))+int(kit.get("cost",0))
			if cost>repair.cost: continue
			result.rows.append({"id":old.id,"kit":kit.id,"q":old.q,"cost":cost,"maker":maker})
			kits.erase(kit)
			break
		if result.rows.size()==slots: break
	if result.rows.is_empty(): result.reason="没有符合条件的旧机和修理包"
	return result

func _repair(s) -> void:
	if not repair.enabled: return
	var plan:=repair_plan(s)
	var done:=0
	for row in plan.rows:
		var unit: Dictionary=s.inv.items[row.id]
		var d:=Device.make(unit)
		for part in d.parts.values():
			if part.broken:
				part.broken=false
				part.repair=row.kit
		d.fixed=true
		d.clean=range(Device.DUST)
		d.cost=row.cost
		d.kind=Device.actual_kind(d)
		d.origin="%s · %s翻新" % [unit.origin,row.maker]
		# Reuse the same identity. The new footprint can be larger than the
		# old one. Leave this pair untouched if even one piece cannot fit.
		var previous: Dictionary=s.inv.dump()
		s.inv.remove(row.id)
		s.inv.remove(row.kit)
		if not s.inv.reclaim({"id":row.id,"kind":d.kind,"loc":"shelf","rot":0,"cost":row.cost,
			"q":row.q,"origin":d.origin,"home":"","material":row.kit,"device":d}):
			s.inv.restore(previous)
			plan.reason="成品没有空位，原件已留存"
			break
		done+=1
	if done: used.crafts=s.day.day
	repair.note="第 %d 日夜班　翻新 %d 台　%s" % [s.day.day,done,plan.reason]
	s.day.record("藏品台 · "+repair.note)

func before_night(s) -> void:
	if s.day.hour != 22 or last_night == s.day.day: return
	last_night = s.day.day
	_repair(s)
	last_result = ""
	if not duty.is_empty():
		last_result = "第 %d 天 · %d 位当班" % [s.day.day,duty.size()]
		if on_duty("clerk"): last_result += " · 代售 %d 笔" % sales

func after_night(s) -> void:
	if last_night <= 0 or s.day.day != last_night + 1: return
	if accounts.resolution=="copies" and accounts.due==s.day.day:
		s.market.legend["沈棠"] = true
		s.day.record("两张回执上的编号一样。沈棠在封口写下「代领」，可以邀请她了。")
	for key in bookings.keys():
		if int(key)<s.day.day: bookings.erase(key)
	_grow(s)
	_collect(s)
	var reason: String="" if s.flow.modern else s.stitch.dawn(s)
	if reason!="": s.day.record("定制台 · "+reason)
	if extra_plot >= 0 and fields[extra_plot].is_empty():
		fields.remove_at(extra_plot)
		extra_plot = -1
	duty.clear()
	bonus_used = 0
	bonus_paid = false
	sales = 0
	used.clear()
	loan = {}
	last_night = 0

func execute(s, action: String) -> String:
	if s.away() or s.day.pressure >= 5 or s.day.shop == "open": return "营业或外出期间无法安排"
	var op := action.get_slice(":",0)
	if s.flow.modern and op in ["shift","hire","repeat","dismiss","delegate","loan"]: return "当前无法安排"
	var key := action.get_slice(":",1)
	var arg := action.get_slice(":",2)
	match op:
		"build": return _build(s,key)
		"repair":
			if not s.market.flags.get("radio_craft",false): return "还没有手工样机"
			if key=="enabled": repair.enabled=not repair.enabled
			elif key in REPAIR_LIMITS:
				var vals: Array=REPAIR_LIMITS[key]
				repair[key]=vals[(vals.find(repair[key])+1)%vals.size()]
			else: return "未知的夜班条件"
		"schedule": return _schedule(s,key,int(arg),action.get_slice(":",3))
		"stop":
			automation.erase(key)
			stopped.erase(key)
		"cycle": return run_lines(s)
		"repeat":
			if not crew.has(key): return "雇员已离职"
			var role: String = crew[key].role
			if shifts.get(role)==key: shifts.erase(role)
			else: shifts[role]=key
		"story": return _story(s,key)
		"check":
			if s.day.day < 5 or key not in ["0","1","2"]: return "没有这笔记录"
			accounts.checked = int(accounts.checked) | (1 << int(key))
		"resolve": return _resolve(s,key)
		"book": return _booking(s,key)
		"delegate": return s.market.execute(s,"delegate")
		"loan": return _loan(s,key)
		"pick": return plan_item(s,key,arg)
		"auto": return _auto_plan(s,key,arg)
		"clear": plans.erase(key)
		"submit": return _submit(s)
		"collect":
			if _collect(s) == 0: return "暂无到期成品，或货架、仓库和后厨都放不下"
		"plant": return _plant(s,int(key),arg)
		"water","give": return _irrigate(s,int(key),arg,op == "give")
		"care":
			if key == "cancel": medicine = ""
			elif not _free(s.inv,key) or s.inv.items[key].kind != "medicine": return "请先备一份可用的医疗包"
			else: medicine = key
		"hire": return _hire(s,key)
		"shift": return _shift(s,key)
		"dismiss":
			if not crew.has(key): return "已离职"
			if key in duty.values(): return "当班期间不能离职"
			s.day.record("离职 · " + crew[key].name)
			if shifts.get(crew[key].role)==key: shifts.erase(crew[key].role)
			crew.erase(key)
		_: return "操作已过期"
	return ""


func _schedule(s,kind: String,q: int,mode: String) -> String:
	if mode not in ["need","all"] or kind not in RECIPES or q not in [1,40,80]: return "无效配给"
	if s.day.day<8: return "第 8 天开放流水线"
	var bench: String = RECIPES[kind].bench
	if level(s,bench)<1: return "尚未建造"
	automation[bench]={"kind":kind,"min_q":q,"mode":mode}
	stopped.erase(bench)
	return ""

## Repeat shifts and lines are deliberately opt-in. Wages are debited first.
## The farmer then allocates real water and a scientist adds finite slots.
func dawn(s) -> void:
	if last_auto>=s.day.day or s.day.hour!=7: return
	last_auto=s.day.day
	stopped.clear()
	for role in ROLES:
		if s.flow.modern or not shifts.has(role): continue
		var err := _shift(s,shifts[role])
		if err!="":
			stopped[role]=err
			s.day.record("%s停班 · %s" % [ROLES[role][0],err])
	if not automation.is_empty():
		var err := run_lines(s)
		if err!="": s.day.record("流水线 · "+err)

func _targets(s,bench: String,rule: Dictionary,retail: Array) -> Array:
	var gates := []
	var kind: String = rule.kind
	var cap := capacity(s,bench)
	var due: int = s.day.day+RECIPES[kind].nights
	for row in s.market.order_short(s,kind):
		if row.due<due: continue
		for j in mini(row.need,cap): gates.append(maxi(int(rule.min_q),int(row.q)))
	if kind=="water":
		for j in clampi(int(s.market.reserve.water)-s.inv.count_kind("water"),0,cap):
			gates.append(int(rule.min_q))
	for row in retail:
		if row.kind!=kind: continue
		for j in mini(row.need,cap): gates.append(maxi(int(rule.min_q),int(row.q)))
	if rule.mode=="all":
		for j in cap: gates.append(int(rule.min_q))
	return gates

func run_lines(s) -> String:
	var err := Workshop._check_time(s.day)
	if err!="": return err
	if not plans.is_empty(): return "有待确认的手动批次"
	if automation.is_empty(): return "请先安排产线"
	var retail: Array = s.market.gap(s)
	var taken := {}
	for bench in STATIONS:
		if not automation.has(bench): continue
		var rule: Dictionary = automation[bench]
		stopped.erase(bench)
		var block := busy(s,bench)
		if block!="":
			stopped[bench]=block
			continue
		var gates := _targets(s,bench,rule,retail)
		if gates.is_empty():
			stopped[bench]="暂无缺口"
			continue
		var material: String = RECIPES[rule.kind].source
		var stockpile: Array = stock(s.inv,[material])
		var ids := []
		var cap := capacity(s,bench)
		for threshold in gates:
			if ids.size()>=cap: break
			for part in stockpile:
				if taken.has(part.id) or part.q<threshold: continue
				ids.append(part.id)
				taken[part.id]=true
				break
		if ids.is_empty():
			stopped[bench]="缺%s ≥ %d 分" % [s.inv.info(material).name,int(gates[0])]
		else:
			plans[bench]={"kind":rule.kind,"ids":ids}
	if plans.is_empty(): return "无可开工批次"
	err=_submit(s)
	if err!="": plans.clear()
	return err
