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

func _read_point(point:Vector2,dragging:=false) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	if dragging: motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)

func _read_line(index:int,word:String) -> void:
	var view:=detail()
	_read_point(view._point(view._page().center(index)))
	check(view._gloss.visible and word in view._gloss.line,"只翻译指向的原文 "+word)

func _turn_page() -> void:
	var center:=detail()._stage.get_center()
	var end:=center+Vector2(172,-21)
	_left_edge(center,true)
	_read_point(end,true)
	check(detail()._drag and detail()._gloss.line.is_empty(),"翻转期间收起翻译")
	_left_edge(end,false)

func _pad(id:JoyButton) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=id
		event.pressed=down
		root.push_input(event,true)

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
	check(not button("back") and not detail()._gloss.visible,"车票只有原件")
	_read_line(1,"风井口")
	_read_point(Vector2(18,25))
	check(detail()._gloss.line=="","离开原文立即收起")
	click(detail()._stage.get_center())
	check(not detail()._near and detail()._front.visible,"轻碰不误翻")
	_turn_page()
	await create_timer(.4).timeout
	_read_line(1,"请给")
	check(detail()._reverse.visible and pages==stories.map_ids(),"车票翻背不重复收图")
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
	_pad(JOY_BUTTON_X)
	_pad(JOY_BUTTON_Y)
	check("领料单" in detail()._gloss.line,"手柄读当前面")
	_read_line(1,"半斤铜丝")
	check(detail()._reverse.visible and recorded==stories.dump(),"检修单背后可看领料数量")
	await shot("detail-receipt-back-large")
	key(KEY_ESCAPE)
	inspect("cat")
	check(detail()._fitting.seen and stories.read.has("cat"),"花卷送回铃舌后才挂上")
	await shot("detail-bell-return")
	key(KEY_ESCAPE)

func _pad_take(down:bool)->void:
	var ev:=InputEventJoypadButton.new()
	ev.button_index=JOY_BUTTON_A
	ev.pressed=down
	root.push_input(ev,true)

func _check_pulling(id:String,suffix:String,stories,kept:Dictionary)->void:
	inspect(id)
	var view:=detail()
	var item:=view._supper
	var intent:="field_choice/story_"+id
	check(item.pending and not item.seen and g.panel._choices.is_empty() and view.has_focus(),"无按钮，与实物对焦 "+id)
	check("按住" in view.accessibility_description and "半天工钱" in view.accessibility_name,"代价与手势可朗读 "+id)
	check(not view._hint.visible and not view._gloss.visible,"自动焦点不代问 "+id)
	var text:String=g.panel.get_meta("field_line")
	check("半天工钱" in text and ("煤钱" in text)==(id=="wage_ticket") and not "他妈" in text and not "饭债" in text and not "书钱" in text,"只说眼前的账 "+id)
	await shot("detail-"+id+"-preview"+suffix)
	key(KEY_ENTER)
	g.command(intent)
	check(g.panel.visible and stories.dump()==kept and item.travel==0.,"回车、旧命令不能代作决定 "+id)
	_read_line(0,"晚饭" if item.bell() else "退票")
	_read_line(1,"半天" if item.bell() else "晚饭")
	click(view._point(item.handle(0.)),MOUSE_BUTTON_WHEEL_UP)
	check(view._near,"凑近原物 "+id)
	_read_line(0,"晚饭" if item.bell() else "退票")
	await shot("detail-"+id+"-read"+suffix)
	click(view._point(item.handle(0.)),MOUSE_BUTTON_WHEEL_DOWN)
	var start:=view._point(item.handle(0.))
	var mid:=view._point(item.handle(.51))
	var end:=view._point(item.handle(1.))
	_read_point(start)
	check(view.handle_cursor(start)==Input.CURSOR_POINTING_HAND and not view._hint.visible,"关提示仍可抓住 "+id)
	_left_edge(start,true)
	_read_point(mid,true)
	check(item.travel>.42 and item.travel<.6 and not view._gloss.visible,"半程跟手 "+id)
	await shot("detail-"+id+"-half"+suffix)
	_left_edge(mid,false)
	check(item.travel==0. and stories.dump()==kept,"半途松手复位 "+id)
	for kind in ["focus","outside","escape","other","no_move","miss"]:
		_left_edge(Vector2(970,477) if kind=="miss" else start,true)
		if kind!="no_move": _read_point(end,true)
		match kind:
			"focus":
				root.focus_exited.emit()
				root.focus_entered.emit()
			"outside": _read_point(Vector2(1512,183),true)
			"escape": key(KEY_ESCAPE)
			"other": click(end,MOUSE_BUTTON_RIGHT)
		_left_edge(end,false)
		check(item.travel==0. and stories.dump()==kept and g.panel.visible,"复位 %s %s"%[kind,id])
	key(KEY_F1)
	check(view._hint.visible and "按住" in view._hint.text,"按需查看操作 "+id)
	key(KEY_F1)
	check(not view._hint.visible,"主动说明可收起 "+id)
	_pad_take(true)
	view._process(.18)
	_pad_take(false)
	check(item.travel==0. and stories.dump()==kept,"手柄早松复原 "+id)
	_pad_take(true)
	view._process(.9)
	_pad(JOY_BUTTON_B)
	_pad_take(false)
	check(item.travel==0. and stories.dump()==kept and g.panel.visible,"手柄到底还能反悔 "+id)
	_left_edge(start,true)
	_read_point(end,true)
	check(item.travel==1. and not view.accepts_choice("story_"+id) and not view._hint.visible and stories.dump()==kept,"到底松手前还没交票 "+id)
	await shot("detail-"+id+"-down"+suffix)
	_read_point(start,true)
	_left_edge(start,false)
	check(item.travel==0. and stories.dump()==kept,"扳回去不交票 "+id)
	key(KEY_ESCAPE)
	check(not g.panel.visible and stories.dump()==kept,"回到原地 "+id)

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
		if id=="apron_lamp":
			for i in detail()._page().lines.size(): _read_line(i,["饭票","半天","开火","退票的煤钱","当班帮厨"][i])
		key(KEY_ESCAPE)
	for large in [false,true]:
		g._apply_access({"show_keys":false,"large":large,"ink":large,"quiet_motion":large})
		var suffix:="-large" if large else ""
		inspect("meal_basket")
		detail()._process(.6)
		var kept:Dictionary=stories.dump().duplicate(true)
		var center:=detail()._stage.get_center()
		check(detail()._supper.ticket and detail()._front.visible and not detail()._gloss.visible,"学徒的字先露出原文")
		_read_line(2,"干船坞")
		_read_line(3,"我妈")
		await shot("detail-meal-front"+suffix)
		if large: key(KEY_SPACE)
		else:
			_turn_page()
			await create_timer(.36).timeout
		check(detail()._reverse.visible and not detail()._gloss.visible,"翻面先收起原来的译文")
		_read_line(2,"粮仓外沿")
		_read_line(3,"我儿")
		click(center,MOUSE_BUTTON_WHEEL_UP)
		check(detail()._near and detail()._reverse.visible,"滚轮放大仍在背面")
		_read_line(3,"我儿")
		root.focus_exited.emit()
		check(not detail()._gloss.visible,"失焦收起释读")
		root.focus_entered.emit()
		key(KEY_T)
		check(detail()._gloss.line=="退票存根","键盘按当前纸面逐行读")
		await shot("detail-meal-reverse"+suffix)
		click(Vector2(320,532),MOUSE_BUTTON_RIGHT)
		check(not g.panel.visible and stories.dump()==kept,"看完不交票")
		for id in ["supper_bell","wage_ticket"]:
			await _check_pulling(id,suffix,stories,kept)
	g._apply_access({"show_keys":true,"large":true,"ink":true,"quiet_motion":true})
	inspect("wage_ticket")
	var view:=detail()
	var start:=view._point(view._supper.handle(0.))
	check(Main.KeyMap.rebind(KEY_E,KEY_U)=="","拉闸互动键改绑")
	key(KEY_E)
	check(view._grip==Detail.Grip.NONE and g.panel.visible,"旧互动键不能动闸")
	var ev:=InputEventKey.new()
	ev.keycode=KEY_U
	ev.physical_keycode=KEY_U
	ev.pressed=true
	root.push_input(ev,true)
	view._process(.27)
	check(view._supper.travel>.25 and "U" in view.accessibility_description,"改键与朗读同步")
	ev.pressed=false
	root.push_input(ev,true)
	check(view._supper.travel==0. and g.panel.visible,"改键松开能退回")
	Main.KeyMap.restore({})
	_read_point(start)
	check(view._hint.visible and not view._gloss.visible,"只指到铜柄才显示动作")
	click(start,MOUSE_BUTTON_WHEEL_UP)
	start=view._point(view._supper.handle(0.))
	var end:=view._point(view._supper.handle(1.))
	_left_edge(start,true)
	_read_point(end,true)
	check(view._hint.visible and "松手" in view._hint.text,"扳到头给出松手的决定")
	await shot("detail-wage_ticket-release")
	_left_edge(end,false)
	_left_edge(end,false)
	check(detail()._supper.seen and detail()._supper.first and not detail()._supper.pending,"拉闸后才有赔煤单")
	await shot("detail-fingerprint")
	_read_line(0,"退票")
	await shot("detail-fingerprint-refunds")
	for i in 5: _read_line(i+1,["煤钱","当班","工钱","下个月","领班"][i])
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
	click(Vector2(42,450))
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
	check(g.panel.visible and not button("back"),"改键后旧互动键不收起")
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
