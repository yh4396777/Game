extends RefCounted
## 平面图只管连通性。这里定义街面剖面、屋脊与沟底的实际脚点。
const Content = preload("res://core/content.gd")
const Trail = preload("res://raid/trail.gd")
const Vertical = preload("res://raid/vertical_routes.gd")
const Locomotion = preload("res://world/locomotion.gd")
static var sections := _read()

static func _read() -> Dictionary:
	var table := Content.table("sections")
	var error := validate(table)
	if error != "":
		push_error("sections.json · "+error)
		return {}
	for row in table.values():
		for key in ["base","top","west","east","box","stair"]: row[key]=int(row[key])
		if row.has("drop"): row.drop=int(row.drop)
		for i in row.patrol.size(): row.patrol[i]=int(row.patrol[i])
	Content.freeze(table)
	return table

static func _integer(v, low:int, high:int) -> bool:
	return (v is int or v is float) and v>=low and v<=high and int(v)==v

static func validate(data:Dictionary) -> String:
	if data.size()!=Trail.SEGMENTS.size(): return "地段与剖面数量不同"
	for id in Trail.SEGMENTS:
		var row = data.get(id)
		if not row is Dictionary or not _integer(row.get("base"),0,3) or not _integer(row.get("top"),row.base,mini(3,int(row.base)+1)): return id+" 楼层范围"
		if row.get("scene") not in ["tenement","roof","works","loft","quay","market","canal","tunnel"]: return id+" 场景"
		if not _integer(row.get("stair"),395,1240): return id+" 梯脚"
		if row.top!=row.base and (row.get("climb") not in Vertical.SPAN or row.climb=="drop"): return id+" 双向通路"
		var room:Dictionary=Trail.SEGMENTS[id]
		if room.has("wing") and row.top>row.base:
			var span:int=Vertical.SPAN[row.climb]
			if row.stair-span<room.left or row.stair+span>room.right: return id+" 上下楼超出房间"
		if row.has("drop") and (row.top==row.base or not _integer(row.drop,395,1270) or absf(row.drop-row.stair)<220):
			return id+" 落点不能与双向通路重叠"
		if room.has("wing") and row.has("drop") and (row.drop-36<room.left or row.drop+36>room.right): return id+" 跳落超出房间"
		for key in ["west","east","box"]:
			if not _integer(row.get(key),row.base,row.top): return id+" "+key
		if not row.get("patrol") is Array or row.patrol.size()>3: return id+" 巡逻人数"
		for level in row.patrol:
			if not _integer(level,row.base,row.top): return id+" 巡逻楼层"
	for edge in Trail.EDGES:
		if edge.kind=="walk" and data[edge.a].east!=data[edge.b].west: return edge.a+" 街道标高断开"
		var a:Dictionary=Trail.SEGMENTS[edge.a]
		var b:Dictionary=Trail.SEGMENTS[edge.b]
		if edge.kind=="stair" and a.has("wing") and a.wing==b.get("wing"):
			if abs(a.floor-b.floor)>1: return edge.a+" 缺失中间楼层"
			if a.floor!=b.floor:
				var lower:Dictionary=data[edge.a if a.floor<b.floor else edge.b]
				if lower.base==lower.top: return edge.a+" 缺少上下层动作"
	return ""

static func base(id:String) -> int:
	return sections[id].base

static func floor_at(id:String, gate:Dictionary) -> int:
	var row:Dictionary=sections[id]
	if gate.axis!=0: return row.east if gate.axis>0 else row.west
	if id=="laundry" and gate.dest=="villa_entry": return row.top
	var here:Dictionary=Trail.SEGMENTS[id]
	var there:Dictionary=Trail.SEGMENTS[gate.dest]
	if here.has("wing"):
		if there.get("wing")==here.wing and there.floor>here.floor: return row.top
		return row.base
	if gate.kind=="stair" and base(gate.dest)>row.base: return row.top
	return row.base

static func move(m,dt:float,axis:int,sneak:bool,mode:=Locomotion.RUN) -> void:
	var s=m.s
	var p:Vector2=m.player.position
	var pace:float=preload("res://pack/return_load.gd").pace(s)
	var speed:float=Locomotion.travel_speed(s,mode,sneak)*dt*pace
	var motion:="walk"
	var arrived:=""
	if s.run.shaken>0. and not m.stair:
		m.player.pose(m.facing,false)
		m._moving=false
		return
	if s.run.slip>0 and not m.stair:
		axis=s.run.sway
		speed=520.*minf(dt,s.run.slip)
		motion="evade"
	if m.stair or (not axis and m.destination>=0 and m.destination!=s.level):
		Vertical.flight(m,dt,sneak,mode)
		return
	if axis:
		m.cancel_walk()
		var bounds:Dictionary=s.harbor.trail.current()
		var left:int=Trail.HOME_X if s.harbor.trail.at==Trail.HOME else bounds.left
		p.x=clampf(p.x+axis*speed,left,bounds.right)
	elif m.destination>=0:
		var x:float=m.places[m.goal][0] if m.goal!="" else p.x
		if m.goal.begins_with("street_contact_"):
			# 交谈的落脚点留在来路一侧，邮差脚下的格子始终归邮差。
			x+=-46. if p.x<x or (p.x==x and m.facing>0) else 46.
		p.x=move_toward(p.x,x,speed)
		if p.x==x:
			arrived=m.goal
			if arrived=="": m.cancel_walk()
	var distance:=p.distance_to(m.player.position)
	if distance>0.: m.facing=1 if p.x>m.player.position.x else -1
	m.player.position=p
	m._moving=distance>0.
	m.player.pose(m.facing,m._moving)
	if m._moving: m.player.travel(motion,distance)
	s.feet=p
	if arrived!="": m.arrive(arrived)
