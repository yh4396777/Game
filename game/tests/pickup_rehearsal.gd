extends "res://tests/trail_map.gd"
const Film=preload("res://tests/fixtures/pickup_rehearsal.gd")

func render_movie()->void:
	var screen:=Film.new()
	# Windows 会把大于桌面的窗口夹到工作区，用独立视口原生渲染母版。
	var aperture:=SubViewport.new()
	var width:=1600
	for opt in OS.get_cmdline_user_args():
		if opt.begins_with("--master="): width=clampi(opt.get_slice("=",1).to_int(),1600,3200)
	aperture.size=Vector2i(width,roundi(width*9./16.))
	aperture.size_2d_override=Vector2i(1600,900)
	aperture.size_2d_override_stretch=true
	aperture.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(aperture)
	aperture.add_child(screen)
	screen.begin(false,false,false,false,true)
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if folder.is_empty() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(1)
		return
	var total:=int(Film.DURATION*24.)
	var first:=0
	var stop:=total
	# 复拍时只写指定的帧区间，首帧包含在内，尾帧不含。
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--from="): first=clampi(option.get_slice("=",1).to_int(),0,total)
		if option.begins_with("--to="): stop=clampi(option.get_slice("=",1).to_int(),0,total)
	print("Render ",aperture.size," / ",screen._set.size)
	if first>=stop:
		quit(1)
		return
	for i in range(first,stop):
		screen.seek_picture(i/24.)
		await process_frame
		await RenderingServer.frame_post_draw
		var pixels:=aperture.get_texture().get_image()
		if pixels.save_jpg(folder.path_join("%04d.jpg"%i),.975)!=OK:
			quit(1)
			return
		if i%96==0: print("Pickup rehearsal frame ",i)
	quit()

func contacts()->void:
	var view:=Film.new()
	root.add_child(view)
	view.begin(false,false,false,false,true)
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	DirAccess.make_dir_recursive_absolute(folder)
	for t in [.65,1.7,3.5,4.1,4.3,4.9,5.7,6.8,8.,9.46,10.87,11.56,12.,13.05,13.41,13.77,14.2,14.57,14.84,15.11,15.38,16.,16.6,18.2,19.8,21.66,22.95,23.66,26.5,27.49,28.0,28.88,29.42,30.31,32.55,36.55,41.71,43.91,45.55,47.2,49.1,51.29,52.68,53.34,53.71,54.99,56.18,56.95,57.69,58.43,59.33,59.96,60.2,61.79,62.68,64.3,65.75,66.72,68.05,68.5,71.8,72.96,73.8,75.2,76.44,76.97,77.24,78.2,79.56]:
		view.seek_picture(t)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("%04d.png"%roundi(t*10)))
	quit()

func run()->void:
	if "--contacts" in OS.get_cmdline_user_args():
		await contacts()
		return
	if "--film" in OS.get_cmdline_user_args():
		await render_movie()
		return
	g=Main.new()
	g.film.free()
	g.film=Film.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	# 归档试片专测音乐与对白交接。无头回归也要实际启动这路引擎混音。
	g.audio.doorway.mix_audio=true
	g.show_title()
	await process_frame
	var f=g.film
	var old:Dictionary=g.s.dump()
	key(KEY_ENTER)
	check(g.opening.visible and f.visible and not g.world.visible,"标题进入片头")
	check(f._sound.stream!=null and is_equal_approx(f._sound.stream.get_length(),Film.DURATION),"环境音与画面等长")
	check(f._voice.stream!=null and is_equal_approx(f._voice.stream.get_length(),Film.DURATION),"对白与环境等长")
	check(f._sound.bus==&"HarborAmbience" and f._voice.bus==&"HarborDialogue","环境、英语对白单独调音")
	var low=g.audio.doorway
	check(low.in_film and low.playing and low.bus==&"HarborMusic" and low.stream.loop,"低音独立受音乐音量控制")
	check(f.accessibility_name.is_empty(),"雨声开场不抢念白")
	check(Film.CUTS.back()==Film.DURATION and Film.DURATION==80.,"镜头与末句对齐")
	check(Film.DIGITS.size()==7 and Film.DIGITS[2]<14. and Film.DIGITS[3]>14.5,"停一口气，义指先按后四位")
	check(Film.RINGS.size()==6 and Film.RINGS.back()<29.31,"第六响接通")
	var width:=T_width()
	check(f._hint_time<0.,"开场不摆暂停或跳过提示")
	check(width<1448,"大字字幕单行放得下")
	g.step(1.2)
	key(KEY_SPACE)
	var at:float=f.elapsed
	g.step(5.)
	check(f.elapsed==at and f.paused and f._sound.stream_paused and f._voice.stream_paused,"暂停画面和两条音轨")
	check(low.stream_paused,"低音与对白同时暂停")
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
		check(not str(cue[2]).contains("〔") and not str(cue[2]).contains("岸话") and not str(cue[2]).contains("\n"),"只显示一句听得见的对白")
		check(last<=cue[0] and cue[0]<cue[1] and cue[1]<=Film.DURATION,"念白按序落在片内")
		g.step((cue[0]+cue[1])*.5-f.elapsed)
		check(f.accessibility_name==cue[2],"字幕 "+str(i))
		await shot("shift-%02d"%i)
		g.step(cue[1]-f.elapsed+.001)
		check(f.accessibility_name.is_empty(),"停顿不留上一句")
		last=cue[1]
	g.command("new")
	key(KEY_E)
	check(g.s.dump()==old and f.visible and not g.panel.visible and g.saves.sequence==0,"过场不能开始第二局、操作或落档")
	g.step(Film.DURATION-f.elapsed+.1)
	check(not f.visible and not g.opening.visible and g.world.visible and not f._sound.playing and f._voice.stream==null,"片尾落到二楼")
	check(low.playing and not low.in_film and g._bedroom_cut.visible,"房间延续低音并打开画幅")
	check(g.s.flow.stage=="intro" and not g.s.flow.flags and g.s.day.cash==0 and g.s.level==2,"没有代拿手机")
	check(g.s.day.hour==7 and g.s.weather_name()=="雨天" and g.notice.visible and g.notice.text==g.s.flow.INTRO_LINE,"七点，檐下还在下雨，落回当前二楼开局")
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
	g.step(41.96)
	check(f.visible and f.quiet and f.large and not f.keys,"减弱动态、大字和键位")
	await shot("shift-quiet")
	key(KEY_SPACE)
	click(Film.SKIP.get_center())
	check(not f._voice.playing and not f._sound.playing,"暂停后跳过不留人声")
	check(not f.visible and g.s.flow.stage=="intro" and not g.s.flow.flags,"鼠标跳过不穿透")
	check(not g._bedroom_cut.visible and low.playing and not low.stream_paused,"跳过时立即给出操作，低音继续")
	check(g.notice.visible and g.notice.text==g.s.flow.INTRO_LINE,"跳过仍留一句生计的缘由")
	g.audio.end_run()
	g.queue_free()
	await process_frame
	await create_timer(.25).timeout
	print("Pickup rehearsal ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<29))

func T_width()->float:
	var width:=0.
	for line in Film.CUES:
		for row in str(line[2]).split("\n"): width=maxf(width,Film.T.story().get_string_size(row,0,-1,43).x)
	return width
