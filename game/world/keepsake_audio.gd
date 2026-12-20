extends Node
## 两条独立声道。盘面试音按模型实际累积的角位移触发，柜台用相同的稳态转速。
const Bench=preload("res://world/bench_audio.gd")
const Cue=preload("res://art/foley/cue.wav")
var song:=AudioStreamPlayer.new()
var tick:=AudioStreamPlayer.new()
var period:=0.
var key:=""

func _ready()->void:
	add_child(song)
	add_child(tick)
	song.bus=&"HarborMotion"
	tick.bus=&"HarborEvents"
	tick.stream=Cue
	tick.volume_db=-11.

func suspend(value:bool)->void:
	song.stream_paused=value
	tick.stream_paused=value

static func loop_track(player:AudioStreamPlayer)->void:
	if player.stream is AudioStreamWAV:
		var stream:AudioStreamWAV=player.stream.duplicate()
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=stream.data.size()/2
		player.stream=stream
		player.play()

func advance(g,delta:float)->void:
	var s=g.s
	var t=s.neighbours.theatre
	var music:bool=t.background and t.playable(s)
	var want:=""
	if not s.away() and g.panel.page not in ["hands","foley","records"] and not g.record_desk.visible:
		if music: want="waltz" if t.aligned else "choir"
		elif s.neighbours.flags.has("air") and s.display.placements.size()>=2: want="radio"
	if want!=key:
		song.stop()
		tick.stop()
		key=want
		period=0.
		if key!="":
			song.stream=Bench.render(key)
			loop_track(song)
	if key=="": return
	song.volume_db=(-17. if key=="radio" else -10.)-absf(s.feet.x-524.)*.016-absf(s.level-1.)*4.
	if key=="choir":
		period+=delta
		if period>=t.PERIOD:
			period-=t.PERIOD
			tick.volume_db=song.volume_db+3.
			tick.play()
			if g.panel.captions and not g.panel.visible: g.toast("唱片转过第四圈，轻轻响了一声。")
