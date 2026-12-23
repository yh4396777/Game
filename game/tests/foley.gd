extends SceneTree
## Test the real panel with input events, isolated from the player's save slots.
const Main=preload("res://main.gd")
const Tape=preload("res://shop/foley.gd")
var game
var page
var failures:=0
var count:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,reason:String) -> void:
	count+=1
	if not ok:
		push_error(reason)
		failures+=1

func key(code:Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	for value in [true,false]:
		event.pressed=value
		root.push_input(event,true)

func click(pos:Vector2,drop:=Vector2.INF,button:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.pressed=true
	e.position=pos
	e.global_position=pos
	e.button_index=button
	root.push_input(e,true)
	if drop.is_finite():
		var motion:=InputEventMouseMotion.new()
		motion.position=drop
		motion.global_position=drop
		root.push_input(motion,true)
		e.position=drop
		e.global_position=drop
	e.pressed=false
	root.push_input(e,true)

func shot(label:String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+label+".png")

func run() -> void:
	if "--mix" in OS.get_cmdline_user_args():
		await mix()
		return
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	var s=game.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.day.day=4
	s.day.cash=100
	s.day.shop="closed"
	s.flow.acknowledged=4
	s.level=1
	var f=s.foley
	s.trade.clues["asked:foley"]=4
	s.trade.clues["read:foley"]=4
	check(s.neighbours.try_sound(s),"试过卷闸门")
	game.show_page("counter_stock")
	game.command("neighbours")
	game.command("agree/foley")
	check(game.panel.page=="neighbours" and f.accepted,"accept through counter")
	var cup:String=s.inv.add("cup","bag",51,"街坊")
	check(f.owns(s,3) and not f.owns(s,0) and f.available()==6,"inventory sources")
	game.command("studio/foley")
	page=game.panel.get_child(0)
	await process_frame
	check(page.f==f,"panel owns the live tape")
	await shot("foley-start")
	# Parallel graphical test windows can move OS focus during screenshot waits.
	page.deck._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	click(page.FORCE.get_center())
	check(page.force==50,"drag speed")
	var source:Vector2=page.point(f.layout[2][0],f.layout[2][1])-Vector2(0,60)
	click(source,source+Vector2(-66,45))
	check(f.layout[2]!=Tape.START[2] and f.draft.is_empty(),"prop depth and pan")
	key(KEY_ENTER)
	check(f.delivered==0 and s.day.cash==100,"silent tape cannot be sold")
	key(KEY_R)
	page.deck.set_process(false)
	key(KEY_1)
	page.deck._process(.68)
	key(KEY_2)
	page.deck._process(1.54)
	key(KEY_3)
	page.deck._process(1.92)
	var here:Vector2=page.point(f.layout[3][0],f.layout[3][1])-Vector2(0,23)
	click(here)
	check(f.draft.size()==4,"four recorded events")
	if f.draft.size()!=4: quit(1); return
	check(f.types(f.draft)==4 and f.ready(f.draft),"four different sources, four seconds")
	check(f.draft[2].y==f.layout[2][1] and f.draft[2].force==50,"captured stage position")
	check(not f.draft[3].loan and f.rental(f.draft)==18,"borrow only missing props")
	page.deck._process(.56)
	await shot("foley-record")
	page.deck._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	if page.deck.running: key(KEY_R)
	check(not page.deck.running,"stop")
	var clip:Vector2=page._hit_rect(f.draft[1]).get_center()
	var before:int=f.draft[1].t
	click(clip,clip+Vector2(65,0))
	check(f.draft[1].t==before+1000,"slide a clip one second")
	key(KEY_U)
	check(f.draft[1].t==before,"undo slide")
	click(page.LISTEN.get_center())
	check(page.deck.running and not page.deck.live,"run from start")
	page.deck._process(2.25)
	check(page.last_sound.n==2 and page.last_sound.y==f.layout[2][1],"playback reuses position")
	page.deck._process(6.)
	check(not page.deck.running,"play ended")
	var draft:=Tape.new()
	check(draft.restore(JSON.parse_string(JSON.stringify(f.dump()))) and draft.draft==f.draft,"restore working tape")
	click(page.SUBMIT.get_center())
	key(KEY_ENTER)
	check(f.delivered==4 and s.day.cash==242 and f.master==f.draft,"settled once")
	if f.master.is_empty(): quit(1); return
	check(s.inv.items.has(cup),"no material duplicated or taken")
	page.deck.stop()
	click(page.CLEAR.get_center())
	click(page.CLEAR.get_center())
	check(f.draft.is_empty() and f.master.size()==4,"changes do not erase delivered tape")
	key(KEY_R)
	key(KEY_1)
	page._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not page.deck.running and f.draft.size()==1,"interruption keeps notes")
	page._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	key(KEY_R)
	page.deck.set_process(false)
	var hub:Vector2=page.point(f.layout[0][0],f.layout[0][1])-Vector2(0,98)*page.depth(f.layout[0][1])
	click(hub+Vector2(40,0),hub+Vector2(0,40))
	check(page.fan_phase>1 and f.draft.back().n==0 and f.layout[0]==Tape.START[0],"rotate fan blades around fixed hub")
	var handle:Vector2=page.point(f.layout[4][0],f.layout[4][1])-Vector2(0,9)
	click(handle,handle-Vector2(0,70))
	check(f.draft.back().n==4 and f.layout[4]==Tape.START[4],"raise roller shutter")
	var tin:Vector2=page.point(f.layout[1][0],f.layout[1][1])-Vector2(0,50)
	click(tin,tin+Vector2(-156,0))
	check(f.draft.back().n==1,"shake the can")
	key(KEY_R)
	click(page._hit_rect(f.draft.back()).get_center(),Vector2.INF,MOUSE_BUTTON_RIGHT)
	check(f.draft.size()==3 and f.master.size()==4,"remove a working clip")
	var copy:=Tape.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(f.dump()))) and copy.master==f.master,"restore master")
	var loaded=preload("res://core/session.gd").new()
	check(loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))) and loaded.foley.master==f.master,"restore session")
	for k in ["n","t","x","y","force"]:
		var bad:Dictionary=copy.dump()
		bad.master[0][k]=-1
		check(not Tape.new().restore(bad),"reject out of range "+k)
	var wrong:Dictionary=copy.dump()
	wrong.master[0].n=6
	check(not Tape.new().restore(wrong),"no phantom theatre cue")
	var reader=copy.play(game)
	check(reader.running and reader._events==copy.master,"persistence outside the shop")
	reader._process(22.)
	check(reader.is_queued_for_deletion(),"one shot ends")
	f.archive_click=true
	game.panel.large_type=true
	key(KEY_7)
	key(KEY_SPACE)
	check(page.last_sound.n==6 and page.last_sound.loan==false,"fourth-turn archive")
	await shot("foley-large")
	key(KEY_ESCAPE)
	check(game.panel.page=="neighbours","back")
	s.day.day=6
	check(not s.neighbours.father_ready(s),"no early performance")
	s.day.day=7
	check(not s.neighbours.father_ready(s),"a recording cannot bring a missing driver home")
	s.market.flags.reunion=true
	check(s.neighbours.father_ready(s),"restaurant unlocks after reunion and three nights")
	game.show_page("listening")
	var first=f._listener.get_ref()
	game.command("replay")
	var other=f._listener.get_ref()
	check(first!=other and not first.running and other.running and other._events==f.master,"restaurant replaces playback")
	key(KEY_ESCAPE)
	check(not game.panel.visible,"leave restaurant")
	print("Foley ",count," checks, ",failures," failed")
	game.queue_free()
	await process_frame
	quit(int(failures>0))

# Optional listening check. Both passes are performed by the same four
# instruments via the in-game playback path, recorded from the Godot bus.
func mix() -> void:
	if DisplayServer.get_name()=="headless": quit(1); return
	var tape:=Tape.new()
	for row in [[0,0,130,280,55],[1,170,630,330,45],[2,500,210,120,62],
			[0,2650,360,540,65],[1,3180,400,810,77],[2,4070,480,710,52],
			[0,5480,680,830,62],[1,5680,540,890,53],[3,6810,780,950,55],[3,7620,770,940,51],
			[3,10200,770,940,51],[3,11040,780,950,55],[1,11610,540,890,53],[0,11650,710,890,72],
			[2,13250,600,650,59],[1,13790,410,680,67],[0,14330,400,580,72],[1,15560,630,450,62],
			[0,16200,130,160,58],[2,16900,120,110,52]]:
		tape.master.append({"n":row[0],"t":row[1],"x":row[2],"y":row[3],"force":row[4],"loan":false})
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=24.
	AudioServer.add_bus_effect(0,capture)
	tape.play(root)
	await create_timer(20.08).timeout
	var stereo:=capture.get_buffer(capture.get_frames_available())
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	var dst:=AudioStreamWAV.new()
	dst.mix_rate=int(AudioServer.get_mix_rate())
	dst.stereo=true
	dst.format=AudioStreamWAV.FORMAT_16_BITS
	var pcm:=PackedByteArray()
	pcm.resize(stereo.size()*4)
	var peak:=0.
	var spread:=0.
	for i in stereo.size():
		peak=maxf(peak,maxf(absf(stereo[i].x),absf(stereo[i].y)))
		spread=maxf(spread,absf(stereo[i].x-stereo[i].y))
		pcm.encode_s16(i*4,roundi(stereo[i].x*32767.))
		pcm.encode_s16(i*4+2,roundi(stereo[i].y*32767.))
	dst.data=pcm
	var folder:=ProjectSettings.globalize_path("res://../build/foley-check/")
	DirAccess.make_dir_recursive_absolute(folder)
	check(dst.save_to_wav(folder+"FogHarbor-Original-Foley.wav")==OK,"write audio")
	check(peak>.03 and peak<.95 and spread>.005 and capture.get_discarded_frames()==0,"audible stereo, no clipping")
	print("Godot mix ",dst.get_length()," s · peak ",linear_to_db(peak)," dBFS · spread ",spread)
	quit(int(failures>0))
