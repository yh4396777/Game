extends AudioStreamPlayer
## 从驾驶室、床头一路保留同一段低音。小节间奏、收摊和夜归只变远近。
# 无显示设备时照常更新场景和目标电平，和环境声一样按需启用混音。
var mix_audio:=DisplayServer.get_name()!="headless"
var in_film:=false
var _target:=0.

func _ready()->void:
	bus=&"HarborMusic"

func start_film()->void:
	in_film=true
	_start(-10.)

func _start(db:float)->void:
	_target=db
	if not mix_audio: return
	stream=preload("res://art/west_lane/doorway.ogg")
	volume_db=-42.
	stream_paused=false
	play()

func handover()->void:
	in_film=false
	stream_paused=false
	_target=-4.

func clear()->void:
	in_film=false
	stop()
	stream=null

func sync(s,page:String,radio:bool,score)->void:
	if in_film: return
	if not s.flow.modern:
		_target=-60.
		return
	if s.flow.stage=="intro":
		_target=-12. if page!="" else -4.
	elif s.flow.stage=="walk":
		_target=-32. if s.flow.flags.has("lost") else -15.
	elif s.away():
		_target=-13. if score.danger else -7.
	elif s.day.raid=="returned":
		_target=-17. if score.scene=="safe" and score.time<4. else -8.
	elif s.day.shop=="open":
		_target=-15. if score._wait<=0. else -9.
	elif s.day.shop=="fresh":
		_target=-12. if score.scene in ["morning","sign"] else -8.
	else: _target=-9.
	if score.talking or page in ["street_talk","stall_talk","baker","mail"]:
		_target=minf(_target,-22.)
	if radio: _target=-56.
	if mix_audio and not playing: _start(_target)

func _process(delta:float)->void:
	if not playing or stream_paused: return
	var fall:=114. if _target<-45. else (54. if _target<=-22. else 10.)
	volume_db=move_toward(volume_db,_target,delta*(fall if volume_db>_target else (28. if volume_db<-16. else 5.)))
	if volume_db<=-59.: clear()
