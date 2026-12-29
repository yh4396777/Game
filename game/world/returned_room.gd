extends SubViewport
## 车灯留在街口，桌灯落到同一张退件。纸背与床头可翻阅的实物共用排版。
const Actor=preload("res://world/keeper_3d.gd")
const P=preload("res://world/shed_props.gd")
const Form=preload("res://ui/pickup_form.gd")
const Handset=preload("res://world/shed_handset.gd")
const Harbor=preload("res://art/pickup/breakwater.png")
const Facade=preload("res://art/facade.png")
var camera:=Camera3D.new()
var vic:=Actor.new()
var mobile:=Handset.new()
var wall:=ShaderMaterial.new()
var glass:=ShaderMaterial.new()
var table:=ShaderMaterial.new()
var sheet:=Node3D.new()
var cuff:MeshInstance3D
var pages:Array[Sprite3D]=[]
var prints:Array[SubViewport]=[]
var key:=Node3D.new()
var bulb:=Vector3(.68,1.692,-.396)
var large:=false
var deep:=false
var _rest:={}

func _init()->void:
	size=Vector2i(1600,660)
	own_world_3d=true
	msaa_3d=Viewport.MSAA_4X
	render_target_update_mode=UPDATE_DISABLED
	add_child(camera)
	camera.near=.012
	camera.fov=23.
	camera.environment=Environment.new()
	camera.environment.background_mode=Environment.BG_COLOR
	camera.environment.background_color=Color("14232b")
	add_child(vic)
	vic.set_process(false)
	vic.speaking=true
	vic.satchel.hide()
	vic.set_stride(140.,255.)
	vic.head.get_node("Skull").mesh=preload("res://art/anatomy/shed_vic.res")
	for mat in [vic.surface,vic.finish,vic.complexion]:
		mat.set_shader_parameter("close_up",true)
	for joint in vic.joints.values(): _rest[joint]=joint.transform
	_room()
	_paper()

func _wood(mat:ShaderMaterial,tex:Texture2D,at:Vector3,span:Vector2,flat:=false)->void:
	mat.shader=preload("res://art/pickup/rain_glass.gdshader")
	mat.set_shader_parameter("still",tex)
	var plane:=QuadMesh.new()
	plane.size=span
	var part:=P.mount(self,at,plane,mat)
	if flat: part.rotation.x=-PI*.5

func _room()->void:
	_wood(wall,Facade,Vector3(0,1.41,-1.25),Vector2(7,3.4))
	_wood(glass,Harbor,Vector3(-.723,1.69,-1.22),Vector2(1.71,1.31))
	glass.set_shader_parameter("pane",true)
	var iron:=P.paint("282b28")
	var cherry:=P.paint("503323")
	var sooty:=P.paint("151d21")
	var brass:=P.paint("98724a")
	var bone:=P.paint("ffdda4",true)
	var enamel:=P.paint("34413c")
	for i in 4:
		P.block(self,Vector3(-1.583+i*.572,1.685,-1.198),Vector3(.037,1.384,.033),iron)
	for j in 3:
		P.block(self,Vector3(-.723,1.035+j*.655,-1.167),Vector3(1.781,.037,.065),iron)
	P.block(self,Vector3(-.723,1.01,-1.107),Vector3(1.86,.054,.192),cherry)
	for x:float in [-.19,1.01]:
		for z:float in [-.44,.42]:
			P.block(self,Vector3(x,.49,z),Vector3(.072,.98,.079),iron)
	P.block(self,Vector3(.402,.974,0.),Vector3(1.49,.061,1.07),cherry)
	_wood(table,Form.ROOM,Vector3(.402,1.006,0.),Vector2(1.49,1.07),true)
	table.set_shader_parameter("wood",true)
	for j in 5:
		P.block(self,Vector3(.402,1.0065,-.345+j*.18),Vector3(1.49,.001,.002),sooty)
	# 灯杆下的瓷钮、弹簧、灯沿和杯口。桌上的灯罩与楼上绿色搪瓷灯呼应。
	P.collar(self,Vector3(.886,1.029,-.39),.101,.042,.119,iron)
	P.span(self,Vector3(.886,1.035,-.39),Vector3(.921,1.487,-.39),.018,.011,brass)
	P.span(self,Vector3(.921,1.487,-.39),bulb+Vector3(.0,.162,.0),.016,.016,iron)
	P.span(self,Vector3(.88,1.475,-.39),bulb+Vector3(.019,.117,.0),.008,.008,brass)
	for pos in [Vector3(.921,1.487,-.39),bulb+Vector3(.0,.162,.0)]:
		P.span(self,pos,pos+Vector3(0,0,.052),.029,.031,iron)
		P.span(self,pos+Vector3(0,0,.052),pos+Vector3(0,0,.059),.012,.01,brass)
	P.collar(self,bulb+Vector3.UP*.11,.033,.122,.047,iron)
	P.collar(self,bulb+Vector3.UP*.048,.063,.089,.143,enamel)
	P.collar(self,bulb+Vector3.UP*.003,.147,.009,.151,brass)
	P.collar(self,bulb,.142,.007,.142,bone)
	P.oval(self,bulb,Vector3(.062,.089,.062),bone)
	P.collar(self,Vector3(.323,1.067,-.33),.054,.12,.044,enamel)
	P.collar(self,Vector3(.323,1.129,-.33),.056,.008,.056,brass)
	P.collar(self,Vector3(.323,1.134,-.33),.052,.003,.052,sooty)
	var handle:=TorusMesh.new()
	handle.inner_radius=.024
	handle.outer_radius=.033
	P.mount(self,Vector3(.377,1.067,-.33),handle,iron).rotation.x=PI*.5
	# 门钥匙与旧手机放在同一张桌上，号码已停用。
	add_child(mobile)
	cuff=P.collar(self,Vector3.ZERO,.031,1.,.023,P.paint("322d26"))

	add_child(key)
	var bow:=TorusMesh.new()
	bow.inner_radius=.011
	bow.outer_radius=.018
	P.mount(key,Vector3.ZERO,bow,brass)
	P.span(key,Vector3(.015,0.,0.),Vector3(.083,0,0),.0036,.0048,brass)
	for i in 4:
		P.block(key,Vector3(.057+i*.006,0.,.006),Vector3(.005,.005,.009+.004*(i%2)),brass)
	key.rotation.y=.72
	key.position=Vector3(.019,1.013,-.133)

func _ready()->void:
	mobile.pose(85.,true)
	mobile.position=Vector3(.479,1.007,.076)
	mobile.rotation=Vector3(0,-.52,0)
	mobile.finger.reparent(self)
	for j in 4:
		var a:=Vector3(.07,.057,.02-j*.009)
		P.span(mobile.finger,a,a+Vector3(.03,.001,0.),.004,.004,P.paint("4f4741"))
	mobile.finger.rotation=Vector3(0.,PI-.23,0.)

func _draw_side(c:Node2D,front:bool)->void:
	Form.draw_sheet(c,front,Rect2(0,0,826,544),large,deep)

func _paper()->void:
	add_child(sheet)
	for side in 2:
		var ink:=SubViewport.new()
		ink.size=Vector2i(1652,1088)
		ink.disable_3d=true
		ink.render_target_update_mode=UPDATE_ONCE
		ink.gui_disable_input=true
		add_child(ink)
		var face:=Node2D.new()
		face.scale=Vector2.ONE*2.
		ink.add_child(face)
		face.draw.connect(_draw_side.bind(face,side==0))
		var page:=Sprite3D.new()
		page.texture=ink.get_texture()
		page.pixel_size=.000169
		page.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
		page.rotation.y=PI*side
		page.position.z=.00039 if side==0 else -.00039
		sheet.add_child(page)
		pages.append(page)
		prints.append(ink)

func typography(big:bool,ink:bool)->void:
	large=big
	deep=ink
	for face in prints:
		face.render_target_update_mode=UPDATE_ONCE
		face.get_child(0).queue_redraw()

func pose(t:float,quiet:=false)->void:
	var turn:=smoothstep(72.70,73.51,t) if not quiet else (1. if t>=73.1 else 0.)
	var crease:=sin(PI*turn)
	sheet.position=Vector3(.224,1.009+.152*crease,-.094)
	table.set_shader_parameter("letter",Vector3(sheet.position.x,sheet.position.z,.151*crease))
	sheet.basis=Basis(Vector3.UP,-.026+.059*turn)*Basis(Vector3.RIGHT,-PI*.5+.009*crease)*Basis(Vector3.UP,PI*turn)
	pages[0].visible=turn<.5
	pages[1].visible=turn>=.5
	for page in pages:
		page.modulate=Color("fff8ea").lerp(Color("9b7755"),.81*crease)
	var adj:=0. if quiet else t
	glass.set_shader_parameter("seconds",adj)
	vic._rest_arm.clear()
	for joint in vic.joints.values(): joint.transform=_rest[joint]
	vic.clock=adj
	vic.previous_time=adj
	vic.initialized=false
	vic.perform("idle",.2,-1,0.,false,false,adj)
	var near:=smoothstep(72.24,72.74,t)*(1.-smoothstep(73.48,74.07,t))
	vic.position=Vector3(-.576+.249*near,0.,.157-.112*near)
	vic.rotation.y=PI-.22-vic.root.rotation.y
	vic.head.rotation.y=-.136+.026*sin(adj*2.)
	vic.spine.rotation.z+=.113
	vic.head.rotation.z=.092+.49*smoothstep(66.34,68.34,t)-.585*smoothstep(76.94,78.56,t)
	vic.complexion.set_shader_parameter("blink",exp(-pow((adj-67.14)/.07,2.)))
	vic.lighting(Color("78929f"),Color("d59c63"),.67)
	for mat in [vic.surface,vic.finish,vic.complexion]:
		mat.set_shader_parameter("relief",Vector3(.188,0.,0.))
		mat.set_shader_parameter("window_light",Vector4(.11,.21,.25,-.65))
	var arm:Node3D=vic.joints["Arm-1"]
	vic._rest_hand(arm.get_parent().to_local(Vector3(-.163,1.071,.293)),1.,-1)
	var index:=Vector3(.105+.125*crease,1.011+.147*crease,-.043)
	index+=Vector3(-.217,.064,.019)*(1.-near)
	mobile.finger.visible=near>.001
	mobile.finger.position=index
	mobile.finger.rotation.y=PI-.28*crease
	var wrist:=mobile.finger.to_global(Vector3(.083,.038,.004))
	vic.joints.Hand1.visible=not mobile.finger.visible
	var across:=Vector3(-.124,1.067,-.128).lerp(wrist,near)
	vic._rest_hand(arm.get_parent().to_local(across),1.,1)
	cuff.visible=mobile.finger.visible
	var sleeve:Vector3=vic.joints.Hand1.global_position
	cuff.position=(wrist+sleeve)*.5
	cuff.basis=Basis(Quaternion(Vector3.UP,wrist.direction_to(sleeve)))
	cuff.scale.y=wrist.distance_to(sleeve)+.019
	var eye:=Vector3.ZERO
	var aim:=Vector3.ZERO
	if t<68.3 or t>=77.9:
		var away:=smoothstep(77.89,79.8,t) if not quiet else 1.
		var head:Vector3=vic.head.to_global(Vector3(-5.,22.,0.))
		if t<68.3:
			var move:=.5 if quiet else smoothstep(66.,68.59,t)
			eye=head+Vector3(.391+.21*move,.047,1.45-.25*move)
			aim=head+Vector3(.134,-.032-.054*move,0.)
		else:
			eye=Vector3(.06,1.513,2.018+away*.47)
			aim=Vector3(.068,1.379,-.07)
	else:
		var lean:=0. if quiet else .029*smoothstep(68.34,72.16,t)-.02*smoothstep(73.11,76.,t)
		aim=Vector3(.224,1.009,-.094)
		eye=aim+Vector3(.0,.561-lean+.157*crease,.061)
	camera.position=eye
	camera.look_at(aim)
	render_target_update_mode=UPDATE_ONCE
