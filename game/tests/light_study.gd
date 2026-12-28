extends SceneTree
## Godot --path game --script res://tests/light_study.gd -- --shots
## 在 build/light-study 下输出静态位置与连续移动图组。无图形环境则只检查状态。
const Map=preload("res://world/map.gd")
const Locomotion=preload("res://world/locomotion.gd")
var m
var s=preload("res://core/session.gd").new()
var fails:=0
var tests:=0
var sheet:Image
var path:=""
var prefix:="after"
var visual:=false
const CLIP=Vector2i(342,343)

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,reason:String)->void:
	tests+=1
	if not ok: push_error(reason);fails+=1

func step(n:int)->void:
	for i in n: m.update_view(1./60.,true)

func frame(i:int)->void:
	if not visual: return
	for j in 3: await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if i==0: sheet=Image.create_empty(CLIP.x*4,CLIP.y*3,false,img.get_format())
	var b=m.building
	var foot:Vector2=b.camera.unproject_position(b.player_body.global_position)/Vector2(b.view.size)
	var start:=Vector2i(foot*Vector2(img.get_size()))-Vector2i(CLIP.x/2,CLIP.y-81)
	start=start.clamp(Vector2i.ZERO,img.get_size()-CLIP)
	sheet.blit_rect(img,Rect2i(start,CLIP),Vector2i(i%4,floori(i/4.))*CLIP)
	if i in [0,6,7,11]: check(img.save_png(path+prefix+str(i)+".png")==OK,"write scene")
	if i==11: check(sheet.save_png(path+prefix+".png")==OK,"write matrix")

func place(x:float,y:int)->void:
	s.feet=Vector2(x,765.-y*150.)
	s.level=y
	m.follow=true
	m.refresh(true)
	m.weather.set_process(false)
	step(40)

func route(area:String)->void:
	s.day.hour=18
	s.day.raid="away"
	s.harbor.area=area
	var spec:Dictionary=s.harbor.ROUTES[area]
	s.run.prepare(spec.time,spec.exit,spec.levels,[])

func check_soles()->void:
	var g=m.building._projected
	var k=m.building.keeper
	var frame:Vector4=k.surface.get_shader_parameter("body_frame")
	check(g.soles.size()==4 and frame.w>.3,"actor scale and sole projections")
	var raised:Node3D=k.joints["Boot1"]
	var at:=raised.position
	raised.global_position+=Vector3.UP*.37
	g.sync(m,m.player,k,0.)
	check(g.soles[2].z==0. and g.soles[3].z==0.,"raised boot loses contact")
	raised.position=at
	g.sync(m,m.player,k,0.)
	check(maxf(g.soles[2].z,g.soles[3].z)>.5,"planted boot meets floor")

func run()->void:
	if not InputMap.has_action("harbor_left"): InputMap.add_action("harbor_left")
	prefix="before" if "--before" in OS.get_cmdline_user_args() else "after"
	visual=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	path=OS.get_environment("FOG_LIGHT_SHOTS")
	if path=="": path=ProjectSettings.globalize_path("res://../build/light-study/").simplify_path()
	path+="/"
	DirAccess.make_dir_recursive_absolute(path)
	s.start(2)
	m=Map.new()
	root.add_child(m)
	m.setup(s)
	m.markers=false
	for i in 4:
		place([690,754,851,924][i],3)
		check(m.building._projected.visible,"bedroom shadow")
		await frame(i)
	check_soles()
	place(1314.,1)
	var prior:Color=m.player._sky
	place(1315.,1)
	check(absf(prior.r-m.player._sky.r)<.025,"ambient crossing yard door")
	s.day.day=2
	s.day.hour=12
	m.refresh()
	s.day.hour=18
	m.refresh()
	m.weather._process(.19)
	check(m.weather.hour>12. and m.weather.hour<18.,"gradual daylight")
	s.day.day=16
	route("street")
	for i in 4:
		place([633,684,780,921][i],1)
		await frame(4+i)
	route("pier")
	for i in 4:
		place([857,991,1092,1208][i],1)
		await frame(8+i)
	var before:float=m.player._film
	check(m.weather.rain_at(Vector2(1210,615))>.35 and m.weather.rain_at(Vector2(571,615))==0.,"ramp and waiting room")
	check(before>.2 and m.building.keeper.surface.get_shader_parameter("wet")>.2,"soaked shoes and coat")
	place(850.,1)
	check(m.player._film<before and m.player._fabric>m.player._damp,"shelter preserves coat moisture")
	place(1065.,1)
	prefix+="Motion"
	var cast:float=m.building._projected.sweep
	var lifted:=false
	# 同一段湿栈桥取十二帧，最后一帧走到船首灯后四十像素。
	var speed:=Locomotion.speed(Locomotion.WALK,true)
	if s.flow.modern: speed*=s.body.pace()
	var duration:float=(m.pier.BOW.x+40.-m.player.position.x)/speed
	var per_frame:=ceili(duration*60./12.)
	for i in 12:
		for j in per_frame:
			m.navigate(1./60.,1,true,Locomotion.WALK)
			step(1)
			var pads:PackedVector4Array=m.building._projected.soles
			lifted=lifted or minf(pads[0].z,pads[2].z)<.2
		await frame(i)
	check(lifted and cast*m.building._projected.sweep<0.,"crossing pier lamp turns shadow while weight shifts")
	m.queue_free()
	await process_frame
	print("Light study ",tests," checks, ",fails," failed")
	quit(int(fails>0))
