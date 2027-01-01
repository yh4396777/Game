extends "res://tests/trail_access.gd"
## 同一脚点与相机各拍两张。只切换包中原件的电源，不改变时间、天气和掉落。
const Deck=preload("res://raid/road_decks.gd")
const Life=preload("res://raid/streetscape.gd")
const Night=preload("res://world/night_exposure.gd")
const DISTRICTS:={
	"shop":631,"laundry":628,"pump":625,"berth":780,"fish":798,"kite":690,"chain":711,
	"tunnel":673,"sluice":537,"drydock":737,"crane":708,"turbine":806,"photo":715,
	"villa_hall":624,"dorm_clinic":649,"mill_press":693,"sewer_cellar":639,
	"salon_stage":638,"tower_roof":709,"dorm_roof":659,"mill_secret":659
}
var shooting:=false
var folder:=""
var torch:=""
var count:=0
var metrics:FileAccess
var exposure:={}

func _capture(name_id:String) -> Image:
	for n in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.save_png(folder.path_join(name_id+".png"))==OK,name_id+" 保存视口")
	return image

func _range(values:Array[float]) -> float:
	if values.size()<4: return 0.
	values.sort()
	return values[int(.9*values.size())]-values[int(.1*values.size())]

# 同一像素成对相减。灯头前 44 至 145 个街面像素是手能照到的近处，
# 侧样取光轴上方的实景，不把灯头晕光、表盘或下沿滤罐算成照亮了物件。
func _measure(label:String,dark:Image,lit:Image,source:Vector2,axis:Vector2,unit:float) -> void:
	var fit:=root.get_final_transform()
	var bounds:=Rect2i(Vector2i.ZERO,lit.get_size()).grow(-4)
	var road:Array[float]=[]
	var off:Array[float]=[]
	var on:Array[float]=[]
	var gain:=0.
	var side:=0.
	var rest:=0
	var world:=0.
	var n:=0
	for y in range(132,763,12):
		for x in range(104,1498,12):
			var px:=Vector2i(fit*Vector2(x,y))
			if not bounds.has_point(px): continue
			world+=dark.get_pixelv(px).get_luminance()
			n+=1
	for x in range(-114,183,3):
		for y in range(-17,11,2):
			var p:Vector2=g.world.stage.to_global(g.s.feet+Vector2(x,y))
			var px:=Vector2i(fit*p)
			if bounds.has_point(px): road.append(dark.get_pixelv(px).get_luminance())
	for along in range(44,146,2):
		for k in range(-4,5):
			var cross:=Vector2(-axis.y,axis.x)*signf(axis.x)
			var p:=source+(axis*along+cross*k*.038*along)*unit
			var px:=Vector2i(fit*p)
			if bounds.has_point(px):
				var a:=dark.get_pixelv(px).get_luminance()
				var b:=lit.get_pixelv(px).get_luminance()
				off.append(a)
				on.append(b)
				gain+=b-a
			px=Vector2i(fit*(p-cross*(53.+.34*along)*unit))
			if bounds.has_point(px):
				side+=absf(lit.get_pixelv(px).get_luminance()-dark.get_pixelv(px).get_luminance())
				rest+=1
	world/=maxi(1,n)
	gain/=maxi(1,off.size())
	side/=maxi(1,rest)
	var route:=_range(road)
	var unlit:=_range(off)
	var detail:=_range(on)
	var line:="%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f,%.3f,%.3f,%d" % [
		label,world,route,gain,side,unlit,detail,axis.x,axis.y,unit,off.size()]
	print("NIGHT ",line)
	metrics.store_line(line)
	metrics.flush()
	check(off.size()>120,label+" 灯束有足够取样")
	check(gain>side+.115 and side<.04,label+" 手电正前方比同距离侧面更亮")
	check(route>.045,label+" 未开灯仍有路面轮廓")
	check(detail>.075 and detail>=unlit-.04,label+" 光下仍能分清材质和纹路")
	check(world>.055 and world<.26,label+" 夜色保留明暗层次")
	exposure[label]=world

func _prepare(direction:int) -> void:
	var m=g.world
	g.s.run.patrols.clear()
	m.follow=true
	m.facing=direction
	m.player.pose(direction,false)
	g._sync(true)
	m.facing=direction
	m.player.pose(direction,false)
	settle(49)
	g.notice.hide()
	m.bearings.age=m.bearings.DISPLAY
	if m.street.visible: m.street._process(0.)
	m.update_view(0.,true)

func _aim(y:float) -> Vector2:
	var m=g.world
	var lamp=g.beam
	var source:Vector2=lamp.material_light.get_shader_parameter("source")
	var prior:Vector2=lamp.previous
	lamp.previous=source+Vector2(0.,y)
	lamp.sync(m,.95,true)
	for n in 12:
		m.building.keeper.previous_time=m.phase-1./30.
		m.building.sync(m)
	lamp.sync(m,0.,true)
	lamp.previous=prior
	return lamp.material_light.get_shader_parameter("axis")

func _pair(label:String,direction:=1) -> void:
	var m=g.world
	_prepare(direction)
	var lamp=g.beam
	var s=g.s
	var place:Vector2=s.feet
	var frame:Transform2D=m.stage.global_transform
	var air:float=s.run.remaining
	var depth:float=m._grade.get_shader_parameter("night_depth")
	check(depth>.18 and depth<.62,label+" 夜间照明生效")
	check(not s.lit() and not lamp.field.visible,label+" 手电关闭")
	var before:Image
	if shooting: before=await _capture(label+"-off")
	check(s.switch_light(torch)=="" and s.lit(),label+" 手里的灯")
	# 隐藏鼠标输入，保留同一手腕俯角。让实际手臂与镜筒自行决定投影。
	lamp.pitch=.085
	m.building.keeper.torch_pitch=.085
	# 只让演员抬手到位。更新整个世界会让雨、镜头、巡逻和手腕一起移动。
	for n in 12:
		m.building.keeper.previous_time=m.phase-1./30.
		m.building.sync(m)
	lamp.sync(m,0.,true)
	check(lamp.field.visible and lamp.refresh.visible,label+" 近景实际灯筒")
	if lamp.field.visible:
		var source:Vector2=lamp.material_light.get_shader_parameter("source")
		var axis:Vector2=lamp.material_light.get_shader_parameter("axis")
		var unit:float=lamp.material_light.get_shader_parameter("unit")
		check(axis.x*direction>.63 and source.is_finite() and unit>.4,label+" 光轴随身")
		var ceiling:float=lamp.material_light.get_shader_parameter("ceiling")
		var floor_y:float=lamp.material_light.get_shader_parameter("floor_plane")
		check(ceiling<0 and floor_y>0 and ceiling<floor_y-125.,label+" 灯筒在层间")
		if label in ["site-office","sewer_cellar"]:
			var walls:Vector2=lamp.material_light.get_shader_parameter("walls")
			check(walls.x<0 and walls.y>0 and walls.length()<1800. and is_equal_approx(floor_y-ceiling,148.),label+" 墙界和楼板")
		if shooting:
			var after:=await _capture(label+"-on")
			_measure(label,before,after,source,axis,unit)
		if label in ["pump","pump-upper"]:
			var up:=_aim(-334.)
			var down:=_aim(322.)
			check(up.x*direction>.6 and down.x*direction>.6 and up.y<down.y-.24,label+" 同向抬低手腕 "+str(up)+" "+str(down))
		count+=1
	check(s.switch_light()=="" and not s.lit(),label+" 灯关回去")
	m.update_view(0.,true)
	lamp.sync(m,0.,true)
	check(not lamp.field.visible and not lamp.refresh.visible,label+" 关闭不留光")
	check(s.feet==place and is_equal_approx(s.run.remaining,air),label+" 同一脚点和余量")
	check(frame.is_equal_approx(m.stage.global_transform),label+" 相机不跳")

func _site(id:String,x:int,upper:=false) -> void:
	var s=g.s
	s.harbor.trail.road={}
	check(s.harbor.trail.arrive(id),"能布置 "+id)
	var row:Dictionary=Sections.sections[id]
	s.level=row.top if upper else row.base
	s.feet=Vector2(x,765-150*s.level)
	s.harbor.TrailRun._land(s)

func _block(line:int,index:int,at:int) -> void:
	var s=g.s
	Roads.enter(s,line,true)
	s.harbor.trail.road.index=index
	s.level=Deck.street(s)
	s.feet=Vector2(at,765-150*s.level)
	Roads._arrive(s)

# 可选全图核查。真正切换地点、楼层与电网，检查送给渲染器的数据。
# 这部分可在无视口模式运行，与下面用截图量亮度分开计。
func _probe(label:String) -> void:
	g.s.run.patrols.clear()
	g._sync(true)
	var m=g.world
	m.update_view(0.,true)
	var grading:ShaderMaterial=m._grade
	var depth:float=grading.get_shader_parameter("night_depth")
	var frame:Vector4=grading.get_shader_parameter("stage_frame")
	var bulbs:int=grading.get_shader_parameter("bulb_count")
	var floors:Vector2=grading.get_shader_parameter("floor_limits")
	var trail=g.s.harbor.trail
	var expected:=Vector2(g.s.feet.y,g.s.feet.y)
	if trail.road.is_empty():
		var profile:Dictionary=Sections.sections[trail.at]
		expected=Vector2(765.-150.*profile.top,765.-150.*profile.base)
	elif g.s.level!=Deck.street(g.s):
		var curb:=765.-150.*Deck.street(g.s)
		expected=Vector2(minf(curb,g.s.feet.y),maxf(curb,g.s.feet.y))
	check(floors==expected,label+" 路沿留光只落在实际楼层")
	check(m.street.trail_stage.visible and depth>.18 and depth<.62,label+" 夜色生效")
	check(frame.is_finite() and frame.z>0 and frame.w>0 and bulbs>=0 and bulbs<=Night.MAX_LIGHTS,label+" 灯位和画幅")

func _sweep() -> void:
	start(8)
	var s=g.s
	var trail=s.harbor.trail
	var landings:=0
	for id:String in Sections.sections:
		var section:Dictionary=Sections.sections[id]
		var row:Dictionary=trail.SEGMENTS[id]
		for level in range(section.base,section.top+1):
			_site(id,roundi((row.left+row.right)*.5),level==section.top)
			_probe(id+" "+str(level))
			landings+=1
	var grids:=0
	var decks:=0
	for line in Roads.LINKS.size():
		# 各条线前三个区的中段连廊，包含街面之上与之下的两种剖面。
		for zone in 3:
			var index:=Roads.SPAN*zone+16
			_block(line,index,620)
			var lane:=Deck.profile(trail.road,index)
			check(not lane.is_empty(),"旧线中段连廊")
			if lane.is_empty(): continue
			s.level+=lane.offset
			s.feet.y=765.-150.*s.level
			_probe("连廊 "+Life.key(line,index))
			decks+=1
		for index in range(30,Roads.COUNT,Roads.SPAN):
			_block(line,index,620)
			var substation:=Life.key(line,index)
			_probe(substation)
			var limits:Vector2=g.world._grade.get_shader_parameter("blackout")
			check(limits.x<s.feet.x and limits.y>s.feet.x,substation+" 停电街区覆盖脚点")
			trail.power[substation]=true
			_probe(substation)
			check(g.world._grade.get_shader_parameter("blackout")==Vector2.ZERO,substation+" 来电撤下暗区")
			grids+=1
	print("Night routes ",landings," floors, ",decks," decks, ",grids," circuits")

func run()->void:
	shooting=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	if shooting:
		folder=OS.get_environment("FOG_TRAIL_SHOTS")
		if not folder: folder=ProjectSettings.globalize_path("user://night-illumination")
		DirAccess.make_dir_recursive_absolute(folder)
		metrics=FileAccess.open(folder.path_join("samples.csv"),FileAccess.WRITE)
		metrics.store_line("label,mean,floor_span,gain,spill,off_span,on_span,axis_x,axis_y,zoom,pixels")
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(8)
	var s=g.s
	for id in Sections.sections:
		check(Sections.sections[id].scene in Night.PROFILES,id+" 地区照度")
	print("Sections ",Sections.sections.size())
	g._apply_access({"show_keys":false,"ink":false,"large":false})
	g.world.markers=false
	g.world.street.set_process(false)
	torch=s.carried("flashlight").get("id","")
	if torch=="": torch=s.inv.add("flashlight","bag",62,"手电")
	check(torch!="" and s.light_source(torch),"携带原件")
	for id:String in DISTRICTS:
		_site(id,DISTRICTS[id])
		await _pair(id)
	_site("pump",850,true)
	await _pair("pump-upper",-1)
	_site("sewer_cellar",DISTRICTS.sewer_cellar)
	g._apply_access({"show_keys":false,"ink":true,"large":true})
	await _pair("sewer-ink")
	g._apply_access({"show_keys":false,"ink":false,"large":false})
	for line in Roads.LINKS.size():
		_block(line,Roads.hub(line,28),628)
		await _pair("line"+str(line))
	var index:=Roads.SPAN+30
	_block(0,index,620)
	check(Life.dark(s.harbor.trail,index),"配电闸断开")
	await _pair("street-out")
	s.harbor.trail.power[Life.key(0,index)]=true
	await _pair("street-grid")
	s.harbor.roaming=false
	s.harbor.trail.road={}
	for id:String in s.harbor.ROUTES:
		s.harbor._arrive(s,id)
		s.level=1
		s.feet=Vector2(667,615)
		await _pair("site-"+id)
	check(count>=40,"跨街、分翼、长街和固定室内")
	if shooting:
		check(exposure["sewer-ink"]>exposure.sewer_cellar+.015,"深墨大字保留更多明处")
		check(exposure["street-grid"]>exposure["street-out"]+.04,"供电恢复后明暗确有变化")
	for light in s.inv.list_at("bag"):
		if s.light_source(light.id): s.inv.remove(light.id)
	check(s.switch_light()!="" and not s.lit(),"没有手电或油灯时不能凭空开灯")
	_prepare(1)
	g.beam.sync(g.world,0.,true)
	check(not g.beam.field.visible and g.world._grade.get_shader_parameter("night_depth")>.18,"无灯时继续沿用夜色")
	g.command("new")
	g._sync(true)
	g.world.update_view(0.,true)
	check(not g.s.away() and is_zero_approx(g.world._grade.get_shader_parameter("night_depth")),"回铺后不带入夜探照度")
	if "--all-routes" in OS.get_cmdline_user_args(): _sweep()
	if metrics: metrics.close()
	g.queue_free()
	await process_frame
	print("Night illumination ",count," pairs, ",checks," checks, ",failed," failed")
	quit(int(failed>0))
