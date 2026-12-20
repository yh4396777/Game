extends SceneTree
## Supports --headless and the regular renderer with --audio-driver Dummy.
const Session = preload("res://core/session.gd")
const Sound = preload("res://world/sound.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	_test.call_deferred()

func _check(ok: bool, title: String) -> void:
	if ok: passed+=1
	else:
		failed+=1
		push_error(title)

func _test() -> void:
	var audio := Sound.new()
	root.add_child(audio)
	audio.set_process(false)
	if not _sequence(audio): _check(false,"sequence did not finish")
	audio.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	print("Sound checks: %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))

func _sequence(audio) -> bool:
	var s := Session.new()
	s.start(2)
	var score = audio.score
	var map := {"stair":0,"quiet":false,"player":{"position":s.feet}}
	_check(is_equal_approx(score.BAR*24.0,80.0),"72 bpm transport")
	audio.title_mode(true)
	audio.title_mode(true)
	audio.scene(false,false)
	audio.cue("bell")
	audio.tune(936)
	audio.exposure(.4)
	map.stair=-1
	audio.sync(s,map,"title")
	audio._process(180.)
	_check(score.scene=="" and score.time==0. and not score._morning,"title consumes no morning music")
	_check(audio._last.is_empty() and audio._radio_target<0.,"no events through title")
	_check(audio._players.rain.volume_linear>.7 and audio._players.air.volume_linear<.5,"outdoor rain over distant room")
	audio.suspend(true)
	_check(audio._paused,"title respects backgrounding")
	audio.suspend(false)
	map.stair=0
	audio.title_mode(false)
	audio.sync(s,map,"")
	audio._process(.65)
	_check(audio._place=="harbor" and audio._opening==0. and score.scene=="","first bedroom narrows to room tone")
	audio.scene(false,false)
	audio.sync(s,map,"")
	_check(score.scene=="","quiet upstairs")
	map.stair = -1
	audio.sync(s,map,"")
	audio._process(0.12)
	_check(score.scene=="morning" and score.time>0,"first descent")
	map.stair=0
	for i in 50: audio._process(0.5)
	audio.sync(s,map,"")
	_check(score.time>20,"morning song only once")
	s.trade.open(s.day)
	audio.sync(s,map,"")
	audio.cue("bell")
	audio._process(0.12)
	_check(score.scene=="shop" and is_equal_approx(score._gain,-4.0),"bell duck")
	s.trade.start_service()
	audio.sync(s,map,"dialog")
	audio._process(0.12)
	_check(is_equal_approx(score._gain,-8.0),"one deepest duck")
	audio._process(0.9)
	_check(is_equal_approx(score._gain,-8.0),"bell ends before conversation")
	s.tao = true
	audio.sync(s,map,"more")
	audio._process(0.52)
	for i in 9: audio._process(0.5)
	audio.sync(s,map,"more")
	_check(score.scene=="question" and score.time>4,"one phrase while reading")
	audio.sync(s,map,"goods")
	audio.sync(s,map,"more")
	_check(score.scene=="shop","reopening skips phrase")
	s.market.flags.reunion = true
	audio.sync(s,map,"more")
	_check(score.scene=="reply","story answer only after reunion")
	audio.title_mode(true)
	audio.reset_session()
	audio.scene(false,false)
	audio.sync(s,map,"load")
	_check(audio._place=="title" and score.scene=="","loading under title keeps ambience")
	audio.title_mode(false)
	audio.sync(s,map,"more")
	_check(score.scene=="shop" and audio._last.is_empty(),"reload skips previous answer and sale")
	for i in s.trade.queue.size(): s.trade.dismiss(s.day)
	audio.sync(s,map,"")
	_check(score.scene=="yard","after closing")
	s.day.wait_until(18)
	s.enter()
	audio.title_mode(true)
	audio.scene(true,true)
	audio._process(60.)
	_check(audio._place=="title" and score.scene=="","preloaded raid stays quiet")
	audio.title_mode(false)
	_check(audio._place=="rain","return directly to the street")
	audio.sync(s,map,"")
	audio._process(0.5)
	audio._process(1.5)
	_check(score.scene=="night" and is_equal_approx(score.time,1.5),"night phase")
	audio.sync(s,map,"pack")
	audio._process(6.0)
	_check(score.held and is_equal_approx(score.time,1.5),"pack holds time")
	audio.sync(s,map,"")
	audio.suspend(true)
	audio._process(6.0)
	_check(is_equal_approx(score.time,1.5),"focus freezes time")
	audio.suspend(false)
	audio.tune(884)
	_check(audio._radio_target==0.0,"weak radio")
	audio.tune(936)
	audio._process(0.5)
	_check(audio._strength==1.0,"tuned signal")
	audio.radio(-1)
	_check(audio._radio_target<0,"receiver off")
	for key in ["dial","unlock","trunk","paper","coin"]: audio.cue(key)
	s.run.remaining = 59.0
	audio.sync(s,map,"")
	_check(score._duck.has("limit"),"warning on threshold")
	audio._process(0.6)
	audio.sync(s,map,"")
	_check(not score._duck.has("limit"),"no repeated timeout")
	s.run.escaped = true
	s.finish(true)
	audio.scene(false,true)
	audio.sync(s,map,"")
	_check(score.scene=="safe","return")
	audio.title_mode(true)
	audio.reset_session()
	var lower := Session.new()
	lower.start(3)
	lower.level=1
	lower.feet=Vector2(524,615)
	audio.scene(false,false)
	audio.title_mode(false)
	audio.sync(lower,map,"")
	audio._process(.3)
	audio.sync(lower,map,"")
	_check(score.scene=="" and score._morning,"lower-floor resume skips the descent")
	for i in audio.levels.size(): audio.volume(i,0)
	audio.reset_session()
	audio.sync(s,map,"")
	for i in audio.levels.size():
		_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(audio.BUSES[i])),"mute survives switch")
	for key in score.KEYS:
		var samples: PackedFloat32Array = score._voice(key,audio.RATE)
		var peak := 0.0
		for sample in samples: peak = maxf(peak,absf(sample))
		_check(peak>0.01 and peak<0.3 and absf(samples[-1])<0.001,"sample envelope "+key)
	return true
