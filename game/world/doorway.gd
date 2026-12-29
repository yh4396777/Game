extends AudioStreamPlayer
## 片头和床头共用一个播放头。进入街巷时把低音交给码头弦乐。
var in_film:=false
var _target:=0.

func _ready()->void:
	bus=&"HarborMusic"

func start_film()->void:
	in_film=true
	_start(-10.)

func _start(db:float)->void:
	stream=preload("res://art/west_lane/doorway.ogg")
	volume_db=-42.
	_target=db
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

func sync(s,page:String,radio:bool)->void:
	if in_film: return
	if s.flow.stage=="intro":
		if not playing: _start(-4.)
		_target=-36. if radio else (-12. if page!="" else -4.)
	elif playing:
		_target=-60.

func _process(delta:float)->void:
	if not playing or stream_paused: return
	var fall:=22. if _target<-45. else 10.
	volume_db=move_toward(volume_db,_target,delta*(fall if volume_db>_target else (28. if volume_db<-16. else 5.)))
	if volume_db<=-59.: clear()
