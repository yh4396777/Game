extends RefCounted
## Each key is a real landing. The factory hoist has a descending load and
## a returning counterweight, so its three stops form a loop.
const ROUTES := {
	"apartment":{"x":305,"width":48,"control":2,"next":{2:1,1:2},
		"name":"折梯","arm":"放下折梯","part":""},
	"ferry":{"x":770,"width":88,"control":0,"next":{0:2,2:0},
		"name":"货梯","arm":"接通货梯","part":"cell"},
	"factory":{"x":413,"width":76,"control":1,"next":{1:0,0:2,2:1},
		"name":"绞车","arm":"修好绞车","part":"coil"}
}
const FLOORS := ["B1","1F","2F"]
const PREFIX := "vertical:"

static func valid(searched:Variant) -> bool:
	if not searched is Dictionary: return false
	for key in searched:
		if not key is String: return false
		if not key.begins_with(PREFIX): continue
		if not ROUTES.has(key.trim_prefix(PREFIX)): return false
		if not searched[key] is bool or not searched[key]: return false
	return true

static func opened(s,area:String) -> bool:
	return s.harbor.searched.get(PREFIX+area,false)==true

static func here(s) -> bool:
	return s.away() and s.flow.modern and s.flow.stage=="trading" and ROUTES.has(s.harbor.area)

static func _missing(s,area:String) -> String:
	if area=="apartment" and not s.harbor.searched.has("closet"):
		return "梯闩卡在衣柜背后。"
	if area=="factory" and not s.harbor.searched.has("last:factory"):
		return "绞车的离合连着二楼料闸。"
	return ""

static func _part(s,kind:String) -> String:
	# Leave marked goods and orders alone. Use the cheapest suitable spare.
	var found:=""
	var grade:=101
	for item in s.inv.list_at("bag"):
		if item.kind!=kind or item.q>=grade or item.get("marked",false): continue
		if item.get("order","")!="" or not item.get("order_tags",[]).is_empty(): continue
		grade=item.q
		found=item.id
	return found

static func _stock_hint(s,route:Dictionary) -> String:
	var name:String=s.inv.info(route.part).name
	var reserved:bool=not s.carried(route.part).is_empty()
	var box:="cold" if route.part=="cell" else "lathe"
	for loc in [box,"ground_"+box]:
		for item in s.inv.list_at(loc):
			if item.kind==route.part:
				var where:String=s.harbor.ROOMS[box]+("旁" if loc!=box else "里")
				return where+"有备用"+name+"。"
	if reserved: return "包里的%s有标记，得另找一件。"%name
	return route.name+"还缺"+name+"。"

static func places(s) -> Dictionary:
	var points:={}
	if not here(s): return points
	var area:String=s.harbor.area
	var route:Dictionary=ROUTES[area]
	var live:=opened(s,area)
	for floor_id in route.next:
		if not live and floor_id!=route.control: continue
		var label:String=route.name+" → "+FLOORS[route.next[floor_id]]
		if not live:
			if _missing(s,area)!="": label="检查"+route.name
			else:
				label=route.arm
				if route.part!="": label+=" · "+s.inv.info(route.part).name+" ×1"
		points["vertical_%s_%d"%[area,floor_id]]=[route.x,floor_id,label]
	return points

static func bounds(s,id:String) -> Rect2:
	var point:Array=places(s).get(id,[])
	if point.is_empty(): return Rect2()
	var width:float=ROUTES[s.harbor.area].width
	var height:=82. if s.harbor.area=="apartment" and point[1]==2 else 114.
	return Rect2(point[0]-width*.5,765.-150.*point[1]-height,width,height)

static func use(s,id:String) -> String:
	var point:Array=places(s).get(id,[])
	if point.is_empty() or not s.harbor._close(s,point[0],point[1]): return ""
	var run=s.run
	if run.remaining<=0 or run.health<=0 or run.lethal or run.escaped or not s.ending.is_empty(): return ""
	if run.slip>0 or run.shaken>0 or run.encounter.cycle!="": return ""
	var area:String=s.harbor.area
	var route:Dictionary=ROUTES[area]
	if not opened(s,area):
		var why:=_missing(s,area)
		if why!="": return why
		if route.part!="":
			var spare:=_part(s,route.part)
			if spare=="": return _stock_hint(s,route)
			s.inv.remove(spare)
		s.harbor.searched[PREFIX+area]=true
		s.day.record(s.harbor.title()+" · "+route.arm)
		s.changed()
	# Move only the player. Patrols, stock, time, the marked route and the
	# current trip's return addresses are not reset by changing floors.
	run.encounter.cancel()
	run.exit_time=0.
	s.level=route.next[s.level]
	s.feet=Vector2(route.x,765.-s.level*150.)
	return ""
