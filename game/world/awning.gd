extends AudioStreamPlayer
## 只在接待、开口追问或请他复述时起声，恢复阅读位置不触发。
const REGULAR=preload("res://art/west_lane/ding_hello.ogg")
const SIGNED=preload("res://art/west_lane/ding_public.ogg")
const CASH=preload("res://art/west_lane/ding_cash.ogg")
const CLOTHESLINE=preload("res://art/west_lane/ding_route.ogg")
const CASH_START:=1.341
const ROUTE_START:=4.807
const SCALE=preload("res://art/west_lane/john_scale.ogg")
const Beats=preload("res://world/awning_beats.gd")
var _beats:=""
var _visit:=""
var _page:=""
var _caption:Tween
var _caption_at:=0.

func _ready()->void:
	bus=&"HarborDialogue"
	set_process(false)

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
			trade.FIRST_BUDGET: take=CASH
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
	var question:String=panel._counter_question
	panel._counter_question=""
	var cue:Array
	var start:=0.
	if take==SCALE:
		_beats=Beats.SCALE
		cue=[0.,1.20,3.86,6.24]
	elif take==SIGNED:
		_beats=Beats.PUBLIC
		cue=[0.,1.50,4.30]
	elif take==REGULAR:
		_beats=Beats.LINE
		cue=[0.]
	elif take==CASH:
		_beats=Beats.CASH
		start=CASH_START
		cue=[0.,2.39,4.99,8.63,10.99]
	else:
		_beats=Beats.MORE
		start=ROUTE_START
		cue=[0.,1.10,2.95,5.05,9.87,12.0]
	# 只有亲口问的那回才录入老雷的反问；复述从老丁的第一声开始。
	if panel.instant or panel.quiet_motion or panel.sound.levels[5]<=0.: question=""
	if question!="":
		for i in cue.size(): cue[i]+=start
		start=0.
	volume_db=-1.5 if take==SCALE else -1.
	play(start)
	_caption=panel.cue_phrases(cue,question)
	_caption_at=start
	set_process(_caption!=null)

# 画面卡顿或切出窗口时，字幕仍跟随同一段录音的口型和停顿。
func _process(_dt:float)->void:
	if stream_paused: return
	var now:=get_playback_position()+AudioServer.get_time_since_last_mix() if playing else stream.get_length()
	_follow_caption(now)

func _follow_caption(now:float)->void:
	var elapsed:=maxf(0.,now-_caption_at)
	_caption_at+=elapsed
	if _caption and _caption.is_valid() and _caption.custom_step(elapsed): return
	_caption=null
	set_process(false)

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
	# 老雷说话时他只听。报完价才抬手，听见风声才去看窗。
	if stream==CASH:
		var count:=_lift(t,1.94,3.12,.36)
		var glance:=_lift(t,12.16,13.34,.55)
		actor.head.rotation.y+=.42*glance
		actor.head.rotation.z+=.115*count-.08*glance
		actor.spine.rotation.y+=.14*glance
		_show(actor,count*.86,Vector3(-75,-47,7))
		actor.complexion.set_shader_parameter("smile",.56*_lift(t,1.62,2.10,.25))
	elif stream==CLOTHESLINE:
		var point:=_lift(t,7.93,9.15,.53)
		actor.head.rotation.y-=.46*point
		actor.spine.rotation.y-=.15*point
		actor.head.rotation.z+=.10*_lift(t,5.25,5.53,.27)
		_show(actor,point,Vector3(-72,4,-72))
		actor.complexion.set_shader_parameter("smile",.49*_lift(t,16.95,17.61,.47))
	else:
		var hello:=_lift(t,stream.get_length()-2.04,stream.get_length()-1.82,.32)
		actor.head.rotation.z+=.10*hello
		actor.spine.rotation.z+=.052*hello
		if stream==SIGNED: actor.head.rotation.y+=.125*_lift(t,.61,1.41,.38)
