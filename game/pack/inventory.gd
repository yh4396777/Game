extends RefCounted
## One instance, one location. An unfinished trip additionally reserves its
## original footprint so even a full or rearranged container can take it back.

const Grid = preload("res://pack/grid.gd")
const BAGS:=[
	["旧挎包",5,4,25000,0],["帆布背包",6,5,35000,180],["登山包",7,6,48000,430],
	["远行包",8,7,65000,780],["港务背架",9,8,80000,1350],["旧式大包",8,6,65000,0]
]
const SLOTS:=["头部","躯干","手套","脚部","饰品一","饰品二","饰品三","饰品四","武器","背包"]
const WEARABLE:={"cap":0,"raincoat":1,"gloves":2,"boots":3,"compass":4,"shades":4,"custom":4,"patch":4,"chime":4}
const PROTECTED:=["open_plate","shades","brass","ledger","clue","old_map","lab_record"]
const STACKS:={"chem":10,"relic":10,"design":10,"energy":10}
var bag_tier:=-1
var equipped:Dictionary={}
var opening_kit:=false
var held:=""
var window_layout:Dictionary={}
var LIMIT:int:
	get: return limit()
const OWN := ["bag", "kitchen", "shelf", "store"]
const SIZES := {
	"opening_box": Vector2i(6, 4),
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
	bag_tier=-1
	equipped.clear()
	held=""
	window_layout.clear()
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
		if items[id].home==loc: _stamp(taken,items[id],_returns[id])
	if loc=="bag" and extra_slots:
		for x in range(extra_slots,dimensions(loc).x):
			taken[Vector2i(x,dimensions(loc).y-1)]=""
	stock.sort_custom(func(a,b):return Grid.cells(_catalog[a.kind].shape).size()>Grid.cells(_catalog[b.kind].shape).size())
	for item in stock:
		if groups[Vector2i(item.x,item.y)].any(func(uid):return items[uid].get("lock",false)):
			var anchor:=Vector2i(item.x,item.y)
			if _layout_error(item.kind,loc,anchor,Grid.orientation(item),taken)!="": return "锁定物品放不下"
			_stamp(taken,item,[item.x,item.y,Grid.orientation(item)])
			plan[item.id]=item
	for item in stock:
		if plan.has(item.id): continue
		var turn:=Grid.orientation(item)
		if not keep_anchors or _layout_error(item.kind,loc,Vector2i(item.x,item.y),turn,taken)!="":
			var pos:=_free_slot(item.kind,loc,turn,taken)
			if pos.x<0: return "无法排下全部物品，保留原位"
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
			_stamp(taken, item, [item.x, item.y, Grid.orientation(item)])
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
		if item.loc=="worn": return "请先卸下装备"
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
			if at.y + cell.y == dimensions("bag").y-1 and at.x + cell.x >= extra_slots:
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
	if stack(id).size()>1 or stack(other).size()>1: return "请先拆分叠放的物品"
	if a.loc=="worn" or b.loc=="worn": return "请先卸下装备"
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
	reason = _layout_error(b.kind,a.loc,dest_b,Grid.orientation(b),taken[a.loc])
	if reason != "": return "原位放不下" + str(_catalog[b.kind].name)
	if commit:
		var old: String = a.loc
		a.loc=b.loc
		_set_pose(a,dest_a.x,dest_a.y,rot)
		b.merge({"loc":old,"x":dest_b.x,"y":dest_b.y},true)
		_clear_hand()
	return ""


func _find_slot(kind: String, loc: String, id: String, rot: int) -> Vector3i:
	if _returns.has(id) and items[id].home == loc:
		var slot: Array = _returns[id]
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
		"rot": pos.z % 4, "q": q, "origin": origin, "home": ""
	}
	if pos.z & 4: items[id].mirror=true
	return id


func remove(id: String) -> void:
	if items.get(id,{}).get("loc")=="worn": return
	items.erase(id)
	_returns.erase(id)
	if held==id: held=""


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
		var pos := _find_slot(entry.kind, loc, "", Grid.orientation(entry))
		if pos.x < 0:
			continue
		var copy := entry.duplicate()
		_set_pose(copy,pos.x,pos.y,pos.z)
		copy.merge({"loc":loc,"q":int(entry.q)},true)
		items[entry.id] = copy
		return true
	return false


func move(id: String, loc: String, x: int = -1, y: int = -1, rot: int = -1) -> String:
	if not items.has(id):
		return "物品已移走"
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
	if item.loc not in OWN and loc == "bag":
		_returns[id] = [item.x, item.y, Grid.orientation(item)]
		item.home = item.loc
	elif loc == item.home:
		_returns.erase(id)
		item.home = ""
	item.loc = loc
	_set_pose(item,x,y,rot)
	_clear_hand()
	return ""


func finish_run(success: bool) -> void:
	for id: String in _returns:
		var item: Dictionary = items[id]
		if not success:
			var slot: Array = _returns[id]
			item.loc = item.home
			_set_pose(item,slot[0],slot[1],slot[2])
		item.home = ""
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
	if a.is_empty() or b.is_empty() or id==target or a.kind!=b.kind or not STACKS.has(a.kind): return "不可合并"
	if a.home!="" or b.home!="" or b.loc not in OWN or a.loc not in OWN: return "先把物品带回店里"
	var reason:=_access(a.kind,b.loc,id)
	if reason!="": return reason
	var group:=stack(target)
	if group.size()>=int(STACKS[b.kind]) or group.has(id): return "这一叠已满"
	for uid in group:
		for tag in ["q","personal","marked","order","state","lock"]:
			if a.get(tag)!=items[uid].get(tag): return "品相或标记不同"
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


func set_mark(ids:Array,flag:String,enabled:bool) -> void:
	if flag not in ["marked","personal","lock"]: return
	for id in ids:
		if not items.has(id) or items[id].loc=="worn": continue
		if enabled: items[id][flag]=true
		else: items[id].erase(flag)


# The kitchen ID is retained for old saves. Renaming only changes its title.
const SALES_BIN:="kitchen"

func bin_name() -> String:
	var label=window_layout.get("kitchen_name","")
	return label if label is String and not label.is_empty() and label.length()<=8 else "副柜"


func rename_bin(label:String) -> void:
	var title:=label.strip_edges().replace("\n","").replace("\r","").left(8)
	if title=="": window_layout.erase("kitchen_name")
	else: window_layout.kitchen_name=title


func can_restock(s,source:String) -> bool:
	if s==null or s.inv!=self or s.flow.stage!="trading" or s.away(): return false
	if s.level==1 and s.feet.x<=820: return false
	if not s.flow.floor_open(s,s.level): return false
	if source=="bag": return true
	return source=="store" and built and s.level==0 and absf(s.feet.x-534)<=48


func stockable(item:Dictionary) -> bool:
	return item.get("home","")=="" and item.get("order","")=="" and not item.get("personal",false) and not item.get("lock",false) and item.kind not in PROTECTED and "剧情" not in _catalog[item.kind].tags


func transfer(ids:Array,dest:String,restock:=false,s=null,source:="") -> Dictionary:
	var moved:=0
	var reason:=""
	var seen:={}
	if restock and (dest!=SALES_BIN or not can_restock(s,source)):
		return {"moved":0,"remaining":ids.size(),"reason":"请在店内非售货区打开来源容器。"}
	for id in ids:
		if seen.has(id): continue
		seen[id]=true
		if not items.has(id):
			reason="物品已移走。"
			continue
		var a:Dictionary=items[id]
		if restock and (a.loc!=source or not stockable(a)):
			if reason=="": reason="保留、锁定或不属于当前容器的物品未移动。"
			continue
		if a.loc==dest or a.get("lock",false): continue
		var result:="不能补货"
		if STACKS.has(a.kind):
			for target in list_at(dest):
				result=merge_stack(id,target.id)
				if result=="": break
		if result!="": result=move(id,dest)
		if result=="": moved+=1
		elif reason=="": reason="售货区域没有足够的可用空间。" if restock else result
	return {"moved":moved,"remaining":seen.size()-moved,"reason":reason}


func _clear_hand() -> void:
	if held!="" and items.get(held,{}).get("loc")!="bag": held=""


func hold(id:String) -> String:
	if id!="" and items.get(id,{}).get("loc")!="bag": return "请先放进背包"
	held="" if held==id else id
	return ""


func _valid_slot(kind:String,index:int) -> bool:
	var permitted:int=WEARABLE.get(kind,-1)
	return permitted>=0 and (index==permitted or (permitted==4 and index in [5,6,7]))


func equip(id:String,index:=-1) -> String:
	var item:Dictionary=items.get(id,{})
	if item.get("loc")!="bag" or item.home!="": return "先把物品带回店里"
	if index<0:
		index=WEARABLE.get(item.kind,-1)
		if index==4:
			for slot in range(4,8):
				if not equipped.has(SLOTS[slot]):
					index=slot
					break
	if not _valid_slot(item.kind,index): return "不适合这个位置"
	var key:String=SLOTS[index]
	var prev:Dictionary=items.get(equipped.get(key,""),{})
	var reason:=_return_gear(prev,id)
	if reason!="": return reason
	item.loc="worn"
	_set_pose(item,index,0,0)
	equipped[key]=id
	_clear_hand()
	return ""


func _return_gear(prev:Dictionary,except_id:String) -> String:
	if prev.is_empty(): return ""
	if weight()+grams_of(prev)-(grams_of(items[except_id]) if except_id!="" else 0)>limit(): return "背包太重"
	var pose:=_free_slot(prev.kind,"bag",Grid.orientation(prev),occupied("bag",except_id))
	if pose.x<0: return "背包装不下旧装备"
	prev.loc="bag"
	_set_pose(prev,pose.x,pose.y,pose.z)
	return ""


func unequip(key:String) -> String:
	if not equipped.has(key): return "位置为空"
	var reason:=_return_gear(items[equipped[key]],"")
	if reason=="": equipped.erase(key)
	return reason


func discard_error(ids:Array) -> String:
	if ids.is_empty(): return "请先选择随身物品"
	var seen:={}
	for id in ids:
		var item:Dictionary=items.get(id,{})
		if seen.has(id) or item.get("loc")!="bag": return "随身物品已变，请重新选择"
		seen[id]=true
		if opening_kit and item.origin=="旧街 · 木箱": return "开店物资先留着。"
		if item.kind in PROTECTED or "剧情" in _catalog[item.kind].tags or item.get("device",{}): return "重要物品不能丢弃"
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
	var tier=data.get("bag_tier",-1)
	if not _whole(tier) or tier < -1 or tier>4: return false
	var bag:Array=BAGS[int(tier)]
	sizes.bag=Vector2i(bag[1],int(bag[2])+int(extra>0))
	var worn:Dictionary={}
	var hand=data.get("held","")
	if not hand is String: return false
	var serial := int(data.serial)
	var restored: Dictionary = data.items.duplicate(true)
	var returns: Dictionary = data.returns.duplicate(true)
	var taken := {}
	for loc: String in SIZES:
		taken[loc] = {}
	if extra > 0:
		for x in range(int(extra), sizes.bag.x):
			taken.bag[Vector2i(x, sizes.bag.y-1)] = ""
	var grams := 0
	var pending := 0
	var stack_sizes:={}
	for id: Variant in restored:
		if not id is String or not restored[id] is Dictionary:
			return false
		var item: Dictionary = restored[id]
		var number := int(String(id).trim_prefix("P"))
		if number < 1 or number > serial or id != "P%05d" % number or item.get("id") != id:
			return false
		if not _catalog.has(item.get("kind")) or (item.get("loc")!="worn" and not SIZES.has(item.get("loc"))):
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
		if item.rot<0 or item.rot>3: return false
		for flag in ["mirror","lock","personal","marked"]:
			if not item.get(flag,false) is bool: return false
		if item.loc=="worn":
			if item.home!="" or not _valid_slot(item.kind,item.x) or item.y!=0 or item.rot!=0 or worn.has(SLOTS[item.x]): return false
			worn[SLOTS[item.x]]=id
			continue
		var anchor:=Vector2i(item.x,item.y)
		if STACKS.has(item.kind) and item.loc in OWN and taken[item.loc].has(anchor):
			var prior:String=taken[item.loc][anchor]
			if not restored.has(prior) or restored[prior].kind!=item.kind or item.home!="" or restored[prior].home!="" or restored[prior].q!=item.q: return false
			stack_sizes[prior]=int(stack_sizes.get(prior,1))+1
			if stack_sizes[prior]>int(STACKS[item.kind]): return false
		elif not _check_slot(sizes, taken, item, item.loc, [item.x, item.y, Grid.orientation(item)]):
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
	if grams > int(bag[3]) or pending != returns.size() or serial < 0:
		return false
	if hand!="" and restored.get(hand,{}).get("loc")!="bag": return false
	if not data.get("layout",{}) is Dictionary: return false
	window_layout=data.get("layout",{}).duplicate(true)
	held=hand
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
