extends Node2D
## 由街景决定谁在场，借用整栋建筑的三维视口。没有第二台相机或屏幕贴片。
const Folk=preload("res://raid/road_folk.gd")
const Actor=preload("res://world/actor.gd")
const Hands=preload("res://world/hand_props.gd")
const T=preload("res://ui/theme.gd")
const OBJECTS:={"return_crates":"ledger","print":"clue","sluice":"ledger","keel":"water","tank":"water","relay":"key",
	"platform":"clue","flies":"ledger","cinema":"clue","aerial":"radio","horn":"radio"}
const HEIGHT:={"return_crates":.97,"print":.94,"sluice":.99,"keel":1.04,"tank":.97,"relay":.98,
	"platform":.94,"flies":.96,"cinema":1.02,"aerial":1.01,"horn":1.05}
# 同一条街的手势表达相同的方位和帮助。三列为肩、肘、腕角。
const REST:=[Vector3(-.34,-1.12,.06),Vector3(-.18,-.32,.35),Vector3(-.13,-.49,.0),
	Vector3(-.32,-1.76,.22),Vector3(-.26,-1.57,.26)]
const SHOW:=[Vector3(-.24,-1.53,.27),Vector3(-1.11,-.59,.2),Vector3(-.91,-1.24,.26),
	Vector3(-.83,-1.03,.27),Vector3(-.35,-2.16,.39)]
var person:Actor
var _slot:Dictionary={}
var _site:Dictionary={}
var _start:=-10.
var _clock:=0.
var _near:=false
var _time:=0.
var _saved:Dictionary={}

func _init() -> void:
	hide()

func sync(s,_scheme:Dictionary) -> void:
	var old:String=_site.get("key","")
	_site={}
	var road:Dictionary=s.harbor.trail.road
	if road:
		for shift in [0,-1,1]:
			_site=Folk.station(s,road.index+shift)
			if not _site: continue
			position=Vector2(_site.x+shift*Folk.Roads.WIDTH,765-150*_site.level)
			break
	elif s.harbor.TrailRun.Crates.waiting(s):
		# 司机就在卸货侧点箱。沿用工人的骨架和夹账簿动作，交谈仍在同一扇门。
		_site={"key":"return_crates","line":2,"face":"porter","done":true}
		position=Vector2(s.harbor.TrailRun.Crates.DRIVER,765)
	else:
		_site=s.harbor.trail.People.resident(s)
		if _site: position=Vector2(_site.x,765-150*_site.level)
	visible=not _site.is_empty()
	if old!=_site.get("key",""):
		_start=-10.
		_time=-1.
		_near=false
		if person: person.hide()

func speak() -> void:
	if visible: _start=_clock

func stage(map) -> void:
	if not visible or not map.street.visible or not map.street.trail_stage.visible or not map.s.away():
		if person: person.hide()
		return
	if not person:
		person=Actor.new()
		map.building._actor(person)
		_slot=map.building._actors.back()
	if person.picture_id!=_site.face:
		person.setup("vendor" if _site.face=="vendor" else "buyer")
		person.picture_id=_site.face
		_saved.clear()
	person._guest_id="road_driver" if _site.key=="return_crates" else "road_"+_site.face
	if _slot.model: _slot.model.station=self
	person.show()
	var dt:float=clampf(map.phase-_time,0.,.12) if _time>=0. else 0.
	_time=map.phase
	_clock+=dt
	var gap:Vector2=map.player.position-position
	_near=absf(gap.y)<12. and absf(gap.x)<150.
	# 相邻街块会预先绘制这个人。折返时不续演上次对话的后半截。
	if not _near: _start=-10.
	# 与工作台和交谈触点共用街坊的脚点，经过时由建筑的前后排分隔。
	person.position=position
	person.pose(1 if _near and gap.x>21. else -1,false)
	person.update_light(map)

# Keeper 每次演出前还原关节。动作以场景时钟计时，背包暂停或同帧重画不会重复抬手。
func restore(m) -> void:
	for joint in _saved:
		if is_instance_valid(joint): joint.basis=_saved[joint]
	_saved.clear()
	m.speaking=_near and _clock-_start<2.3
	m.examining=not _near and _site.line in [0,3,4]
	m.study_kind=OBJECTS[_site.key]

func _arm(m,side:String,angles:Vector3) -> void:
	for i in 3:
		var part:Node3D=m.joints[["Arm","Sleeve","Hand"][i]+side]
		_saved[part]=part.basis
		part.rotation.z=angles[i]

func apply(m) -> void:
	var id:int=_site.line
	var t:=_clock-_start
	var reply:=smoothstep(0.,.38,t)*(1.-smoothstep(1.41,2.2,t))
	var still:=T.reduced
	if still: reply=float(t>=0. and t<2.)
	var beat:=0. if still else sin(_clock*2.65+id*.81)
	var arm:Vector3=REST[id].lerp(SHOW[id],reply)
	arm.y+=beat*.05
	match id:
		0: # 裁缝拢耳，纸样留在另一只手上。
			_arm(m,"-1",Vector3(-.16,-.48,.04).lerp(Vector3(-.39,-2.48,.37),reply))
		1: # 听管线时屈肘示意，递壶时伸直前臂。
			if not _site.done:
				arm=REST[id]
				_arm(m,"-1",Vector3(-.25,-.58,.03).lerp(Vector3(-.41,-1.95,-.1),reply))
		2: # 港务员用钥匙打拍，赶车的小贩亮出票根。
			if _site.key in ["platform","return_crates"]: arm=REST[id].lerp(SHOW[0],reply)
			elif not still: arm.z+=.32*reply*sin(9.*t)
		3: # 另一只手挡住反光再把戏本翻给人看。
			_arm(m,"-1",Vector3(-.13,-.62,0).lerp(Vector3(-1.08,-1.24,-.3),reply))
		4: # 收音机贴近耳侧，另一手指向返程站。
			if reply>0.:
				var east:bool=_site.key=="aerial"
				var reach:=Vector3(.95,-.20,0.) if east else Vector3(-1.11,-.24,.05)
				_arm(m,"-1",Vector3(-.21,-.42,.02).lerp(reach,reply))
	_arm(m,"1",arm)
	m.basis=m.basis.scaled_local(Vector3.ONE*float(HEIGHT[_site.key]))
	Hands.hold(m,OBJECTS[_site.key],1)
	if id==1: m.parcel.rotation.z=-arm.x-arm.y-arm.z-m.spine.rotation.z
	m.grasp.x=.95
	for n in 4:
		m.joints["Finger1_"+str(n)].rotation.x=m.grasp.x*(.78+.11*n)
	m.complexion.set_shader_parameter("grip",m.grasp)
