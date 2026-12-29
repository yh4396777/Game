extends SceneTree
## 用真实夹层落点和街面巡逻走听声、调查、回岗，不依赖渲染或即时键盘状态。
const Session=preload("res://core/session.gd")
const Bell=preload("res://raid/pull_bell.gd")
const Folk=preload("res://raid/road_folk.gd")
const Breach=preload("res://raid/yard_breach.gd")
const Roads=Folk.Roads
const Decks=Folk.Decks
var s
var checks:=0
var failed:=0

func check(ok:bool,reason:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(reason)

func place(line:int,stop:int,n:int) -> Dictionary:
	var t=s.harbor.trail
	t.arrive(Roads.LINKS[line][0])
	t.road={"line":line,"index":stop*Roads.SPAN+n}
	var deck:=Decks.profile(t.road,t.road.index)
	s.level=Decks.street(s)+deck.offset
	var row:Dictionary=s.harbor.TrailRun.StreetLife.fixture(s)
	s.feet=Vector2(row.get("x",0),765-150*s.level)
	Roads._arrive(s)
	return row

func streets() -> void:
	var levels:={}
	var posted:=0
	var t=s.harbor.trail
	for line in Roads.LINKS.size():
		# 每条长街是独立的边界试验。不能把所有街道、双向和空岗串进同一个滤罐。
		s.run.remaining=s.run.air_capacity
		for stop in 16:
			for n:int in [17,49]:
				var row:=place(line,stop,n)
				var street:=Roads.name_of(t.road)
				var site:=Folk.Yards.find_site(line,t.road.index)
				# 初访时按街名和设施的设岗位置独立核对，不拿实际到场人数当预期。
				var watch:int=Folk.Yards.SITES[site].watch if site!="" else t.People.POSTS[line].get(street,-1)
				check(row.get("kind")=="bell",street+" 夹层有铃")
				check(s.run.patrols.size()==int(n==watch),street+" 街面人数与岗位相符")
				if row.get("kind")!="bell": continue
				if n!=watch:
					for side in [-1,1]:
						s.feet.x=row.x+47.*side
						check(Bell.use(s,side)=="" and s.run.patrols.is_empty(),street+" 空岗拉铃无人应答")
						s.run.tick(.42,s.feet.x,s.level,true)
						check(s.run.patrols.is_empty() and not s.harbor.patrols.has(Roads.key(t)),street+" 空岗不会补人或留下巡逻记录")
					continue
				if s.run.patrols.is_empty(): continue
				posted+=1
				levels[s.level-Decks.street(s)]=true
				var guard:Dictionary=s.run.patrols[0]
				guard.x=800.
				var dir:=1 if n==17 else -1
				var goal:=Folk.Watch.EAST if dir>0 else Folk.Watch.WEST
				s.feet.x+=47.*dir
				check(Bell.use(s,dir)=="嗒。","边界可拉")
				var sense:Dictionary=guard.get("sense",{})
				check(sense.get("task")=="listen" and sense.get("point")==goal,"面向决定街面声源")
				var saved:=guard.duplicate(true)
				check(Bell.use(s,-dir)=="" and guard==saved,"连按不改目标")
				s.feet.x+=120.*dir
				s.run.tick(.42,s.feet.x,s.level,true)
				sense=guard.get("sense",{})
				check(sense.get("task")=="search" and sense.get("point")==goal and (guard.x-800.)*dir>0.,"走向原声源")
	var expected:=Folk.Yards.SITES.size()
	for posts in t.People.POSTS: expected+=posts.size()
	check(posted==expected and posted<Roads.LINKS.size()*32,"走遍所有设施和街道岗哨，也检查空岗")
	check(levels.has(-1) and levels.has(1),"楼上和地下夹层")

func protected() -> void:
	var row:=place(0,0,17)
	var guard:Dictionary=s.run.patrols[0]
	var feet:Vector2=s.feet
	var level:int=s.level
	s.feet.x+=47.1
	check(Bell.use(s,1)=="","距离不够")
	s.feet=feet+Vector2(0,150)
	check(Bell.use(s,1)=="","脚点仍在别层")
	s.level=Decks.street(s)
	s.feet=Vector2(row.x,765-150*s.level)
	check(Bell.use(s,1)=="","街面不能拉夹层铃")
	s.level=level
	s.feet=feet
	check(Bell.use(s,0)=="","无朝向")
	for cycle in ["carry","hit","shot"]:
		s.run.encounter.cycle=cycle
		check(Bell.use(s,1)=="","交接或战斗中")
	s.run.encounter.cancel()
	s.run.health=0
	check(Bell.use(s,1)=="","倒地不能拉铃")
	s.run.health=3
	var base:=guard.duplicate(true)
	for patch in [{"gone":true},{"marks":0},{"live":true},{"state":"alert"},{"state":"rush"},
			{"state":"leave"},{"state":"rest","delay":.45},{"floor":level}]:
		guard.assign(base)
		guard.merge(patch,true)
		var saved:=guard.duplicate(true)
		check(Bell.use(s,1)=="" and guard==saved,"不唤回或中断 "+str(patch))
	s.run.patrols.clear()
	check(Bell.use(s,-1)=="" and s.run.patrols.is_empty(),"空岗不补人")

func previous_sound(broken:bool) -> void:
	var t=s.harbor.trail
	var site:Dictionary=Folk.Yards.SITES.relay
	s.harbor.patrols.clear()
	t.arrive(Roads.LINKS[site.line][0])
	t.road={"line":site.line,"index":site.stop*Roads.SPAN+(16 if broken else 15)}
	s.level=Decks.street(s)
	s.feet=Vector2(Folk.PEOPLE[site.line].x-Folk.GAP,765-150*s.level)
	Roads._arrive(s)
	if broken: Breach._alert_watch(s,site)
	else: check(Folk.use(s)!="","街坊先摇调车铃")
	place(site.line,site.stop,site.watch)
	var guard:Dictionary=s.run.patrols[0]
	var goal:float=Roads.BASE if broken else Folk.Watch.WEST
	check(guard.get("sense",{}).get("point")==goal,"进街后保留既有声源")
	s.run.tick(.3,s.feet.x,s.level,true)
	var prior:=guard.duplicate(true)
	check(Bell.use(s,1)=="" and guard==prior,"不顶替正在进行的调查")
	s.run.tick(5.3,s.feet.x,s.level,true)
	check(Bell.use(s,1)=="嗒。","回岗以后可以再次引开")
	s.run.restore(JSON.parse_string(JSON.stringify(s.run.dump())))
	s.run.link(s)
	s.run.tick(.31,s.feet.x,s.level,true)
	var sense:Dictionary=s.run.patrols[0].get("sense",{})
	check(sense.get("task")=="search" and sense.get("point")==Folk.Watch.EAST,"读档保留牵索铃目标")

func _initialize() -> void:
	s=Session.new()
	s.start(352)
	s.day.day=4
	s.day.shop="closed"
	s.day.hour=18
	preload("res://tests/trading_fixture.gd").prepare(s)
	check(s.enter("trail")=="","进入夜探")
	streets()
	protected()
	previous_sound(false)
	previous_sound(true)
	print("Pull bell ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<825))
