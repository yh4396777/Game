extends "res://tests/trail_access.gd"
## 同一天同一批脚点检查街端、楼板和墙边。可加 -- --shots 重拍。
const Frame=preload("res://world/night_frame.gd")
const Motion=preload("res://world/locomotion.gd")

func body_visible(label:String) -> void:
	var m=g.world
	var box:=Frame.rect(m).grow(-22.)
	var sole:Vector2=m.stage.to_global(m.player.position)
	var crown:Vector2=m.stage.to_global(m.player.position-Vector2(0,109))
	check(box.has_point(sole) and box.has_point(crown),label+" 人物全身留在画内 "+str(sole))

func frames() -> void:
	var m=g.world
	for sample in [["berth",845,1],["laundry",775,1],["laundry",623,2],
			["tower_cellar",510,1],["tower_entry",825,1],["tower_weights",1145,2],
			["dorm_store",660,2],["tower_roof",825,2],["villa_hall",365,1]]:
		var id:String=sample[0]
		place(id,sample[1],sample[2])
		var name:="%s-%d"%[id,sample[2]]
		settle(156)
		await shot(name)
		var mid:Vector2=m.stage.to_local(m.CENTER)
		print(name,"  center ",mid," zoom ",m.stage.scale.x," foot ",m.stage.to_global(m.player.position))
		body_visible(name)
		if id=="tower_cellar":
			check(m.stage.to_global(Vector2(446,615)).x<220.,name+" 左端给室内留出主体")
		if id=="tower_weights":
			check(m.stage.to_global(Vector2(1204,465)).x>1380.,name+" 右端留在实墙内")
		if id in ["laundry","tower_weights","dorm_store","tower_entry"]:
			var y:float=765.-150.*Sections.sections[id].base
			check(m._on_screen(Vector2(sample[1],y)) and m._on_screen(Vector2(sample[1],y-260)),name+" 两层落脚点与上层门框同屏")
		if id in ["tower_entry","villa_hall","dorm_store"]:
			m.camera()
			settle(48)
			await shot(name+"-wide")
			m.camera()
			settle(48)

func sections() -> void:
	var m=g.world
	var t=g.s.harbor.trail
	var joined:=0
	for id in Sections.sections:
		var section:Dictionary=Sections.sections[id]
		var row:Dictionary=t.SEGMENTS[id]
		place(id,row.left,section.base)
		g.s.run.patrols.clear()
		# 直接推进镜头，与巡逻和天气计时分开。看两侧极限脚点和整屋机位。
		m.bearings.age=m.bearings.DISPLAY
		for x in [row.left,row.right]:
			m.player.position.x=x
			for i in 6: m.lens.track(m,.25,true)
			body_visible(id+str(x))
		m.follow=false
		m.lens.track(m,1.,true)
		for x in [row.left,row.right]:
			check(m._on_screen(Vector2(x,765-section.base*150)) and m._on_screen(Vector2(x,645-section.top*150)),id+" 全景包含两侧通路")
		m.follow=true
		m.player.position=g.s.feet
		var scene=m.street.trail_stage
		for n in [0,2]:
			var block=scene._blocks[n]
			if not block.visible: continue
			joined+=1
			var other:String=block._row.id
			var gate:Dictionary=t.gates()["trail_"+other]
			check(gate.open and gate.axis==n-1 and not row.has("wing") and Roads.between(id,other)<0,id+" 只在已通街口接相邻外墙")
			var p:Vector2=block.position+block._scene.position+Vector2(gate.arrival,0)
			check(is_equal_approx(p.x,gate.x),id+" 接续后的门楣坐标")
			var boundary:float=block.position.x if n==2 else block.get_rect().end.x
			check(absf(gate.x-boundary)==t.INSET*.5,id+" 两侧各让出半步")
	print("Night views ",Sections.sections.size()," street fronts ",joined)
	check(joined>=24,"逐条检查双向相邻街面")

func motion() -> void:
	var m=g.world
	for hz:int in [30,60,120]:
		place("berth",480,1)
		settle(153)
		var last:Vector2=m.stage.to_local(m.CENTER)
		var lead:=0.
		var dt:=1./hz
		for i in hz*2:
			var dir:=1 if i<hz else -1
			m.navigate(dt,dir,false,Motion.SPRINT)
			m.update_view(dt,true)
			var mid:Vector2=m.stage.to_local(m.CENTER)
			check(mid.distance_to(last)<dt*935.,"加速折返没有跳切 "+str(hz))
			if i==hz-1: lead=mid.x-m.player.position.x
			last=mid
			body_visible("折返")
		check(lead>35. and lead<122.,"前方留白 "+str(hz)+" "+str(lead))
	# 站在楼梯入口后上楼再原路下楼，检查折返时是否来回升降。
	place("laundry",775,1)
	settle(155)
	for axis in [1,-1]:
		m.stairs(axis)
		var last:float=m.stage.to_local(m.CENTER).y
		var path:=0.
		for i in 180:
			m.navigate(1./60.,0,false)
			m.update_view(1./60.,true)
			var y:float=m.stage.to_local(m.CENTER).y
			path+=absf(y-last)
			last=y
			body_visible("楼梯")
		check(path<34. and not m.stair,"楼梯两端保持同框 "+str(path))
		settle(40)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(8)
	if g.notice.visible: g.step(g.countdown+.01)
	await frames()
	motion()
	sections()
	g.queue_free()
	await create_timer(.18).timeout
	print("Night framing ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<1000))
