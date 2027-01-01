extends RefCounted
## 工场的汽缸只托住一段松开的检修梯。牵索向响铃的一侧走，另一侧配重放梯。
## 无压时牵索仍能引铃。换街、承重后卸力或关阀即复位，和白汽一样不写入存档。
const Yards=preload("res://raid/yards.gd")
const Roads=Yards.Roads
const WEST:=568
const EAST:=1064

static func circuit(line:int,index:int) -> String:
	return "%d/%d/%s"%[line,floori(index/float(Roads.SPAN)),"west" if index%Roads.SPAN<33 else "east"]

static func present(line:int,index:int) -> bool:
	var n:=index%Roads.SPAN
	if n not in [17,49]: return false
	var id:=Yards.find_site(line,index)
	return id!="" and Yards.SITES[id].watch==n

# 选靠近铃架、且同在夹层的普通设备位。保留原关卡的全部工序及专用手柄。
static func inlet(site:Dictionary) -> int:
	var n:int=site.watch-1
	for step in site.work:
		if step[0]==n and step[1]==1: return n+2
	return n

static func side(t,index:int) -> int:
	if not t.road or index!=t.road.index or index%Roads.SPAN not in [17,49]: return 0
	return int(t.local_steam.get(circuit(t.road.line,index),0))

static func pull(t,facing:int) -> bool:
	if not t.road or facing not in [-1,1]: return false
	var line:int=t.road.line
	var index:int=t.road.index
	if not present(line,index): return false
	var id:=circuit(line,index)
	if not t.local_steam.has(id): return false
	t.local_steam[id]=0 if side(t,index)==-facing else -facing
	return true

static func release(t) -> void:
	if t.road and side(t,t.road.index):
		t.local_steam[circuit(t.road.line,t.road.index)]=0
