extends RefCounted
## 引擎原文、字库许可与各组件的署名分段排版。保留原始路径、许可名和权利人。
static var _text:=""

static func body()->String:
	if not _text.is_empty(): return _text
	var sections:=PackedStringArray(["雾港杂货铺","Godot Engine\n"+Engine.get_license_text()])
	for pair in [["界面字体","OFL.txt"],["正文字体","Serif-OFL.txt"]]:
		sections.append(pair[0]+"\n"+FileAccess.get_file_as_string("res://fonts/"+pair[1]))
	sections.append("引擎组件与版权归属")
	for entry in Engine.get_copyright_info():
		var block:=PackedStringArray([str(entry.name)])
		for part in entry.parts:
			for owner in part.copyright: block.append("    © "+str(owner))
			block.append("    "+str(part.license))
			for path in part.files: block.append("    "+str(path))
		sections.append("\n".join(block))
	sections.append("组件许可原文")
	var licenses:=Engine.get_license_info()
	for key in licenses: sections.append(str(key)+"\n"+str(licenses[key]))
	_text="\n\n".join(sections).replace("\r\n","\n")
	return _text
