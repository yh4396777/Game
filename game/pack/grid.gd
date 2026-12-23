extends RefCounted
## Coordinates are occupied cells, never the full bounding rectangle.
## Low two bits turn clockwise. Bit 2 mirrors the source before rotation. The top left of the bounds is (0, 0).


static func cells(shape: String, rot: int = 0) -> Array[Vector2i]:
	var rows := shape.split("/")
	var size := Vector2i(rows[0].length(), rows.size())
	var result: Array[Vector2i] = []
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "1":
				result.append(_rotated(Vector2i(size.x-1-x if rot & 4 else x, y), size, rot))
	return result


static func bounds(shape: String, rot: int = 0) -> Vector2i:
	var rows := shape.split("/")
	var size := Vector2i(rows[0].length(), rows.size())
	return size if rot % 2 == 0 else Vector2i(size.y, size.x)


static func rotate_grip(shape: String, rot: int, grip: Vector2i) -> Vector2i:
	return _rotated(grip, bounds(shape, rot), 1)


static func rotate(rot:int) -> int:
	return (rot & 4) | ((rot+1) % 4)


static func mirror(rot:int) -> int:
	return ((rot ^ 4) & 4) | posmod(-rot,4)


static func orientation(item:Dictionary) -> int:
	return int(item.rot) | (4 if item.get("mirror",false) else 0)


static func _rotated(point: Vector2i, size: Vector2i, rot: int) -> Vector2i:
	match posmod(rot, 4):
		1:
			return Vector2i(size.y - 1 - point.y, point.x)
		2:
			return size - Vector2i.ONE - point
		3:
			return Vector2i(point.y, size.x - 1 - point.x)
	return point


static func check(
	size: Vector2i, taken: Dictionary, offsets: Array[Vector2i], anchor: Vector2i
) -> String:
	if offsets.is_empty():
		return "看不清这件东西的轮廓，先留在原处。"
	var area := Rect2i(Vector2i.ZERO, size)
	for offset in offsets:
		if not area.has_point(anchor + offset):
			return "边上露出来了，往里挪或转个方向。"
	for offset in offsets:
		if taken.has(anchor + offset):
			return "这格已经放了东西，换个位置吧。"
	return ""


## Search all four orientations at the current layout. Never reshuffle other items.
static func first_fit(
	size: Vector2i, taken: Dictionary, shape: String, start_rot: int = 0
) -> Vector3i:
	var seen: Dictionary={}
	for turn in 8:
		var rot := posmod(start_rot + turn, 4) | ((start_rot ^ (turn & 4)) & 4)
		var offsets := cells(shape, rot)
		offsets.sort()
		if seen.has(offsets): continue
		seen[offsets]=true
		var last := size - bounds(shape, rot)
		for y in last.y + 1:
			for x in last.x + 1:
				if check(size, taken, offsets, Vector2i(x, y)).is_empty():
					return Vector3i(x, y, rot)
	return Vector3i(-1, -1, -1)
