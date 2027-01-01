extends "res://tests/night_framing.gd"
## 新局内实走，额外传 -- --shots 和 FOG_TRAIL_SHOTS 重拍。任何一段测试都不用玩家存档。
const Cuts=preload("res://raid/service_passages.gd")
const Deck=preload("res://raid/road_decks.gd")
const Lift=preload("res://raid/vertical_routes.gd")
const Life=preload("res://raid/streetscape.gd")
const Crossings:={
	"villa_link":"villa_listen","dorm_evidence":"dorm_watch",
	"mill_press":"mill_link","mill_watch":"mill_gallery","mill_cellar":"mill_listen",
	"sewer_sump":"sewer_store","sewer_watch":"sewer_hall","salon_cellar":"salon_hall",
	"tower_cellar":"tower_entry"
}

func _fresh(reduced:=false,day:=8) -> void:
	start(day)
	g._apply_access({"show_keys":false,"quiet_motion":reduced,"auto_zoom":true})
	g.world.markers=false
	if g.notice.visible: g.step(g.countdown+.01)
	check(not g.world.markers and not g.world.show_keys,"不用场景标记和按键提示")

# 让空跑复查跨越街端，不把自动过缝、锁死的反向门或未开放场地算成一次停留。
func _spacing() -> void:
	var s=Session.new()
	s.new_game(7349)
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=8
	check(s.enter("trail")=="","统计从店门出发")
	var t=s.harbor.trail
	var graph:={}
	for id:String in t.SEGMENTS:
		t.arrive(id)
		var frame:Dictionary=Sections.sections[id]
		var room:Dictionary=t.current()
		s.level=frame.base
		s.feet=Vector2(room.left,765-150*s.level)
		s.harbor.TrailRun._land(s)
		var gates:Dictionary=t.gates()
		for level in range(frame.base,frame.top+1):
			s.level=level
			var path:={"left":room.left if id!=t.HOME else t.HOME_X,"right":room.right,"points":[],"links":{},"zone":room.zone}
			var routes:=Access.routes(s)
			var places:Dictionary=s.harbor.TrailRun.places(s)
			for key:String in places:
				if places[key][1]!=level: continue
				if gates.has(key):
					var gate:Dictionary=gates[key]
					if gate.axis and routes.get(key,{}).get("state","open")!="":
						var dest:=key.trim_prefix("trail_")
						if Roads.between(id,dest)<0: path.links[signi(gate.axis)]=dest+"@"+str(level)
						continue
					if not gate.axis and not gate.usable and not t.Routes.available(s,gate): continue
				if key=="path_site" and not s.harbor.open_site(s,room.site): continue
				if key.begins_with("bypass_") and Access.blocked(s,routes[key],routes[key].kind)!="": continue
				path.points.append(places[key][0])
			var address:=id+"@"+str(level)
			check(not path.points.is_empty(),address+" 有一处能实际动手的地方")
			graph[address]=path
	for dir:int in [1,-1]:
		var following:={}
		var covered:=0
		var stats:={}
		for p in graph.values():
			if p.links.has(dir): following[p.links[dir]]=true
		for start_at:String in graph:
			if following.has(start_at): continue
			var current:=start_at
			var marks:=[0]
			var width:=0
			while current!="" and covered<=graph.size():
				var p:Dictionary=graph[current]
				var beginning:int=p.left if dir>0 else p.right
				var entry:int=0 if current==start_at else t.INSET
				for x:int in p.points:
					var shift:=(x-beginning)*dir-entry
					if shift>=0: marks.append(width+shift)
				width+=p.right-p.left-entry
				covered+=1
				current=p.links.get(dir,"")
			marks.append(width)
			marks.sort()
			var zone:String=graph[start_at].zone
			for i in range(1,marks.size()):
				var dx:int=marks[i]-marks[i-1]
				stats[zone]=maxi(dx,stats.get(zone,0))
				check(dx<4*Motion.RUN_SPEED,zone+" 连续通路过空 "+start_at+" "+str(dx))
		check(graph.size()>=185 and covered==graph.size(),"双向覆盖 "+str(covered)+" 个踏面")
		print("Same-floor gaps px ",dir," ",stats)

func _single_direction() -> void:
	# 首夜不点任何东西，沿街只按右键。货和门都应留在原地，抵达板门后可选择回头。
	_fresh(false,2)
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	var bag:int=s.inv.list_at("bag").size()
	for i in 250:
		g.step(.04,1,Motion.RUN)
		if i%40==0: body_visible("首夜向东")
	check(t.at=="laundry" and s.feet.x==t.RIGHT and not t.doors and not g.panel.visible,"首夜直走止于钉板门")
	check(s.inv.list_at("bag").size()==bag and s.inv.list_at(t.current().bin).size()>=2,"经过货位不代拿")
	settle(68)
	await shot("first-planks")
	key(KEY_E)
	check(g.panel.page=="barrier","停下查看板门")
	key(KEY_ESCAPE)
	check(t.at=="laundry" and not t.doors and not g.panel.visible,"不撬门可回头")
	for i in 210:
		g.step(1./60.,-1,Motion.WALK)
		if m.nearby()==t.current().bin: break
	check(m.nearby()==t.current().bin,"徒步退回晾衣巷的箱子")
	settle(26)
	await shot("first-box")
	for i in 145:
		g.step(.04,-1,Motion.RUN)
		if t.at==t.HOME: break
	check(t.at==t.HOME and s.run.active(s) and not t.doors,"原街折返，不强迫越门")
	# 晚期假设中继已经点亮，防浪栅从内侧抽闩、两区都到过。跑反向仍得换层。
	_fresh(true,22)
	s=g.s
	t=s.harbor.trail
	s.harbor.searched["relay_lit"]=true
	t.arrive("annex")
	t.arrive("trestle")
	place("relay",t.LEFT+62,1)
	approach("trail_trestle")
	pull_bolt()
	settle(24)
	check(t.at=="trestle" and t.doors.get("trestle")=="bolt" and s.level==1,"亲手拉开防浪栅")
	for i in 120: g.step(.04,-1,Motion.RUN)
	check(t.at=="trestle" and not t.road and s.level==1 and s.feet.x==t.LEFT,"长按西行不能隔层过街")
	key(KEY_W)
	settle(235)
	check(s.level==2,"走完上层栈道再出门")
	await shot("late-trestle")
	for i in 156:
		g.step(.04,-1,Motion.WALK)
		if t.road: break
	check(t.road.get("line")==4 and t.road.get("index")==Roads.hub(4,Roads.EAST),"北岸反向接上海岬堤")
	if not t.road: return
	settle(25)
	approach(Life.NAME)
	settle(15)
	check(m.places.has(Cuts.NAME),"已走过海岬堤，还要自己合闸")
	approach(Cuts.NAME)
	settle(16)
	check(t.road.index==Roads.hub(4,Roads.WEST) and s.level==2,"从装卸廊回到西区一侧")
	for i in 95:
		g.step(.04,-1,Motion.WALK)
		if not t.road: break
	check(t.at=="annex" and not t.road and s.level==2,"折返银厦")

func _test_walkways() -> void:
	_fresh()
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	for lower:String in Crossings:
		if s.run.remaining<26.:
			_fresh()
			s=g.s
			t=s.harbor.trail
		var upper:String=Crossings[lower]
		var frame:Dictionary=Sections.sections[lower]
		var gate:String="trail_"+upper
		var back:String="trail_"+lower
		place(lower,frame.stair,frame.base)
		settle(24)
		var here:Dictionary=t.gates()[gate]
		check(Sections.floor_at(lower,here)==frame.top,lower+" 通道在上层")
		var at:Vector2=s.feet
		s.harbor.cross(s,gate)
		check(t.at==lower and s.feet==at,lower+" 隔层不能穿墙")
		var span:Dictionary=Lift.point(s,1)
		# 先走向梯脚，再掉头。停下才重新上楼。
		place(lower,span.entry+(-144 if span.entry>810 else 144),frame.base)
		m.request("level_up")
		g.step(.025)
		g.step(.025,1 if span.entry>810 else -1)
		check(m.goal=="" and not m.stair and s.level==frame.base,lower+" 取消上楼")
		key(KEY_W)
		var entered:=false
		var drift:=0.
		var last:Vector2=m.stage.to_local(m.CENTER)
		for i in 220:
			g.step(1./60.)
			if m.stair:
				if not entered:
					entered=true
					key(KEY_S)
					check(m.stair==1,lower+" 梯上不能倒转")
				var camera:Vector2=m.stage.to_local(m.CENTER)
				drift+=absf(camera.y-last.y)
				body_visible(lower)
			last=m.stage.to_local(m.CENTER)
			if entered and not m.stair: break
		check(entered and s.level==frame.top and not m.stair and drift<28.,lower+" 梯口两层同时可见 "+str(drift))
		settle(26)
		for edge:int in [-49,0,49]:
			check(m._on_screen(m.pin(gate)+Vector2(edge,0.)),lower+" 落脚时看见整扇门 "+str(edge))
		await shot("stair-"+lower)
		approach(gate)
		check(t.at==upper and m.passage._direction==Vector2.UP,lower+" 实走进入 "+upper)
		if t.at!=upper: continue
		settle(26)
		check(m.nearby()==back and m.at_pointer(m.pin(back))==back,upper+" 回身能摸到原门")
		click(m.stage.to_global(m.pin(back)))
		settle(3)
		check(t.at==lower and m.passage._direction==Vector2.DOWN,upper+" 鼠标折返")
		settle(20)
		check(t.at==lower and not m.transitioning() and not t.opened,lower+" 没有额外开闩或自动折返")
		restore_probe(lower)
	for wing in t.Cases.FILES:
		var id:String=wing+"_verdict"
		var secret:String="trail_"+wing+"_secret"
		var door:Dictionary=t.gates(id)[secret]
		place(id,door.x,Sections.floor_at(id,door))
		var before:Vector2=s.feet
		s.harbor.cross(s,secret)
		check(t.at==id and not m.places.has(secret) and s.feet==before and not t.cases.has(wing),wing+" 不抄近路越过机关")
	print("Walkways ",Crossings.size()," pairs, locked cases ",t.Cases.FILES.size())

func _pan() -> void:
	for low in [false,true]:
		_fresh(low)
		var m=g.world
		for hz:int in [30,60,120]:
			for sample in [["laundry",375,1],["pump",343,2],["villa_hall",360,1],["tower_roof",548,1]]:
				place(sample[0],sample[1],sample[2])
				g.s.run.patrols.clear()
				m.bearings.age=m.bearings.DISPLAY
				var dt:=1./hz
				for i in hz*2: m.update_view(dt,true)
				var previous:Vector2=m.stage.to_local(m.CENTER)
				var z:float=m.stage.scale.x
				var dy:=0.
				var dz:=0.
				var velocity:=0.
				var limit:float=g.s.harbor.trail.current().right-48
				for i in hz*4:
					var dir:=1 if i<hz*2 and g.s.feet.x<limit else (-1 if i>=hz*2 and i<hz*3 else 0)
					m.navigate(dt,dir,false,Motion.RUN)
					m.update_view(dt,true)
					var next:Vector2=m.stage.to_local(m.CENTER)
					var step_y:=absf(next.y-previous.y)
					dy+=step_y
					dz+=absf(m.stage.scale.x-z)
					velocity=maxf(velocity,step_y/dt)
					z=m.stage.scale.x
					previous=next
					body_visible(sample[0])
				var tag:="%s %dHz reduced=%s"%[sample[0],hz,low]
				check(dy<27. and dz<(.002 if low else .16) and velocity<70.,tag+" 同层过梯不甩镜头")
				if hz==60: print(tag," dy=",snappedf(dy,.01)," dz=",snappedf(dz,.01))

func _step_service(row:Dictionary,base:int) -> void:
	var s=g.s
	var m=g.world
	for dir in [row.offset,-row.offset]:
		s.level=base if dir==row.offset else base+row.offset
		var path:=Lift.point(s,dir)
		s.feet=Vector2(path.entry,765-150*s.level)
		m.refresh(true)
		for id in m.places:
			if id=="road_steps" or m.places[id][1]!=s.level: continue
			check(absf(m.places[id][0]-path.entry)>94.,"梯脚与 "+id+" 分开")
		m.stairs(dir)
		for i in 140:
			m.navigate(.05,0,false)
			if not m.stair and m.destination<0: break
		check(not m.stair and Deck.change(s)==-dir and s.feet==Vector2(path.exit,765-150*s.level),"支梯两端实走 "+str(s.harbor.trail.road))

func _service_network() -> void:
	_fresh()
	var s=g.s
	var t=s.harbor.trail
	var side:=0
	var locked:=0
	var stairs:=0
	for line in Roads.LINKS.size():
		t.road={}
		t.arrive(Roads.LINKS[line][0])
		Roads.enter(s,line,true)
		var base:=Deck.street(s)
		var off_distance:=0.
		var live:=0.
		for index in Roads.COUNT:
			t.road={"line":line,"index":index}
			s.level=base
			s.feet=Vector2(Roads.BASE,765-150*base)
			var lane:=Deck.live(s,index)
			if lane.get("service",false):
				stairs+=1
				_step_service(lane,base)
			var door:=Cuts.spot(s,index)
			if not door or door.pair==6: continue
			side+=1
			var address:=str(t.road)
			var other:int=door.dest
			var face:=Cuts.spot(s,other)
			check(face.pair==door.pair and face.works==door.works,address+" 同一廊口的工序相符")
			var station:=floori(index/float(Roads.SPAN))
			check(face.dest==index and face.dir==-door.dir and floori(other/float(Roads.SPAN))==station,address+" 同站反向")
			for n in range(mini(index,other),maxi(index,other)+1):
				check(n%Roads.SPAN not in [15,16,17,18,27,28,29,30,37,47,48,49,50],address+" 不能跳过值守、车站、闸或工序")
			var power:=Life.key(line,index)
			s.feet=Vector2(door.x,765-150*base)
			if door.powered:
				t.power.erase(power)
				check(not Cuts.place(s),address+" 断电无悬空动作")
				s.harbor.cross(s,Cuts.NAME)
				check(t.road.index==index,address+" 断电卷门不开")
				t.power[power]=true
				locked+=1
			var map:Dictionary=s.harbor.TrailRun.places(s)
			check(map.has(Cuts.NAME),address+" 有实物接触点")
			for id in map:
				if id!=Cuts.NAME and map[id][1]==base: check(absf(door.x-map[id][0])>146.,address+" 门前给 "+id+" 留出净空")
			s.feet.x=door.x-48
			s.harbor.cross(s,Cuts.NAME)
			check(t.road.index==index,address+" 隔空不传送")
			s.feet.x=door.x
			var tank:float=s.run.remaining
			s.harbor.cross(s,Cuts.NAME)
			check(t.road.index==other and s.level==base and s.feet.x==face.x+door.dir*66,address+" 有效落脚")
			s.harbor.cross(s,Cuts.NAME)
			check(t.road.index==other and tank==s.run.remaining,address+" 原地重按不反弹或换罐")
			s.feet.x=face.x
			s.harbor.cross(s,Cuts.NAME)
			check(t.road.index==index and absf(s.feet.x-door.x)==66.,address+" 可以原门回来")
			if door.dir>0:
				var short:float=(other-index)*Roads.WIDTH+face.x-door.x+66.
				live+=short
				if not door.powered: off_distance+=short
		print(Roads.NAMES[line]," old street width ",Roads.COUNT*Roads.WIDTH," off/on optional distance saved ",off_distance,"/",live)
	check(side==960 and locked==160 and stairs>=160,"80 站配对和复电覆盖")
	print("Service doors ",side," shutter faces ",locked," service flights ",stairs)

func _at_street(line:int,index:int,x:int) -> void:
	var s=g.s
	var t=s.harbor.trail
	t.road={}
	t.arrive(Roads.LINKS[line][0])
	Roads.enter(s,line,true)
	t.road.index=index
	s.level=Deck.street(s)
	if not x: x=Cuts.spot(s,index).x+168
	s.feet=Vector2(x,765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle(32)

func _reach_shutter(point:int) -> void:
	var s=g.s
	for i in 100:
		g.step(.04,1)
		if s.harbor.trail.road.index==point and s.feet.x>655: break
	g.step((678.-s.feet.x)/Motion.FIELD_WALK,1,Motion.WALK)
	check(absf(s.feet.x-678.)<.05,"复电前后同一脚点")
	settle(92)

func _walk_streets() -> void:
	_fresh()
	var m=g.world
	var s=g.s
	var t=s.harbor.trail
	for line in Roads.LINKS.size():
		var index:=Roads.hub(line,Cuts.ROWS[line][2])
		_at_street(line,index,0)
		var here:=Cuts.spot(s,index)
		check(here.works==["print","keel","relay","flies","aerial"][line],"实地工序信物 "+str(line))
		var target:Vector2=m.pin(Cuts.NAME)
		check(m.at_pointer(target)==Cuts.NAME,"从实物识别 "+str(line))
		click(m.stage.to_global(target))
		g.step(.025,1)
		check(m.goal=="" and t.road.index==index,"调头不穿过门")
		settle(55)
		await shot("lane-"+str(line))
		click(m.stage.to_global(target))
		settle(65)
		check(t.road.index==here.dest and m.facing==1 and not m.transitioning() and not g.panel.visible,"鼠标从西进 "+str(line))
		if t.road.index!=here.dest: continue
		check(m.nearby()!=Cuts.NAME,"落地离开门把")
		await shot("mate-"+str(line))
		key(KEY_E)
		check(t.road.index==here.dest,"不因连续按键退回去")
		for i in 24:
			if m.nearby()==Cuts.NAME: break
			g.step(1./60.,-1)
		key(KEY_E)
		settle(20)
		check(t.road.index==index and m.facing==-1,"返回原街 "+str(line))
		restore_probe(Roads.NAMES[line])
	# 卷门从闸旁一路实走。关闸后原来的瞄准点失效，重新通电仍可走。
	# 第 0 站恰为直街，30 号东端沿街通往码头。用紧邻的伞骨街测站内卷门。
	var point:=Roads.SPAN+31
	_at_street(0,point-1,1200)
	t.power.clear()
	m.refresh()
	_reach_shutter(point)
	var dark_center:Vector2=m.stage.to_local(m.CENTER)
	var gate:=Cuts.spot(s,point)
	check(not gate.active and not m.places.has(Cuts.NAME),"暗街卷门降下")
	await shot("shutter-down")
	for i in 100:
		g.step(.04,-1)
		if t.road.index==point-1 and m.nearby()==Life.NAME: break
	check(t.road.index==point-1 and Life.fixture(s).get("kind")=="supply","走回配电闸")
	key(KEY_E)
	check(not Life.dark(t,point),"亲手合闸")
	_reach_shutter(point)
	check(m.places.has(Cuts.NAME),"复电原路可走")
	if not m.places.has(Cuts.NAME): return
	check(dark_center.distance_to(m.stage.to_local(m.CENTER))<2.,"配电前后机位不动")
	await shot("shutter-up")
	approach(Cuts.NAME)
	settle(22)
	check(t.road.index==gate.dest,"卷门接到同站另一侧")
	approach(Cuts.NAME)
	settle(22)
	check(t.road.index==point,"可折返卷门")
	for i in 100:
		g.step(.04,-1)
		if t.road.index==point-1 and m.nearby()==Life.NAME: break
	key(KEY_E)
	for i in 100:
		g.step(.04,1)
		if t.road.index==point and s.feet.x>655: break
	check(not m.places.has(Cuts.NAME) and Life.dark(t,point),"拉闸后重访没有旧动作")

# 主街四块第一次只靠方向键走完。两面脚点见过又送电后，出门仍离街端和手把各一步。
func _return_docks() -> void:
	_fresh()
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	var pass_total:=0.
	for line in Roads.LINKS.size():
		var a:=Roads.hub(line,Roads.WEST)
		var b:=Roads.hub(line,Roads.EAST)
		var fuse:=Life.key(line,b)
		_at_street(line,a,Roads.BASE+2)
		t.power[fuse]=true
		check(Cuts.spot(s,a).barred and not Cuts.place(s),"没走过直街不抄装卸廊 "+str(line))
		t.power.erase(fuse)
		if line==0:
			var frames:=0
			while t.road and frames<1110:
				g.step(1./30.,1,Motion.WALK)
				frames+=1
				if frames%30==0: body_visible("直街快步")
			check(not t.road and t.at==Roads.LINKS[line][1] and absf(frames/30.-35.24)<.2,"快步走完四块直街 "+str(frames))
			settle(24)
			for i in 100:
				g.step(1./30.,-1,Motion.WALK)
				if t.road: break
			check(t.road.get("index")==b,"从东区折返直街")
			settle(28)
		else:
			t.arrive(Roads.LINKS[line][1])
			_at_street(line,b,Roads.BASE+Roads.WIDTH-2)
		if not t.road: return
		check(not Cuts.place(s) and not Cuts.spot(s,b).barred,"二次经过断电仍不通 "+str(line))
		check(Life.fixture(s).get("kind")=="supply","配电闸仍可用 "+str(line))
		approach(Life.NAME)
		settle(18)
		check(t.power.has(fuse) and m.places.has(Cuts.NAME),"送电后开启装卸廊 "+str(line))
		var east:=Cuts.spot(s,b)
		var west:=Cuts.spot(s,a)
		if not east.active: continue
		for row in [east,west]:
			for id in m.places:
				if id!=Cuts.NAME and m.places[id][1]==s.level: check(absf(row.x-m.places[id][0])>146.,"装卸廊净空 "+str(line)+" "+id)
			if line==0: await shot("dock-"+str(row.dir))
			approach(Cuts.NAME)
			settle(25)
			check(t.road.index==row.dest and m.facing==row.dir and m.nearby()!=Cuts.NAME,"装卸廊可靠落地 "+str(line))
		var bypass:float=Roads.WIDTH-(east.x-west.x)-66.
		pass_total+=bypass
		print(Roads.NAMES[line]," revisited via powered gate ",bypass," px")
		approach(Life.NAME)
		settle(12)
		check(not Cuts.place(s) and not m.places.has(Cuts.NAME),"断电后近路停用 "+str(line))
	check(pass_total<5.*Roads.WIDTH,"装卸廊没有多绕路")

func _old_sites() -> void:
	start(10)
	var m=g.world
	var s=g.s
	var t=s.harbor.trail
	g._apply_access({"show_keys":false,"quiet_motion":false,"auto_zoom":true})
	m.markers=false
	if g.notice.visible: g.step(g.countdown+.01)
	var count:=0
	for room in t.SEGMENTS.values():
		var site:String=room.site
		if site=="": continue
		place(room.id,room.door,Sections.base(room.id))
		if not s.harbor.open_site(s,site):
			s.harbor.cross(s,"path_site")
			check(s.harbor.area=="street",site+" 未开放不能进入")
			if site=="pier":
				# 有船的晴天。不改天气事件、潮位或渡船的实际判定。
				for random_day in [6,10,14,18,22]:
					start(random_day)
					s=g.s
					t=s.harbor.trail
					if s.harbor.open_site(s,site): break
			else:
				# 场地已见状态只用于拍摄重访。首次开放条件由上面的关闭检查覆盖。
				s.harbor.visited[site]=true
			m.markers=false
			place(room.id,room.door,Sections.base(room.id))
		check(m.at_pointer(m.pin("path_site"))=="path_site",site+" 门槛可点")
		click(m.stage.to_global(m.pin("path_site")))
		settle(50)
		check(s.harbor.area==site and m.places.has("to_street"),site+" 从主街进入")
		if s.harbor.area!=site: continue
		body_visible(site)
		check(m._on_screen(m.pin("to_street")),site+" 进门首镜能认出来路")
		await shot("site-"+site)
		var inside:int=1 if s.feet.x<800 else -1
		for i in 17: g.step(1./60.,inside)
		approach("to_street")
		settle(24)
		check(s.harbor.area=="street" and t.at==room.id and s.feet.x==room.door,site+" 沿原门离开")
		body_visible(site+" 返回")
		count+=1
	check(count==10,"从六区进入原有十个场地 "+str(count))

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	_spacing()
	await _single_direction()
	_pan()
	await _test_walkways()
	_service_network()
	await _walk_streets()
	await _return_docks()
	await _old_sites()
	g.queue_free()
	await create_timer(.18).timeout
	print("Night routes ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<18000))
