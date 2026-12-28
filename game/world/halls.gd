extends Node2D
## The back rooms share the day's physical plots, batch numbers and staff.
## Walking here does not advance a second copy of the shop or the clock.
signal request(action: String)
signal footfall
const T = preload("res://ui/theme.gd")
const Keeper = preload("res://world/keeper_3d.gd")
const Locomotion = preload("res://world/locomotion.gd")
const PLATES := {"garden":preload("res://art/garden.png"),"brew":preload("res://art/brew.png"),"mill":preload("res://art/mill.png"),"roof":preload("res://art/far.png")}
const Roof = preload("res://world/roof.gd")
# 灯罩中心，按各室工作平面坐标记录。第三盏空位放在照射范围以外。
const LAMPS := {"garden":Vector3(273,1277,-900),"brew":Vector3(696,1070,-900),"mill":Vector3(408,1001,1458),"roof":Vector3(210,1464,-900)}
const HEIGHT := {"garden":Vector3(99,99,0),"brew":Vector3(117,117,0),"mill":Vector3(311,319,330),"roof":Vector3(269,319,0)}
const Props = preload("res://world/hall_props.gd")
const Work = preload("res://world/station_action.gd")
const FEET := 724.0
const CYCLE := Locomotion.CYCLE*(435.*1.7/CAMERA_SIZE)/108.
const RUN_CYCLE := 297.
const RUN_SPEED := 318.
const CAMERA_SIZE := 2.04
var hall := ""
var place := 260.0
var pan := 0.0
var targets := []
var aim := -1
var facing := 1
var gait := 0.0
var time := 0.0
var focus := -1
var proximity := -1
var _show := 0.0
var _hover := -1
var _cursor := Vector2.ZERO
var view := SubViewport.new()
var actor = Keeper.new()
var s
var grading := ShaderMaterial.new()
var plate := Sprite2D.new()
var layer := Node2D.new()
var glint: Texture2D
var cast:=0.
var tint:=Color.WHITE
var steam:=0.
var belt:=0.
var idle_motion:=0.
var on_line:=false

func _ready() -> void:
	hide()
	add_child(view)
	view.size=Vector2i(808,1192)
	view.msaa_3d=Viewport.MSAA_4X
	view.transparent_bg=true
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=CAMERA_SIZE
	cam.position=Vector3(0,.92,3.)
	view.add_child(cam)
	view.add_child(actor)
	plate.material=grading
	grading.shader=preload("res://world/worklight.gdshader")
	add_child(plate)
	add_child(layer)
	layer.draw.connect(_scene)

func visit(id: String, session, glow: Texture2D) -> void:
	if not PLATES.has(id): return
	if id=="roof" and not session.facilities.expansions.has("roof"): return
	s=session
	s.facilities.roof_station=0
	glint=glow
	var coming_from:=hall
	hall=id
	plate.texture=PLATES[id]
	plate.scale=Vector2(1824,1026)/plate.texture.get_size()
	plate.material=get_parent().world.weather.material if id=="roof" else grading
	if id=="roof": plate.scale=Vector2(4232,2484)/plate.texture.get_size()
	grading.set_shader_parameter("room",PLATES.keys().find(id))
	grading.set_shader_parameter("lamps",LAMPS[id])
	grading.set_shader_parameter("height",HEIGHT[id])
	place=1230 if (id=="garden" and coming_from=="brew") or (id=="brew" and coming_from=="mill") else 285
	proximity=-1
	aim=-1
	_hover=-1
	facing=-1 if place>800 else 1
	pan=0. if get_parent().panel.quiet_motion else (800-place)*.13
	refresh()
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	show()
	tick(0,0,false)

func leave() -> void:
	if s: s.facilities.roof_station=0
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	hide()
	hall=""
	aim=-1

func refresh() -> void:
	targets.clear()
	match hall:
		"roof": targets=Roof.targets(s)
		"garden":
			targets.append([133,636,"回店","hall/exit"])
			var plots: Array=s.industry.fields
			for i in plots.size():
				var f: Dictionary=plots[i]
				var name_text: String="播种" if f.is_empty() else s.inv.info(f.kind).name
				if not f.is_empty() and not f.ready.is_empty(): name_text="收获"
				elif not f.is_empty() and f.water.is_empty(): name_text+="　缺水"
				targets.append([240+1090*(i+.5)/plots.size(),492,name_text,"industry/plot:"+str(i)])
			targets.append([1435,515,"供水台","industry/line:waterworks"])
			targets.append([1510,631,"酒坊","hall/brew"])
		"brew":
			targets=[[123,627,"温室","hall/garden"],[479,423,"麦芽","industry/item:beer"],
				[879,397,"酒坊","industry/line:brewery"],[1232,418,"葡萄酒","industry/item:wine"],[1497,638,"制造间","hall/mill"]]
		"mill":
			targets=[[117,637,"酒坊","hall/brew"],[328,488,"烟草台","industry/line:leafhouse"],
				[570,436,"药品台","industry/line:clinic"],[809,412,"藏品台","industry/line:crafts"],
				[1077,422,"定制台","industry/line:customs"],[1325,510,"流水线","industry/automation"],[1492,627,"回店","hall/exit"]]
	layer.queue_redraw()

func _nearest(x: float,reach: float) -> int:
	var result:=-1
	for i in targets.size():
		var d:=absf(x-targets[i][0])
		if d<reach:
			reach=d
			result=i
	return result

func click(pos: Vector2) -> void:
	if pos.y<205 or pos.y>807: return
	aim=_nearest(pos.x-pan,156)
	_hover=aim

func manage(pos:Vector2) -> void:
	if hall!="roof" or not visible or get_parent().panel.visible: return
	var id:String=s.facilities.roof_device()
	if id=="" or not Rect2(1040,278,380,435).has_point(pos-Vector2(pan,0)): return
	if not s.facilities.near(s,id):
		get_parent().toast("请靠近设施")
		return
	aim=-1
	get_parent().show_page("facilities","manage:"+id)

func use() -> void:
	if proximity<0: return
	aim=-1
	if hall=="roof" and proximity>0:
		Roof.use(self,targets[proximity][3])
		return
	request.emit(targets[proximity][3])

func tick(dt: float,axis: int,blocked: bool,mode:=Locomotion.RUN) -> void:
	time+=dt
	var old:=place
	var pace:float=get_parent().s.body.pace()
	var nominal:=Locomotion.cycle(mode,false,CYCLE,RUN_CYCLE)
	var distance:=Locomotion.speed(mode,false,CYCLE,RUN_SPEED)*dt*pace
	actor.steps.walking=mode==Locomotion.WALK
	var cycle:float=actor.steps.walking_cycle(nominal,pace,s.body.thirsty())
	actor.set_stride(cycle,435.*1.7/CAMERA_SIZE)
	if not blocked:
		if axis:
			aim=-1
			place=clampf(place+axis*distance,95,1510)
		elif aim>=0:
			place=move_toward(place,targets[aim][0],distance)
	var walking:=absf(place-old)>.01
	if walking:
		facing=1 if place>old else -1
		if actor.steps.walking and actor.last_phase=="idle": gait=Locomotion.start(facing)
		var prev:=floori(gait*2)
		gait+=absf(place-old)/cycle
		if floori(gait*2)!=prev: footfall.emit()
	var quiet: bool=get_parent().panel.quiet_motion
	if not quiet: idle_motion+=dt
	pan=lerpf(pan,0. if quiet else (800-place)*.13,1.-exp(-5*dt))
	plate.position=Vector2(800+pan,425)
	proximity=_nearest(place,88)
	if hall=="roof":
		plate.position=Vector2(824+pan*.18,461)
		s.facilities.roof_station=maxi(0,proximity)
	if proximity!=focus:
		focus=proximity
		_show=2.
	_show-=dt
	var mouse:=get_local_mouse_position()
	if mouse.distance_to(_cursor)>1.0:
		_cursor=mouse
		_hover=_nearest(mouse.x-pan,116) if mouse.y>244 and mouse.y<727 else -1
	if blocked: _hover=-1
	var air=get_parent().world.weather
	var dusk:=smoothstep(15.,20.,s.day.hour)
	var sun: float=(1.-.37*air.intensity-.18*(1.-air.visibility))*(1.-.68*dusk)
	var running: bool=hall=="brew" and _running("brewery")
	steam=move_toward(steam,1. if running else 0.,dt*2.)
	on_line=false
	if hall=="mill":
		for key in s.industry.automation:
			if key!="waterworks" and _running(key): on_line=true
		if on_line: belt+=dt
	grading.set_shader_parameter("weather",Vector4(air.intensity,air.wetness,air.visibility,air.wind))
	grading.set_shader_parameter("clock",idle_motion)
	grading.set_shader_parameter("dusk",dusk)
	grading.set_shader_parameter("power",steam)
	var intensity:=0.
	var axis_sum:=0.
	for i in 3:
		var dx: float=LAMPS[hall][i]-place
		var strength:=1.-smoothstep(24.,525. if hall!="mill" else 401.,absf(dx))
		intensity+=strength
		axis_sum+=strength*clampf(dx/219.,-1.,1.)
	var window:=.52*sun
	if hall=="brew": window*=1.-smoothstep(35.,788.,place)
	var side: float=-1. if hall=="brew" else clampf((786.-place)/680.,-1.,1.)
	cast=clampf(-axis_sum-side*window,-1.,1.)
	var ambient:=Color(.57,.65,.77).lerp(Color(.96,.98,1.04),sun)
	var key:=Color(1.,.74,.47)*(.32+.6*minf(intensity,1.15))
	if hall=="roof":
		ambient=ambient.lerp(Color(.32,.41,.52),dusk*.68)
		key=Color(1.,.74,.47)*(.06+.84*intensity)
	# 作物和辊道固定在工作面，不能跟随过路人的灯下明暗变化。
	tint=ambient*.72+Color(1.,.79,.56)*.29
	tint.a=1.
	actor.lighting(ambient,key,-cast)
	for mat in [actor.surface,actor.finish,actor.complexion]:
		mat.set_shader_parameter("window_light",Vector4(.61*window,.85*window,window,side))
	actor.condition(s,false,hall=="roof",air.temperature)
	actor.perform("walk" if walking else "idle",gait,facing,0.,s.lit() and not actor.station,hall=="roof" and air.wetness>.25,time)
	if hall=="roof":
		for mat in [actor.surface,actor.finish,actor.complexion]:
			mat.set_shader_parameter("wet",air.wetness*(.45 if mat==actor.complexion else 1.))
	var torch:=Vector3.ZERO
	if s.lit() and actor.emitter().visible:
		var bulb:=_project(actor.emitter_tip())
		torch=Vector3(bulb.x,bulb.y,facing)
	grading.set_shader_parameter("torch",torch)
	layer.queue_redraw()
	if aim>=0 and not blocked and absf(targets[aim][0]-place)<1.: use()

func _running(id: String) -> bool:
	var work=get_parent().work_action
	if work.active and work.clip.t<.55 and work.bench in [id,"automation"]: return false
	return s.industry.running(s,id)

func _scene() -> void:
	if not visible: return
	var c:=layer
	var work=get_parent().work_action
	var clip=actor.station
	var scale_px:float=435./CAMERA_SIZE*actor.UNIT
	c.draw_set_transform(Vector2(pan,0))
	if hall=="garden":
		for i in s.industry.fields.size():
			var x: float=targets[i+1][0]
			var accent:=1.-smoothstep(30.,490.,minf(absf(x-273.),absf(x-1277.)))
			var tone:=tint+Color(.18,.13,.075,0.)*accent
			var f: Dictionary=s.industry.fields[i]
			if work.active and work.slot==i and work.clip.t<.46: f=work.previous
			Props.crop(c,x,f,i,tone,idle_motion,glint)
			if not f.is_empty() and f.ready.is_empty():
				Props.control(c,Vector2(x,488),"valve",scale_px,not f.water.is_empty(),clip)
			if work.active and work.slot==i and work.clip.action=="sow":
				for j in 8:
					var fz:=clampf((work.clip.t-.39-.016*j)*6.,0.,1.)
					if fz>0. and fz<1.:
						c.draw_circle(Vector2(x+(j-4)*8*fz,502.-sin(fz*PI)*9.+10.*fz),1.68,Color("b08f5c"))
		if s.day.waterworks:
			Props.pilot(c,Vector2(1515,407),_running("waterworks"),idle_motion,glint)
			Props.control(c,Work.SUPPLY,"valve",scale_px,_running("waterworks"),clip)
	elif hall=="roof":
		Roof.back(c,self,get_parent().world.weather)
	elif hall=="brew":
		Props.brew(c,steam,idle_motion,glint)
		for at: Vector2 in Work.VALVES:
			Props.control(c,at,"valve",scale_px,_running("brewery"),clip)
	else:
		for i in 4:
			var key: String=targets[i+1][3].get_slice(":",1)
			var pos: Vector2=[Vector2(199,440),Vector2(604,442),Vector2(866,270),Vector2(1230,354)][i]
			Props.pilot(c,pos,_running(key),idle_motion,glint)
			Props.control(c,Work.LEVERS[key],"lever",scale_px,_running(key),clip)
		if not s.industry.automation.is_empty():
			Props.conveyor(c,belt,tint,glint,on_line)
			Props.control(c,Work.LEVERS.automation,"lever",scale_px,on_line,clip)
	if hall in Work.TRAYS:
		Props.shelf(c,Work.TRAYS[hall]+Vector2(pan,0),1,scale_px)
		c.draw_set_transform(Vector2(pan,0))
	var body:=Rect2(place-147.5,310,295,435)
	c.draw_texture_rect(glint,Rect2(place-136+cast*66.,702,272,52),false,Color("040607",.64))
	for tag in ["Boot1","Boot-1"]:
		var shoe: Node3D=actor.joints[tag]
		var at:=_project(shoe.to_global(Vector3(-13,-20,0)))
		c.draw_texture_rect(glint,Rect2(at.x-72+cast*53.,715,144,25),false,Color("060709",.51))
		var shadow:=1.-smoothstep(1.,19.,FEET-at.y)
		c.draw_texture_rect(glint,Rect2(at.x-43,715,86,19),false,Color("020303",.89*shadow))
	c.draw_texture_rect(view.get_texture(),body,false)
	if s.lit() and actor.emitter().visible:
		var point:=_project(actor.emitter_tip())
		c.draw_texture_rect(glint,Rect2(point-Vector2.ONE*32,Vector2.ONE*64),false,Color("ccdded",.91))
	c.draw_set_transform(Vector2.ZERO,0)
	if hall=="roof": Roof.front(c,self,get_parent().world.weather)
	else: Props.foreground(c,pan,hall)
	var controller=get_parent()
	if not controller.world.markers or controller.panel.visible or work.active: return
	var id:=_hover if _hover>=0 else (focus if _show>0 else -1)
	if id<0: return
	var point:=Vector2(targets[id][0]+pan,targets[id][1]-42)
	if hall=="garden" and id>0 and id<=s.industry.fields.size(): point.y=308.
	elif absf(targets[id][0]-place)<110: point.x+=159 if place<800 else -159
	var label: String=preload("res://ui/keymap.gd").hint(KEY_E,targets[id][2],id==proximity and controller.panel.show_keys)
	var px:=30 if controller.panel.large_type else 21
	var width:=T.FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+36.
	point.x=clampf(point.x,22+width*.5,1578-width*.5)
	var bounds:=Rect2(point.x-width*.5,point.y-px-10,width,px+27)
	T.shade(c,bounds.grow(22),Vector2(.5,.5),.96)
	if controller.panel.deep_ink: T.carbon(c,bounds,.96)
	T.text(c,label,point.x-width*.5+18,point.y,px,T.PAPER)
	if id!=proximity: c.draw_arc(point+Vector2(0,29),7,-2.3,2.8,26,T.PAPER,1.5,true)

func _project(world: Vector3) -> Vector2:
	var pt:=view.get_camera_3d().unproject_position(world)
	return Vector2(place-147.5,310)+Vector2(295,435)*pt/Vector2(view.size)
