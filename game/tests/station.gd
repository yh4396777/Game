extends SceneTree
## Actual shop commands in memory, with optional frame strips from the main viewport.
const DT:=1./60.
const Pose=preload("res://world/station_pose.gd")
var g
var s
var a
var h
var work
var folder:=""
var shots:=false
var failures:=0
var passed:=0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	if ok: passed+=1
	else:
		failures+=1
		push_error(label)

func step(n:int) -> void:
	for i in n: g.step(DT)

func key(id:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=id
	e.pressed=true
	g._input(e)

func place(level:int,x:float) -> void:
	s.level=level
	s.feet=Vector2(x,765.-150.*level)
	g.world.follow=true
	g._sync(true)
	step(32)

func shot(id:String,idx:int,picture:Image) -> void:
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var at:Vector2
	if h.visible: at=Vector2(h.place+h.pan+45.,525.)
	else: at=g.world.stage.to_global(s.feet-Vector2(0,50))
	var screen:=root.get_texture().get_image()
	var p:=Vector2i(at*Vector2(screen.get_size())/Vector2(1600,900))-Vector2i(180,175)
	p=p.clamp(Vector2i.ZERO,screen.get_size()-Vector2i(360,350))
	screen.convert(Image.FORMAT_RGB8)
	picture.blit_rect(screen,Rect2i(p,Vector2i(360,350)),Vector2i(idx%3*360,idx/3*350))
	if idx==5: check(picture.save_png(folder.path_join(id+".png"))==OK,id+" save")

func examine(id:String,interrupt:="",resume:="industry") -> void:
	check(work.active,id+" start")
	if not work.active: return
	var model=work._model
	var clip=work.clip
	var stamp:Dictionary=s.inv.dump().duplicate(true)
	var hour:int=s.day.hour
	g.command("work/submit")
	check(s.day.hour==hour and work.clip==clip and stamp==s.inv.dump(),id+" repeat submit")
	var stamps:=[.15,.39,.46,.58,.69,.82]
	var index:=0
	var contacts:=0
	var slip:=0.
	var screen_error:=0.
	var feet:={}
	var sheet:=Image.create(1080,700,false,Image.FORMAT_RGB8) if shots else null
	for n in 480:
		g.step(DT)
		if not work.active: break
		if work.approaching: continue
		if shots and index<6 and clip.t>=stamps[index]:
			await shot(id,index,sheet)
			index+=1
		if clip.contact:
			if clip.action in ["valve","lever","sow"]:
				var hand:Node3D=model.joints["Hand"+str(-clip.facing)]
				var palm:=Pose.grip_center(-clip.facing)
				if contacts==0:
					var first:Node3D=model.joints["Finger"+str(-clip.facing)+"_0"]
					var last:Node3D=model.joints["Finger"+str(-clip.facing)+"_3"]
					var span:=first.position.distance_to(last.position)
					check(first.position.x<palm.x and palm.x<last.position.x and first.position.y<palm.y and palm.y<first.position.y*.6,id+" grip behind knuckles")
					check(palm.z*clip.facing>span*.4 and palm.z*clip.facing<span,id+" grip inside curled fingers")
				# Project the posed rig through its camera, independently of the IK target.
				var center:=hand.to_global(palm)
				var visual:Vector2
				if h.visible: visual=h._project(center)
				else:
					var b=g.world.building
					var px:Vector2=b.camera.unproject_position(center)
					visual=b._image.position+(px-Vector2(b.view.size)*.5)*b._image.scale
				screen_error=maxf(screen_error,visual.distance_to(clip.knob()))
			for tag in ["Boot1","Boot-1"]:
				var pt:Vector3=model.joints[tag].to_global(Vector3(-13.,-20.,0.))
				if not feet.has(tag): feet[tag]=pt
				slip=maxf(slip,model.to_local(pt).distance_to(model.to_local(feet[tag]))/model.UNIT*clip.pixel)
			if clip.action=="crate": check(clip.grip_points.size()==2 and clip.cargo.visible,id+" handles")
			contacts+=1
			if contacts==3:
				var time:float=clip.t
				g._background(true)
				step(15)
				check(clip.t==time and g.paused,id+" frozen")
				g._background(false)
				key(KEY_ESCAPE)
				check(not g.paused and work.active,id+" continue")
			if contacts==6 and interrupt=="escape": key(KEY_ESCAPE)
			if contacts==6 and interrupt=="click":
				var mouse:=InputEventMouseButton.new()
				mouse.pressed=true
				mouse.button_index=MOUSE_BUTTON_LEFT
				g._unhandled_input(mouse)
	step(3)
	print(id," grip=",clip.error_px," slip=",slip," screen=",screen_error," contact frames=",contacts)
	check(contacts>=6 and clip.error_px<2. and slip<1.2 and screen_error<1.2,id+" accuracy")
	check(not work.active and not model.station and not clip.cargo and g.panel.page==resume,id+" return "+g.panel.page)
	check(s.inv.dump()==stamp,id+" no extra stock changes")
	g.panel.clear()

func submit(kind:String) -> void:
	var item:String=s.inv.add(a.RECIPES[kind].source,"shelf",87,"test")
	check(a.execute(s,"pick:"+kind+":"+item)=="","plan "+kind)
	g.show_page("industry","review")
	g.command("work/submit")

func _run() -> void:
	shots=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots")
	if shots:
		folder=OS.get_environment("FOG_TRAIL_SHOTS")
		if folder.is_empty(): folder=ProjectSettings.globalize_path("res://../build/work-action/").simplify_path()
		DirAccess.make_dir_recursive_absolute(folder)
	g=preload("res://main.gd").new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	s=g.s
	h=g.halls
	a=s.industry
	work=g.work_action
	s.day.day=6
	s.day.waterworks=true
	s.inv.built=true
	for kind in ["brewery","leafhouse","clinic","crafts","customs"]: a.levels[kind]=2
	g.world.markers=false
	place(1,1345)
	g.command("hall/garden")
	g.show_page("industry","plot:0")
	g.command("work/collect")
	check(not work.active and g.panel.visible,"rejected operation")
	var seed:String=s.inv.add("grape_seed","shelf",83,"test")
	g.command("work/plant:0:"+seed)
	await examine("sow")
	var water:String=s.inv.add("raw","shelf",85,"test")
	g.show_page("industry","plot:0")
	g.command("work/water:0:"+water)
	await examine("water")
	var f:Dictionary=a.fields[0]
	f.ready.append({"kind":"grape","loc":"shelf","q":84,"origin":"test","cost":0})
	g.show_page("industry","plot:0")
	g.command("work/collect")
	await examine("pluck")
	g.command("hall/brew")
	submit("beer")
	await examine("brew")
	s.day.day+=1
	g.show_page("industry","review")
	g.command("work/collect")
	await examine("crate")
	g.command("hall/mill")
	submit("medicine")
	await examine("lever")
	submit("craft")
	await examine("escape","escape")
	submit("tobacco")
	await examine("click","click")
	g.command("hall/exit")
	s.installs.waterworks={"site":"east","facing":1}
	place(0,775.)
	submit("water")
	await examine("cellar")
	place(2,656.)
	s.day.day+=1
	submit("tobacco")
	await examine("workshop")
	var box:String=s.inv.add("wood","bag",89,"test")
	for side in [1,-1]:
		s.installs.store={"site":"middle","facing":side}
		place(0,510+side*71.)
		g.interact("store")
		check(box!="" and s.inv.move(box,"store" if side==1 else "bag")=="","box")
		key(KEY_ESCAPE)
		check(work.active and work.clip.into_store==(side==1),"crate direction")
		await examine("stock"+str(side),"","")
	g.interact("store")
	key(KEY_ESCAPE)
	check(not work.active,"closed unmodified stock")
	g.command("hall/garden")
	g.show_page("industry","plot:0")
	var last:String=s.inv.add("leaf_seed","store",82,"test")
	g.command("work/plant:0:"+last)
	for i in 240:
		if h.actor.station: break
		g.step(DT)
	check(work.active and h.actor.station!=null,"room change while sowing")
	g.command("hall/exit")
	step(4)
	check(not work.active and not h.actor.station and not g.panel.visible and not s.inv.items.has(last),"cancel on exit")
	g.queue_free()
	await create_timer(.25).timeout
	print("Station ",passed," passed, ",failures," failed")
	quit(int(failures>0))
