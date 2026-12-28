extends "res://tests/trail_access.gd"
## 连走铺门、巷口、公寓和原门。过门和取消都要检查下一次输入。

func corner() -> void:
	start(8)
	var s=g.s
	var m=g.world
	var t=s.harbor.trail
	var b=m.bearings
	check(b.current=="铺门口" and b.origin=="","新一晚没有虚构来路")
	if g.notice.visible and g.notice.text==s.flow.INTRO_LINE: g.step(g.countdown+.01)
	var before:=Vector2.ZERO
	var scale_at_gate:=0.
	for i in 480:
		before=m.stage.to_global(s.feet)
		scale_at_gate=m.stage.scale.x
		g.step(1./60.,1)
		if t.at=="laundry": break
	check(t.at=="laundry" and m.passage.continuous and m.facing==1,"从铺门口一直向右走进晾衣巷")
	check(before.distance_to(m.stage.to_global(s.feet))<20. and absf(m.stage.scale.x-scale_at_gate)<.03,"接缝处脚点与倍率连续")
	settle(15)
	check(b.current=="晾衣巷" and b.origin=="铺门口","连续走进巷子，能认出来路")
	var entry:float=m.stage.scale.x
	check(absf(entry-scale_at_gate)<.1 and m._on_screen(m.pin("trail_shop")) and m._on_screen(m.pin("path_site")),"进巷看得见来路和公寓门")
	await shot("01-lane")
	var low:=entry
	var jump:=0.
	for i in 137:
		var last:float=m.stage.scale.x
		g.step(1./60.)
		low=minf(low,m.stage.scale.x)
		jump=maxf(jump,absf(last-m.stage.scale.x))
	check(low>entry-.10 and jump<.04 and m._on_screen(s.feet),"停步可逐渐推近，同层接续不先拉远或突然变焦")
	check(b.name_for(m,"trail_shop")=="铺门口" and b.name_for(m,"trail_pump")=="钉板门","回头能认门，另一端不泄露未到地名")
	check("压力表" not in b.name_for(m,"story_coat"),"夹在晒衣绳上的相片")
	approach("path_site")
	settle(24)
	check(b.origin=="晾衣巷" and b.current==s.harbor.title() and s.harbor.area=="apartment","室内第一眼保留街名")
	check(m._on_screen(m.pin("to_street")) and m.stage.scale.x<2.1,"先让玩家看见门和楼层")
	await shot("02-apartment")
	var age:float=b.age
	m.refresh()
	check(b.age==age and b.origin=="晾衣巷","刷新场景不能重播进门")
	var apartment:String=b.current
	settle(135)
	check(m.stage.scale.x>2.2 and m._on_screen(s.feet),"室内停步后收近")
	await shot("03-closer")
	click(m.stage.to_global(m.pin("to_street")))
	settle(90)
	check(s.harbor.area=="street" and b.current=="晾衣巷" and b.origin==apartment,"鼠标点原门回到晾衣巷")
	check(t.at=="laundry" and s.feet.x==t.current().door and m.facing==1,"在公寓门前朝巷内落地")
	await shot("04-return")
	cross_edge(-1,"shop")
	settle(20)
	check(b.origin=="晾衣巷" and b.current=="铺门口" and m.facing==-1,"反向回铺保留行进方向")
	await shot("05-shop")

func interrupt() -> void:
	start(8)
	var m=g.world
	var s=g.s
	place("laundry",1255,1)
	settle(36)
	var door:="trail_pump"
	for action in ["right","pause","focus","axis","early"]:
		var point:Vector2=m.stage.to_global(m.pin(door))
		click(point)
		check(m.goal==door and m.destination==1,"点击门启动靠近 "+action)
		match action:
			"right": click(point,MOUSE_BUTTON_RIGHT)
			"pause":
				key(KEY_ESCAPE)
				check(g.paused,"暂停打断靠近")
				key(KEY_ESCAPE)
			"focus":
				g._background(true)
				g._background(false)
				key(KEY_ESCAPE)
			"axis": g.step(.03,-1)
			"early":
				for i in 40:
					g.step(1./60.)
					if m.nearby()==door: break
				check(m.nearby()==door and m.goal==door,"尚未到点击的中心，已伸手够得到")
				key(KEY_E)
				check(g.panel.page=="barrier","E 提前接手")
				key(KEY_ESCAPE)
		check(not g.paused and not g.panel.visible and m.goal=="" and m.destination==-1,"取消后没有残余动作 "+action)
		var pos:Vector2=s.feet
		settle(50)
		check(pos==s.feet and not g.panel.visible and s.harbor.trail.at=="laundry","没有继续走、重开或换区 "+action)
	check(s.body.stamina==100 and s.harbor.trail.doors.is_empty(),"没选破门不扣体力")
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	place("laundry",1227,1)
	settle(22)
	check(m.bearings.target=="story_coat" and "相片" in m.bearings.name_for(m,"story_coat"),"只指向眼前的实物")
	await shot("06-photo-large")
	place("pump",674,1)
	settle(25)
	check("压力表" in m.bearings.name_for(m,"story_gauge"),"表盘和转轮可辨")
	await shot("07-pump-large")

func spur() -> void:
	start(8)
	var s=g.s
	var b=g.world.bearings
	place("pump",1401,1)
	g.step(.04,1)
	settle(20)
	check(b.current=="卸盐路" and b.origin=="老泵房","直街入口标路名")
	var age:float=b.age
	for i in 240:
		g.step(1./60.,1)
		if g.world.places.has("road_spur_w"): break
	check(b.current=="卸盐路" and b.age>age and b.origin=="老泵房","连续街面跨块不重播牌子")
	approach("road_spur_w")
	settle(30)
	check(b.current=="印花作坊" and b.origin=="卸盐路","同站号的侧巷单独认路")
	await shot("08-spur")
	approach("road_spur_back")
	settle(30)
	check(b.current=="卸盐路" and b.origin=="印花作坊","侧门折返")
	await shot("09-spur-back")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await corner()
	await interrupt()
	await spur()
	g.queue_free()
	await create_timer(.2).timeout
	print("Scene intent ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<40))
