extends Node
## 环境、事件、界面分组。交互部件各自发声，前一声的尾音可以自然结束。
const SearchSound=preload("res://world/search_sound.gd")

# Keep the three original indices stable for existing settings.
const BUSES := [&"HarborAmbience", &"HarborEvents", &"HarborUI", &"HarborMusic", &"HarborMotion", &"HarborDialogue"]
const LABELS := ["环境","关键事件","界面","音乐","动作","对白"]
const ROUTE := {"rub":2,"fold":2,"tick":2,"clip":2,"hawser":2,"ceramic":2,"tray":2,"leaf":2,"air":0,"rain":0,"click":2,"sole":4,"insert":4,"paper":4,"tune":4,
	"open_crate":4,"open_parcel":4,"open_locker":4,"open_safe":4,"open_bin":4,"open_manhole":4,
	"open_fridge":4,"open_net":4,"open_cupboard":4,"rummage":4,"clockwork":4,"beacon_wick":4,"needle":4,
	"find_plain":2,"find_green":2,"find_blue":2,"find_purple":2,"find_gold":2,"find_red":2,
	"impact":4,"muffled":4,"echo_hit":4,"puff":4,"skid":4,"glass":4,"well":4,
	"latch":4,"dial":4,"static":4,"beacon":5,"pipe":0,"plate":0,"rope":0,"wire":0,
	"basin":0,"drip":0,"ratchet":0,"bottle":4,"coin":4,"lid":4,"enamel":4,"keys":4,"wet":4,"register":4}
const RATE := 12000
const TRIM := {
	"keys":-10.,"wet":-6.,"well":-6.,"warn":-3.,"skid":-6.,"impact":-5.,"knock":-4.,
	"shutter":-4.,"bottle":-4.,"latch":-8.,"enamel":-6.,"glass":-1.,"bell":-2.,
	"coin":-4.,"lid":-3.,"paper":-5.,"trunk":-5.,"tune":-3.,"dial":-3.
}
# Delay, main frequency, decay time and strike level.
const NOTES := {
	"shift_gong":[[0,218,.026,.090],[.012,1334,.08,.032],[.01,516,.263,.105]],
	"stand_mic":[[0,132,.024,.165],[.006,523,.044,.055],[.122,121,.027,.135],[.132,342,.052,.039]],
	"service_gong":[[0,180,.014,.074],[.011,2223,.12,.042],[.01,1092,.328,.068]],
	"basin":[[0,1180,.035,.031,.09],[.013,675,.046,.073,.026],[.031,1791,.015,.127,.011]],
	"bell": [[0.14, 733, 0.115, 0.107], [0.28, 980, 0.082, 0.073]],
	"patience": [[0, 624, 0.06, 0.16]],
	"limit": [[0, 713, 0.054, 0.15], [0.14, 535, 0.048, 0.13]],
	"click": [[0.00, 390, 0.014, 0.09]],
	"build": [[0.00, 156, 0.048, 0.18], [0.11, 261, 0.060, 0.16]],
	"ready": [[0.,318,.05,.11], [.115,473,.062,.088]],
	"warn": [[0.00, 440, 0.08, 0.20], [0.15, 294, 0.12, 0.19]]
}

# 触碰时刻、共振频率、振幅、衰减秒数、摩擦力度。纸张的几次脆响没有金属泛音。
const CONTACTS := {
	# 从纸签轻碰、玻璃脆响到有余振的黄铜印章。仅在认出实物后触发。
	"find_plain":[[0,371,.035,.022,.056]],
	"find_green":[[0,528,.037,.051,.035],[.044,864,.017,.05,.021]],
	"find_blue":[[0,994,.045,.087,.033],[.007,2031,.016,.114,.01]],
	"find_purple":[[0,345,.042,.068,.058],[.08,1282,.04,.16,.026],[.084,1988,.013,.142,.01]],
	"find_gold":[[0,663,.055,.153,.032],[.018,1451,.016,.17,.02],[.104,1772,.033,.21,.01]],
	"find_red":[[0,111,.09,.173,.088],[.053,276,.067,.201,.04],[.138,813,.051,.31,.032],[.141,1698,.022,.32,.02],[.164,2250,.018,.21,.01]],
	"clockwork":[[0,819,.042,.024,.13],[.044,283,.028,.031,.05],[.48,515,.039,.03,.097],[.992,814,.036,.021,.096]],
	"beacon_wick":[[0,710,.048,.05,.079],[.11,113,.03,.08,.08],[.14,0,0.,.34,.062]],
	"needle":[[0,1591,.031,.032,.058],[.074,886,.026,.03,.06],[.155,1223,.017,.066,.045],[.281,1561,.012,.09,.019]],
	"impact":[[0,121,.13,.042,.19],[.013,73,.11,.096,.13],[.087,231,.025,.046,.055]],
	"muffled":[[0,94,.059,.031,.038],[.045,0,0.,.077,.039]],
	"echo_hit":[[0,183,.085,.067,.072],[.044,232,.053,.133,.054],[.146,351,.042,.093,.03]],
	"puff":[[0,630,.036,.014,.12],[.011,172,.075,.029,.27],[.035,105,.043,.054,.075]],
	"skid":[[0,74,.058,.073,.075],[.022,0,0.,.064,.119],[.093,93,.037,.047,.062]],
	"glass":[[0,271,.031,.03,.091],[.009,1581,.025,.089,.034],[.051,1832,.013,.087,.006]],
	"well":[[.138,379,.054,.045,.14],[.155,171,.094,.08,.17],[.225,647,.043,.089,.04],[.376,178,.028,.15,.04]],
	"timber":[[0,138,.142,.05,.22],[.015,327,.056,.024,.035]],
	"rub":[[0,124,.021,.021,.084],[.023,0,0.,.036,.083],[.059,0,0.,.03,.072],[.095,0,0.,.026,.036]],
	"fold":[[0,0,0.,.016,.053],[.023,0,0.,.017,.046]],
	"tick":[[0,325,.008,.006,.039]],
	"clip":[[.107,620,.012,.013,.04],[.122,313,.014,.019,.034]],
	"hawser":[[.128,127,.017,.078,.023],[.187,107,.014,.073,.031],[.262,89,.012,.062,.014]],
	"ceramic":[[.091,803,.009,.053,.016],[.096,1254,.006,.052,.015]],
	"tray":[[.115,334,.012,.032,.025],[.123,621,.009,.054,.015]],
	"leaf":[[.124,774,.009,.014,.016],[.135,1136,.009,.029,.01]],
	"knock":[[.09,138,.125,.068,.23],[.32,131,.114,.058,.23],[.68,145,.138,.082,.26]],
	"bottle":[[0,217,.087,.054,.17],[.009,853,.03,.092,.03],[.091,158,.042,.047,.025]],
	"lid":[[0,641,.04,.062,.14],[.053,1126,.047,.066,.084],[.104,461,.062,.054,.045]],
	"enamel":[[0,152,.09,.068,.21],[.008,794,.07,.078,.08],[.031,1440,.036,.106,.018]],
	"keys":[[0,1120,.062,.116,.16],[.029,1793,.048,.105,.095],[.122,1283,.058,.103,.05]],
	"wet":[[0,91,.104,.086,.21],[.041,131,.057,.068,.35],[.134,172,.032,.059,.19]],
	"drip":[[0,735,.048,.041,.015],[.019,977,.051,.084,.023]],
	"ratchet":[[0,113,.069,.087,.15],[.093,521,.033,.028,.21],[.164,412,.046,.037,.12]],
	"pipe":[[0,195,.086,.29,.09],[.137,421,.031,.16,.042],[.391,181,.052,.37,.07]],
	"plate":[[0,865,.064,.107,.08],[.016,1335,.053,.129,.09],[.13,956,.053,.12,.05]],
	"wire":[[0,97,.064,.49,.032],[.1,199,.032,.42,.02]],
	"rope":[[0,145,.027,.17,.079],[.064,135,.034,.16,.097],[.13,111,.047,.44,.14],
		[.209,95,.037,.54,.063],[.381,117,.018,.52,.029]],
	"register": [[0,173,.115,.038,.23],[.046,497,.037,.018,.12],
		[.082,1268,.039,.161,.03],[.17,121,.068,.042,.14]],
	"coin": [[0, 463, 0.046, 0.025, 0.30],[0.068, 806, 0.043, 0.027, 0.19],
		[0.096, 1248, 0.013, 0.022, 0.15]],
	"dial": [[0, 528, 0.078, 0.013, 0.16],[0.035, 735, 0.046, 0.017, 0.14]],
	"trunk": [[0, 186, 0.172, 0.047, 0.23],[0.056, 420, 0.109, 0.037, 0.14],
		[0.151, 145, 0.099, 0.071, 0.20],[0.18, 306, 0.042, 0.116, 0.16],
		[0.319, 88, 0.177, 0.092, 0.24]],
	"insert": [[0.0, 946, 0.046, 0.027, 0.18], [0.043, 1450, 0.029, 0.019, 0.11],
		[0.078, 1150, 0.034, 0.016, 0.12], [0.122, 465, 0.082, 0.031, 0.11]],
	"unlock": [[0.0, 313, 0.042, 0.039, 0.18], [0.087, 528, 0.047, 0.02, 0.08],
		[0.141, 237, 0.116, 0.039, 0.20], [0.156, 826, 0.031, 0.025, 0.12]],
	"latch": [[0.0, 662, 0.068, 0.037, 0.15], [0.070, 165, 0.138, 0.053, 0.18],
		[0.083, 330, 0.045, 0.029, 0.12]],
	"paper": [[0.0, 0, 0.0, 0.030, 0.18], [0.053, 0, 0.0, 0.021, 0.15],
		[0.123, 0, 0.0, 0.065, 0.24], [0.150, 0, 0.0, 0.022, 0.19],
		[0.228, 0, 0.0, 0.039, 0.16], [0.279, 0, 0.0, 0.027, 0.09]],
	"tune": [[0.0, 382, 0.058, 0.019, 0.13], [0.016, 931, 0.027, 0.011, 0.10],
		[0.064, 504, 0.037, 0.051, 0.025]]
}

var levels := [0.45, 0.75, 0.65, 0.56, 0.71, 0.80]
var awning:=preload("res://world/awning.gd").new()
var doorway:=preload("res://world/doorway.gd").new()
var score := preload("res://world/score.gd").new()
var _players := {}
var _cache := {}
var _last := {}
var _last_turn := -1000
var _last_focus := -1000
var _tail := ""
var _place := ""
var _paused := false
var _opening := 0.0
var _target := 0.0
var _left := false
var _radio_target := -1.0
var _counter_radio := false
var _program:=preload("res://world/bench_audio.gd").new()
var _strength := 0.0
var _headless := false
var _roof := 1.
var _weather := 1.
var _ground := ""
var _prior_day := 0
var _due := -1
var _made := false
var _announce := 0.
var _work := ""
var _work_delay := 0.
var _stocked := false
var _back := false
var _signals_held := false
var _title := false
var _destination := "harbor"
var _resume_world := false
var gantry:=preload("res://world/gantry_motor.gd").new()
var stage:=preload("res://world/harbor_mix.gd").new()
var _wind:=0.
var _rain_strength:=1.
var _completed:={}
var _pending:=0
var _occupied:=false
var _slipping:=false
var _landed:=false
var _shooting:=false
var _door_open:=false
var _work_db:=-48.
var _work_wall:=0.
var _work_side:=0.
var _session:=0
var _impacts:=-1
var _horn_wait:=19.
var _ferries:=0
var _wind_time:=0.


func _ready() -> void:
	add_child(gantry)
	add_child(_program)
	add_child(doorway)
	add_child(awning)
	_headless = DisplayServer.get_name() == "headless"
	stage.setup(BUSES)
	for index in BUSES.size():
		volume(index, levels[index])
	for key in ["air", "rain", "sole", "static", "beacon", "shutter"] + NOTES.keys() + CONTACTS.keys()+SearchSound.SAMPLES.keys():
		var player := AudioStreamPlayer.new()
		player.bus = stage.SOURCES.get(key,BUSES[ROUTE.get(key,1)])
		player.volume_db=TRIM.get(key,0.)
		if SearchSound.SAMPLES.has(key):
			player.stream=SearchSound.SAMPLES[key]
			player.volume_db=SearchSound.GAIN[key]
		if CONTACTS.has(key):
			player.max_polyphony = 2
		add_child(player)
		_players[key] = player
	if not _headless:
		var title_bass:=AudioStreamPlayer.new()
		title_bass.bus=BUSES[3]
		title_bass.stream=preload("res://art/west_lane/doorway.ogg")
		title_bass.volume_db=-12.
		_players.title_bass=title_bass
		add_child(title_bass)
		_prepare_receiver()
		_players.shutter.stream=_shutter()
		_players.bell.stream=_contact_bell()
		_players.warn.stream=_approach()
	score.setup(self)


func _exit_tree() -> void:
	doorway.clear()
	awning.stop()
	score.stop()
	for player in _players.values():
		player.stop()
		player.stream = null
	_cache.clear()

func volume(index: int, value: float) -> void:
	if index < 0 or index >= BUSES.size():
		return
	var level := clampf(value, 0.0, 1.0)
	levels[index] = level
	var bus := AudioServer.get_bus_index(BUSES[index])
	if bus >= 0:
		AudioServer.set_bus_mute(bus, level <= 0)
		AudioServer.set_bus_volume_linear(bus, level * level)


func end_run() -> void:
	doorway.clear()
	# A terminal screen cannot resume the previous encounter or a pending cue.
	reset_session()
	suspend(true)

func suspend(value: bool) -> void:
	_paused = value
	_impacts=-1
	gantry.stream_paused=value
	_program.stream_paused=value
	score.suspend(value)
	awning.stream_paused=value
	if not doorway.in_film: doorway.stream_paused=value
	for key in _players:
		if ROUTE.get(key,1)!=2: _players[key].stream_paused = value
	if value:
		_cut_paper()
		for key in SearchSound.REVEAL: _players[key].stop()
	_hold_signals(score.held or value)

func _hold_signals(value: bool) -> void:
	_signals_held=value
	for key in ["pipe","plate","rope","wire"]: _players[key].stream_paused=value

func title_mode(enabled: bool) -> void:
	# Keep the window, prologue and slot picker on the same rain loop. A
	# scene() issued while loading only chooses where this loop will recede.
	if enabled: doorway.clear()
	if enabled==_title: return
	if enabled:
		_destination=_place if _place!="" else "harbor"
		_title=true
		reset_session()
		stage.aperture(.88,0.,1.)
		_loop(_players.rain,true,1.,.82)
		_loop(_players.air,false,.87,.38)
		if not _headless: _players.title_bass.play()
	else:
		if not _headless: _players.title_bass.stop()
		_title=false
		_resume_world=true
		_opening=.82
		scene(_destination=="rain",_destination=="dusk")

func sync(s, map, page: String) -> void:
	if _paused or _title: return
	var baseline:bool=_session!=s.get_instance_id()
	_session=s.get_instance_id()
	var audible:bool=page=="" and not s.away() and s.level==1 and s.bench.playing!="" and not s.trade.serving
	if _counter_radio!=audible:
		_counter_radio=audible
		_program.stop()
		var festival:Dictionary=s.bench.festival
		if audible and festival.get("day",0)==s.day.day and festival.track!="":
			if not _headless: _program.play_test(festival.track)
		elif page!="radio": radio(1. if audible else -1.)
	score.sync(self,s,map,page)
	awning.sync(s,page)
	gantry.sync(self,s)
	doorway.sync(s,page,score.radio or _counter_radio,score)
	if _resume_world:
		# A restored lower floor has no new descent. Keep the day's
		# "already played" mark without playing a historical pickup.
		if score.scene=="morning" and s.level<3 and map.stair==0: score._play("")
		_resume_world=false
	if _signals_held!=score.held: _hold_signals(score.held)
	var cabin := ""
	if map is Node and not map.visible and map.get_parent() and "halls" in map.get_parent():
		cabin=map.get_parent().halls.hall
	var ground := str(s.harbor.area) if s.away() else cabin
	if ground=="" and s.level==1 and s.feet.x>1318: ground="yard"
	if _ground!=ground:
		_ground=ground
		for key in ["pipe","plate","wire","rope","drip","ratchet"]: _players[key].stop()
	if s.away():
		var source:float={"apartment":1047.,"ferry":541.,"factory":918.,"depot":384.,"pier":1010.,"office":332.,"subway":920.}.get(ground,774.)
		stage.pan("HarborFar",(source-s.feet.x)/940.)
	var outside: bool = ground in ["street","pier","yard","roof"] or (ground=="apartment" and s.feet.x>1318)
	_roof=1. if outside else .28
	if map is Node:
		var home=map.house._home if s.level==2 and not s.away() and s.flow.modern else null
		if home and home.is_visible_in_tree():
			if not baseline and _impacts>=0 and home.impacts>_impacts:
				stage.pan("HarborBasin",(home.POOL.x-s.feet.x)/530.)
				_players.basin.pitch_scale=[1.,.94,1.07,.98][home.impacts%4]
				_players.basin.volume_db=-10. if page!="" else -4.5
				cue("basin")
			_impacts=home.impacts
		else: _impacts=-1
		# 屋檐下仍会听到外面的雨。即使雨带已走，排水声也比雨声晚停。
		var rain: float = map.weather.intensity
		_wind=map.weather.wind
		if outside and ground!="roof":
			var local:float=map.weather.rain_at(s.feet)
			if rain>.005: _roof=lerpf(.51,1.,minf(1.,local/rain))
			rain=lerpf(rain,local,.55)
		_weather = clampf(.18*map.weather.wetness+.97*sqrt(rain),0.,1.)
		var open:bool=map.closeup.visible and map.closeup.openness>.08
		if open and not _door_open and not baseline and not s.away(): cue("glass")
		_door_open=open
	else: _weather=1.
	if ground in ["yard","roof"]: _target=_roof
	elif cabin!="": _target=.16
	if s.flow.modern:
		_modern(s,baseline)
	else:
		_legacy(s,ground)
	var telling: bool = s.trade.serving and not s.trade.queue.is_empty() and s.trade.queue[0].id=="tao"
	if telling and not _stocked and _back and s.inv.count_kind("water")>0: cue("bottle")
	_stocked=telling
	_back=true

func _modern(s,baseline:bool) -> void:
	# A tray can be emptied and started again on the same day with the same
	# recipe. Its dictionary identity distinguishes these batches at runtime.
	# Loading a save establishes a silent baseline, never a new completion.
	var active:={}
	var sound:=""
	_work_db=-48.
	var listener:String=s.facilities.Catalog.room(s.level,int(s.feet.x))
	for id in s.facilities.units:
		var unit:Dictionary=s.facilities.units[id]
		var batch:Dictionary=unit.batch
		if batch.is_empty(): continue
		if batch.has("finished"):
			active[id]=batch
			if not baseline and not is_same(_completed.get(id),batch) and levels[1]>0.:
				_pending+=1
			continue
		if s.away() or unit.level<0 or abs(unit.level-s.level)>1: continue
		if unit.plan in ["rain","grow"] and s.facilities.display_unit(s,id).batch.paused: continue
		var dx:float=unit.x-s.feet.x
		var wall:float=0. if listener==s.facilities.Catalog.room(unit.level,unit.x) else (.65 if unit.level==s.level else 1.)
		var db:float=-1.5-20.*wall-absf(dx)*.048
		if db<=maxf(-35.,_work_db): continue
		_work_db=db
		_work_side=dx/295.
		_work_wall=wall
		sound="drip" if unit.plan in ["rain","strain","purifier","grow","vat","stove","still"] else "ratchet"
	_completed=active
	if _pending and _announce<=0.: _announce=.15
	_occupied=s.away() or score.talking or _radio_target>=0.
	if _work!=sound:
		_work=sound
		_work_delay=.42
	stage.pan("HarborDoor",(295.-s.feet.x)/720.)
	# Alert comes from the nearest threatening actor on the same floor. A
	# wall or a storey never telegraphs a guard through the floor.
	var nearest:=INF
	var side:=0.
	if s.away():
		for actor in s.run.patrols:
			if actor.gone or actor.floor!=s.level or actor.state not in ["alert","rush"]: continue
			var dx:float=actor.x-s.feet.x
			if absf(dx)<nearest:
				nearest=absf(dx)
				side=dx/250.
	stage.pan("HarborThreat",side)
	stage.pan("HarborStrike",s.run.pulse_dir*.32)
	var e=s.run.encounter
	var shooting:bool=s.away() and e.cycle=="shot"
	var slipping:bool=s.away() and s.run.slip>0.
	var landed:bool=s.away() and e.landed
	if not baseline:
		if shooting and not _shooting: cue("puff")
		if slipping and not _slipping: cue("skid")
		if landed and not _landed and e.label!="没接上":
			if e.cycle=="chop" and e.ambush_room!="": cue("muffled")
			elif e.cycle in ["hit","shot","chop"]: cue("impact")
			elif e.cycle in ["echo","reply"]: cue("echo_hit")
	_shooting=shooting
	_slipping=slipping
	_landed=landed

func _legacy(s,ground:String) -> void:
	_work_db=0.
	_occupied=score.talking
	var sound := ""
	if ground in ["garden","yard"]:
		for field in s.industry.fields+[s.industry.garden]:
			if not field.get("water",{}).is_empty():
				sound="drip"
				break
	elif (ground in ["brew","mill"] or (ground=="" and s.level==2)) and not s.industry.jobs.is_empty():
		sound="ratchet"
	if _work!=sound:
		_work=sound
		_work_delay=.4
	# Nightly collection may immediately empty a station. Remember the due
	# day while the batch still exists. A restored snapshot establishes a baseline.
	if _prior_day and ((_due>_prior_day and _due<=s.day.day) or
			(s.day.day==_prior_day and not _made and s.day.made)):
		_pending+=1
		_announce=.15
	_prior_day=s.day.day
	_due=-1
	for batch in s.industry.jobs.values():
		if not batch.is_empty() and batch[0].due>s.day.day:
			_due=int(batch[0].due) if _due<0 else mini(_due,batch[0].due)
	_made=s.day.made

func reset_session() -> void:
	gantry.stop()
	awning.stop()
	_impacts=-1
	_horn_wait=19.
	_ferries=0
	# Keep the player's mixer settings and the sample cache. A newly loaded
	# dialogue or receipt is historical, so it cannot enqueue any old cues.
	for id in _players:
		if _title and id in ["rain","air"]: continue
		_players[id].stop()
	_last.clear()
	_place = "title" if _title else ""
	_radio_target = -1.0
	_counter_radio=false
	_program.stop()
	_opening = 0.0
	_target = 0.0
	_prior_day=0
	_session=0
	_pending=0
	_completed.clear()
	_occupied=false
	_work_db=-48.
	_work_wall=0.
	_work_side=0.
	_wind=0.
	_rain_strength=1.
	_work=""
	_ground=""
	_announce=0.
	_back=false
	_stocked=false
	_weather=1.
	_roof=1.
	score.reset_session()


func scene(away: bool, night: bool) -> void:
	var place := "rain" if away else ("dusk" if night else "harbor")
	if _title:
		_destination=place
		return
	if place == _place:
		return
	_place = place
	radio(-1)
	_last.clear()
	# Keep the same two sources alive through doorways. Both loops retain
	# phase even on a clear night outdoors with no rain.
	if away:
		_target = 0.0
		_loop(_players.air,false,.76,.38)
		_loop(_players.rain, true, 1.0, _opening)
	else:
		_loop(_players.air, false, 0.82 if night else 1.0, 1.0 - 0.55 * _opening)
		_loop(_players.rain, true, 1.08, _opening)


func _loop(player: AudioStreamPlayer, rain: bool, pitch: float, gain: float) -> void:
	player.pitch_scale = pitch
	player.volume_linear = gain
	if _headless:
		return
	if player.stream == null:
		player.stream = _ambience(rain)
	if not player.playing: player.play()
	player.stream_paused = _paused


func exposure(value: float) -> void:
	if not _paused and not _title and _place != "rain":
		_target = clampf(value, 0.0, 1.0)

func shore_air(rain:float,wetness:float,wind:float,open:float)->void:
	# 越过窗台时沿用同一对环境声。收镜后回到卧室的隔音距离。
	_wind=wind
	_weather=clampf(.18*wetness+.97*sqrt(rain),0.,1.)
	exposure(open)


func _process(delta: float) -> void:
	if _paused or _title:
		return
	score.advance(delta)
	# 听得到港口才有汽笛。来客、收音机和过场在说话时跳过这班船。
	if _place=="harbor" and _session and not doorway.in_film:
		_horn_wait-=delta
		if _horn_wait<=0.:
			_ferries+=1
			_horn_wait=49.+float((_ferries*23)%41)
			if not _occupied and not score.talking and not score._duck and _ground in ["","yard","roof"]:
				harbor_horn(true)
	if levels[1]<=0.:
		_pending=0
		_announce=0.
	if _pending>0 and not _occupied:
		_announce-=delta
		if _announce<=0. and not score._duck.has("bell"):
			cue("ready")
			_pending-=1
			_announce=.52 if _pending else 0.
	stage.machine(_work_side,_work_wall,_work_db,delta)
	if _work!="":
		_work_delay-=delta
		if _work_delay<=0.:
			cue(_work)
			_work_delay=(4.4 if _work=="drip" else 7.2)+.001*(Time.get_ticks_msec()%2347)
	if _radio_target >= 0.0 and _strength != _radio_target:
		_strength = move_toward(_strength, _radio_target, 12.0*delta)
		_blend_receiver()
	_rain_strength=lerpf(_rain_strength,_weather,1.-exp(-delta*4.))
	if _place=="rain":
		_opening=move_toward(_opening,_roof,delta*1.8)
		_players.air.volume_linear=lerpf(.38,.67,_opening)
	else:
		# Glass still transmits some rain at the fully closed position.
		_opening = move_toward(_opening,_target,delta*(5.0 if _target>_opening else 1.75))
		_players.air.volume_linear = 1.0 - 0.55 * _opening
	stage.aperture(_opening,_wind,delta)
	_wind_time+=delta
	var gust:=.96+.065*sin(.35*_wind_time)+.043*sin(.79*_wind_time+_wind)
	_players.rain.volume_linear = maxf(.17,_opening)*_rain_strength*gust
	if _players.has("harbor_horn") and _players.harbor_horn.playing and _players.harbor_horn.bus==&"HarborFerry":
		_players.harbor_horn.volume_db=lerpf(-14.,-5.,_opening)-8.*float(score.talking)


# UI taps stay available in pause/settings. The environmental bus and the
# counter's physical contacts never participate in a menu transition.
func _cut_paper() -> void:
	if _headless: return
	for key in ["rub","fold","tick",_tail]:
		if key!="": _players[key].stop()
	_tail=""

func _paper(key:String) -> void:
	var player: AudioStreamPlayer=_players[key]
	if not player.stream: player.stream=_contact(key)
	player.pitch_scale=.98+float(Time.get_ticks_msec()%5)*.01
	player.play()

func page_turn(scene: int, closing:=false) -> void:
	_cut_paper()
	if _headless or levels[2]<=0. or score._duck.has("bell"): return
	var now:=Time.get_ticks_msec()
	if now-_last_turn<85: return
	_last_turn=now
	_paper("fold" if closing else "rub")
	_tail={0:"hawser",1:"hawser",2:"hawser",3:"clip",4:"ceramic",5:"clip",6:"tray",7:"leaf",8:"ceramic"}.get(scene,"")
	if _tail!="": _paper(_tail)

func focus_tick() -> void:
	var now:=Time.get_ticks_msec()
	if _headless or levels[2]<=0. or now-maxi(_last_turn,_last_focus)<85 or score._duck.has("bell"): return
	_last_focus=now
	_paper("tick")

# 河面上传来的短汽笛，先起气压，再留下远岸回声。沿用环境音量与失焦暂停。
func harbor_horn(distant:=false)->void:
	if _headless or _paused or _title or levels[0]<=0.: return
	if not _players.has("harbor_horn"):
		var samples:=PackedFloat32Array()
		samples.resize(roundi(RATE*1.42))
		var phase:=0.
		for i in samples.size():
			var t:=float(i)/RATE
			var air:=smoothstep(0.,.145,t)*(1.-smoothstep(.53,.84,t))
			phase+=TAU*(116.+air*3.+.41*sin(t*18.))/RATE
			var reed:=sin(phase)+.53*sin(phase*2.01)+.19*sin(phase*3.03)+.08*sin(phase*5.)
			samples[i]=.096*air*reed
			if i>=RATE/4: samples[i]+=.27*samples[i-RATE/4]
		var horn:=AudioStreamPlayer.new()
		horn.bus=BUSES[0]
		horn.stream=_pcm(samples,false)
		add_child(horn)
		_players.harbor_horn=horn
	var source:AudioStreamPlayer=_players.harbor_horn
	source.bus=&"HarborFerry" if distant else BUSES[0]
	source.volume_db=lerpf(-14.,-5.,_opening) if distant else 0.
	source.pitch_scale=[.84,1.,.92][_ferries%3] if distant else 1.
	if distant: stage.pan("HarborFerry",.36 if _ferries%2 else -.53)
	source.play()

func cue(key: String) -> void:
	if _paused or _title or levels[ROUTE.get(key,1)] == 0:
		return
	if key!="shutter" and not NOTES.has(key) and not CONTACTS.has(key) and not SearchSound.SAMPLES.has(key):
		return
	if key in ["build","paper"] and score._duck.has("bell"): return
	if key=="latch" and Time.get_ticks_msec()-_last.get("shutter",-1000)<320: return
	if key in ["bell","warn","limit","patience"]: _cut_paper()
	if key=="bell":
		for id in ["ready","paper","build"]: _players[id].stop()
	var now := Time.get_ticks_msec()
	if key!="ready" and now - _last.get(key, -1000) < (86 if key in ["click","tune","dial","paper","insert"] else 145):
		return
	_last[key] = now
	if key in ["bell","patience","limit"]:
		score.duck(key,-5.0 if key=="limit" else -4.0,0.76 if key=="bell" else 0.40)
	if key=="warn": score.duck(key,-5.,.36)
	if _headless: return
	var player: AudioStreamPlayer = _players[key]
	if key=="ratchet":
		# A cargo winch is in front of us, outside the workshop filter.
		player.bus=BUSES[0] if _place=="rain" else &"HarborPlant"
	if player.stream == null:
		player.stream = _contact(key) if CONTACTS.has(key) else _chime(NOTES[key])
	if key!="basin":
		player.pitch_scale = 0.97 + (now % 7) * 0.01 if key in ["click","skid","impact","drip","ratchet","glass"] else 1.0
	if key=="rummage":
		player.pitch_scale=.91+.036*posmod(now,6)
		player.play(.17*posmod(now,4))
	else: player.play()


func tune(frequency: int) -> void:
	if _paused: return
	cue("tune")
	radio(1.0-smoothstep(0.0,18.0,absf(frequency-936.0)))

func radio(strength: float) -> void:
	if _title: return
	if strength < 0:
		if _radio_target >= 0:
			_players.static.stop()
			_players.beacon.stop()
		_radio_target = -1.0
		return
	var starting := _radio_target < 0
	_radio_target = clampf(strength,0.0,1.0)
	if not starting: return
	_strength = _radio_target
	_blend_receiver()
	if _headless: return
	_players.static.play()
	_players.beacon.play()
	_players.static.stream_paused = _paused
	_players.beacon.stream_paused = _paused


func _blend_receiver() -> void:
	# 两路共用同一个起点。转动旋钮只改包络，不重新开始播报。
	var clarity := smoothstep(0.0,1.0,_strength)
	_players.static.volume_linear = lerpf(.46,.036,clarity)
	_players.beacon.volume_linear = .59*clarity


func _prepare_receiver() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 26389
	var hiss := PackedFloat32Array()
	hiss.resize(RATE*3)
	var beacon := PackedFloat32Array()
	beacon.resize(hiss.size())
	var slow := 0.0
	var fast := 0.0
	for i in hiss.size():
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		fast = lerpf(fast,noise,0.71)
		slow = lerpf(slow,fast,0.17)
		var flutter := 0.085 + 0.012*sin(TAU*t*3.0) + 0.006*sin(TAU*t*11.0)
		var fade := minf(1.0,mini(i,hiss.size()-i-1)/92.0)
		hiss[i] = (fast-slow)*flutter*fade
		# 短、短、长。载波轻微漂移，起止软化以免产生尖锐的数字点击声。
		var local := fposmod(t,0.42) if t<0.84 else t-0.84
		var length_s := 0.19 if t<0.84 else 0.64
		if local >= length_s: continue
		var envelope := smoothstep(0.0,0.016,local)*smoothstep(0.0,0.045,length_s-local)
		var phase := TAU*t*504.0+0.22*sin(TAU*t*3.1)
		beacon[i] = envelope*(0.046*sin(phase)+0.008*sin(phase*2.01)+0.003*noise)
	_players.static.stream = _pcm(hiss,true)
	_players.beacon.stream = _pcm(beacon,true)


func _contact(key: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var events: Array = CONTACTS[key]
	var samples := PackedFloat32Array()
	var last: Array = events.back()
	samples.resize(ceili((last[0]+last[3]*6.0)*RATE))
	var paper := key in ["paper","coin"]
	for event in events:
		var start := roundi(event[0]*RATE)
		var phase: float = TAU*event[1]/RATE
		var decay := exp(-1.0/(RATE*event[3]))
		var tone: float = event[2]
		var friction: float = event[4]
		var slow := 0.0
		var fast := 0.0
		var duration := mini(samples.size()-start,ceili(6.0*event[3]*RATE))
		for i in duration:
			fast = lerpf(fast,rng.randf_range(-1.0,1.0),0.67)
			slow = lerpf(slow,fast,0.32 if paper else 0.14)
			var impact := 0.0 if paper else tone*(sin(i*phase)+0.26*sin(i*phase*2.58))
			var onset := minf(1.0,i/(74.0 if paper else 31.0))
			samples[start+i] += onset*(impact+friction*(fast-slow))
			tone *= decay
			friction *= decay if paper else decay*decay
	return _pcm(samples,false)


# 将两个已有接触样本叠成一段。音符间隔由采样位置决定，即使同音也不被 cue 去重。
func bell_sample(notes:String) -> AudioStreamWAV:
	var key:="chord:"+notes
	if not _cache.has(key):
		var voices:=preload("res://pack/chords.gd").SAMPLE
		var a:=_contact(voices[notes[0]])
		var b:=_contact(voices[notes[1]])
		var src:=b.data
		var out:=a.data
		var offset:=roundi(RATE*.22)*2
		out.resize(maxi(out.size(),offset+src.size()))
		for i in range(0,src.size(),2):
			out.encode_s16(offset+i,clampi(out.decode_s16(offset+i)+src.decode_s16(i),-32768,32767))
		a.data=out
		_cache[key]=a
	return _cache[key]

func chord(notes:String,volume_db:=0.) -> void:
	if _headless or _paused or _title or levels[4]<=0: return
	if not _players.has("chord"):
		var voice:=AudioStreamPlayer.new()
		voice.bus=BUSES[4]
		add_child(voice)
		_players.chord=voice
	var player:AudioStreamPlayer=_players.chord
	player.volume_db=volume_db
	player.stream=bell_sample(notes)
	player.play()

func footfall(stairs: bool, quiet: bool) -> void:
	if _paused or _title or levels[4] == 0 or _headless: return
	var timber := stairs or _ground in ["pier","ferry","brew"]
	var variation:=Time.get_ticks_msec()%3
	var name_id := ("tread" if timber else "sole")+str(variation)
	if not _cache.has(name_id):
		_cache[name_id] = _strike(timber,variation)
	var shoe: AudioStreamPlayer = _players.sole
	_left = not _left
	shoe.stream = _cache[name_id]
	shoe.volume_linear = (.10 if quiet else .30)*(.91 if _left else 1.)
	shoe.pitch_scale = (.95 if _left else 1.025)*{"depot":.87,"apartment":.94,"street":1.11}.get(_ground,1.)*(.98+float(Time.get_ticks_msec()%5)*.01)
	shoe.play()

func _strike(stairs: bool,variation:=0) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = (137 if stairs else 379)+variation*73
	var samples := PackedFloat32Array()
	samples.resize(roundi(RATE*.235))
	var low := 0.0
	var leather:=0.
	for i in samples.size():
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		low = lerpf(low,noise,.105)
		leather=lerpf(leather,low,.32)
		# Heel impact, then a quieter scuff as weight moves to the toe.
		var impact := sin(TAU*t*(81.+variation*4.-95.*t))*.115+leather*.46
		var heel := smoothstep(0.,.014,t)*exp(-t*28.)*impact
		var toe := (low*.24+(noise-low)*.009)*exp(-absf(t-.086-.011*variation)*31.)
		var wood := .048*sin(TAU*(166.+variation*7.)*t)*exp(-t*18.) if stairs else 0.
		samples[i]=(heel+toe+wood)*smoothstep(0.,.009,t)*smoothstep(.235,.192,t)
	return _pcm(samples,false)

func _shutter() -> AudioStreamWAV:
	# A curtain rolls 0→1 at 1.72/s. Slats accelerate past the drum and
	# decelerate before the stop. The last 105 ms are a metal frame tail.
	var samples:=PackedFloat32Array()
	var travel:=1./1.72
	samples.resize(roundi((travel+.105)*RATE))
	var rng:=RandomNumberGenerator.new()
	rng.seed=2179
	var rumble:=0.
	var phase:=0.
	var last:=-1
	var age:=0.
	for i in samples.size():
		var t:=i/float(RATE)
		var noise:=rng.randf_range(-1.,1.)
		rumble=lerpf(rumble,noise,.27)
		var speed:=pow(sin(PI*clampf(t/travel,0.,.999999)),.72)
		var slat:=floori(13.*smoothstep(0.,travel,t))
		phase+=TAU*(71.+32.*speed)/RATE
		if slat!=last:
			age=0.
			last=slat
		var body:=speed*(rumble*.082+.028*sin(phase)+.019*sin(phase*2.07)+.011*sin(phase*5.79))
		var knock:=sin(TAU*age*(239.+slat%3*22.))*.043+sin(TAU*age*732.)*.017
		var click:=.056*rumble*exp(-age*116.)+knock*exp(-age*37.)
		var strike:=.87 if slat==13 else (.2 if slat==0 else .54)
		samples[i]=(body+strike*click*smoothstep(0.,.004,age))*smoothstep(0.,.034,travel+.105-t)
		age+=1./RATE
	return _pcm(samples,false)

func _contact_bell() -> AudioStreamWAV:
	# One little brass bell swinging back against its clapper. Its uneven
	# partials and the softer return separate it from the two-note tray cue.
	return _chime([[.052,932,.13,.073],[.053,1407,.116,.034],[.056,2534,.064,.018],
			[.194,928,.114,.042],[.196,1413,.108,.023]])

func _approach() -> AudioStreamWAV:
	# A quick drag on the floor and a coat buckle swinging on its loop.
	# One weight shift, with a softer start than a hit or a weapon sound.
	var rng:=RandomNumberGenerator.new()
	rng.seed=619
	var buf:=PackedFloat32Array()
	buf.resize(roundi(.337*RATE))
	var floor_noise:=0.
	for i in buf.size():
		var t:=i/float(RATE)
		var n:=rng.randf_range(-1.,1.)
		floor_noise=lerpf(floor_noise,n,.12)
		var rush:=smoothstep(0.,.056,t)*smoothstep(.195,.062,t)
		var drag:=(.26*floor_noise+.023*(n-floor_noise)+.038*sin(TAU*t*(93.-137.*t)))*rush
		var u:=maxf(0.,t-.096)
		var metal:=(.043*sin(TAU*u*842.)+.019*sin(TAU*u*1271.))*smoothstep(0.,.009,u)*exp(-u*16.)
		buf[i]=(drag+metal)*smoothstep(.337,.292,t)
	return _pcm(buf,false)

func _chime(notes: Array) -> AudioStreamWAV:
	var last: Array = notes.back()
	var samples := PackedFloat32Array()
	samples.resize(ceili((last[0] + last[2] * 6.0) * RATE))
	for note in notes:
		var start := int(note[0] * RATE)
		var phase: float = TAU * note[1] / RATE
		var decay: float = exp(-1.0 / (RATE * note[2]))
		var amplitude: float = note[3]
		for i in samples.size() - start:
			var body := 0.74 * sin(i * phase) + 0.26 * sin(i * phase * 2.17)
			samples[start + i] += body * minf(1.0, i * 600.0 / RATE) * amplitude
			amplitude *= decay
	return _pcm(samples, false)


func _ambience(rain: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9617 if rain else 8461
	var samples := PackedFloat32Array()
	samples.resize(RATE * (13 if rain else 11))
	var wash := 0.0
	for i in samples.size():
		var noise := rng.randf_range(-1, 1)
		wash = lerpf(wash, noise, 0.16 if rain else 0.055)
		# A passing wave under the wharf, a steadier hiss in the alley.
		var swell := 0.86 - 0.11 * cos(TAU * i / samples.size())
		samples[i] = wash * 0.11 * swell + (0.025 * noise if rain else 0.0)
		if not rain:
			# A low, gently beating compressor motor under the filtered rain.
			var sec := float(i)/RATE
			samples[i] += .005*sin(TAU*61.*sec)+.003*sin(TAU*(122.+4./11.)*sec)
	# 在循环起点接上上一圈的低通余振，避免每一圈都短暂静音。
	var seam:=samples[-1]-samples[0]
	for i in 90: samples[i]+=seam*(1.-smoothstep(0.,90.,i))
	# Long, decorrelated reflections widen the street without moving near
	# effects such as a heel or the register away from the counter.
	if rain:
		var field := PackedByteArray()
		field.resize(samples.size()*4)
		for i in samples.size():
			var wet := float(samples[(i+653)%samples.size()])
			field.encode_s16(4*i,roundi(samples[i]*32767))
			field.encode_s16(4*i+2,roundi((samples[i]*.48+wet*.84)*32767))
		var stream := AudioStreamWAV.new()
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.stereo=true
		stream.mix_rate=RATE
		stream.data=field
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=samples.size()
		return stream
	return _pcm(samples, true)


func _pcm(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, roundi(samples[i] * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	return stream
