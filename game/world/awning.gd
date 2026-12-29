extends AudioStreamPlayer
## 只在接待、开口追问或请他复述时起声，恢复阅读位置不触发。
const REGULAR=preload("res://art/west_lane/first_line.ogg")
const SIGNED=preload("res://art/west_lane/first_public.ogg")
const CLOTHESLINE=preload("res://art/west_lane/first_more.ogg")
const SCALE=preload("res://art/west_lane/john_scale.ogg")
const Beats=preload("res://world/awning_beats.gd")
var _beats:=""
var _visit:=""
var _page:=""

func _ready()->void:
	bus=&"HarborDialogue"

func speak(s,panel,desk)->void:
	var trade=s.trade
	if not s.flow.modern or not trade.serving: return
	if panel.page not in ["dialog","more"]: return
	var guest:Dictionary=trade.current()
	var take:AudioStream
	if guest.id=="first":
		match panel._spoken:
			trade.FIRST_HELLO: take=REGULAR
			trade.FIRST_SIGNED: take=SIGNED
			trade.FIRST_REPLY: take=CLOTHESLINE
		if not take or (panel.page=="more")!=(take==CLOTHESLINE): return
	elif guest.id=="john" and panel.page=="more" and panel._spoken==preload("res://core/cast.gd").person("john").more:
		# 回头客可能在谈上次那桌人，或正在取预留的货。
		take=SCALE
	else: return
	_visit=trade.visit_key()
	_page=panel.page
	if desk: desk.neighbour=self
	stream=take
	_beats=Beats.SCALE if take==SCALE else (Beats.PUBLIC if take==SIGNED else (Beats.MORE if take==CLOTHESLINE else Beats.LINE))
	volume_db=-1.5 if take==SIGNED or take==SCALE else (0. if take==CLOTHESLINE else -1.)
	play()
	if take==SCALE: panel.cue_phrases([0.,1.20,3.86,6.24])
	elif take==SIGNED: panel.cue_phrases([0.,2.88,5.94,8.61,10.33])
	elif take==REGULAR: panel.cue_phrases([0.,1.45,4.67,7.58,10.25,12.12])
	else: panel.cue_phrases([0.,1.96,4.37,8.21,10.28,12.51])

func sync(s,page:String)->void:
	if not playing: return
	if page!=_page or not s.trade.serving or s.trade.visit_key()!=_visit: stop()

func mouth(t:float)->float:
	var position:=maxf(0.,t*24.)
	var i:=floori(position)
	if i+1>=_beats.length(): return 0.
	return (lerpf(_beats.unicode_at(i),_beats.unicode_at(i+1),position-i)-65.)/25.

static func _lift(t:float,start:float,end:float,rise:=.33)->float:
	return smoothstep(start-rise,start,t)*(1.-smoothstep(end,end+rise,t))

static func _show(actor,amount:float,offset:Vector3)->void:
	if amount<=.001: return
	var arm:Node3D=actor.joints["Arm-1"]
	actor._rest_hand(arm.position+offset,amount)

func act(actor)->void:
	if not playing or stream_paused: return
	var t:=get_playback_position()+AudioServer.get_time_since_last_mix()
	perform(actor,t)

func perform(actor,t:float)->void:
	actor.complexion.set_shader_parameter("utterance",mouth(t))
	if stream==SCALE:
		# 手心接了两回零钱，到讲秤的时候再把手往下压。
		var change:=_lift(t,1.93,2.10,.29)+_lift(t,2.68,2.91,.28)
		var amused:=_lift(t,2.77,3.47,.38)
		var coin:=_lift(t,4.92,5.70,.57)
		var nod_back:=_lift(t,6.88,7.03,.29)
		actor.head.rotation.y+=.33*coin-.08*change
		actor.head.rotation.z+=.08*change+.18*coin+.085*nod_back-.09*amused
		actor.head.rotation.x-=.085*amused
		actor.spine.rotation.z+=.063*coin-.042*amused
		actor.complexion.set_shader_parameter("smile",amused+.5*nod_back)
		_show(actor,change,Vector3(-92,-62,6))
		_show(actor,coin,Vector3(-91,-96,34))
		if change+coin>.001:
			var palm:Node3D=actor.joints["Hand-1"]
			palm.basis=palm.basis*Basis(Vector3.UP,-1.26*change+1.12*coin)
		return
	# 说到漏风才回头，提到晾衣巷则抬手比方向。
	var more:=stream==CLOTHESLINE
	var glance_at:=6.6 if more else (8.91 if stream==SIGNED else 10.5)
	var glance:=smoothstep(glance_at-.44,glance_at,t)*(1.-smoothstep(glance_at+.62,glance_at+1.33,t))
	var ask:=stream.get_length()-1.65
	var nod:=smoothstep(ask-.4,ask+.14,t)*(1.-smoothstep(ask+.2,ask+1.24,t))
	var beat:=smoothstep(0.,.26,t)*(1.-smoothstep(1.,1.52,t))
	actor.head.rotation.y+=glance*(-.48 if more else .44)+beat*.08
	actor.head.rotation.z+=.12*nod-.081*beat-.04*glance
	actor.head.rotation.x=-.052*beat+.036*glance
	actor.spine.rotation.y+=glance*(-.15 if more else .18)
	actor.spine.rotation.z+=nod*.065
	if more:
		_show(actor,_lift(t,5.3,6.62,.57),Vector3(-72,4,-72))
		actor.complexion.set_shader_parameter("smile",.64*_lift(t,13.05,14.96,.54))
	else:
		_show(actor,glance*.84,Vector3(-66,-8,-56))
		actor.complexion.set_shader_parameter("smile",.86*beat if stream==REGULAR else .4*_lift(t,3.6,4.8))
