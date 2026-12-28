extends "res://tests/trail_access.gd"
## 先逐边核对开通后的双向脚点，再用实际移动和鼠标验证街口、门洞与楼梯间。

func edges() -> void:
	start(8)
	var s=g.s
	var t=s.harbor.trail
	for wing in t.Cases.FILES: t.cases[wing]=t.Cases.CLOSED
	for id in Access.DOORS: t.doors[id]="bolt"
	for edge in t.EDGES:
		if edge.latch!="": t.opened[edge.latch]=true
		for from:String in [edge.a,edge.b]:
			var to:String=edge.b if from==edge.a else edge.a
			var id:="trail_"+to
			var label:=from+" → "+to
			t.road={}
			t.arrive(from)
			var gate:Dictionary=t.gates()[id]
			var level:=Sections.floor_at(from,gate)
			s.level=(level+1)%4
			s.feet=Vector2(gate.x,765-150*s.level)
			s.harbor.cross(s,id)
			check(t.at==from and not t.road,label+" 禁止隔层过门")
			s.level=level
			s.feet=Vector2(gate.x,765-150*level)
			s.harbor.cross(s,id)
			var line:=Roads.between(from,to)
			if line>=0:
				check(t.road.get("line",-1)==line and s.level==level,label+" 直街接续")
				t.road.index=Roads.hub(line,Roads.EAST if gate.axis>0 else Roads.WEST)
				s.feet.x=Roads.BASE+(Roads.WIDTH if gate.axis>0 else 0)
				s.harbor.cross(s,"road_east" if gate.axis>0 else "road_west")
			check(t.at==to and not t.road,label+" 目标地段")
			if t.at!=to: continue
			var back:Dictionary=t.gates()["trail_"+from]
			var floor_id:=Sections.floor_at(to,back)
			check(s.feet==Vector2(gate.arrival,765-150*floor_id) and s.level==floor_id,label+" 反向门及踏面")
			check(t.current().left<=s.feet.x and s.feet.x<=t.current().right,label+" 不落在墙外")
			if gate.axis:
				check(level==floor_id and (s.feet.x-back.x)*gate.axis==t.INSET,label+" 同平面且留出返身距离")

func walk(from:String,to:String,axis:int,label:String) -> void:
	var m=g.world
	var t=g.s.harbor.trail
	var gate:Dictionary=t.gates(from)["trail_"+to]
	var room:bool=t.SEGMENTS[from].has("wing")
	place(from,gate.x-axis*49,Sections.floor_at(from,gate))
	settle(130)
	for i in 8: g.step(1./60.,axis)
	var foot:Vector2=m.stage.to_global(g.s.feet)
	var zoom:float=m.stage.scale.x
	await shot(label+"-0")
	g.step(1./60.,axis)
	check(t.at==to and m.facing==axis and m.player._phase=="walk",label+" 持续移动不换向、不收脚")
	check(m.transitioning() and m._curtain.material!=null and m.passage.continuous!=room,label+" 来路遮蔽")
	if not room:
		check(foot.distance_to(m.stage.to_global(g.s.feet))<20. and absf(m.stage.scale.x-zoom)<.03,label+" 户外脚点与画幅连续")
	await shot(label+"-1")
	for i in 5: g.step(1./60.,axis)
	await shot(label+"-2")
	settle(12)
	check(t.at==to and not m.transitioning() and m._curtain.material==null,label+" 没有自动折返或滞留遮幕")
	check(m._on_screen(g.s.feet) and m._on_screen(m.pin("trail_"+from)),label+" 看得见人和来路")
	await shot(label+"-3")

func doors() -> void:
	start(8)
	g._apply_access({"quiet_motion":false})
	if g.notice.visible and g.notice.text==g.s.flow.INTRO_LINE: g.step(g.countdown+.01)
	await walk("shop","laundry",1,"01-east")
	await walk("laundry","shop",-1,"02-west")
	await walk("villa_entry","villa_hall",1,"03-room")
	await walk("villa_hall","villa_entry",-1,"04-room-back")
	var s=g.s
	var m=g.world
	var keeper=m.building.keeper
	place("tower_entry",549,2)
	key(KEY_E)
	check(s.harbor.trail.at=="tower_watch" and s.level==1 and m.passage._direction==Vector2.UP,"塔楼局部二层换一层，实际向上")
	await shot("05-up")
	settle(23)
	key(KEY_E)
	check(s.harbor.trail.at=="tower_entry" and s.level==2 and m.passage._direction==Vector2.DOWN,"原门折返向下")
	check(m.facing==1 and absf(angle_difference(keeper.facing_goal,keeper.root.rotation.y))<.01,"折返首帧人物已朝楼内")
	await shot("06-down")
	place("laundry",544,1)
	m.camera(.1)
	key(KEY_E)
	check(s.harbor.area=="apartment" and m._curtain.material!=null and m._elapsed>=.62 and m._on_screen(s.feet),"街面进楼不从旧图做插值")
	await shot("07-into-site")
	settle(24)
	click(m.stage.to_global(m.pin("to_street")))
	g.step(1./60.)
	check(s.harbor.area=="street" and s.feet==Vector2(544,615) and m.facing==1 and m.player._phase=="idle","鼠标沿原门回来，不把坐标差当成一步")
	check(not m._moving and absf(angle_difference(keeper.facing_goal,keeper.root.rotation.y))<.01,"出楼首帧人物已朝街内")
	await shot("08-out-of-site")
	settle(24)
	g._apply_access({"quiet_motion":true})
	key(KEY_E)
	check(s.harbor.area=="apartment" and not m.transitioning() and m._curtain.material==null,"减弱动态直接过门")

func zoom_crossing() -> void:
	start(8)
	g._apply_access({"quiet_motion":false})
	var s=g.s
	var m=g.world
	m.follow=true
	m.zoom=1.
	for id in ["shop","pump"]:
		place(id,1356,1)
		settle(125)
		m.camera(.12)
		for i in 8: g.step(1./60.,1)
		var at:Vector2=m.stage.to_global(s.feet)
		var scale_at_gate:float=m.stage.scale.x
		g.step(1./60.,1)
		check(m.passage.continuous and m._elapsed<.62 and m.stage.to_global(s.feet).distance_to(at)<21.,id+" 过门继续手动变焦")
		check(absf(m.stage.scale.x-scale_at_gate)<.03,id+" 变焦不中断")
		for i in 35:
			g.step(1./60.,1)
			check(m._on_screen(s.feet),id+" 脚点留在画面里")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	edges()
	await doors()
	zoom_crossing()
	g.queue_free()
	await create_timer(.2).timeout
	print("Passage ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<1000))
