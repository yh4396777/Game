extends "res://tests/trail_map.gd"
const Film=preload("res://ui/last_shift.gd")

func render_movie()->void:
	var screen:=Film.new()
	root.add_child(screen)
	screen.begin(false,false,false,false,true)
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	for i in 576:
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
	check(f._sound.stream!=null and is_equal_approx(f._sound.stream.get_length(),24.),"环境音与画面等长")
	var width:=T_width()
	check(width<1448,"大字字幕单行放得下")
	g.step(1.2)
	key(KEY_SPACE)
	var at:float=f.elapsed
	g.step(5.)
	check(f.elapsed==at and f.paused,"暂停")
	g._background(true)
	g.step(8.)
	key(KEY_ESCAPE)
	g._background(false)
	check(f.visible and f.paused and f.elapsed==at,"切出不跳片头，切回保留手动暂停")
	click(Film.HOLD.get_center())
	check(not f.paused,"鼠标继续")
	for i in 8:
		g.step(i*3.+1.5-f.elapsed)
		check(f.accessibility_name==Film.CUES[i],"字幕 "+str(i))
		await shot("shift-"+str(i))
	g.command("new")
	key(KEY_E)
	check(g.s.dump()==old and f.visible and not g.panel.visible and g.saves.sequence==0,"过场不能开始第二局、操作或落档")
	g.step(2.)
	check(not f.visible and not g.opening.visible and g.world.visible and not f._sound.playing,"片尾落到二楼")
	check(g.s.flow.stage=="intro" and not g.s.flow.flags and g.s.day.cash==0 and g.s.level==2,"没有代拿手机")
	await shot("shift-play")
	var original:Dictionary=g.s.dump()
	g.show_title()
	g._title_action("begin")
	check(not f.visible and g.panel.page=="reset","重开仍需原确认")
	key(KEY_ESCAPE)
	g._title_action("resume")
	check(not f.visible and not g.opening.visible and g.s.dump()==original,"取消重开后继续不播")
	g.show_title()
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	g._title_action("begin")
	g.command("new")
	g.step(13.7)
	check(f.visible and f.quiet and f.large and not f.keys,"减弱动态、大字和键位")
	await shot("shift-quiet")
	click(Film.SKIP.get_center())
	check(not f.visible and g.s.flow.stage=="intro" and not g.s.flow.flags,"鼠标跳过不穿透")
	g.queue_free()
	await process_frame
	print("Last shift ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<29))

func T_width()->float:
	var width:=0.
	for line in Film.CUES: width=maxf(width,Film.T.story().get_string_size(line,0,-1,46).x)
	return width
