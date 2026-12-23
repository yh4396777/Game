extends RefCounted
## 每段谈话和日志共用一个稳定 ID。只有 Trade.hear 会写入交谈所得的线索。
const Content = preload("res://core/content.gd")
const Cast = preload("res://core/cast.gd")
const Schema = preload("res://story/story_schema.gd")
static var _index := {}

static func index() -> Dictionary:
	if _index.is_empty():
		var data := Content.table("stories")
		var errors := Schema.validate(data, Content.table("customers"), Content.table("strings"),
			Content.table("night"), Content.table("items"))
		if errors:
			push_error("stories.json\n" + "\n".join(errors))
			return {}
		_index = compile_stories(data.stories)
	return _index

static func compile_stories(stories: Array) -> Dictionary:
	var result := {"entries": {}, "talks": {}}
	for entry in stories:
		result.entries[entry.id] = entry
		if entry.has("talk"):
			var who: String = entry.talk.speaker
			if not result.talks.has(who): result.talks[who] = []
			result.talks[who].append(entry)
	Content.freeze(result)
	return result

static func by_id(id: String) -> Dictionary:
	return index().get("entries", {}).get(id, {})

static func matches(s, when: Dictionary) -> bool:
	if when.has("visited") and not s.harbor.visited.has(when.visited): return false
	if when.has("fact") and not s.harbor.get(when.fact): return false
	if when.has("met") and s.trade.memories.get(when.met, {}).get("visits", 0) < 1: return false
	if when.has("clue") and not s.trade.clues.has(when.clue): return false
	return true

static func _text(s, text: String) -> String:
	return s.copy[text.substr(1)] if text.begins_with("@") else text

static func greet(guest: Dictionary, s) -> void:
	if guest.story or guest.seller or guest.get("topic", "") != "": return
	for key in ["purpose", "pickup", "street_pick", "bench_return", "concert", "keepsake", "lead", "lead_return"]:
		if guest.has(key): return
	for entry in index().get("talks", {}).get(guest.id, []):
		if s.trade.clues.has(entry.id) or not matches(s, entry.get("when", {})): continue
		var talk: Dictionary = entry.talk
		if talk.has("event") and not s.market.flags.get("city_events", {}).has(talk.event): continue
		if talk.has("wear") and not s.inv.equipped.values().any(
			func(uid): return s.inv.items.get(uid, {}).get("kind") == talk.wear): continue
		guest.line = _text(s, talk.get("prefix", "")) + guest.line
		guest.ask_label = _text(s, talk.ask)
		guest.more = _text(s, talk.reply)
		guest.topic = entry.id
		return

## 由已经保存的事实推导可读视角。重读不推进剧情，后续证词可替代上一条。
static func entries(s, source: Dictionary = {}) -> Array[Dictionary]:
	var library := index() if source.is_empty() else source
	var visible := {}
	var hidden := {}
	for row in library.get("entries", {}).values():
		if row.has("talk") and not s.trade.clues.has(row.id): continue
		if not matches(s, row.get("when", {})): continue
		var parts := PackedStringArray()
		for view in row.views:
			if not matches(s, view.get("when", {})): continue
			var text := _text(s, view.text)
			if "{day}" in text:
				text = text.replace("{day}", str(int(s.trade.clues[row.when.clue])))
			if view.pov != "vic": text = Cast.name_for(view.pov) + "\n" + text
			parts.append(text)
		if parts.is_empty(): continue
		if row.has("replaces"): hidden[row.replaces] = true
		visible[row.id] = {"id": row.id, "field": row.get("scope") == "field", "title": row.title, "body": "\n\n".join(parts),
			"group": row.group, "place": row.get("place", ""), "art": row.get("art", ""),
			"where": row.get("where", "")}
	for id in hidden: visible.erase(id)
	var result: Array[Dictionary] = []
	result.assign(visible.values())
	return result
