extends "res://tests/trail_walk.gd"
const Roads=preload("res://raid/avenues.gd")
const Access=preload("res://raid/trail_access.gd")

func place(segment:String,x:int,level:int) -> void:
	var s=g.s
	s.harbor.trail.road={}
	s.harbor.trail.arrive(segment)
	s.level=level
	s.feet=Vector2(x,765-150*level)
	s.harbor.TrailRun._land(s)
	g._sync(true)
	settle(4)

func start(day:int) -> void:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=day
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=day
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="","从铺门出发")
	g._sync(true)
	settle()

func methods() -> void:
	start(9)
	var s=g.s
	var t=s.harbor.trail
	place("laundry",905,1)
	key(KEY_E)
	check(t.at=="laundry" and t.doors.is_empty(),"涨潮封井")
	check(g.notice.visible and "井盖" in g.notice.text,"看见井口被挡的原因")
	approach("bypass_pipe")
	check(t.at=="pump" and s.level==2 and t.doors.is_empty(),"水管高处落地，主门仍锁")
	approach("bypass_pipe")
	check(t.at=="laundry" and s.level==2,"爬管可折返")
	place("laundry",1405,1)
	key(KEY_E)
	check(g.panel.page=="barrier" and not g.panel._choices,"贴着门检查")
	gate_key(true)
	check(not g.panel.card.holding() and "金属板" in g.panel.card._reason,"没带工具")
	gate_key(false)
	key(KEY_ESCAPE)
	check(t.at=="laundry" and s.body.stamina==100 and t.doors.is_empty(),"查看后放弃")
	check(s.inv.add("metal","bag",81,"随身工具")!="","装入撬门工具")
	key(KEY_E)
	gate_key(true)
	settle(60)
	check(g.panel.card.holding() and t.at=="laundry" and t.doors.is_empty(),"撬门未完成前不放行")
	key(KEY_ESCAPE)
	gate_key(false)
	check(g.world.gate_work.is_empty() and t.doors.is_empty(),"停手后未开闩")
	key(KEY_E)
	gate_key(true)
	settle(180)
	gate_key(false)
	check(t.at=="pump" and t.doors.get("laundry")=="pry" and Access.tool(s)!="" and s.body.stamina==100,"撬开不毁工具")
	restore_probe("撬门")
	settle(36)
	place("turntable",1405,2)
	key(KEY_E)
	key(KEY_DOWN)
	gate_key(true)
	check(g.panel.card.action=="smash","开始撞门")
	settle(54)
	gate_key(false)
	check(t.at=="forge" and t.doors.get("turntable")=="smash" and s.body.stamina==88,"破门耗体力")
	check(s.run.patrols.any(func(a):return a.state=="alert" and a.floor==s.level),"巨响惊动当层巡逻")
	g.command("gate/smash")
	check(s.body.stamina==88,"重放输入不重复扣除")
	restore_probe("破损")
	place("loom",1405,1)
	s.body.stamina=3
	key(KEY_E)
	key(KEY_DOWN)
	gate_key(true)
	check(not g.panel.card.holding() and "体力不足" in g.panel.card.cost(),"体力不足")
	gate_key(false)
	key(KEY_ESCAPE)
	var snap:Dictionary=t.dump()
	snap.doors.loom="invalid"
	check(not t.restore(snap),"无效门状态")
	for id in Access.DOORS:
		var row:Dictionary=Access.DOORS[id]
		for end in [id,row.to]:
			place(end,825,Sections.base(end))
			var map:Dictionary=g.world.places
			for route in Access.routes(s):
				for other in map:
					if other==route or map[other][1]!=map[route][1]: continue
					check(absf(map[other][0]-map[route][0])>94,"入口脚点分开 "+end+":"+route+"/"+other)

func branch_doors() -> void:
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	for n in 60:
		if t.road.index==Roads.JUNCTION and s.feet.x>=390: break
		g.step(.09,1)
	settle()
	check(m.places.has("road_spur_w") and m.places.has("road_spur_e"),"同街两处支巷")
	if not m.places.has("road_spur_w"): return
	var door:Vector2=m.stage.to_global(m._objects.road_spur_w.get_center())
	click(door)
	g.step(.03,-1)
	check(m.goal=="" and t.road.index==Roads.JUNCTION,"走开取消进巷")
	click(m.stage.to_global(m._objects.road_spur_w.get_center()))
	settle(63)
	check(t.road.index==Roads.spur(0,false) and m.places.has("road_folk"),"点西门到印花作坊裁缝处")
	if not m.places.has("road_spur_back"): return
	restore_probe("印花作坊侧巷")
	await shot("avenue-spur")
	approach("road_spur_back")
	check(t.road.index==Roads.JUNCTION,"印花作坊原门折返")
	for n in 64:
		if s.feet.x>=Roads.PORTALS[1]-15: break
		g.step(.05,1)
	settle()
	await shot("avenue-junction")
	key(KEY_E)
	check(t.road.index==Roads.spur(0,true) and m.places.has("road_folk"),"键盘东门到红砖渠面包师处")
	restore_probe("红砖渠侧巷")
	approach("road_spur_back")
	check(t.road.index==Roads.JUNCTION and s.feet.x>900,"原门返回直街东侧")

func long_street() -> void:
	start(8)
	var s=g.s
	var t=s.harbor.trail
	place("pump",1401,1)
	g.step(.04,1)
	check(t.road=={"line":0,"index":Roads.WEST},"跨区进入卸盐路")
	if t.road.is_empty(): return
	g.step(.04,-1)
	check(t.at=="pump" and t.road.is_empty(),"起点反穿")
	g.step(.22,1)
	check(t.road.index==Roads.WEST,"直街入口能取物资")
	var bin_id:=Roads.bin_id(t.road)
	check(g.world.places.has(bin_id) and s.inv.list_at(bin_id).size()>0,"长街物资")
	if bin_id!="":
		approach(bin_id)
		check(g.panel.page=="pack" and g.panel.arg==bin_id,"长街翻找")
		key(KEY_F)
		key(KEY_ESCAPE)
		restore_probe("长街物资")
	await branch_doors()
	for n in 80:
		if t.road.is_empty() or t.road.index==Roads.PLATFORM: break
		g.step(.09,1)
	check(not t.road.is_empty() and t.road.index==Roads.PLATFORM and g.world.places.has("road_stop"),"首个返程站")
	if not g.world.places.has("road_stop"): return
	restore_probe("长街返程站")
	approach("road_stop")
	check(s.away() and t.platform.is_empty() and button("back") and button("back").has_focus(),"站牌先看回车去向，默认留在街上")
	await shot("platform-review")
	key(KEY_ESCAPE)
	g.command("board_home")
	check(s.away() and t.platform.is_empty(),"撤销后的确认无效")
	key(KEY_E)
	press("board_home")
	check(not s.away() and t.road.is_empty() and t.platform=={"line":0,"index":Roads.PLATFORM},"车站结算")
	s.day.day+=1
	s.flow.acknowledged=s.day.day
	s.day.raid="fresh"
	s.day.hour=18
	check(s.enter("trail")=="","再出发")
	g._sync(true)
	cross_edge(1,"laundry")
	approach("road_board")
	check(t.road==t.platform and s.feet.x==827,"次夜只接上次回程站")
	settle()
	key(KEY_E)
	key(KEY_ENTER)
	check(s.away() and not g.panel.visible and t.road==t.platform,"下车后连按不消耗这一晚")
	await shot("avenue-stop")
	restore_probe("跨夜续走")
	for n in Roads.LINKS.size():
		var pair:Array=Roads.LINKS[n]
		place(pair[0],1405,Sections.sections[pair[0]].east)
		key(KEY_E)
		check(t.road=={"line":n,"index":Roads.hub(n,Roads.WEST)},"进入 "+Roads.NAMES[n])
		if t.road.is_empty(): continue
		t.road.index=Roads.hub(n,Roads.EAST)
		# 偶数路线模拟恰好在边界读档，按住向外也应离开。
		s.feet.x=Roads.BASE+Roads.WIDTH-n%2
		g._sync(true)
		g.step(.04,1)
		check(t.road.is_empty() and t.at==pair[1],"走出 "+Roads.NAMES[n])
		g.step(.24,-1)
		check(t.road=={"line":n,"index":Roads.hub(n,Roads.EAST)},"西行 "+Roads.NAMES[n])
		restore_probe("长街西行")
	var seconds:=Roads.SHORT_COUNT*Roads.WIDTH*Roads.LINKS.size()/332.
	check(seconds>45 and seconds<80,"正常步速五条直街合计约一分钟")
	print("Avenue distance ",Roads.SHORT_COUNT*Roads.WIDTH*Roads.LINKS.size()," px / 332 = ",seconds,"s (no stops)")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await methods()
	await long_street()
	g.queue_free()
	await create_timer(.2).timeout
	print("Trail access ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<70))
