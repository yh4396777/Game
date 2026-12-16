extends RefCounted
## One instance, one location. An unfinished trip additionally reserves its
## original footprint so even a full or rearranged container can take it back.

const Grid = preload("res://pack/grid.gd")
const LIMIT := 65000
const OWN := ["bag", "kitchen", "shelf", "store"]
const SIZES := {
	"lathe": Vector2i(6, 4),
	"counterfeit": Vector2i(6, 4),
	"barter": Vector2i(6, 4),
	"circuit": Vector2i(6, 4),
	"relay": Vector2i(6, 4),
	"vault": Vector2i(6, 4),

	"bag": Vector2i(8, 6), "kitchen": Vector2i(6, 4),
	"shelf": Vector2i(6, 3), "store": Vector2i(12, 8),
	"tools": Vector2i(6, 4), "fridge": Vector2i(6, 4), "tank": Vector2i(6, 4),
	"closet": Vector2i(6, 4), "locker": Vector2i(6, 4), "relief": Vector2i(6, 4),
	"cold": Vector2i(6, 4), "office": Vector2i(6, 4), "galley": Vector2i(6, 4),
	"unload": Vector2i(6, 4), "sealed": Vector2i(6, 4), "manifest": Vector2i(6, 4),
	"shipment": Vector2i(6, 4), "trunk": Vector2i(6, 4), "shore": Vector2i(6, 4),
	"freight": Vector2i(6, 4)
}

var items: Dictionary = {}
var built := false
var shelves := 3
var store_pages := 1
var extra_slots := 0
var _serial := 0
var _returns: Dictionary = {}
var _catalog: Dictionary


func _init() -> void:
	_catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	for entry: Dictionary in _catalog.values():
		entry.grams = int(entry.grams)
		entry.price = int(entry.price)


func init_stock() -> void:
	items.clear()
	_returns.clear()
	_serial = 0
	built = false
	shelves = 3
	store_pages = 1
	extra_slots = 0
	for index in 2:
		add("meal", "kitchen", 35, "开店储备")
		add("water", "kitchen", 35, "开店储备")
		add("screw", "tools", 36 + index, "公寓工具箱")
		add("wood", "tools", 42 + index, "公寓工具箱")
		add("meal", "fridge", 38 + index, "公寓冰箱")
	add("metal", "tools", 40, "公寓工具箱")
	add("raw", "tank", 65, "公寓水箱")
	add("cloth", "closet", 45, "公寓衣柜")
	add("cup", "closet", 32, "公寓衣柜")
	add("clue", "locker", 33, "公寓铁柜")
	add("meal", "relief", 29, "首周救济")
	add("water", "relief", 30, "首周救济")


func info(kind: String) -> Dictionary:
	return _catalog.get(kind, {}).duplicate(true)


func dimensions(loc: String) -> Vector2i:
	if loc == "store":
		return Vector2i(12, 8 * store_pages) if built else Vector2i.ZERO
	if loc == "shelf":
		return Vector2i(6, shelves)
	if loc == "bag" and extra_slots > 0:
		return Vector2i(8, 7)
	return SIZES.get(loc, Vector2i.ZERO)


func capacity(loc: String) -> int:
	if loc == "bag":
		return 48 + extra_slots
	var size := dimensions(loc)
	return size.x * size.y


func list_at(loc: String) -> Array:
	var found := []
	for item: Dictionary in items.values():
		if item.loc == loc:
			found.append(item.duplicate())
	return found


func owned() -> Array:
	var found := []
	for item: Dictionary in items.values():
		if item.loc in OWN:
			found.append(item.duplicate())
	return found


func count_kind(kind: String) -> int:
	var total := 0
	for item: Dictionary in items.values():
		if item.loc in OWN and item.kind == kind and item.get("order", "") == "":
			total += 1
	return total


## Catalogue mass is the complete model including its factory fittings.
static func mass(base:int, item:Dictionary) -> int:
	var d=item.get("device",{})
	if not d is Dictionary or d.is_empty() or not d.get("parts") is Dictionary: return base
	var slots=preload("res://shop/device.gd").SLOTS.get(d.get("model"),[])
	for slot in slots:
		if not d.parts.has(slot):
			base-=int({"tone":120,"swing":180,"plug":25,"board":140,"speaker":170,"knob":32}.get(slot,0))
	return maxi(1,base)

func grams_of(item:Dictionary) -> int:
	return mass(_catalog[item.kind].grams,item)

func weight() -> int:
	var grams := 0
	for item: Dictionary in items.values():
		if item.loc == "bag":
			grams += grams_of(item)
	return grams


func occupied(loc: String, except_id: String = "", include_returns: bool = false) -> Dictionary:
	var taken := {}
	for item: Dictionary in items.values():
		if item.id == except_id:
			continue
		if item.loc == loc:
			_stamp(taken, item, [item.x, item.y, item.rot])
		elif include_returns and item.home == loc and _returns.has(item.id):
			_stamp(taken, item, _returns[item.id])
	return taken


func _stamp(taken: Dictionary, item: Dictionary, pos: Array) -> void:
	for offset in Grid.cells(_catalog[item.kind].shape, pos[2]):
		taken[Vector2i(pos[0], pos[1]) + offset] = item.id


func _access(kind: String, loc: String, id: String) -> String:
	if not _catalog.has(kind):
		return "物品资料缺失"
	if not SIZES.has(loc):
		return "找不到这个容器"
	if loc == "store" and not built:
		return "请先在地下室建仓"
	if not id.is_empty():
		var item: Dictionary = items[id]
		if item.loc not in OWN and loc != "bag" and loc != item.loc:
			return "外出搜到的物品只能带进随身包"
		if item.loc in OWN and loc not in OWN and loc != item.home:
			return "仅本趟新物可退回原容器"
		if item.home != "" and loc != "bag" and loc != item.home:
			return "请先撤离，再卸入店内"
		if item.loc == loc:
			return ""
	if loc == "bag":
		var excess := weight() + mass(_catalog[kind].grams,items.get(id,{})) - LIMIT
		if excess > 0:
			return "超出 %d 克" % excess
	return ""


## Preview and commit share the same checks.
func placement_error(id: String, loc: String, x: int, y: int, rot: int) -> String:
	if not items.has(id):
		return "物品已移走"
	var kind: String = items[id].kind
	var reason := _access(kind, loc, id)
	if reason != "":
		return reason
	return _layout_error(kind,loc,Vector2i(x,y),rot,occupied(loc,id,true))


func _layout_error(kind: String, loc: String, at: Vector2i, rot: int, taken: Dictionary) -> String:
	var shape: String = _catalog[kind].shape
	var offsets := Grid.cells(shape, rot)
	if loc == "store" and at.y >= 0 and at.y % 8 + Grid.bounds(shape, rot).y > 8:
		return "物品不能跨仓页摆放"
	if loc == "bag" and extra_slots:
		for cell in offsets:
			if at.y + cell.y == 6 and at.x + cell.x >= extra_slots:
				return "这里没有临时格位"
	var error := Grid.check(dimensions(loc), taken, offsets, at)
	if error != "" and loc not in OWN:
		for offset in offsets:
			var other: String = taken.get(at + offset, "")
			if _returns.has(other):
				return "这格为本趟已取走的物品预留"
	return error


## Exchange top-left anchors in one commit. Never move or duplicate a
## pre-trip item into a field container or displace a reserved return slot.
func swap(id: String, other: String, rot: int, commit := true) -> String:
	if id == other or not items.has(id) or not items.has(other):
		return "请选择两件不同的物品"
	var a: Dictionary = items[id]
	var b: Dictionary = items[other]
	if a.loc != b.loc:
		if a.loc not in OWN or b.loc not in OWN or a.home != "" or b.home != "":
			return "本趟新货只能取走或退回，不能跨箱交换"
		var extra := 0
		if a.loc == "bag": extra = grams_of(b) - grams_of(a)
		if b.loc == "bag": extra = grams_of(a) - grams_of(b)
		if weight() + extra > LIMIT: return "交换后超出 %d 克" % (weight()+extra-LIMIT)
	var taken := {}
	for loc: String in [a.loc,b.loc]:
		if taken.has(loc): continue
		taken[loc] = occupied(loc,id,true)
		for point in taken[loc].keys():
			if taken[loc][point] == other: taken[loc].erase(point)
	var dest_a := Vector2i(b.x,b.y)
	var dest_b := Vector2i(a.x,a.y)
	var reason := _layout_error(a.kind,b.loc,dest_a,rot,taken[b.loc])
	if reason != "": return reason
	_stamp(taken[b.loc],a,[dest_a.x,dest_a.y,rot])
	reason = _layout_error(b.kind,a.loc,dest_b,b.rot,taken[a.loc])
	if reason != "": return "原位放不下" + str(_catalog[b.kind].name)
	if commit:
		var old: String = a.loc
		a.merge({"loc":b.loc,"x":dest_a.x,"y":dest_a.y,"rot":posmod(rot,4)},true)
		b.merge({"loc":old,"x":dest_b.x,"y":dest_b.y},true)
	return ""


func _find_slot(kind: String, loc: String, id: String, rot: int) -> Vector3i:
	if _returns.has(id) and items[id].home == loc:
		var slot: Array = _returns[id]
		return Vector3i(slot[0], slot[1], slot[2])
	var taken := occupied(loc, id, true)
	if loc == "bag" and extra_slots:
		for x in range(extra_slots, 8):
			taken[Vector2i(x, 6)] = ""
	if loc == "store" and built:
		# Page numbers are encoded in y so expansion never moves an existing piece.
		for page in store_pages:
			var local := {}
			for cell: Vector2i in taken:
				if cell.y >> 3 == page:
					local[Vector2i(cell.x, cell.y % 8)] = taken[cell]
			var pos := Grid.first_fit(SIZES.store, local, _catalog[kind].shape, rot)
			if pos.x >= 0:
				return Vector3i(pos.x, pos.y + page * 8, pos.z)
		return Vector3i(-1, -1, -1)
	return Grid.first_fit(dimensions(loc), taken, _catalog[kind].shape, rot)


func _no_space(loc: String, kind: String, id: String) -> String:
	var available := capacity(loc) - occupied(loc, id, true).size()
	var container := "背包" if loc == "bag" else "容器"
	if available < Grid.cells(_catalog[kind].shape).size():
		return "%s空间不足，剩余 %d 格" % [container, available]
	return "%s空格不连通，请先整理物品" % container


func room_for(kind: String, loc: String) -> String:
	var reason := _access(kind, loc, "")
	if reason != "":
		return reason
	return _no_space(loc, kind, "") if _find_slot(kind, loc, "", 0).x < 0 else ""


## Reserve an identity for a bulky object received directly on a work mat.
func issued(id: String) -> bool:
	var n:=id.trim_prefix("P").to_int()
	return n>0 and n<=_serial and id=="P%05d"%n


func issue() -> String:
	_serial += 1
	return "P%05d" % _serial


func add(kind: String, loc: String, q: int, origin: String) -> String:
	if q < 1 or q > 100 or _access(kind, loc, "") != "":
		return ""
	var pos := _find_slot(kind, loc, "", 0)
	if pos.x < 0:
		return ""
	var id := issue()
	items[id] = {
		"id": id, "kind": kind, "loc": loc, "x": pos.x, "y": pos.y,
		"rot": pos.z, "q": q, "origin": origin, "home": ""
	}
	return id


func remove(id: String) -> void:
	items.erase(id)
	_returns.erase(id)


## Put aside an irrigation allocation without reissuing a second instance ID
## when the player changes their mind.
func reclaim(entry: Dictionary) -> bool:
	if items.has(entry.id) or entry.home != "" or entry.loc not in OWN:
		return false
	for loc in [entry.loc, "kitchen", "shelf", "store", "bag"]:
		if loc=="bag":
			if weight()+grams_of(entry)>LIMIT: continue
		elif _access(entry.kind, loc, "") != "":
			continue
		var pos := _find_slot(entry.kind, loc, "", int(entry.rot))
		if pos.x < 0:
			continue
		var copy := entry.duplicate()
		copy.merge({"x": pos.x, "y": pos.y, "rot": pos.z, "loc": loc, "q": int(entry.q)}, true)
		items[entry.id] = copy
		return true
	return false


func move(id: String, loc: String, x: int = -1, y: int = -1, rot: int = 0) -> String:
	if not items.has(id):
		return "物品已移走"
	var item: Dictionary = items[id]
	if x == -1 and y == -1:
		var access := _access(item.kind, loc, id)
		if access != "":
			return access
		var slot := _find_slot(item.kind, loc, id, rot)
		if slot.x < 0:
			return _no_space(loc, item.kind, id)
		x = slot.x
		y = slot.y
		rot = slot.z
	var reason := placement_error(id, loc, x, y, rot)
	if reason != "":
		return reason
	if item.loc not in OWN and loc == "bag":
		_returns[id] = [item.x, item.y, item.rot]
		item.home = item.loc
	elif loc == item.home:
		_returns.erase(id)
		item.home = ""
	item.loc = loc
	item.x = x
	item.y = y
	item.rot = posmod(rot, 4)
	return ""


func finish_run(success: bool) -> void:
	for id: String in _returns:
		var item: Dictionary = items[id]
		if not success:
			var slot: Array = _returns[id]
			item.loc = item.home
			item.x = slot[0]
			item.y = slot[1]
			item.rot = slot[2]
		item.home = ""
	_returns.clear()


## Only call at home, after the trip's original footprints have been released.
## A blocked item remains visible in its temporary slot until the player makes room.
func unload_extra() -> void:
	if not extra_slots or not _returns.is_empty():
		return
	var previous := extra_slots
	extra_slots = 0
	var blocked := false
	for item in list_at("bag"):
		if item.y + Grid.bounds(_catalog[item.kind].shape, item.rot).y <= 6:
			continue
		var placed := false
		for dest in ["bag", "shelf", "kitchen", "store"]:
			if move(item.id, dest) == "":
				placed = true
				break
		if not placed:
			blocked = true
	if blocked:
		extra_slots = previous


func dump() -> Dictionary:
	return {
		"items": items.duplicate(true), "returns": _returns.duplicate(true),
		"serial": _serial, "built": built, "shelves": shelves,
		"store_pages": store_pages, "extra_slots": extra_slots
	}


## JSON reads all numbers as floats. Validate the entire snapshot, including
## occupied return slots, before replacing an active game.
func restore(data: Dictionary) -> bool:
	if not (data.get("items") is Dictionary and data.get("returns") is Dictionary):
		return false
	if not data.get("built") is bool or not _whole(data.get("serial")):
		return false
	var sizes := SIZES.duplicate()
	var shelf_rows = data.get("shelves", 3)
	var pages = data.get("store_pages", 1)
	var extra = data.get("extra_slots", 0)
	if not _whole(shelf_rows) or shelf_rows < 3 or shelf_rows > 6:
		return false
	if not _whole(pages) or pages < 1 or pages > 268435455 or (not data.built and pages != 1):
		return false
	if not _whole(extra) or extra < 0 or extra > 3:
		return false
	sizes.store = Vector2i(12, 8 * int(pages))
	sizes.shelf = Vector2i(6, int(shelf_rows))
	if extra > 0:
		sizes.bag = Vector2i(8, 7)
	var serial := int(data.serial)
	var restored: Dictionary = data.items.duplicate(true)
	var returns: Dictionary = data.returns.duplicate(true)
	var taken := {}
	for loc: String in SIZES:
		taken[loc] = {}
	if extra > 0:
		for x in range(int(extra), 8):
			taken.bag[Vector2i(x, 6)] = ""
	var grams := 0
	var pending := 0
	for id: Variant in restored:
		if not id is String or not restored[id] is Dictionary:
			return false
		var item: Dictionary = restored[id]
		var number := int(String(id).trim_prefix("P"))
		if number < 1 or number > serial or id != "P%05d" % number or item.get("id") != id:
			return false
		if not _catalog.has(item.get("kind")) or not SIZES.has(item.get("loc")):
			return false
		if not item.get("origin") is String or not item.get("home") is String:
			return false
		if not data.built and item.loc == "store":
			return false
		for key in ["x", "y", "rot", "q"]:
			if not _whole(item.get(key)):
				return false
			item[key] = int(item[key])
		if not item.get("order","") is String: return false
		if item.has("cost"):
			if not _whole(item.cost) or item.cost<0: return false
			item.cost=int(item.cost)
		if item.has("loops"):
			if item.kind!="echo" or not _whole(item.loops) or item.loops<0 or item.loops>5: return false
			item.loops=int(item.loops)
		if item.q < 1 or item.q > 100:
			return false
		if not _check_slot(sizes, taken, item, item.loc, [item.x, item.y, item.rot]):
			return false
		if item.loc == "bag":
			grams += grams_of(item)
		if item.home != "":
			if item.loc != "bag" or item.home in OWN or not SIZES.has(item.home):
				return false
			if not returns.get(id) is Array or returns[id].size() != 3:
				return false
			var slot: Array = returns[id]
			for index in 3:
				if not _whole(slot[index]):
					return false
				slot[index] = int(slot[index])
			if not _check_slot(sizes, taken, item, item.home, slot):
				return false
			pending += 1
	if grams > LIMIT or pending != returns.size() or serial < 0:
		return false
	items = restored
	_returns = returns
	_serial = serial
	built = data.built
	shelves = int(shelf_rows)
	store_pages = int(pages)
	extra_slots = int(extra)
	return true


func _whole(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and int(value) == value


func _check_slot(sizes: Dictionary, taken: Dictionary, item: Dictionary, loc: String, slot: Array) -> bool:
	if slot[2] < 0 or slot[2] > 3:
		return false
	var offsets := Grid.cells(_catalog[item.kind].shape, slot[2])
	if loc == "store" and slot[1] % 8 + Grid.bounds(_catalog[item.kind].shape, slot[2]).y > 8:
		return false
	if Grid.check(sizes[loc], taken[loc], offsets, Vector2i(slot[0], slot[1])) != "":
		return false
	_stamp(taken[loc], item, slot)
	return true
