extends "res://tests/trail_access.gd"
## --audio-driver Dummy -- --record 允许离线核听，同一组音量和总线，不访问系统声卡。
const Sound=preload("res://world/sound.gd")
const FX=Sound.SearchSound
const Search=preload("res://raid/case_search.gd")
const LOCATIONS:=["trail_box_laundry","trail_box_fish","trail_box_pump","trail_box_rooftank",
	"waybox_0_28","fridge","pantry","trail_box_sewer_store","vault"]
const GOODS:=["screw","spring","clock","industrial_part","glass_ship","pilot_lantern"]

func verify(mix) -> void:
	var names:=[]
	for loc in LOCATIONS:
		var id:=FX.opening(loc)
		check(not names.has(id) and FX.SAMPLES.has(id),"专用声音 "+loc)
		names.append(id)
	for key in FX.SAMPLES:
		var p=mix._players[key]
		check(Sound.ROUTE[key]==4 and p.bus==Sound.BUSES[4] and p.stream.get_length()>.5 and p.stream.get_length()<2.,"声源和动作音量 "+key)
	for id in FX.REVEAL:
		check(Sound.ROUTE[id]==2 and mix._players[id].bus==Sound.BUSES[2],"界面音量 "+id)
	var wave:=[]
	for key in FX.REVEAL+FX.INSPECT.values():
		var pcm:PackedByteArray=mix._contact(key).data
		check(pcm.size()>300 and not wave.has(hash(pcm)),"取得独立的接触声 "+key)
		wave.append(hash(pcm))
	mix.volume(4,0.)
	mix.cue("rummage")
	check(not mix._last.has("rummage"),"动作静音")
	mix.volume(4,.71)
	mix.volume(2,0.)
	mix.cue("find_red")
	check(not mix._last.has("find_red"),"提示静音")
	mix.volume(2,.65)
	mix.suspend(true)
	mix.cue("open_safe")
	check(not mix._last.has("open_safe"),"失焦静音")
	mix.suspend(false)
	var fake={"run":{"last_alert":false,"last_hit":false},"inv":{"items":{}}}
	var search:=Search.new()
	search.kind="safe"
	search.latest="test"
	for i in GOODS.size():
		fake.inv.items.test={"kind":GOODS[i]}
		FX.step(mix,search,fake,.01,false,true)
		check(mix._last.has(FX.REVEAL[i]),"认出后才响 "+GOODS[i])
	mix.reset_session()
	fake.run.last_alert=true
	FX.step(mix,search,fake,.01,false,true)
	check(mix._last.is_empty(),"预警优先")
	mix.cue("warn")
	fake.run.last_alert=false
	FX.step(mix,search,fake,.01,false,true)
	check(not mix._last.has("find_red"),"预警尾音不被覆盖")
	mix.reset_session()

func audition(mix) -> void:
	var directory:=OS.get_environment("FOG_SOUND_OUT")
	if directory=="": return
	DirAccess.make_dir_recursive_absolute(directory)
	var tap:=AudioEffectRecord.new()
	AudioServer.add_bus_effect(0,tap)
	await create_timer(.3).timeout
	tap.set_recording_active(true)
	await create_timer(.15).timeout
	for loc in LOCATIONS:
		mix.cue(FX.opening(loc))
		await create_timer(1.4 if loc!="vault" else 2.).timeout
	mix.cue("rummage")
	await create_timer(2.).timeout
	for id in FX.REVEAL:
		mix.cue(id)
		await create_timer(.94 if id!="find_red" else 2.).timeout
	for kind in FX.INSPECT:
		FX.inspect(mix,kind)
		await create_timer(1.4).timeout
	tap.set_recording_active(false)
	var wave:AudioStreamWAV=tap.get_recording()
	check(wave.stereo and wave.get_length()>23. and wave.save_to_wav(directory.path_join("night-sounds.wav"))==OK,"保存实机混音")
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	mix.cue("open_fridge")
	FX.stop_case(mix)
	check(not mix._players.open_fridge.playing,"关箱停声")
	FX.inspect(mix,"pilot_lantern")
	FX.stop_inspect(mix)
	check(not mix._players.beacon_wick.playing,"退出检视停声")

func run() -> void:
	var mix:=Sound.new()
	root.add_child(mix)
	mix.set_process(false)
	verify(mix)
	if not mix._headless and "--record" in OS.get_cmdline_user_args():
		await audition(mix)
	mix.queue_free()
	await process_frame
	print("Search sound ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<40))
