extends "res://tests/late_workshop_019.gd"
## --audio-driver Dummy --script res://tests/audio_019.gd -- --record
## records the final stereo bus for listening, without touching a device.
const Sound=preload("res://world/sound.gd")
var mix=Sound.new()
var view={"stair":0}
var sfx:=0

func run()->void:
	root.add_child(mix)
	mix.set_process(false)
	if "--record" in OS.get_cmdline_user_args() and not mix._headless:
		await _record()
	else:
		_routes()
		_production()
		_scene()
	mix.queue_free()
	await process_frame
	await create_timer(.25).timeout
	print("Harbor audio ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks==0))

func _routes()->void:
	var all_keys:Array=Sound.NOTES.keys()+Sound.CONTACTS.keys()+["shutter","sole","rain","air","beacon","static"]
	for key in all_keys:
		var bus:=AudioServer.get_bus_index(mix._players[key].bus)
		var group:StringName=Sound.BUSES[Sound.ROUTE.get(key,1)]
		check(bus>0 and (AudioServer.get_bus_name(bus)==group or AudioServer.get_bus_send(bus)==group),"gain path "+key)
	for id in Sound.BUSES:
		var bus:=AudioServer.get_bus_index(id)
		check(AudioServer.get_bus_send(bus)==&"HarborMix" and bus>AudioServer.get_bus_index("HarborMix"),"routing "+id)
	check(mix._shutter().get_length()<.7,"stop tail within 120ms of roll")
	check(mix._approach().get_length()<.35,"warn inside windup")
	mix.scene(false,false)
	mix.exposure(0.)
	mix._process(.85)
	var closed:float=mix.stage._filters.HarborRain.cutoff_hz
	var damp:float=mix._players.rain.volume_linear
	mix.exposure(.97)
	mix._process(.08)
	var ajar:float=mix.stage._filters.HarborRain.cutoff_hz
	mix._process(.4)
	check(closed<700 and ajar>closed and ajar<4000 and mix.stage._filters.HarborRain.cutoff_hz>4900,"glass cutoff ramps")
	check(damp>.05 and mix._players.rain.volume_linear>4.*damp,"transmission rises behind open door")
	mix._weather=0.
	mix._process(2.)
	check(mix._players.rain.volume_linear<.001,"dry weather fades out rain")

func _tick(s,seconds:float,page:="")->void:
	for i in roundi(seconds*60.):
		mix.sync(s,view,page)
		mix._process(1./60.)
		if mix._last.has("ready"):
			sfx+=1
			mix._last.erase("ready")

func _make(s,id:String,line:String)->void:
	walk(s,id)
	check(s.facilities.start(s,id,line,goods(s,C.recipe(line,3).need))=="","production "+line)

func _production()->void:
	var s=_start(26)
	var id:=_install(s,"packer",0)
	var lamp:=_install(s,"bench",1)
	if id=="" or lamp=="": return
	mix.reset_session()
	mix.scene(false,false)
	_tick(s,.32)
	for i in 2:
		_make(s,id,"pack")
		_tick(s,.45)
		check(sfx==i+1,"instant batch "+str(i))
		check(s.facilities.claim(s,id)=="","claim")
		_tick(s,.2)
	_make(s,id,"dinner")
	_make(s,lamp,"lamp")
	s.feet.x=842.
	_tick(s,.8)
	var near_db:float=mix.stage._distance
	check(mix._work=="ratchet" and mix.stage._position.HarborPlant.pan>0.,"near, right")
	s.feet.x=921.
	_tick(s,.8)
	check(mix.stage._position.HarborPlant.pan<0.,"cross source")
	s.feet.x=800.
	_tick(s,.8)
	check(mix.stage._distance<near_db-10. and mix.stage._filters.HarborPlant.cutoff_hz<2800.,"one wall")
	s.level=3
	_tick(s,.8)
	check(mix._work=="","no sound two stories away")
	s.level=1
	s.day.day+=1
	s.facilities.next_day(s,"晴天")
	_tick(s,2.4,"dialog")
	check(mix._pending==2 and sfx==2,"two independent trays wait for conversation")
	mix.cue("bell")
	_tick(s,.5)
	check(sfx==2,"door priority")
	_tick(s,1.3)
	check(sfx==4 and mix._pending==0,"two trays each heard once")
	_tick(s,3.)
	check(sfx==4,"no repeats whilst unclaimed")
	var restored=_load(s)
	mix.reset_session()
	mix.scene(false,false)
	_tick(restored,1.)
	check(sfx==4,"no completion replay on reload")
	walk(s,id)
	check(s.facilities.claim(s,id)=="","empty tray")
	_tick(s,.16)
	mix.volume(1,0.)
	_make(s,id,"pack")
	_tick(s,.3)
	mix.volume(1,.75)
	_tick(s,.85)
	check(sfx==4,"no replay on unmute")

func _scene()->void:
	var s=Session.new()
	s.new_game(7)
	mix.reset_session()
	mix.scene(false,false)
	_tick(s,.2)
	s.flow.flags={"cabinet":true,"bag":true,"mobile":true,"read_tip":true}
	check(s.enter()=="","intro walk")
	mix.scene(true,false)
	_tick(s,.6)
	check(mix.score.scene=="quay","daylight cue")
	s.flow.do_step(s,"well")
	_tick(s,.2)
	check(mix._last.has("well") and mix.score.scene=="","well interrupts melody")
	s.day.raid="returned"
	s.flow.stage="setup"
	mix.scene(false,false)
	_tick(s,.2)
	s.flow.stage="ready"
	_tick(s,1.)
	check(mix.score.scene=="sign" and mix.score.time>0.,"sign motif")
	mix.reset_session()
	mix.scene(false,false)
	_tick(s,.4)
	check(mix.score.scene=="","no historical sign on reload")
	s=_raid()
	mix.scene(true,true)
	_tick(s,.5)
	var actor:Dictionary=s.run.patrols.front()
	actor.state="alert"
	actor.floor=s.level
	actor.x=s.feet.x+75.
	_tick(s,.62,"pack")
	check(not mix.score.held and mix.score.danger and mix.score._tension>.7,"active threat behind pack")
	check(mix.stage._position.HarborThreat.pan>0.,"warning on right")
	actor.floor+=1
	_tick(s,.3)
	check(not mix.score.danger and mix.stage._position.HarborThreat.pan==0.,"no through-floor warning")
	actor.floor=s.level
	check(s.run.pulse(s.feet.x,s.level)=="","close strike")
	s.run.encounter.step(s.run,.14,s.feet.x,s.level)
	_tick(s,.016)
	check(not mix._last.has("impact"),"no early hit")
	s.run.encounter.step(s.run,.03,s.feet.x,s.level)
	_tick(s,.016)
	check(mix._last.has("impact"),"hit contact")
	mix.end_run()
	check(mix._paused and mix.score.scene=="" and mix._last.is_empty() and mix._pending==0,"terminal silence")

func _raid():
	var s=_start(17)
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.harbor.shortcuts.ferry=true
	check(s.enter("ferry")=="","enter ferry")
	return s

var tap:=AudioEffectRecord.new()
var directory:=ProjectSettings.globalize_path("res://../build/audio-review/")

func _save(key:String)->void:
	tap.set_recording_active(false)
	var file:=tap.get_recording()
	check(file.stereo and file.get_length()>.5 and file.save_to_wav(directory+key+".wav")==OK,key)
	print(key," ",file.get_length()," sec")
	tap.set_recording_active(true)

func _wait(s,seconds:float,page:="")->void:
	mix.sync(s,view,page)
	await create_timer(seconds).timeout

func _record()->void:
	# A scripted mix test. Input states are staged here, not a gameplay video.
	DirAccess.make_dir_recursive_absolute(directory)
	AudioServer.add_bus_effect(0,tap)
	tap.set_recording_active(true)
	mix.set_process(true)
	var s=Session.new()
	s.new_game(7)
	mix.title_mode(true)
	await create_timer(3.).timeout
	mix.title_mode(false)
	mix.cue("knock")
	await _wait(s,2.)
	mix.page_turn(-1)
	await _wait(s,.8,"pack")
	s.flow.flags={"cabinet":true,"bag":true,"mobile":true,"read_tip":true}
	s.enter()
	mix.scene(true,false)
	for i in 9:
		mix.footfall(false,false)
		await _wait(s,.51)
	await _wait(s,3.)
	s.flow.do_step(s,"well")
	await _wait(s,3.5)
	_save("01-quay")
	s.day.raid="returned"
	s.flow.stage="setup"
	mix.scene(false,false)
	mix.cue("build")
	await _wait(s,1.1)
	s.flow.stage="ready"
	await _wait(s,8.)
	_save("02-sign")
	s=_start(12)
	s.level=1
	s.feet.x=557.
	mix.reset_session()
	mix.scene(false,false)
	await _wait(s,3.)
	s.trade.open(s.day,s.market.orders)
	mix.cue("shutter")
	await _wait(s,.59)
	mix.exposure(.94)
	mix.cue("glass")
	mix.cue("bell")
	await _wait(s,1.)
	mix.exposure(0.)
	s.trade.start_service()
	await _wait(s,3.5,"dialog")
	mix.page_turn(3)
	await _wait(s,1.8,"goods")
	mix.focus_tick()
	await _wait(s,.36,"goods")
	mix.page_turn(-1,true)
	await _wait(s,3.)
	s.day.hour=18
	s.day.shop="closed"
	mix.scene(false,true)
	mix.cue("shutter")
	await _wait(s,2.2,"report")
	_save("03-counter")
	var id:=_install(s,"bench",1)
	_make(s,id,"lamp")
	s.feet.x=842.
	await _wait(s,2.)
	s.feet.x=800.
	await _wait(s,.5)
	mix.cue("ratchet")
	await _wait(s,2.)
	s.feet.x=936.
	await _wait(s,.7)
	mix.cue("ratchet")
	await _wait(s,1.4)
	s.day.day+=1
	s.facilities.next_day(s,"晴天")
	await _wait(s,1.1,"dialog")
	await _wait(s,2.8)
	_save("04-workshop")
	mix.exposure(0.)
	mix._weather=.9
	await create_timer(3.).timeout
	mix.exposure(1.)
	await create_timer(3.).timeout
	mix.exposure(.52)
	await create_timer(3.).timeout
	mix.exposure(.06)
	await create_timer(3.).timeout
	mix._weather=0.
	await create_timer(2.).timeout
	_save("05-glass")
	s=_raid()
	mix.scene(true,true)
	var actor:Dictionary=s.run.patrols.front()
	actor.floor=s.level
	for i in 10:
		mix.footfall(false,i<5)
		await _wait(s,.46)
	actor.state="alert"
	actor.x=s.feet.x+154.
	mix.cue("warn")
	await _wait(s,.64,"pack")
	s.run.slip=.14
	await _wait(s,.37)
	s.run.slip=0.
	actor.state="rest"
	await _wait(s,3.1)
	actor.x=s.feet.x-125.
	actor.state="alert"
	mix.cue("warn")
	await _wait(s,.54)
	actor.x=s.feet.x-86.
	s.run.pulse(s.feet.x,s.level)
	await _wait(s,.16)
	s.run.encounter.step(s.run,.16,s.feet.x,s.level)
	await _wait(s,.5)
	actor.state="leave"
	await _wait(s,7.)
	_save("06-ferry")
	for area in ["depot","apartment","ferry","street"]:
		s.harbor.area=area
		await _wait(s,14.)
	_save("07-night")
	s.day.raid="returned"
	s.run.escaped=true
	mix.scene(false,true)
	await _wait(s,6.)
	_save("08-safe")
	mix.reset_session()
	for key in ["tick","fold","rub","clip","click","tray","leaf","ceramic","hawser","paper","tune","dial","lid","insert","unlock","trunk","bottle","coin","enamel","echo_hit","puff","wet"]:
		mix.cue(key)
		await create_timer(.52).timeout
	_save("09-catalog")
	mix.tune(884)
	await create_timer(1.).timeout
	mix.tune(936)
	await create_timer(3.).timeout
	mix.radio(-1.)
	_save("09-radio")
	for n in mix.levels.size(): mix.volume(n,0.)
	await create_timer(1.).timeout
	_save("09-decay")
	mix.cue("warn")
	mix.cue("bell")
	mix.footfall(false,false)
	await create_timer(1.5).timeout
	_save("10-mute")
	tap.set_recording_active(false)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
