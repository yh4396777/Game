extends SceneTree
## 仅使用内存存档。直接运行取九栋楼每层、各楼梯井及重点交接画面。
const World = preload("res://world/map.gd")
const Session = preload("res://core/session.gd")
const SITES := {
	"apartment":[537,562,611,520],"ferry":[510,601,549,564],"depot":[613,616,545,714],
	"factory":[545,573,692,585],"scrapyard":[466,676,566,540],"office":[530,695,479,532],
	"club":[565,705,564,522],"fringe":[558,536,581,699],"subway":[665,528,564,554]
}
const FLOORS := ["B1","1F","2F","3F"]
var s := Session.new()
var world: World
var folder := ""
var frames := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _snapshot(label: String,sheet: Image,cell: Vector2i) -> void:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.save_jpg(folder.path_join(label+".jpg"),.955)!=OK: failed+=1
	frames+=1
	frame.convert(Image.FORMAT_RGB8)
	frame.resize(544,306,Image.INTERPOLATE_BILINEAR)
	sheet.blit_rect(frame,Rect2i(0,0,544,306),cell*Vector2i(544,306))

func _pose(x: int,level: int,follow := true) -> void:
	s.feet=Vector2(x,765-level*150)
	s.level=level
	world.follow=follow
	world.facing=-1
	world.refresh(true)
	for i in 45: world.update_view(1./60.,true)
	if world.player.position.distance_to(s.feet)>1. or world.house._area!=s.harbor.area:
		failed+=1
		push_error("落脚或区域不一致 "+str(s.harbor.area)+" "+FLOORS[level])

func _parallax(area:String) -> void:
	# 同一次移动内取样，窗框留在墙面，外街和远岸的位移量必须不同。
	_pose(820,3)
	var layers=world.house._outlook
	var sheet:=Image.create(1088,612,false,Image.FORMAT_RGB8)
	await _snapshot(area+"-pan0",sheet,Vector2i.ZERO)
	if layers._lights.is_empty() or layers._lights.size()!=layers._streets.size():
		failed+=1
		push_error(area+" 缺少前后窗景")
		return
	var aperture:Control=layers._lights[-1].get_parent()
	var frame:=aperture.position
	var far:Vector2=layers.far.position
	var near:Vector2=layers.near.position
	var shore:Vector2=layers._lights[-1].position
	var street:Vector2=layers._streets[-1].position
	for n in range(1,49):
		world.navigate(1./60.,1,false)
		world.update_view(1./60.,true)
		world.house._process(0.)
		if n%16==0:
			var i:=n/16
			await _snapshot(area+"-pan"+str(i),sheet,Vector2i(i%2,i/2))
	var span:float=layers.far.position.x-far.x
	var middle:float=layers.near.position.x-near.x
	var distant:float=layers._lights[-1].position.x-shore.x
	var close:float=layers._streets[-1].position.x-street.x
	print(area," parallax ",Vector4(span,middle,distant,close))
	if not (span>middle and middle>0. and distant>close and close>0. and aperture.position==frame):
		failed+=1
		push_error(area+" 视差异常")
	if sheet.save_jpg(folder.path_join(area+"-pan.jpg"),.94)!=OK: failed+=1

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		print("Interior review requires a rendering device.")
		quit()
		return
	var args := OS.get_cmdline_user_args()
	folder=ProjectSettings.globalize_path("res://../build/interior-review/").simplify_path()
	if args.has("--depth"): folder=ProjectSettings.globalize_path("res://../build/interior-depth/").simplify_path()
	if args.has("--detail"): folder=folder.path_join("detail")
	DirAccess.make_dir_recursive_absolute(folder)
	if not InputMap.has_action("harbor_left"): InputMap.add_action("harbor_left")
	world=World.new()
	root.add_child(world)
	s.start(42)
	world.setup(s)
	if not is_instance_valid(world.building.keeper):
		push_error("角色未装配，不能用缺少演员的截图作为复查依据")
		quit(1)
		return
	world.markers=false
	world.weather.set_process(false)
	world.large_type=args.has("--detail")
	var cuts:=Image.create(1632,918,false,Image.FORMAT_RGB8)
	for area: String in SITES:
		s=Session.new()
		s.start(42)
		world.s=s
		s.day.day=16
		s.day.scarce=true
		s.day.hour=18
		s.harbor.shortcuts[area]=true
		if s.enter(area)!="" or s.harbor.area!=area: failed+=1
		world.refresh(true)
		world.weather._process(5.)
		var sheet := Image.create(1088,612,false,Image.FORMAT_RGB8)
		for level in 4:
			_pose(SITES[area][level],level)
			if area in ["club","subway","office"] and level==s.harbor.City.SITES[area].event[1]:
				s.harbor.inspect(s,"district_event")
				for i in 8: world.update_view(1./60.,true)
			await _snapshot(area+"-"+FLOORS[level],sheet,Vector2i(level%2,1-level/2))
			if s.harbor.city.preview!="":
				world.update_view(1./60.,true)
				await _snapshot(area+"-next",Image.create(544,306,false,Image.FORMAT_RGB8),Vector2i.ZERO)
			s.harbor.city.cancel()
		sheet.save_jpg(folder.path_join(area+".jpg"),.94)
		_pose(889,1,false)
		var index:=SITES.keys().find(area)
		if world.building._architecture!=area or world.building._structure.multimesh==null:
			failed+=1
			push_error(area+" 构件未更新")
		await _snapshot(area+"-cut",cuts,Vector2i(index%3,index/3))
		if args.has("--depth"): await _parallax(area)
		if area=="apartment":
			_pose(1065,1)
			world.stairs(1)
			for n in 104:
				world.navigate(1./60.,0,false)
				world.update_view(1./60.,true)
				if n in [8,29,30,54]:
					await _snapshot("stair-"+str(n),sheet,Vector2i(int(n>=30),int(n in [29,54])))
				if not world.stair: break
			if s.level!=2: failed+=1
			sheet.save_jpg(folder.path_join("stairs.jpg"),.94)
		elif area=="fringe":
			_pose(699,3)
			s.harbor.inspect(s,"district_event")
			s.harbor.registered=true
			s.harbor.inspect(s,"district_event")
			_pose(699,3)
			world.house._process(1.)
			await _snapshot("seven",sheet,Vector2i.ZERO)
		elif area=="factory":
			_pose(692,2)
			s.harbor.inspect(s,"district_event")
			_pose(692,2)
			await _snapshot("release",sheet,Vector2i.ZERO)
		elif area=="depot":
			s.harbor.registered=true
			_pose(714,3)
			await _snapshot("signed",sheet,Vector2i.ZERO)
		print(area," ",frames)
	if cuts.save_jpg(folder.path_join("roofs.jpg"),.945)!=OK: failed+=1
	world.queue_free()
	await create_timer(.5).timeout
	print("Interior review: %d frames, %d failed" % [frames,failed])
	quit(1 if failed else 0)
