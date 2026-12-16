extends RefCounted
## Check text presented by the actual visible tree. Intent, save data and
## signal arguments legitimately contain IDs and must never be sanitized.
static var pattern:RegEx

static func leak(root:Node)->String:
	if not pattern:
		pattern=RegEx.create_from_string(r"(?<![A-Za-z0-9_])(?:[PR]\d{5,}(?:-[A-Z]{2})?|unit_\d+)(?![A-Za-z0-9_])")
	if root is CanvasItem and not root.is_visible_in_tree(): return ""
	if root is Control:
		var parts:=[root.tooltip_text,root.accessibility_name,root.accessibility_description]
		if root is Label or root is Button or root is RichTextLabel: parts.append(root.text)
		for text in parts:
			if not text.is_empty() and pattern.search(text): return str(root.name)+" • "+text
	for child in root.get_children():
		var found:=leak(child)
		if found!="": return found
	return ""
