extends SceneTree
const Content = preload("res://core/content.gd")
const Chronicle = preload("res://story/chronicle.gd")
const Journal = preload("res://story/journal.gd")
const Session = preload("res://core/session.gd")
const Check = preload("res://tests/content_check.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	for test in [_entries, _record_receipt, _talk, _validation]:
		if test.call() != true: check(false, "aborted " + test.get_method())
	print("Story content: %d passed, %d failed" % [passed, failed])
	quit(int(failed > 0))

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		push_error(label)

func _entries() -> bool:
	var s = Session.new()
	s.new_game(922)
	var book := Journal.new()
	var before := s.dump()
	book.collect(s)
	check(s.dump() == before, "reading does not advance the session")
	var local := Content.table("stories")
	local.stories.clear()
	check(not Content.table("stories").stories.is_empty(), "table copies isolated")
	check(Chronicle.by_id("dock_badge").talk.is_read_only(), "deeply frozen")
	s.harbor.driver_found = true
	check(book.collect(s).any(func(x): return x.title == "食堂的口信"), "old harbor progress")
	s.harbor.registered = true
	var records := book.collect(s)
	check(records.any(func(x): return x.title == "安置点"), "new harbor progress")
	check(not records.any(func(x): return x.title == "食堂的口信"), "superseded entry")
	var story := {"id":"shift", "title":"换班", "group":"支线", "when":{"visited":"depot"},
		"views":[{"pov":"vic","text":"看见了。"}, {"pov":"liang","text":"@story.tao","when":{"met":"porter"}}]}
	var source := Chronicle.compile_stories([story])
	check(Chronicle.entries(s, source).is_empty(), "unvisited")
	s.harbor.visited.depot = 1
	check(Chronicle.entries(s, source)[0].body == "看见了。", "hidden perspective")
	s.trade.memories.porter = {"visits":1}
	check(Chronicle.entries(s, source)[0].body == "看见了。\n\n老梁\n" + s.copy["story.tao"], "second perspective")
	return true

func _disc_entry(s) -> Dictionary:
	for row in Journal.new().collect(s):
		if row.title == "唱片匣": return row
	check(false, "唱片匣手记可读")
	return {"body":"", "place":""}

func _record_receipt() -> bool:
	var s = Session.new()
	s.new_game(821)
	s.flow.stage = "trading"
	s.day.raid = "away"
	s.harbor.area = "depot"
	s.level = 2
	s.feet.x = 562
	var r = s.records
	r.serial = s.inv.add("disc_seat", "bag", 78, "旧磅房")
	r.found.seat = r.serial
	r.custody = "shop"
	r.trip = 2
	r.evidence_on = 1
	r.heard.seatB = true
	r.flags = {"heard":true, "date":true, "seal":true}
	check("旧回条" in r.claim(s, "receipt"), "先在旧磅房拿到回条")
	var row := _disc_entry(s)
	check("旧回条" in row.body and "食堂" not in row.body and row.place == "depot", "回条和重播权不等于食堂邀约")
	r.trip += 1
	check(_disc_entry(s) == row, "另一次出门、路过桌边不等于听过来意")
	r.service(s, "bar")
	check("食堂" not in _disc_entry(s).body, "只重播节目也不补写食堂的来意")
	r.trip += 1
	r.flags.canteen_call = true
	row = _disc_entry(s)
	check("配餐台左边" in row.body and "品质至少 60" not in row.body, "听到配餐台线索，尚无备餐要求")
	s.market.flags.canteen = true
	row = _disc_entry(s)
	check("交一箱" not in row.body and "品质至少 60" not in row.body, "交箱之后不再指路，也不能猜取餐条件")
	r.flags.meal_terms = true
	row = _disc_entry(s)
	check("品质至少 60" in row.body and "下次先把场地留给" not in row.body, "看见收餐条件不代表订下档期")
	r.booked_for = "bar"
	row = _disc_entry(s)
	check("酒吧" in row.body and "品质至少 60" not in row.body, "先约了酒吧，这趟不指去备餐")
	r.booked_for = "rack"
	r.flags.erase("meal_terms")
	r.flags.erase("canteen_call")
	row = _disc_entry(s)
	check("食堂" in row.body and "品质至少 60" in row.body, "约好食堂后能重查备货，不依赖听过哪版提示")
	r.booked_for = ""
	r.flags.rack = true
	r.flags.request = true
	r.flags.meal_terms = true
	var before := s.dump()
	row = _disc_entry(s)
	check("110 G" in row.body and row.body.count("品质至少 60") == 1 and row.place == "", "取过餐后只记店里续单，不再重复旧磅房交货")
	check(_disc_entry(s) == row and s.dump() == before, "重读唱片匣手记不会改约或补写经历")
	r.flags.filled = true
	check("品质至少 60" not in _disc_entry(s).body, "店里交清后不复活旧约")
	return true

func _talk() -> bool:
	for row in Content.table("stories").stories:
		var talk:Dictionary=row.get("talk",{})
		if talk.has("wear"): check(not talk.get("prefix","").strip_edges().is_empty(),row.id+" 先认出佩戴的物件，再提供追问")
	var s = Session.new()
	s.new_game(123)
	var t = s.trade
	t.queue = [t._regular("john", RandomNumberGenerator.new(), false)]
	t.event_driven = true
	t.patience = 30.0
	check(t.start_service() == "", "visiting")
	var uid: String = s.inv.add("memory_ring","bag",90,"test")
	check(uid != "" and s.inv.equip(uid) == "", "wear")
	var guest: Dictionary = t.current()
	Chronicle.greet(guest, s)
	check(not guest.has("topic"), "requires earlier testimony")
	t.clues.memory_ring = 3
	t.greet(s)
	check(t.current().get("topic") == "ring_answer" and not t.clues.has("ring_answer"), "question is not testimony")
	check("戒指" in t.current().line and "戒指" in t.current().ask_label,"recognition and follow-up refer to the same ring")
	t.hear(s.day)
	var log_size: int = s.day.log.size()
	t.hear(s.day)
	check(t.clues.has("ring_answer") and s.day.log.size() == log_size, "idempotent hearing")
	var rows := Chronicle.entries(s)
	check(rows.any(func(x): return x.id == "ring_answer") and not rows.any(func(x): return x.id == "memory_ring"), "one current answer")
	t.clues.water = 4
	check(Chronicle.entries(s).any(func(x): return x.body.begins_with("第 4 日\n\n有人说")), "clue date")
	return true

func _validation() -> bool:
	check(Check.check(Content.read_object("res://data/additions.json")).is_empty(), "installed content")
	var row := {"id":"new_story","title":"新线索","group":"人物","when":{"visited":"ferry"},
		"views":[{"pov":"new_guest", "text":"@test.line"}]}
	var extra := {"characters":[{"id":"new_guest","name":"新客","type":"voice"}],
		"stories":[row],"strings":{"test.line":"先别收船。"}}
	check(Check.check(extra).is_empty(), "same batch references")
	for invalid in [{"id":"dock_badge"}, {"when":{"visited":"none"}}, {"when":{"unknown":"x"}},
			{"when":{"clue":"missing"}}, {"talk":{"speaker":"new_guest","ask":"?","reply":"!"}},
			{"views":[{"pov":"nobody","text":"a"}]}, {"views":[{"pov":"vic","text":"@no"}]},
			{"views":[{"pov":"vic","text":"{day}"}]}, {"replaces":"new_story"}]:
		extra.stories = [row.merged(invalid, true)]
		check(not Check.check(extra).is_empty(), "reject " + str(invalid))
	var talk := {"speaker":"bar","ask":"?","reply":"!"}
	extra.stories = [row.merged({"when":{"clue":"next"}, "talk":talk}, true),
		row.merged({"id":"next","when":{"clue":"new_story"}, "talk":talk}, true)]
	check(not Check.check(extra).is_empty(), "cycle")
	return true
