extends "res://world/window_table.gd"
## 桌上的物件按米布置，灯在右上角，窗外的车从左至右经过。
const Ward=preload("res://ui/ward_sheet.gd")
const TRAY:=Vector3(.599,1.007,-.039)
var ember:Node3D
var chips:Array[Node3D]=[]
var spill:=RandomNumberGenerator.new()

func _init()->void:
	super()
	_table(Ward.ROOM)
	_paper()
	sheet.position=Vector3(.224,1.009,-.094)
	sheet.basis=Basis(Vector3.UP,.047)*Basis(Vector3.RIGHT,-PI*.5)*Basis(Vector3.UP,PI)
	pages[0].hide()
	pages[1].modulate=Color("f6f2e9")
	table.set_shader_parameter("letter",Vector3(.224,-.094,0))
	spill.seed=5730914
	_humidor()
	_ashtray()

func _draw_side(c:Node2D,front:bool)->void:
	Ward.draw_sheet(c,front,Rect2(0,0,826,544),large,deep)

func _finish(tone:String)->ShaderMaterial:
	var skin:=ShaderMaterial.new()
	skin.shader=preload("res://art/west_lane/cedar.gdshader")
	skin.set_shader_parameter("base",Color(tone))
	skin.set_shader_parameter("metal",tone in ["be9152","716451","b4a582","91774b"])
	skin.set_shader_parameter("ash",tone in ["282523","817c70","464442"])
	return skin

func _ground(at:Vector3,span:Vector2)->void:
	var fade:=GradientTexture2D.new()
	fade.width=128
	fade.height=128
	fade.fill=GradientTexture2D.FILL_RADIAL
	fade.fill_from=Vector2(.5,.5)
	fade.fill_to=Vector2(1.,.5)
	fade.gradient=Gradient.new()
	fade.gradient.colors=PackedColorArray([Color("0a0502ef"),Color("0a0502d8"),Color("0a050200")])
	fade.gradient.offsets=PackedFloat32Array([.0,.61,1.])
	var shape:=Sprite3D.new()
	shape.texture=fade
	shape.pixel_size=1./128
	shape.rotation.x=-PI*.5
	shape.scale=Vector3(span.x,span.y,1.)
	shape.position=at
	add_child(shape)

func _humidor()->void:
	var oak:=_finish("754227")
	var sap:=_finish("c79055")
	var dry:=_finish("ae7948")
	var seam:=_finish("39221a")
	var bronze:=_finish("be9152")
	var paper:=_finish("d0b888")
	var old:=_finish("453328")
	var tray:=Node3D.new()
	tray.position=Vector3(.466,1.008,-.062)
	tray.rotation.y=-.18
	add_child(tray)
	_ground(tray.position-Vector3(.008,.0004,-.006),Vector2(.282,.18))
	P.block(tray,Vector3(0,.003,0),Vector3(.178,.006,.092),seam)
	P.block(tray,Vector3(0,.006,0),Vector3(.17,.002,.083),dry)
	for i in [-1.,1.]:
		for level in 5:
			var y:=.005+level*.004
			var edge:=seam if not level else oak
			P.block(tray,Vector3(.086*i,y,0),Vector3(.006,.004,.09 if level%2 else .08),edge)
			P.block(tray,Vector3(0,y,.043*i),Vector3(.166 if level%2 else .178,.004,.006),edge)
		P.block(tray,Vector3(.086*i,.023,0),Vector3(.0055,.001,.091),dry)
		P.block(tray,Vector3(0,.023,.043*i),Vector3(.166,.001,.0055),sap)
		for slot in 3:
			P.block(tray,Vector3(.082*i,.012,(slot-1)*.026),Vector3(.002,.01,.0018),seam)
		P.span(tray,Vector3(.05*i-.013,.023,-.045),Vector3(.05*i+.013,.023,-.045),.002,.002,bronze)
	# 盒盖向后摊开，露出包边、两只铜铰和同一枚椭圆烫印。
	var lid:=Node3D.new()
	tray.add_child(lid)
	lid.position=Vector3(0,.023,-.045)
	lid.rotation.x=.47
	P.block(lid,Vector3(0,0,-.046),Vector3(.178,.005,.092),oak)
	for layer in 4:
		P.block(lid,Vector3(0,.0027+layer*.00016,-.046),Vector3(.171-layer*.003,.00017,.086-layer*.003),[seam,bronze,old,dry][layer])
	for pass_i in 3:
		var mark:=P.collar(lid,Vector3(0,.0036+pass_i*.00018,-.046),.017-pass_i*.001,.00022,.017-pass_i*.001,[seam,bronze,old][pass_i])
		mark.scale.x=2.27
	var title:=Label3D.new()
	title.font=preload("res://ui/theme.gd").story()
	title.text="ISLA"
	title.font_size=65
	title.pixel_size=.000201
	title.outline_size=0
	title.modulate=Color("bc985d")
	title.position=Vector3(0,.0046,-.046)
	title.rotation.x=-PI*.5
	lid.add_child(title)
	for i in [-1.,1.]:
		P.block(lid,Vector3(.05*i,.0038,-.007),Vector3(.022,.001,.012),bronze)
		for j in [-1.,1.]:
			P.collar(lid,Vector3(.05*i+.006*j,.0044,-.007),.00125,.0006,.00125,seam)
		P.block(lid,Vector3(.005*i,.0039,-.088),Vector3(.028,.0006,.006),bronze)
		P.block(tray,Vector3(.012*i,.02,.047),Vector3(.004,.015,.003),bronze)
	P.span(tray,Vector3(-.014,.023,.048),Vector3(.014,.023,.048),.0014,.0014,bronze)
	# 最后一根留下的衬纸和撕下的烟标，烟叶碎片多积在角上。
	P.block(tray,Vector3(.002,.0077,.0),Vector3(.151,.001,.071),paper).rotation.y=.012
	for i in 7:
		var at:=Vector3(.0785,.009,(i-3)*.0093)
		P.block(tray,at,Vector3(.011+.001*(i%3),.0008,.0095),paper).rotation.z=.3+spill.randf()*.36
	for i in 4:
		P.block(tray,Vector3(0,.00825,-.031+i*.021),Vector3(.146,.0001,.00026),dry)
	for i in 86:
		var at:=Vector3(spill.randf_range(-.07,.068),.0089,spill.randf_range(-.031,.031))
		if i%3: at.x=-.071+spill.randf()*.056
		var flake:=P.block(tray,at,Vector3(.001+spill.randf()*.004,.00062,.0007+spill.randf()*.0017),[seam,oak,dry][i%3])
		flake.rotation=Vector3(spill.randf()*.65,spill.randf()*TAU,.15)
	var band:=Node3D.new()
	tray.add_child(band)
	band.position=Vector3(.04,.009,.011)
	band.rotation.y=.35
	var red:=_finish("902b1f")
	for i in 10:
		var t:float=(i-4.5)/5.
		var at:=Vector3(t*.021,.002+.006*sin(PI*(t+1.)*.5),0.)
		P.block(band,at,Vector3(.005,.0009,.014),bronze).rotation.z=-.38*t
		P.block(band,at+Vector3.UP*.00055,Vector3(.005,.0009,.011),red).rotation.z=-.38*t
	P.collar(band,Vector3(0,.01,0),.0054,.001,.0054,bronze)

func _ashtray()->void:
	var bowl:=Node3D.new()
	bowl.position=TRAY
	add_child(bowl)
	_ground(TRAY+Vector3(-.004,.0007,.005),Vector2(.159,.142))
	var steel:=_finish("716451")
	var rim:=_finish("b4a582")
	var coal:=_finish("282523")
	var brass:=_finish("91774b")
	var pale:=_finish("817c70")
	var soot:=_finish("464442")
	var living:=P.paint("ff692a",true)
	P.collar(bowl,Vector3(0,.009,0),.053,.018,.04,steel)
	P.collar(bowl,Vector3(0,.0184,0),.046,.0009,.046,coal)
	for j in 4:
		var edge:=TorusMesh.new()
		edge.inner_radius=.038+j*.0034
		edge.outer_radius=edge.inner_radius+.003
		edge.rings=64
		P.mount(bowl,Vector3(0,.0189+sin(j*.94)*.002,0),edge,[soot,steel,brass,rim][j])
	for i in 3:
		var jaw:=Node3D.new()
		bowl.add_child(jaw)
		jaw.rotation.y=i*TAU/3.-.54
		for x in [-.008,.008]:
			P.span(jaw,Vector3(x,.021,.035),Vector3(x,.023,.055),.0024,.0029,rim)
	for i in 146:
		var at:=Vector3(spill.randf_range(-.026,.019)*spill.randf_range(.22,1.15),.019,spill.randf_range(-.023,.021)*spill.randf_range(.25,1.2))
		var chip:=P.block(bowl,at,Vector3(.0015+spill.randf()*.006,.0016+spill.randf()*.002,.003),[soot,coal,pale,soot][i%4])
		chip.rotation=Vector3(spill.randf()*.77,i*1.73,spill.randf()*.7)
		if i<8: chips.append(chip)
	ember=P.oval(bowl,Vector3.ZERO,Vector3(.005,.004,.0035),living)

func pose(t:float,quiet:=false)->void:
	var pan:=smoothstep(1.94,6.67,t) if not quiet else (1. if t>=3.9 else 0.)
	var aim:=Vector3(.517,1.019,-.085).lerp(Vector3(.222,1.009,-.092),pan)
	var lean:=smoothstep(.15,7.95,t) if not quiet else pan
	camera.position=aim+Vector3(-.025+.032*lean,.454+.108*lean,.219-.145*lean)
	camera.look_at(aim)
	for i in chips.size():
		var f:=clampf((t-1.17-i*.014)/.27,0.,1.) if not quiet else 1.
		var at:=Vector3(-.001+.008*cos(i*4.),.024,.006*sin(i*4.))
		chips[i].position=at+Vector3(.022*(1.-f),.173*(1.-f*f),.021*(1.-f))
		chips[i].visible=f>0.
		chips[i].rotation.y=i+f*TAU
	ember.position=chips[1].position+Vector3(.001,.001,0.)
	ember.visible=chips[1].visible and t<2.32 and not quiet
	ember.scale=Vector3(.003,.0027,.0022)*(1.-.93*smoothstep(1.4,2.45,t))
	render_target_update_mode=UPDATE_ONCE
