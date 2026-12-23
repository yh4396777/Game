extends SceneTree
## 命令行候选批次。校验器不改当前游戏的数据索引和存档。
const Content = preload("res://core/content.gd")
const Cast = preload("res://core/cast.gd")
const Story = preload("res://story/story_schema.gd")
const Night = preload("res://raid/night_schema.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var data := Content.read_object(args[0] if args.size() else "res://data/additions.json")
	var errors := check(data)
	if not errors.is_empty():
		printerr("\n".join(errors))
		quit(1)
	else:
		print("CONTENT_OK")
		quit(0)

static func check(extra: Dictionary) -> PackedStringArray:
	var tables := {}
	for id in ["customers", "strings", "stories"]:
		var data := Content.read_object("res://data/%s.json" % id)
		var error := Content.extend_table(id, data, extra)
		if error != "": return PackedStringArray([error])
		tables[id] = data
	var places := Content.table("night")
	var items := Content.table("items")
	var errors := Cast.validate(tables.customers)
	var issue := Night.validate(places, items)
	if issue != "": errors.append(issue)
	var trail := Content.table("trail")
	for error in [
		preload("res://raid/trail.gd").validate(trail,items,places.places),
		preload("res://raid/trail_layout.gd").validate(Content.table("sections")),
		preload("res://world/scene_light.gd").validate(Content.table("scene_light"),Content.table("sections"),places.places),
		preload("res://raid/trail_stories.gd").validate(Content.table("trail_stories"),trail,items)
	]:
		if error != "": errors.append(error)
	for key in tables.strings:
		var text = tables.strings[key]
		if key.strip_edges().is_empty() or not text is String or text.strip_edges().is_empty():
			errors.append("空文本或无效键 " + key)
	if errors.is_empty():
		errors.append_array(Story.validate(tables.stories, tables.customers, tables.strings, places, items))
	if errors.is_empty():
		print("%d 个地点 · %d 位人物 · %d 条剧情 · %d 个文本键" % [
			places.places.size(), tables.customers.characters.size(), tables.stories.stories.size(), tables.strings.size()])
	return errors
