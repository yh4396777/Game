extends "res://tests/trail_map.gd"
## 真实视口输入。测试存档、偏好和终局记录都在本进程独占的目录中。
const Store=preload("res://core/save_store.gd")
const Prefs=preload("res://core/preferences.gd")
const Night=preload("res://world/overnight.gd")
var folder:="qa_overnight_%d_%d/"%[OS.get_process_id(),Time.get_ticks_usec()]

func frames(n:int,axis:=0)->void:
	for i in n: g.step(1./60.,axis)

func capture(label:String)->void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	# 等待绘制的几帧内，外部窗口切换不能插入另一场失焦。失焦与恢复在床边单独触发。
	g.sandbox=true
	await shot(label)
	g.sandbox=false

func bedside()->void:
	g._sync(true)
	frames(2)
	key(KEY_E)
	check(g.world.nearby()=="bed" and g.panel.page=="sleep","在床边按 E 休息")

func first_night()->void:
	var s=g.s
	s.flow.do_step(s,"mobile")
	s.flow.flags.read_tip=true
	s.flow.do_step(s,"bag")
	check(s.enter()=="","出门取开店用的木箱")
	s.flow.do_step(s,"well")
	s.flow.do_step(s,"stall")
	for item in s.inv.list_at("opening_box"): s.inv.move(item.id,"bag")
	check(s.finish(true)=="","带回开店用的木箱")
	for task in ["prints","till","shelf"]: s.flow.do_step(s,task)
	for item in s.inv.list_at("bag"):
		if item.kind=="beef": s.inv.move(item.id,"shelf")
	s.flow.do_step(s,"sign")
	check(s.flow.stage=="ready","挂好营业牌")
	s.feet=Vector2(284,465)
	s.level=2
	bedside()
	key(KEY_ESCAPE)
	check(not g.panel.visible and not g.overnight.visible and s.day.day==1 and s.body.last_sleep==0,"取消仍在第一晚")
	bedside()
	s.inv.extra_slots=1
	g.command("settle/safe")
	check(g.panel.page=="sleep" and not g.overnight.visible and s.day.day==1,"临时格未卸下，结算失败不播放")
	s.inv.extra_slots=0
	for i in 2:
		if root.gui_get_focus_owner()==button("settle/safe"): break
		key(KEY_RIGHT)
	check(root.gui_get_focus_owner()==button("settle/safe"),"方向键选中睡下")
	var evening:Dictionary=g.overnight.sky_at(s)
	key(KEY_ENTER)
	check(g.overnight.visible and not g.panel.visible and s.day.day==2 and s.day.hour==7,"回车确认后已结算")
	check(g.overnight._from==evening and evening.hour==21 and g.overnight._to==g.overnight.sky_at(s),"先记挂好招牌时的夜色，再取七点的天气")
	check(g.overnight._rain==evening.rain and g.overnight._wind==evening.wind,"第一帧保留夜里的风雨")
	check(not g.hud.is_visible_in_tree() and not g.notice.is_visible_in_tree(),"过场收起场景信息")
	var copy=Main.Session.new()
	check(copy.restore(Store.new(folder+"slot").load_latest()) and copy.day.day==2 and copy.flow.settled==1 and copy.body.last_sleep==1,"过场首帧已能同版续玩")
	var start:Vector2=s.feet
	click(Vector2(786,428))
	key(KEY_SPACE)
	key(KEY_P)
	g.command("settle/safe")
	frames(30,1)
	check(g.overnight.visible and not g.panel.visible and s.feet==start and g.world.goal=="","防连点，不能移动或打开手机")
	var actor=g.world.building.keeper
	check(actor.bed_rest>0. and actor.hips.position.y<215.,"确认后屈膝坐向床沿")
	await capture("night-bed")
	var at:float=g.overnight.elapsed
	g._background(true)
	frames(300)
	key(KEY_ESCAPE)
	check(g.overnight.visible and g.overnight.elapsed==at,"失焦停在原帧，不能跳过")
	g._background(false)
	frames(49)
	check(actor.bed_rest==1. and g.overnight._sky.is_visible_in_tree(),"港景接住坐下动作")
	await capture("night-harbor")
	frames(97)
	await capture("night-light")
	frames(76)
	check(g.overnight.visible and g.overnight.elapsed>at and not g.notice.is_visible_in_tree(),"聚焦续播，开业礼消息不会提前消失")
	var morning:Dictionary=g.overnight._to
	check(is_equal_approx(g.overnight._rain,morning.rain) and is_equal_approx(g.overnight._wind,morning.wind) and is_equal_approx(g.overnight._clarity,morning.visibility),"收镜前已过渡到晨间风雨与雾气")
	frames(15)
	check(not g.overnight.visible and g.hud.is_visible_in_tree() and not g.paused,"首晚自动结束，恢复现场")
	check(actor.bed_rest==0. and actor.hips.position.y>215. and g.world.weather.is_processing(),"起身并恢复窗外天气")
	await capture("night-awake")
	check(g.notice.is_visible_in_tree() and "阿莫斯" in g.notice.text and "100 G" in g.notice.text and g.countdown>3.7,"醒来才开始读开业礼消息")
	var gifts:Array=s.inv.list_at(s.inv.SALES_BIN).filter(func(item):return item.origin=="阿莫斯的开业礼")
	check(gifts.size()==4 and s.day.cash==100 and s.day.day==2 and s.body.last_sleep==1,"开业金和吃喝只入账一次")
	key(KEY_P)
	check(g.panel.page=="mobile","醒后可以立即查看手机")
	key(KEY_ESCAPE)

func later_nights()->void:
	var s=g.s
	for action in ["full","space","escape","click","quiet","retry","fatal"]:
		var today:int=s.day.day
		s.day.shop="closed"
		s.flow.acknowledged=today
		s.day.hour=22 if action=="full" else 18
		s.day.raid="returned" if action=="full" else "fresh"
		g._apply_access({"quiet_motion":action=="quiet","show_keys":false})
		if action=="fatal":
			s.body.hunger=300
			s.body.thirst=4500
		else: s.body.consume(100,1500)
		bedside()
		if action=="fatal":
			g.command("settle/safe")
			check(s.ending.is_empty() and not g.overnight.visible and g.panel.page=="sleep","过期的安全选项不能致死")
			press("settle/final")
			check(g.panel.page=="end" and not g.overnight.visible and s.day.day==today and g.saves.terminal.get("day")==today,"终局封档，不演晨醒")
			return
		if action=="retry":
			var store=g.saves
			g.saves=Store.new(folder+"missing/slot")
			press("settle/safe")
			check(g.panel.page=="save_error" and g.paused and not g.overnight.visible,"写入失败立即让出画面")
			g.saves=store
			g.command("retry")
			check(g.panel.page=="pause" and store.load_latest().day.day==today+1,"重试只保存已结算的清晨")
			g.command("back")
			check(not g.paused and not g.overnight.visible and s.body.last_sleep==today,"返回现场不重结")
			continue
		press("settle/safe")
		check(s.day.day==today+1 and s.body.last_sleep==today and g.overnight.visible,"鼠标确认 "+action)
		if action=="full":
			check(g.overnight._from.hour==22 and g.overnight._dusk==0. and g.overnight._duration==3.5,"夜探归来从深夜开始")
			frames(111)
			await capture("night-next")
			frames(90)
			check(g.overnight.visible,"夜探回店后正常播放")
			frames(12)
		elif action=="quiet": frames(42)
		else:
			check(g.overnight._from.hour==18 and g.overnight._dusk==1. and g.overnight._duration>4.,"打烊后直接睡下，留出晚霞褪去的时间")
			frames(30)
			if action=="click": click(Vector2(820,476))
			else: key(KEY_SPACE if action=="space" else KEY_ESCAPE)
			frames(12)
		check(not g.overnight.visible and not g.paused and not g.panel.visible and g.world.goal=="" and g.hud.is_visible_in_tree(),"交还操作且输入不穿透 "+action)

func harbor_calendar()->void:
	var city=Main.Session.new()
	var night=g.overnight
	city.new_game(2)
	var shots:={}
	var last:=-1
	var distinct:=true
	var storm:=false
	var sailings:=true
	var repeatable:=true
	for n in range(2,58):
		city.day.hour=22 if n%3==0 else 18
		var evening:Dictionary=night.sky_at(city)
		city.day.hour=7
		city.day.day=n
		city.day.scarce=n in [16,17]
		var dawn:Dictionary=night.sky_at(city)
		var shot:int=night.shot_for(city,evening,dawn)
		shots[shot]=true
		distinct=distinct and last!=shot
		repeatable=repeatable and shot==night.shot_for(city,evening,dawn)
		if shot==Night.Shot.FERRY:
			sailings=sailings and city.harbor.boat(n) and not "暴雨" in [evening.kind,dawn.kind]
		if n==16: storm=shot==Night.Shot.STREET and dawn.rain>.77 and dawn.low and evening.kind=="浓雾"
		last=shot
	check(shots.size()==Night.Shot.size() and distinct,"四季都有不同取景，连续两晚不重复")
	check(storm and sailings,"暴雨停渡，十六日由浓雾转到风雨中的街口")
	check(repeatable and city.draw_seed==2,"相同日期与存档重放同一镜头")

func run()->void:
	var path:="user://"+folder
	if DirAccess.make_dir_absolute(path)!=OK:
		quit(1)
		return
	g=Main.new()
	g.sandbox=true
	g.saves=Store.new(folder+"slot")
	g._preferences=Prefs.new(path+"settings.json")
	root.add_child(g)
	g.set_process(false)
	g.sandbox=false
	g._apply_access({"quiet_motion":true})
	g.command("new")
	g._apply_access({"quiet_motion":false,"show_keys":false})
	g.world.markers=false
	await process_frame
	harbor_calendar()
	await first_night()
	if failed==0: await later_nights()
	g.sandbox=true
	g.panel.clear()
	g.audio.end_run()
	await process_frame
	g.queue_free()
	g=null
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		await create_timer(.3).timeout
	var dir:=DirAccess.open(path)
	for file in dir.get_files(): dir.remove(file)
	dir=null
	DirAccess.remove_absolute(path)
	print("Overnight ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<35))
