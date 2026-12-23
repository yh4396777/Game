extends RefCounted
## 数据表只解析一次。每个编译器拿独立副本，原稿和存档不共享可写对象。
static var _tables := {}
static var _additions := {}

static func table(id: String) -> Dictionary:
	if not _tables.has(id):
		var data := read_object("res://data/%s.json" % id)
		if id in ["customers", "strings", "stories"]:
			if _additions.is_empty():
				_additions = read_object("res://data/additions.json")
			var error := extend_table(id, data, _additions)
			if not error.is_empty():
				push_error(error)
				return {}
		_tables[id] = data
	return _tables[id].duplicate(true)

static func read_object(path: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("%s:%s %s" % [path, parser.get_error_line(), parser.get_error_message()])
		return {}
	if not parser.data is Dictionary:
		push_error(path + " 顶层须为对象")
		return {}
	return parser.data

## 扩展只追加，首发内容的键、抽签顺序和旧档引用保持稳定。预检复用相同逻辑。
static func extend_table(id: String, data: Dictionary, extra: Dictionary) -> String:
	for key in extra:
		if key not in ["characters", "strings", "stories"]: return "未知扩展字段 " + key
	if id == "strings":
		if not extra.get("strings", {}) is Dictionary: return "strings 须为对象"
		for key in extra.get("strings", {}):
			if data.has(key): return "文本键重复 " + key
			data[key] = extra.strings[key]
	else:
		var field := "characters" if id == "customers" else "stories"
		if not data.get(field) is Array or not extra.get(field, []) is Array: return field + " 须为数组"
		data[field].append_array(extra.get(field, []))
	return ""

static func freeze(value: Variant) -> void:
	if value is Dictionary or value is Array:
		if value.is_read_only(): return
		for child in (value.values() if value is Dictionary else value):
			freeze(child)
		value.make_read_only()
