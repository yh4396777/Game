extends RefCounted
## 夹层的牵索带动街面两端的铃。声源固定在铃架上，不把玩家的位置交给巡逻。
const Roads=preload("res://raid/avenues.gd")
const Patrol=preload("res://raid/patrol_sense.gd")
const Watch=preload("res://world/watch_device.gd")

static func use(s,facing:int) -> String:
	var run=s.run
	if facing not in [-1,1] or not run.untimed or not run.active(s): return ""
	if run.shaken>0. or run.slip>0. or run.encounter.cycle!="": return ""
	var h=s.harbor
	var road:Dictionary=h.trail.road
	if not h.roaming or h.area!="street" or road.is_empty() or road.index%Roads.SPAN not in [17,49]: return ""
	var level:int=h.TrailRun.Decks.street(s)
	if s.level==level or absf(s.feet.y-(765.-150.*s.level))>2.: return ""
	var row:Dictionary=h.TrailRun.StreetLife.fixture(s)
	if row.get("kind")!="bell" or row.level!=s.level or absf(s.feet.x-row.x)>47.: return ""
	var source:float=Watch.EAST if facing>0 else Watch.WEST
	var moved:bool=h.TrailRun.StreetLife.Chain.pull(h.trail,facing)
	var heard:=false
	for guard:Dictionary in run.patrols:
		if guard.floor!=level or guard.gone or guard.get("marks",3)<=0 or guard.get("live",false): continue
		if guard.state not in ["walk","rest"]: continue
		# 调车铃和机关破坏可能已经让守卫开始听声或搜查。连拉不重置反应时间。
		if guard.get("sense",{}).get("task","pace") not in ["pace","turn","scan"]: continue
		Patrol.hear(guard,source,level,Patrol.RIGHT)
		if guard.get("sense",{}).get("task")=="listen": heard=true
	return "嗒。" if heard or moved else ""
