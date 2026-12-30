extends RefCounted
## A trip records identities and return addresses only. Contents, wear, food
## age, water readings and ownership stay on the single inventory instance.
const Night = preload("res://raid/night_catalog.gd")
const Trail = preload("res://raid/trail.gd")
const Gear = preload("res://pack/field_gear.gd")
static var ROOMS: Dictionary = Night.INDEX.areas
static var BOX_IDS: Array = ROOMS.keys() + Trail.BINS.keys() + Trail.Roads.BINS.keys()
const BOX_SIZE := Vector2i(6,4)
const DAYS := 3
const GROUND := "ground_"
const GROUND_SIZE := Vector2i(9,8)
const ORIGINALS := ["clue","ledger","brass","old_map","lab_record","star_tide","disc_seat","open_plate","shades"]
var originals := {}
var cycles := {}
var last_clear := {}
var departed := 0
var protected := {}
var sources := {}
# 只记搁在机架边的原件。它会过夜，下一件新料仍装在机器上。
var loose := {}
var advised := false
var warned := false
# 同一趟按实物记住搜索进度。放回去的货和自带物品已经认得。
var examined:={}

func concealed(id:String) -> bool:
	return examined.has(id) and examined[id]<1.

static func original(kind: String) -> String:
	if kind in ["star_legacy","star_night"]: return "star_tide"
	return kind if kind in ORIGINALS else ""

static func room(loc: String) -> String:
	return loc.trim_prefix(GROUND)

static func is_box(loc: String) -> bool:
	return ROOMS.has(room(loc)) or Trail.BINS.has(room(loc)) or Trail.Roads.BINS.has(room(loc))

static func ground(loc: String) -> bool:
	return loc.begins_with(GROUND) and is_box(loc)

func state(kind: String) -> String:
	return originals.get(original(kind),{}).get("state","")

func mark(kind: String, id: String, status: String) -> void:
	var key := original(kind)
	if key!="": originals[key]={"id":id,"state":status}

func begin(inv, day: int) -> void:
	if departed!=0: return
	departed=day
	for item in inv.items.values():
		if item.home=="" and item.loc in ["bag","worn"]: protected[item.id]=true
		if item.home!="" and is_box(item.home):
			sources[item.id]=[item.home]+inv._returns[item.id]
			touch(item.home)
		if item.loc=="bag" and item.has("battery"): _bind_cell(item)

func finish() -> void:
	departed=0
	examined.clear()
	protected.clear()
	sources.clear()

func touch(loc: String) -> void:
	var key:=room(loc)
	if departed>0 and ROOMS.has(key) and not cycles.has(key):
		cycles[key]={"first":departed,"due":departed+DAYS,"round":0}

func can_stash(src: String, dest: String) -> bool:
	return departed>0 and src=="bag" and ROOMS.has(dest)

static func fixture(loc:String) -> bool:
	const Racks=preload("res://raid/street_racks.gd")
	var key:String=Trail.BINS.get(loc,"")
	return Racks.STREET.has(key) and Racks.STREET[key][0]=="salvage"

func set_aside(loc:String,uid:String) -> void:
	if fixture(loc):
		loose[loc]=uid

func can_wear(item: Dictionary) -> bool:
	if item.home=="": return true
	return departed>0 and item.kind in Gear.STOCK and sources.has(item.id) and sources[item.id][0]==item.home

func crossing(item: Dictionary, dest: String, turn: int, returns: Dictionary) -> void:
	if item.loc==dest: return
	var id: String=item.id
	if dest=="bag" and is_box(item.loc):
		if loose.get(item.loc)==id: loose.erase(item.loc)
		examined.erase(id)
		touch(item.loc)
		if protected.has(id): return
		if not sources.has(id): sources[id]=[item.loc,item.x,item.y,turn]
		item.home=sources[id][0]
		returns[id]=sources[id].slice(1)
		if item.has("battery"): _bind_cell(item)
	elif can_stash(item.loc,dest) or (item.loc=="bag" and dest==item.home):
		if dest==item.home: set_aside(dest,id)
		touch(dest)
		if not sources.has(id): protected[id]=true
		returns.erase(id)
		item.home=""

func removed(item: Dictionary) -> void:
	if loose.get(item.loc)==item.id: loose.erase(item.loc)
	examined.erase(item.id)
	touch(item.loc)
	protected.erase(item.id)
	sources.erase(item.id)
	if item.has("battery"):
		protected.erase(item.battery.id)
		sources.erase(item.battery.id)
	mark(item.kind,item.id,"released")

func _bind_cell(item: Dictionary) -> void:
	var uid:String=item.battery.id
	if sources.has(uid) or protected.has(uid): return
	if sources.has(item.id): sources[uid]=sources[item.id].duplicate()
	else: protected[uid]=true

# A socket changes the holder, never the cell's origin or remaining charge.
func socket(inv,tester:Dictionary,old:Dictionary,address:Array) -> void:
	var uid:String=tester.battery.id
	if not address.is_empty(): sources[uid]=address
	else: protected[uid]=true
	if not old.is_empty() and sources.has(old.id):
		old.home=sources[old.id][0]
		inv._returns[old.id]=sources[old.id].slice(1)

func separate_cells(inv) -> Array:
	var loose:=[]
	for tester in inv.list_at("bag"):
		if not tester.has("battery"): continue
		var cell:Dictionary=tester.battery
		var address:Array=sources.get(cell.id,[])
		var home:String="" if address.is_empty() else address[0]
		if tester.home==home: continue
		inv.items[tester.id].erase("battery")
		loose.append({"cell":cell,"home":home,"pos":address.slice(1)})
	return loose

func dump() -> Dictionary:
	return {"originals":originals,"cycles":cycles,"last":last_clear,"departed":departed,"examined":examined,
		"protected":protected,"sources":sources,"loose":loose,"advised":advised,"warned":warned}.duplicate(true)

func _whole(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value==int(value) and value>=0

func restore(data: Variant, items: Dictionary, serial: int, returns: Dictionary) -> bool:
	if not data is Dictionary: return false
	for key in ["originals","cycles","last","protected","sources","examined","loose"]:
		if not data.get(key) is Dictionary: return false
	for loc in data.loose:
		var uid=data.loose[loc]
		if not loc is String or not fixture(loc) or not uid is String or not items.has(uid): return false
		if items[uid].loc!=loc or items[uid].home!="" or returns.has(uid): return false
		if data.examined.has(uid) or data.protected.has(uid): return false
		loose[loc]=uid
	if not _whole(data.get("departed")) or not data.get("advised") is bool or not data.get("warned") is bool: return false
	departed=int(data.departed)
	for id in data.examined:
		var amount=data.examined[id]
		if not departed or not items.has(id) or data.sources.has(id) or data.protected.has(id): return false
		if not is_box(items[id].loc) or ground(items[id].loc): return false
		if typeof(amount) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(amount) or amount<0 or amount>1: return false
		examined[id]=float(amount)
	advised=data.advised
	warned=data.warned
	last_clear=data.last.duplicate(true)
	for key in data.cycles:
		var entry=data.cycles[key]
		if not ROOMS.has(key) or not entry is Dictionary: return false
		for field in ["first","due","round"]:
			if not _whole(entry.get(field)): return false
		if entry.first<1 or entry.due!=entry.first+(entry.round+1)*DAYS: return false
		cycles[key]={"first":int(entry.first),"due":int(entry.due),"round":int(entry.round)}
	var used:={}
	for key in data.originals:
		var entry=data.originals[key]
		if key not in ORIGINALS or not entry is Dictionary or not entry.get("id") is String: return false
		var num:=str(entry.id).trim_prefix("P").to_int()
		if num<1 or num>serial or entry.id!="P%05d"%num or used.has(entry.id): return false
		used[entry.id]=true
		if entry.get("state") not in ["world","released","lost","well","finder","market","installed"]: return false
		if entry.state in ["well","finder","market"] and key!="shades": return false
		if entry.state=="installed" and key!="open_plate": return false
		if entry.state=="world":
			if original(items.get(entry.id,{}).get("kind",""))!=key: return false
		elif items.has(entry.id): return false
		originals[key]=entry.duplicate()
	for key in last_clear:
		var history=last_clear[key]
		if not cycles.has(key) or not history is Dictionary or cycles[key].round<1: return false
		if history.get("date")!=cycles[key].due-DAYS or not history.get("ids") is Array or not history.get("originals") is Array: return false
		for id in history.ids:
			if not id is String or items.has(id): return false
			var num:=str(id).trim_prefix("P").to_int()
			if num<1 or num>serial or id!="P%05d"%num: return false
		for kind in history.originals:
			if kind not in ORIGINALS or state(kind)!="lost" or originals[kind].id not in history.ids: return false
	for key in cycles:
		if cycles[key].round>0 and not last_clear.has(key): return false
	var sockets:={}
	for item in items.values():
		if item.has("battery"): sockets[item.battery.id]=item
	for id in data.protected:
		if not departed or data.protected[id]!=true or returns.has(id): return false
		if not items.has(id) and not sockets.has(id): return false
		protected[id]=true
	for id in data.sources:
		var source=data.sources[id]
		if not departed or protected.has(id) or not source is Array or source.size()!=4: return false
		if not items.has(id) and not sockets.has(id): return false
		if not source[0] is String or not is_box(source[0]): return false
		for n in range(1,4):
			if not _whole(source[n]): return false
		var bounds:=GROUND_SIZE if ground(source[0]) else BOX_SIZE
		if source[3]>7 or source[1]>=bounds.x or source[2]>=bounds.y: return false
		var pos:=[int(source[1]),int(source[2]),int(source[3])]
		if sockets.has(id):
			if sockets[id].loc!="bag" and not is_box(sockets[id].loc): return false
		elif items[id].loc in ["bag","worn"]:
			if items[id].home!=source[0] or returns.get(id)!=pos: return false
		elif not is_box(items[id].loc): return false
		elif fixture(items[id].loc) and (source[0]!=items[id].loc or loose.get(source[0])!=id): return false
		sources[id]=[source[0]]+pos
	for it in items.values():
		if it.loc=="worn" and not can_wear(it): return false
		var key:=original(it.kind)
		if key=="": continue
		if originals.get(key,{}).get("id")!=it.id: return false
	return true
