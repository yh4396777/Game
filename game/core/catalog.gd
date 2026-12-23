extends RefCounted
## 稳定文本键供夜探、主场景与叙事共享。
static func read() -> Dictionary:
	return preload("res://core/content.gd").table("strings")
