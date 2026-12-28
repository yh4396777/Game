extends SceneTree
## 从铺门沿东向主路实走。只统计区际直街移动帧，旧支巷、爬梯、停靠、战斗均不计入。
const Session = preload("res://core/session.gd")
const TrailRun = preload("res://raid/trail_run.gd")
const Roads = preload("res://raid/avenues.gd")
const DT := .1
const SPEED := 332.

class Walker:
	var position := Vector2.ZERO
	var distance := 0.
	var start := Vector2.ZERO
	var fraction := 0.
	func pose(_facing: int, _moving: bool) -> void: pass
	func travel(_motion: String, amount: float) -> void: distance += amount
	func begin_flight(at: Vector2) -> void:
		start=at
		fraction=0.
	func climb(dt: float, landing: Vector2, _sneak: bool, pace: float) -> Vector2:
		fraction=minf(1.,fraction+dt*pace/2.4)
		return start.lerp(landing,fraction)

class Lens:
	var count := 0
	var offset := 0.
	func shift(_world, distance: float) -> void:
		count += 1
		offset += distance

class World:
	signal arrived(id: String)
	var s := Session.new()
	var player := Walker.new()
	var lens := Lens.new()
	var goal := ""
	var destination := -1
	var places := {}
	var facing := 1
	var stair := 0
	var vertical_choice := ""
	var vertical_kind := ""
	var vertical_x := 0.
	var vertical_progress := 0.
	var _moving := false
	var _arriving := ""
	var road_seam := false
	func cancel_walk() -> void:
		goal=""
		destination=-1
	func arrive(id:String) -> void:
		cancel_walk()
		arrived.emit(id)
	func refresh() -> void:
		places = TrailRun.places(s)
	func sync() -> void:
		player.position = s.feet
		refresh()

var m := World.new()
var steps := 0
var checks := 0
var failed := 0
var last_size := 0
var roadside := {"lanes":0,"harbor":0,"works":0,"market":0,"heights":0,"signal":0}
var drains := {}

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		push_error(label)
		failed += 1
	return ok

# 连接两条长街的短街也从上一个落点走到门。过门和登梯使用关卡本身的落点规则。
func enter_next(line: int) -> bool:
	var trail = m.s.harbor.trail
	for i in trail.SEGMENTS.size():
		var next := ""
		var gates: Dictionary = trail.gates()
		for id in gates:
			if gates[id].axis==1: next=id
		if not check(next in m.places,"东侧街口 "+trail.at): return false
		m.goal = next
		m.destination = m.places[next][1]
		for n in 160:
			TrailRun.Layout.move(m,DT,0,false)
			if m.goal=="": break
		if not check(m.goal=="","走到 "+next): return false
		var before: String = trail.at
		var action := "pry" if TrailRun.Access.routes(m.s).has(next) else ""
		TrailRun.cross(m.s,next,action)
		m.sync()
		if not trail.road.is_empty():
			return check(trail.road.line==line and trail.road.index==Roads.hub(line,Roads.WEST) and before==Roads.LINKS[line][0],"从西端走入 "+Roads.NAMES[line])
		if not check(before!=trail.at,"通过 "+next): return false
	return false

func cargo(s) -> Dictionary:
	var result := {}
	for item in s.inv.items.values():
		result[item.id] = [item.kind,item.loc,item.x,item.y]
	return result

func roundtrip(label: String) -> void:
	var text := JSON.stringify(m.s.dump())
	last_size = text.to_utf8_buffer().size()
	var saved: Dictionary = JSON.parse_string(text)
	var copy := Session.new()
	if not check(copy.restore(saved),"恢复 "+label+" "+copy.restore_issue): return
	check(copy.harbor.trail.dump()==m.s.harbor.trail.dump(),label+" 街段、补给日期和路线")
	check(copy.level==m.s.level and copy.feet.distance_to(m.s.feet)<.002,label+" 楼层和脚点")
	check(cargo(copy)==cargo(m.s),label+" 物资编号与归属")
	check(TrailRun.places(copy)==m.places,label+" 可交互对象")

# 对旧路的每个街块，确认从直街可达、能折回，且原编号与物资匹配。
func old_stops(line:int) -> void:
	var s=m.s
	var trail=s.harbor.trail
	var start:Dictionary=trail.road.duplicate()
	var foot:Vector2=s.feet
	var queue:=[start.index]
	var seen:={}
	while queue:
		var index:int=queue.pop_back()
		if seen.has(index): continue
		seen[index]=true
		trail.road={"line":line,"index":index}
		var row:Dictionary=trail.road.duplicate()
		for dir in [-1,1]:
			if not Roads.end_at(row,dir): queue.append(index+dir)
		m.sync()
		var loc:=Roads.bin_id(row)
		var marker:=index%Roads.SPAN
		if marker in TrailRun.StreetLife.BERTHS:
			check(loc!="" and m.places.has(loc) and m.places[loc][0]==450+posmod(loc.hash(),730),"保留三索货位 "+str(row))
		elif loc!="" and check(m.places.has(loc),"路边实物 "+loc):
			var district:=preload("res://raid/district_stock.gd").district(loc)
			roadside[district]+=1
			if loc in Roads.MANHOLES: drains[loc]=true
			var point:Array=m.places[loc]
			s.feet.x=point[0]
			check(s.harbor._close(s,point[0],point[1]),"同层可达 "+loc)
			for id in m.places:
				if id!=loc and m.places[id][1]==point[1]:
					check(absf(point[0]-m.places[id][0])>94,"独立点位 "+loc+" / "+id)
			if marker!=Roads.PLATFORM:
				check(m.places.has("street_fixture"),"保留沿街设施 "+loc)
		if index%Roads.SPAN==Roads.PLATFORM:
			check(m.places.has("road_stop"),"保留旧站 "+Roads.name_of(row))
			roundtrip(Roads.name_of(row))
		for id in Roads.SPURS:
			if not m.places.has(id): continue
			s.feet.x=m.places[id][0]
			s.harbor.cross(s,id)
			var next:Dictionary=trail.road
			if id=="road_spur_back":
				check(next.index==Roads.hub(line,Roads.JUNCTION),"折回直街 "+Roads.name_of(row))
			else:
				var points:=TrailRun.places(s)
				check(points.has("road_folk") and points.has("road_spur_back"),"支巷有人，能折返 "+Roads.name_of(next))
			queue.append(next.index)
			trail.road=row
	check(seen.size()==Roads.COUNT,"原站双向连通 "+Roads.NAMES[line])
	trail.road=start
	s.feet=foot
	m.sync()

func walk(line: int) -> bool:
	if not enter_next(line): return false
	var name: String = Roads.NAMES[line]
	old_stops(line)
	# 不接受已超出街块边界的落脚点。
	for old_edge in [245,1405]:
		var save:Dictionary=JSON.parse_string(JSON.stringify(m.s.dump()))
		save.world.x=old_edge
		var restored:=Session.new()
		check(not restored.restore(save),name+" 拒绝街块外落脚点 "+str(old_edge))
	var road: Dictionary = m.s.harbor.trail.road
	var first_step := steps
	var start_x := m.player.position.x
	var walked := m.player.distance
	var seams := m.lens.count
	var offset := m.lens.offset
	var stations: Array[float] = []
	var supplies: Array[float] = []
	var names := {}
	var exit := ""
	var targets := [Roads.bin_id(road)]
	var expected := Roads.WIDTH*Roads.SHORT_COUNT-(start_x-Roads.BASE)
	var max_steps := ceili(expected / (DT*SPEED))+5
	for n in max_steps:
		m.road_seam = false
		var old_x := m.player.position.x
		Roads.move(m,DT,1,false)
		steps += 1
		if m.road_seam:
			if not check(absf(m.player.position.x+Roads.WIDTH-old_x-DT*SPEED)<.001,name+" 跨块步幅"): return false
			targets.clear()
			var box:=Roads.bin_id(road)
			if box!="": targets.append(box)
			if m.places.has("road_stop"): targets.append("road_stop")
		for target in targets.duplicate():
			if m.player.position.x<m.places[target][0]: continue
			var when := (steps-first_step)*DT
			check(m.s.harbor._close(m.s,m.places[target][0],m.places[target][1]),name+" 可实际触碰 "+target)
			if target=="road_stop":
				var label := Roads.name_of(road)
				stations.append(when)
				names[label]=true
				roundtrip(label)
			else:
				supplies.append(when)
				check(not m.s.inv.list_at(target).is_empty(),name+" 补给可取 "+target)
			targets.erase(target)
		if road.index==Roads.hub(line,Roads.EAST):
			exit=TrailRun.through(m,1)
			if exit!="": break
	if not check(exit=="road_east",name+" 抵达东端"): return false
	var duration := (steps-first_step)*DT
	var distance := m.player.distance-walked
	check(absf(distance-expected)<1.,name+" 实际脚程")
	check(absf(duration-distance/SPEED)<=DT+.001,name+" 普通步速")
	check(m.lens.count-seams==Roads.SHORT_COUNT-1 and absf(m.lens.offset-offset-(Roads.SHORT_COUNT-1)*Roads.WIDTH)<.01,name+" 跨段镜头连续")
	check(stations.size()==1 and names.size()==1 and supplies.size()==[2,3,2,4,1][line],name+" 一个返程站、按所在地实际触碰补给")
	check(duration<16.,name+" 直行无需走完支巷")
	print("%s %.1f s / %.0f px · 返程 %d · 补给 %d · 内存 %.2f MiB" %
		[name,duration,distance,stations.size(),supplies.size(),OS.get_static_memory_usage()/1048576.])
	TrailRun.cross(m.s,exit)
	m.sync()
	return check(m.s.harbor.trail.at==Roads.LINKS[line][1] and m.s.harbor.trail.road.is_empty(),name+" 东端落地")

func _initialize() -> void:
	var started := Time.get_ticks_usec()
	var s = m.s
	s.new_game(7349)
	s.flow.stage = "trading"
	s.flow.rank = 2
	s.inv.opening_kit = false
	s.day.day = 8
	s.day.hour = 18
	s.day.shop = "closed"
	s.flow.acknowledged = 8
	check(s.inv.add("metal","bag",50,"铺门工具")!="","携带撬门工具")
	if not check(s.enter("trail")=="" and s.body.pace()==1.,"正常体力从铺门出发"):
		quit(1)
		return
	m.sync()
	var baseline := OS.get_static_memory_usage()
	var lines := 0
	for line in Roads.LINKS.size():
		if not walk(line): break
		lines += 1
	check(lines==5,"全程五条长街")
	check(roadside=={"lanes":4,"harbor":16,"works":11,"market":22,"heights":5,"signal":2},"六区沿街新增实物 "+str(roadside))
	check(drains.size()==8 and drains.has("waybox_0_28") and drains.has("waybox_1_144"),"井盖分区和直街可见")
	roundtrip("终点")
	var memory := OS.get_static_memory_usage()
	print("Avenues %d steps · %.1f s (%.2f min) · %d shifts · JSON %d bytes · static %.2f → %.2f MiB, peak %.2f MiB · %.3f s wall" %
		[steps,steps*DT,steps*DT/60.,m.lens.count,last_size,baseline/1048576.,memory/1048576.,OS.get_static_memory_peak_usage()/1048576.,(Time.get_ticks_usec()-started)/1000000.])
	print("Avenue distance ",checks," checks, ",failed," failed")
	quit(int(failed>0 or lines!=5))
