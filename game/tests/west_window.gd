extends "res://tests/air.gd"
## 标记和按键图例关闭时，从桌上最后一点烟灰到卧室，再实际拉过同一扇门。
const Hand=preload("res://tests/shop_gesture.gd")

func bare(big:bool,quiet:bool)->void:
	g._apply_access({"quiet_motion":quiet,"large":big,"ink":big,"keys":false})
	g.panel.show_keys=false
	g.world.show_keys=false
	g.world.markers=false
	g.world.marks.queue_redraw()

func cigarette(big:bool)->void:
	var suffix:="-large" if big else ""
	g.show_title()
	bare(big,big)
	g.command("new")
	var film=g.film
	var state=g.s
	var seq:int=g.saves.sequence
	var start:Dictionary=state.dump().duplicate(true)
	check(film.visible and g.opening.visible and film.quiet==big,"片头由新故事开始")
	if not film.visible: return
	settle(88)
	var at:float=film.elapsed
	var view:Transform3D=film.desk.camera.transform
	var desk=g.film.desk
	check(film.plate.texture==desk.get_texture() and not film.paused,"单一实物机位")
	await shot("ash"+suffix)
	key(KEY_SPACE)
	settle(12)
	check(film.paused and (not film.touch.playing or film.touch.stream_paused) and (not film.rain.playing or film.rain.stream_paused) and film.elapsed==at,"停住灰烬与窗雨")
	await shot("pause"+suffix)
	g._background(true)
	key(KEY_ESCAPE)
	g._background(false)
	settle(10)
	check(film.visible and film.paused and film.elapsed==at and film.desk.camera.transform==view,"暂停中切出再回到原帧")
	click(film.HOLD.get_center())
	check(not film.paused and not film.rain.stream_paused,"鼠标继续播")
	Hand.mouse(g,film.SKIP.get_center(),true)
	g._background(true)
	Hand.mouse(g,film.SKIP.get_center(),false)
	g._background(false)
	settle(100)
	check(film.visible and film.elapsed>at and film.desk==desk,"失焦松开不误跳片头")
	check(state==g.s and g.saves.sequence==seq and state.dump()==start,"片内按键不进游戏也不落档")
	settle(198)
	await shot("drawing"+suffix)
	check(film.visible and film.desk==desk and film.desk.camera.transform!=view,"一台相机从烟盒到旧画")
	if big: key(KEY_ESCAPE)
	else: settle(100)
	check(not film.visible and not g.opening.visible and g.world.visible and g.s.level==2,"正常播完和跳过都落在二楼")
	check(film.desk==null and film.plate.texture==null and not film.touch.playing,"退片释放灯箱")
	settle(180)
	check(not g.panel.visible and g.s.flow.guide(g.s)=="bedside" and not g.s.flow.pocket("mobile"),"保留第一步")
	await shot("bedside"+suffix)
	key(KEY_E)
	settle(180)
	check(g.s.flow.pocket("mobile") and g.s.flow.unread(g.s) and g.s.flow.guide(g.s)=="closet_home","听完退信提示可晚点读")
	key(KEY_E)
	settle(180)
	check(g.s.flow.pocket("bag") and g.s.flow.unread(g.s) and g.s.flow.stage=="intro","不读信也能自行取包")
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(g._snapshot()))) and copy.flow.pocket("bag") and copy.flow.unread(copy),"同版保留拿包和未读事实")
	await shot("carry"+suffix)

func door(big:bool)->void:
	var suffix:="-large" if big else ""
	var s=night()
	bare(big,big)
	key(KEY_E)
	key(KEY_E)
	settle(67)
	var outside=g.world.street.trail_stage
	var air:float=s.run.remaining
	check(s.away() and g.world.still_at_door and not g.world.transitioning(),"过场后还在门外")
	key(KEY_ESCAPE)
	if g.paused: key(KEY_ESCAPE)
	settle(32)
	check(not g.world.markers and not g.panel.show_keys and not g.panel.visible,"隐藏标记和图例")
	await shot("outside"+suffix)
	var at:Vector2=g.world.stage.to_global(Vector2(s.harbor.trail.HOME_X-16.,557.))
	check(g.world.at_pointer(g.world.stage.to_local(at))=="exit","铜把就是门的热区")
	Hand.mouse(g,at,true)
	Hand.move(g,at+Vector2(0,63))
	settle(4)
	check(outside.home_pull>.6 and outside.home_pull<.9 and s.away() and s.run.remaining<air,"门跟手，未松手仍然耗气")
	check(g.grip.visible and "结束今晚" in g.grip.accessibility_name and " E" not in g.grip.hint and not "按住" in g.grip.hint,"门旁保留后果，不露按键和操作说明")
	await shot("open-a-crack"+suffix)
	Hand.move(g,at+Vector2(0,4))
	Hand.mouse(g,at+Vector2(0,4),false)
	check(outside.home_pull==0. and s.away() and not g.panel.visible,"拖回去时合门")
	Hand.button(g,KEY_E,true)
	settle(28)
	check(outside.home_pull>.5 and g.grip.held=="exit","键盘压下同一把手")
	g._background(true)
	Hand.button(g,KEY_E,false)
	g._background(false)
	check(outside.home_pull==0. and s.away() and g.grip.held=="","失焦不会误进屋")
	if g.paused: key(KEY_ESCAPE)
	settle(10)
	Hand.mouse(g,at,true)
	Hand.move(g,at+Vector2(0,99))
	settle(3)
	check(outside.home_pull==1. and s.away(),"到位还可以放回")
	await shot("threshold"+suffix)
	Hand.mouse(g,at+Vector2(0,99),false)
	var now:int=s.day.hour
	Hand.mouse(g,at+Vector2(0,99),false)
	g.command("finish_at_door")
	check(not s.away() and s.day.hour==now and g.grip.held=="" and outside.home_pull==0.,"松开结算一次，旧确认和重复松开无效")

func run()->void:
	for big in [false,true]:
		g=Main.new()
		g.sandbox=true
		root.add_child(g)
		g.set_process(false)
		await process_frame
		await cigarette(big)
		await door(big)
		g.queue_free()
		await process_frame
	await create_timer(.2).timeout
	print("West window ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<50))
