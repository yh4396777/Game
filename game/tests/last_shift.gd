extends "res://tests/trail_map.gd"
const Film=preload("res://ui/last_shift.gd")

func render_movie()->void:
	var screen:=Film.new()
	root.add_child(screen)
	screen.begin(false,false,false,false,true)
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if folder.is_empty() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(1)
		return
	for i in int(Film.DURATION*24.):
		screen.seek_picture(i/24.)
		await process_frame
		await RenderingServer.frame_post_draw
		var pixels:=root.get_texture().get_image()
		if pixels.save_jpg(folder.path_join("%04d.jpg"%i),.975)!=OK:
			quit(1)
			return
		if i%96==0: print("Last shift frame ",i)
	quit()

func run()->void:
	if "--film" in OS.get_cmdline_user_args():
		await render_movie()
		return
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.show_title()
	await process_frame
	var f=g.film
	var old:Dictionary=g.s.dump()
	key(KEY_ENTER)
	check(g.opening.visible and f.visible and not g.world.visible,"标题进入片头")
	check(f._sound.stream!=null and is_equal_approx(f._sound.stream.get_length(),Film.DURATION),"环境音与画面等长")
	check(f._voice.stream!=null and is_equal_approx(f._voice.stream.get_length(),Film.DURATION),"老雷与环境等长")
	check(f._sound.bus==&"HarborAmbience" and f._voice.bus==&"HarborDialogue","环境、英语独白单独调音")
	var low=g.audio.doorway
	check(low.in_film and low.playing and low.bus==&"HarborMusic" and low.stream.loop,"低音独立受音乐音量控制")
	check(f.accessibility_name.is_empty(),"雨声开场不抢念白")
	check(Film.SHOTS.size()+1==Film.CUTS.size() and Film.CUTS.back()==Film.DURATION,"每个镜头都有终点")
	check("停火" in Film.CUES[0][2] and "西巷" in Film.CUES[1][2] and Film.CUES[1][1]<8.,"先听到两道相抵的命令")
	check(Film.DURATION<50. and Film.SHOTS[2]==18 and Film.SHOTS[4]==19,"先见排队的人再认桶签")
	var width:=T_width()
	check(width<1448,"大字字幕单行放得下")
	g.step(1.2)
	key(KEY_SPACE)
	var at:float=f.elapsed
	g.step(5.)
	check(f.elapsed==at and f.paused and f._sound.stream_paused and f._voice.stream_paused,"暂停画面和两条音轨")
	check(low.stream_paused,"低音与独白同时暂停")
	g._background(true)
	g.step(8.)
	key(KEY_ESCAPE)
	g._background(false)
	check(f.visible and f.paused and f.elapsed==at,"切出不跳片头，切回保留手动暂停")
	click(Film.HOLD.get_center())
	check(not f.paused and not f._sound.stream_paused and not f._voice.stream_paused,"鼠标继续")
	g._background(true)
	check(f._sound.stream_paused and f._voice.stream_paused,"切出两轨暂停")
	g._background(false)
	check(not f._sound.stream_paused and not f._voice.stream_paused,"切回两轨继续")
	check(not low.stream_paused,"切回后低音继续")
	var last:=0.
	for i in Film.CUES.size():
		var cue:Array=Film.CUES[i]
		check(last<=cue[0] and cue[0]<cue[1] and cue[1]<=Film.DURATION,"念白按序落在片内")
		g.step((cue[0]+cue[1])*.5-f.elapsed)
		check(f.accessibility_name==cue[2],"字幕 "+str(i))
		await shot("shift-%02d"%i)
		if i==1:
			g.step(6.81-f.elapsed)
			await shot("shift-mother")
		g.step(cue[1]-f.elapsed+.001)
		check(f.accessibility_name.is_empty(),"停顿不留上一句")
		if i==2:
			g.step(11.98-f.elapsed)
			await shot("shift-thread")
		last=cue[1]
	g.command("new")
	key(KEY_E)
	check(g.s.dump()==old and f.visible and not g.panel.visible and g.saves.sequence==0,"过场不能开始第二局、操作或落档")
	g.step(Film.DURATION-f.elapsed+.1)
	check(not f.visible and not g.opening.visible and g.world.visible and not f._sound.playing and f._voice.stream==null,"片尾落到二楼")
	check(low.playing and not low.in_film and g._bedroom_cut.visible,"房间延续低音并打开画幅")
	check(g.s.flow.stage=="intro" and not g.s.flow.flags and g.s.day.cash==0 and g.s.level==2,"没有代拿手机")
	check(g.s.day.hour==7 and g.s.weather_name()=="雨天" and not g.notice.visible,"七点，檐下还在下雨，旁白说完不再重复")
	g.step(.56)
	var gear=g.world.building.opening.gear
	check(gear.mobile.visible and gear.signal_glow.modulate.a>.3 and absf(gear.mobile.rotation.z-PI*.5)<.01,"床头亮着同一部横放的手机")
	await shot("shift-play")
	g.step(.8)
	check(not g._bedroom_cut.visible,"收尽画幅")
	var original:Dictionary=g.s.dump()
	g.show_title()
	g._title_action("begin")
	check(not f.visible and g.panel.page=="reset","重开仍需原确认")
	check(not low.playing,"回标题不残留片头音乐")
	key(KEY_ESCAPE)
	g._title_action("resume")
	check(not f.visible and not g.opening.visible and g.s.dump()==original,"取消重开后继续不播")
	g.show_title()
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	g._title_action("begin")
	g.command("new")
	g.step(45.2)
	check(f.visible and f.quiet and f.large and not f.keys,"减弱动态、大字和键位")
	await shot("shift-quiet")
	key(KEY_SPACE)
	click(Film.SKIP.get_center())
	check(not f._voice.playing and not f._sound.playing,"暂停后跳过不留人声")
	check(not f.visible and g.s.flow.stage=="intro" and not g.s.flow.flags,"鼠标跳过不穿透")
	check(not g._bedroom_cut.visible and low.playing and not low.stream_paused,"跳过时立即给出操作，低音继续")
	check(g.notice.visible and g.notice.text==g.s.flow.INTRO_LINE,"跳过仍留一句生计的缘由")
	g.queue_free()
	await process_frame
	await create_timer(.25).timeout
	print("Last shift ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<29))

func T_width()->float:
	var width:=0.
	for line in Film.CUES: width=maxf(width,Film.T.story().get_string_size(line[2],0,-1,46).x)
	return width
