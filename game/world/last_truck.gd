extends SubViewport
## 外海转运站的救护车。车沿世界 X 轴向前，前后两台机位都留在车道南侧。
const P=preload("res://world/shed_props.gd")
const Actor=preload("res://world/keeper_3d.gd")
const COAT=preload("res://art/pickup/truck_shell.gdshader")
const ROAD=preload("res://art/pickup/truck_road.gdshader")
const RADIUS:=.537
const AXLES:=[-2.46,-1.06,2.19]
const DEPART:=62.38
const VIC_SPOT:=Vector3(-4.94,0,-.99)
var camera:=Camera3D.new()
var mirror:=SubViewport.new()
var reflected:=Camera3D.new()
var engine:=Node3D.new()
var cabin:=Node3D.new()
var wharf:=Node3D.new()
var wheels:Array[Node3D]=[]
var doors:Array[Node3D]=[]
var lamp:=Node3D.new()
var vic:=Actor.new()
var milo:=Actor.new("buyer")
var _oxide:=_patina()
var paint:=_coat("93968c")
var flank:=_coat("4c5a5d")
var sea:=_coat("23383f")
var iron:=_coat("3b4647")
var rim:=_coat("a3a391")
var black:=_coat("10191b",3.)
var rubber:=_coat("1d2221",3.)
var red:=_coat("9e382b")
var stripe:=_coat("d6ac58")
var window:=_coat("0b1b21",1.)
var lamp_white:=_coat("fff1c6",2.)
var lamp_red:=_coat("ff3617",2.)
var beacon:=_coat("ffad3f",2.)
var blue:=_coat("6ea9b9",2.)
var amber:=_coat("ffbe69",2.)
var floor_material:=ShaderMaterial.new()
var _red_bloom:Array[Sprite3D]=[]
var _amber_bloom:Array[Sprite3D]=[]
var _beams:Array[Sprite3D]=[]
var _rest:={}
var _flare:GradientTexture2D

# 给底漆与沥青各取不同尺度的蚀痕。同步生成，跳到任一帧都没有异步换纹理。
func _patina()->Texture2D:
	var grit:=FastNoiseLite.new()
	grit.seed=442
	grit.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grit.frequency=.037
	grit.fractal_octaves=6
	grit.fractal_gain=.71
	var rust:=grit.get_seamless_image(512,512)
	rust.generate_mipmaps()
	return ImageTexture.create_from_image(rust)

func _coat(color:String,kind:=0.)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=COAT
	mat.set_shader_parameter("pigment",Color(color))
	mat.set_shader_parameter("tooth",_oxide)
	mat.set_shader_parameter("surface",kind)
	return mat

func _init()->void:
	size=Vector2i(1600,660)
	own_world_3d=true
	render_target_update_mode=UPDATE_DISABLED
	msaa_3d=Viewport.MSAA_4X
	gui_disable_input=true
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("214353")
	add_child(camera)
	camera.environment=env
	camera.near=.057
	camera.far=125.
	mirror.size=size
	mirror.gui_disable_input=true
	mirror.render_target_update_mode=UPDATE_DISABLED
	add_child(mirror)
	mirror.add_child(reflected)
	reflected.environment=env
	reflected.near=camera.near
	reflected.far=camera.far
	reflected.cull_mask=1
	var road:=PlaneMesh.new()
	road.size=Vector2(110,42)
	floor_material.shader=ROAD
	floor_material.set_shader_parameter("tooth",_oxide)
	floor_material.set_shader_parameter("reflection",mirror.get_texture())
	var pavement:=P.mount(self,Vector3.ZERO,road,floor_material)
	pavement.layers=2
	add_child(wharf)
	add_child(engine)
	engine.add_child(cabin)
	_quay()
	_chassis()
	_cab()
	_fittings()
	_patient_bay()
	_rolling_stock()
	_pack(wharf)
	_pack(cabin)
	_cast()

# 只合并固定在同一零件上的面。六个轮轴、车灯和后门各自保留转轴。
func _pack(parent:Node3D)->void:
	var surfaces:=[{},{}]
	for part in parent.get_children():
		if not part is MeshInstance3D: continue
		var coat:Material=part.get_active_material(0)
		var bucket:Dictionary=surfaces[int(part.mesh is ArrayMesh)]
		if not bucket.has(coat):
			var batch:=SurfaceTool.new()
			batch.begin(Mesh.PRIMITIVE_TRIANGLES)
			bucket[coat]=batch
		bucket[coat].append_from(part.mesh,0,part.transform)
		part.free()
	for bucket in surfaces:
		for coat in bucket:
			P.mount(parent,Vector3.ZERO,bucket[coat].commit(),coat)

func _panel(parent:Node,at:Vector3,extent:Vector3,mat:Material,edge:=.024)->MeshInstance3D:
	var axis:=extent.min_axis_index()
	var d:=extent[axis]
	var w:=extent.z if axis==0 else extent.x
	var h:=extent.z if axis==1 else extent.y
	var cut:=minf(edge,.4*minf(w,h))
	var body:=P.shell(parent,P.octagon(w,h,cut),d,minf(.34*d,cut*.46),mat)
	if axis==0: body.rotation.y=PI*.5
	if axis==1: body.rotation.x=-PI*.5
	body.position=at-body.basis.z*d*.5
	return body

func _outline(parent:Node,row:Array,z:float,depth:float,mat:Material,bevel:=.019)->MeshInstance3D:
	var points:=PackedVector2Array()
	for i in range(0,row.size(),2): points.append(Vector2(row[i],row[i+1]))
	var shape:=P.shell(parent,points,depth,bevel,mat)
	shape.position.z=z-depth*.5
	return shape

func _bar(parent:Node,a:Vector3,b:Vector3,mat:Material,r:=.023)->MeshInstance3D:
	return P.span(parent,a,b,r,r,mat)

func _halo(parent:Node,at:Vector3,w:float,h:float,color:Color)->Sprite3D:
	if not _flare:
		_flare=GradientTexture2D.new()
		_flare.width=128
		_flare.height=128
		_flare.fill=GradientTexture2D.FILL_RADIAL
		_flare.fill_from=Vector2(.5,.5)
		_flare.fill_to=Vector2(1.,.5)
		_flare.gradient=Gradient.new()
		_flare.gradient.colors=PackedColorArray([Color.WHITE,Color("ffffff81"),Color("ffffff29"),Color.TRANSPARENT])
		_flare.gradient.offsets=PackedFloat32Array([0.,.121,.36,1.])
	var spot:=Sprite3D.new()
	spot.texture=_flare
	spot.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	spot.pixel_size=.01
	spot.modulate=color
	spot.scale=Vector3(w/1.28,h/1.28,1.)
	spot.position=at
	spot.render_priority=1
	parent.add_child(spot)
	return spot

# 外侧泊位。船、吊臂、悬索和开灯的窗各在不同深度，跟机时保留视差。
func _dockyard()->void:
	var sky:=_coat("587785")
	var deck:=_coat("405565")
	var rungs:=_coat("776748")
	var dirty:=_coat("433c36")
	var dim:=_coat("99582d",2.)
	var far:=_coat("385568",2.)
	var range_light:=_coat("fa6f34",2.)
	var rng:=RandomNumberGenerator.new()
	rng.seed=38454
	for j in range(-10,11):
		var h:=rng.randf_range(4.2,10.3)
		var tower:=Vector3(j*4.73+.94,h*.5,-30.-rng.randf_range(0.,5.61))
		P.block(wharf,tower,Vector3(4.62,h,6.9),sky if j%3==0 else iron)
		P.block(wharf,tower+Vector3(0.,h*.5+.35,.0),Vector3(3.2,.71,3.),deck)
		if j%3==0:
			_bar(wharf,tower+Vector3.UP*h*.5,tower+Vector3.UP*(h*.5+5.77),black,.086)
			_bar(wharf,tower+Vector3.UP*(h*.5+5.44),tower+Vector3.UP*(h*.5+5.78),range_light,.126)
		for i in 3:
			var box:=Vector3(rng.randf_range(.4,1.19),rng.randf_range(.41,2.17),rng.randf_range(.96,2.98))
			var at:=tower+Vector3(i*1.27-1.5,(h+box.y)*.5,2.)
			P.block(wharf,at,box,deck if i%2==0 else iron)
			P.block(wharf,at+Vector3(0.,box.y*.5,0),Vector3(box.x+.11,.083,box.z+.11),black)
		for k in int(h*.67):
			if rng.randf()<.31: continue
			var line:=Vector3(tower.x,1.35*k+.31+rng.randf_range(.025,.317),tower.z+3.474)
			P.block(wharf,line,Vector3(4.642,.297,.039),sea)
			for n in 4:
				if rng.randf()<.51: continue
				P.block(wharf,line+Vector3(n*1.049-1.59,0,.022),Vector3(.614,.206,.033),dim if rng.randf()<.47 else far)
	# 远处停在坝外的两艘拖轮。
	for side in [-1.,1.]:
		var k:float=side
		var hull:=Node3D.new()
		wharf.add_child(hull)
		hull.position=Vector3(k*21.1,.0,-14.71)
		hull.rotation.y=.204*k
		var bow:=_outline(hull,[-12.,-.91,-13.12,1.66,-13.12,2.84,-10.11,2.56,-7.73,2.11,10.91,2.11,10.58,.45,10.,-.91],0.,6.09,sea,.146)
		bow.position.y=-.53
		P.block(hull,Vector3(-1.147,.519,3.067),Vector3(22.716,.172,.111),dirty)
		P.block(hull,Vector3(-1.1,1.371,3.075),Vector3(23.84,.116,.122),iron)
		for n in 17:
			var x:=n*1.067-7.611
			P.block(hull,Vector3(x,1.963,2.991),Vector3(.041,.794,.051),deck)
			if n%3==0:
				_bar(hull,Vector3(x,1.089,3.11),Vector3(x,1.112,3.219),black,.214)
		for y in [1.899,2.321]:
			_bar(hull,Vector3(-7.67,y,2.99),Vector3(9.672,y,2.99),deck,.021)
		_panel(hull,Vector3(-.479,2.011,0),Vector3(8.944,1.34,4.271),deck,.069)
		_panel(hull,Vector3(-.967,3.407,0),Vector3(6.594,1.464,4.103),iron,.066)
		_panel(hull,Vector3(-.967,4.214,0),Vector3(7.111,.192,4.754),deck)
		_panel(hull,Vector3(-.967,5.075,0),Vector3(4.37,1.64,3.483),sky,.084)
		_panel(hull,Vector3(-.967,5.903,0),Vector3(5.11,.135,4.16),deck)
		for row in 2:
			var z:=2.068-.307*row
			for n in (8 if row==0 else 5):
				var x:=.74*n-3.535+1.058*row
				var y:=3.508+1.676*row
				P.block(hull,Vector3(x,y,z),Vector3(.672,.779,.078),black)
				if rng.randf()>.39:
					P.block(hull,Vector3(x,y,z+.049),Vector3(.564,.587,.038),dim if n%2 else far)
					P.block(hull,Vector3(x,y-.142,z+.082),Vector3(.578,.033,.033),black)
		for x in [3.94,4.93]:
			P.collar(hull,Vector3(x,3.453,0),.46,3.654,.61,iron)
			for y in [4.36,4.837,5.312]:
				P.collar(hull,Vector3(x,y,0),.567,.182,.573,dirty if y<5. else black)
		for x in [-5.716,6.44]:
			var foot:=Vector3(x,1.54,.281)
			var tip:=foot+Vector3(0,8.106,0)
			_bar(hull,foot,tip,deck,.083)
			for sign_x in [-1.,1.]:
				_bar(hull,foot+Vector3(sign_x*2.222,0,.0),tip-Vector3(0,1.001,0),iron,.018)
			for y in [3.34,4.7,6.68]:
				var at:=foot+Vector3(0,y,0)
				_bar(hull,at-Vector3(1.294,0,0),at+Vector3(1.294,0,0),deck,.046)
			P.oval(hull,tip,Vector3(.194,.188,.194),range_light)
		_pack(hull)
	# 横过泊位的钢吊架。吊钩与吊索独立于远端塔楼。
	for x in [-32.31,-10.71,9.61,30.46]:
		var rig:=Node3D.new()
		wharf.add_child(rig)
		rig.position=Vector3(x,0,-8.02)
		rig.rotation.y=.39*signf(x)
		for i in [-1.,1.]:
			for j in [-1.,1.]:
				var foot:=Vector3(1.626*i,-.14,1.211*j)
				var head:=Vector3(.939*i,9.92,.942*j)
				_bar(rig,foot,head,sea,.117)
				for k in 5:
					var a:=foot.lerp(head,k*.2)
					var b:=foot.lerp(head,(k+1)*.2)
					if i>0.: _bar(rig,a,a*Vector3(-1.,1.,1.),iron,.064)
					_bar(rig,a,b*Vector3(-1.,1.,1.),iron,.041)
					_bar(rig,a,b*Vector3(1.,1.,-1.),deck,.052)
		_panel(rig,Vector3(.0,7.19,.0),Vector3(3.621,.328,3.537),iron)
		_panel(rig,Vector3(.91,8.13,1.198),Vector3(1.56,1.57,1.35),deck)
		P.block(rig,Vector3(.868,8.311,1.878),Vector3(1.101,.602,.062),dim)
		for off in [0.,1.17]:
			P.block(rig,Vector3(1.28,9.01+off,0),Vector3(11.94,.106,.72),iron)
		for k in 11:
			var a:=Vector3(k-4.55,9.01 if k%2==0 else 10.17,.354)
			var b:=a+Vector3(1.,1.16 if k%2==0 else -1.16,0)
			_bar(rig,a,b,deck,.069)
		for off in [-.118,.118]:
			_bar(rig,Vector3(5.767+off,9.117,0),Vector3(5.767+off,4.711,0),black,.022)
		_panel(rig,Vector3(5.767,4.654,0),Vector3(.564,.628,.433),rungs,.11)
		_pack(rig)

func _quay()->void:
	_dockyard()
	# 两端均通向抬起卷闸的检修站。吊索有自然下垂，灯列沿车道收成一个消失点。
	for side in [-1.,1.]:
		var x:float=side*45.1
		for k in [-1.,1.]:
			var z:float=k
			P.block(wharf,Vector3(x,3.11,9.61*z),Vector3(2.81,6.32,12.67),iron)
			P.block(wharf,Vector3(x,6.333,10.871*z),Vector3(3.47,.282,15.11),sea)
			for t in 14:
				P.block(wharf,Vector3(x-1.421*side,4.628,(4.04+.816*t)*z),Vector3(.082,.651,.693),amber if t%3==1 else black)
				P.block(wharf,Vector3(x-1.451*side,1.661,(4.04+.816*t)*z),Vector3(.159,3.45,.041),flank)
			P.block(wharf,Vector3(x-1.528*side,2.701,3.53*z),Vector3(.109,.948,.331),blue)
			P.block(wharf,Vector3(x,10.314,2.98*z),Vector3(1.336,8.,.659),sea)
			for t in 7:
				var a:=Vector3(x,7.06+t,2.98*z)
				_bar(wharf,a,a+Vector3(0,1.,-5.96*z),iron,.086)
		_panel(wharf,Vector3(x,5.56,0),Vector3(3.47,2.78,7.453),flank)
		for i in 4:
			P.block(wharf,Vector3(x-1.804*side,5.72,i*1.71-2.596),Vector3(.126,.446,.983),amber if i%2 else blue)
		for i in 7:
			_bar(wharf,Vector3(x-1.72*side,4.317+i*.104,-3.18),Vector3(x-1.72*side,4.317+i*.104,3.18),iron,.04)
		for k in range(-3,4):
			var from:=Vector3(x,9.,k*3.175)
			var to:=Vector3(x*.66,6.322,k*1.157)
			for i in 9:
				var u:=float(i)/9.
				var v:=float(i+1)/9.
				_bar(wharf,from.lerp(to,u)-Vector3.UP*sin(PI*u),from.lerp(to,v)-Vector3.UP*sin(PI*v),black,.032)
	for i in range(-6,7):
		var x:=float(i)*6.61
		for z in [-4.05,4.2]:
			P.block(wharf,Vector3(x,3.25,z),Vector3(.31,6.5,.28),sea)
			for sign_z in [-1.,1.]:
				P.block(wharf,Vector3(x,3.24,z+.16*sign_z),Vector3(.43,6.54,.052),iron)
			_panel(wharf,Vector3(x,.43,z),Vector3(.55,.86,.55),iron)
			for j in 3:
				P.block(wharf,Vector3(x,.31+.145*j,z),Vector3(.566,.056,.566),stripe if j%2==0 else black)
			_bar(wharf,Vector3(x,4.11,z),Vector3(x+1.81,6.19,z),sea,.127)
			_bar(wharf,Vector3(x,4.11,z),Vector3(x-1.81,6.19,z),sea,.127)
			P.block(wharf,Vector3(x,4.86,z),Vector3(.49,.12,.54),black)
			var pos:=Vector3(x,2.74,z*.936)
			P.block(wharf,pos,Vector3(.302,.452,.17),black)
			var globe:=pos-Vector3(0,.0,.152*signf(z))
			P.block(wharf,globe,Vector3(.24,.33,.074),amber if i%2==0 else blue)
			_halo(wharf,globe-Vector3(0,0,.092*signf(z)),1.44,1.67,Color("ffb15592" if i%2==0 else "68dcfa69"))
		P.block(wharf,Vector3(x,6.02,0),Vector3(.43,.45,9.6),sea)
		P.block(wharf,Vector3(x,6.94,0),Vector3(.39,.28,9.6),iron)
		for k in 9:
			var z:float=k-4.5
			_bar(wharf,Vector3(x,6.2 if k%2==0 else 6.83,z),Vector3(x,6.83 if k%2==0 else 6.2,z+1.),iron,.068)
		if i%2==0:
			P.block(wharf,Vector3(x,5.55,0),Vector3(.54,.22,2.12),iron)
			P.block(wharf,Vector3(x,5.43,0),Vector3(.44,.032,1.86),lamp_white)
	for z in [-3.43,3.46]:
		_bar(wharf,Vector3(-46.,.91,z),Vector3(46.,.91,z),iron,.051)
		_bar(wharf,Vector3(-46.,.53,z),Vector3(46.,.53,z),sea,.038)
		P.block(wharf,Vector3(.0,.087,z),Vector3(91.,.174,.42),iron)
		for k in range(-16,17):
			var x:=k*2.82
			P.block(wharf,Vector3(x,.49,z),Vector3(.082,.98,.082),black if k%2 else stripe)
			P.block(wharf,Vector3(x,.88,z),Vector3(.109,.096,.109),rim)
			if k%3==0:
				var p:=Vector3(x,.2,z*.93)
				P.block(wharf,p,Vector3(.48,.043,.036),blue)
				_halo(wharf,p,1.43,.38,Color("88d1de5b"))
		for z1 in [z*1.16,z*.93]:
			P.block(wharf,Vector3(0,6.26,z1),Vector3(89.,.41,.26),iron)
	for z in [-2.66,-2.46,2.7]:
		_bar(wharf,Vector3(-46.,5.6,z),Vector3(46.,5.6,z),black,.055)

func _chassis()->void:
	_panel(cabin,Vector3(0,.667,0),Vector3(6.62,.248,1.96),black,.087)
	_panel(cabin,Vector3(-.075,.503,0),Vector3(6.21,.32,1.391),rubber,.12)
	_panel(cabin,Vector3(-1.29,.805,0),Vector3(4.06,.14,2.44),flank,.08)
	_panel(cabin,Vector3(-3.377,.614,0),Vector3(.26,.18,2.61),iron,.084)
	_panel(cabin,Vector3(-3.548,.392,0),Vector3(.39,.11,1.44),iron,.043)
	for z in [-.53,.53]:
		P.block(cabin,Vector3(-3.32,.48,z),Vector3(.26,.22,.068),black)
	for side in [-1.,1.]:
		for x in AXLES:
			var skirt:=_outline(cabin,[-.782,.62,-.75,.93,-.413,1.243,.417,1.243,.75,.93,.782,.62,.708,.59,.61,.872,.36,1.126,-.36,1.126,-.61,.872,-.708,.59],1.133*side,.391,black)
			skirt.position.x=x
			var trim:=_outline(cabin,[-.734,.884,-.412,1.224,.406,1.224,.735,.884,.678,.874,.37,1.158,-.364,1.158,-.674,.874],1.323*side,.036,flank,.006)
			trim.position.x=x
		_panel(cabin,Vector3(.51,.831,side*1.062),Vector3(1.559,.712,.41),flank,.061)
		_panel(cabin,Vector3(.26,.841,side*1.285),Vector3(.996,.538,.045),iron,.044)
		for i in 4:
			P.block(cabin,Vector3(.131,.677+.079*i,1.316*side),Vector3(.56,.032,.035),black)
		_bar(cabin,Vector3(-.31,.44,side*1.31),Vector3(1.47,.44,side*1.31),rim,.04)

func _cab()->void:
	_outline(cabin,[.623,1.17,.623,2.61,2.206,2.61,2.95,1.691,3.327,1.52,3.46,1.13,3.46,.77,3.0,.64,2.91,1.13],0.,2.322,flank,.046)
	_panel(cabin,Vector3(1.491,2.645,0),Vector3(1.86,.103,2.41),iron,.085)
	_panel(cabin,Vector3(3.404,.745,0),Vector3(.358,.29,2.52),iron,.084)
	_panel(cabin,Vector3(3.434,1.328,0),Vector3(.113,.42,2.325),paint,.072)
	_panel(cabin,Vector3(3.519,1.146,0),Vector3(.054,.542,1.28),black,.032)
	for j in 7:
		P.block(cabin,Vector3(3.56,.942+j*.064,0),Vector3(.055,.032,1.244),iron)
	for side in [-1.,1.]:
		var s:float=side
		var shield:=P.block(cabin,Vector3(2.626,2.153,.56*s),Vector3(.076,1.062,1.018),window)
		shield.rotation.z=.678
		_bar(cabin,Vector3(2.994,1.72,1.054*s),Vector3(2.346,2.569,1.054*s),black,.055)
		_panel(cabin,Vector3(3.516,1.30,.881*s),Vector3(.10,.348,.49),black,.06)
		_panel(cabin,Vector3(3.586,1.364,.90*s),Vector3(.044,.109,.412),lamp_white,.018)
		_panel(cabin,Vector3(3.585,1.213,.89*s),Vector3(.044,.044,.406),beacon,.009)
		_beams.append(_halo(cabin,Vector3(3.66,1.36,.90*s),2.16,1.31,Color("fff5bfbd")))
		_beams.append(_halo(cabin,Vector3(3.69,1.36,.90*s),3.26,.182,Color("ffe6aac5")))
		_bar(cabin,Vector3(3.434,.534,1.114*s),Vector3(3.624,.892,1.114*s),black,.072)
		_bar(cabin,Vector3(3.625,.891,1.114*s),Vector3(3.625,1.62,1.114*s),black,.058)
		_outline(cabin,[.81,1.27,.81,2.48,2.103,2.49,2.703,1.784,2.71,1.325],1.18*s,.056,paint,.018)
		_outline(cabin,[.942,1.81,.942,2.385,2.056,2.393,2.56,1.837,2.49,1.775,1.11,1.747],1.224*s,.041,window,.014)
		P.block(cabin,Vector3(1.75,2.081,1.258*s),Vector3(.063,.658,.046),iron)
		_panel(cabin,Vector3(1.186,1.545,1.244*s),Vector3(.336,.097,.046),black,.022)
		P.block(cabin,Vector3(1.762,1.376,1.239*s),Vector3(1.721,.094,.047),red)
		_bar(cabin,Vector3(2.414,1.755,1.17*s),Vector3(2.243,1.944,1.499*s),black,.033)
		_panel(cabin,Vector3(2.259,2.093,1.484*s),Vector3(.134,.368,.197),iron,.034)
		_panel(cabin,Vector3(1.436,2.821,.856*s),Vector3(.676,.194,.413),black,.048)
		_panel(cabin,Vector3(1.436,2.98,.855*s),Vector3(.521,.137,.37),beacon,.043)
		_amber_bloom.append(_halo(cabin,Vector3(1.773,3.032,.85*s),2.72,2.16,Color("ff9529dc")))
	_bar(cabin,Vector3(2.975,1.707,0),Vector3(2.268,2.579,0),iron,.058)
	_bar(cabin,Vector3(3.665,1.613,-1.131),Vector3(3.665,1.613,1.131),black,.051)
	_bar(cabin,Vector3(3.657,1.052,-1.111),Vector3(3.657,1.052,1.111),black,.061)
	cabin.add_child(lamp)
	lamp.position=Vector3(1.993,2.884,0)
	_bar(lamp,Vector3(-.16,0,0),Vector3(.18,0,0),black,.193)
	_bar(lamp,Vector3(.17,0,0),Vector3(.216,0,0),lamp_white,.158)
	_beams.append(_halo(lamp,Vector3(.302,0,0),1.996,1.773,Color("e1eeffaa")))

func _fittings()->void:
	# 弹簧雨刷贴着同一块斜玻璃。发电机前留出两只拖曳耳和电缆绞盘。
	var dark:=_coat("172223",3.)
	var alloy:=_coat("62635b")
	var hazard:=_coat("bc733b")
	_panel(cabin,Vector3(3.612,.751,0),Vector3(.112,.314,.962),black,.047)
	_panel(cabin,Vector3(3.677,.751,0),Vector3(.035,.21,.661),iron,.058)
	_panel(cabin,Vector3(3.695,.751,0),Vector3(.047,.134,.592),dark,.054)
	_bar(cabin,Vector3(3.73,.79,-.26),Vector3(3.73,.79,.26),rim,.017)
	_bar(cabin,Vector3(3.73,.702,-.26),Vector3(3.73,.702,.26),rim,.017)
	_bar(cabin,Vector3(3.734,.761,-.104),Vector3(3.796,.668,-.104),black,.025)
	_bar(cabin,Vector3(3.795,.667,-.104),Vector3(3.693,.572,-.104),hazard,.022)
	# 车头、车侧和车尾是同一个急救标记。
	_panel(cabin,Vector3(3.604,1.324,0),Vector3(.066,.359,.384),iron,.063)
	_panel(cabin,Vector3(3.638,1.324,0),Vector3(.017,.297,.31),sea,.049)
	P.block(cabin,Vector3(3.659,1.324,0),Vector3(.023,.252,.084),rim)
	P.block(cabin,Vector3(3.662,1.324,0),Vector3(.023,.084,.252),rim)
	for side in [-1.,1.]:
		var k:float=side
		_panel(cabin,Vector3(3.579,.722,k*.744),Vector3(.099,.23,.291),dark)
		_bar(cabin,Vector3(3.613,.706,k*.753),Vector3(3.784,.693,k*.753),alloy,.057)
		_bar(cabin,Vector3(3.721,.697,k*.676),Vector3(3.721,.697,k*.838),hazard,.038)
		for z in [.522,.947,1.185]:
			_bar(cabin,Vector3(3.58,.803,z*k),Vector3(3.61,.803,z*k),rim,.018)
		for i in 4:
			var z:=k*(.744+.102*i)
			P.block(cabin,Vector3(3.615,1.302,z),Vector3(.022,.29,.014),iron)
		P.block(cabin,Vector3(3.357,1.593,k*.773),Vector3(.112,.034,.493),black)
		var wipe:=Vector3(2.918,1.911,.576*k)
		_bar(cabin,Vector3(3.011,1.705,.576*k-.328),wipe,black,.016)
		_bar(cabin,wipe-Vector3(0.,0.,.374),wipe+Vector3(0.,0.,.374),dark,.019)
		_bar(cabin,Vector3(2.997,1.71,.576*k-.328),Vector3(3.034,1.747,.576*k-.328),alloy,.027)
		_bar(cabin,Vector3(2.346,2.577,1.055*k),Vector3(2.346,2.577,.045*k),iron,.046)
		_panel(cabin,Vector3(2.131,2.705,.881*k),Vector3(.223,.062,.218),black)
		_panel(cabin,Vector3(2.143,2.757,.881*k),Vector3(.174,.044,.121),beacon)
		# 门把的凹窝、锁筒、铰链及上车踏板。
		_panel(cabin,Vector3(1.182,1.549,k*1.271),Vector3(.301,.031,.038),rim,.011)
		_bar(cabin,Vector3(1.031,1.493,k*1.21),Vector3(1.031,1.493,k*1.265),alloy,.024)
		for y in [1.428,1.704]:
			_panel(cabin,Vector3(2.681,y,k*1.237),Vector3(.109,.087,.067),iron)
			_bar(cabin,Vector3(2.695,y-.049,k*1.27),Vector3(2.695,y+.049,k*1.27),alloy,.017)
		for i in 8:
			_bar(cabin,Vector3(.937+.216*i,1.287,k*1.208),Vector3(.937+.216*i,1.287,k*1.239),iron,.012)
		_panel(cabin,Vector3(.979,.573,k*1.281),Vector3(.791,.063,.239),black,.043)
		for i in 9:
			P.block(cabin,Vector3(.658+.081*i,.605,k*1.339),Vector3(.049,.018,.128),alloy)
		_bar(cabin,Vector3(.717,1.31,1.341*k),Vector3(.717,2.206,1.341*k),iron,.021)
		for y in [1.328,2.19]:
			_bar(cabin,Vector3(.717,y,1.231*k),Vector3(.717,y,1.341*k),iron,.022)
		# 探照灯及头顶警灯的护网和底座。
		_bar(cabin,Vector3(1.736,2.861,1.043*k),Vector3(1.736,3.076,1.043*k),alloy,.016)
		_bar(cabin,Vector3(1.136,3.076,1.043*k),Vector3(1.736,3.076,1.043*k),alloy,.016)
		_bar(cabin,Vector3(1.136,2.861,1.043*k),Vector3(1.136,3.076,1.043*k),alloy,.016)
		for i in 8:
			_bar(cabin,Vector3(-3.499,.638,(.159*i+.058)*k),Vector3(-3.534,.638,(.159*i+.058)*k),alloy,.02)
	_bar(cabin,Vector3(1.991,2.675,0),Vector3(1.991,2.865,0),dark,.088)
	for j in 18:
		P.block(cabin,Vector3(-3.557,.452,j*.074-.629),Vector3(.334,.019,.029),alloy)

func _patient_bay()->void:
	var wall:=_coat("353f41",4.)
	var inside:=_coat("41392f",4.)
	var wrap:=_coat("9f9d87",4.)
	_panel(cabin,Vector3(-1.29,2.71,0),Vector3(4.15,.19,2.54),flank,.094)
	_panel(cabin,Vector3(-1.29,2.846,0),Vector3(3.68,.124,2.21),paint,.066)
	_panel(cabin,Vector3(.56,1.67,0),Vector3(.14,1.67,2.42),inside)
	# 折叠担架、靠垫与轮椅固定轨。
	_panel(cabin,Vector3(-2.422,1.014,.156),Vector3(.387,.292,.54),iron)
	_panel(cabin,Vector3(-2.578,1.171,.156),Vector3(.59,.119,.575),rubber,.055)
	_panel(cabin,Vector3(-2.25,1.56,.156),Vector3(.144,.71,.569),sea,.065)
	for i in 4:
		_panel(cabin,Vector3(-2.32,1.344+.149*i,.156),Vector3(.062,.125,.509),iron,.026)
	for side in [-1.,1.]:
		var k:float=side
		_panel(cabin,Vector3(-1.28,1.747,k*1.131),Vector3(4.014,1.792,.195),paint,.064)
		_panel(cabin,Vector3(-1.29,1.32,k*1.238),Vector3(4.05,.843,.076),sea,.037)
		P.block(cabin,Vector3(-1.28,1.805,k*1.24),Vector3(3.973,.121,.052),red)
		for x in [-3.107,-1.572,.489]:
			P.block(cabin,Vector3(x,2.013,k*1.276),Vector3(.07,1.12,.06),flank)
			for y in [1.625,2.454]:
				_bar(cabin,Vector3(x,y,k*1.291),Vector3(x,y,k*1.33),rim,.017)
		_panel(cabin,Vector3(-2.375,2.2,k*1.235),Vector3(1.1,.469,.084),sea,.048)
		for n in 5:
			P.block(cabin,Vector3(-2.375,2.046+.077*n,k*1.279),Vector3(.984,.039,.041),iron)
		_panel(cabin,Vector3(-.597,2.061,k*1.29),Vector3(.876,.876,.061),sea,.065)
		P.block(cabin,Vector3(-.596,2.061,k*1.326),Vector3(.654,.212,.012),rim)
		P.block(cabin,Vector3(-.596,2.061,k*1.327),Vector3(.212,.654,.012),rim)
		_bar(cabin,Vector3(-3.097,2.892,k*1.11),Vector3(.378,2.892,k*1.11),iron,.044)
		for x in [-3.09,-1.56,.387]:
			_bar(cabin,Vector3(x,2.735,k*1.11),Vector3(x,2.901,k*1.11),black,.03)
		_panel(cabin,Vector3(-2.04,1.044,k*.982),Vector3(2.477,.404,.331),iron,.047)
		_panel(cabin,Vector3(-2.027,1.251,k*.952),Vector3(2.39,.041,.403),rubber,.015)
		for x in [-1.76,-.811,.15]:
			_panel(cabin,Vector3(x,1.694,k*.883),Vector3(.921,1.47,.269),wall)
			for y in [1.341,1.988]:
				_panel(cabin,Vector3(x,y,k*.747),Vector3(.837,.59,.057),inside)
				_panel(cabin,Vector3(x,y+.193,k*.716),Vector3(.342,.041,.042),rim)
		_bar(cabin,Vector3(-3.14,1.242,k*.87),Vector3(-3.14,2.478,k*.87),stripe,.026)
		for y in [1.242,2.478]:
			_bar(cabin,Vector3(-3.14,y,k*.87),Vector3(-3.14,y,k*1.04),iron,.025)
		var bottle:=Vector3(-2.701,1.70,k*.887)
		P.collar(cabin,bottle,.104,.773,.104,sea)
		P.collar(cabin,bottle+Vector3(0,.421,0),.053,.075,.103,wrap)
		P.collar(cabin,bottle+Vector3(0,.491,0),.022,.094,.022,iron)
		P.collar(cabin,bottle+Vector3(0,.548,0),.071,.032,.071,red)
		for y in [-.27,.156,.227]:
			P.collar(cabin,bottle+Vector3(0,y,0),.111,.032,.111,rim)
		_panel(cabin,Vector3(-2.301,2.178,.98*k),Vector3(.312,.46,.104),wrap)
		P.block(cabin,Vector3(-2.301,2.178,.916*k),Vector3(.246,.152,.021),red)
		_bar(cabin,Vector3(-2.321,2.423,.951*k),Vector3(-2.321,2.571,.951*k),black,.018)
		_panel(cabin,Vector3(-2.003,2.591,k*.507),Vector3(2.11,.057,.124),amber,.04)
		# 后立柱和制动灯固定在大梁上，车门开启时仍然亮着。
		_panel(cabin,Vector3(-3.311,1.667,k*1.086),Vector3(.179,1.933,.268),sea,.04)
		_panel(cabin,Vector3(-3.411,1.332,k*1.101),Vector3(.065,.642,.212),black)
		for n in 3:
			_panel(cabin,Vector3(-3.454,1.157+n*.176,k*1.101),Vector3(.037,.149,.151),lamp_red,.016)
		_panel(cabin,Vector3(-3.401,2.563,k*1.126),Vector3(.101,.114,.191),beacon)
		_red_bloom.append(_halo(cabin,Vector3(-3.56,1.335,k*1.101),1.47,1.85,Color("ff3019c9")))
		_red_bloom.append(_halo(cabin,Vector3(-3.544,1.336,k*1.101),2.49,.18,Color("ff512f87")))
		# 两扇门的铰轴在车厢两侧，锁舌随右门最后落位。
		var door:=Node3D.new()
		doors.append(door)
		cabin.add_child(door)
		door.position=Vector3(-3.412,0,k*.96)
		var z:float=-k*.48
		_panel(door,Vector3(.0,1.744,z),Vector3(.111,1.71,.937),flank,.053)
		_panel(door,Vector3(-.062,1.745,z),Vector3(.068,1.607,.868),paint,.046)
		_panel(door,Vector3(-.102,2.214,z),Vector3(.048,.425,.684),black,.068)
		_panel(door,Vector3(-.128,2.214,z),Vector3(.023,.313,.567),window,.046)
		P.block(door,Vector3(-.101,1.65,z),Vector3(.015,.423,.868),sea)
		P.block(door,Vector3(-.115,1.65,z),Vector3(.017,.116,.315),rim)
		P.block(door,Vector3(-.116,1.65,z),Vector3(.018,.322,.113),rim)
		_panel(door,Vector3(-.114,1.086,z),Vector3(.038,.141,.783),red)
		for y in [1.17,2.291]:
			_panel(door,Vector3(-.114,y,-k*.104),Vector3(.049,.136,.181),iron)
			_bar(door,Vector3(-.141,y-.107,-k*.064),Vector3(-.141,y+.107,-k*.064),rim,.031)
		_bar(door,Vector3(-.139,1.351,-k*.863),Vector3(-.139,1.922,-k*.863),iron,.024)
		_panel(door,Vector3(.063,1.56,z),Vector3(.032,.914,.744),wall,.06)
		_panel(door,Vector3(.071,2.236,z),Vector3(.04,.387,.689),iron,.04)
		_panel(door,Vector3(.09,2.236,z),Vector3(.021,.319,.566),window,.035)
		for j in 3:
			_panel(door,Vector3(.084,1.194+.128*j,z),Vector3(.024,.041,.566),iron,.02)
		_bar(door,Vector3(.116,1.812,z-.244),Vector3(.116,1.812,z+.244),rim,.025)
		_bar(door,Vector3(.112,1.234,-k*.781),Vector3(.112,2.047,-k*.781),iron,.026)
		_pack(door)
	_panel(cabin,Vector3(-3.388,2.696,0),Vector3(.091,.077,.872),lamp_red)
	_panel(cabin,Vector3(-3.406,.857,0),Vector3(.093,.045,1.897),stripe)

func _rolling_stock()->void:
	for x in AXLES:
		for side in [-1.,1.]:
			var k:float=side
			var wheel:=Node3D.new()
			engine.add_child(wheel)
			wheel.position=Vector3(x,RADIUS,k*1.074)
			wheels.append(wheel)
			_bar(wheel,Vector3(0,0,-.174),Vector3(0,0,.174),rubber,.519)
			for i in 28:
				var a:=float(i)*TAU/28.
				var at:=Vector3(0.,RADIUS-.018,0).rotated(Vector3.BACK,a)
				var tread:=P.block(wheel,at,Vector3(.091,.036,.366),black)
				tread.rotation.z=a
			var rings:=[.478,.413,.336,.297,.244,.136]
			var tones:=[black,rubber,iron,flank,black,iron]
			for j in rings.size():
				_bar(wheel,Vector3(0,0,k*(.168+.011*j)),Vector3(0,0,k*(.182+.011*j)),tones[j],rings[j])
			for i in 8:
				var bolt:=Vector3(0,.197,.226*k).rotated(Vector3.BACK,i*TAU/8.)
				_bar(wheel,bolt,bolt+Vector3(0,0,k*.027),rim,.022)
			_pack(wheel)

var stain:=ShaderMaterial.new()
func _cast()->void:
	add_child(vic)
	cabin.add_child(milo)
	vic.wear_glasses(false)
	vic.satchel.hide()
	var glove:=P.paint("463a2f")
	for piece in vic.joints["Hand-1"].get_children():
		if piece is MeshInstance3D: piece.material_override=glove
	milo.as_guest("buyer","shed_milo","dockworker")
	milo.weave=Vector3(.39,.59,.76)
	milo.complexion.shader=preload("res://art/pickup/shoreline.gdshader")
	milo.head.add_child(preload("res://world/milo_hair.gd").new())
	for mat in [vic.surface,vic.finish,vic.complexion,milo.surface,milo.finish]:
		mat.set_shader_parameter("close_up",true)
	var pass_tag:=preload("res://world/shed_badge.gd").new()
	milo.spine.add_child(pass_tag)
	pass_tag.position=Vector3(-39.,71.,22.)
	pass_tag.rotation=Vector3(0.,-1.05,.027)
	pass_tag.scale=Vector3.ONE*272.
	pass_tag.palm.hide()
	pass_tag.gauntlet.hide()
	milo.complexion.set_shader_parameter("features",Vector4(.078,.033,.083,.0))
	if milo.satchel: milo.satchel.hide()
	milo.seated=1.
	for actor in [vic,milo]:
		actor.set_process(false)
		actor.speaking=true
		actor.set_stride(140.,255.)
		actor.initialized=false
		for node in actor.joints.values(): _rest[node]=node.transform
	for k in [-1,1]:
		for i in 2:
			P.collar(milo.joints["Arm"+str(k)],Vector3(0,-30-i*9,0),21.3,4.,21.,rim)
	stain.shader=preload("res://art/pickup/dressing.gdshader")
	stain.set_shader_parameter("fibers",P.GRAIN)
	for id in ["Thigh-1"]:
		for child in milo.joints[id].get_children():
			if child is MeshInstance3D: child.material_overlay=stain
	var radio:=Node3D.new()
	vic.spine.add_child(radio)
	radio.position=Vector3(-45,96,22)
	radio.rotation_degrees=Vector3(-6.,-39.,-6.)
	P.pad(radio,Vector3.ZERO,Vector3(19,6,26),2.,.7,black)
	P.span(radio,Vector3(0,4,5.5),Vector3(0.,4.,6.1),2.77,2.66,iron)
	for i in 4:
		P.block(radio,Vector3(0,-2-i*1.9,6),Vector3(11,.9,1.1),iron)
	P.span(radio,Vector3(6,10,2),Vector3(6,22,2),.7,.4,black)
	P.oval(radio,Vector3(0,4.,6.1),Vector3(4.2,4.2,1.),lamp_red)

func _act(actor:Actor,t:float)->void:
	var boy:=actor==milo
	var farewell:=smoothstep(61.,61.79,t)
	var left:=smoothstep(62.59,64.81,t)
	var blink:=exp(-pow((t-(60.84 if boy else 62.17))/.08,2.))
	var key:=Color("ffce9a") if boy else Color("edc498").lerp(Color("bcd5de"),left)
	actor.lighting(Color("819fb0"),key*(1.13-.23*left),.49 if boy else -.75)
	for mat in [actor.surface,actor.finish,actor.complexion]:
		mat.set_shader_parameter("window_light",Vector4(.14,.22,.26,-.81 if boy else .81))
		mat.set_shader_parameter("relief",Vector3(.27 if boy else .42,0.,0.))
	actor._rest_arm.clear()
	for n in actor.joints.values(): n.transform=_rest[n]
	actor.initialized=false
	actor.clock=t
	actor.previous_time=t
	actor.perform("idle",.2,-1,0.,false,true,t)
	actor.complexion.set_shader_parameter("blink",blink)
	actor.complexion.set_shader_parameter("utterance",.05)
	actor.complexion.set_shader_parameter("smile",0.)
	if boy:
		actor.position=Vector3(-2.557,.847,.161)
		actor.rotation.y=-.142-actor.root.rotation.y
		actor.spine.rotation.z+=.107+.012*sin(t*4.1)
		actor.head.rotation.z=-.073+.183*smoothstep(60.81,61.55,t)
		actor.head.rotation.y=-.117+.099*smoothstep(60.51,61.04,t)
		actor.complexion.set_shader_parameter("performance",Vector3(.68,.54,.71))
		actor.complexion.set_shader_parameter("grip",Vector2(.77,.17))
		# 左手仍压着中弹的大腿，右手扶住座垫边。
		var wound:Vector3=actor.joints["Thigh-1"].to_global(Vector3(-10.,-55.,-19.))
		stain.set_shader_parameter("fold",wound)
		stain.set_shader_parameter("time",t)
		actor._rest_hand(actor.spine.to_local(wound)+Vector3(-5.,12.,-3.),1.,-1)
		actor._rest_hand(Vector3(-87.,-2.,52.),1.,1)
	else:
		actor.position=VIC_SPOT
		actor.rotation.y=PI-.46-actor.root.rotation.y
		actor.head.rotation.y=.33*left
		actor.head.rotation.z=-.193+.123*farewell+.065*left+.149*smoothstep(65.22,65.93,t)
		actor.spine.rotation.z+=.077-.056*farewell+.012*sin(2.4*t)
		actor._rest_hand(Vector3(-92.,43.,-66.),.74*(1.-farewell),-1)

func _frame(t:float,leaving:bool)->void:
	var eye:Vector3
	var aim:Vector3
	if leaving:
		var pan:=smoothstep(62.46,64.95,t)
		var pull:=smoothstep(61.02,63.26,t)
		eye=Vector3(-7.91,1.18,2.51).lerp(Vector3(-8.28,1.24,3.09),pan)
		aim=Vector3(-3.758,1.451-.33*pull,-.485).lerp(VIC_SPOT+Vector3(.47,.97,.20),pan)
		camera.fov=21.81+9.72*pull-1.8*pan
	else:
		var pan:=smoothstep(2.4,4.31,t)
		var rise:=smoothstep(1.8,3.79,t)
		eye=Vector3(.0,.81+.58*rise,3.055-1.35*smoothstep(3.28,4.23,t))
		aim=eye+Vector3(-.912,.033,-.417).lerp(Vector3(-.43,.0,-.9),pan)
		camera.fov=24.+8.*rise
	camera.position=eye
	camera.look_at(aim)
	# 镜像机位不拍路面本身，反射中的车与车轮用同一套变换。
	var flip:=Vector3(1.,-1.,1.)
	reflected.position=eye*flip
	reflected.look_at(aim*flip)
	reflected.fov=camera.fov

func pose(t:float,quiet:=false)->void:
	if not is_inside_tree(): return
	var leaving:=t>=60.
	if quiet:
		if leaving:
			t=60.41 if t<61.84 else (62.29 if t<64.26 else 65.91)
		else:
			t=1.54 if t<2.64 else (3.08 if t<4.02 else 4.37)
	var dt:=maxf(0.,t-DEPART)
	var x:=2.38*dt*dt if leaving else -28.+6.75*t
	engine.position.x=x
	for wheel in wheels: wheel.rotation.z=-x/RADIUS
	var speed:=smoothstep(.0,.75,dt) if leaving else 1.
	var bounce:=.008*sin(3.07*x)+.006*sin(1.755*x)
	cabin.position.y=bounce*speed
	cabin.rotation.z=.005*cos(2.17*x)*speed+.014*sin(dt*8.)*exp(-3.*dt)
	for i in 2:
		var open:=1.-smoothstep(60.92+i*.20,61.91+i*.29,t) if leaving else 0.
		doors[i].rotation.y=(-1. if i==0 else 1.)*2.73*open
	vic.visible=leaving
	milo.visible=leaving and t<62.21
	if vic.visible: _act(vic,t)
	if milo.visible: _act(milo,t)
	var pulse:=.54+.75*pow(.5+.5*cos(t*10.97),1.7)
	var brake:=1.-.29*smoothstep(DEPART-.04,DEPART+.22,t)
	lamp.rotation.y=.34*sin(t*2.2-.9)
	lamp.rotation.z=-.15
	beacon.set_shader_parameter("intensity",pulse)
	lamp_red.set_shader_parameter("intensity",brake)
	for light in _red_bloom: light.modulate.a=(.18+.65*smoothstep(61.51,62.28,t))*brake
	for light in _amber_bloom: light.modulate.a=.78*pulse
	for light in _beams: light.modulate.a=.72 if not leaving else .0
	floor_material.set_shader_parameter("seconds",t)
	floor_material.set_shader_parameter("drive",Vector3(x,1.,brake))
	floor_material.set_shader_parameter("watcher",VIC_SPOT if leaving else Vector3(72,0,0))
	floor_material.set_shader_parameter("afterglow",1.18*smoothstep(62.3,63.9,t)*(1.-.53*smoothstep(64.,66.2,t)))
	_frame(t,leaving)
	if mirror.size!=size: mirror.size=size
	mirror.render_target_update_mode=UPDATE_ONCE
	render_target_update_mode=UPDATE_ONCE
