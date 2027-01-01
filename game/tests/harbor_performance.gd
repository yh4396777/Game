extends "res://tests/till_view.gd"
## 老约翰只在玩家问起早饭时讲那枚硬币。檐下的客人只在见过署名时提到它。
func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g._apply_access({"instant":true,"show_keys":false,"quiet_motion":false})
	await process_frame
	var audio=g.audio
	audio.doorway.mix_audio=true
	var s=g.s
	_frames(10)
	var home=g.world.house._home
	if home and s.level==2:
		audio.sync(s,g.world,"")
		audio._last.erase("basin")
		home.impacts+=1
		audio.sync(s,g.world,"")
		check(audio._last.has("basin"),"滴水和盆声同帧")
		audio._last.erase("basin")
		audio.sync(s,g.world,"")
		check(not audio._last.has("basin"),"没有第二滴不重响")
	_open_shop()
	var t=s.trade
	var visitor:Dictionary=t._regular("john",RandomNumberGenerator.new(),false)
	WalkIns.Dialogue.prepare(visitor,{},s.day.day,{},t._catalog())
	t.queue[0]=visitor
	g.world.markers=false
	_frames(68)
	click(g.world.closeup._pins.till)
	_frames(72)
	var voice=audio.awning
	check(not voice.playing,"开口问货还没讲找零")
	if _standing("john"):
		var tap:=AudioEffectCapture.new()
		var listen:bool=DisplayServer.get_name()!="headless" and "--listen" in OS.get_cmdline_user_args()
		if listen:
			tap.buffer_length=18.
			AudioServer.add_bus_effect(0,tap)
		g.panel.instant=false
		key(KEY_2)
		check(g.panel.page=="more" and "秤底下" in g.panel._spoken and not "妈" in g.panel._spoken,"问过才回忆秤，不替老雷认人")
		check(g.panel._speech.visible_characters=="吃过。".length(),"约翰开口只露第一句")
		g.panel.instant=true
		check(voice.playing and voice.stream==voice.SCALE and voice.bus==&"HarborDialogue","英语讲述早饭的熟客")
		check(absf(voice.stream.get_length()*24.-voice._beats.length())<1.,"口型和录音同长")
		check(voice.mouth(.91)==0. and voice.mouth(2.8)>.2 and voice.mouth(3.70)==0.,"约翰先应话，换气后才接着说")
		check(audio.score.scene=="shop" and audio.doorway.playing,"经营中有低音")
		_frames(10)
		check(audio.doorway._target<=-22.,"对话压低音乐")
		if listen:
			var until:=Time.get_ticks_msec()+25000
			var duration:float=voice.stream.get_length()
			while tap.get_frames_available()<AudioServer.get_mix_rate()*(duration+.55) and Time.get_ticks_msec()<until:
				await process_frame
			var mix:=tap.get_buffer(tap.get_frames_available())
			AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
			var mono:=PackedFloat32Array()
			var peak:=0.
			mono.resize(mix.size())
			for i in mix.size():
				peak=maxf(peak,maxf(absf(mix[i].x),absf(mix[i].y)))
				mono[i]=(mix[i].x+mix[i].y)*.5
			var wav=audio._pcm(mono,false)
			wav.mix_rate=int(AudioServer.get_mix_rate())
			check(wav.save_to_wav("user://john.wav")==OK and wav.get_length()>=duration and peak>.01 and peak<.8 and not tap.get_discarded_frames(),"总线录音")
			voice.speak(s,g.panel,g.world.closeup.desk_view)
		var actor=g.world.closeup.desk_view._lead
		g.world.closeup.desk_view.neighbour=null
		for at in [1.98,2.82,3.26,5.25]:
			_frames(1)
			voice.perform(actor,at)
			if at==3.26: check(actor.complexion.get_shader_parameter("smile")>.9,"笑着说多找一次零钱")
			else: check(not actor._rest_arm.is_empty(),"两次接钱，最后把多出的一枚压在秤下")
			if DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args():
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png("user://john-%s.png"%at)==OK,"拍摄柜台特写")
		audio.suspend(true)
		check(voice.stream_paused and audio.doorway.stream_paused,"失焦暂停")
		audio.suspend(false)
		g.command("goods")
		_frames(7)
		check(not voice.playing and actor.complexion.get_shader_parameter("smile")==0.,"选货收住表情")
		key(KEY_ESCAPE)
		check(not voice.playing and t.serving and t.served==1,"取消不重放")
		var line:Dictionary=t.queue.front()
		WalkIns.Dialogue.prepare(line,{"visits":1,"last":"sold"},s.day.day,{},t._catalog())
		g.show_page("more")
		voice.speak(s,g.panel,g.world.closeup.desk_view)
		check(not voice.playing,"谈上次卖掉的货时不串词")
		for signed_name in [true,false]:
			t.teach(signed_name)
			g.panel.instant=false
			g.show_page("dialog")
			voice.speak(s,g.panel,g.world.closeup.desk_view)
			check(("摊上那张纸" in g.panel._spoken)==signed_name,"见过署名才认得名字")
			check(voice.playing and voice.stream==(voice.SIGNED if signed_name else voice.REGULAR),"首客按亲眼见过的事开口")
			check(absf(voice.stream.get_length()*24.-voice._beats.length())<1.,"首客口型与录音同长")
			if signed_name:
				check(voice.mouth(.56)>.2 and voice.mouth(1.23)==0. and voice.mouth(2.0)>.2,"问过名字，停顿后才提清运单")
				check(g.panel._speech.visible_characters==t.FIRST_SIGNED.find("？")+1,"署名对白首句与音轨同步")
			g.command("first_cash")
			check(g.panel._spoken==t.current().line,"说话中不代问预算")
			for retry in 4: g.panel.advance_line()
			g.command("first_cash")
			check(g.panel._spoken==t.FIRST_BUDGET and voice.playing and voice.stream==voice.CASH,"问过才报一百零五")
			check(g.panel._speech.text==t.FIRST_ASK and voice.mouth(.72)==0. and voice.mouth(1.60)>.15,"老雷开口，老丁先听再应")
			check(absf(voice.stream.get_length()*24.-voice._beats.length())<1.,"问价口型和声音同长")
			if signed_name:
				var lens:=InputEventMouseButton.new()
				lens.position=Vector2(640,277)
				lens.global_position=lens.position
				lens.button_index=MOUSE_BUTTON_MIDDLE
				lens.pressed=true
				root.push_input(lens,true)
				check(g.panel.look.active() and not g.panel.card.visible and voice.playing,"老雷还在问时能按住看人")
				voice._follow_caption(1.62)
				check(not g.panel._responses and not g.panel.card.visible and voice.playing and voice.mouth(1.62)>.1,"按住期间能看到老丁回答，不能代选")
				lens.pressed=false
				root.push_input(lens,true)
				check(not g.panel.look.active() and g.panel.card.visible and voice.playing and g.panel._spoken==t.FIRST_BUDGET,"松手回到回答，不复读提问")
				check(g.panel._speech.accessibility_name=="老丁" and g.panel._speech.visible_characters=="有，105 G。".length(),"老丁报钱才换说话人")
				if DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args():
					await RenderingServer.frame_post_draw
					check(root.get_texture().get_image().save_png("user://ding-cash.png")==OK,"拍摄老丁第一句报钱与姓名的位置")
				voice._follow_caption(12.8)
				check(g.panel._speech.visible_characters==-1,"掉帧后依录音位置补完窗边的半句")
				var desk=g.world.closeup.desk_view
				desk.neighbour=null
				_frames(1)
				voice.perform(desk._lead,2.4)
				check(not desk._lead._rest_arm.is_empty(),"老丁报钱时伸手")
				_frames(1)
				var looking:float=desk._lead.head.rotation.y
				voice.perform(desk._lead,12.5)
				check(desk._lead.head.rotation.y>looking+.3,"提起漏风的窗时侧头看窗")
			else:
				var resume:Dictionary=JSON.parse_string(JSON.stringify(g._snapshot().reading))
				check(resume.phrase.replace("\n","")==t.FIRST_BUDGET and resume.history[1].body==t.FIRST_ASK,"老雷问价时保存的是老丁接下来要说的话")
				voice.stop()
				g.panel.clear()
				t.queue[0]=t.queue[0].duplicate(true)
				g.panel.reopen_speech(resume,g.show_page)
				check(not voice.playing and g.panel._spoken==t.FIRST_BUDGET and not t.current().get("heard",false),"续读不重复问价，也不冒认问过七号仓")
			for retry in 4: g.panel.advance_line()
			g.command("first_cash")
			check(g.panel._responses and "first_cash" not in g.panel._active_answers.actions and "more" in g.panel._active_answers.actions,"问过一次就能追问，不能再问价")
			g.command("more")
			check(voice.playing and voice.stream==voice.CLOTHESLINE and absf(voice.stream.get_length()*24.-voice._beats.length())<1.,"两种开场都能追问七号仓")
			check(g.panel._speech.text==t.FIRST_WINDOW and voice.mouth(3.)==0. and voice.mouth(5.1)>.1,"追问的头几秒不让老丁替老雷说话")
			for retry in 4: g.panel.advance_line()
			g.command("repeat_line")
			check(g.panel._speech.text!=t.FIRST_WINDOW and g.panel._reply_text=="","请他复述不重放老雷的追问")
			voice.sync(s,"goods")
			check(not voice.playing,"切入挑货，首客收声")
		s.day.shop="closed"
		audio.sync(s,g.world,"")
		check(audio.score.scene=="dusk" and audio.score._tempo<1.,"打烊后放慢")
		audio.sync(s,g.world,"report")
		check(audio.score.scene=="dusk","报告不打断收摊")
		audio.doorway.sync(s,"radio",true,audio.score)
		check(audio.doorway._target<-50.,"收音机让出低频")
	g.queue_free()
	await process_frame
	await create_timer(.25).timeout
	print("Harbor performance · ",checks," checks, ",errors," failed")
	quit(int(errors>0))
