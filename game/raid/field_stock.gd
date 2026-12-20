extends RefCounted
## A trip records identities and return addresses only. Contents, wear, food
## age, water readings and ownership stay on the single inventory instance.
const ROOMS := {
	"tools":"apartment","fridge":"apartment","tank":"apartment","closet":"apartment",
	"locker":"apartment","relief":"apartment","trunk":"apartment","shore":"street",
	"cold":"ferry","office":"ferry","galley":"ferry","unload":"depot","sealed":"depot",
	"manifest":"depot","shipment":"depot","lathe":"factory","counterfeit":"office",
	"barter":"subway","circuit":"scrapyard","relay":"fringe","vault":"club"
}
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
var advised := false
var warned := false
var needs_migration := false

static func original(kind: String) -> String:
	if kind in ["star_legacy","star_night"]: return "star_tide"
	return kind if kind in ORIGINALS else ""

static func room(loc: String) -> String:
	return loc.trim_prefix(GROUND)

static func is_box(loc: String) -> bool:
	return ROOMS.has(room(loc))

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
	protected.clear()
	sources.clear()

func touch(loc: String) -> void:
	var key:=room(loc)
	if departed>0 and ROOMS.has(key) and not cycles.has(key):
		cycles[key]={"first":departed,"due":departed+DAYS,"round":0}

func adopt_stashes(s) -> void:
	if not needs_migration: return
	needs_migration=false
	var found:={}
	for item in s.inv.items.values():
		if not is_box(item.loc): continue
		var tagged:bool=item.get("personal",false) or item.get("marked",false) or item.get("order","")!="" or not item.get("order_tags",[]).is_empty()
		if not tagged and item.get("cost",0)<=0 and "暂存" not in item.origin: continue
		var box:=room(item.loc)
		if cycles.has(box): continue
		cycles[box]={"first":s.day.day,"due":s.day.day+DAYS,"round":0}
		found[box]=true
	if not found.is_empty():
		s.day.record("%d 只旧箱里有暂存物。今天起每三日清空。"%found.size())

func can_stash(src: String, dest: String) -> bool:
	return departed>0 and src=="bag" and ROOMS.has(dest)

func crossing(item: Dictionary, dest: String, turn: int, returns: Dictionary) -> void:
	if item.loc==dest: return
	var id: String=item.id
	if dest=="bag" and is_box(item.loc):
		touch(item.loc)
		if protected.has(id): return
		if not sources.has(id): sources[id]=[item.loc,item.x,item.y,turn]
		item.home=sources[id][0]
		returns[id]=sources[id].slice(1)
		if item.has("battery"): _bind_cell(item)
	elif can_stash(item.loc,dest):
		touch(dest)
		if not sources.has(id): protected[id]=true
		returns.erase(id)
		item.home=""

func removed(item: Dictionary) -> void:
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
	return {"originals":originals,"cycles":cycles,"last":last_clear,"departed":departed,
		"protected":protected,"sources":sources,"advised":advised,"warned":warned}.duplicate(true)

func _whole(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value==int(value) and value>=0

func restore(data: Variant, items: Dictionary, serial: int, returns: Dictionary) -> bool:
	if not data is Dictionary: return false
	needs_migration=data.is_empty()
	if not data.is_empty():
		for key in ["originals","cycles","last","protected","sources"]:
			if not data.get(key) is Dictionary: return false
		if not _whole(data.get("departed")) or not data.get("advised") is bool or not data.get("warned") is bool: return false
		departed=int(data.departed)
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
			var bounds:=GROUND_SIZE if ground(source[0]) else Vector2i(6,4)
			if source[3]>7 or source[1]>=bounds.x or source[2]>=bounds.y: return false
			var pos:=[int(source[1]),int(source[2]),int(source[3])]
			if sockets.has(id):
				if sockets[id].loc!="bag" and not is_box(sockets[id].loc): return false
			elif items[id].loc=="bag":
				if items[id].home!=source[0] or returns.get(id)!=pos: return false
			elif not is_box(items[id].loc): return false
			sources[id]=[source[0]]+pos
	for it in items.values():
		var key:=original(it.kind)
		if key=="": continue
		if not originals.has(key) and data.is_empty(): mark(key,it.id,"world")
		if originals.get(key,{}).get("id")!=it.id: return false
	return true
