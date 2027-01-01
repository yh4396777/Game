extends RefCounted
## 店外的连续步行图。只记地段、门闩和货箱日期；商品及返还地址始终归 Inventory。
const Content = preload("res://core/content.gd")
const Roads = preload("res://raid/avenues.gd")
const HOME := "shop"
const HOME_X := 304
const LEFT := 245
const RIGHT := 1405
const INSET := 56
const PREFIX := "trail_"
const LAUNDRY_BOX := "trail_box_laundry"
const STOCK_RISK := {"lanes":"low", "harbor":"medium", "works":"medium", "market":"high", "heights":"high", "signal":"high"}
const ORIGINALS := ["clue","ledger","brass","old_map","lab_record","star_tide","star_legacy","star_night","disc_seat","open_plate","shades"]
static var _index := _load()
static var SEGMENTS: Dictionary = _index.segments
static var ZONES: Dictionary = _index.zones
static var EDGES: Array = _index.edges
static var BINS: Dictionary = _index.bins

const Cases = preload("res://raid/wing_cases.gd")
const People = preload("res://raid/wing_people.gd")
const Routes = preload("res://raid/wing_routes.gd")
var cases := {}
var sources := {}
var apparatus := {}
var at := HOME
var seen := {HOME:true}
var opened := {}
var doors := {}
var yards := {}
var baker=preload("res://shop/baker.gd").new()
var settings := {}
var power := {}
var local_lamps := {} # 便携工作灯只在本次夜探期间点亮。
var local_steam := {}
var breaches := {}
var road := {}
var platform := {}
var stamps := {}
var seals := {}
var stories = preload("res://raid/trail_stories.gd").new()

func current() -> Dictionary:
	return SEGMENTS[at]

func begin() -> void:
	local_steam.clear()
	local_lamps.clear()
	road={}
	arrive(HOME)

func arrive(id: String) -> bool:
	if not SEGMENTS.has(id): return false
	at = id
	seen[id] = true
	return true

static func site_segment(site: String) -> String:
	return _index.sites.get(site, "")

# 地图和现场共用同一个判定。未开闩时 a 侧可操作，b 侧只能看到锁住的入口。
func gates(id := "") -> Dictionary:
	if id == "": id = at
	var result := {}
	for edge in _index.near.get(id, []):
		var forward: bool = edge.a == id
		var dest: String = edge.b if forward else edge.a
		var axis := 0
		if edge.kind == "walk": axis = 1 if forward else -1
		var unlocked: bool = edge.latch == "" or opened.has(edge.latch)
		var arrival: int = edge.bx if forward else edge.ax
		var endpoint:Dictionary=SEGMENTS[dest]
		var hidden:bool=endpoint.get("role","")=="secret" and not Cases.solved(cases.get(endpoint.wing,0))
		result[PREFIX + dest] = {
			"dest":dest, "x":edge.ax if forward else edge.bx, "arrival":arrival + axis * INSET,
			"kind":edge.kind, "name":edge.name, "axis":axis, "latch":edge.latch,
			"hidden":hidden, "open":unlocked and not hidden, "usable":not hidden and (unlocked or forward)
		}
	return result

func cross(key: String, s=null, action:="") -> int:
	var gate: Dictionary = gates().get(key, {})
	if gate.is_empty(): return -1
	if action.begins_with("grip/") and (gate.usable or gate.latch not in ["anchor","dorm_inside"]): return -1
	if action.begins_with("wade/") and (gate.usable or gate.latch!="sewer_inside"): return -1
	if not gate.usable:
		if s==null or s.harbor.trail!=self or not Routes.pass_once(s,gate,action): return -1
	elif gate.latch != "" and not gate.open: opened[gate.latch] = true
	arrive(gate.dest)
	return gate.arrival

func path_to(start: String, target: String) -> Array[String]:
	var path: Array[String] = []
	if not SEGMENTS.has(start) or not SEGMENTS.has(target): return path
	var todo: Array[String] = [start]
	var prior := {start:""}
	while not todo.is_empty() and not prior.has(target):
		var id: String = todo.pop_front()
		for gate in gates(id).values():
			if not gate.open or prior.has(gate.dest): continue
			prior[gate.dest] = id
			todo.append(gate.dest)
	if prior.has(target):
		while target != "":
			path.push_front(target)
			target = prior[target]
	return path

func due(bin: String, day: int) -> bool:
	# 修晾衣架只剩下这一盒。沿用首次到访的日戳，取空也不再补。
	if bin == LAUNDRY_BOX and stamps.has(bin): return false
	return (BINS.has(bin) or Roads.BINS.has(bin)) and day > int(stamps.get(bin, 0))

func due_bins(day: int) -> Array[String]:
	var result: Array[String] = []
	for bin in stamps:
		if due(bin, day): result.append(bin)
	return result

# 同一货位的品相和夹藏物跟着实际街区。往返走、隔站拉货都只认箱号。
static func stock_segment(bin:String) -> String:
	if not Roads.BINS.has(bin): return BINS.get(bin,"")
	var east:=int(bin.get_slice("_",2).to_int()>=Roads.COUNT/2)
	return Roads.LINKS[Roads.BINS[bin]][east]

static func stock_risk(bin: String) -> String:
	var segment: Dictionary = SEGMENTS[stock_segment(bin)]
	return "high" if segment.get("role")=="secret" else STOCK_RISK[segment.zone]

# 一号索收本站旧货，二号索走沿线日用品，三号索送当地修缮料。
# 有沿街铺面的站点沿用原来那门生意。印花作坊的蓝印油布单独记来源。
const DEPOTS:={
	"lanes":[["cloth","cord","wax","screw"],["wire","screw","seal","pipe"]],
	"harbor":[["cord","cloth","tin","oilskin"],["plank","seal","spring","wire"]],
	"works":[["metal","tin","cell","coil"],["spring","wire","screw","fitting"]],
	"market":[["cloth","wax","soap","cup"],["wire","lens","bulb","cell"]],
	"heights":[["cloth","soap","cup","coffee"],["bulb","seal","lens","coil"]],
	"signal":[["cord","oilskin","cell","lens"],["wire","bulb","coil","test_cell"]]
}

static func stock_pool(bin:String) -> Array:
	if BINS.has(bin): return SEGMENTS[BINS[bin]].items
	if not Roads.BINS.has(bin): return []
	if bin==preload("res://shop/landed_goods.gd").PRINT_BIN: return ["oilskin"]
	if bin in Roads.MANHOLES: return ["wire","metal","screw","seal"]
	var curb:=Roads.curb(bin)
	if curb: return curb[2]
	var line:int=Roads.BINS[bin]
	var index:=bin.get_slice("_",2).to_int()
	var n:=index%Roads.SPAN
	if n==27: return Roads.STOCK[line]
	if n==7:
		var station:=Roads.name_of({"line":line,"index":index})
		for row in Roads.NEIGHBORS:
			if station in row[0]: return row[2]
	return DEPOTS[SEGMENTS[stock_segment(bin)].zone][int(n==46)]

# 每个货位每轮把几样常备料各排一次，轮次之间重新洗牌。按日期排班，
# 玩家不去也照常轮转。只换头一件，格数、余货和夹藏物仍由原来的规则决定。
static func _rotation(seed_value:int,bin:String,day:int,count:int) -> int:
	var rng:=RandomNumberGenerator.new()
	var slot:=day-1+posmod(hash([seed_value,bin]),count)
	rng.seed=hash(["班货",seed_value,bin,floori(slot/float(count))])
	var order:=range(count)
	for i in range(count-1,0,-1):
		var j:=rng.randi_range(0,i)
		var old:int=order[i]
		order[i]=order[j]
		order[j]=old
	return order[slot%count]

# 日戳在外层成功放入库存后提交。重试和同一夜读档都不改变抽取结果。
func cargo(bin: String, day: int, seed_value: int) -> Array[String]:
	var result: Array[String] = []
	if not due(bin, day): return result
	if bin==preload("res://shop/landed_goods.gd").SLUICE and not stamps.has(bin):
		result.append("dynamo")
		return result
	var pool:=stock_pool(bin)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("街箱/%s/%s/%s" % [seed_value,bin,day])
	var first := rng.randi_range(0, pool.size() - 1)
	if pool.size()>1 and (Roads.BINS.has(bin) or bin.ends_with("_secret") or BINS[bin] in ["gantry","turbine","underlight"]):
		first=_rotation(seed_value,bin,day,pool.size())
	result.append(pool[first])
	if pool.size() > 1 and rng.randf() < 0.35:
		result.append(pool[(first + rng.randi_range(1, pool.size() - 1)) % pool.size()])
	return result

func stamp(bin: String, day: int,seal:="") -> bool:
	if not due(bin, day): return false
	stamps[bin] = day
	if preload("res://raid/false_bottom.gd").eligible(bin): seals[bin]=seal
	return true

func dump() -> Dictionary:
	return {"at":at, "cases":cases.duplicate(), "apparatus":apparatus.duplicate(), "sources":sources.duplicate(), "seen":seen.duplicate(), "opened":opened.duplicate(), "stamps":stamps.duplicate(),"seals":seals.duplicate(),
		"stories":stories.dump(), "papers":stories.map_ids(),"doors":doors.duplicate(),"baker":baker.dump(),
		"power":power.duplicate(),"breaches":breaches.duplicate(),"settings":settings.duplicate(),"yards":yards.duplicate(),"road":road.duplicate(),"platform":platform.duplicate()}

func restore(data: Variant, day := 2147483647) -> bool:
	if not data is Dictionary: return false
	if not SEGMENTS.has(data.get("at")): return false
	for field in ["seen","opened","stamps","doors","road","platform","yards","settings","power","breaches","cases","sources","apparatus","stories"]:
		if not data.get(field) is Dictionary: return false
	if not data.seen.has(HOME) or not data.seen.has(data.at): return false
	for id in data.seen:
		if not SEGMENTS.has(id) or not data.seen[id] is bool or not data.seen[id]: return false
	for id in data.opened:
		if not _index.latches.has(id): return false
		var edge: Dictionary = _index.latches[id]
		# 落料桥的卡扣可以站在桥上击断。并不表示玩家已踏入炉渣坡。
		if id==Routes.CART and data.opened[id] is String:
			if data.opened[id]!=Routes.BROKEN or not data.seen.has(edge.b): return false
			continue
		if not data.opened[id] is bool or not data.opened[id]: return false
		if not data.seen.has(edge.a) or not data.seen.has(edge.b): return false
	var dates := {}
	for bin in data.stamps:
		if (not BINS.has(bin) and not Roads.BINS.has(bin)) or not _whole(data.stamps[bin],1,day): return false
		dates[bin] = int(data.stamps[bin])
	if not data.get("seals") is Dictionary or not preload("res://raid/false_bottom.gd").valid(data.seals,dates): return false
	if not preload("res://raid/trail_access.gd").valid(data.doors,data.seen): return false
	if not Roads.valid(data.road,data.seen) or not Roads.valid(data.platform,data.seen,true): return false
	if not preload("res://raid/yards.gd").valid(data.yards,data.seen): return false
	if not baker.restore(data.get("baker"),data.yards,day): return false
	if not preload("res://raid/yard_puzzles.gd").valid(data.settings,data.yards): return false
	if not preload("res://raid/streetscape.gd").valid(data.power,data.seen): return false
	if not preload("res://raid/yard_breach.gd").valid(data.breaches,data.yards): return false
	if not Cases.valid(data.cases,data.seen,data.sources,data.apparatus): return false
	if not stories.restore(data.stories, data.seen, data.opened, data.get("papers")): return false
	apparatus={}
	for id in data.apparatus: apparatus[id]=int(data.apparatus[id])
	sources={}
	for id in data.sources: sources[id]=int(data.sources[id])
	cases={}
	for id in data.cases: cases[id]=int(data.cases[id])
	local_lamps.clear()
	local_steam.clear()
	power=data.power.duplicate()
	breaches=data.breaches.duplicate()
	settings={}
	for key in data.settings: settings[key]=int(data.settings[key])
	yards={}
	for key in data.yards: yards[key]=int(data.yards[key])
	doors=data.doors.duplicate()
	road=Roads.from_save(data.road)
	platform=Roads.from_save(data.platform)
	at = data.at
	seen = data.seen.duplicate()
	opened = data.opened.duplicate()
	stamps = dates
	seals = data.seals.duplicate()
	return true

static func _whole(v: Variant, low: int, high: int) -> bool:
	return (v is int or v is float) and v >= low and v <= high and v == int(v)

static func _load() -> Dictionary:
	var data := Content.table("trail")
	var idx := {"zones":{}, "segments":{}, "edges":[], "near":{}, "bins":{}, "sites":{}, "latches":{}}
	var error := validate(data, Content.table("items"), Content.table("night").get("places",{}))
	if error != "":
		push_error("trail.json · " + error)
		return idx
	for id in data.zones:
		var zone: Dictionary = data.zones[id]
		idx.zones[id] = {"name":zone.name, "color":Color(zone.color)}
	for id in data.segments:
		var row: Dictionary = data.segments[id]
		row.id = id
		row.map = [int(row.map[0]), int(row.map[1])]
		row.door = int(row.get("door",0))
		row.left = int(row.get("left", LEFT))
		row.right = int(row.get("right", RIGHT))
		if row.has("wing"): row.floor = int(row.floor)
		row.site = row.get("site","")
		row.box = int(row.get("box",0))
		row.items = row.get("items",[])
		row.bin = "trail_box_" + id if row.box else ""
		if row.site != "": idx.sites[row.site] = id
		if row.bin != "": idx.bins[row.bin] = id
		idx.segments[id] = row
		idx.near[id] = []
	for edge in _edges(data):
		idx.edges.append(edge)
		idx.near[edge.a].append(edge)
		idx.near[edge.b].append(edge)
		if edge.latch != "": idx.latches[edge.latch] = edge
	Content.freeze(idx)
	return idx

static func _edges(data: Dictionary) -> Array:
	var result := []
	for line in data.walks:
		for i in range(1, line.size()):
			result.append({"a":line[i-1], "b":line[i], "ax":int(data.segments[line[i-1]].get("right",RIGHT)), "bx":int(data.segments[line[i]].get("left",LEFT)), "kind":"walk", "name":"沿街", "latch":""})
	for row in data.connections:
		result.append({"a":row.a, "b":row.b, "ax":int(row.ax), "bx":int(row.bx),
			"kind":"shortcut" if row.has("latch") else "stair", "name":row.name, "latch":row.get("latch","")})
	return result

static func _text(v: Variant) -> bool:
	return v is String and not v.strip_edges().is_empty()

static func _free(points: Array, x: Variant) -> bool:
	if not _whole(x, LEFT, RIGHT): return false
	for used in points:
		if absf(x - used) <= 94: return false
	points.append(x)
	return true

static func validate(data: Dictionary, items: Dictionary, places: Dictionary) -> String:
	if not data.get("zones") is Dictionary or not data.get("segments") is Dictionary or not data.get("walks") is Array or not data.get("connections") is Array:
		return "缺少 zones、segments、walks 或 connections"
	if not data.segments.has(HOME): return "缺少铺门口 shop"
	for id in data.zones:
		var zone: Variant = data.zones[id]
		if not STOCK_RISK.has(id): return "缺少街区品相 " + str(id)
		if not zone is Dictionary or not _text(zone.get("name")) or not _text(zone.get("color")) or not Color.html_is_valid(zone.color):
			return "无效街区 " + str(id)
	for wing in Cases.FILES:
		for role in ["secret","listen","evidence","verdict","link","entry","watch","store"]:
			var room:Dictionary=data.segments.get(wing+"_"+role,{})
			if room.get("wing")!=wing or room.get("role")!=role: return wing + " 房间缺失 " + role

	var sites := {}
	var coords := {}
	var points := {}
	for id in data.segments:
		var row: Variant = data.segments[id]
		if not _text(id) or not id.is_valid_ascii_identifier() or not row is Dictionary or not data.zones.has(row.get("zone")):
			return "未定义地段或街区 " + str(id)
		for field in ["name","detail","landmark"]:
			if not _text(row.get(field)): return id + " 缺少 " + field
		if not row.get("map") is Array or row.map.size() != 2 or not _whole(row.map[0],0,9999) or not _whole(row.map[1],0,9999):
			return id + " 地图坐标无效"
		var cell := Vector2i(row.map[0], row.map[1])
		if coords.has(cell): return id + " 地图坐标重复"
		coords[cell] = true
		if row.has("wing"):
			if not Cases.FILES.has(row.wing) or not _whole(row.get("floor"),-16,64): return id+" 建筑层无效"
			if not _whole(row.get("left"),LEFT,RIGHT) or not _whole(row.get("right"),row.left+300,RIGHT): return id+" 房宽无效"
			if row.has("box") and not _whole(row.box,row.left,row.right): return id+" 箱子超出房间"
		points[id] = [HOME_X] if id == HOME else []
		if row.has("site") or row.has("door"):
			if not places.has(row.get("site")) or row.site == "street" or sites.has(row.site) or not _free(points[id],row.get("door")):
				return id + " 建筑入口无效或重复"
			sites[row.site] = true
		if row.has("box") or row.has("items"):
			if not _free(points[id],row.get("box")) or not row.get("items") is Array or row.items.is_empty(): return id + " 箱子无效"
			for kind in row.items:
				if not items.has(kind) or kind in ORIGINALS or items[kind].get("earliest",1) > 1:
					return id + " 不可每日刷新 " + str(kind)
	for site in places:
		if site != "street" and not sites.has(site): return "缺少建筑入口 " + site
	for line in data.walks:
		if not line is Array or line.size() < 2: return "街道至少连通两个地段"
		for id in line:
			if not points.has(id): return "街道引用未知地段 " + str(id)
	var locks := {}
	for row in data.connections:
		if not row is Dictionary or not _text(row.get("name")): return "缺少通道名"
		for side in ["a","b"]:
			if not points.has(row.get(side)) or not _whole(row.get(side+"x"), LEFT, RIGHT): return row.name + " 通道端点无效"
		if row.has("latch"):
			if not _text(row.latch) or locks.has(row.latch): return row.name + " 门闩重复或为空"
			locks[row.latch] = true
			if Routes.PAIRS.has(row.latch) and Routes.PAIRS[row.latch]!=[row.a,row.b]: return row.latch+" 借道方向错误"
	if not locks.has_all(Routes.PAIRS.keys()): return "楼内捷径缺失"
	var pairs := {}
	var reachable := {HOME:true}
	var edges := _edges(data)
	for edge in edges:
		if edge.a == edge.b or pairs.has([edge.a,edge.b]): return "重复连接 " + edge.a + "/" + edge.b
		pairs[[edge.a,edge.b]] = true
		pairs[[edge.b,edge.a]] = true
		if not _free(points[edge.a],edge.ax) or not _free(points[edge.b],edge.bx): return edge.a + "/" + edge.b + " 脚点重叠"
		for side in ["a","b"]:
			var room:Dictionary=data.segments[edge[side]]
			if room.has("wing") and not _whole(edge[side+"x"],room.left,room.right): return room.name+" 门在墙外"
		if edge.kind == "walk":
			if data.segments[edge.a].get("floor")!=data.segments[edge.b].get("floor"): return edge.a+" 平层断开"
			var a: Array = data.segments[edge.a].map
			var b: Array = data.segments[edge.b].map
			if b[0] != a[0]+1 or a[1] != b[1]: return edge.a + " 连续街道坐标错位"
	# 拿掉所有捷径后，主道和楼梯仍然必须连通。
	for step in points.size():
		var before := reachable.size()
		for edge in edges:
			if edge.kind == "shortcut": continue
			if reachable.has(edge.a): reachable[edge.b] = true
			if reachable.has(edge.b): reachable[edge.a] = true
		if reachable.size() == before: break
	for id in points:
		if not reachable.has(id): return "不开闩无法到达 " + id
	return ""
