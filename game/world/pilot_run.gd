extends RefCounted
## 驾驶舱、灯浮、护舷和缆桩共用港池坐标。碰上岸线时按船身实际位置找泊位。
## x 是横向偏移，y 是离岸距离。所有漂移、转舵、碰防撞轮的运算都用米和秒。
const BERTH:=84.
const BOW:=7.8
const MAX_SPEED:=7.8
const MAX_LATERAL:=3.45
const MAX_IMPACT:=2.2
const MAX_ANGLE:=.42
const FLOAT_RADIUS:=1.8
const LIMIT:=.85
const PITCH:=26.
enum Impact {NONE, BUOY, WEST, EAST, ANGLE, SPEED}
var pos:=Vector2.ZERO
var speed:=0.
var yaw:=0.
var rudder:=0.
var throttle:=0.
var slip:=0.
var time:=0.
var cross:=0.
var arrival:=0.
var ports:Array[String]=[]
var berth:=-1
var floats:Array[Vector2]=[]
var bump:=0.
var impact:=Impact.NONE
var berthed:=false
var line:=0.
var heading:=0.
var heel:=0.
var wake:=0.

func configure(origin:String,cargo:int)->void:
	# 从外港开回时，同一水道通往自家栈桥。泊位只在开船时排定一次。
	ports.assign(["L","R","T"])
	if origin!="": ports[ports.find(origin)]=""
	cross=-.18 if origin in ["R","T"] else .18
	slip=1./(1.+.035*clampi(cargo,0,10))
	# 港池入口留足转舵余地，越过左右第一对灯浮仍可选别的水道。
	for side in [-1.,1.]: floats.append(Vector2(side*16.,29.))
	for slot in 3:
		for side in [-1.,1.]: floats.append(Vector2((slot-1)*PITCH*.82+side*7.25,66.))

func lane(port:String)->float:
	return (ports.find(port)-1)*PITCH

func nearest(x:float)->int:
	return clampi(roundi(x/PITCH)+1,0,2)

func cut_power()->void:
	rudder=0.
	throttle=0.
	line=0.

func astern()->void:
	# 碰上轮胎还没有系绳，仍可倒车离开，重新选另一个泊位。
	if not berthed: return
	berthed=false
	berth=-1
	speed=0.
	line=0.

func move(dt:float,steer:float,drive:float,brake:bool)->void:
	# 固定上界，慢帧不会穿过浮标或跳过靠泊。
	while dt>0.00001:
		var h:=minf(dt,1./90.)
		dt-=h
		_step(h,steer,drive,brake)

func _step(dt:float,steer:float,drive:float,brake:bool)->void:
	time+=dt
	bump=maxf(0.,bump-dt)
	if berthed:
		speed=move_toward(speed,0.,dt*6.)
		yaw=move_toward(yaw,0.,dt*.55)
		pos.x=move_toward(pos.x,arrival,dt*3.75)
		pos.y=move_toward(pos.y,BERTH-BOW,dt*1.45)
		heading=yaw
		heel=move_toward(heel,0.,dt*.65)
		throttle=0.
		rudder=move_toward(rudder,0.,dt*2.)
		return
	var power:=clampf(drive,-1.,1.) if not brake and bump<.35 else 0.
	throttle=move_toward(throttle,power,dt*(3.8 if not power else 1.65))
	rudder=move_toward(rudder,clampf(steer,-1.,1.),dt*(3.2 if not steer else 2.6))
	var target:=throttle*(MAX_SPEED if throttle>0. else 3.4)*slip
	var response:=4.3 if absf(target)<absf(speed) or target*speed<0. else 2.65*slip
	speed=move_toward(speed,target,dt*(7. if brake else response))
	var turn:=rudder*(.44+.026*absf(speed))*(-1. if speed<-.13 else 1.)
	# 松舵后有短促回正，收油后两车能在原地慢转。
	heel=lerpf(heel,turn,1.-exp(-6.8*dt))
	yaw=clampf(yaw+dt*(heel-.22*yaw),-LIMIT,LIMIT)
	var rate:=smoothstep(1.,12.,pos.y)*(1.-smoothstep(58.,76.,pos.y))
	var drift:=rate*(cross+.13*sin(time*.84))
	var axis:=Vector2(sin(yaw),cos(yaw))
	pos+=(axis*speed+Vector2(drift,0.))*dt
	# 侧堤在最外一对泊位以外。倒车仍可原路退出，不能一直开到岸线贴图以外。
	pos.x=clampf(pos.x,-PITCH-13.,PITCH+13.)
	pos.y=maxf(0.,pos.y)
	if pos.y==0. and speed<0.: speed=0.
	wake+=dt*speed
	if bump<=0.:
		impact=Impact.NONE
		for buoy in floats:
			# 浮标接触船首与舷侧时就受力。不能等浮标消失在驾驶室下方才碰撞。
			var along:=clampf((buoy-pos).dot(axis),0.,BOW)
			var offset:=pos+axis*along-buoy
			if offset.length()>=FLOAT_RADIUS: continue
			var normal:=offset.normalized() if offset.length()>.01 else Vector2.UP
			pos+=normal*(FLOAT_RADIUS+.24-offset.length())
			speed=-1.35 if speed>=0. else 1.35
			impact=Impact.BUOY
			bump=.76
			break
	# 偏离灯位仍能打舵回正。碰上栈桥的轮胎只能退回再靠，既不交货也不扣钱。
	var bow:=pos+axis*BOW
	var slot:=nearest(bow.x)
	arrival=(slot-1)*PITCH
	# 船头要在两只护舷之间，身后仍有一截空水面，允许船尾多留出转正的余地。
	var offset:=maxf(absf(pos.x-arrival)-1.25,absf(bow.x-arrival))
	if bow.y>=BERTH and speed>=0. and bump<.01:
		if offset<=MAX_LATERAL and absf(yaw)<MAX_ANGLE and speed<=MAX_IMPACT:
			berthed=true
			berth=slot
			pos.y=BERTH-axis.y*BOW
			cut_power()
		else:
			# 碰触时记下原因。反弹后速度已经变号，船身也在回正。
			if absf(yaw)>=MAX_ANGLE: impact=Impact.ANGLE
			elif offset>MAX_LATERAL:
				impact=Impact.WEST if bow.x<arrival else Impact.EAST
			else: impact=Impact.SPEED
			bump=.91
			pos.y=BERTH-axis.y*BOW-.08
			speed=-3.35
			throttle=0.
	heading=yaw

func taking_weight(dt:float,held:bool)->bool:
	if not berthed: return false
	line=move_toward(line,1. if held else 0.,dt*(1.48 if held else 3.8))
	return line>=1.
