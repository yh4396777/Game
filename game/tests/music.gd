extends SceneTree
## Run --headless for the accelerated transport audit. With a video driver and
## --audio-driver Dummy it also records the final bus without touching a device.
const Session = preload("res://core/session.gd")
const Sound = preload("res://world/sound.gd")
var mix := Sound.new()
var s := Session.new()
var m := {"stair":0,"quiet":false,"player":{"position":Vector2(520,615)}}
var score = mix.score
var notes := []
var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if ok: passed+=1
	else:
		failed+=1
		push_error(why)

func _record(key: String, pitch: int, _level: float) -> void:
	notes.append([score.scene,score.round_id,score.time,key,pitch])

func _advance(seconds: float) -> void:
	for i in roundi(seconds*60): mix._process(1./60.)

func _count(key: String) -> int:
	var count := 0
	for n in notes:
		if n[3]==key: count+=1
	return count

func run() -> void:
	root.add_child(mix)
	mix.set_process(false)
	score.struck.connect(_record)
	if mix._headless: _audit()
	else: await _capture()
	mix.queue_free()
	await process_frame
	await create_timer(.3).timeout
	print("Music checks: %d passed, %d failed" % [passed,failed])
	quit(1 if failed else 0)

func _audit() -> void:
	s.start(2)
	mix.scene(false,false)
	mix.sync(s,m,"")
	m.stair=-1
	mix.sync(s,m,"")
	_advance(22.)
	m.stair=0
	mix.sync(s,m,"")
	_check(notes[-1][2]<20. and _count("felt")>0 and _count("box")==6 and _count("reed")==3,"晨间乐器及留白")
	s.trade.open(s.day)
	mix.sync(s,m,"")
	_check(mix._last.has("latch"),"开锁声")
	s.trade.patience=14.5
	mix.sync(s,m,"")
	_check(mix._last.has("patience"),"15 秒提醒")
	s.trade.start_service()
	mix.sync(s,m,"dialog")
	_check(mix._last.has("bottle"),"瓶底落桌")
	_advance(2.)
	var phase: float = score.time
	s.tao=true
	mix.sync(s,m,"more")
	notes.clear()
	_advance(120.)
	_check(notes.map(func(n):return n[4])==[62,65,64],"停留两分钟只听一次问句")
	mix.sync(s,m,"goods")
	_check(is_equal_approx(score.time,phase),"原营业小节接续")
	s.trade.dismiss(s.day)
	mix.sync(s,m,"")
	notes.clear()
	var gaps := []
	var started := []
	var last_slot := 0
	for tick in 36000:
		mix._process(1./60.)
		if score._wait>0. and score.round_id>last_slot:
			last_slot=score.round_id
			gaps.append(score._wait)
		if not started.has(score.round_id) and score._wait==0.:
			started.append(score.round_id)
	_check(gaps.size()>=6 and gaps.min()>=25. and gaps.max()<=50.,"营业 600 秒间奏")
	_check(_count("brush")>0 and _count("pluck")>0,"连续来客刷奏")
	print("SHOP 600 s · ",started.size()," variations · rests ",gaps)
	for i in s.trade.queue.size(): s.trade.dismiss(s.day)
	s.level=1
	s.feet.x=1430
	s.industry.fields[0]={"water":{}}
	mix.sync(s,m,"")
	_check(mix._work=="","缺水地块无滴水")
	s.industry.fields[0].water={"id":"irrigation"}
	mix.sync(s,m,"")
	notes.clear()
	_advance(29.)
	_check(mix._last.has("drip") and _count("nylon")>0 and score._wait>45.,"后院声源及间隔")
	s.industry.jobs={"brewery":[{"due":2}]}
	mix.sync(s,m,"")
	s.industry.jobs.clear()
	s.day.day=2
	mix.sync(s,m,"")
	mix.cue("bell")
	_advance(.5)
	_check(not mix._last.has("ready"),"完工声避让门铃")
	_advance(.35)
	_check(mix._last.has("ready") and mix._announce<=0.,"同批只合并提示一次")
	s.day.wait_until(18)
	s.enter()
	mix.scene(true,true)
	mix.sync(s,m,"")
	_advance(.35)
	notes.clear()
	for zone in ["apartment","ferry","depot","street","pier","street"]:
		s.harbor.area=zone
		mix.sync(s,m,"")
		if zone=="ferry":
			var held_at: float=score.time
			for page in ["echo","inspect","pack"]:
				mix.sync(s,m,page)
				_advance(.64)
				_check(is_equal_approx(score.time,held_at),"同步暂停 "+page)
			mix.sync(s,m,"radio")
		for tick in 4800:
			s.run.remaining-=1./60.
			if tick%30==0: mix.sync(s,m,"")
			mix._process(1./60.)
	_check(_count("guitar")==54,"夜探六轮仅三段旋律")
	for zone in ["pipe","plate","rope","wire"]:
		_check(mix._last.has(zone),"换房音色 "+zone)
	_check(score.urgent and _count("drum") in [17,18,19],"最后一分钟稀脉冲")
	_check(score.round_id>=5,"夜探八分钟运输时钟")
	print("NIGHT 480 s · ",_count("guitar")," guitar notes · ",_count("drum")," pressure pulses")
	s.run.escaped=true
	s.finish(true)
	mix.scene(false,true)
	mix.sync(s,m,"")
	notes.clear()
	_advance(7.)
	_check(mix._last.has("keys") and _count("wood")==4 and _count("reed")==0,"成功不提前补答句")
	s.market.flags.canteen=true
	mix.sync(s,m,"market")
	_check(mix._last.has("lid"),"食堂盒盖")
	s.market.flags.reunion=true
	mix.sync(s,m,"supper")
	notes.clear()
	_advance(8.)
	_check(mix._last.has("enamel") and notes.map(func(n):return n[4])==[62,65,64,57],"搪瓷与答句")
	_check(absf(notes[-1][2]-5.)<.03,"簧片在第二小节第三拍回答")
	mix.reset_session()
	mix.sync(s,m,"supper")
	_check(mix._last.is_empty() and score.scene=="","读档免重演")
	s.day.raid="away"
	mix.sync(s,m,"")
	s.run.escaped=false
	s.finish(false)
	mix.sync(s,m,"")
	notes.clear()
	_advance(4.)
	_check(mix._last.has("wet") and _count("felt")==2 and _count("reed")==0,"失败先湿鞋再低音")

func _capture() -> void:
	var tap := AudioEffectCapture.new()
	tap.buffer_length=18.
	AudioServer.add_bus_effect(0,tap)
	s.start(2)
	mix.scene(false,false)
	mix.sync(s,m,"")
	m.stair=-1
	mix.sync(s,m,"")
	mix.set_process(true)
	await create_timer(2.25).timeout
	s.trade.open(s.day)
	mix.sync(s,m,"")
	mix.cue("bell")
	mix.cue("paper")
	mix.cue("build")
	mix.exposure(.85)
	await create_timer(.76).timeout
	s.trade.start_service()
	mix.sync(s,m,"dialog")
	s.tao=true
	mix.sync(s,m,"more")
	await create_timer(4.).timeout
	mix.cue("coin")
	mix.cue("register")
	await create_timer(.45).timeout
	s.market.flags.reunion=true
	mix.sync(s,m,"supper")
	await create_timer(7.3).timeout
	var pcm := tap.get_buffer(tap.get_frames_available())
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	var peak := 0.
	var mono := PackedFloat32Array()
	mono.resize(pcm.size())
	for i in pcm.size():
		peak=maxf(peak,maxf(absf(pcm[i].x),absf(pcm[i].y)))
		mono[i]=(pcm[i].x+pcm[i].y)*.5
	var dir := ProjectSettings.globalize_path("res://../build/music-review/")
	DirAccess.make_dir_recursive_absolute(dir)
	var wav:=mix._pcm(mono,false)
	wav.mix_rate=int(AudioServer.get_mix_rate())
	_check(wav.save_to_wav(dir+"counter.wav")==OK,"写入复查文件")
	_check(tap.get_discarded_frames()==0 and peak>.001 and peak<.708,"总线无丢帧并预留三分贝")
	print("AUDIO ",wav.get_length()," s · peak ",linear_to_db(peak)," dBFS")
