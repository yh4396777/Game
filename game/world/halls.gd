extends Node2D
## The back rooms share the day's physical plots, batch numbers and staff.
## Walking here does not advance a second copy of the shop or the clock.
signal request(action: String)
signal footfall
const T = preload("res://ui/theme.gd")
const Keeper = preload("res://world/keeper_3d.gd")
const PLATES := {"garden":preload("res://art/garden.png"),"brew":preload("res://art/brew.png"),"mill":preload("res://art/mill.png")}
const FEET := 724.0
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
	cam.size=2.04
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
	s=session
	glint=glow
	var coming_from:=hall
	hall=id
	plate.texture=PLATES[id]
	plate.scale=Vector2(1824,1026)/plate.texture.get_size()
	grading.set_shader_parameter("garden",id=="garden")
	place=1230 if (id=="garden" and coming_from=="brew") or (id=="brew" and coming_from=="mill") else 285
	proximity=-1
	aim=-1
	_hover=-1
	facing=-1 if place>800 else 1
	pan=(800-place)*.13
	refresh()
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	show()
	tick(0,0,false)

func leave() -> void:
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	hide()
	hall=""
	aim=-1

func refresh() -> void:
	targets.clear()
	match hall:
		"garden":
			targets.append([133,636,"回店","hall/exit"])
			var plots: Array=s.industry.fields
			for i in plots.size():
				var f: Dictionary=plots[i]
				var name_text: String="播种" if f.is_empty() else s.inv.info(f.kind).name
				if not f.is_empty() and not f.ready.is_empty(): name_text="收获"
				elif not f.is_empty() and f.water.is_empty(): name_text+="　缺水"
				targets.append([300+1010*(i+.5)/plots.size(),492,name_text,"industry/plot:"+str(i)])
			targets.append([1370,544,"供水台","industry/line:waterworks"])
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

func use() -> void:
	if proximity<0: return
	aim=-1
	request.emit(targets[proximity][3])

func tick(dt: float,axis: int,blocked: bool) -> void:
	time+=dt
	var old:=place
	if not blocked:
		if axis:
			aim=-1
			place=clampf(place+axis*dt*318,95,1510)
		elif aim>=0:
			place=move_toward(place,targets[aim][0],dt*318)
	var walking:=absf(place-old)>.01 and not (aim>=0 and absf(place-targets[aim][0])<1.)
	if walking:
		facing=1 if place>old else -1
		var prev:=floori(gait*2)
		gait+=absf(place-old)/297.
		if floori(gait*2)!=prev: footfall.emit()
	pan=lerpf(pan,(800-place)*.13,1.-exp(-5*dt))
	plate.position=Vector2(800+pan,425)
	proximity=_nearest(place,88)
	if proximity!=focus:
		focus=proximity
		_show=2.
	_show-=dt
	var mouse:=get_local_mouse_position()
	if mouse.distance_to(_cursor)>1.0:
		_cursor=mouse
		_hover=_nearest(mouse.x-pan,116) if mouse.y>244 and mouse.y<727 else -1
	if blocked: _hover=-1
	var lamp: float = 350 if place<800 else 1220
	var intensity:=.48+.48*(1.-smoothstep(0,420,absf(place-lamp)))
	var dusk:=smoothstep(13,20,s.day.hour)
	var active: bool = s.industry.running(s,"brewery") if hall=="brew" else not s.industry.automation.is_empty()
	grading.set_shader_parameter("clock",time)
	grading.set_shader_parameter("dusk",dusk)
	grading.set_shader_parameter("power",1. if active or hall=="garden" else .57)
	actor.lighting(Color(.94,.98,1.06).lerp(Color(.58,.68,.78),dusk),Color(1.,.74,.43)*intensity,clampf((lamp-place)/177.,-1,1))
	actor.perform("walk" if walking else "idle",gait,facing,0.,s.lit(),false)
	layer.queue_redraw()
	if aim>=0 and not blocked and absf(targets[aim][0]-place)<1.: use()

func _scene() -> void:
	if not visible: return
	var c:=layer
	c.draw_set_transform(Vector2(pan,0))
	if hall=="garden":
		for i in s.industry.fields.size(): _crop(c,targets[i+1][0],s.industry.fields[i],i)
	elif hall=="brew":
		if s.industry.running(s,"brewery"):
			for n in 26:
				var f:=fposmod(n*.178+time*.21,1.)
				var w:=25+95*f
				var p:=Vector2(1283+sin(n*.22+time)*f*57,165-f*169)
				c.draw_texture_rect(glint,Rect2(p-Vector2.ONE*w*.5,Vector2.ONE*w),false,Color("c6d1d2",.12*(1.-f)))
		for i in [1,2,3]:
			_pilot(c,targets[i][0],targets[i][1],s.industry.running(s,"brewery"))
	else:
		for i in [1,2,3,4]:
			var key: String=targets[i][3].get_slice(":",1)
			_pilot(c,targets[i][0],targets[i][1],s.industry.running(s,key))
		if not s.industry.automation.is_empty():
			var active:=false
			for key in s.industry.automation:
				if s.industry.running(s,key): active=true
			c.draw_rect(Rect2(307,514,995,21),Color("161c1b"))
			for i in 45:
				var x:=307.+fposmod(22.*i+(time*46. if active else 0.),990)
				c.draw_line(Vector2(x,516),Vector2(x+1,530),Color("4d5956"),3)
			for i in 4:
				var x:=307.+fposmod(238.*i+(time*46. if active else 0.),933)
				c.draw_rect(Rect2(x,478,54,37),Color("513e2b"))
				c.draw_rect(Rect2(x+3,481,48,33),Color("69543a"))
				c.draw_line(Vector2(x+29,477),Vector2(x+29,513),Color("272b27"),4)
	c.draw_texture_rect(glint,Rect2(place-130,704,247,41),false,Color("040607",.89))
	c.draw_texture_rect(glint,Rect2(place-52,715,104,19),false,Color("020303",.98))
	var body:=Rect2(place-147.5,310,295,435)
	c.draw_texture_rect(view.get_texture(),body,false)
	if s.lit():
		var lamp: Node3D=actor.emitter()
		var screen:=view.get_camera_3d().unproject_position(lamp.to_global(Vector3(2,-36,-6*facing)))
		var point:=body.position+body.size*screen/Vector2(view.size)
		c.draw_texture_rect(glint,Rect2(point-Vector2.ONE*32,Vector2.ONE*64),false,Color("ccdded",.91))
		c.draw_texture_rect(glint,Rect2(point+Vector2(facing*287,13)-Vector2(215,109),Vector2(430,218)),false,Color("dee8ed",.21))
	c.draw_set_transform(Vector2.ZERO,0)
	# Foreground gantry runs ahead of the work plane.
	for x in [18.+pan*1.7,1547.+pan*1.7]:
		c.draw_rect(Rect2(x,-38,32,952),Color("040909ed"))
		c.draw_rect(Rect2(x-7,715,46,210),Color("080d0df8"))
	var controller=get_parent()
	if not controller.world.markers or controller.panel.visible: return
	var id:=_hover if _hover>=0 else (focus if _show>0 else -1)
	if id<0: return
	var point:=Vector2(targets[id][0]+pan,targets[id][1]-42)
	if absf(targets[id][0]-place)<110:
		point.x+=133 if place<800 else -133
	var label: String=("E   " if id==proximity and controller.panel.show_keys else "")+targets[id][2]
	var px:=30 if controller.panel.large_type else 21
	var width:=T.FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+36.
	point.x=clampf(point.x,22+width*.5,1578-width*.5)
	var bounds:=Rect2(point.x-width*.5,point.y-px-10,width,px+27)
	T.shade(c,bounds.grow(22),Vector2(.5,.5),.96)
	if controller.panel.deep_ink: T.carbon(c,bounds,.96)
	T.text(c,label,point.x-width*.5+18,point.y,px,T.PAPER)
	if id!=proximity: c.draw_arc(point+Vector2(0,29),7,-2.3,2.8,26,T.PAPER,1.5,true)

func _pilot(c: Node2D,x: float,y: float,on: bool) -> void:
	c.draw_circle(Vector2(x,y),6,Color("171915"))
	if not on: return
	var glow:=.8+.13*cos(time*4.)
	c.draw_circle(Vector2(x,y),3.4,Color("ffc577",glow))
	c.draw_texture_rect(glint,Rect2(x-28,y-28,56,56),false,Color("ffa353",.61*glow))

func _crop(c: Node2D,x: float,f: Dictionary,i: int) -> void:
	if f.is_empty(): return
	var full: bool=not f.ready.is_empty()
	var height: float=125. if full else 26.+22.*f.scores.size()
	if not f.water.is_empty():
		c.draw_texture_rect(glint,Rect2(x-61,488,122,26),false,Color("131918",.82))
		for j in 9:
			var y:=fposmod(time*183+91*j,310)
			c.draw_line(Vector2(x-50+j*10,181+y),Vector2(x-50+j*10,188+y),Color("bddeec79"),1,true)
	for stem in 9:
		var root:=Vector2(x+(stem-4)*12,504+sin(stem*21.43)*4.)
		var tip:=root+Vector2(14*sin(i+stem)+3*cos(time+stem),-height*(.79+.21*cos(i*4+stem)))
		c.draw_line(root,tip,Color("5f633d"),2.4,true)
		for n in 6:
			var p:=root.lerp(tip,(n+1)*.147)
			var sign_x:=1. if n%2 else -1.
			var mid:=Vector2(sign_x*8,-10)
			c.draw_colored_polygon(PackedVector2Array([p,p+mid+Vector2(4,1),p+mid*2.3,p+mid-Vector2(4,1)]),Color("777845" if n%2 else "474f33"))
		if full:
			var col:=Color("b9a062" if f.kind=="grain" else ("554053" if f.kind=="grape" else "677641"))
			for j in 6: c.draw_circle(tip+Vector2(3*cos(j*3.),2*j-14),4,col)
