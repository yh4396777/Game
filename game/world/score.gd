extends RefCounted
## A common bar reference for the score. The clock is musical time, not
## world time. Muting leaves phase intact. If a pack does not stop a
## patrol, it must not stop the approaching footfalls or musical pulse.
const BEAT := 60.0 / 72.0
const BAR := 4.0 * BEAT
signal struck(key: String,pitch: int,level: float)
const SCENES := {
	"quay":[4,-3.], "sign":[2,-2.],
	"dusk":[6,-4.],
	"morning":[6,-2.0], "shop":[16,0.0], "yard":[8,-3.0], "night":[24,-4.0],
	"question":[1,-2.0], "reply":[2,-2.0], "safe":[1.5,-2.0], "lost":[0.9,-5.0]
}
const ROOTS := [38,41,36,43,38,46,41,36]
const PIANO := [62,69,65,67,60,64,62,57]
const KEYS := {"felt":62,"bow":38,"pluck":57,"drum":36,"reed":57,"nylon":55,
	"guitar":62,"box":48,"brush":60,"wood":60}
var scene := ""
var time := 0.0
var round_id := 0
var held := false
var danger := false
var urgent := false
var radio := false
var talking := false
var _room := ""
var _tick := -1
var _wait := 0.0
var _gain := 0.0
var _tension := 0.0
var _last_day := -1
var _last_raid := ""
var _last_patience := -1.0
var _last_timer := -1.0
var _last_shop := ""
var _last_query := false
var _reunion := false
var _morning := false
var _duck := {}
var _parts: Array[AudioStreamPlayer] = []
var _bank := {}
var _index := 0
var _session_id := 0
var _hold_line := 0.0
var _crowd := 0.0
var _length := 0
var _quiet_shop := false
var _canteen := false
var _resume := {}
var _tension_release := 0.0
var _answer_page := ""
var _last_stage:=""
var _well:=false
var _day_step:=0
var _sound
var _tempo:=1.
var _harbor:=false

func setup(audio) -> void:
	_sound = weakref(audio)
	if audio._headless: return
	for key in KEYS:
		_bank[key] = audio._pcm(_voice(key,audio.RATE),false)
	for i in 12:
		var player := AudioStreamPlayer.new()
		player.bus = audio.BUSES[3]
		audio.add_child(player)
		_parts.append(player)

func stop() -> void:
	for player in _parts:
		player.stop()
		player.stream = null
	_parts.clear()
	_bank.clear()

func reset_session() -> void:
	for player in _parts: player.stop()
	_session_id = 0
	_tension = 0.0
	_gain = 0.0
	held = false
	_hold_line=0.
	_tension_release=0.
	_resume.clear()
	_duck.clear()
	_play("")

func suspend(pause: bool) -> void:
	for p in _parts:
		p.stream_paused = pause or held

func _voice(key: String, hz: int) -> PackedFloat32Array:
	# One short, locally synthesized sample per instrument. Resampling each
	# note is cheaper than generating audio on a frame containing an action.
	var hz0 := 440.0 * pow(2.0,(KEYS[key]-69.0)/12.0)
	var len := {"felt":2.7,"bow":4.7,"pluck":2.1,"drum":0.56,"reed":2.65,
		"nylon":2.55,"guitar":3.1,"box":.41,"brush":.29,"wood":.95}
	var attack := {"felt":0.009,"bow":0.53,"pluck":0.006,"drum":0.008,"reed":0.18,
		"nylon":.011,"guitar":.037,"box":.003,"brush":.02,"wood":.004}
	var rng := RandomNumberGenerator.new()
	rng.seed=83002
	var grain := 0.0
	var samples := PackedFloat32Array()
	samples.resize(roundi(len[key]*hz))
	for i in samples.size():
		var t := float(i)/hz
		var phase := TAU*hz0*t
		var soft := smoothstep(0.0,attack[key],t)*smoothstep(0.0,0.28,len[key]-t)
		var body := 0.0
		match key:
			"felt":
				body = exp(-t*1.5)*(sin(phase)*0.62+sin(phase*1.002)*0.25+
						exp(-t*2.)*(sin(phase*2.005)*.31+sin(phase*3.008)*.21+sin(phase*5.025)*.08))
				body+=rng.randf_range(-.045,.045)*exp(-t*58.)
			"bow","reed":
				var v := phase+0.058*sin(TAU*4.8*t)
				body = (0.81*sin(v)+0.24*sin(2*v)+0.09*sin(3*v))*exp(-0.21*t)
				if key=="reed": body *= smoothstep(0.0,0.8,1.88-t)
			"pluck":
				body = exp(-t*2.0)*(sin(phase)+0.21*sin(phase*2.0)+0.22*sin(phase*3.006)*exp(-t*6.0))
			"drum":
				body = sin(phase + 7.0*(1.0-exp(-31.0*t)))*exp(-t*10.0)
			"nylon":
				body = exp(-t*1.67)*(sin(phase)*.69+sin(phase*1.996)*.3+sin(phase*3.01)*.19)
			"guitar":
				body = exp(-t*1.21)*(sin(phase+.04*sin(TAU*4.*t))*.74+sin(phase*2.004)*.32)
				body+=exp(-t*5.)*(.24*sin(phase*3.01)+.15*sin(phase*4.03)+rng.randf_range(-.016,.016))
				if t>.34: body+=.23*samples[i-roundi(.34*hz)]/.14
			"box","brush":
				var grain_next:=rng.randf_range(-1.,1.)
				grain=lerpf(grain,grain_next,.52)
				body=(grain_next-grain)*.75*exp(-t*5.)
				if key=="box": body=exp(-t*26.)*(grain*.65+sin(phase)*.63+sin(phase*1.41)*.32)
			"wood":
				body=exp(-t*4.45)*(sin(phase)*.8+sin(phase*3.98)*.24+sin(phase*7.27)*.11)
		samples[i] = body*soft*0.14
	return samples

func _note(key: String, pitch: int, level: float) -> void:
	if level<=0: return
	struck.emit(key,pitch,level)
	if _parts.is_empty(): return
	var player := _parts[_index]
	_index = (_index+1)%_parts.size()
	if player.has_meta(&"out"): player.remove_meta(&"out")
	player.stream = _bank[key]
	player.pitch_scale = pow(2.0,(pitch-KEYS[key])/12.0)
	player.volume_db = _gain+linear_to_db(level)
	player.set_meta(&"level",linear_to_db(level))
	player.set_meta(&"key",key)
	player.play()

func _play(next: String, gap := 0.0) -> void:
	if next==scene: return
	if scene=="shop" and next=="question":
		_resume={"time":time,"step":_tick,"rest":_wait,"round":round_id}
	elif scene!="question": _resume.clear()
	var release := .60 if scene=="morning" else (.30 if scene in ["question","reply"] else .43)
	scene = next
	# 晨间留出呼吸，落闸后放慢。街上不重新起拍，遇险只改变同一只鼓的密度。
	_tempo={"morning":.80,"shop":1.09,"yard":.91,"dusk":.73,"night":.88}.get(scene,1.) if _harbor else 1.
	round_id = 0
	_wait = gap
	time = 0.0
	_tick = -1
	if scene=="shop" and not _resume.is_empty():
		time=_resume.time
		_tick=_resume.step
		_wait=maxf(.3,_resume.rest)
		round_id=_resume.round
		_resume.clear()
	# A silent room must not cost five seconds of the next melody.
	_gain=SCENES[scene][1] if scene!="" else -60.
	for player in _parts:
		if player.playing: player.set_meta(&"out",54./release)

func duck(event: String, db: float, seconds: float) -> void:
	_duck[event] = [db,seconds]

func sync(audio, s, map, page: String) -> void:
	var day = s.day
	var away: bool = s.away()
	_harbor=s.flow.modern
	if _session_id != s.get_instance_id() or _last_day != day.day:
		_session_id = s.get_instance_id()
		_last_day = day.day
		_last_stage=s.flow.stage
		_well=s.flow.flags.has("lost")
		_day_step=(day.day-1)*3%ROOTS.size() if s.flow.modern else 0
		_last_shop = day.shop
		_last_raid = day.raid
		_last_query = s.tao
		_reunion = s.market.flags.get("reunion",false)
		_canteen=s.market.flags.get("canteen",false)
		_crowd=0.
		_length=s.trade.queue.size()
		_hold_line=0.
		_tension=0.
		_tension_release=0.
		_last_timer = s.run.remaining
		_last_patience = s.trade.patience
		_morning = false
		_duck.clear()
		_play("")
	var freeze:bool = away and (page in ["inspect","echo"] or (page=="pack" and not s.run.untimed))
	if held!=freeze:
		held = freeze
		suspend(false)
	talking = page in ["dialog","talk","more","supper","listening","field_talk","street_talk","stall_talk","baker"]
	if talking: _hold_line=.3
	radio = audio._radio_target >= 0
	urgent = away and not s.run.untimed and s.run.remaining <= 60
	danger = false
	if away and not map.stair:
		for actor in s.run.patrols:
			if not actor.gone and actor.floor==s.level and actor.state in ["alert","rush"]:
				danger=true
				break
	if _length>s.trade.queue.size() and day.shop=="open": _crowd=8.
	_length=s.trade.queue.size()
	_quiet_shop=day.shop=="open" and (_length==0 or s.trade.patience<=0)
	if map is Node and day.shop=="open" and map.closeup.departing(): _quiet_shop=true
	if not _canteen and s.market.flags.get("canteen",false): audio.cue("lid")
	if s.flow.stage=="walk":
		# The first walk is a daylight errand. Once the glasses fall into
		# the well the street is allowed to carry the scene on its own.
		if s.flow.flags.has("lost"):
			if not _well:
				var clip=map.building.opening if map is Node else null
				if not clip or clip.scene!="well" or clip.seconds>=clip.SPLASH:
					audio.cue("well")
					_well=true
			_play("")
		elif _last_stage=="intro": _play("quay",.45)
	elif s.flow.stage=="setup":
		_play("")
	elif s.flow.stage=="ready":
		if _last_stage=="setup": _play("sign",.38)
	elif away:
		_room = s.harbor.area
		_play("night",0.35)
		if not held and not s.run.untimed:
			for boundary in [60,15]:
				if _last_timer>boundary and s.run.remaining<=boundary:
					audio.cue("limit")
					break
	elif _last_raid=="away" and day.raid=="returned":
		_play("safe" if s.run.escaped else "lost",0.45)
	elif s.market.flags.get("reunion",false) and not _reunion:
		audio.cue("enamel")
		_answer_page=page
		_play("reply",0.42)
	elif scene=="reply" and page==_answer_page and time<2*BAR:
		pass
	elif day.shop=="open":
		if _last_shop=="fresh": audio.cue("latch")
		if not s.trade.serving and _last_patience>15.0 and s.trade.patience<=15:
			audio.cue("patience")
		if s.tao and not _last_query:
			_play("question",0.42)
		elif not (scene=="question" and talking):
			_play("shop",0.8)
	elif day.shop=="fresh" and not _morning and (s.level<3 or map.stair<0):
		_morning = true
		_play("morning")
	elif _harbor and _last_shop=="open" and day.shop=="closed":
		_play("dusk",1.15)
	elif scene=="dusk" and time<SCENES.dusk[0]*BAR:
		pass
	elif day.hour<18 and day.shop in ["closed","missed"]:
		_play("yard",1.6)
	elif day.hour>=18 and scene not in ["safe","lost"]:
		_play("")
	_last_shop = day.shop
	_last_stage=s.flow.stage
	_last_raid = day.raid
	_last_query = s.tao
	_reunion = s.market.flags.get("reunion",false)
	_canteen=s.market.flags.get("canteen",false)
	_last_patience = s.trade.patience
	_last_timer = s.run.remaining

func advance(delta: float) -> void:
	if held: return
	_hold_line=maxf(_hold_line-delta,0.)
	_crowd=maxf(_crowd-delta,0.)
	var atten := -8.0 if (talking or _hold_line>0) and scene not in ["question","reply"] else 0.0
	for event in _duck.keys():
		var env: Array = _duck[event]
		env[1] -= delta
		if env[1]<=0.0: _duck.erase(event)
		else: atten = minf(atten,env[0])
	if radio: atten = -52.0
	if scene=="shop" and _quiet_shop: atten=-54.
	var goal: float = SCENES[scene][1]+atten if scene!="" else -60.0
	_gain = move_toward(_gain,goal,delta*(84 if _gain>goal else (42 if goal-_gain>9. else 10)))
	var stress := danger or urgent
	if stress:
		_tension=move_toward(_tension,1.,delta*(4. if _tension_release>0. else 1.6))
		_tension_release=3.
	else:
		_tension_release=maxf(_tension_release-delta,0.)
		_tension=move_toward(_tension,0.,delta*.5)
	for p in _parts:
		if not p.playing: continue
		if p.has_meta(&"out"):
			p.volume_db -= delta*float(p.get_meta(&"out"))
			if p.volume_db < -57:
				p.stop()
				p.remove_meta(&"out")
		else:
			p.volume_db = _gain + p.get_meta(&"level",0.0)
			if scene=="shop" and talking and p.get_meta(&"key")=="brush": p.stop()
	if scene=="": return
	if _wait>0:
		_wait = maxf(0.0,_wait-delta)
		return
	time += delta*_tempo
	if time >= SCENES[scene][0]*BAR:
		if scene not in ["shop","yard","night"]:
			if _tick!=-2:
				for p in _parts:
					if p.playing: p.set_meta(&"out",180.)
				_tick=-2
			return
		round_id += 1
		time -= SCENES[scene][0]*BAR
		_tick = -1
		if scene=="shop": _wait=27+round_id*7%21
		if scene=="yard": _wait=47+round_id*13%41
		if _wait>0: return
	var step := floori(time*2/BEAT)
	if step==_tick: return
	# Keep the pickup even if the first frame was late.
	_tick=0 if _tick==-1 else step
	_play_step(_tick)

func _play_step(step: int) -> void:
	var bar := step >> 3
	var half := step%8
	var index := (bar+round_id*3+_day_step)%ROOTS.size()
	var root: int = ROOTS[index]
	match scene:
		"quay":
			if half==0: _note("bow",[38,36,34,38][bar],.19)
			if step in [2,5,11,16,20,27]:
				_note("guitar",{2:57,5:62,11:60,16:53,20:55,27:57}[step],.34)
		"sign":
			if step==0: _note("nylon",50,.38)
			if step in [1,4,7,8]: _note("felt",{1:57,4:62,7:64,8:65}[step],.38)
			if step==8: _note("reed",57,.16)
		"question","reply":
			if step in [0,2,4]: _note("felt",[62,65,64][step>>1],0.71)
			if step==12 and scene=="reply": _note("reed",57,0.38)
		"dusk":
			if half==0: _note("bow",[38,41,36,33,36,38][bar],.15)
			if step in [2,7,12,20,23,33,37] and not talking:
				_note("felt",{2:65,7:64,12:60,20:55,23:57,33:52,37:50}[step],.27)
			if step in [9,24,39]: _note("guitar",{9:57,24:52,39:57}[step],.17)
		"morning","yard","shop":
			if scene=="shop" and _quiet_shop: return
			if _harbor and scene=="shop":
				if half==0: _note("pluck",root,.54)
				if talking: return
				if half==5 and bar%3!=1: _note("pluck",root+7,.28)
				if half in [2,6]: _note("brush",56+index,.19 if half==2 else .11)
				if half==3 and bar%2==0:
					_note("felt",root+19,.21)
					_note("felt",root+24,.12)
				if half==7 and _crowd>0.: _note("wood",51,.14)
				return
			if half==0: _note("bow",root,0.2 if scene=="shop" else 0.16)
			if not talking and (half==2 or (half==5 and bar%3==0)):
				_note({"morning":"felt","yard":"nylon","shop":"pluck"}[scene],PIANO[index]-(7 if half==5 else 0),0.35)
			if scene=="morning":
				if half==4: _note("box",46,.16)
				if half==0 and bar%2==1: _note("reed",root+19,.085)
			if scene=="shop" and not talking and _crowd>0. and half in [1,5,7]: _note("brush",63,.23)
			if half==6 and bar%2: _note("pluck",root+12,0.22)
		"night":
			# Three synchronous parts, all use this same 24-bar grid.
			if half==0: _note("bow",root,0.26-0.11*_tension)
			if round_id%2==0 and bar<6 and half in [0,1,4] and not (_harbor and danger):
				_note("guitar",root+[24,31,29][[0,1,4].find(half)],0.25)
			if bar%4==2 and half==6 and _sound.get_ref()!=null:
				_sound.get_ref().cue({"apartment":"pipe","ferry":"plate","depot":"rope","pier":"rope","factory":"pipe","subway":"plate"}.get(_room,"wire"))
			if half==0 or (half==4 and not urgent): _note("drum",38,0.46*_tension)
			if _harbor and danger and half in [[2,5,7],[1,3,6],[2,6],[3,5,7]][bar%4]:
				_note("drum",31+index,.31*_tension)
				if half>4: _note("box",36+bar%3,.13*_tension)
		"safe":
			if step==0 and _sound.get_ref()!=null: _sound.get_ref().cue("keys")
			if step in [0,1,4,8]: _note("wood",{0:50,1:57,4:62,8:65}[step],0.53)
		"lost":
			if step==0 and _sound.get_ref()!=null: _sound.get_ref().cue("wet")
			if step in [1,3]: _note("felt",50 if step==1 else 45,0.58)
