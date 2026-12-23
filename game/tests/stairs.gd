extends SceneTree
## 逐帧运行商店、街区、外出楼梯，记录鞋底着地时刻。-- --shots 输出同一趟的实机截图。
const Map=preload("res://world/map.gd")
const Session=preload("res://core/session.gd")
var s:=Session.new()
var world:=Map.new()
var elapsed:=0.
var contacts:Array[float]=[]
var errors:=0
var checks:=0

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,why:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(why)

func _land() -> void:
	if world.player._phase in ["up","down"]:
		if not contacts.is_empty(): check(elapsed-contacts.back()>.125,"clustered steps")
		contacts.append(elapsed)

func _flight(area:String,up:bool,quiet:bool,fps:int) -> float:
	var street:=area=="street"
	var ends:Vector2=Vector2(291,421) if street else (world.building.SHOP if area=="shop" else world.building.FLAT)
	var next:=2 if up else 1
	s.level=3-next
	s.feet=Vector2(ends.y if up else ends.x,765-150*s.level)
	world.quiet=quiet
	world.refresh(true)
	world.stairs(1 if up else -1)
	contacts.clear()
	elapsed=0.
	var paused:=false
	var frames:=0
	var blocked:=true
	var dt:=1./fps
	var capture:=fps==60 and not quiet and OS.get_cmdline_user_args().has("--shots") and DisplayServer.get_name()!="headless"
	var name:="%s-%s"%[area,"up" if up else "down"]
	for n in fps*8:
		elapsed+=dt
		world.navigate(dt,0,quiet)
		if world.stair and (s.level==next or world.nearby()!=""): blocked=false
		if fps==30 and not paused and contacts.size()==5:
			# 暂停整理背包时骨架回到站姿，恢复时不能补播头五个脚步。
			world.player.pose(world.facing,false)
			paused=true
		if capture:
			world.update_view(dt,true)
			if contacts.size() in [3,6,9] and contacts.size()>frames:
				frames=contacts.size()
				await RenderingServer.frame_post_draw
				var path:="user://stairs-%s-%d.png"%[name,frames]
				check(root.get_texture().get_image().save_png(path)==OK,"render "+name)
		if not world.stair: break
	check(blocked,"same floor until landing "+name)
	check(s.level==next and not world.stair,"arrived "+name)
	check(s.feet==Vector2(ends.x if up else ends.y,765.-150.*next),"precise landing "+name)
	check(contacts.size()==13,"one contact per tread "+name)
	check(elapsed>2.15 and elapsed<4.,"flight duration "+name)
	if fps==60: print(name," quiet=",quiet," ",snappedf(elapsed,.001),"s ",contacts.size()," contacts")
	return elapsed

func _run() -> void:
	s.start(893)
	root.add_child(world)
	world.setup(s)
	world.player.planted.connect(_land)
	for area in ["shop","street","apartment"]:
		if area=="street":
			s.day.day=9
			s.day.hour=18
			s.day.shop="closed"
			preload("res://tests/trading_fixture.gd").prepare(s)
			check(s.enter("walk_apartment")=="","leave shop")
		if area=="apartment":
			s.feet=Vector2(s.harbor.STREET_DOORS.apartment,615)
			s.level=1
			check(s.harbor.cross(s,"to_apartment")=="" and s.harbor.area==area,"enter apartment")
		for up in [true,false]:
			var low:float=await _flight(area,up,false,30)
			var normal:float=await _flight(area,up,false,60)
			var fast:float=await _flight(area,up,false,144)
			var quiet:float=await _flight(area,up,true,60)
			check(absf(low-fast)<.115,"frame rate independent "+area)
			check(quiet>normal,"quiet pace "+area)
	world.queue_free()
	await process_frame
	print("Stairs: %d checks, %d failures"%[checks,errors])
	quit(int(errors!=0))
