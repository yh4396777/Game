extends SceneTree
## 内存行程与固定步长。没有地图、窗口或测试钩子为巡逻提供玩家位置。
const Session = preload("res://core/session.gd")
const Access = preload("res://raid/trail_access.gd")
var passed := 0
var failed := 0
var s
var r
var a: Dictionary

func check(ok: bool, label: String) -> void:
	if ok: passed+=1
	else:
		failed+=1
		push_error(label)

func _place(direction: int = -1, at: float = 800.) -> void:
	r.prepare(480,[780,1],[1],[],true)
	s.harbor.area="street"
	s.harbor.roaming=true
	s.torch=""
	s.level=1
	s.feet=Vector2(700,615)
	r.health=3
	r.grace=0.
	r.rest=0.
	r.slip=0.
	r.shaken=0.
	a=r.patrols[0]
	a.x=at
	a.dir=direction
	r._sync()

func _step(seconds: float, quiet := false, level := 1) -> void:
	for n in roundi(seconds*60.): r.tick(1./60.,s.feet.x,level,quiet)

func _vision() -> void:
	_place(1)
	_step(1.2)
	check(a.dir==1 and a.state=="walk" and r.health==3,"背对静止的人不回头锁定")
	_place()
	_step(.75,false,2)
	check(a.state=="walk" and r.health==3,"隔层不见")
	_place()
	_step(.50)
	check(a.state=="alert" and r.danger(s) and not r.last_hit,"正面停留有起手提示")
	_step(.38)
	check(a.state=="alert" and r.health==3,"留足响应时间")
	_step(1.)
	check(a.state=="rest" and r.health==2 and r.grace>0.,"站着不动会被冲撞且只扣一次")
	_place()
	r.tick(4.,700.,1,false)
	check(r.health==3 and r.last_alert and a.state=="alert","超长帧不可吞掉警告")
	_place()
	_step(.5,true)
	check(a.state=="walk","远处静步仍在视野外")
	_place()
	s.torch=s.carried("flashlight").id
	_step(.72,true)
	check(a.state=="alert","手电亮起更容易被发现")
	_place()
	s.day.day=5
	s.feet.x=640.
	r.noise(640.,1)
	_step(.2)
	_step(.05)
	check(a.sense.task=="search","浓雾中只听到声源")
	s.day.day=4

func _sound() -> void:
	_place(1)
	r.noise(700.,2)
	r.noise(345.,1)
	check(not a.has("sense"),"异层或太远不响应")
	r.noise(530.,1)
	check(a.sense.task=="listen" and a.dir==1 and a.state=="rest","响声后先停步")
	s.feet.x=1158.
	_step(.5,true)
	check(a.sense.task=="search" and a.dir==-1 and a.x<800. and a.sense.point==530.,"向旧声源走，没有透视玩家")
	var state: Dictionary=JSON.parse_string(JSON.stringify(r.dump()))
	r.restore(state)
	r.link(s)
	a=r.patrols[0]
	check(a.sense.task=="search" and a.sense.point==530.,"读档记住旧声源")
	_step(2.58,true)
	check(a.sense.task=="scan" and absf(a.x-530.)<3.,"原地找一会儿")
	_step(1.2,true)
	check(a.sense.task=="pace" and a.dir==1 and a.x>530.,"找不到便恢复巡逻")
	_place(1)
	_step(.05)
	s.feet.x+=5.
	_step(.1)
	check(a.sense.task=="listen" and a.dir==1,"身后脚步有反应时间")
	_step(.28)
	check(a.dir==-1 and a.state!="rush","听见以后转身确认")
	_place(1)
	_step(.05,true)
	s.feet.x+=2.
	_step(.1,true)
	check(a.sense.task=="pace","静步没有脚步警报")
	_place(1,1191.)
	_step(.21)
	check(a.dir==1 and a.state=="rest","巡至边界会驻足")
	_step(.55)
	check(a.dir==-1 and a.x<1192.,"停顿后继续走")

func _disengage() -> void:
	_place()
	_step(.5)
	_step(.16,true)
	check(a.sense.task=="search" and not r.danger(s),"收声静步打断远处起手")
	s.feet.x=1245.
	_step(.3,true)
	check(a.sense.point==700. and a.dir==-1,"脱离后只去最后可见位置")
	_place()
	_step(.5)
	s.feet.x=873.
	_step(.3)
	check(a.state!="rush" and a.dir==-1,"穿到背后不瞬间掉头")
	_place()
	_step(.5)
	check(r.evade(s.feet.x,1,1),"可主动侧闪")
	_step(1.2)
	check(r.health==3 and a.state=="rest","闪开后不可跟踪撞人")
	_place()
	_step(1.33)
	check(a.state=="rush","已开始冲撞")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(r.dump()))
	_step(.5,false,2)
	check(r.health==3 and a.state=="rest","冲撞中离开该层不会受伤")
	r.restore(saved)
	r.link(s)
	a=r.patrols[0]
	check(a.state=="alert" and a.delay>=r.WINDUP,"读档不从接触帧直接扣伤")
	_place()
	a.marks=1
	_step(.8)
	check(a.sense.task=="yield" and a.dir==1 and a.x>800. and not a.gone and not r.cleared,"对手受挫会退让，不自动判胜")
	_place()
	a.named=true
	a.marks=1
	_step(.69)
	check(a.state=="alert" and r.encounter.command(r,"reply",700.,1)=="","报幕人仍可当面对证")
	_place()
	for i in 150:
		s.feet.x=578.+i*2.3
		r.tick(1./60.,s.feet.x,1,true)
	check(r.health==3 and not r.cleared and not a.gone,"静步通过不用作战")

func _arrival() -> void:
	_place()
	r.land(s)
	check(absf(a.x-s.feet.x)>=r.SIGHT_LINE and r.grace>0.,"初次落地留出余地")
	Access.alarm(s)
	check(a.state=="alert" and r.grace>0.,"破门警报仍有反应时间")
	_step(.72)
	check(a.state=="alert" and r.health==3 and r.danger(s),"破门后可见警告")
	_step(.4,true,2)
	check(not r.danger(s) and a.sense.task=="search","破门后可上楼避战")
	_place(1)
	s.harbor.roaming=false
	r.noise(700.,1)
	r.tick(.02,700.,1,false)
	check(a.state=="alert" and not a.has("sense"),"旧行程仍按原距离判定")

func _initialize() -> void:
	s=Session.new()
	s.start(352)
	s.day.day=4
	s.day.shop="closed"
	s.day.hour=18
	preload("res://tests/trading_fixture.gd").prepare(s)
	check(s.enter("trail")=="","连续夜探可进入")
	r=s.run
	_vision()
	_sound()
	_disengage()
	_arrival()
	print("Patrol sense ",passed+failed," checks, ",failed," failed")
	quit(int(failed>0 or passed<29))
