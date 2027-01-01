extends RefCounted
## 人物定义只在首次使用时索引。抽签读有序分组，剧情、回访和立绘按稳定 ID 查人。
## 排队、成交、回忆等运行时状态只写入各自的会话。

const Content = preload("res://core/content.gd")
const TYPES := ["story", "voice", "regular", "buyer", "walk_in"]
const STORY_IDS := ["tao", "vendor", "dockworker", "dockreturn", "notice", "cen"]
static var _people := {}
static var _customers := {}
static var _pickup_names := {}

static func _load() -> void:
	if not _customers.is_empty(): return
	var data := Content.table("customers")
	var errors := validate(data)
	if not errors.is_empty():
		push_error("customers.json\n" + "\n".join(errors))
		return
	_customers = {"buyers": [], "regulars": {}, "walk_ins": [], "prices": {}, "requests": data.requests}
	for row in data.characters:
		_people[row.id] = row
		match row.type:
			"buyer": _customers.buyers.append(row)
			"regular": _customers.regulars[row.id] = row
			"walk_in": _customers.walk_ins.append(row)
			"story": _customers[row.id] = row
		if row.id == "tao" or row.type in ["buyer", "regular"]:
			_pickup_names[row.name] = row.id
	for row in data.characters:
		var source: Dictionary = _people[row.get("price_like", row.id)]
		if source.has("prices"): _customers.prices[row.id] = source.prices
	Content.freeze(_people)
	Content.freeze(_customers)

static func customers() -> Dictionary:
	_load()
	return _customers

static func has_person(id: String) -> bool:
	_load()
	return _people.has(id)

static func person(id: String) -> Dictionary:
	_load()
	return _people.get(id, {})

static func name_for(id: String) -> String:
	return person(id).get("name", "")

static func face_for(guest: Dictionary) -> String:
	var id: String = guest.get("id", "")
	if id=="rain_return": return "rain"
	if id in ["coast_L","coast_R","coast_T"]: return {"coast_L":"porter","coast_R":"tailor","coast_T":"steward"}[id]
	if guest.get("pickup")=="milo": return "milo"
	if guest.has("pickup"):
		# 老存档中的订单没有顾客 ID，保留陶叔特例并用原名找回其余顾客。
		_load()
		if guest.pickup=="worker": return "dockworker"
		id = "tao" if guest.pickup == "tao" else _pickup_names.get(guest.get("name", ""), id)
	return person(id).get("face", id)

static func _text(value) -> bool:
	return value is String and not value.strip_edges().is_empty()

static func _positive(value) -> bool:
	return (value is float or value is int) and is_finite(value) and value > 0 and value == floor(value)

static func _speech_valid(speech, regular: bool) -> bool:
	if not speech is Dictionary or not _text(speech.get("sold")): return false
	if regular and not _text(speech.get("missed")): return false
	for key in ["ask", "offer", "missed_ask"]:
		if speech.has(key) and not _text(speech[key]): return false
	if not speech.get("requests") is Array or speech.requests.is_empty(): return false
	for line in speech.requests:
		if not _text(line) or line.count("%s") != 1 or line.count("%") != 1: return false
	return true

static func _prices_valid(values) -> bool:
	return values is Array and values.size() == 4 and values.all(_positive) \
		and values[0] <= values[1] and values[2] <= values[3]

## 以整表为单位验证，允许同一批次向后引用，失败时不会更改运行中的人物索引。
static func validate(data: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data.get("characters") is Array:
		return PackedStringArray(["characters 应为人物数组"])
	var requests = data.get("requests")
	for kind in ["water", "cloth", "wood", "screw"]:
		if not requests is Dictionary or not _text(requests.get(kind)):
			errors.append("缺少普通客需求 requests." + kind)
	var items := Content.table("items")
	var seen := {}
	var pickup_names := {}
	var id_pattern := RegEx.create_from_string("^[a-z][a-z0-9_]*\\z")
	for i in data.characters.size():
		var row = data.characters[i]
		if not row is Dictionary or not _text(row.get("id")) or not id_pattern.search(row.id):
			errors.append("characters[%d] 的 id 无效" % i)
			continue
		var id: String = row.id
		if id in ["free", "rain_return"] or id.begins_with("coast_") or id.begins_with("return_"):
			errors.append(id + " 与留货命令或临时来访 ID 冲突")
		if seen.has(id):
			errors.append(id + " 重复的人物 ID")
			continue
		seen[id] = row
		if not _text(row.get("name")) or row.get("type") not in TYPES:
			errors.append(id + " 缺少姓名或人物类型无效")
			continue
		if row.type != "voice" and not _text(row.get("more")):
			errors.append(id + " 缺少 more")
		if row.type == "story" and (not _text(row.get("line")) or id in ["buyers", "regulars", "prices", "requests", "walk_ins"]):
			errors.append(id + " 缺少 line 或占用分组名称")
		if id == "tao" or row.type in ["regular", "buyer"]:
			if pickup_names.has(row.name): errors.append(id + " 取货姓名重复，旧订单无法识别")
			pickup_names[row.name] = id
		if row.type in ["regular", "buyer"] and not _speech_valid(row.get("speech"), row.type == "regular"):
			errors.append(id + " 检查 speech 的回访台词与 %s 商品占位符")
		if row.has("errands"):
			if not row.errands is Dictionary:
				errors.append(id + " 的 errands 应按物品登记")
			else:
				for kind in row.errands:
					var exchange = row.errands[kind]
					if not items.has(kind) or not exchange is Array or exchange.size() != 3 or not exchange.all(_text):
						errors.append(id + " 检查 errands.%s 的物品、开场、追问和答话" % kind)
		if row.type == "regular":
			if not row.get("likes") is Array or row.likes.is_empty() or not row.likes.all(func(k): return items.has(k)):
				errors.append(id + " likes 为空或含未知物品")
			if not _positive(row.get("minimum")) or row.minimum > 100 or not _positive(row.get("budget")) or not _positive(row.get("percent")):
				errors.append(id + " 熟客预算、成色或出价率无效")
		if row.has("interests") and (not row.interests is Array or not row.interests.all(_text)):
			errors.append(id + " interests 应为商品标签数组")
		if row.has("prices") and (row.has("price_like") or not _prices_valid(row.prices)):
			errors.append(id + " prices 为两个正整数区间，且不能与 price_like 共用")
	for id in seen:
		var row: Dictionary = seen[id]
		if row.has("price_like") and not seen.get(row.price_like, {}).has("prices"):
			errors.append(id + " price_like 应引用有 prices 的人物")
		if row.has("face") and not seen.has(row.face):
			errors.append(id + " face 引用未知人物")
	# 开业教学、剧情触发和留货等原有路径使用这些稳定 ID。
	for id in STORY_IDS:
		if seen.get(id, {}).get("type") != "story": errors.append("缺少剧情顾客 " + id)
	if not _text(seen.get("tao", {}).get("again")): errors.append("缺少 tao.again")
	for id in ["bar", "broker", "office", "john", "engineer", "collector"]:
		if seen.get(id, {}).get("type") != "regular": errors.append("缺少原有熟客 " + id)
	for id in ["porter", "tailor", "keeper", "clerk", "baker"]:
		if seen.get(id, {}).get("type") != "buyer": errors.append("缺少情境委托买家 " + id)
	for id in ["first", "coffee_rush", "rain", "unemployed"]:
		if seen.get(id, {}).get("type") != "voice": errors.append("缺少特殊来访者 " + id)
	return errors
