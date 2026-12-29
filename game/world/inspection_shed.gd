extends SubViewport
## 停战前夜，外海转运站。轴线始终落在台沿同一侧，演员、桌面和武器均用米作单位。
const Actor=preload("res://world/keeper_3d.gd")
const P=preload("res://world/shed_props.gd")
const Phone=preload("res://world/shed_handset.gd")
var camera:=Camera3D.new()
var vic:=Actor.new()
var milo:=Actor.new("buyer")
var rail:=Node3D.new()
var cell:=StandardMaterial3D.new()
var charge:=StandardMaterial3D.new()
var pilot:=StandardMaterial3D.new()
var radio:=Node3D.new()
var handset:=Phone.new()
var port:=ShaderMaterial.new()
var bench:=ShaderMaterial.new()
var shade:=Environment.new()
var _snap:={}
var lapel:=Node3D.new()
var locks:=preload("res://world/milo_hair.gd").new()
var cuff:MeshInstance3D
var _blackout:=0.

func _init()->void:
	size=Vector2i(1600,660)
	own_world_3d=true
	render_target_update_mode=UPDATE_DISABLED
	msaa_3d=Viewport.MSAA_4X
	add_child(camera)
	camera.near=.012
	camera.fov=24.
	shade.background_mode=Environment.BG_COLOR
	shade.background_color=Color("16272f")
	camera.environment=shade
	add_child(vic)
	add_child(milo)
	vic.wear_glasses(false)
	vic.satchel.hide()
	vic.joints.Hand1.hide()
	var glove:=P.paint("463a2f")
	for piece in vic.joints["Hand-1"].get_children():
		if piece is MeshInstance3D: piece.material_override=glove
	milo.as_guest("buyer","shed_milo","dockworker")
	milo.head.add_child(locks)
	milo.weave=Vector3(.39,.59,.76)
	milo.complexion.shader=preload("res://art/pickup/shoreline.gdshader")
	milo.head.get_node("Skull").mesh=preload("res://art/anatomy/shed_milo.res")
	vic.head.get_node("Skull").mesh=preload("res://art/anatomy/shed_vic.res")
	for mat in [vic.surface,vic.finish,vic.complexion,milo.surface,milo.finish]:
		mat.set_shader_parameter("close_up",true)
	milo.complexion.set_shader_parameter("features",Vector4(.078,.033,.083,.0))
	if milo.satchel: milo.satchel.hide()
	for actor in [vic,milo]:
		actor.set_process(false)
		actor.speaking=true
		actor.set_stride(140.,255.)
		actor.initialized=false
		for node in actor.joints.values(): _snap[node]=node.transform
	_uniforms()
	_fixtures()
	_table()
	add_child(handset)
	add_child(rail)
	cell=P.paint("59f5e9",true)
	charge=P.paint("ffc179",true)
	P.cannon(rail,cell,charge)
	cuff=P.collar(self,Vector3.ZERO,.033,1.,.026,P.paint("322d26"))

func _uniforms()->void:
	var white:=P.paint("bcb9a2")
	for k in [-1,1]:
		for i in 2:
			P.collar(milo.joints["Arm"+str(k)],Vector3(0,-30-i*9,0),21.3,4.,21.,white)
	# 电台的红点在通话前先亮。识别牌随胸脯呼吸。
	vic.spine.add_child(radio)
	radio.position=Vector3(-45,96,22)
	radio.rotation_degrees=Vector3(-6.,-39.,-6.)
	var black:=P.paint("14191a")
	var steel:=P.paint("665b49")
	milo.spine.add_child(lapel)
	lapel.position=Vector3(-13,129,-16)
	var seam:=P.paint("384040")
	var profile:=PackedVector2Array([Vector2(6,-1),Vector2(-5,2),Vector2(-19,-9),Vector2(-14,-19),Vector2(4,-12)])
	var texture_points:=PackedVector2Array()
	for p in profile:
		texture_points.append((Vector2(920,497)+p*Vector2(-1.32,-2.2))/Vector2(1536.,1024.))
	var flap:=P.shell(lapel,profile,1.4,.38,P.paint("1f292d"),P.ink(P.ORBIT),texture_points)
	flap.scale.z=-1.
	flap.rotation.z=.04
	P.span(flap,Vector3(-5.,1.,-.1),Vector3(-18.,-9.,-.1),.33,.31,seam)
	P.span(flap,Vector3(-18.,-9.,-.1),Vector3(-14.,-18.,-.1),.34,.24,seam)
	P.span(flap,Vector3(-13.,-13.,1.31),Vector3(-13.,-13.,2.),1.16,.97,steel)
	P.pad(radio,Vector3.ZERO,Vector3(19,6,26),2.,.7,black).rotation.x=0.
	P.span(radio,Vector3(0,4,5.5),Vector3(0.,4.,6.1),2.77,2.66,steel)
	for i in 4:
		P.block(radio,Vector3(0,-2-i*1.9,6),Vector3(11,.9,1.1),steel)
	P.span(radio,Vector3(6,10,2),Vector3(6,22,2),.7,.4,black)
	pilot=P.paint("100401",true)
	P.oval(radio,Vector3(0,4.,6.1),Vector3(4.2,4.2,1.),pilot)

func _table()->void:
	port.shader=preload("res://art/pickup/breakwater.gdshader")
	port.set_shader_parameter("coast",preload("res://art/pickup/breakwater.png"))
	P.block(self,Vector3.ZERO,Vector3.ONE*64.,port)
	var steel:=P.paint("39474a")
	var dark:=P.paint("11191d")
	var trim:=P.paint("8c7759")
	for x in [-3.84,3.86]:
		P.block(self,Vector3(x,1.4,-1.78),Vector3(.092,4.,.102),dark)
		for y in [.54,.89,1.7]:
			P.block(self,Vector3(x,y,-1.78),Vector3(.115,.067,.14),steel)
	P.pad(self,Vector3(0,.94,0),Vector3(1.17,.079,.624),.038,.006,dark)
	P.pad(self,Vector3(0,1.003,0),Vector3(1.18,.029,.64),.029,.004,steel)
	bench.shader=preload("res://art/pickup/bench.gdshader")
	bench.set_shader_parameter("quay",P.ORBIT)
	bench.set_shader_parameter("tooth",P.GRAIN)
	P.pad(self,Vector3(0,1.030,0),Vector3(1.18,.0085,.64),.027,.0014,bench)
	for i in 9:
		var x:=i*.13-.52
		P.span(self,Vector3(x,1.018,.318),Vector3(x,1.018,.329),.008,.006,trim)
	for i in [1,-1]:
		P.block(self,Vector3(.5*i,.48,0),Vector3(.072,.98,.58),dark)
		for z in [-.27,.27]:
			P.pad(self,Vector3(.506*i,1.038,z),Vector3(.081,.002,.059),.009,.0005,trim)
			for j in [-1,1]:
				P.collar(self,Vector3(.506*i+.029*j,1.041,z),.005,.004,.006,dark)
		P.block(self,Vector3(.152*i,1.039,.0),Vector3(.002,.0003,.63),dark)
	for k in 49:
		P.block(self,Vector3(-.48+k*.02,1.039,.292),Vector3(.0007,.0006,.015 if k%5==0 else .008),trim)

func _hold(t:float,begin:float,up:float,stop:float,end:float)->float:
	return smoothstep(begin,up,t)*(1.-smoothstep(stop,end,t))

func _pulse(t:float,at:float,width:float)->float:
	return exp(-pow((t-at)/width,2))

var badge:=preload("res://world/shed_badge.gd").new()
var stain:=ShaderMaterial.new()
var _outside:=Node3D.new()

func _fixtures()->void:
	add_child(badge)
	stain.shader=preload("res://art/pickup/dressing.gdshader")
	stain.set_shader_parameter("fibers",P.GRAIN)
	for id in ["Thigh-1"]:
		for child in milo.joints[id].get_children():
			if child is MeshInstance3D: child.material_overlay=stain
	add_child(_outside)
	var steel:=P.paint("222c30")
	var rust:=P.paint("654c30")
	var shadow:=P.paint("091519")
	var light:=P.paint("fdc488",true)
	for sign_x in [-1,1]:
		var x:float=sign_x*1.86
		P.block(_outside,Vector3(x,1.45,-1.52),Vector3(.12,3.35,.12),steel)
		P.block(_outside,Vector3(x+.046,1.45,-1.45),Vector3(.018,3.35,.016),shadow)
		for j in 7:
			var y:=.18+j*.394
			P.span(_outside,Vector3(x-.035,y,-1.465),Vector3(x-.035,y,-1.452),.008,.008,rust)
		var post:=x*1.62
		P.block(_outside,Vector3(post,1.64,-2.51),Vector3(.24,4.02,.28),shadow)
		for i in 3:
			var tip:=Vector3(post-.13*sign_x,2.34-.123*i,-2.51)
			P.span(_outside,tip,Vector3(0.,2.46-.148*i,-3.73),.011,.012,shadow)
		var gantry:=Vector3(post-.16*sign_x,.49,-2.51)
		for i in 4:
			var point:=gantry+Vector3(-i*.08*sign_x,0.,.0)
			P.span(_outside,point,point+Vector3(.0,2.39,.0),.028,.031,rust if i==1 else steel)
			P.span(_outside,point+Vector3(0,1.,0.),point+Vector3(0,1.047,0.),.042,.044,shadow)
		for i in 3:
			P.block(_outside,Vector3(post*.73,.31+i*.207,-2.79),Vector3(1.4,.051,.046),steel)
		P.span(_outside,Vector3(post,2.01,-2.54),Vector3(post*.68,.8,-2.78),.046,.046,steel)
		for i in 3:
			var y:=.64+.136*i
			P.block(_outside,Vector3(x,y,-1.52),Vector3(.124,.059,.125),rust)
		P.span(_outside,Vector3(x,1.75,-1.52),Vector3(x*.55,2.54,-1.52),.042,.042,steel)
		for j in 3:
			var k:float=sign_x*.062*(j+2)
			P.span(_outside,Vector3(x+k,2.62,-1.63),Vector3(x+k,.1,-1.63),.008,.008,shadow)
		for z in [-1.5,-1.83]:
			P.block(_outside,Vector3(x,2.62,z),Vector3(4.1,.129,.12),shadow)
		P.span(_outside,Vector3(x,2.24,-1.61),Vector3(x*.7,2.18,-1.61),.012,.012,steel)
		P.collar(_outside,Vector3(x*.7,2.137,-1.61),.051,.064,.151,steel)
		P.oval(_outside,Vector3(x*.7,2.1,-1.61),Vector3(.19,.042,.19),light)
	for i in 2:
		var y:=.51+.449*i
		P.span(_outside,Vector3(-4,y,-1.79),Vector3(4,y,-1.79),.022,.022,steel)
		for j in 5:
			P.span(_outside,Vector3(j*1.27-2.6,0,-1.79),Vector3(j*1.27-2.6,.97,-1.79),.031,.031,shadow)
	# 长栈道的横缝和压条给贴地机位留出透视。
	for i in 11:
		P.block(_outside,Vector3(0,-.081,-1.9+i*.345),Vector3(7.,.041,.343),P.paint("17222a" if i%3 else "1a252a"))

func _act(actor:Actor,who:bool,t:float)->void:
	var to_car:=t>=58.1
	var pain:=_pulse(t,4.57,.27)+.66*_pulse(t,5.7,.22)+.83*_pulse(t,14.17,.23)+.52*_pulse(t,39.24,.47)+.55*_pulse(t,54.5,.72)
	var recoil:=_pulse(t,4.38,.17)
	var stifle:=_pulse(t,45.05,.17)+.54*_pulse(t,45.41,.12)
	var worried:=_hold(t,22.53,22.97,24.36,25.37)
	var collar:=_hold(t,29.58,30.48,31.18,32.3)
	var withdraw:=smoothstep(8.69,10.98,t)
	var lean:=_hold(t,9.86,11.68,21.54,25.81)+_hold(t,43.97,45.88,48.61,51.88)
	var listen:=_hold(t,10.,11.81,18.26,19.43)+_hold(t,21.04,22.47,23.,24.)+_hold(t,28.66,29.88,44.,45.4)
	var look:=(.44 if who else .49)*listen
	var jerk:=_pulse(t,52.95,.22)
	var flare:=_pulse(t,54.02+(.29 if who else -.25),.46)
	var dim:=1.-.54*_blackout
	var live:=dim+flare+smoothstep(55.04,55.63,t)*.37
	if who:
		actor.position=Vector3(.815-.128*lean+.042*recoil-.09*smoothstep(57.39,58.,t),0,0)
		if to_car: actor.position=Vector3(.022-.116*smoothstep(58.1,58.84,t),0,.53)
	else:
		actor.position=Vector3(-.79-.061*recoil,-.121-.049*pain-.037*_hold(t,4.66,5.08,5.56,6.8),-.04)
		if to_car: actor.position=Vector3(-.68,-.106,.534)
	var key:=Color("edc696") if who else Color("e6c697")
	actor.lighting(Color("8099a6")*(1.17*live+.08*listen),key*(1.08*live+.14*lean),-.71 if who else .65)
	for mat in [actor.surface,actor.finish,actor.complexion]:
		mat.set_shader_parameter("relief",Vector3((.43 if who else .21)*live,0.,0.))
		mat.set_shader_parameter("window_light",Vector4(.12,.19,.24,.81 if who else -.81)*(live+.37*listen))
	actor._rest_arm.clear()
	for n in actor.joints.values(): n.transform=_snap[n]
	actor.initialized=false
	actor.clock=t
	actor.previous_time=t
	actor.perform("idle",.2,-1,0.,false,true,t)
	var angle:=.17+.07*lean-.43*_hold(t,52.93,53.92,54.35,55.59) if who else PI-.29+.17*listen
	actor.rotation.y=angle-actor.root.rotation.y
	var blink:=0.
	var tilt:=.019*sin(t*2.4)
	if who:
		tilt+=.09+.74*look+.053*stifle-.13*recoil
		tilt-=.18*_hold(t,19.04,19.26,20.31,21.)+.152*_hold(t,46.6,47.21,48.52,48.98)
		tilt+=.29*_hold(t,44.16,45.03,46.52,46.98)+.24*smoothstep(55.85,56.59,t)
		actor.head.rotation.y=.026+.32*look-.26*_hold(t,52.67,53.78,54.41,55.33)
		for at in [4.36,11.12,16.47,20.72,29.32,39.84,45.05,47.53,52.97,55.46,58.88]:
			blink+=_pulse(t,at,.079)
	else:
		tilt+=-.274+look+.38*pain-.182*worried
		tilt+=.39*_hold(t,4.31,4.87,5.52,6.79)+.099*_hold(t,37.95,38.85,40.45,41.24)
		tilt-=.176*_hold(t,30.49,31.38,31.99,33.21)+.14*_hold(t,41.9,42.5,43.6,44.87)
		tilt+=.23*_hold(t,48.77,49.76,51.34,52.8)+.42*_hold(t,54.53,55.27,59.33,59.88)
		actor.head.rotation.y=-.077-.53*look+.15*_hold(t,45.11,47.22,49.02,50.81)
		blink+=.87*pain
		for at in [6.31,8.93,13.91,17.34,22.42,25.38,30.29,36.76,43.27,47.31,52.96,58.62]:
			blink+=_pulse(t,at,.071)
	actor.head.rotation.z=tilt+.084*jerk
	actor.head.rotation.x+=.042*sin(t*1.27)+.042*collar
	actor.spine.rotation.z+=.054+(.167*lean+.041*stifle+.098*float(to_car) if who else .129+.029*sin(t*1.1)+.155*pain-.038*collar-.118*float(to_car))
	var speech:=0.
	if not who:
		for span in [[6.43,7.23],[7.5,9.67],[12.16,13.92],[22.89,24.29],[24.88,26.91],[30.72,31.57],[35.76,36.88],[37.11,38.67],[41.96,44.21]]:
			if t>=span[0] and t<span[1]:
				speech=_hold(t,span[0],span[0]+.084,span[1]-.146,span[1])*(.23+.66*absf(sin(t*12.6)*sin(t*17.5)))
	actor.complexion.set_shader_parameter("utterance",speech if not who else .21*stifle)
	actor.complexion.set_shader_parameter("blink",clampf(blink,0.,1.))
	actor.complexion.set_shader_parameter("smile",(.11 if who else .31)*_pulse(t,40.93 if who else 42.41,.73))
	if not who:
		locks.pose(t,live)
		var open:=smoothstep(30.24,30.84,t)
		lapel.rotation=Vector3(.21+.04*open,-.19+.31*open,-.37+.53*open)
		actor.complexion.set_shader_parameter("glance",Vector2(.17*sin(t*1.1)+.26*worried,.35*listen-.48*worried-.17))
		actor.complexion.set_shader_parameter("performance",Vector3(listen+.18*sin(t*2.1),pain,clampf(pain+.71*worried+.48*collar,0.,1.)))
		actor.complexion.set_shader_parameter("grip",Vector2(.3,.026+.46*collar))
		var point:=Vector3(-35.+1.9*sin(t*3.),114.-4.*open,-25.-5.*open)
		var wound:Vector3=actor.joints["Thigh-1"].to_global(Vector3(-8.,-34.,-20.))
		var fold:=actor.spine.to_local(wound)
		var grasp:=smoothstep(4.28,4.94,t)
		var palm:=Vector3(-38.,-7.,-69.).lerp(fold+Vector3(-2.,.3,-10.),grasp)
		actor._rest_hand(palm.lerp(point,collar)+Vector3(-48.,0.,-21.)*sin(PI*collar),1.,-1)
		stain.set_shader_parameter("fold",wound)
		stain.set_shader_parameter("time",t)
		return
	# 放下枪，枪背离伤员；空出的另一只手才够得到拨号键。
	var aim:=Vector3(.25+.111*recoil,1.318+.087*recoil,.21).lerp(Vector3(.604,.927,.421),withdraw)
	aim.y+=.168*sin(withdraw*PI)
	aim.z+=.14*sin(withdraw*PI)
	var shoulder:Node3D=vic.joints.Arm1
	vic._rest_hand(shoulder.get_parent().to_local(aim),1.-float(to_car),1)
	rail.position=vic.joints.Hand1.global_position
	rail.rotation.z=.164+.831*withdraw-.211*recoil+.009*sin(t*3.4)
	rail.rotation.y=-.13+1.008*withdraw+.019*sin(t*1.44)
	rail.visible=not to_car
	vic.joints["Hand-1"].visible=not handset.finger.visible and t<55.93
	cuff.visible=handset.finger.visible
	if handset.visible and handset.reach>0.:
		vic._rest_hand(shoulder.get_parent().to_local(handset.grip),handset.reach,-1)
		var wrist:Vector3=vic.joints["Hand-1"].global_position
		cuff.position=(wrist+handset.grip)*.5
		cuff.basis=Basis(Quaternion(Vector3.UP,handset.grip.direction_to(wrist)))
		cuff.scale.y=wrist.distance_to(handset.grip)+.019

func _camera(t:float)->void:
	var aim:=Vector3(.0,1.32,0.)
	var eye:=Vector3(.02,1.465,2.37)
	var kid:=milo.head.to_global(Vector3(-11.,24.,-1.))
	var old:=vic.head.to_global(Vector3(-8.,24.,0.))
	var phone:=handset.to_global(Phone.SCREEN)
	if t<4.68:
		eye=rail.to_global(Vector3(-.202,.046,.49))
		aim=rail.to_global(Vector3(-.166,0,0))
	elif t<6.42:
		var lift:=smoothstep(5.43,6.48,t)
		var hand:Vector3=stain.get_shader_parameter("fold")
		aim=hand.lerp(kid,lift)
		eye=hand.lerp(kid,lift)+Vector3(.089+.18*lift,.067-.049*lift,.642+.413*lift)
	elif t<11.71:
		var pull:=smoothstep(6.41,9.69,t)
		aim=(kid+Vector3(.073,0.,0.)).lerp(Vector3(0.,1.314,.0),pull)
		eye=(kid+Vector3(.268,.018,1.052)).lerp(eye,pull)
	elif t<18.76:
		var push:=smoothstep(11.71,17.17,t)
		aim=handset.to_global(Vector3(.009-.029*push,.013,0))
		eye=handset.to_global(Vector3(-.008-.022*push,.196-.026*push,.152-.032*push))
	elif t<21.39:
		var catch:=smoothstep(18.81,20.72,t)
		aim=old+Vector3(-.081+.024*catch,-.021,0.)
		eye=old+Vector3(-.514,-.13,1.014-.239*catch)
	elif t<22.97:
		aim=phone+Vector3(.032,-.007,0.)
		eye=phone+Vector3(.103,.128,.21)
	elif t<27.32:
		var shift:=smoothstep(23.,27.32,t)
		aim=kid.lerp(Vector3(.0,1.296,.0),shift)+Vector3(.059,0.,0.)
		eye=(kid+Vector3(.537,.016,.944)).lerp(Vector3(.142,1.676,2.29),shift)
	elif t<30.1:
		aim=phone
		eye=phone+Vector3(-.122,.092,.181)
	elif t<35.51:
		var rise:=smoothstep(30.06,33.11,t)
		aim=kid+Vector3(.026,-.116+.112*rise,0.)
		eye=kid+Vector3(.407,-.104,1.046-.106*rise)
	elif t<39.:
		aim=Vector3(-.227,1.296,-.047)
		eye=Vector3(.544,1.81,1.686)
	elif t<44.39:
		var drift:=smoothstep(39.,44.39,t)
		aim=kid+Vector3(.108-.033*drift,-.029,0.)
		eye=kid+Vector3(.595,-.076,.933-.217*drift)
	elif t<48.01:
		var answer:=smoothstep(44.39,47.98,t)
		aim=old+Vector3(-.11,-.018,0.)
		eye=old+Vector3(-.523,.065,1.08-.212*answer)
	elif t<50.34:
		var turn:=smoothstep(48.,49.73,t)
		aim=kid+Vector3(.17+.075*turn,-.062,0.)
		eye=kid+Vector3(.912,.149,.77)
	elif t<52.61:
		aim=Vector3(.0,1.296,.0)
		eye=Vector3(-.29,1.69,2.35)
	elif t<53.39:
		aim=phone
		eye=phone+Vector3(.064,.126,.125)
	elif t<55.96:
		var watch:=smoothstep(53.54,55.55,t)
		aim=radio.to_global(Vector3(0,4.,6.1)).lerp(old+Vector3(-.145,-.026,.04),watch)
		eye=aim+Vector3(-.248-.36*watch,.018,.378+.428*watch)
	elif t<58.1:
		var take:=smoothstep(55.94,58.13,t)
		aim=badge.position+Vector3(-.009,0.,0.)
		eye=aim+Vector3(-.196+.143*take,.024,.24+.196*take)
	else:
		var pull:=smoothstep(58.2,59.83,t)
		var pair:=kid.lerp(old,.5)
		aim=(badge.position+Vector3(.026,.024,0.)).lerp(pair+Vector3(0.,-.118,0.),pull)
		eye=(badge.position+Vector3(.19,.023,.396)).lerp(pair+Vector3(.027,.024,1.374),pull)
	camera.position=eye
	camera.look_at(aim)

func pose(t:float,quiet:=false,now:=-1.)->void:
	if not is_inside_tree(): return
	var at:=now if now>=0. else t
	_blackout=smoothstep(52.81,52.99,at)
	handset.pose(at,quiet)
	_act(milo,false,t)
	_act(vic,true,t)
	badge.place(vic,milo,t)
	badge.fit(vic)
	_camera(t)
	port.set_shader_parameter("seconds",t)
	port.set_shader_parameter("live",1.-_blackout)
	cell.albedo_color=Color("66eee4")*(1.-.95*smoothstep(8.74,10.42,t))
	charge.albedo_color=Color("ffc179")*(1.-.98*smoothstep(8.74,10.42,t))
	pilot.albedo_color=Color("ff4818")*(.03+.97*smoothstep(53.,53.25,at))
	bench.set_shader_parameter("seconds",t)
	bench.set_shader_parameter("live",1.-_blackout)
	bench.set_shader_parameter("handset",handset.position-Vector3(0.,1.039,0.) if handset.visible else Vector3(1.,0.,1.))
	render_target_update_mode=UPDATE_ONCE
