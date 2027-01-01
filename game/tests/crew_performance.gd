extends "res://tests/counter_growth_ui.gd"
## 实际营业时只播当句。入口、追问、重听、转单和复看共用柜台与营业状态。
const Voice=preload("res://world/awning.gd")
var _listen:=false
var _tap:AudioEffectCapture

func _mic()->void:
	if not _listen: return
	_tap=AudioEffectCapture.new()
	_tap.buffer_length=18.
	AudioServer.add_bus_effect(0,_tap)

func _record(clip:String,seconds:float)->void:
	if not _listen: return
	var until:=Time.get_ticks_msec()+25000
	while _tap.get_frames_available()<AudioServer.get_mix_rate()*(seconds+.35) and Time.get_ticks_msec()<until:
		g.step(1./60.)
		await process_frame
	var mix:=_tap.get_buffer(_tap.get_frames_available())
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	var mono:=PackedFloat32Array()
	mono.resize(mix.size())
	var peak:=0.
	for i in mix.size():
		peak=maxf(peak,maxf(absf(mix[i].x),absf(mix[i].y)))
		mono[i]=(mix[i].x+mix[i].y)*.5
	var wav=g.audio._pcm(mono,false)
	wav.mix_rate=int(AudioServer.get_mix_rate())
	print("In shop ",clip," ",wav.get_length()," peak ",peak)
	check(wav.save_to_wav("user://"+clip+".wav")==OK and wav.get_length()>=seconds and peak>.01 and peak<.88 and not _tap.get_discarded_frames(),"柜前混音 "+clip)
	g.audio.awning.speak(g.s,g.panel,g.world.closeup.desk_view)

func _advance()->void:
	for i in 8:
		if g.panel._responses: break
		key(KEY_ENTER)
	check(g.panel._responses,"顾客说完才作答")

func _line(who:String,reply:bool)->void:
	var clip:=who+("_more" if reply else "_ask")
	var page:="more" if reply else "dialog"
	var voice=g.audio.awning
	var person:Dictionary=g.s.trade.current()
	check(g.panel.page==page and voice._work==clip,"开口的是 "+clip+" / "+g.panel.page+" "+voice._work)
	if voice._work!=clip: return
	check(voice.playing and voice.stream==Voice.CREW[clip] and voice.bus==&"HarborDialogue","正确的英语声部")
	check(Voice.crew_take(person,page,"有别的货吗？")=="","改口不套用录音")
	var plain:=person.duplicate()
	plain.erase("shift_limit")
	check(Voice.crew_take(plain,page,g.panel._spoken)=="","同一个人普通来访不套用")
	var cues:Array=Voice.Work.CUES[clip]
	var seconds:float=voice.stream.get_length()
	check(absf(seconds*24.-voice._beats.length())<1. and cues.back()<seconds,"口型、分句与成片等长")
	check(voice.mouth(0.)==0. and voice.mouth(seconds)==0.,"首尾合口")
	check(g.panel._speech.visible_characters==g.panel._spoken.find("。")+1,"第一句说完才有下一句 "+clip+" "+str(g.panel._speech.visible_characters))
	check(g.panel._phrases.is_empty() and is_instance_valid(voice._caption),"说话时不另翻页")
	g.audio.suspend(true)
	check(voice.stream_paused,"失焦暂停")
	g.audio.suspend(false)
	for n in 58: g.step(1./60.)
	await _record(clip,seconds)
	var desk=g.world.closeup.desk_view
	var actor=desk._lead
	desk.neighbour=null
	var t:float=(3.81 if reply else 3.05) if who=="porter" else (4.61 if reply else 4.87)
	g.step(1./60.)
	voice._follow_caption(t)
	var turn:float=actor.head.rotation.y
	voice.perform(actor,t)
	if reply: check(actor.head.rotation.y<turn-.22,"提起天车道才往窗外看")
	else: check(not actor._rest_arm.is_empty(),"报数量才伸手")
	check(g.panel._speech.visible_characters>g.panel._spoken.find("。")+1,"字幕按取样位置前进")
	await shot(clip)
	desk.neighbour=voice
	voice._follow_caption(seconds)
	check(g.panel._speech.visible_ratio==1.,"结束能读全原话")

func _day(who:String,large:bool)->void:
	g.command("new")
	g._apply_access({"instant":false,"large":large,"ink":large,"show_keys":false,"quiet_motion":false})
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":4,"last_sale":5,"shelf":true,"till":true}
	s.flow.acknowledged=5
	s.day.day=6
	s.day.hour=8
	s.level=1
	s.feet=Vector2(624,615)
	s.inv.opening_kit=false
	s.market.flags.shop_rank=3
	s.market.morning(s)
	var t=s.trade
	t.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	t.queue.clear()
	t.vendor=false
	# 掌柜这一轮，搬运工本来要来买水。只取排好的这位代买人作镜头起点。
	if who=="keeper": t.queue.append(WalkIns._buyer(s,"porter","water"))
	check(s.facilities._grant(s,{"kit":3},65,"分拣台",{"basis":14},"螺丝","shelf")=="","三份现货")
	WalkIns.prepare(s)
	t.queue=t.queue.filter(func(p):return p.has("shift_limit"))
	t.buyers=t.queue.size()
	t.total=t.buyers
	check(t.total==1 and t.queue[0].id==who,"当班人 "+who)
	if not t.total: return
	check(t.open(s.day,s.market.orders)=="","翻牌")
	s.market.opened(s)
	g._sync(true)
	g.world.markers=false
	_mic()
	g._serve_counter()
	await _line(who,false)
	_advance()
	_mic()
	key(KEY_2)
	await _line(who,true)
	_advance()
	key(KEY_1)
	g.step(1./60.)
	check(g.panel.page=="retail" and not g.audio.awning.playing,"选货时停声，柜上保留数量")
	key(KEY_ESCAPE)
	g.step(1./60.)
	check(not g.audio.awning.playing and not g.panel.sale_ids,"撤回不复读，不交货")
	_advance()
	var repeat_at:int=g.panel._active_answers.actions.find("repeat_line")
	check(repeat_at>=0,"回到柜前能请他重报货单")
	if repeat_at>=0: key(KEY_1+repeat_at)
	check(g.audio.awning.playing and g.audio.awning._work==who+"_ask","重听同一人的货单 "+g.panel.page+" "+g.audio.awning._work)
	_advance()
	key(KEY_2)
	check(g.audio.awning.playing and g.audio.awning._work==who+"_more","重听这班人的来意")
	_advance()
	key(KEY_1)
	g.step(1./60.)
	check(not g.audio.awning.playing and s.inv.count_kind("kit")==3,"打断不交货")
	g.panel.clear()

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	_listen=DisplayServer.get_name()!="headless" and "--listen" in OS.get_cmdline_user_args()
	await _day("porter",false)
	await _day("keeper",true)
	g.audio.end_run()
	g.queue_free()
	await process_frame
	await process_frame
	print("Counter speech ",checks," checks, ",errors," failed")
	quit(int(errors>0))
