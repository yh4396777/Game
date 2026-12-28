extends RefCounted
## 同一段街的通行方式。门的破损永久保留，水管与暗渠只改变本次落点。
const Equipment=preload("res://pack/field_gear.gd")
const ReturnLoad=preload("res://pack/return_load.gd")
const FORCE := 12
const WORK:={"pipe":[3.2,"攀水管"],"drain":[4.,"钻排水渠"],"pry":[3.,"撬门闩"],"smash":[.9,"撞门"],"bolt":[.75,"抽闩"]}
const LOAD := ReturnLoad.PIPE_LOAD
# 起点、终点各有实体可摸。明门在街尽头，绕路在门前的墙或地沟。
const DOORS := {
	"laundry":{"to":"pump","kind":"plank","name":"钉板门","pipe":[1135,391],"drain":[905,555]},
	"turntable":{"to":"forge","kind":"mesh","name":"车间铁网门","pipe":[1080,602],"drain":[785,865]},
	"loom":{"to":"vent","kind":"shutter","name":"布市卷闸","drain":[1170,426]},
	"trestle":{"to":"relay","kind":"mesh","name":"防浪栅门","pipe":[1197,790],"drain":[904,1150]}
}

static func valid(data, seen:Dictionary) -> bool:
	if not data is Dictionary: return false
	for id in data:
		if not DOORS.has(id) or data[id] not in ["pry","smash","bolt"]: return false
		if not seen.has_all([id, DOORS[id].to]): return false
	return true

static func routes(s) -> Dictionary:
	var h=s.harbor
	if not h.roaming or h.area!="street" or not h.trail.road.is_empty(): return {}
	var t=h.trail
	var floorplan=h.TrailRun.Layout.sections
	var result:={}
	for id in DOORS:
		var d:Dictionary=DOORS[id]
		if t.at!=id and t.at!=d.to: continue
		var front:bool=t.at==id
		var dest:String=d.to if front else id
		var here:Dictionary=floorplan[t.at]
		var there:Dictionary=floorplan[dest]
		var state:String=t.doors.get(id,"")
		var label:String=d.name
		if state=="": label+=" · 查看" if front else " · 抽闩"
		else: label+=" · 通过"
		result["trail_"+dest]={"id":id,"kind":d.kind,"state":state,"dest":dest,"front":front,
			"x":t.RIGHT if front else t.LEFT,"level":here.east if front else here.west,"label":label}
		for way in ["pipe","drain"]:
			if not d.has(way): continue
			var up:bool=way=="pipe"
			var info:="攀过水管 · 限重 %d kg"%int(ReturnLoad.pipe_limit(s)/1000.) if up else "钻过排水渠"
			if not up and h.tide(s.day.day)=="east": info="潮水封住了井口"
			result["bypass_"+way]={"id":id,"front":front,"dest":dest,"kind":way,"state":"",
				"x":d[way][0 if front else 1],"level":here.top if up else here.base,
				"landing":d[way][1 if front else 0],"floor":there.top if up else there.base,"label":info}
	return result

static func tool(s) -> String:
	for obj in s.inv.list_at("bag"):
		if obj.kind in ["metal","fitting","plank"]: return s.inv.info(obj.kind).name
	return ""

static func blocked(s, route:Dictionary, action:String) -> String:
	if action=="pipe":
		var limit:=ReturnLoad.pipe_limit(s)
		return "背包超过 %d kg，抓不稳管箍。"%int(limit/1000.) if s.inv.weight()>limit else ""
	if action=="drain":
		return "东潮淹到井盖了。" if s.harbor.tide(s.day.day)=="east" else ReturnLoad.blocked_drain(s)
	if not route.front: return "" if action=="bolt" else "门闩就在手边。"
	if action=="pry": return "需要随身带金属板、金属零件或短木板。" if tool(s)=="" else ""
	if action=="smash": return "体力不足，没法撞开门。" if s.body.stamina<FORCE else ""
	return "门上有道闩。"

static func alarm(s) -> void:
	for guard in s.run.patrols:
		if guard.gone or guard.floor!=s.level: continue
		# 门响后有人走到跟前，仍有退路和反应时间。
		guard.x=s.feet.x+172.
		guard.dir=-1
		guard.state="alert"
		guard.delay=1.25
		s.run.grace=.65
		s.run.heads_up=1.55
		s.run._sync()
		return
