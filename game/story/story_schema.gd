extends RefCounted
## 只允许查询白名单内的游戏事实。表内不能执行脚本或写入存档。
const FACTS := ["driver_found", "registered", "manifest_read", "ledger_read", "referral", "informed", "boarded"]
const CLUES := ["recognized", "finder", "disc", "lid", "dealer", "number", "water", "meeting", "strike"]
const GROUPS := ["主线", "支线", "人物", "城市"]
const FIELDS := ["id", "title", "views", "group", "art", "scope", "place", "where", "when", "talk", "replaces"]

static func _text(value) -> bool:
	return value is String and not value.strip_edges().is_empty()

static func _line(value, strings: Dictionary) -> String:
	if not _text(value): return ""
	if value.begins_with("@"): value = strings.get(value.substr(1))
	return value if _text(value) else ""

static func _condition(rule, people: Dictionary, places: Dictionary, topics: Dictionary) -> String:
	if not rule is Dictionary: return "条件须为对象"
	for key in rule:
		var id = rule[key]
		if not _text(id): return "条件缺少 ID " + key
		match key:
			"clue":
				if id not in CLUES and not topics.has(id): return "未知线索 " + id
			"visited":
				if not places.has(id): return "未知夜探地点 " + id
			"met":
				if people.get(id) not in ["buyer", "regular", "walk_in", "story"]: return "未知来客 " + id
			"fact":
				if id not in FACTS: return "未知夜探进度 " + id
			_: return "未知条件 " + key
	return ""

static func _talk(talk, people: Dictionary, items: Dictionary, strings: Dictionary) -> String:
	if not talk is Dictionary: return "talk 须为对象"
	if people.get(talk.get("speaker")) not in ["regular", "buyer"]: return "谈话对象须为熟客或普通买家"
	for key in talk:
		if key not in ["speaker", "ask", "reply", "wear", "prefix", "event"]: return "未知谈话字段 " + key
	for key in ["ask", "reply", "prefix"]:
		if key == "prefix" and not talk.has(key): continue
		var text := _line(talk.get(key), strings)
		if text == "" or "{" in text or "}" in text: return "谈话文本无效 " + key
	if talk.has("wear") and "饰品" not in items.get(talk.wear, {}).get("tags", []): return "无效饰品"
	if talk.has("event") and talk.event != "demolition": return "未知城市事件"
	return ""

static func _story(row: Dictionary, people: Dictionary, places: Dictionary, items: Dictionary,
		strings: Dictionary, topics: Dictionary) -> String:
	for key in row:
		if key not in FIELDS: return "未知字段 " + key
	if not _text(row.get("title")) or row.get("group") not in GROUPS: return "检查标题和分组"
	if row.has("scope") and row.scope != "field": return "未知日志范围"
	if row.has("art") and not items.has(row.art): return "未知插图物品"
	if row.has("place") and not places.has(row.place): return "未知定位地点"
	if row.has("where") and (not _text(row.where) or not row.has("place")): return "定位文案缺少地点"
	var rule = row.get("when", {})
	var error := _condition(rule, people, places, topics)
	if error != "": return error
	if row.has("talk"):
		error = _talk(row.talk, people, items, strings)
		if error != "": return error
	elif rule.is_empty(): return "需要触发条件或谈话"
	if not row.get("views") is Array or row.views.is_empty(): return "缺少视角"
	var seen := {}
	for view in row.views:
		if not view is Dictionary or not people.has(view.get("pov")): return "未知视角人物"
		for key in view:
			if key not in ["pov", "text", "when"]: return "未知视角字段 " + key
		if seen.has(view.pov): return "重复视角 " + view.pov
		seen[view.pov] = true
		var body := _line(view.get("text"), strings)
		if body == "": return "缺少视角文本或文本键 " + view.pov
		if "{day}" in body:
			if not rule.has("clue") or rule.clue in ["recognized", "finder", "disc"]: return "{day} 需要带日期的线索"
			body = body.replace("{day}", "")
		if "{" in body or "}" in body: return "未知占位符"
		error = _condition(view.get("when", {}), people, places, topics)
		if error != "": return error
	return ""

static func _check_links(links: Dictionary, errors: PackedStringArray) -> void:
	var done := {}
	for start in links:
		var chain := {}
		var id: String = start
		while links.has(id) and not done.has(id):
			if chain.has(id):
				errors.append("循环引用 " + id)
				break
			chain[id] = true
			id = links[id]
		done.merge(chain)

static func validate(data: Dictionary, cast: Dictionary, strings: Dictionary,
		night: Dictionary, items: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data.get("stories") is Array: return PackedStringArray(["stories 应为数组"])
	var people := {}
	for person in cast.characters: people[person.id] = person.type
	var topics := {}
	var rows := {}
	var pattern := RegEx.create_from_string("^[a-z][a-z0-9_]*\\z")
	for i in data.stories.size():
		var row = data.stories[i]
		if not row is Dictionary or not _text(row.get("id")) or not pattern.search(row.id):
			errors.append("stories[%d] 的 id 无效" % i)
			continue
		if rows.has(row.id) or row.id in CLUES:
			errors.append("剧情 ID 重复或已占用 " + row.id)
			continue
		rows[row.id] = row
		if row.has("talk"): topics[row.id] = true
	var requires := {}
	var replaces := {}
	for row in rows.values():
		var error := _story(row, people, night.places, items, strings, topics)
		if error != "":
			errors.append(row.id + " · " + error)
			continue
		if row.has("replaces"):
			if not rows.has(row.replaces): errors.append("替代目标不存在 " + row.id)
			else: replaces[row.id] = row.replaces
		if row.has("talk") and row.get("when", {}).has("clue"): requires[row.id] = row.when.clue
	_check_links(requires, errors)
	_check_links(replaces, errors)
	return errors
