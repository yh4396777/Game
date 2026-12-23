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
	g.queue_free()
	await create_timer(.15).timeout
	print("Field detail ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<25))
