extends RefCounted
## 故事只记录亲自接触过的物件。看地图、翻日志、重建场景均不触发剧情或发放物品。
const Content = preload("res://core/content.gd")
const KINDS := ["letter","photo","radio","lamp","wheel","bell"]
const PREFIX := "story_"
static var _book := _load()
var read := {}
var _papers: Array[String] = []
# 碰铃次数只供当前画面的猫作出反应，未响的铃和重访都不写入发现记录。
var bell_count := 0

static func fresh_fish(s) -> bool:
	for item in s.inv.items.values():
		if item.loc == "bag" and item.kind == "fish" and s.inv.fresh_factor(item)>0: return true
	return false

static func _load() -> Dictionary:
	var book := Content.table("trail_stories")
	var trail := Content.table("trail")
	var sections := Content.table("sections")
	var error := validate(book, trail, Content.table("items"))
	if error != "":
		push_error("trail_stories.json · " + error)
		return {"arcs":{}, "objects":{}, "near":{}, "needs":{}, "papers":{}}
	book.near = {}
	book.needs = {}
	book.other = {}
	for id in book.objects:
		var obj: Dictionary = book.objects[id]
		obj.x = int(obj.x)
		obj.level = int(sections[obj.segment].base)
		obj.where = trail.segments[obj.segment].name
		obj.arc = ""
		book.near.get_or_add(obj.segment, []).append(id)
	for zone in book.papers:
		var page: Dictionary = book.papers[zone]
		var source: Dictionary = book.objects[page.object]
		source.paper = zone
		page.id = zone
		page.zone = zone
		page.segment = source.segment
	for key in book.arcs:
		var previous := []
		for stage in book.arcs[key].stages:
			for id in stage:
				book.objects[id].arc = key
				book.needs[id] = previous
			previous = stage
		if book.arcs[key].get("choose_last",false):
			book.other[previous[0]]=previous[1]
			book.other[previous[1]]=previous[0]
	Content.freeze(book)
	return book

# 图册只按拾取顺序公开拥有的纸张。地图不读取路线、玩家位置或门闩。
func maps() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in _papers: result.append(_book.papers[id])
	return result

func has_map(zone: String) -> bool:
	return zone in _papers

func map_for(zone: String) -> Dictionary:
	return _book.papers[zone] if has_map(zone) else {}

func map_ids() -> Array[String]:
	return _papers.duplicate()

static func _meets(id: String, found: Dictionary, locks: Dictionary) -> bool:
	if not found.has_all(_book.needs.get(id, [])): return false
	if _book.other.has(id) and found.has(_book.other[id]): return false
	var rule: Dictionary = _book.objects[id].get("when", {})
	# 彩蛋只依赖明确列出的门闩。将来追加捷径，不会让旧进度失效。
	if not locks.has_all(rule.get("latches", [])): return false
	for key in rule.get("finished", []):
		var last:Array=_book.arcs[key].stages.back()
		if _book.arcs[key].get("choose_last",false):
			if not found.has(last[0]) and not found.has(last[1]): return false
		elif not found.has_all(last): return false
	return true

func _ready(s, id: String) -> bool:
	if not _known(s,id): return false
	if not _meets(id, read, s.harbor.trail.opened): return false
	var rule: Dictionary = _book.objects[id].get("when", {})
	return not rule.has("tide") or s.harbor.tide(s.day.day) == rule.tide

func _known(s,id:String)->bool:
	return _book.objects[id].arc!="waybill" or not s.flow.modern or s.pickup.met_milo()

func props(s,segment:="") -> Dictionary:
	var result := {}
	if not s.harbor.roaming or s.harbor.area != "street" or not s.harbor.trail.road.is_empty(): return result
	for id in _book.near.get(s.harbor.trail.at if segment=="" else segment, []):
		if not _known(s,id): continue
		var obj: Dictionary = _book.objects[id]
		var paper: bool = obj.has("paper") and not has_map(obj.paper)
		var done:bool=read.has(id) or (_book.other.has(id) and read.has(_book.other[id]))
		result[PREFIX+id] = {"x":obj.x, "level":obj.level, "kind":obj.kind, "label":obj.label,
			"paper":paper, "done":done and not paper, "ready":paper or (not done and _ready(s,id))}
		if _book.other.has(id) and result[PREFIX+id].ready:
			result[PREFIX+id].confirm=obj.confirm
	return result

func places(s) -> Dictionary:
	var result := {}
	var objects := props(s)
	for id in objects:
		var obj: Dictionary = objects[id]
		result[id] = [obj.x, obj.level, obj.label]
	return result

func bounds(s, key: String, level := -1) -> Rect2:
	var obj: Dictionary = props(s).get(key,{})
	if obj.is_empty(): return Rect2()
	if level == -1: level = obj.level
	return Rect2(obj.x-38, 765-150*level-100, 76, 100)

func _within_reach(s, key: String) -> String:
	if not s.run.active(s) or not s.harbor.roaming or s.harbor.area != "street" or not s.harbor.trail.road.is_empty(): return ""
	if not key.begins_with(PREFIX): return ""
	var id := key.trim_prefix(PREFIX)
	var obj: Dictionary = _book.objects.get(id,{})
	if obj.is_empty() or not _known(s,id) or obj.segment != s.harbor.trail.at or obj.level != s.level or absf(s.feet.x-obj.x)>47: return ""
	return id

# 拿起纸片、坐到放映台前只检查位置。翻到背面、看到片尾才交给 interact 记事。
func preview(s,key:String)->Dictionary:
	var id:=_within_reach(s,key)
	if id=="" or _book.objects[id].arc!="waybill": return {}
	var obj:Dictionary=_book.objects[id]
	var done:bool=read.has(id)
	var ready:=done or _ready(s,id)
	return {"done":done,"ready":ready,"hint":"" if ready else obj.before,"label":obj.label}

## 同一张票只记实际交给哪一边。预览后可以先走，回到现场再选。
func confirm(s,key:String) -> String:
	var id:=_within_reach(s,key)
	if id=="carbon_leaf": return s.water_book.move_reel(s)
	if not _book.other.has(id) or read.has(id) or not _ready(s,id): return ""
	read[id]=true
	return _book.objects[id].line

func interact(s, key: String) -> String:
	var id:=_within_reach(s,key)
	if id=="": return ""
	var obj:Dictionary=_book.objects[id]
	if _book.other.has(id) and read.has(_book.other[id]): return obj.closed
	if id == "cat":
		bell_count += 1
		if fresh_fish(s):
			if read.has(id): return obj.fish_after
			if not _ready(s,id): return obj.fish_before
	# 纸图夹在物件外侧，未解开故事条件时也可取走。
	var pickup := ""
	if obj.has("paper") and not has_map(obj.paper):
		_papers.append(obj.paper)
		pickup = "收下《%s》\n" % _book.papers[obj.paper].title
	if read.has(id):
		if obj.arc=="waybill" and s.flow.modern:
			var later:String=s.water_book.revisit(s,id)
			if later!="": return pickup+later
		return pickup + obj.get("after", obj.line)
	if not _ready(s,id): return pickup + obj.before
	if _book.other.has(id): return obj.preview
	if id=="carbon_leaf" and not s.water_book.reveal(s): return ""
	read[id] = true
	return pickup + obj.line

func entries(_s) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for key in _book.arcs:
		var arc: Dictionary = _book.arcs[key]
		var notes := PackedStringArray()
		var hints := PackedStringArray()
		var next := ""
		for stage in arc.stages:
			for id in stage:
				var obj: Dictionary = _book.objects[id]
				if read.has(id): notes.append(obj.line)
				elif _book.other.has(id) and read.has(_book.other[id]): continue
				else:
					hints.append(obj.where + "　" + obj.label)
					if next == "": next = obj.segment
			if not hints.is_empty(): break
		if notes.is_empty(): continue
		if not hints.is_empty() and not arc.get("choose_last",false):
			notes.append("还得去看看\n" + "\n".join(hints))
		rows.append({"id":"trail_" + key, "title":arc.title, "group":arc.get("group","支线"), "art":arc.art,
			"place":"", "where":"", "body":"\n\n".join(notes), "segment":next})
	var scraps := PackedStringArray()
	var secrets := PackedStringArray()
	for id in _book.objects:
		if not read.has(id): continue
		var obj: Dictionary = _book.objects[id]
		if obj.arc != "": continue
		var note: String = obj.where + "\n" + obj.line
		if obj.has("when"): secrets.append(note)
		else: scraps.append(note)
	if not scraps.is_empty():
		rows.append({"id":"trail_scraps","title":"街边拾记","group":"城市","place":"","art":"","where":"","body":"\n\n".join(scraps)})
	if not secrets.is_empty():
		rows.append({"id":"trail_secrets","title":"雾里的小秘密","group":"城市","place":"","art":"","where":"","body":"\n\n".join(secrets)})
	return rows

func dump() -> Dictionary:
	return read.duplicate()

func restore(data: Variant, seen: Dictionary, opened: Dictionary, papers: Variant) -> bool:
	if not data is Dictionary or not papers is Array: return false
	var collected: Array[String] = []
	for zone in papers:
		if not zone is String or not _book.papers.has(zone) or zone in collected: return false
		if not seen.has(_book.papers[zone].segment): return false
		collected.append(zone)
	for id in data:
		if not _book.objects.has(id) or not data[id] is bool or not data[id]: return false
		if not seen.has(_book.objects[id].segment) or not _meets(id,data,opened): return false
	# 潮位只在初次发现时判断，涨潮后仍保留已经看到的记录。
	read = data.duplicate()
	bell_count = 0
	_papers = collected
	return true

static func _text(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()

static func validate(book: Dictionary, trail: Dictionary, items: Dictionary) -> String:
	if not book.get("arcs") is Dictionary or not book.get("objects") is Dictionary: return "缺少 arcs 或 objects"
	if not trail.get("segments") is Dictionary or not trail.get("connections") is Array: return "缺少街道地段或通道"
	var taken := {}
	var locks := {}
	for id in trail.segments:
		var row: Dictionary = trail.segments[id]
		taken[id] = [245,1405]
		for key in ["box","door"]:
			if row.has(key): taken[id].append(row[key])
	if taken.has("shop"): taken.shop.append_array([304,428,585,677,815,1040,1325])
	for edge in trail.connections:
		if edge.has("latch"): locks[edge.latch] = true
		taken[edge.a].append(edge.ax)
		taken[edge.b].append(edge.bx)
	var assigned := {}
	var choices := {}
	for key in book.arcs:
		var arc: Variant = book.arcs[key]
		if not arc is Dictionary or not _text(arc.get("title")) or not items.has(arc.get("art")): return "检查支线名称和插图 " + key
		if not arc.get("stages") is Array or arc.stages.is_empty(): return "缺少剧情阶段 " + key
		if not arc.get("choose_last",false) is bool: return "结局选择格式有误 " + key
		for i in arc.stages.size():
			var stage: Variant = arc.stages[i]
			if not stage is Array or stage.is_empty(): return "空阶段 " + key
			for id in stage:
				if not book.objects.has(id) or assigned.has(id): return "物件不存在或重复分配 " + str(id)
				assigned[id] = i
		if arc.get("choose_last",false):
			if arc.stages.size()<2 or arc.stages.back().size()!=2: return "末段需要两处互斥去向 " + key
			for id in arc.stages.back(): choices[id]=true
	for id in book.objects:
		var obj: Variant = book.objects[id]
		if not _text(id) or not id.is_valid_ascii_identifier() or not obj is Dictionary or not taken.has(obj.get("segment")): return "无效物件或地段 " + str(id)
		if obj.get("kind") not in KINDS or not _text(obj.get("label")) or not _text(obj.get("line")): return "检查物件、操作与文案 " + id
		if obj.has("after") and not _text(obj.after): return "重访文案无效 " + id
		if choices.has(id):
			for field in ["preview","confirm","closed","after"]:
				if not _text(obj.get(field)): return "缺少选择或后果 " + id
		elif obj.has("preview") or obj.has("confirm") or obj.has("closed"):
			return "只有互斥结局可以要求确认 " + id
		if id == "cat" and (not _text(obj.get("fish_before")) or not _text(obj.get("fish_after"))): return "缺少花猫闻到鱼的回应"
		if (assigned.get(id,0) > 0 or obj.has("when")) and not _text(obj.get("before")): return "缺少提前到达文案 " + id
		if not (obj.get("x") is int or obj.get("x") is float) or obj.x < 245 or obj.x > 1405 or int(obj.x)!=obj.x: return "无效脚点 " + id
		for point in taken[obj.segment]:
			if absf(point-obj.x) <= 94: return "脚点重叠 " + id
		taken[obj.segment].append(obj.x)
		if not obj.has("when"): continue
		if assigned.has(id) or not obj.when is Dictionary or obj.when.is_empty(): return "附加条件只用于独立彩蛋 " + id
		for condition in obj.when:
			var rule: Variant = obj.when[condition]
			match condition:
				"latches":
					if not rule is Array or rule.is_empty() or not locks.has_all(rule): return "未知门闩 " + id
				"tide":
					if rule not in ["low","east","west"]: return "未知潮位 " + id
				"finished":
					if not rule is Array or rule.is_empty() or not book.arcs.has_all(rule): return "未知前置支线 " + id
				_: return "未知彩蛋条件 " + condition
	if not book.get("papers") is Dictionary: return "缺少纸图表 papers"
	for zone in book.papers:
		var page: Variant = book.papers[zone]
		if not page is Dictionary or not book.objects.has(page.get("object")): return "纸图来源无效 " + zone
		if choices.has(page.object): return "纸图不能夹在互斥去向上 " + zone
		var segment: String = book.objects[page.object].segment
		if segment == "shop" or trail.segments[segment].zone != zone: return "纸图须放在对应街区且不能放在铺门 " + zone
		for field in ["title","source","motif","note"]:
			if not _text(page.get(field)): return "纸图缺少 %s · %s" % [field,zone]
	return ""
