extends SceneTree
## --headless --path game --script res://tests/street_density.gd
## FOG_DENSITY_REPORT 可指向绝对 .json 文件。只在内存里建新局，不读写玩家存档。
const Session = preload("res://core/session.gd")
const Route = preload("res://raid/trail_run.gd")
const Roads = Route.Roads
const Decks = Route.Decks
const Map = preload("res://world/map.gd")
const SCENE := "res://raid/streetscape.gd"
const WIDE := Map.CENTER.x * 2. / Map.FOLLOW_SCALE
const SCREEN := Map.CENTER.x * 2. / Map.STREET_SCALE
const SPEED := 332.
const WALK_REVIEW := 8.
const REPEAT_REVIEW := 3
const WIDTH := Roads.WIDTH
var scene
var failed := 0
var line := 0

func _check(ok:bool, why:String) -> bool:
	if not ok:
		failed+=1
		if failed<=10: push_error(why)
	return ok

func _address(at:float, level:int) -> String:
	var index:=clampi(floori(at/WIDTH),0,Roads.COUNT-1)
	var name:=Roads.name_of({"line":line,"index":index})
	return "%s[%d/%d] L%d x%.1f"%[name,line,index,level,at-index*WIDTH+Roads.BASE]

func _stats() -> Dictionary:
	return {"paths":0,"blocks":0,"length_px":0.,"window_travel_px":0.,"actions":0,
		"wide_empty":0.,"wide_travel":0.,"route_count":0,"route_longest":{},"route_empty":0.,
		"action_types":{},"hints_only":0,"no_action_px":0.,"long_walks":0,"longest":{},
		"groups":0,"fixtures":0,"dark_blocks":0,"blank_px":0.,"screens_by_count":{},"max_clear":{},"least_screen":{},"same_neighbors":0,
		"same_block_order":0,"repeated_runs":0,"longest_repeat":{}}

func _path(level:int, start:float) -> Dictionary:
	return {"level":level,"start":start,"end":start,"spans":[],"points":[],"previous":[]}

func _by_x(a:Array,b:Array) -> bool:
	return a[0]<b[0]

# 只取同层可达脚点。台阶、出口和设备是操作，提示前置条件的锁定工序单列。
func _points(s, index:int, left:float, right:float, path:Dictionary, stats:Dictionary) -> Array:
	var points:=Route.places(s)
	var local:=[]
	for id:String in points:
		var row:Array=points[id]
		if row[1]!=s.level: continue
		var x:float=row[0]
		if not _check(is_finite(x) and x>=left and x<=right,
				"操作超出踏面 %s %d/%d L%d x%.1f"%[id,line,index,s.level,x]): continue
		# 独立绘制的实物借用同层交互框作为保守宽度，包括两端的梯口。
		# 仅用来补足横向构图，不混入街景重复率，也不把出口文字和新开关另算成一组。
		if id in ["road_steps","road_stop","road_device","road_folk"] or id in Roads.SPURS or id in Route.Yards.Puzzles.LEVERS or id.begins_with("waybox_"):
			var bounds:=Map.Places.object_rect(s,id)
			if bounds.has_area():
				var shift:=index*WIDTH-Roads.BASE
				path.spans.append([shift+bounds.position.x,shift+bounds.end.x,""])
				stats.fixtures+=1
		if id=="road_work" and not Route.Yards.station(s,index).ready:
			stats.hints_only+=1
			continue
		var kind:="waybox" if id.begins_with("waybox_") else id
		if id=="street_fixture": kind+="."+scene.fixture(s).kind
		stats.action_types[kind]=stats.action_types.get(kind,0)+1
		local.append([x,kind if id=="street_fixture" else id,row[2]])
	local.sort_custom(_by_x)
	for row in local:
		path.points.append([index*WIDTH+row[0]-Roads.BASE,row[1]])
	stats.actions+=local.size()
	return local

func _groups(rows:Array, index:int, path:Dictionary, stats:Dictionary) -> Array:
	var local:=[]
	for row in rows:
		if row.level!=path.level: continue
		var x:float=row.x
		var w:float=row.width
		if not _check(is_finite(x) and x>=Roads.BASE and x<=Roads.BASE+WIDTH and
				is_finite(w) and w>0. and row.kind!="","无效陈设 %d/%d"%[line,index]): continue
		local.append([x,row.kind,w])
	local.sort_custom(_by_x)
	var order:=[]
	for row in local:
		var center:float=index*WIDTH+row[0]-Roads.BASE
		path.spans.append([center-row[2]*.5,center+row[2]*.5,row[1]])
		order.append(row[1])
	if order and path.previous==order: stats.same_block_order+=1
	path.previous=order
	stats.groups+=order.size()
	return local

func _block(s,index:int,rows:Array,left:float,right:float,path:Dictionary,stats:Dictionary,signatures:Dictionary) -> void:
	s.level=path.level
	s.feet=Vector2((left+right)*.5,765-150*s.level)
	path.end=index*WIDTH+right-Roads.BASE
	stats.blocks+=1
	var local:=_groups(rows,index,path,stats)
	var actions:=_points(s,index,left,right,path,stats)
	var dark:bool=scene and scene.has_method("dark") and scene.dark(s.harbor.trail,index)
	if dark: stats.dark_blocks+=1
	signatures[index]=[local,actions,dark]

func _walking(path:Dictionary,stats:Dictionary) -> void:
	# 以脚点中心为起终点，按普通体力算连续行走，不含爬梯、驻足和战斗。
	var prev:float=path.start
	var last:="边界"
	for point in path.points+[[path.end,"边界"]]:
		var distance:float=point[0]-prev
		stats.no_action_px+=maxf(0.,distance-SCREEN)
		stats.wide_empty+=maxf(0.,distance-WIDE)
		if distance>SPEED*WALK_REVIEW: stats.long_walks+=1
		if distance>stats.longest.get("px",-1.):
			stats.longest={"px":distance,"seconds":distance/SPEED,
				"from":_address(prev,path.level)+" "+last,"to":_address(point[0],path.level)+" "+point[1]}
		prev=point[0]
		last=point[1]
	# 更严的一层排除问路、账簿、观测、提前听声及局部小灯。分开看路线和风险决策。
	prev=path.start
	last="边界"
	for point in path.points+[[path.end,"边界"]]:
		if point[1] in ["street_fixture.glass","street_fixture.tally","street_fixture.wind","street_fixture.sound","street_fixture.lamp"]: continue
		if point[1]!="边界": stats.route_count+=1
		var distance:float=point[0]-prev
		stats.route_empty+=maxf(0.,distance-SCREEN)
		if distance>stats.route_longest.get("px",-1.):
			stats.route_longest={"px":distance,"seconds":distance/SPEED,
				"from":_address(prev,path.level)+" "+last,"to":_address(point[0],path.level)+" "+point[1]}
		prev=point[0]
		last=point[1]

func _clear(path:Dictionary,stats:Dictionary,left:float,right:float) -> void:
	var gap:=maxf(0.,right-left)
	stats.blank_px+=maxf(0.,gap-SCREEN)
	if gap>stats.max_clear.get("px",-1.):
		stats.max_clear={"px":gap,"from":_address(left,path.level),"to":_address(right,path.level)}

# 对连续整屏的所有可能左沿做扫描。进入或离开陈设时计数才会变，
# 重叠区间先取并集，覆盖长度的斜率只在区间端点及其左移一屏处改变。
func _screens(path:Dictionary,stats:Dictionary) -> void:
	var events:={}
	var previous:=""
	var run:=0
	for item in path.spans:
		if item[2]=="": continue
		if item[2]==previous:
			run+=1
			stats.same_neighbors+=1
		else:
			previous=item[2]
			run=1
		if run==REPEAT_REVIEW: stats.repeated_runs+=1
		if run>stats.longest_repeat.get("count",0):
			stats.longest_repeat={"count":run,"kind":previous,"end":_address((item[0]+item[1])*.5,path.level)}
	var merged:=[]
	path.spans.sort_custom(_by_x)
	for item in path.spans:
		var lo:=maxf(item[0],path.start)
		var hi:=minf(item[1],path.end)
		if hi<=lo: continue
		events[lo-SCREEN]=events.get(lo-SCREEN,0)+1
		events[hi]=events.get(hi,0)-1
		if merged and lo<=merged.back()[1]:
			merged.back()[1]=maxf(hi,merged.back()[1])
		else:
			_clear(path,stats,path.start if merged.is_empty() else merged.back()[1],lo)
			merged.append([lo,hi])
	_clear(path,stats,path.start if merged.is_empty() else merged.back()[1],path.end)
	for interval in merged:
		for x in [interval[0],interval[1]-SCREEN]: events[x]=events.get(x,0)
	for x in [path.start,path.end-SCREEN]: events[x]=events.get(x,0)
	var edges:=events.keys()
	edges.sort()
	var count:=0
	var first:=0
	var prior:float=path.start
	for x:float in edges:
		# 统计每种同屏数量持续的路程。两个事件非常近时，不能把短暂掠过当成平均一屏。
		var travel:=minf(x,path.end-SCREEN)-prior
		if travel>0.:
			stats.screens_by_count[count]=stats.screens_by_count.get(count,0.)+travel
			prior+=travel
		count+=events[x]
		if x<path.start or x>path.end-SCREEN: continue
		if x<path.end-SCREEN and count<stats.get("fewest_groups",2147483647):
			stats.fewest_groups=count
			stats.fewest_at=_address(x+SCREEN*.5,path.level)
		while first<merged.size() and merged[first][1]<=x: first+=1
		var occupied:=0.
		var j:=first
		while j<merged.size() and merged[j][0]<x+SCREEN:
			occupied+=minf(merged[j][1],x+SCREEN)-maxf(x,merged[j][0])
			j+=1
		if occupied<stats.least_screen.get("px",INF):
			stats.least_screen={"px":occupied,"ratio":occupied/SCREEN,"center":_address(x+SCREEN*.5,path.level)}

func _finish(path:Dictionary,stats:Dictionary) -> void:
	var length:float=path.end-path.start
	if not _check(length>SCREEN,"路线短于一屏"): return
	stats.paths+=1
	stats.length_px+=length
	stats.window_travel_px+=length-SCREEN
	stats.wide_travel+=length-WIDE
	_walking(path,stats)
	_screens(path,stats)

func _survey(s,signatures:Dictionary) -> Dictionary:
	var t=s.harbor.trail
	t.arrive(Roads.LINKS[line][0])
	Roads.enter(s,line,true)
	var base:=Decks.street(s)
	var result:={"street":_stats(),"deck":_stats(),"connector":_stats()}
	var short:=_path(base,Roads.hub(line,Roads.WEST)*WIDTH)
	var street:=_path(base,0.)
	var deck:={}
	for index in Roads.COUNT:
		t.road.index=index
		s.level=base
		s.feet=Vector2(Roads.BASE,765-150*base)
		if index>0: Roads._arrive(s)
		var row:=Decks.profile(t.road,index)
		var rows:Array=scene.groups(s,index) if scene else []
		for item in rows:
			_check(item.level==base or (row and item.level==base+row.offset),"陈设楼层缺失 %d/%d"%[line,index])
		_block(s,index,rows,Roads.BASE,Roads.BASE+WIDTH,street,result.street,signatures.street)
		if index>=Roads.hub(line,Roads.WEST) and index<=Roads.hub(line,Roads.EAST):
			_block(s,index,rows,Roads.BASE,Roads.BASE+WIDTH,short,result.connector,signatures.connector)
		if not row: continue
		# 与 Roads.move 的两端护栏相同。每段独立结束，绝不把两段夹层之间的空气算成空街。
		var left:float=row.x-96 if row.head else Roads.BASE
		var right:float=row.x+96 if row.tail else Roads.BASE+WIDTH
		if row.head: deck=_path(base+row.offset,index*WIDTH+left-Roads.BASE)
		if not _check(not deck.is_empty() and deck.level==base+row.offset,"夹层不连续"): continue
		_block(s,index,rows,left,right,deck,result.deck,signatures.deck)
		if row.tail:
			_finish(deck,result.deck)
			deck={}
	_finish(street,result.street)
	_finish(short,result.connector)
	_check(result.connector.length_px==Roads.SHORT_COUNT*WIDTH,"直街覆盖")
	_check(deck.is_empty() and result.deck.paths==2*Roads.COUNT/Roads.SPAN,"夹层覆盖")
	_check(result.street.length_px==Roads.COUNT*WIDTH,"街面覆盖")
	return result

func _describe(mode:String,layer:String,stats:Dictionary) -> void:
	stats.no_action_ratio=stats.no_action_px/stats.window_travel_px
	stats.wide_empty_ratio=stats.wide_empty/stats.wide_travel
	stats.route_empty_ratio=stats.route_empty/stats.window_travel_px
	var where:="%s %s %s"%[Roads.NAMES[line],mode,{"street":"全线街面","connector":"区际直街","deck":"夹层"}[layer]]
	print(where," · 路线、物资、街坊和风险 ",stats.route_count," 处，最长间隔 ",snappedf(stats.route_longest.seconds,.01)," s")
	if scene:
		_check(stats.long_walks==0,where+" 超过空走复查线")
		_check(stats.blank_px<.001,where+" 场景存在整屏空档")
	var gap:Dictionary=stats.longest
	print("%s · 操作 %d，最长 %.0f px / %.2f s，%s → %s，整屏无操作 %.1f%%，超过 %.0f 秒 %d 段"%
		[where,stats.actions,gap.px,gap.seconds,gap.from,gap.to,stats.no_action_ratio*100.,WALK_REVIEW,stats.long_walks])
	stats.blank_ratio=stats.blank_px/stats.window_travel_px
	_check(absf(stats.screens_by_count.get(0,0.)-stats.blank_px)<.001,where+" 空屏长度与扫描不符")
	stats.mean_groups=0.
	for n in stats.screens_by_count:
		stats.screens_by_count[n]/=stats.window_travel_px
		stats.mean_groups+=n*stats.screens_by_count[n]
	print("  陈设 %d + 实物框 %d，最少 %d 组/屏，均值 %.2f，最低横向覆盖 %.1f%% @ %s，最长空档 %.1f px，空屏 %.3f%%，相邻同类 %d 对，最长连排 %d，邻块同序 %d 对"%
		[stats.groups,stats.fixtures,stats.fewest_groups,stats.mean_groups,stats.least_screen.ratio*100.,stats.least_screen.center,
		stats.max_clear.px,stats.blank_ratio*100.,stats.same_neighbors,stats.longest_repeat.get("count",0),stats.same_block_order])
	if scene: _check(stats.max_clear.px<=SCREEN,where+" 存在整屏陈设空档 "+stats.max_clear.from)

func _compare(before:Dictionary,after:Dictionary,layer:String) -> Dictionary:
	var changes:={"group_blocks":0,"action_blocks":0,"action_delta":0,"relit_blocks":0,"examples":[]}
	for index in before:
		var old:Array=before[index]
		var now:Array=after[index]
		if old[2] and not now[2]: changes.relit_blocks+=1
		if old[0]!=now[0]: changes.group_blocks+=1
		if old[1]!=now[1]:
			changes.action_blocks+=1
			changes.action_delta+=now[1].size()-old[1].size()
			if changes.examples.size()<3: changes.examples.append({"index":index,"off":old[1],"on":now[1]})
	print("  %s %s 复电变化 · 恢复照明 %d 块，陈设位置/种类/宽度 %d 块，操作或文案 %d 块，操作净增 %d"%
		[Roads.NAMES[line],layer,changes.relit_blocks,changes.group_blocks,changes.action_blocks,changes.action_delta])
	return changes

func _save(report:Dictionary) -> void:
	var file:=OS.get_environment("FOG_DENSITY_REPORT")
	if file=="": return
	if not _check(file.is_absolute_path() and file.get_extension().to_lower()=="json","报告需为绝对 .json 路径"): return
	if not _check(DirAccess.make_dir_recursive_absolute(file.get_base_dir())==OK,"报告目录不可用"): return
	var handle:=FileAccess.open(file,FileAccess.WRITE)
	if not _check(handle!=null,"报告不可写"): return
	handle.store_string(JSON.stringify(report,"  "))
	handle.close()

func _session():
	var s=Session.new()
	s.new_game(7349)
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=8
	_check(s.enter("trail")=="" and s.body.pace()==1.,"普通体力出门")
	return s

func _window_checks() -> void:
	# 重叠只计一次覆盖。挪开半个像素形成跨块空屏，采样整块或整像素都会漏掉它。
	var path:=_path(1,0.)
	path.end=WIDTH*2
	path.spans=[[0.,650.,"a"],[550.,800.,"a"],[800.+SCREEN+.5,path.end,"a"]]
	var stats:=_stats()
	_screens(path,stats)
	_check(absf(stats.blank_px-.5)<.00001 and stats.fewest_groups==0 and stats.repeated_runs==1,"跨块空档与连排")
	path.spans[2][0]-=40.5
	stats=_stats()
	_screens(path,stats)
	_check(stats.fewest_groups==1 and absf(stats.least_screen.px-40.)<.00001,"叠放的陈设横向覆盖")

func _initialize() -> void:
	_window_checks()
	if ResourceLoader.exists(SCENE): scene=load(SCENE)
	var off=_session()
	if not off:
		quit(1)
		return
	var power=off.harbor.trail.get("power")
	var on
	if power is Dictionary:
		power.clear()
		on=_session()
		for lane in Roads.LINKS.size():
			for stop in range(Roads.COUNT/Roads.SPAN): on.harbor.trail.power["%d/%d"%[lane,stop]]=true
	if failed:
		quit(1)
		return
	var report:={"screen_width":SCREEN,"wide_width":WIDE,"speed":SPEED,"walk_review_s":WALK_REVIEW,"repeat_review":REPEAT_REVIEW,
		"has_groups":scene!=null,"has_power":on!=null,"lines":[]}
	print("Street density · 普通跟随 %.2f 世界像素/屏，步速 %.0f px/s，同层连续整屏，按脚点计距"%[SCREEN,SPEED])
	if not scene: print("陈设接口未接入，构图仅统计梯口等已知实物框，暂不判定空屏缺陷")
	if not on: print("供电状态未接入，仅报告当前状态")
	for lane in Roads.LINKS.size():
		line=lane
		var before:={"street":{},"deck":{},"connector":{}}
		var after:={"street":{},"deck":{},"connector":{}}
		var mode:="off" if on else "baseline"
		var entry:={"line":line,"name":Roads.NAMES[line]}
		entry[mode]=_survey(off,before)
		if on:
			entry.on=_survey(on,after)
			entry.changes={}
		for layer in ["street","deck","connector"]:
			_describe(mode,layer,entry[mode][layer])
			if on:
				_describe("on",layer,entry.on[layer])
				entry.changes[layer]=_compare(before[layer],after[layer],layer)
		report.lines.append(entry)
	report.failed=failed
	_save(report)
	print("Street density ",report.lines.size()," lines, ",failed," failed")
	quit(int(failed>0))
