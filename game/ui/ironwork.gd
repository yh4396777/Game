extends RefCounted
## 同一块旧铜锁的抛光面与外沿。用原图坐标切出圆周，保留铜锈和擦痕。
const PLATE = preload("res://art/locker.png")
const CENTER := Vector2(572,487)
const GRIP_UV := [Vector2(.602,.477),Vector2(.833,.492),Vector2(.833,.573),Vector2(.602,.581)]

static func disc(c: CanvasItem, center: Vector2, radius: float, tone: Color) -> void:
	var outline := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 64:
		var ray := Vector2.from_angle(i*TAU/64.)
		outline.append(center+ray*radius)
		uv.append((CENTER+ray*210.)/PLATE.get_size())
	c.draw_polygon(outline,PackedColorArray([tone]),uv,PLATE)

static func ring(c: CanvasItem, center: Vector2, radius: float, tone: Color) -> void:
	for half in 2:
		var outline := PackedVector2Array()
		var uv := PackedVector2Array()
		for i in 66:
			var angle := half*PI+(i if i<33 else 65-i)*PI/32.
			var ray := Vector2.from_angle(angle)*(1. if i<33 else .727)
			outline.append(center+ray*radius)
			uv.append((CENTER+ray*210.)/PLATE.get_size())
		c.draw_polygon(outline,PackedColorArray([tone]),uv,PLATE)
