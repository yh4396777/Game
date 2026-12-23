extends "res://tests/trail_access.gd"
## 在真实地图上检查每个同景上下通道。方向、交互、鼠标和跨层自动寻路共用路径。
const Routes=preload("res://raid/vertical_routes.gd")
const Scheme=preload("res://world/scene_light.gd")
const Data=preload("res://core/content.gd")
var seen:={}
var jumps:=0
var count:=0
var minimum:=INF

func clearance(id:String) -> void:
	var points:Dictionary=g.world.places
	for way in ["level_up","level_down","level_drop","road_steps"]:
		if not points.has(way): continue
		for other in points:
			if other==way or points[way][1]!=points[other][1]: continue
			var gap:=absf(points[way][0]-points[other][0])
			minimum=minf(minimum,gap)
			check(gap>94.,id+" 入口重叠 "+other)

func traverse(id:String,kind:String,dir:int) -> void:
	var m=g.world
	var s=g.s
	var start_level:int=s.level
	var expect:=Routes.point(s,dir,"drop" if kind=="drop" else "normal")
	check(not expect.is_empty() and expect.kind==kind,id+" 通行方式")
	if expect.is_empty(): return
	clearance(id)
	var entered:=false
	var previous:=0. if dir>0 else 1.
	var extent:=0.
	for i in 360:
		m.navigate(.02,0,false)
		if m.stair:
			if not entered:
				check(m.vertical_kind==kind and s.feet.x==expect.entry,id+" 从入口开始")
				entered=true
				m.stairs(-dir)
				check(m.stair==dir,id+" 空中不能反向")
			extent=maxf(extent,absf(m.player.position.x-expect.x))
			check((m.vertical_progress-previous)*dir>=-.001 and s.level==start_level and s.feet.x==expect.entry,id+" 跨层不改存档脚点")
			previous=m.vertical_progress
		elif entered: break
	check(entered and not m.stair and s.level==start_level+dir and s.feet==Vector2(expect.exit,765-150*s.level),id+" 到达对应层")
	check(m.vertical_kind=="" and m.vertical_choice=="",id+" 清空动作")
	if kind=="lift": check(extent<.01,id+" 轿厢不横移")
	if kind=="spiral": check(extent>=51.,id+" 旋梯环绕")
	seen[kind]=true
	m.update_view(.4,true)

func test_section(id:String,row:Dictionary) -> void:
	count+=1
	var s=g.s
	var m=g.world
	place(id,row.stair,row.base)
	# 本组隔离巡逻。交锋和静步从 patrol_sense、road_decks 单独走。
	s.run.patrols.clear()
	check(m.places.has("level_up") and not m.places.has("level_drop"),id+" 下层只给上行")
	check(m.street.trail_stage.inside==(row.scene in ["works","loft","tunnel"]),id+" 室内遮雨")
	if m.street.trail_stage.inside: check(not m.player._exposed,id+" 室内人物不淋雨")
	key(KEY_W)
	traverse(id,row.climb,1)
	check(m.places.has("level_down") and m.places.has("level_drop")==row.has("drop"),id+" 上层入口")
	if row.has("drop"):
		jumps+=1
		var path:=Routes.point(s,-1,"drop")
		check(Routes.point(s,-1,"normal").kind!=path.kind and path.kind=="drop",id+" 正常路线仍通")
		place(id,path.entry,row.top)
		s.run.patrols.clear()
		var target:Vector2=m.pin("level_drop")
		check(m.at_pointer(target)=="level_drop",id+" 下落口可点击")
		if jumps%2: key(KEY_S)
		else: click(m.stage.to_global(target))
		traverse(id,"drop",-1)
		check(not m.places.has("level_drop") and Routes.point(s,1,"drop").is_empty(),id+" 不能反跳")
		var entrance:Vector2=m.pin("level_up")
		if m.stage.to_global(entrance).x>0 and m.stage.to_global(entrance).x<1600:
			check(m.at_pointer(entrance)=="level_up",id+" 点击返回路线")
			click(m.stage.to_global(entrance))
		else: m.request("level_up")
		traverse(id,row.climb,1)
	else:
		var target:Vector2=m.pin("level_down")
		check(m.at_pointer(target)=="level_down",id+" 常规下行可点击")
	if row.has("drop"): g.world.stairs(-1,"normal")
	else: key(KEY_E)
	traverse(id,row.climb,-1)

func auto_route() -> void:
	var row:Dictionary=Sections.sections.pump
	place("pump",row.drop-36,row.top)
	var m=g.world
	g.s.run.patrols.clear()
	var id:String=g.s.harbor.trail.current().bin
	m.request(id)
	key(KEY_W)
	check(m.goal==id and m.destination==row.base,"顶层误按上行不改已选目标")
	check(m.vertical_choice=="normal","自动拾取不替玩家选择单向口")
	traverse("pump",row.climb,-1)
	for i in 160:
		if m.goal=="": break
		m.navigate(.02,0,false)
	check(m.goal=="" and g.panel.visible,"自动走到楼下柜前并打开")
	g.panel.clear()
	place("pump",row.drop-36,row.top)
	var guard:Dictionary=g.s.run.patrols[0]
	guard.x=row.drop+125.
	guard.state="walk"
	key(KEY_S)
	for i in 5: g.step(.02)
	var p:Vector2=m.player.position
	check(m.stair==-1 and m.vertical_kind=="drop","落下过程中")
	g.show_page("pack","bag")
	g.step(.12)
	check(m.player.position==p,"开包暂停下落")
	g.panel.clear()
	for i in 80:
		g.step(.02)
		if not m.stair: break
	check(not m.stair and g.s.level==row.base,"关闭背包继续落地")
	check(m.landing_impact>0. and guard.get("sense",{}).get("task")=="listen","落在软袋上，近处巡逻听声")
	restore_probe("跳下落地")

func long_roads() -> void:
	var s=g.s
	var m=g.world
	var t=s.harbor.trail
	var decks=s.harbor.TrailRun.Decks
	var journeys:=0
	for line in Roads.LINKS.size():
		t.arrive(Roads.LINKS[line][0])
		Roads.enter(s,line,true)
		var base:int=decks.street(s)
		for index in Roads.COUNT:
			t.road.index=index
			var profile:Dictionary=decks.profile(t.road,index)
			if not profile.get("stairs",false): continue
			for dir in [profile.offset,-profile.offset]:
				s.level=base if dir==profile.offset else base+profile.offset
				var path:=Routes.point(s,dir)
				s.feet=Vector2(path.entry,765-150*s.level)
				m.refresh(true)
				clearance(str([line,index]))
				m.stairs(dir)
				for step in 160:
					m.navigate(.06,0,journeys%2==0)
					if not m.stair: break
				check(not m.stair and decks.valid(s) and s.feet==Vector2(path.exit,765-150*s.level) and decks.change(s)==-dir,"长街往返 "+str([line,index,dir]))
				journeys+=1
	check(journeys==640,"160 条绕行，每条两端双向实走")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(8)
	g.s.harbor.trail.platform={"line":0,"index":29}
	for id in Sections.sections:
		var row:Dictionary=Sections.sections[id]
		if row.top!=row.base: test_section(id,row)
	check(seen.size()==7 and count>=27 and jumps>=10,"六种双向通路和独立单向口")
	auto_route()
	long_roads()
	print("Minimum entry gap ",minimum)
	var data:=Data.table("scene_light")
	data.overrides["trail/bogus"]={"light":1.}
	check(Scheme.validate(data,Sections.sections,Data.table("night").places)!="","拦截悬空配色")
	data=Data.table("scene_light")
	data.profiles.works.light=-1.
	check(Scheme.validate(data,Sections.sections,Data.table("night").places)!="","拦截错误亮度")
	print("Street levels ",count," sections, ",jumps," drops, ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(1 if failed else 0)
