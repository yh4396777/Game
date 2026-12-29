extends "res://tests/trail_map.gd"
## 走到店门小铃，核对触碰前置、夹页、重访和退出后的原场景。
const Detail = preload("res://ui/field_detail.gd")
const Content = preload("res://core/content.gd")
const Layout = preload("res://raid/trail_layout.gd")
var book := Content.table("trail_stories")

func inspect(id: String) -> void:
	var s = g.s
	var prop: Dictionary = book.objects[id]
	s.harbor.trail.arrive(prop.segment)
	s.level = Layout.base(prop.segment)
	s.feet = Vector2(prop.x,765-150*s.level)
	g._sync(true)
	g.step(.01)
	g.interact("story_"+id)
	check(g.panel.page=="field_detail" and g.panel.arg=="story_"+id,"打开 "+id)

func detail() -> Detail:
	return g.panel.get_child(0) as Detail

func papers(stories) -> void:
	g.world.markers=false
	g._apply_access({"show_keys":false,"large":false,"ink":false,"quiet_motion":false})
	for id in ["receipt","oar","mast","splice"]:
		inspect(id)
		check(detail()._leaf and not detail()._leaf.seen and not detail()._reverse and not stories.read.has(id),"只看封皮，不提前露出内容 "+id)
		await shot("detail-"+id+"-early")
		key(KEY_ESCAPE)
	for id in ["desk","lightbox","mast","splice","knot","lost","kite_request","ticket"]:
		inspect(id)
		detail()._process(.6)
		check(stories.read.has(id),"实物首读 "+id)
		if detail()._leaf: await shot("detail-"+id)
		key(KEY_ESCAPE)
	inspect("ticket")
	var pages:Array=stories.map_ids()
	detail()._process(.6)
	click(detail()._flip.get_global_rect().get_center())
	await create_timer(.4).timeout
	check(detail()._reverse.visible and "请让座" in detail()._face_text.text and pages==stories.map_ids(),"车票翻背不重复收图")
	await shot("detail-ticket-return")
	key(KEY_ESCAPE)

func fittings(stories) -> void:
	g.world.markers=false
	g._apply_access({"show_keys":false,"large":false,"ink":false,"quiet_motion":false})
	for id in ["float","tap","shift_bell"]:
		inspect(id)
		check(detail()._fitting and not detail()._fitting.seen and not stories.read.has(id),"提前到达不显示通水或试铃 "+id)
		await shot("detail-"+id+"-before")
		key(KEY_ESCAPE)
	for id in ["sluice_wheel","float","ice","tap","punch","roof_wire","spindle","receipt","shift_bell"]:
		inspect(id)
		check(stories.read.has(id),"按顺序才能见结果 "+id)
		detail()._process(.6)
		if id in ["tap","float","shift_bell","punch","receipt"]: await shot("detail-"+id)
		key(KEY_ESCAPE)
	g._apply_access({"show_keys":false,"large":true,"ink":true,"quiet_motion":true})
	for id in ["gauge","float","tap","shift_bell"]:
		inspect(id)
		check(detail()._fitting and detail()._fitting.seen and detail().phase==1. and not detail().is_processing(),"大字静态重访 "+id)
		await shot("detail-"+id+"-large")
		key(KEY_ESCAPE)
	for latch in ["anchor","tram","hoist","beacon"]: g.s.harbor.trail.opened[latch]=true
	inspect("oar")
	check(detail()._leaf.seen,"过闩后能看花卷的签名")
	await shot("detail-oar-large")
	key(KEY_ESCAPE)
	inspect("receipt")
	var recorded:Dictionary=stories.dump().duplicate(true)
	click(detail()._flip.get_global_rect().get_center())
	check(detail()._reverse.visible and "铜丝" in detail()._face_text.text and recorded==stories.dump(),"检修单背后可看领料数量")
	await shot("detail-receipt-back-large")
	key(KEY_ESCAPE)
	inspect("cat")
	check(detail()._fitting.seen and stories.read.has("cat"),"花卷送回铃舌后才挂上")
	await shot("detail-bell-return")
	key(KEY_ESCAPE)

func supper(stories) -> void:
	g.world.markers=false
	g._apply_access({"show_keys":false,"large":false,"ink":false,"quiet_motion":false})
	for id in ["wage_ticket","apron_lamp","meal_basket","supper_bell"]:
		inspect(id)
		check(not detail()._supper.ticket and not detail()._supper.pending and not detail()._supper.seen,"先到不出票 "+id)
		key(KEY_ESCAPE)
	for id in ["pier_tape","apron_lamp"]:
		inspect(id)
		detail()._process(.6)
		await shot("detail-"+id)
		key(KEY_ESCAPE)
	for large in [false,true]:
		g._apply_access({"show_keys":false,"large":large,"ink":large,"quiet_motion":large})
		var suffix:="-large" if large else ""
		inspect("meal_basket")
		detail()._process(.6)
		var kept:Dictionary=stories.dump().duplicate(true)
		check(detail()._supper.ticket and detail()._front.visible and not detail()._reverse.visible and "我妈" in detail()._face_text.accessibility_name and "我儿" not in detail()._face_text.accessibility_name,"学徒写在正面")
		check("dry dock" in book.objects.meal_basket.front_ink and "干船坞" in detail()._face_text.text.replace("\n",""),"正面英文字迹和中文译文都通往干船坞")
		await shot("detail-meal-front"+suffix)
		if large:
			detail()._flip.grab_focus()
			key(KEY_ENTER)
		else:
			click(detail()._flip.get_global_rect().get_center())
			await create_timer(.36).timeout
		check(detail()._reverse.visible and "我儿" in detail()._face_text.accessibility_name and "我妈" not in detail()._face_text.accessibility_name,"翻面只见母亲的字")
		check("granary" in book.objects.meal_basket.back_ink and "粮仓外沿" in detail()._face_text.text.replace("\n",""),"背面英文和中文译文都通往粮仓外沿")
		click(Vector2(320,532))
		check(detail()._near and "我儿" in detail()._face_text.accessibility_name,"放大不翻回去，朗读跟着当前面")
		await shot("detail-meal-reverse"+suffix)
		click(Vector2(320,532),MOUSE_BUTTON_RIGHT)
		check(not g.panel.visible and stories.dump()==kept,"看完不交票")
		for id in ["supper_bell","wage_ticket"]:
			inspect(id)
			check(detail()._supper.pending and not detail()._supper.seen and button("back").has_focus(),"交票前先收手 "+id)
			await shot("detail-"+id+"-preview"+suffix)
			key(KEY_ENTER)
			check(not g.panel.visible and stories.dump()==kept,"回车不代作决定 "+id)
	inspect("wage_ticket")
	press("field_choice/story_wage_ticket")
	check(detail()._supper.seen and detail()._supper.first and not detail()._supper.pending,"拉闸后才有赔煤单")
	await shot("detail-fingerprint")
	key(KEY_ESCAPE)
	var final_read:Dictionary=stories.dump().duplicate(true)
	for id in ["wage_ticket","meal_basket","supper_bell"]:
		inspect(id)
		check(not detail()._supper.first and not detail()._supper.ticket and not detail()._supper.pending and stories.dump()==final_read,"重访不再出票 "+id)
		await shot("detail-"+id+"-return")
		key(KEY_ESCAPE)

func run() -> void:
	g = Main.new()
	g.sandbox = true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	var s = g.s
	s.flow.stage = "trading"
	s.flow.rank = 2
	s.inv.opening_kit = false
	s.day.day = 8
	s.day.hour = 18
	s.day.shop = "closed"
	s.flow.acknowledged = 8
	s.level = 1
	s.feet = Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="","能出发")
	g._sync(true)
	var stories = s.harbor.trail.stories
	g.world.request("story_cat")
	for n in 720:
		g.step(1./60.)
		if g.world.goal=="": break
	check(g.panel.page=="field_detail","靠近小铃进入特写")
	if g.panel.page!="field_detail":
		quit(1)
		return
	check(detail().kind=="bell" and detail().is_processing(),"铜铃有短摆动")
	check(g.panel.get_meta("field_line")==book.objects.cat.before and stories.dump().is_empty(),"前置不透出谜底")
	var at: Vector2 = s.feet
	g.step(.4,1)
	check(s.feet==at and g.world.visible and not g.world.active,"阅读时保留街景，停止移动")
	await shot("detail-bell")
	press("back")
	check(not g.panel.visible and s.feet==at,"点击回到原地")
	inspect("gauge")
	detail()._process(.6)
	check(detail().phase==1. and not detail().is_processing(),"画面归静")
	await shot("detail-wheel")
	key(KEY_ENTER)
	check(not g.panel.visible,"回车收起")
	inspect("ice")
	click(Vector2(1130,745),MOUSE_BUTTON_RIGHT)
	check(not g.panel.visible,"动画中右键收起")
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	inspect("coat")
	check(not detail().is_processing() and detail().phase==1.,"减弱动效直接呈现终态")
	check(stories.map_ids()==["lanes"] and stories.read.has("coat"),"纸图和发现已记录")
	check(g.panel.get_meta("field_line").ends_with(book.objects.coat.line),"纸图与首读内容")
	await shot("detail-photo-large")
	key(KEY_ESCAPE)
	check(not g.panel.visible and s.harbor.trail.at=="laundry","Esc 收起留在晾衣巷")
	inspect("coat")
	check(g.panel.get_meta("field_line")==book.objects.coat.after and stories.map_ids()==["lanes"],"重访无重复夹页")
	key(KEY_E)
	check(not g.panel.visible,"互动键收起")
	inspect("negative")
	check(detail().kind=="lamp","灯箱")
	key(KEY_ESCAPE)
	check(Main.KeyMap.rebind(KEY_E, KEY_U)=="","互动键改绑")
	inspect("kite_tail")
	key(KEY_E)
	check(button("back") and button("back").text.begins_with("U"),"同步返回键位")
	key(KEY_U)
	check(not g.panel.visible,"改键收起")
	Main.KeyMap.restore({})
	await papers(stories)
	await fittings(stories)
	await supper(stories)
	g.queue_free()
	await create_timer(.15).timeout
	print("Field detail ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<25))
