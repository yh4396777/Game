extends "res://tests/trail_access.gd"
const Yards=preload("res://raid/yards.gd")
const Decks=preload("res://raid/road_decks.gd")
var count:=0
var max_gap:=0.
var contacts:=0
const Puzzles=Yards.Puzzles
const SOLUTIONS:={"relay":[0,1,2],"tank":[0,1,0,1,2,1,0,1],"cinema":[1,0,0,0]}

func possible() -> void:
	# 从初态遍历每种可达的误操作，再反向标记能解开的状态，避免死局。
	for key in SOLUTIONS:
		var todo:=[Puzzles.CONFIG[key].initial]
		var parents:={}
		var reverse:=[]
		var visited:={}
		while todo:
			var n:int=todo.pop_back()
			if visited.has(n): continue
			visited[n]=true
			if Puzzles.solved(key,n):
				reverse.append(n)
				continue
			for i in 3:
				var after:=Puzzles.shift(key,n,i)
				if not parents.has(after): parents[after]=[]
				parents[after].append(n)
				todo.append(after)
		while reverse:
			var n:int=reverse.pop_back()
			if not visited.has(n): continue
			visited.erase(n)
			reverse.append_array(parents.get(n,[]))
		check(visited.is_empty(),key+" 误操作能恢复")

func solve(id:String) -> void:
	var m=g.world
	var t=g.s.harbor.trail
	var step:int=Puzzles.CONFIG[id].step
	var phase:=0
	for lever in SOLUTIONS[id]:
		var action:String=Puzzles.LEVERS[lever]
		var p:Vector2=m.stage.to_global(m._objects[action].get_center())
		check(Rect2(0,0,1600,900).has_point(p),"现场能看到扳柄")
		if phase%2==0:
			click(p)
		else:
			m.request(action)
		for frame in 148:
			settle(1)
			var gap:float=m.building._works.grip_error
			if gap>=0.:
				contacts+=1
				max_gap=maxf(max_gap,gap)
			if m.goal=="" and frame>80: break
		phase+=1
		if phase!=SOLUTIONS[id].size():
			check(t.settings.has(id) and t.yards.get(id,0)==step,"中途保留读数 "+id)
			restore_probe(id+" 读数")
			if phase==1: await photograph(id+"-partial")
	check(not t.settings.has(id) and t.yards.get(id,0)==step+1,"解开后仅保留通路 "+id)


func photograph(id:String) -> void:
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var path:=OS.get_environment("FOG_YARD_SHOTS")
	if path=="": path="user://yards"
	DirAccess.make_dir_recursive_absolute(path)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg(path.path_join(id+".jpg"),.94)==OK,"保留机位")

func move_to(site:Dictionary,job:Array,dx:int) -> void:
	var s=g.s
	var t=s.harbor.trail
	var r:Dictionary=t.road
	r.index=site.stop*Roads.SPAN+job[0]
	var row:=Decks.profile(r,r.index)
	check(not row.is_empty() and not row.stairs,"新增通口不顶替旧路")
	s.level=Decks.street(s)+row.offset*job[1]
	s.feet=Vector2(job[2]+dx,765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle()

func return_drum(id:String,site:Dictionary)->void:
	var s=g.s
	var t=s.harbor.trail
	var machinery=s.harbor.TrailRun.StreetLife
	var drum:Dictionary=machinery.fixture(s)
	check(drum.get("kind")=="haul" and g.world.places.has("street_fixture"),id+" 修复后有回程索")
	if not drum.has("berth"): return
	var wanted:int=46 if site.watch==17 else 7
	var name_id:=Roads.bin_id({"line":site.line,"index":site.stop*Roads.SPAN+wanted})
	check(drum.source==name_id and absi(drum.x-g.world.places.road_steps[0])>=140,"回程索连对面原箱，不挤检修阶")
	check(not machinery.cable(s),id+" 不能站在轴前隔空拉")
	if id=="print": await shot("works-drum")
	approach("street_fixture")
	var line:Dictionary=machinery.cable(s)
	check(g.panel.page=="salvage" and g.panel.arg=="street_fixture" and line.get("loc")==name_id and line.direct,id+" 一台绞盘只默认挂对面那条索")
	check(s.harbor.TrailRun.manifest(s,line).size()>=1 and t.due(name_id,s.day.day),id+" 未摇之前看得到货签，未记账")
	key(KEY_ESCAPE)
	check(not g.panel.visible and t.due(name_id,s.day.day) and not s.inv.list_at(name_id),id+" 放开不出货")
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and machinery.cable(copy)==line,id+" 同版续玩是同站、同层、同方向")
	if id in preload("res://raid/yard_breach.gd").PARTS:
		copy.harbor.trail.breaches[id]=true
		check(not machinery.cable(copy) and not copy.harbor.TrailRun.haul(copy,line),id+" 断轴只放梯不带货")

func trial(id:String) -> void:
	start(9)
	var site:Dictionary=Yards.SITES[id]
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	t.arrive(Roads.LINKS[site.line][0])
	Roads.enter(s,site.line,true)
	if site.work.size()>1:
		move_to(site,site.work.back(),0)
		key(KEY_E)
		check(t.yards.is_empty() and not Decks.change(s),"乱序只能看到线索")
	for i in site.work.size():
		var job:Array=site.work[i]
		var mouse:=count%2==0
		move_to(site,job,-96)
		check(Yards.use(s)=="" and m.places.has("road_work"),"不能隔空使用")
		var before:int=s.level
		s.level=Decks.street(s) if job[1] else before+Decks.profile(t.road,t.road.index).offset
		check(not s.harbor.TrailRun.places(s).has("road_work"),"不能跨层")
		s.level=before
		await photograph(id+str(i)+"-before")
		if Puzzles.at(m.street.trail_stage.machine):
			await solve(id)
		elif mouse:
			click(m.stage.to_global(m._objects.road_work.get_center()))
			settle(21)
		else:
			s.feet.x=job[2]
			g._sync(true)
			settle(8)
			key(KEY_E)
		for step in 52:
			settle(1)
			var err:float=m.building._works.grip_error
			if err>=0.:
				contacts+=1
				if err>max_gap and err>1.: print("Gap ",[id,i,step,m.facing,err])
				max_gap=maxf(max_gap,err)
			if step==17 and i==0: await photograph(id+"-crank")
		check(t.yards.get(id,0)==i+1 and not m.places.has("road_work"),"操作 "+id+str(i))
		check(Yards.use(s)=="","不能重复提交")
		restore_probe(id)
		await photograph(id+str(i)+"-after")
		count+=1
	await return_drum(id,site)
	var dir:=Decks.change(s)
	check(dir!=0 and m.places.has("road_steps"),id+" 有新通道")
	if not dir: return
	var level:int=s.level
	approach("road_steps")
	settle(215)
	check(s.level==level+dir and Decks.change(s)==-dir,"新通道换层")
	await photograph(id+"-landing")
	m.stairs(-dir)
	settle(230)
	check(s.level==level and Decks.change(s)==dir,"回到原层")
	restore_probe(id+" 回程")
	var saved:Dictionary=t.dump()
	var without:Dictionary=saved.duplicate(true)
	without.erase("yards")
	var copy=preload("res://raid/trail.gd").new()
	check(copy.restore(saved) and not copy.restore(without) and copy.yards==t.yards,"缺失院落进度不能重置机关")
	for v in [-1,0,.5,"2",true,site.work.size()+1]:
		saved.yards[id]=v
		check(not copy.restore(saved),"拒绝无效进度")
	t.road.index=site.stop*Roads.SPAN+site.watch
	s.level=Decks.street(s)
	s.feet=Vector2(690,765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	var device=m.street.trail_stage.device
	check(device.isolated==site.quiet and m.places.has("road_device")!=site.quiet,"断电与触点一致")
	if site.quiet:
		check(device.illumination(Vector2(device.scan,s.feet.y))==0.,"停电后没有扫光")
	t.road.index=site.stop*Roads.SPAN+(49 if site.watch==17 else 17)
	check(not Yards.asleep(t),"另一段巡逻未受影响")
	t.begin()
	t.arrive(Roads.LINKS[site.line][0])
	Roads.enter(s,site.line,true)
	move_to(site,site.work.back(),0)
	check(not m.places.has("road_work") and Decks.change(s)!=0,"再次出门仍可走")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	possible()
	for id in Yards.SITES: await trial(id)
	print("Crank contacts ",contacts," max ",max_gap)
	check(contacts>=240 and max_gap<1.,"三维机关握持")
	check(count==15,"十处机关共十五个操作")
	g.queue_free()
	await create_timer(.2).timeout
	print("Yards ",checks,", ",failed," failed")
	quit(int(failed>0 or checks<215))
