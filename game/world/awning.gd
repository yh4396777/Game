extends AudioStreamPlayer
## 檐下的街坊。只在接待、开口追问或请他复述时起声，恢复阅读位置不触发。
const REGULAR=preload("res://art/west_lane/first_line.ogg")
const SIGNED=preload("res://art/west_lane/first_public.ogg")
const CLOTHESLINE=preload("res://art/west_lane/first_more.ogg")
const Beats=preload("res://world/awning_beats.gd")
var _beats:=""
var _visit:=""
var _page:=""

func _ready()->void:
	bus=&"HarborDialogue"

func speak(s,panel,desk)->void:
	var trade=s.trade
	if not s.flow.modern or not trade.serving or trade.current().get("id")!="first": return
	if panel.page not in ["dialog","more"]: return
	var take:AudioStream
	match panel._spoken:
		trade.FIRST_HELLO: take=REGULAR
		trade.FIRST_SIGNED: take=SIGNED
		trade.FIRST_REPLY: take=CLOTHESLINE
	if not take or (panel.page=="more")!=(take==CLOTHESLINE): return
	_visit=trade.visit_key()
	_page=panel.page
	if desk: desk.neighbour=self
	stream=take
	_beats=Beats.PUBLIC if take==SIGNED else (Beats.MORE if take==CLOTHESLINE else Beats.LINE)
	volume_db=-1.5 if take==SIGNED else (0. if take==CLOTHESLINE else -1.)
	play()
	if take==SIGNED: panel.cue_phrases([0.,1.15,3.98,5.60,8.83,11.39,13.19])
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

# 说到漏风才回头看窗，问吃的才看柜面。
func act(actor)->void:
	if not playing or stream_paused: return
	var t:=get_playback_position()+AudioServer.get_time_since_last_mix()
	actor.complexion.set_shader_parameter("utterance",mouth(t))
	var more:=stream==CLOTHESLINE
	var glance_at:=6.6 if more else (11.6 if stream==SIGNED else 10.5)
	var glance:=smoothstep(glance_at-.44,glance_at,t)*(1.-smoothstep(glance_at+.62,glance_at+1.33,t))
	var ask:=stream.get_length()-1.65
	var nod:=smoothstep(ask-.4,ask+.14,t)*(1.-smoothstep(ask+.2,ask+1.24,t))
	var beat:=smoothstep(0.,.26,t)*(1.-smoothstep(1.,1.52,t))
	actor.head.rotation.y+=glance*(-.48 if more else .44)+beat*.08
	actor.head.rotation.z+=.12*nod-.081*beat-.04*glance
	actor.head.rotation.x=-.052*beat+.036*glance
