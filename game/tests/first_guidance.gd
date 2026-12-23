extends "res://tests/trail_map.gd"
## 从床头走到首夜归来。经同一夜的存档分岔，分别验证取消、空手、受伤和站台。

func steps(count:int,direction:=0) -> void:
	for i in count: g.step(1./60.,direction)

func travel(place:String) -> void:
	g.world.request(place)
	for i in 720:
		g.step(1./60.)
		if g.world.goal=="": break
	check(g.world.goal=="","走到 "+place)

func resume(data:Dictionary) -> void:
	var loaded:=Main.Session.new()
	check(loaded.restore(data.duplicate(true)),"同版续玩 "+loaded.restore_issue)
	g.panel.clear()
	g.notice.hide()
	g.s=loaded
	g.world.s=g.s
	g.hud.s=g.s
	g.panel.s=g.s
	g._freeze(false)
	g._sync(true)
	steps(4)

func opening_day(s,suffix:String) -> void:
	steps(195)
	key(KEY_E)
	steps(170)
	key(KEY_P)
	await process_frame
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_E)
	steps(180)
	key(KEY_E)
	steps(600)
	check(s.flow.stage=="walk" and not g.hud.has_node("OpeningStep") and g.world.nearby()=="","旧街不在角落教人走路")
	check(g.world.facing==1 and g.world._on_screen(g.world.pin("well")),"出门朝着可见的路障")
	await shot("walk"+suffix)
	var start:Vector2=s.feet
	key(KEY_E)
	g.command("follow_lesson")
	steps(25)
	check(s.feet==start and g.world.goal=="" and not s.flow.flags.has("lost"),"远处按 E 不代走")
	steps(25,-1)
	key(KEY_E)
	check(s.away() and s.flow.stage=="walk","没拿开店物资不能回家")
	if suffix=="":
		steps(80,1)
		check(g.world.nearby()=="well" and not g.hud.has_node("OpeningStep"),"走近路障")
		await shot("well")
		key(KEY_E)
	else: click(g.world.stage.to_global(Vector2(447,561)))
	steps(180)
	check(s.flow.flags.has("lost") and not g.hud.has_node("OpeningStep"),"就近交互或点路障")
	if suffix=="":
		steps(80,1)
		check(g.world.nearby()=="stall","走近水摊")
		await shot("stall")
		key(KEY_E)
	else: click(g.world.stage.to_global(Vector2(664,544)))
	steps(260)
	check(s.flow.flags.has("plan") and not g.hud.has_node("OpeningStep"),"就近交互或点水摊")
	await shot("box"+suffix)
	steps(60,1)
	start=s.feet
	key(KEY_E)
	steps(15)
	check(s.feet==start and not g.panel.visible and g.world.goal=="","走过木箱按 E 不代走")
	click(g.world.stage.to_global(Vector2(834,589)))
	steps(180)
	check(g.panel.page=="pack","点木箱边缘能走回木箱")
	key(KEY_ESCAPE)
	steps(8)
	key(KEY_E)
	check(g.panel.page=="pack" and not s.flow.complete(s),"未拿够时仍开箱")
	for it in s.inv.list_at("opening_box"):
		if it.kind in ["plank","fitting","electronic","open_plate"]:
			check(s.inv.move(it.id,"bag")=="","拿走建材 "+it.kind)
	key(KEY_ESCAPE)
	steps(8)
	check(s.flow.complete(s) and not s.inv.list_at("opening_box").is_empty(),"有建材但箱中还有东西")
	key(KEY_E)
	check(g.panel.page=="pack" and s.away(),"非空箱不误回家")
	key(KEY_F)
	key(KEY_ESCAPE)
	steps(185)
	check(s.inv.list_at("opening_box").is_empty() and not g.hud.has_node("OpeningStep"),"清空后不再提示回家")
	check(g.world._on_screen(g.world.pin("exit")) and g.world._on_screen(g.world.pin("opening_box")),"清空时街口和木箱同框")
	await shot("home"+suffix)
	key(KEY_E)
	check(g.panel.page=="pack" and g.panel.arg=="opening_box" and s.away(),"箱边按 E 仍开空箱")
	key(KEY_ESCAPE)
	steps(8)
	click(g.world.stage.to_global(g.world.pin("opening_box")))
	check(g.panel.page=="pack" and s.away(),"空箱可点开")
	key(KEY_ESCAPE)
	steps(8)
	click(g.world.stage.to_global(Vector2(231,554)))
	check(g.world.goal=="exit","点街口灯才开始走")
	steps(2,1)
	check(g.world.goal=="" and s.away(),"能打断回程")
	steps(25,-1)
	start=s.feet
	key(KEY_E)
	steps(15)
	check(s.away() and s.feet==start and g.world.goal=="","途中按 E 不代走")
	if suffix=="":
		steps(110,-1)
		check(g.world.nearby()=="exit" and s.away(),"走到街口再互动")
		await shot("entrance")
		key(KEY_E)
	else: click(g.world.stage.to_global(g.world.pin("exit")))
	steps(230)
	check(s.flow.stage=="setup" and not s.away(),"街口见到灯才能回家")

func first_shop(s,suffix:String) -> void:
	check(not g.hud.has_node("OpeningStep") and g.hud._unread,"回店仅在手机标出图纸")
	key(KEY_P)
	g.command("page/supply_log")
	g.command("lesson/prints")
	key(KEY_P)
	check(not g.panel._choices.any(func(b):return b.get_meta("intent","") in ["follow_task","page/supply_log"]),"收好图纸后不重复指挥施工")
	key(KEY_ESCAPE)
	travel("till")
	g.command("lesson/till")
	travel("shelf")
	g.command("lesson/shelf")
	travel("shelf")
	key(KEY_E)
	key(KEY_ESCAPE)
	travel("sign")
	travel("bed")
	g.command("settle")
	steps(163)
	check(g.notice.visible and not g.hud.has_node("OpeningStep") and "去翻" not in g.notice.text and "副柜" in g.notice.text,"开门前只交代东西放在哪儿")
	await shot("morning-gift"+suffix)
	g.command("follow_lesson")
	check(g.world.goal=="" and not g.panel.visible,"旧按钮不能代走到营业牌")
	travel("sign")
	g.command("open")
	for i in 360:
		g.step(1./60.)
		if g.panel.page=="dialog": break
	check(g.panel.page=="dialog" and s.day.day==2,"开店首客")
	g.panel.advance_line()
	g.command("goods")
	var item:String=s.inv.list_at("shelf")[0].id
	g.panel.sale_ids.assign([item])
	g.panel.set_meta("sale_versions",{item:s.trade.snapshot(s.inv,item)})
	g.command("sell_group")
	if s.day.shop=="open":
		travel("till")
		g.show_page("shutter")
		g.command("shut")
	steps(180)
	check(g.panel.page=="report" and s.trade.served>0,"首份打烊报告")
	g.command("ack")
	travel("door")
	key(KEY_E)
	steps(4)
	check(s.away() and not g.hud.has_node("OpeningStep"),"首夜不继续白天的教学")

func doorway(s,suffix:String) -> void:
	key(KEY_E)
	key(KEY_E)
	check(s.away() and g.panel.page=="retreat" and g.panel.arg=="door","连按交互没有结束今夜")
	check(button("back") and button("back").has_focus() and button("back").text=="继续夜探","默认返回街上")
	await shot("doorway"+suffix)
	key(KEY_ENTER)
	check(not g.panel.visible and s.away(),"回车安全取消")
	key(KEY_TAB)
	key(KEY_ESCAPE)
	steps(120)
	click(g.world.stage.to_global(g.world.pin("exit")))
	steps(5)
	check(g.panel.page=="retreat" and s.away(),"开包、等候和点门不消耗今夜")
	press("back")
	g.command("finish_at_door")
	check(not g.panel.visible and s.away(),"过期确认无效")
	key(KEY_E)
	press("finish_at_door")
	check(not s.away() and not s.flow.flags.has("hand_hint"),"明确回店，空手不报材料")

func night_walk(s,suffix:String) -> void:
	steps(207,1)
	check(s.harbor.trail.at=="laundry" and not g.world.still_at_door,"实际离开门前")
	travel(s.harbor.trail.current().bin)
	key(KEY_F)
	key(KEY_ESCAPE)
	check(s.inv.count_kind("screw")>0,"拿到螺丝")
	steps(32,1)
	key(KEY_E)
	key(KEY_ESCAPE)
	key(KEY_M)
	check(page_is("lanes"),"手捡旧纸图后可用 M 翻看")
	key(KEY_ESCAPE)
	steps(36,1)
	var stamina:float=s.body.stamina
	key(KEY_E)
	check(g.panel.page=="barrier" and button("back") and button("back").has_focus(),"钉板先选退后")
	await shot("gate"+suffix)
	key(KEY_ENTER)
	check(not g.panel.visible and s.body.stamina==stamina,"回车退后，不扣体力")

func note(s) -> bool:
	var entries:Array=s.day.log.filter(func(line):return "手作台" in line)
	return not s.away() and s.flow.flags.has("hand_hint") and entries.size()==1 and "明早" in entries[0] and "螺丝" in entries[0] and g.notice.visible and "手作台" in g.notice.text and g.notice.text.length()<30

func check_transition(label:String) -> void:
	var remaining:float=g.countdown
	var condition:float=g.hud._left
	var hidden:bool=g.world.transitioning()
	steps(2)
	await shot(label)
	for i in 60:
		if not g.world.transitioning(): break
		hidden=hidden and not g.notice.is_visible_in_tree() and not g.hud.is_visible_in_tree() and not g.beat_hud.is_visible_in_tree()
		hidden=hidden and not g.hud.get_node("mobile").is_visible_in_tree() and not g.hud.get_node("bag").is_visible_in_tree()
		steps(1)
	check(hidden and not g.world.transitioning(),"遮幕中不露日期、状态、图标和提示 "+label)
	check(g.notice.is_visible_in_tree() and g.hud.is_visible_in_tree() and g.hud.get_node("mobile").is_visible_in_tree() and g.hud.get_node("bag").is_visible_in_tree(),"转场结束显示场景及提示 "+label)
	check(g.countdown==remaining and g.hud._left==condition,"遮幕期间阅读时间不流逝 "+label)

func help_text() -> String:
	key(KEY_F1)
	for b in g.panel._choices:
		if b.text=="夜探":
			click(b.get_global_rect().get_center())
			break
	var text:=""
	for label in g.panel.card.find_children("*","Label",true,false):
		text+=label.text
	return text

func review(large:bool) -> void:
	g.command("new")
	g.panel.instant=true
	g._apply_access({"large":large,"ink":large,"quiet_motion":true})
	var suffix:="-large" if large else ""
	var t=g.s.harbor.trail
	for seed_value in range(1,101):
		if "screw" in t.cargo(t.SEGMENTS.laundry.bin,2,seed_value):
			g.s.draw_seed=seed_value
			break
	await opening_day(g.s,suffix)
	await first_shop(g.s,suffix)
	var door:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	await doorway(g.s,suffix)
	resume(door)
	key(KEY_E)
	check(g.panel.page=="retreat" and g.s.away(),"门口续玩也有保护")
	key(KEY_ESCAPE)
	check("旧纸图" not in help_text(),"未捡到地图时不预告")
	key(KEY_F1)
	await night_walk(g.s,suffix)
	var field:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	steps(247,-1)
	travel("exit")
	check(note(g.s),"走回店门一键结算，日志与提示都交代去处和时间")
	await check_transition("return-cut"+suffix)
	steps(16)
	await shot("arrive"+suffix)
	check(not g.world.places.has("handbench"),"深夜手作台没开灯")
	check(g.world._verb("door")!="出门","归来后不再提示今夜能出门")
	check(g.notice.visible and g.notice.get_global_rect().end.y<g.hud.get_node("mobile").get_global_rect().position.y,"归来提示不和手机图标重叠")
	key(KEY_P)
	press("page/bulletin")
	await shot("notes"+suffix)
	check(not button("page/management") and not button("desk/make:0:kit"),"打烊的手作台不留空入口")
	press("page/bulletin:1")
	check(button("page/bulletin:0")!=null,"固定位置翻回最新")
	press("page/bulletin:0")
	key(KEY_ESCAPE)
	press("page/shop_rank")
	check(button("desk/rack") and button("desk/rack").disabled and "明早" in button("desk/rack").accessibility_name,"今晚只显示开工时间")
	await shot("closed-workshop"+suffix)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	travel("bed")
	g.command("settle")
	steps(60)
	check(g.world.places.has("handbench"),"实际带回材料后工位可用")
	if g.world.places.has("handbench"):
		var at:Vector2=g.world.stage.to_global(g.world.pin("handbench"))
		await shot("bench-morning"+suffix)
		click(at)
		steps(158)
		check(g.panel.page=="desk" and g.world.nearby()=="handbench","点桌上工具，走到工位")
		key(KEY_ESCAPE)
		steps(12)
		check(not g.panel.visible,"从工具桌开工，取消回到桌边")
		key(KEY_E)
		check(g.panel.page=="desk","桌旁按键复访")
		key(KEY_ESCAPE)
	key(KEY_P)
	await shot("first-materials"+suffix)
	if g.s.flow.unread(g.s):
		check(button("page/mail") and button("page/mail").has_focus(),"未读短信仍有焦点")
		press("page/mail")
		key(KEY_ESCAPE)
	check(button("desk/make:0:kit") and button("desk/make:0:kit").has_focus(),"读信后焦点落到新配方")
	press("desk/make:0:kit")
	check(g.panel.page=="desk" and g.panel.arg=="make:0:kit","首次带回材料，主页可直达对应配方")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","退出后回主页")
	press("page/shop_rank")
	check(not button("page/management") and button("desk/rack") and button("desk/rack").has_focus(),"店铺直接进工位")
	await shot("workshop"+suffix)
	press("desk/rack")
	check(g.panel.page=="desk","睡醒后从同一入口开工")
	await shot("desk"+suffix)
	key(KEY_ESCAPE)
	check(g.panel.page=="shop_rank","返回原来的店铺")
	key(KEY_ESCAPE)
	press("page/bulletin")
	for i in 16:
		if button("desk/make:0:kit") or not button("page/bulletin:"+str(i+1)): break
		press("page/bulletin:"+str(i+1))
	var origin:String=g.panel.arg
	await shot("recipe-link"+suffix)
	press("desk/make:0:kit")
	check(g.panel.page=="desk" and g.panel.arg=="make:0:kit","从日志直达原配方")
	await shot("recipe"+suffix)
	key(KEY_ESCAPE)
	check(g.panel.page=="bulletin" and g.panel.arg==origin,"回到同一条日志")
	check(g.s.flow.flags.hand_hint=="screw","记录带回的实物")
	var notebook:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	resume(notebook)
	check(g.s.flow.flags.hand_hint=="screw","续玩保留手作记录")
	var invalid:Dictionary=notebook.duplicate(true)
	invalid.flow.flags.hand_hint=true
	check(not Main.Session.new().restore(invalid),"无效材料记录不能续玩")
	const Craft=preload("res://shop/handcraft.gd")
	for part in Craft.DISCOVERY:
		g.s.flow.flags.hand_hint=part
		var recipe:String=Craft.DISCOVERY[part]
		g.s.day.record(Craft.hint(g.s,part))
		g.show_page("bulletin")
		if not button("desk/make:0:"+recipe): g.show_page("bulletin","1")
		check(button("desk/make:0:"+recipe)!=null,"回看对应成品 "+part)
		if part=="cell": await shot("lamp"+suffix)
		g.panel.clear()
	resume(field)
	g.s.finish(false)
	check(not g.s.flow.flags.has("hand_hint"),"撤退不把退回的东西认作材料")
	resume(field)
	g.s.flow.flags.hand_hint="screw"
	check("手作台" not in g.s.finish(true),"已经认出过材料，后续夜探不再重复")
	resume(field)
	check(g.s.inv.add("flashlight","bag",55,"旧手电")!="","带上手电")
	var text:=help_text()
	check("旧纸图" in text and "换手持" in text,"拿到地图和装备后能查按键")
	await shot("help"+suffix)
	key(KEY_F1)
	resume(field)
	t=g.s.harbor.trail
	t.arrive("pump")
	t.road={"line":0,"index":29}
	g.s.level=g.s.harbor.TrailRun.Decks.street(g.s)
	g.s.feet=Vector2(827,765-g.s.level*150)
	g._sync(true)
	key(KEY_E)
	check(note(g.s),"站台回店也能认出带回的材料")
	await check_transition("platform-cut"+suffix)
	check(g.s.finish(true)=="" and note(g.s),"重复结算不再登记")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for large in [false,true]: await review(large)
	g.queue_free()
	await create_timer(.25).timeout
	print("First guidance ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<100))
