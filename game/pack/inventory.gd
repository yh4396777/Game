extends RefCounted
## One instance, one location. Field loot remembers its original position
## without reserving an empty footprint while the player is away.

const Grid = preload("res://pack/grid.gd")
const Consumables = preload("res://pack/consumables.gd")
const Field = preload("res://raid/field_stock.gd")
const Gear = preload("res://pack/field_gear.gd")
var field := Field.new()
const BAGS:=[
	["旧挎包",5,4,25000,0],["帆布背包",6,5,35000,180],["登山包",7,6,48000,430],
	["远行包",8,7,65000,780],["港务背架",9,8,80000,1350],["旧式大包",8,6,65000,0]
]
const SLOTS:=["头部","躯干","手套","脚部","饰品一","饰品二","饰品三","饰品四","武器","背包"]
const WEARABLE:={"cap":0,"raincoat":1,"gloves":2,"boots":3,"compass":4,"shades":4,"custom":4,"patch":4,"chime":4,"watch":4,"receiver":4,"slug_pistol":8,"fire_axe":8,
	"old_lcd":4,"dock_badge":4,"pocket_radio":4,"memory_ring":4,"company_pin":4}
const PROTECTED:=["open_plate","shades","brass","ledger","clue","old_map","lab_record"]
const STACKS:={"pellet":30,"card":10,"document":20}
var bag_tier:=-1
var equipped:Dictionary={}
var opening_kit:=false
var held:=""
var window_layout:Dictionary={}
var LIMIT:int:
	get: return limit()
const OWN := ["bag", "kitchen", "shelf", "store"]
const SALES_BIN:="kitchen"
const CabinetSpec=preload("res://shop/facility_catalog.gd")
var _cabinets:Dictionary={}
var _bin_order:Array=[SALES_BIN]
var _disabled_bins:Array=[]
# 夜探箱子与其地面共用 Field.ROOMS，避免添加可搜索点时漏掉库存或读档尺寸。
static var SIZES := _sizes()

static func _sizes() -> Dictionary:
	var sizes := {
		"opening_box": Vector2i(6, 4), "freight": Vector2i(6, 4),
		"sound_archive": Vector2i(2, 1),
		"bag": Vector2i(8, 6), "kitchen": Vector2i(6, 4),
		"shelf": Vector2i(6, 3), "store": Vector2i(12, 8)
	}
	for room in Field.BOX_IDS: sizes[room] = Field.BOX_SIZE
	sizes.make_read_only()
	return sizes

var items: Dictionary = {}
var built := false
var shelves := 3
var store_pages := 1
var extra_slots := 0
var _serial := 0
var _returns: Dictionary = {}
var _catalog: Dictionary


func _init() -> void:
	_catalog = preload("res://core/content.gd").table("items")
	Consumables.build_catalog(_catalog)
	for entry: Dictionary in _catalog.values():
		entry.grams = int(entry.grams)
		entry.price = int(entry.price)


func init_stock() -> void:
	field=Field.new()
	bag_tier=-1
	equipped.clear()
	held=""
	window_layout.clear()
	_cabinets.clear()
	_bin_order=[SALES_BIN]
	_disabled_bins.clear()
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


static func _unit_id(id) -> bool:
	if not id is String or not id.begins_with("unit_"): return false
	var number:=str(id).trim_prefix("unit_").to_int()
	return number>0 and number<=100000000 and id=="unit_%d"%number


## Detached inputs have an address even if their original cabinet has since
## been put away. Live goods must always use is_owned_location instead.
static func owned_address(loc) -> bool:
	return loc in OWN or _unit_id(loc)


func is_owned_location(loc) -> bool:
	return loc in OWN or (_cabinets.has(loc) and _cabinets[loc].level>=0)


func is_bin(id:String) -> bool:
	return id==SALES_BIN or (_cabinets.has(id) and _cabinets[id].level>=0)


func _read_cabinets(units:Dictionary,out:Dictionary,saved:bool) -> bool:
	for id in units:
		var unit=units[id]
		if not unit is Dictionary: return false
		if saved and not unit.has_all(["plan","tier","name"]): return false
		var plan=unit.get("plan","")
		if plan not in CabinetSpec.STORAGE:
			if saved: return false
			continue
		if not _unit_id(id) or not _whole(unit.get("level")) or not _whole(unit.get("x")): return false
		if unit.level < -1 or unit.level>4 or unit.x<0 or unit.x>1600: return false
		var tier=unit.get("tier",1)
		if not _whole(tier) or tier<1 or tier>3 or not unit.get("name","") is String: return false
		out[id]={"level":int(unit.level),"x":int(unit.x),"name":unit.get("name",""),"tier":int(tier),"plan":plan}
	return true


static func cabinet_size(plan:String,tier:int) -> Vector2i:
	if plan=="locker": return Vector2i(7+tier,6)
	if plan in CabinetSpec.COLD: return Vector2i(3+tier,4)
	return Vector2i(5+tier,4)

static func _bin_size(unit:Dictionary) -> Vector2i:
	return cabinet_size(unit.plan,unit.tier)

static func _accepts(unit:Dictionary,kind:String) -> bool:
	if unit.get("plan") not in CabinetSpec.COLD: return true
	var base:=kind.get_slice("@",0)
	if base in Consumables.NIGHTS or base in Consumables.WATER: return true
	if base in ["bottle","flask","empty_bottle","empty_can","empty_tall","empty_beef","empty_jug"]: return true
	if unit.tier>=2 and (base in Consumables.DRINKS or base in Consumables.FOOD): return true
	return unit.tier>=3 and base in ["grape_seed","grain_seed","leaf_seed"]

func sync_cabinets(units:Dictionary) -> bool:
	var fresh:={}
	if not _read_cabinets(units,fresh,false): return false
	for item in items.values():
		if not _unit_id(item.loc): continue
		if not fresh.has(item.loc) or fresh[item.loc].level<0: return false
		var bounds:=Grid.bounds(_catalog[item.kind].shape,Grid.orientation(item))
		var size:=_bin_size(fresh[item.loc])
		if item.x+bounds.x>size.x or item.y+bounds.y>size.y: return false
	for id in _cabinets:
		if not fresh.has(id): window_layout.erase(id+"_name")
	_cabinets=fresh
	_bin_order=_bin_order.filter(func(id):return id==SALES_BIN or fresh.has(id))
	_disabled_bins=_disabled_bins.filter(func(id):return id in _bin_order)
	for id in fresh:
		if id not in _bin_order: _bin_order.append(id)
	return true


func bin_enabled(id:String) -> bool:
	return is_bin(id) and id not in _disabled_bins


func set_bin_enabled(id:String,enabled:bool) -> void:
	if not is_bin(id): return
	if enabled: _disabled_bins.erase(id)
	elif id not in _disabled_bins: _disabled_bins.append(id)


func sale_locations(include_disabled:=false) -> Array:
	var result:=["bag","shelf"]
	for id in _bin_order:
		if id!=SALES_BIN and (_cabinets[id].level!=1 or _cabinets[id].x>=820): continue
		if include_disabled or bin_enabled(id): result.append(id)
	return result


func shift_bin(id:String,delta:int,include_disabled:=false) -> void:
	var visible:=sale_locations(include_disabled).slice(2)
	var index:=visible.find(id)
	if index<0 or index+delta<0 or index+delta>=visible.size(): return
	var other:String=visible[index+delta]
	var left:=_bin_order.find(id)
	var right:=_bin_order.find(other)
	_bin_order[left]=other
	_bin_order[right]=id


func sellable(item:Dictionary) -> bool:
	if item.kind in ["archive_reel","lullaby"]: return false
	if item.get("loc","") not in sale_locations() or item.get("home","")!="": return false
	if item.kind in PROTECTED or item.kind=="disc_seat" or item.id in equipped.values(): return false
	return fresh_factor(item)>0


func liquid(item:Dictionary) -> String:
	return item.get("liquid","")


func proof_floor(item:Dictionary) -> float:
	return Consumables.proof_floor(item)


func fresh_factor(item:Dictionary) -> float:
	return Consumables.factor(item)


func base_value(item:Dictionary) -> float:
	return Consumables.base_value(item,_catalog[item.kind].price)


func limit() -> int:
	return BAGS[bag_tier][3]


func starter_bag() -> String:
	return _resize_bag(0)


func bag_offer() -> Dictionary:
	if bag_tier==4: return {}
	var offer:Array=BAGS[3 if bag_tier==-1 else bag_tier+1]
	return {"name":offer[0],"price":offer[4],"kg":int(offer[3]/1000.0)}


func upgrade_bag() -> String:
	if bag_tier==4: return "已经是最大的背包"
	return _resize_bag(3 if bag_tier==-1 else bag_tier+1)


func _resize_bag(tier:int) -> String:
	if weight()>int(BAGS[tier][3]): return "超过新包负重"
	var before:=bag_tier
	bag_tier=tier
	var error:=tidy("bag",true)
	if error!="": bag_tier=before
	return error


## Commit a new layout only once every real item fits. Locked anchors never move.
func tidy(loc:String,keep_anchors:=false) -> String:
	var plan:={}
	var stock:=list_at(loc)
	var groups:={}
	var singles:=[]
	for entry in stock:
		var slot:=Vector2i(entry.x,entry.y)
		if not groups.has(slot):
			groups[slot]=[]
			singles.append(entry)
		groups[slot].append(entry.id)
	stock=singles
	var taken:={}
	for id in _returns:
		if field.departed and Field.is_box(loc): continue
		if items[id].home==loc: _stamp(taken,items[id],_returns[id])
	if loc=="bag" and extra_slots:
		for x in range(extra_slots,dimensions(loc).x):
			taken[Vector2i(x,dimensions(loc).y-1)]=""
	stock.sort_custom(func(a,b):return Grid.cells(_catalog[a.kind].shape).size()>Grid.cells(_catalog[b.kind].shape).size())
	for item in stock:
		if groups[Vector2i(item.x,item.y)].any(func(uid):return items[uid].get("lock",false)):
			var anchor:=Vector2i(item.x,item.y)
			if _layout_error(item.kind,loc,anchor,Grid.orientation(item),taken)!="": return "锁住的%s摆不开，先解锁再整理。"%info(item.kind).name
			_stamp(taken,item,[item.x,item.y,Grid.orientation(item)])
			plan[item.id]=item
	for item in stock:
		if plan.has(item.id): continue
		var turn:=Grid.orientation(item)
		if not keep_anchors or _layout_error(item.kind,loc,Vector2i(item.x,item.y),turn,taken)!="":
			var pos:=_free_slot(item.kind,loc,turn,taken)
			if pos.x<0: return "还是放不下，东西都留在原处。"
			_set_pose(item,pos.x,pos.y,pos.z)
		_stamp(taken,item,[item.x,item.y,Grid.orientation(item)])
		plan[item.id]=item
	for id in plan:
		var previous:Dictionary=items[id]
		for uid in groups[Vector2i(previous.x,previous.y)]:
			_set_pose(items[uid],plan[id].x,plan[id].y,Grid.orientation(plan[id]))
	return ""


func _set_pose(item:Dictionary,x:int,y:int,turn:int) -> void:
	item.merge({"x":x,"y":y,"rot":posmod(turn,4)},true)
	if turn & 4: item.mirror=true
	else: item.erase("mirror")


func dimensions(loc: String) -> Vector2i:
	if Field.ground(loc): return Field.GROUND_SIZE
	if _cabinets.has(loc) and is_bin(loc): return _bin_size(_cabinets[loc])
	if loc == "store":
		return Vector2i(12, 8 * store_pages) if built else Vector2i.ZERO
	if loc == "shelf":
		return Vector2i(6, shelves)
	if loc == "bag":
		return Vector2i(BAGS[bag_tier][1],int(BAGS[bag_tier][2])+int(extra_slots>0))
	return SIZES.get(loc, Vector2i.ZERO)


func capacity(loc: String) -> int:
	if loc == "bag":
		return int(BAGS[bag_tier][1])*int(BAGS[bag_tier][2])+extra_slots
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
		if is_owned_location(item.loc):
			found.append(item.duplicate())
	return found


## 只把仍随身的本趟新物计入带回统计，包括已穿上的原件。
func pending_loot() -> Array:
	var found := []
	for id in _returns:
		found.append(items[id].duplicate())
	return found


func count_kind(kind: String) -> int:
	var total := 0
	for item: Dictionary in items.values():
		if is_owned_location(item.loc) and item.kind == kind and item.get("order", "") == "":
			total += 1
	return total


## Catalogue mass is the complete model including its factory fittings.
static func mass(base:int, item:Dictionary) -> int:
	if item.has("ml"): return item.tare+item.ml
	if item.has("battery"): base+=30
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
			_stamp(taken, item, [item.x, item.y, Grid.orientation(item)])
		elif include_returns and item.home == loc and _returns.has(item.id):
			if field.departed and Field.is_box(loc): continue
			_stamp(taken, item, _returns[item.id])
	return taken


func _stamp(taken: Dictionary, item: Dictionary, pos: Array) -> void:
	for offset in Grid.cells(_catalog[item.kind].shape, pos[2]):
		taken[Vector2i(pos[0], pos[1]) + offset] = item.id


func _access(kind: String, loc: String, id: String) -> String:
	if loc=="sound_archive" and kind!="archive_reel": return "放映台只放原带。"
	if kind=="lullaby" and Field.is_box(loc): return "这是素秋寄存的带子。"
	if kind=="archive_reel" and Field.is_box(loc): return "原带得放回声音馆的放映台。"
	if field.concealed(id): return "还没摸清这件东西。"
	if not _catalog.has(kind):
		return "认不出这件货，先留在原处。"
	if _cabinets.has(loc) and not _accepts(_cabinets[loc],kind):
		if id=="" or items[id].loc!=loc:
			var name:String=_catalog[kind].name
			if kind in ["grape_seed","grain_seed","leaf_seed"]: return name+"要用三级冷柜。"
			if kind in Consumables.FOOD or kind in Consumables.DRINKS: return name+"要用二级以上的冷柜。"
			return name+"放普通储物柜里就好。"
	if not SIZES.has(loc) and not Field.ground(loc) and not is_bin(loc):
		return "原来的箱柜找不到了，换个地方放。"
	if loc == "store" and not built:
		return "地下室还没建仓库。"
	if not id.is_empty():
		var item: Dictionary = items[id]
		if item.loc=="worn": return "得先把它卸下来。"
		if field.departed and item.loc!=loc:
			if is_owned_location(item.loc) and is_owned_location(loc): return "回店后再整理柜子。"
			if field.can_stash(item.loc,loc): return ""
		if not is_owned_location(item.loc) and loc != "bag" and loc != item.loc:
			return "想带走就先装进背包。"
		if is_owned_location(item.loc) and not is_owned_location(loc) and loc != item.home:
			return "只能放回拿走它的地方。"
		if item.home != "" and loc != "bag" and loc != item.home:
			return "先带回店里，再放进柜子。"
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
		return "这件已经挪走了。"
	var kind: String = items[id].kind
	var reason := _access(kind, loc, id)
	if reason != "":
		return reason
	return _layout_error(kind,loc,Vector2i(x,y),rot,occupied(loc,id,true))


func _layout_error(kind: String, loc: String, at: Vector2i, rot: int, taken: Dictionary) -> String:
	var shape: String = _catalog[kind].shape
	var offsets := Grid.cells(shape, rot)
	if loc == "store" and at.y >= 0 and at.y % 8 + Grid.bounds(shape, rot).y > 8:
		return "这一页摆不开，往上挪或翻到下一页。"
	if loc == "bag" and extra_slots:
		for cell in offsets:
			if at.y + cell.y == dimensions("bag").y-1 and at.x + cell.x >= extra_slots:
				return "加出来的口袋没这么宽，往左挪挪。"
	var error := Grid.check(dimensions(loc), taken, offsets, at)
	if error != "" and not is_owned_location(loc):
		for offset in offsets:
			var other: String = taken.get(at + offset, "")
			if _returns.has(other):
				return "这格得空着，留给原来的东西放回来。"
	return error


## Exchange top-left anchors in one commit, including both return addresses.
func swap(id: String, other: String, rot: int, commit := true) -> String:
	if field.concealed(id) or field.concealed(other): return "还没摸清这件东西。"
	if id == other or not items.has(id) or not items.has(other):
		return "再挑一件来交换吧。"
	var a: Dictionary = items[id]
	var b: Dictionary = items[other]
	if stack(id).size()>1 or stack(other).size()>1: return "先把这一叠拆开再交换。"
	if a.loc=="worn" or b.loc=="worn": return "得先把它卸下来。"
	if a.loc != b.loc:
		if field.departed:
			if not field.can_stash(a.loc,b.loc) and not field.can_stash(b.loc,a.loc):
				return "只能拿背包里的东西和眼前这箱交换。"
		elif not is_owned_location(a.loc) or not is_owned_location(b.loc) or a.home != "" or b.home != "":
			return "这件货只能装包或放回原箱。"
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
	reason = _layout_error(b.kind,a.loc,dest_b,Grid.orientation(b),taken[a.loc])
	if reason != "": return "原位放不下" + str(_catalog[b.kind].name)
	if commit:
		var old: String = a.loc
		if field.departed:
			field.crossing(a,b.loc,Grid.orientation(a),_returns)
			field.crossing(b,old,Grid.orientation(b),_returns)
		a.loc=b.loc
		_set_pose(a,dest_a.x,dest_a.y,rot)
		b.merge({"loc":old,"x":dest_b.x,"y":dest_b.y},true)
		_clear_hand()
	return ""


func _find_slot(kind: String, loc: String, id: String, rot: int) -> Vector3i:
	if _returns.has(id) and items[id].home == loc:
		var slot: Array = _returns[id]
		if _layout_error(kind,loc,Vector2i(slot[0],slot[1]),slot[2],occupied(loc,id,true))=="":
			return Vector3i(slot[0], slot[1], slot[2])
	var taken := occupied(loc, id, true)
	return _free_slot(kind,loc,rot,taken)


func _free_slot(kind:String,loc:String,rot:int,taken:Dictionary) -> Vector3i:
	if loc == "bag" and extra_slots:
		for x in range(extra_slots, dimensions("bag").x):
			taken[Vector2i(x, dimensions("bag").y-1)] = ""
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
		return container + "空间不足"
	return "%s里的空位太散，先挪出一整块" % container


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


func add(kind: String, loc: String, q: int, origin: String, orientation:=0) -> String:
	# A fill variant can only originate from an actual transfer.
	if "@" in kind: return ""
	if field.state(kind)!="": return ""
	if q < 1 or q > 100 or _access(kind, loc, "") != "":
		return ""
	var pos := _find_slot(kind, loc, "", orientation)
	if pos.x < 0:
		return ""
	return _create_item(kind,loc,q,origin,pos)


func _create_item(kind:String,loc:String,q:int,origin:String,pos:Vector3i) -> String:
	var id := issue()
	field.mark(kind,id,"world")
	items[id] = {
		"id": id, "kind": kind, "loc": loc, "x": pos.x, "y": pos.y,
		"rot": pos.z % 4, "q": q, "origin": origin, "home": ""
	}
	if pos.z & 4: items[id].mirror=true
	if Gear.Mods.OPTIONS.has(kind): items[id].tune=""
	Consumables.fresh(items[id])
	return id


func remove(id: String) -> void:
	if items.get(id,{}).get("loc")=="worn": return
	if items.has(id):
		field.removed(items[id])
		if opening_kit and items[id].kind=="open_plate": field.mark("open_plate",id,"installed")
	items.erase(id)
	_returns.erase(id)
	if held==id: held=""


## Put aside an irrigation allocation without reissuing a second instance ID
## when the player changes their mind.
func reclaim(entry: Dictionary) -> bool:
	var key:=Field.original(entry.kind)
	if key!="" and (field.state(key)!="released" or field.originals[key].id!=entry.id): return false
	if items.has(entry.id) or entry.home != "" or not owned_address(entry.loc):
		return false
	for loc in [entry.loc, "kitchen", "shelf", "store", "bag"]:
		if loc=="bag":
			if weight()+grams_of(entry)>LIMIT: continue
		elif _access(entry.kind, loc, "") != "":
			continue
		var pos := _find_slot(entry.kind, loc, "", Grid.orientation(entry))
		if pos.x < 0:
			continue
		var copy := entry.duplicate()
		_set_pose(copy,pos.x,pos.y,pos.z)
		copy.merge({"loc":loc,"q":int(entry.q)},true)
		items[entry.id] = copy
		field.mark(entry.kind,entry.id,"world")
		return true
	return false


func move(id: String, loc: String, x: int = -1, y: int = -1, rot: int = -1) -> String:
	if not items.has(id):
		return "这件已经挪走了。"
	var item: Dictionary = items[id]
	if rot<0: rot=Grid.orientation(item)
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
	if field.departed and (Field.is_box(item.loc) or Field.is_box(loc)):
		field.crossing(item,loc,Grid.orientation(item),_returns)
	elif not is_owned_location(item.loc) and loc == "bag":
		_returns[id] = [item.x, item.y, Grid.orientation(item)]
		item.home = item.loc
	elif loc == item.home:
		_returns.erase(id)
		item.home = ""
	item.loc = loc
	_set_pose(item,x,y,rot)
	_clear_hand()
	return ""


## 只允许当晚新捡的普通货落到箱旁。保留来源，捡回来仍按原实物结算。
## 预警和撞上时都验一次，不能因此解锁玩家手动跨箱挪货。
func spill_find(id:String,room:String,commit:=false) -> bool:
	const Landed=preload("res://shop/landed_goods.gd")
	if not field.departed or not Field.is_box(room) or Field.ground(room): return false
	if not _returns.has(id) or field.protected.has(id) or held==id or discard_error([id])!="": return false
	var item:Dictionary=items[id]
	var source:Array=field.sources.get(id,[])
	if source.size()!=4 or source[0]!=item.home or item.home in [Landed.BERTH,Landed.PRINT_BIN]: return false
	if item.kind not in Landed.CORE and item.kind not in Consumables.FOOD and item.kind not in Consumables.WATER: return false
	if Field.original(item.kind)!="" or item.has("cost") or item.has("landed_from") or item.has("inlay") or item.has("battery"): return false
	if item.get("personal",false) or item.get("marked",false) or item.get("lock",false): return false
	if item.get("order","")!="" or item.get("order_tags",[]): return false
	if extra_slots and item.y+Grid.bounds(info(item.kind).shape,item.rot).y>=dimensions("bag").y: return false
	var dest:=Field.GROUND+room
	var pos:=_find_slot(item.kind,dest,id,Grid.orientation(item))
	if pos.x<0: return false
	if commit:
		_returns.erase(id)
		item.home=""
		item.loc=dest
		_set_pose(item,pos.x,pos.y,pos.z)
	return true


func finish_run(success: bool) -> void:
	var loose:=[] if success else field.separate_cells(self)
	for id: String in _returns:
		var item: Dictionary = items[id]
		if not success:
			var dest:String=item.home
			var pos:=_find_slot(item.kind,dest,id,Grid.orientation(item))
			if pos.x<0:
				dest=Field.GROUND+Field.room(dest)
				pos=_find_slot(item.kind,dest,id,Grid.orientation(item))
			if pos.x>=0:
				if item.loc=="worn": equipped.erase(SLOTS[item.x])
				if dest==item.home: field.set_aside(dest,id)
				item.loc=dest
				_set_pose(item,pos.x,pos.y,pos.z)
		item.home = ""
	# New devices leave first so their slots are free for the owner's cells.
	for row in loose:
		var cell:Dictionary=row.cell
		var dest:String=row.home if row.home!="" else "bag"
		cell.loc=dest
		cell.home=""
		var pose:=Vector3i(-1,-1,-1)
		if not row.pos.is_empty():
			var p:Array=row.pos
			if _layout_error(cell.kind,dest,Vector2i(p[0],p[1]),p[2],occupied(dest))=="":
				pose=Vector3i(p[0],p[1],p[2])
		if pose.x<0: pose=_find_slot(cell.kind,dest,"",0)
		if pose.x<0:
			dest=Field.GROUND+Field.room(dest)
			pose=_find_slot(cell.kind,dest,"",0)
		cell.loc=dest
		_set_pose(cell,pose.x,pose.y,pose.z)
		items[cell.id]=cell
		if dest==row.home: field.set_aside(dest,cell.id)
	field.finish()
	_returns.clear()
	_clear_hand()


## Only call at home, after the trip's original footprints have been released.
## A blocked item remains visible in its temporary slot until the player makes room.
func unload_extra() -> void:
	if not extra_slots or not _returns.is_empty():
		return
	var previous := extra_slots
	extra_slots = 0
	var blocked := false
	for item in list_at("bag"):
		if item.y + Grid.bounds(_catalog[item.kind].shape, item.rot).y <= dimensions("bag").y:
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


## A stack is a set of compatible one-cell UIDs at one anchor. Each unit
## retains its origin, purchase history and order reference, even when split.
func stack(id:String) -> Array:
	var item:Dictionary=items.get(id,{})
	if item.is_empty(): return []
	if not STACKS.has(item.kind): return [id]
	var result:=[]
	for other:Dictionary in items.values():
		if item.kind==other.kind and item.loc==other.loc and item.x==other.x and item.y==other.y:
			result.append(other.id)
	return result


func merge_stack(id:String,target:String,commit:=true) -> String:
	var a:Dictionary=items.get(id,{})
	var b:Dictionary=items.get(target,{})
	if a.is_empty() or b.is_empty() or id==target or a.kind!=b.kind or not STACKS.has(a.kind): return "这两件叠不到一起。"
	if a.home!="" or b.home!="" or not is_owned_location(b.loc) or not is_owned_location(a.loc): return "先把物品带回店里"
	var reason:=_access(a.kind,b.loc,id)
	if reason!="": return reason
	var group:=stack(target)
	if group.size()>=int(STACKS[b.kind]) or group.has(id): return "这一叠已满"
	for uid in group:
		if not _stack_match(a,items[uid]): return "品相或标记不同，得分开放。"
	if commit:
		a.loc=b.loc
		_set_pose(a,b.x,b.y,Grid.orientation(b))
		_clear_hand()
	return ""


func split_stack(id:String) -> String:
	if stack(id).size()<2: return "只剩一件"
	return move(id,items[id].loc)


## Crafting also records cost as a basis for profit. Never label that basis
## as the price of a purchase. Older workshop water has no material field.
static func acquired_price(item:Dictionary) -> int:
	if STACKS.has(item.get("kind","")) or item.has("material") or item.has("device"): return -1
	if str(item.get("origin","")).begins_with("供水台 · 原水 "): return -1
	if not item.has("cost") or item.cost<=0: return -1
	return int(item.cost)


func purchase_price(id:String) -> int:
	return acquired_price(items.get(id,{}))


## Different marks may not share one pile. Plan all resulting piles before
## changing coordinates, so a full second cabinet cannot leave a partial edit.
func separate_mark(ids:Array) -> String:
	var plan:={}
	var seen:={}
	var spaces:={}
	for id in ids:
		if not items.has(id) or not STACKS.has(items[id].kind): continue
		var item:Dictionary=items[id]
		var group:=stack(id)
		if not is_owned_location(item.loc) or group.size()<2 or seen.has(group.front()): continue
		seen[group.front()]=true
		var subset:=group.filter(func(member):return ids.has(member))
		if subset.size()==group.size(): continue
		if not spaces.has(item.loc): spaces[item.loc]=occupied(item.loc,"",true)
		var pos:=_free_slot(item.kind,item.loc,Grid.orientation(item),spaces[item.loc])
		if pos.x<0: return "单独做记号得先腾个位置，把这件分出来。"
		_stamp(spaces[item.loc],item,[pos.x,pos.y,pos.z])
		for member in subset: plan[member]=pos
	for id in plan:
		var pos:Vector3i=plan[id]
		_set_pose(items[id],pos.x,pos.y,pos.z)
	return ""


func set_mark(ids:Array,flag:String,enabled:bool) -> String:
	if flag not in ["marked","personal","lock"]: return "换个记号吧。"
	var changed:=ids.filter(func(id):return items.has(id) and items[id].get(flag,false)!=enabled)
	var reason:=separate_mark(changed)
	if reason!="": return reason
	for id in ids:
		if not items.has(id) or items[id].loc=="worn": continue
		if enabled: items[id][flag]=true
		else: items[id].erase(flag)
	return ""


# 重命名只改显示名称，厨房编号始终固定。
func bin_name(id:String=SALES_BIN) -> String:
	var label=window_layout.get(id+"_name","")
	if label is String and not label.is_empty() and label.length()<=8: return label
	if id==SALES_BIN: return "副柜"
	var base:String=_cabinets.get(id,{}).get("name","")
	return base if not base.is_empty() else "副柜 "+id.trim_prefix("unit_")


func rename_bin(label:String,id:String=SALES_BIN) -> void:
	if not is_bin(id): return
	var title:=label.strip_edges().replace("\n","").replace("\r","").left(8)
	if title=="": window_layout.erase(id+"_name")
	else: window_layout[id+"_name"]=title


func can_restock(s,source:String) -> bool:
	if s==null or s.inv!=self or s.flow.stage!="trading" or s.away(): return false
	if not s.flow.report.is_empty() or not s.ending.is_empty(): return false
	if s.level==1 and s.feet.x<=820: return false
	if not s.flow.floor_open(s,s.level): return false
	if source=="bag": return true
	if _cabinets.has(source):
		var unit:Dictionary=_cabinets[source]
		return (unit.level!=1 or unit.x>=820) and s.facilities.near(s,source)
	return source=="store" and built and s.level==0 and absf(s.feet.x-534)<=48


func stockable(item:Dictionary) -> bool:
	return fresh_factor(item)>0 and item.get("home","")=="" and item.get("order","")=="" and not item.get("personal",false) and item.kind not in PROTECTED and "剧情" not in _catalog[item.kind].tags


## Traverse the player's cabinet order exactly once, grouping destinations
## without relying on the stability of a sort.
func restock_bins(kind:String) -> Array:
	if not _catalog.has(kind): return []
	var groups:=[[],[],[],[]]
	var primary:String=_catalog[kind].tags[0]
	for loc in sale_locations().slice(2):
		var unit:Dictionary=_cabinets.get(loc,{})
		if unit.get("plan")=="cold_case" or not _accepts(unit,kind): continue
		var priority:=3
		for other in items.values():
			if other.loc!=loc: continue
			if other.kind==kind:
				priority=0
				break
			priority=mini(priority,1 if _catalog[other.kind].tags[0]==primary else 2)
		groups[priority].append(loc)
	return groups[0]+groups[1]+groups[2]+groups[3]


func _stock_slot(item:Dictionary,loc:String) -> Vector3i:
	if STACKS.has(item.kind):
		for unit in items.values():
			if unit.loc!=loc or unit.kind!=item.kind or unit.q!=item.q: continue
			var group:=stack(unit.id)
			if group.size()>=int(STACKS[item.kind]): continue
			if group.all(func(uid):return _stack_match(item,items[uid])):
				return Vector3i(unit.x,unit.y,Grid.orientation(unit))
	return _find_slot(item.kind,loc,item.get("id",""),Grid.orientation(item))


func _stack_match(a:Dictionary,b:Dictionary) -> bool:
	for tag in ["q","personal","marked","order","order_tags","state","lock"]:
		if a.get(tag)!=b.get(tag): return false
	return true


func add_restock(kind:String,q:int,origin:String,orientation:=0) -> String:
	if "@" in kind or not _catalog.has(kind) or field.state(kind)!="" or q<1 or q>100: return ""
	var item:={"kind":kind,"q":q,"rot":orientation%4}
	if orientation & 4: item.mirror=true
	if not stockable(item): return ""
	for loc in restock_bins(kind):
		var pos:=_stock_slot(item,loc)
		if pos.x>=0: return _create_item(kind,loc,q,origin,pos)
	return ""


func _restock_item(item:Dictionary) -> String:
	for loc in restock_bins(item.kind):
		if _access(item.kind,loc,item.id)!="": continue
		var pos:=_stock_slot(item,loc)
		if pos.x<0: continue
		item.loc=loc
		_set_pose(item,pos.x,pos.y,pos.z)
		_clear_hand()
		return ""
	return "售货柜空间不够，先腾个位置。"


func transfer(ids:Array,dest:String,restock:=false,s=null,source:="") -> Dictionary:
	var moved:=0
	var reason:=""
	var seen:={}
	if restock and (dest!=SALES_BIN or not can_restock(s,source)):
		return {"moved":0,"remaining":ids.size(),"reason":"到柜台外的储物柜或仓库旁取货。"}
	for id in ids:
		if seen.has(id): continue
		seen[id]=true
		if not items.has(id):
			reason="有件货已经挪走了。"
			continue
		var a:Dictionary=items[id]
		if restock and (a.loc!=source or not stockable(a)):
			if reason=="":
				if a.loc!=source: reason="有件货已经挪走了。"
				elif fresh_factor(a)<=0: reason="变质的货不能上柜。"
				elif a.get("personal",false): reason="自留的东西没上柜。"
				elif a.get("order","")!="": reason="给客人留的货没上柜。"
				else: reason="有些东西还要用，留在原处了。"
			continue
		if restock:
			var error:=_restock_item(a)
			if error=="": moved+=1
			elif reason=="": reason=error
			continue
		if a.loc==dest: continue
		var result:="不能补货"
		if STACKS.has(a.kind):
			for target in list_at(dest):
				result=merge_stack(id,target.id)
				if result=="": break
		if result!="": result=move(id,dest)
		if result=="": moved+=1
		elif reason=="": reason=result
	return {"moved":moved,"remaining":seen.size()-moved,"reason":reason}


func _clear_hand() -> void:
	if held!="" and items.get(held,{}).get("loc")!="bag": held=""


func hold(id:String) -> String:
	if id!="" and items.get(id,{}).get("loc")!="bag": return "先把它装进背包。"
	if id!="" and equipped.has("武器"):
		var reason:=unequip("武器")
		if reason!="": return reason
	held="" if held==id else id
	return ""


func _valid_slot(kind:String,index:int) -> bool:
	var permitted:int=WEARABLE.get(kind,-1)
	return permitted>=0 and (index==permitted or (permitted==4 and index in [5,6,7]))


func wear_slot(kind:String,index:=-1) -> int:
	if index<0:
		index=WEARABLE.get(kind,-1)
		if index==4:
			for slot in range(4,8):
				if not equipped.has(SLOTS[slot]):
					index=slot
					break
	return index if _valid_slot(kind,index) else -1


func equip(id:String,index:=-1) -> String:
	var item:Dictionary=items.get(id,{})
	if item.get("loc")!="bag": return "穿戴前先装进背包。"
	if not field.can_wear(item): return "先把这件带回店里。"
	index=wear_slot(item.kind,index)
	if index<0:
		var slot:=wear_slot(item.kind)
		if slot<0: return "这件东西穿戴不了。"
		return "试试放在「%s」。"%SLOTS[slot]
	var key:String=SLOTS[index]
	var prev:Dictionary=items.get(equipped.get(key,""),{})
	if opening_kit and prev.get("kind","")=="shades": return "出门还得戴着它。"
	var reason:=_return_gear(prev,id)
	if reason!="": return reason
	item.loc="worn"
	_set_pose(item,index,0,0)
	equipped[key]=id
	if key=="武器": held=""
	_clear_hand()
	return ""


func _return_gear(prev:Dictionary,except_id:String) -> String:
	if prev.is_empty(): return ""
	var excess:=weight()+grams_of(prev)-(grams_of(items[except_id]) if except_id!="" else 0)-limit()
	if excess>0: return "放回%s后，背包会超出 %d 克。"%[info(prev.kind).name,excess]
	var pose:=_free_slot(prev.kind,"bag",Grid.orientation(prev),occupied("bag",except_id))
	if pose.x<0: return "背包放不下%s，先腾个位置。"%info(prev.kind).name
	prev.loc="bag"
	_set_pose(prev,pose.x,pose.y,pose.z)
	return ""


func unequip(key:String) -> String:
	if not equipped.has(key): return "这里没戴东西。"
	if opening_kit and items[equipped[key]].kind=="shades": return "出门还得戴着它。"
	var reason:=_return_gear(items[equipped[key]],"")
	if reason=="": equipped.erase(key)
	return reason


func discard_error(ids:Array) -> String:
	if ids.is_empty(): return "想从包里丢掉哪件？"
	var seen:={}
	for id in ids:
		var item:Dictionary=items.get(id,{})
		if seen.has(id) or item.get("loc")!="bag": return "包里的东西动过了，再挑一次。"
		seen[id]=true
		if opening_kit and item.origin=="旧街 · 木箱" and item.kind in ["plank","fitting","electronic"]: return "开店物资先留着。"
		if item.kind in PROTECTED or "剧情" in _catalog[item.kind].tags or item.get("device",{}): return "%s还要用，不能丢弃。"%info(item.kind).name
	return ""


func discard_batch(ids:Array) -> String:
	# Recheck the entire selection after confirmation, before removing the first item.
	var error:=discard_error(ids)
	if error!="": return error
	for id in ids: remove(id)
	return ""


func discard(id:String) -> String:
	return discard_batch([id])


func dump() -> Dictionary:
	return {
		"field":field.dump(),
		"cabinets":_cabinets.duplicate(true),"bin_order":_bin_order.duplicate(),"disabled_bins":_disabled_bins.duplicate(),
		"items": items.duplicate(true), "returns": _returns.duplicate(true),
		"serial": _serial, "built": built, "shelves": shelves,
		"store_pages": store_pages, "extra_slots": extra_slots, "bag_tier":bag_tier,
		"held":held,"layout":window_layout.duplicate(true)
	}


## JSON reads all numbers as floats. Validate the entire snapshot, including
## occupied return slots, before replacing an active game.
func restore(data: Dictionary) -> bool:
	if not (data.get("items") is Dictionary and data.get("returns") is Dictionary):
		return false
	if not data.get("built") is bool or not _whole(data.get("serial")):
		return false
	var sizes := SIZES.duplicate()
	var cabinets:={}
	if not data.get("cabinets") is Dictionary or not _read_cabinets(data.cabinets,cabinets,true): return false
	var next_owned:=OWN.duplicate()
	for key in cabinets:
		if cabinets[key].level<0: continue
		sizes[key]=_bin_size(cabinets[key])
		next_owned.append(key)
	var order=data.get("bin_order")
	var disabled=data.get("disabled_bins")
	if not order is Array or not disabled is Array or order.size()!=cabinets.size()+1: return false
	for key in order:
		if (key!=SALES_BIN and not cabinets.has(key)) or order.count(key)!=1: return false
	for key in disabled:
		if not order.has(key) or disabled.count(key)!=1: return false
	for room in Field.BOX_IDS: sizes[Field.GROUND+room]=Field.GROUND_SIZE
	var shelf_rows = data.get("shelves")
	var pages = data.get("store_pages")
	var extra = data.get("extra_slots")
	if not _whole(shelf_rows) or shelf_rows < 3 or shelf_rows > 7:
		return false
	if not _whole(pages) or pages < 1 or pages > 268435455 or (not data.built and pages != 1):
		return false
	if not _whole(extra) or extra < 0 or extra > 3:
		return false
	sizes.store = Vector2i(12, 8 * int(pages))
	sizes.shelf = Vector2i(6, int(shelf_rows))
	var tier=data.get("bag_tier")
	if not _whole(tier) or tier < -1 or tier>4: return false
	var bag:Array=BAGS[int(tier)]
	sizes.bag=Vector2i(bag[1],int(bag[2])+int(extra>0))
	var worn:Dictionary={}
	var hand=data.get("held")
	if not hand is String: return false
	var serial := int(data.serial)
	var restored: Dictionary = data.items.duplicate(true)
	var returns: Dictionary = data.returns.duplicate(true)
	var taken := {}
	for loc: String in sizes:
		taken[loc] = {}
	if extra > 0:
		for x in range(int(extra), sizes.bag.x):
			taken.bag[Vector2i(x, sizes.bag.y-1)] = ""
	var grams := 0
	var pending := 0
	var installed := {}
	var stack_sizes:={}
	for id: Variant in restored:
		if not id is String or not restored[id] is Dictionary:
			return false
		var item: Dictionary = restored[id]
		var number := int(String(id).trim_prefix("P"))
		if number < 1 or number > serial or id != "P%05d" % number or item.get("id") != id:
			return false
		if not Gear.valid(item): return false
		if not _catalog.has(item.get("kind")) or (item.get("loc")!="worn" and not sizes.has(item.get("loc"))):
			return false
		if not item.get("origin") is String or not item.get("home") is String:
			return false
		if not preload("res://shop/landed_goods.gd").valid(item,Field): return false
		if item.has("find_grade") or item.has("find_source"): return false
		if not data.built and item.loc == "store":
			return false
		for key in ["x", "y", "rot", "q"]:
			if not _whole(item.get(key)):
				return false
			item[key] = int(item[key])
		if not item.get("order","") is String: return false
		if not item.get("order_tags",[]) is Array: return false
		for tag in item.get("order_tags",[]):
			if not tag is String: return false
		if not Consumables.validate(item,restored,serial,installed): return false
		if item.has("cost"):
			if not _whole(item.cost) or item.cost<0: return false
			item.cost=int(item.cost)
		if item.has("loops"):
			if item.kind!="echo" or not _whole(item.loops) or item.loops<0 or item.loops>5: return false
			item.loops=int(item.loops)
		if item.q < 1 or item.q > 100:
			return false
		if item.rot<0 or item.rot>3: return false
		for flag in ["mirror","lock","personal","marked"]:
			if not item.get(flag,false) is bool: return false
		if item.loc=="worn":
			if not _valid_slot(item.kind,item.x) or item.y!=0 or item.rot!=0 or worn.has(SLOTS[item.x]): return false
			worn[SLOTS[item.x]]=id
		else:
			var anchor:=Vector2i(item.x,item.y)
			if STACKS.has(item.kind) and item.loc in next_owned and taken[item.loc].has(anchor):
				var prior:String=taken[item.loc][anchor]
				if not restored.has(prior) or restored[prior].kind!=item.kind or item.home!="" or restored[prior].home!="" or restored[prior].q!=item.q: return false
				stack_sizes[prior]=int(stack_sizes.get(prior,1))+1
				if stack_sizes[prior]>int(STACKS[item.kind]): return false
			elif not _check_slot(sizes, taken, item, item.loc, [item.x, item.y, Grid.orientation(item)]):
				return false
			if item.loc == "bag":
				grams += grams_of(item)
		if item.home != "":
			if item.loc not in ["bag","worn"] or item.home in next_owned or not sizes.has(item.home):
				return false
			if not returns.get(id) is Array or returns[id].size() != 3:
				return false
			var slot: Array = returns[id]
			for index in 3:
				if not _whole(slot[index]):
					return false
				slot[index] = int(slot[index])
			var reserved:=taken if not Field.is_box(item.home) else {item.home:{}}
			if not _check_slot(sizes, reserved, item, item.home, slot):
				return false
			pending += 1
	if grams > int(bag[3]) or pending != returns.size() or serial < 0:
		return false
	if hand!="" and restored.get(hand,{}).get("loc")!="bag": return false
	if not data.get("layout") is Dictionary: return false
	var next_field:=Field.new()
	if not next_field.restore(data.get("field"),restored,serial,returns): return false
	field=next_field
	window_layout=data.layout.duplicate(true)
	_cabinets=cabinets
	_bin_order=order.duplicate()
	_disabled_bins=disabled.duplicate()
	held="" if worn.has("武器") else hand
	equipped=worn
	bag_tier=int(tier)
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
	if slot[2] < 0 or slot[2] > 7:
		return false
	var offsets := Grid.cells(_catalog[item.kind].shape, slot[2])
	if loc == "store" and slot[1] % 8 + Grid.bounds(_catalog[item.kind].shape, slot[2]).y > 8:
		return false
	if Grid.check(sizes[loc], taken[loc], offsets, Vector2i(slot[0], slot[1])) != "":
		return false
	_stamp(taken[loc], item, slot)
	return true
