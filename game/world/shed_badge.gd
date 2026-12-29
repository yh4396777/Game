extends Node3D
## 弹簧夹固定在制服左胸。车灯扫过时，牌子和名字一起转到光下。
const P=preload("res://world/shed_props.gd")
const Phone=preload("res://world/shed_handset.gd")
var hook:=Node3D.new()
var clamped:=true

func _init()->void:
	var metal:=P.paint("a59576")
	var lip:=P.paint("534d3d")
	var plate:=P.paint("c3b493")
	P.shell(self,P.octagon(.078,.048,.006),.002,.00064,lip)
	var rim:=P.shell(self,P.octagon(.075,.045,.006),.0015,.00045,metal)
	rim.position.z=.0018
	var inset:=P.shell(self,P.octagon(.071,.041,.005),.0011,.00033,plate)
	inset.position.z=.0029
	for y in [-.014,.014]:
		P.block(self,Vector3(.003,y,.0041),Vector3(.054,.00051,.00023),lip)
	for k in 3:
		P.block(self,Vector3(-.028,-.007+k*.007,.0043),Vector3(.006,.0022,.00022),lip)
	var word:=Label3D.new()
	Phone.mark(self,word,Vector3(.003,.001,.0043),"V. RANE",10.8,Color("2c261f"))
	word.rotation.x=0.
	add_child(hook)
	hook.position=Vector3(0,.023,-.001)
	P.block(hook,Vector3(0,.004,0),Vector3(.021,.014,.003),lip)
	P.span(hook,Vector3(-.012,.008,.002),Vector3(.012,.008,.002),.003,.003,metal)
	for i in 4:
		P.block(hook,Vector3(-.0075+.005*i,.003,.002),Vector3(.0026,.008,.002),metal)
	_glove()

# 手套有一道黄铜封边，拇指的前两节夹住弹簧片。牌面在两指下方留空。
var palm:=Node3D.new()
var thumb:=Node3D.new()
var wrist:=Vector3.ZERO
var gauntlet:MeshInstance3D
var fall:=0.
var reach:=0.

func _finger(from:Vector3,to:Vector3,r:float,part:Node3D,fabric:Material,iron:Material)->void:
	var mid:=from.lerp(to,.55)+Vector3(.0,.002,.005)
	P.span(part,from,mid,r,r*.98,fabric)
	P.oval(part,mid,Vector3.ONE*r*2.,iron)
	P.span(part,mid,to,r*.96,r*.8,fabric)
	P.oval(part,to,Vector3.ONE*r*1.72,fabric)
	for i in 3:
		var a:=.2+.14*i
		P.span(part,mid.lerp(to,a),mid.lerp(to,a+.031),r,r,iron)

func _glove()->void:
	add_child(palm)
	palm.add_child(thumb)
	var fabric:=P.paint("362e28")
	var iron:=P.paint("786b52")
	var resin:=P.paint("191f20")
	var warm:=P.paint("ad885e")
	P.oval(palm,Vector3(.084,-.006,-.004),Vector3(.082,.076,.041),fabric)
	P.oval(palm,Vector3(.079,-.004,.01),Vector3(.066,.068,.019),resin)
	for i in 4:
		var a:=Vector3(.073,.02-i*.015,.013)
		var b:=a+Vector3(.029,-.011,0)
		P.span(palm,a,b,.0039,.0041,fabric)
		P.span(palm,b,a,.0011,.0014,iron)
	_finger(Vector3(.071,.025,-.006),Vector3(.005,.029,-.011),.009,palm,fabric,iron)
	for i in 3:
		var y:=.008-.016*i
		_finger(Vector3(.078,y,-.011),Vector3(.049+.004*i,y-.006,-.028),.009-.0004*i,palm,fabric,iron)
	thumb.position=Vector3(.064,.009,.017)
	var tip:=Vector3(-.055,.017,-.005)
	_finger(Vector3.ZERO,tip,.012,thumb,iron,resin)
	P.span(thumb,Vector3(-.012,.008,.006),Vector3(-.022,.012,.007),.006,.006,warm)
	P.oval(thumb,tip+Vector3(.003,0,.006),Vector3(.021,.015,.009),fabric)
	P.span(palm,Vector3(.102,-.013,0.),Vector3(.136,-.025,.0),.033,.031,resin)
	P.span(palm,Vector3(.112,-.017,0.),Vector3(.116,-.018,.0),.034,.034,iron)
	gauntlet=P.collar(self,Vector3.ZERO,.032,1.,.035,resin)
	gauntlet.top_level=true

func place(vic:Node3D,milo:Node3D,t:float)->void:
	var lift:=smoothstep(56.72,57.85,t)
	var offer:=smoothstep(58.12,59.10,t)
	var carry:=t>=58.1
	var holder:Node3D=milo if carry else vic
	var chest:Vector3=holder.spine.to_global(Vector3(-37.,71.,-28.) if carry else Vector3(-47.,64.,26.))
	position=chest+(Vector3(.16,.063,.096)*(1.-offer) if carry else Vector3(-.134,.061,.109)*lift)
	reach=smoothstep(55.95,56.55,t)*(1.-smoothstep(59.25,59.92,t))
	clamped=(offer>=.98 if carry else lift<=.035)
	var shake:=.32*exp(-maxf(0.,t-59.1)*5.5)*sin((t-59.10)*24.) if t>=59.10 else 0.
	var grasp:=1.-float(clamped)
	rotation=Vector3(.015+.123*(lift if not carry else 1.-offer),.76*offer if carry else -.77+.84*lift,.042*sin(t*5.)+.17*(1.-offer if carry else lift)+shake)
	hook.rotation.x=-.49*grasp
	palm.visible=t>55.93 and t<59.95
	gauntlet.visible=palm.visible
	palm.position=Vector3(.099,-.154,.085)*(1.-reach)
	# 松夹前拇指先离开，压住夹子才让整块牌子跟腕骨走。
	var press:=smoothstep(56.43,56.73,t)*(1.-smoothstep(59.1,59.29,t))
	thumb.rotation.y=.63*(1.-press)
	wrist=palm.to_global(Vector3(.128,-.021,.0))

func fit(vic:Node3D)->void:
	if not palm.visible: return
	vic._rest_hand(vic.spine.to_local(wrist+Vector3(-.029,.022,0.)),1.,-1)
	var sleeve:Vector3=vic.joints["Hand-1"].global_position
	gauntlet.position=(sleeve+wrist)*.5
	gauntlet.basis=Basis(Quaternion(Vector3.UP,sleeve.direction_to(wrist)))
	gauntlet.scale.y=wrist.distance_to(sleeve)+.011
