extends RefCounted
## 仅格式化可见文字。旧存档可能把库存号、配件号嵌入产地、流水及日记。
const DEALER:={"fan_a":"南楼客房","fan_b":"南楼洗衣房","player":"旧唱机","radio":"旧磅房","box":"旧港系列"}
static var _serial:RegEx

static func source(origin:String) -> String:
	if origin.begins_with("城南旧货行 · "):
		var from:String=DEALER.get(origin.trim_prefix("城南旧货行 · "),"")
		if from!="": return "城南旧货行 · "+from
	if origin.begins_with("港口配送 · #"): return "港口配送"
	if "P" not in origin and "R" not in origin: return origin
	if not _serial:
		_serial=RegEx.create_from_string(r"(?<![A-Za-z0-9_])(?:P\d{5,}(?:-[A-Z]{2})?|R\d{5,})(?![A-Za-z0-9_])")
	if not _serial.search(origin): return origin
	var lines:=PackedStringArray()
	for line in origin.split("\n"):
		var pieces:=PackedStringArray()
		for part in line.split("·",false):
			var label:=part.strip_edges()
			if "·" in line and _serial.sub(label,"",true).replace("+","").strip_edges()=="": continue
			var matches:=_serial.search_all(label)
			matches.reverse()
			for token in matches:
				var key:=token.get_string()
				# 产地中多余的独立编号不必读出，句子中则保留宾语。
				var name:="配件" if key.begins_with("R") or "-" in key else "原件"
				if label.ends_with("原水 "+key): name=""
				label=label.left(token.get_start())+name+label.substr(token.get_end())
			if label!="": pieces.append(label.strip_edges())
		lines.append(" · ".join(pieces))
	return "\n".join(lines)
