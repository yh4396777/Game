extends RefCounted
## 同站内沿建筑背面穿行。入口在旧货位、交班梯和闸口旁，只有主动走到门前才会换街块。
## 站房、巡逻与工序之间不能插近路。直街两头走过且亲手送电后，才可折返装卸廊。
const Roads=preload("res://raid/avenues.gd")
const NAME:="road_cut"
const WORKS:=["洗晒廊","船肋间","吊车底道","穿堂","防风廊"]
# 西段两条旧廊不越过七号货位，其后接值班岗背面、站内卷门、东端路灯和东岗背面。
# 只有本站配电闸通电，中间一对卷门才会升起。
const ROWS:=[
	[1,6,9,12,19,25,31,36,38,43,51,56],
	[1,5,9,13,20,26,31,35,39,44,52,57],
	[2,6,10,14,19,24,32,36,38,42,51,57],
	[1,5,10,14,20,25,31,36,39,43,51,56],
	[2,6,9,12,19,26,32,36,38,44,52,57]
]

static func mate(line:int,index:int) -> int:
	if index<0 or index>=Roads.COUNT: return -1
	if index==Roads.hub(line,Roads.WEST): return Roads.hub(line,Roads.EAST)
	if index==Roads.hub(line,Roads.EAST): return Roads.hub(line,Roads.WEST)
	var slot:=index%Roads.SPAN
	var ends:Array=ROWS[line]
	var i:=ends.find(slot)
	return index-slot+int(ends[i^1]) if i>=0 else -1

# 门洞和反向落脚保留原件的净空。换电时不让货梯把人或门推到街对面。
static func spot(s,index:int) -> Dictionary:
	var h=s.harbor
	var t=h.trail
	if not h.roaming or h.area!="street" or not t.road: return {}
	var line:int=t.road.line
	var dest:=mate(line,index)
	if dest<0: return {}
	var slot:=index%Roads.SPAN
	var dir:=signi(dest-index)
	var x:=489 if dir>0 else 1162
	var street:int=h.TrailRun.Decks.street(s)
	var sample:={"line":line,"index":index}
	var bin:=Roads.bin_id(sample)
	var occupied:=0
	if bin!="": occupied=Roads.spots(sample,street)[bin][0]
	var lane:Dictionary=h.TrailRun.Decks.live(s,index)
	if lane.get("stairs",false): occupied=lane.x
	if slot==19: occupied=740
	if occupied and absi(x-occupied)<255: x=1162 if x==489 else 489
	var through:=slot in [Roads.WEST,Roads.EAST]
	var pair:=6 if through else int(ROWS[line].find(slot))>>1
	var powered:=through or pair==3
	var barred:bool=through and not t.seen.has_all(Roads.LINKS[line])
	var active:bool=not powered or (not barred and t.power.has("%d/%d"%[line,floori(index/float(Roads.SPAN))]))
	var works:=""
	if pair in [1,5]:
		var local:String=h.TrailRun.Yards.find_site(line,index)
		if local!="" and h.TrailRun.Yards.SITES[local].watch==(17 if pair==1 else 49): works=local
	return {"kind":NAME,"level":street,"index":index,"x":x,"width":114,"dir":dir,
		"variant":line,"dest":dest,"powered":powered,"active":active,
		"pair":pair,"works":works,"barred":barred}

static func place(s) -> Array:
	var t=s.harbor.trail
	if not t.road: return []
	var row:=spot(s,t.road.index)
	if not row or not row.active or s.level!=row.level: return []
	var name:String="卷帘门" if row.powered else WORKS[row.variant]
	if row.pair==6: name="装卸廊"
	return [row.x,row.level,name+("往东" if row.dir>0 else "往西")]

static func cross(s) -> void:
	var h=s.harbor
	var t=h.trail
	if not t.road or s.flow.stage!="trading" or not s.run.active(s): return
	if s.run.carrying() or s.run.shaken>0. or s.run.slip>0. or s.run.encounter.cycle!="": return
	var row:=spot(s,t.road.index)
	if not row or not row.active or not h._close(s,row.x,row.level): return
	var back:=spot(s,row.dest)
	if not back or not back.active or back.dest!=t.road.index: return
	# 不经过、也不刷新中间的货。落在同一踏面，离门把一步，长按不会再退回。
	Roads._leave(s)
	t.road={"line":t.road.line,"index":row.dest}
	s.feet.x=back.x+row.dir*66
	Roads._arrive(s)
