extends Node
## 两份试片从同一盘原卷截出。门槛换了，楼板、雨声和撞灯的两下都没换。
const REEL = preload("res://art/foley/archive_reel.wav")
const BRAKE = preload("res://art/foley/archive_brake.wav")
const REWIND = preload("res://art/foley/archive_return.wav")
var mix_audio:=DisplayServer.get_name()!="headless"
var _spool:AudioStreamPlayer
var _key:AudioStreamPlayer
var _limit:=0.
var _held:=false
var _lost:=false

func _player()->AudioStreamPlayer:
	var sound:=AudioStreamPlayer.new()
	sound.bus=&"HarborEvents"
	add_child(sound)
	return sound

func start(original:bool,side:int)->void:
	if _lost or not is_inside_tree() or side<0 or side>1 or (original and side!=0): return
	if not _spool:
		_spool=_player()
		_spool.stream=REEL
		_key=_player()
	stop()
	_limit=REEL.get_length() if original else 7.
	if mix_audio: _spool.play()

func _press(sound:AudioStream,rate:=1.)->void:
	_key.stop()
	_key.stream=sound
	_key.pitch_scale=rate
	if mix_audio: _key.play()

func hold(paused:bool)->void:
	if _lost or _limit==0. or _held==paused: return
	_held=paused
	_spool.stream_paused=paused
	_press(BRAKE,1.11 if paused else 1.26)

func suspend(lost:bool)->void:
	_lost=lost
	if not _spool: return
	_spool.stream_paused=lost or _held
	_key.stream_paused=lost

func sync(seconds:float)->void:
	if _limit==0. or _lost or _held: return
	if seconds>=_limit:
		_limit=0.
		_spool.stop()
		_press(BRAKE,.92)
		return
	# 放映时钟由画面持有。正常混音延迟无需逐帧寻址，卡顿后只追到当前帧。
	if not mix_audio: return
	var position:=_spool.get_playback_position()+AudioServer.get_time_since_last_mix()
	if absf(position-seconds)>.12 and seconds<_limit-.08:
		_spool.play(maxf(0.,seconds))

func stop(rewind:=false)->void:
	_limit=0.
	_held=false
	if not _spool: return
	_spool.stop()
	_spool.stream_paused=false
	_key.stop()
	_key.stream_paused=false
	if rewind and not _lost: _press(REWIND)

func _exit_tree()->void:
	stop()
