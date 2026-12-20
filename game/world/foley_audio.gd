extends CanvasLayer
## Local spatial stage. Playback always uses the captured positions, independent
## of the listener's current floor, the outside camera or later prop sales.
const SOURCES := [
	preload("res://art/foley/fan.wav"),preload("res://art/foley/rice.wav"),
	preload("res://art/foley/bottle.wav"),preload("res://art/foley/enamel.wav"),
	preload("res://art/foley/shutter.wav"),preload("res://art/foley/umbrella.wav"),
	preload("res://art/foley/cue.wav")]
const LIMIT:=20000
const COLORS:=[Color("92b7b4"),Color("c6b79a"),Color("8bbba8"),Color("e8c38e"),
	Color("bb836d"),Color("8fa2bd"),Color("c097a0")]
const MAX_VOICES:=14
signal sounding(hit:Dictionary)
signal ended

var elapsed:=0.
var live:=false
var running:=false
var disposable:=false
var _events:Array=[]
var _last:=0
var _end:=0
var _interrupted:=false
static var _peaks:={}

# The display uses the very same PCM as the player. Keep each envelope coarse
# enough for the tape's horizontal resolution; build it just once.
static func peak(n:int,phase:float) -> float:
	if not _peaks.has(n):
		var bytes:PackedByteArray=SOURCES[n].data
		var bins:=PackedFloat32Array()
		bins.resize(80)
		for i in range(0,bytes.size()-1,12):
			var k:=floori(i*80./bytes.size())
			bins[k]=maxf(bins[k],absf(float(bytes.decode_s16(i))))
		var full:=1.
		for v in bins: full=maxf(full,v)
		for i in bins.size(): bins[i]=sqrt(bins[i]/full)
		_peaks[n]=bins
	return _peaks[n][clampi(floori(phase*80.),0,79)]

static func pitch(hit:Dictionary) -> float:
	var speed:=float(hit.force)*.01
	return .84+speed*.32 if hit.n in [0,1,4,5] else .97+speed*.06

static func duration(hit:Dictionary) -> int:
	return ceili(SOURCES[int(hit.n)].get_length()*1000./pitch(hit))

static func length(events:Array) -> int:
	var ms:=0
	for hit in events:
		ms=maxi(ms,int(hit.t)+duration(hit))
	return mini(LIMIT,ms)

func strike(hit:Dictionary,offset_ms:=0) -> void:
	if offset_ms>=duration(hit): return
	sounding.emit(hit)
	if DisplayServer.get_name()=="headless": return
	if get_child_count()>=MAX_VOICES:
		var oldest:=get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var player:=AudioStreamPlayer2D.new()
	player.bus=&"HarborEvents"
	player.stream=SOURCES[int(hit.n)]
	player.pitch_scale=pitch(hit)
	player.max_distance=5000.
	player.panning_strength=1.18
	player.position=Vector2(164+float(hit.x)*1.272,450)
	player.volume_db=-4.-(1.-float(hit.y)*.001)*13.-(1.-float(hit.force)*.01)*8.
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play(float(offset_ms)*.001*player.pitch_scale)

func start(events:Array,from_ms:=0,record:=false) -> void:
	stop()
	_events=events.duplicate(true)
	_events.sort_custom(func(a,b):return a.t<b.t)
	_end=LIMIT if record else length(_events)
	elapsed=0. if from_ms>=_end else float(from_ms)
	live=record
	running=true
	_flush()
	set_process(true)

func stop() -> void:
	running=false
	live=false
	set_process(false)
	_last=0
	for player in get_children():
		player.stop()
		remove_child(player)
		player.queue_free()

func _flush() -> void:
	while _last<_events.size() and _events[_last].t<=elapsed:
		var hit:Dictionary=_events[_last]
		strike(hit,int(elapsed)-int(hit.t))
		_last+=1

func _process(delta:float) -> void:
	if not running or _interrupted: return
	elapsed=minf(_end,elapsed+delta*1000.)
	_flush()
	if elapsed>=_end:
		stop()
		ended.emit()
		if disposable: queue_free()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_interrupted=true
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		_interrupted=false
	else: return
	for player in get_children(): player.stream_paused=_interrupted
