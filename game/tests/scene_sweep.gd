extends SceneTree
## --resolution 1280x720 --audio-driver Dummy --path game --script res://tests/scene_sweep.gd -- --out <绝对目录> [--quick|--full|--vertical]
## 只使用沙盒。静止镜头取自实机视口，框为人物与交互物的大致投影范围。
const Main = preload("res://main.gd")
const Roads = preload("res://raid/avenues.gd")
const Trail = preload("res://raid/trail.gd")
const Route = preload("res://raid/trail_run.gd")
const SIZE := Vector2i(1280,720)
const QUICK := ["laundry","fish","forge","tunnel","roofbar","beacon"]
const FIXTURES := {"pier":"sail","apartment":"fridge","depot":"unload","ferry":"galley"}
const OFFSETS := [Roads.PLATFORM,17,7,49,27,46]
var g
var s
var w
var frames := []
var seen := {}
var folder := ""
var mode := "default"
var rendered := false
var compact := false
var reel_path:=""
var reel_frame:=0
const REEL := ["laundry","pump","crane","drydock","lobby","beacon"]
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok:bool, why:String) -> void:
	if ok: return
	failed+=1
	push_error("scene_sweep · "+why)

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	compact="--compact" in args
	var i:=args.find("--out")
	var options:=int("--quick" in args)+int("--full" in args)+int("--vertical" in args)
	if i<0 or i+1>=args.size() or not args[i+1].is_absolute_path() or options>1:
		push_error("-- --out <absolute folder> [--quick|--full|--vertical]")
		quit(2)
		return
	folder=args[i+1].simplify_path()
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		push_error("无法创建 "+folder)
		quit(1)
		return
	if "--quick" in args: mode="quick"
	if "--full" in args: mode="full"
	if "--vertical" in args: mode="vertical"
	rendered=DisplayServer.get_name()!="headless"
	var reel_option:=args.find("--reel")
	if reel_option>=0:
		if not rendered or mode!="vertical" or reel_option+1>=args.size() or not args[reel_option+1].is_absolute_path():
			push_error("录制需要实机 --vertical --reel <临时帧目录>")
			quit(2)
			return
		reel_path=args[reel_option+1]
	root.size=SIZE
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.process_mode=Node.PROCESS_MODE_DISABLED
	g.overlay.hide()
	w=g.world
	w.markers=false
	s=g.s
	await process_frame
	# 旧港湾街沿用旧行程，另十处从对应正门进楼。
	s.day.day=8
	s.day.hour=18
	if mode!="vertical":
		_check(s.enter("street")=="","旧街入口")
		await _take("interior","street","to_apartment")
	g.command("new")
	s=g.s
	w.building.opening.stop()
	if mode!="vertical": await _take("opening","bedside","bedside")
	s.flow.stage="trading"
	s.flow.rank=2
	s.flow.flags.merge({"till":true,"shelf":true},true)
	s.inv.opening_kit=false
	s.day.day=8
	s.day.shop="closed"
	s.flow.acknowledged=8
	s.day.hour=10
	if mode!="vertical": await _take("shop","shelf","shelf")
	s.day.hour=18
	_check(s.enter("trail")=="" and s.harbor.roaming,"夜探入口")
	if mode=="vertical":
		var expected_vertical:=0
		for id in Trail.SEGMENTS:
			var profile:Dictionary=Route.Layout.sections[id]
			if profile.top==profile.base: continue
			expected_vertical+=1
			await _motion(id,profile,1)
			if profile.has("drop"):
				expected_vertical+=1
				await _motion(id,profile,-1)
		await _finish(expected_vertical)
		return
	var t=s.harbor.trail
	for id in Trail.SEGMENTS:
		if mode=="quick" and id not in QUICK: continue
		t.arrive(id)
		s.level=Route.Layout.base(id)
		s.feet=Vector2(810,765-150*s.level)
		Route._land(s)
		var row:Dictionary=t.current()
		var objects:Dictionary=t.stories.props(s)
		var focus:String="path_site" if row.site!="" else row.bin
		if objects: focus=objects.keys().front()
		if id=="shop": focus="exit"
		await _take("trail",id,focus)
		if row.site!="" and (mode!="quick" or row.site in ["apartment","factory"]):
			Route._change(s,row.site,s.harbor.BACK_DOORS[row.site])
			_check(s.harbor.area==row.site,"楼内 "+row.site)
			await _take("interior",row.site,FIXTURES.get(row.site,"district_event"))
			Route._change(s,"street",row.door)
	for line in Roads.LINKS.size():
		t.arrive(Roads.LINKS[line][0])
		Roads.enter(s,line,true)
		for index in Roads.COUNT:
			var block:=floori(index/float(Roads.SPAN))
			if mode=="quick" and block!=0: continue
			if mode!="full" and index%Roads.SPAN!=OFFSETS[(block+line)%OFFSETS.size()]: continue
			t.road.index=index
			Roads._arrive(s)
			var points:=Route.places(s)
			# 对照旧取景的站位。新增道具仍走 _take 中真实 w.places 的全量覆盖检查。
			for fresh in ["street_fixture","road_folk","work_west","road_work","work_east"]:
				points.erase(fresh)
			var focus:String=points.keys().front() if points else ""
			if points.has("road_stop"): focus="road_stop"
			await _take("road","%d-%03d"%[line,index],focus)
	# 旧街、床头、铺面、十处室内和全部街区（含翼楼）。
	var expected:=16 if mode=="quick" else 13+Trail.SEGMENTS.size()+Roads.LINKS.size()*(Roads.COUNT if mode=="full" else 16)
	await _finish(expected)

func _finish(expected:int) -> void:
	_check(frames.size()==expected,"机位数量 %d / %d"%[frames.size(),expected])
	var file:=FileAccess.open(folder.path_join("manifest.json"),FileAccess.WRITE)
	_check(file!=null,"写清单")
	if file:
		file.store_string(JSON.stringify({"width":SIZE.x,"height":SIZE.y,"mode":mode,"rendered":rendered,
			"frames":frames,"failed":failed},"  "))
		file.close()
	print("Scene sweep ",mode," ",frames.size()," frames, rendered=",rendered,", ",failed," failed")
	g.queue_free()
	await process_frame
	if rendered:
		await RenderingServer.frame_post_draw
		await process_frame
	quit(int(failed>0))

# 运动期间存档脚点仍在入口。截图及人物框都跟随此刻的演员位置。
func _motion(zone:String,row:Dictionary,direction:int) -> void:
	var kind:String=row.climb if direction>0 else "drop"
	var id:="vertical-"+zone+"-"+kind
	var x:float=row.stair if direction>0 else row.drop
	s.harbor.trail.arrive(zone)
	s.level=row.base if direction>0 else row.top
	s.feet=Vector2(x if direction>0 else x-36,765-150*s.level)
	Route._land(s)
	w.facing=-direction
	w.phase=0.
	w.refresh(true)
	w.street._age=0.
	w.weather._date=-1
	w.weather._age=0.
	w.weather.drift=0.
	w.weather._process(.75)
	w.update_view(.75,false)
	var dt:=1./60.
	var record:bool=reel_path!="" and zone in REEL and (direction>0 or zone=="pump")
	if record:
		print("Reel ",id," · ",reel_frame," / 30 fps")
		for n in 21: await _motion_tick(dt,n%2==0)
	w.stairs(direction)
	var frame_no:=0
	for n in 270:
		await _motion_tick(dt,record and n%2==0)
		frame_no=n+1
		if w.stair==direction and (w.vertical_progress>=.45 if direction>0 else w.vertical_progress<=.55): break
	var pos:Vector2=w.player.position
	var active:bool=w.stair==direction and w.vertical_kind==kind and w.vertical_x==x
	_check(active and absf(w.vertical_progress-.5)<.12,id+" 运动中途")
	_check(w.stage.visible and not w._curtain.visible and pos!=s.feet,id+" 镜头与演员")
	var actor:=_pixels(Rect2(pos-Vector2(26,112),Vector2(52,114)))
	var half:float=Route.Layout.Vertical.SPAN[kind]+32
	var route:=_pixels(Rect2(x-half,765-150*row.top-30,half*2.,198))
	_check(not actor.is_empty() and not route.is_empty(),id+" 演员或通路不在画面中")
	await _record(id,"vertical",kind,actor,[{"id":kind,"rect":route}],
		{"progress":w.vertical_progress,"direction":direction,"zone":zone})
	if record:
		var settled:=0
		for n in 270:
			await _motion_tick(dt,(n+frame_no)%2==0)
			if not w.stair: settled+=1
			if settled==40: break
		_check(not w.stair and s.level==(row.top if direction>0 else row.base),id+" 落地")

func _motion_tick(dt:float,shoot:bool) -> void:
	w.navigate(dt,0,false)
	w.update_view(dt,reel_path!="")
	w.street._process(dt)
	if not shoot: return
	await process_frame
	await RenderingServer.frame_post_draw
	var file:=reel_path.path_join("%05d.jpg"%reel_frame)
	_check(root.get_texture().get_image().save_jpg(file,.95)==OK,"连帧 "+str(reel_frame))
	reel_frame+=1

func _take(group:String, key:String, focus:String) -> void:
	var id:=group+"-"+key
	# 在触点旁站定，以免人物挡住物件。先取世界实际点位，再重置镜头跟随。
	w.refresh(true)
	_check(focus=="" or w.places.has(focus),id+" 缺少 "+focus)
	var point:Array=w.places.get(focus,[820,s.level])
	var x:float=point[0]
	s.level=point[1]
	w.facing=1 if x>585 else -1
	s.feet=Vector2(x-(98*w.facing if focus!="" else 0),765-150*s.level)
	w.phase=0.
	w.weather._date=-1
	w.weather._age=0.
	w.weather.drift=0.
	w.refresh(true)
	w.weather._process(.75)
	w._elapsed=1.
	w.update_view(.75,false)
	if w.street.visible:
		w.street._age=0.
		w.street._process(.75)
		if group=="road" and rendered:
			# 长街窗灯与地面倒影在背景绘制时一同生成。让人物在相同时间采样一次。
			await process_frame
			await RenderingServer.frame_post_draw
			w.update_view(0.,false)
	if w.house.visible:
		w.house._age=0.
		w.house._process(.75)
	_check(w.stage.visible and not w._curtain.visible and w.player.position==s.feet,id+" 镜头未就绪")
	_check(s.feet.y==765-150*s.level and s.feet.x>=245 and s.feet.x<=1405,id+" 脚点越界")
	var t=s.harbor.trail
	var stage=w.street.trail_stage
	if group=="road":
		var r:Dictionary=t.road
		var marker:int=r.index%Roads.SPAN
		_check(Roads.valid(r,t.seen) and Route.Decks.valid(s) and Roads.name_of(r)!="",id+" 路面数据")
		_check(stage.avenue.visible and stage.avenue._line==r.line and stage.avenue._index==r.index and
			stage.avenue._y==s.feet.y and stage.device.visible==(marker in [17,49]),id+" 街景状态")
		var box:="waybox_%d_%d"%[r.line,r.index]
		_check(w.places.has("road_stop")==(marker==Roads.PLATFORM) and
			w.places.has(box)==Roads.BINS.has(box) and
			(marker not in Route.StreetLife.BERTHS or w.places.has(box)),id+" 站台与货箱")
		if w.places.has(box): _check(w.at_pointer(w.pin(box))==box,id+" 容器点击中心")
	elif group=="trail":
		var row:Dictionary=Route.Layout.sections[key]
		_check(t.at==key and stage._row.id==key and s.level>=row.base and s.level<=row.top,id+" 街面剖面")
	elif group=="interior":
		_check(s.harbor.area==key and (key in ["pier","street"] or w.house._area==key),id+" 场景未切换")
	var actor:=_pixels(Rect2(s.feet-Vector2(26,112),Vector2(52,114)))
	_check(not actor.is_empty(),id+" 人物不在画面")
	var props:=[]
	for name:String in w._objects:
		if name.begins_with("trail_") and s.harbor.trail.gates().get(name,{}).get("axis",0)!=0: continue
		var area:Rect2=w._objects[name]
		# 长街两端的路灯与楼梯没有专用点击框，按实际绘制位置取景。
		if name in ["road_east","road_west"]: area=Rect2(x-6,s.feet.y-121,12,121)
		if name=="road_steps":
			var stairs:=Route.Decks.profile(t.road,t.road.index)
			area=Rect2(stairs.x-90,s.feet.y+maxi(0,-stairs.offset*150)-189,195,199)
		var rect:=_pixels(area)
		if rect: props.append({"id":name,"rect":rect})
	_check(focus=="" or props.any(func(p): return p.id==focus),id+" 触点不在画面 "+focus)
	var title:String=Roads.name_of(t.road) if group=="road" else ""
	await _record(id,group,focus,actor,props,{"title":title})

func _record(id:String,group:String,focus:String,actor:Array,props:Array,extra:Dictionary) -> void:
	_check(not seen.has(id),id+" 重复")
	seen[id]=true
	var filename:=id+(".jpg" if compact else ".png")
	if rendered:
		await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		if image==null or image.get_size()!=SIZE:
			_check(false,id+" 视口尺寸")
		else:
			var path:=folder.path_join(filename)
			var error:=image.save_jpg(path,.89) if compact else image.save_png(path)
			_check(error==OK,id+" 图像")
	frames.append({"id":id,"group":group,"file":filename,"actor_rect":actor,"props":props,
		"focus":focus,"level":s.level,"hour":s.day.hour}.merged(extra))
	if frames.size()%20==0:
		if rendered or frames.size()%500==0: print("Scene sweep ",frames.size()," · ",id)
		await process_frame

func _pixels(area:Rect2) -> Array:
	var frame:Rect2=w.stage.global_transform*area
	var scale:=Vector2(SIZE)/Vector2(1600,900)
	var xy:=(frame.position*scale).floor()
	var box:=Rect2(xy,(frame.end*scale).ceil()-xy).intersection(Rect2(Vector2.ZERO,Vector2(SIZE)))
	if box.size.x<8 or box.size.y<8: return []
	return [int(box.position.x),int(box.position.y),int(box.size.x),int(box.size.y)]
