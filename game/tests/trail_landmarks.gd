extends "res://tests/trail_map.gd"
## 用同一晚的沿街路线看铺门、晾衣巷和老泵房的两层通路。
const Route=preload("res://raid/trail_run.gd")
const Edge=preload("res://world/trail_edges.gd")
const Gates=preload("res://world/street_portals.gd")
const Roads=Route.Roads

func matching_edges() -> void:
	var s=g.s
	var t=s.harbor.trail
	var faces:={}
	var wings:={}
	for id in t.SEGMENTS:
		t.arrive(id)
		var row:Dictionary=t.current()
		var exits:Dictionary=t.gates()
		if row.has("wing"):
			for gate in exits.values():
				var dest:Dictionary=t.SEGMENTS[gate.dest]
				if not Gates.outside(row,dest): continue
				var other:Dictionary=t.gates(dest.id)["trail_"+id]
				check(Gates.outside(dest,row) and other.open==gate.open and other.latch==gate.latch,"内院外街两侧对应 "+id)
				wings[row.wing]=true
			continue
		var section:=Edge.section(row,exits,Route.Access.routes(s))
		var profile:Dictionary=Route.Layout.sections[id]
		check(section.size()==2*(profile.top-profile.base+1),"每层两端 "+id)
		for edge in section:
			s.feet=edge.foot
			s.level=roundi((765.-edge.foot.y)/150.)
			var crossing:=Route.through(g.world,edge.side)
			check((crossing!="")==(edge.passage==Edge.Passage.THROUGH),"可步行楼层与实际通路一致 "+id+str(s.level))
			if edge.passage!=Edge.Passage.END:
				faces[edge.west]=faces.get(edge.west,0)+1
				if crossing!="":
					var gate:Dictionary=exits[crossing]
					var line:=Roads.between(id,gate.dest)
					if line>=0:
						var entry=Edge.road_end(Vector2.ZERO,-edge.side,line)
						check(edge.west==entry.west,"街口与直街对接 "+id)
	for west in faces: check(faces[west]==2,"一对檐口 "+west)
	check(faces.size()==29 and wings.size()==6,"六区步行接缝与内院")
	t.arrive(t.HOME)

func frame_at(place:String, x:float, level:int, label:String) -> void:
	var s=g.s
	var t=s.harbor.trail
	# 独立取景不沿用另一处机位的来路。
	if place!=t.at and not t.gates().has("trail_"+place): g.world.bearings._trip=0
	check(t.arrive(place),"到达 "+place)
	s.level=level
	s.feet=Vector2(x,765-150*level)
	Route._land(s)
	g._sync(true)
	check(g.world.street.trail_stage._current(),"绘制当前街景 "+place)
	g.world.weather._update_air(5.)
	for i in 36: g.step(1./60.)
	await shot(label)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.world.building.opening.stop()
	g.notice.hide()
	g.countdown=0.
	g._apply_access({"quiet_motion":true})
	g.world.markers=false
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.flow.flags.merge({"till":true,"shelf":true},true)
	s.inv.opening_kit=false
	s.day.day=2
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=2
	check(s.enter("trail")=="" and s.harbor.roaming,"夜探入口")
	matching_edges()
	await frame_at("shop",s.harbor.trail.HOME_X,1,"shop-door")
	await frame_at("shop",545,1,"shop-back")
	await frame_at("shop",930,1,"shop-people")
	await frame_at("shop",1255,1,"shop-out")
	await frame_at("laundry",348,1,"lane-return")
	await frame_at("laundry",622,1,"lane-stairs")
	await frame_at("laundry",980,1,"lane-box")
	await frame_at("laundry",1270,1,"lane-gate")
	await frame_at("laundry",975,2,"lane-top")
	await frame_at("villa_entry",480,1,"villa-return")
	await frame_at("laundry",544,1,"street-apartment")
	key(KEY_E)
	for i in 30: g.step(1./60.)
	check(s.harbor.area=="apartment" and g.world.places.has("to_street"),"进公寓后可由原门回街")
	await shot("apartment-back")
	key(KEY_E)
	for i in 30: g.step(1./60.)
	check(s.harbor.area=="street" and s.harbor.trail.at=="laundry","回到晾衣巷")
	await frame_at("pump",411,1,"pump-return")
	await frame_at("pump",903,1,"pump-middle")
	await frame_at("turntable",1232,1,"wrong-level")
	await frame_at("turntable",1232,2,"right-level")
	await frame_at("pump",245,1,"bolt")
	s.harbor.cross(s,"trail_laundry")
	check(s.harbor.trail.doors.get("laundry")=="bolt","背后抽闩")
	await frame_at("laundry",1270,1,"lane-open")
	var edge=g.world.street.trail_stage._edges.filter(func(e):return e.side==1 and e.foot.y==615.)[0]
	check(edge.passage==Edge.Passage.THROUGH,"回头门开且灯亮")
	if "--shots" in OS.get_cmdline_user_args():
		for area in ["fish","forge","drain","lobby","beacon"]:
			var t=s.harbor.trail
			for gate in t.gates(area).values():
				if t.SEGMENTS[gate.dest].get("role")=="entry":
					await frame_at(area,gate.x-101,Route.Layout.floor_at(area,gate),area+"-entry")
		for area in ["berth","trestle","crane","relay","beacon","chain","booth","rooftank"]:
			await frame_at(area,778,Route.Layout.base(area),area+"-view")
		for i in Roads.LINKS.size():
			s.harbor.trail.arrive(Roads.LINKS[i][0])
			g._sync(true)
			Roads.enter(s,i,true)
			g._sync(true)
			for n in 28: g.step(1./60.)
			await shot("road-"+str(i))
			if i==0:
				var t=s.harbor.trail
				for side in ["w","e"]:
					t.road.index=Roads.hub(i,Roads.JUNCTION)
					s.feet.x=Roads.PORTALS[int(side=="e")]-97
					g._sync(true)
					for n in 26: g.step(1./60.)
					await shot("spur-"+side)
					Roads.take_spur(s,"road_spur_"+side)
					g._sync(true)
					for n in 26: g.step(1./60.)
					await shot("spur-back-"+side)
			Roads.exit_to(s,-1)
	# 站台结算到回店切镜之间，旧绘制可能已入队。
	s.harbor.trail.arrive("pump")
	Roads.enter(s,0,true)
	s.harbor.trail.road.index=Roads.hub(0,Roads.PLATFORM)
	s.feet.x=Roads.STOP_X
	g._sync(true)
	var stage=g.world.street.trail_stage
	check(stage._current(),"站台仍在当前街景")
	Route.cross(s,"road_stop","board")
	check(not s.away() and not stage._current(),"乘车回店后不绘制旧站台")
	await process_frame
	g.queue_free()
	await create_timer(.25).timeout
	print("Trail landmarks ",checks," checks, ",failed," failed")
	quit(int(failed>0))
