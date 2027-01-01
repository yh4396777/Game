extends "res://tests/trail_map.gd"
const Home=preload("res://world/west_lane_home.gd")

func drag(at:Vector2,down:bool)->void:
	var ev:=InputEventMouseButton.new()
	ev.position=at
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=down
	root.push_input(ev,true)

func slide(at:Vector2)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=at
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(ev,true)

func point(at:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	root.push_input(e,true)

func read(card,item:Dictionary)->void:
	var at:Vector2=card._print_frame()*item.place*item.rect.get_center()
	point(at)
	check(card._gloss.line==item.zh,"字与译文同处 "+item.text)
	if card._gloss.visible:
		check(not card._gloss.get_rect().has_point(at) and card._gloss.size.y<112.,"短行不挡字也不纵向撑开")

func wait_turn(card)->void:
	if card._paper._anim and card._paper._anim.is_running():
		card._paper._anim.custom_step(.65)
	await process_frame

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g._apply_access({"quiet_motion":false,"show_keys":false})
	var m=g.world
	var home:Home=m.house._home
	m.markers=false
	for i in 202: g.step(1./60.)
	await process_frame
	check(m.nearby()=="bedside","起身先够到手机")
	check(not home.has_print and m.places.family_print[2]=="床头的住院单" and m._verb("family_print")=="翻看住院单","拍照以前没有合照")
	await shot("wall")
	g.show_page("family_print")
	check(not g.panel.visible,"不能隔着床取住院单")
	check(m.at_pointer(Home.PHOTO)=="family_print","墙面实物可取")
	click(m.stage.to_global(Home.PHOTO))
	for i in 260:
		if g.panel.visible: break
		g.step(1./60.)
	check(g.panel.page=="family_print" and home.photo_lifted,"走近取下")
	if g.panel.page!="family_print":
		print(m.goal," ",m.nearby()," ",g.s.feet)
		quit(1)
		return
	var before:Dictionary=g.s.dump().duplicate(true)
	var card=g.panel.get_child(0)
	check(card._sun==null and not button("switch"),"没照过相时不露出合照的入口")
	check(not card._paper.back and "573-0914" in card.accessibility_name and "第四晚" in card.accessibility_name and "右灯" not in card.accessibility_name,"正面只读住院单")
	check(not g.panel._choices.any(func(b): return b.visible),"未见米洛时只有住院单")
	await shot("front")
	check(not card._gloss.visible,"原件没有常驻译文")
	for line in card._ink.lines: read(card,line)
	point(Vector2(230,155))
	check(not card._gloss.visible,"离开字面就收起")
	key(KEY_T)
	check(card._gloss.line=="东岸康复院","键盘读第一行")
	key(KEY_TAB)
	check(card._gloss.line=="义肢科　住院通话单","翻到下一条原文")
	await shot("front-cn")
	point(Vector2(352,814))
	check(not card._gloss.visible and not card._paper.back,"译文收回，纸页不动")
	drag(Vector2(575,375),true)
	slide(Vector2(815,366))
	check(card._paper.held and card._paper.angle>1.,"拖动跟手")
	key(KEY_T)
	check(not card._gloss.visible,"拖纸时不换字")
	await shot("edge")
	g._background(true)
	drag(Vector2(1000,424),false)
	g._background(false)
	check(not card._paper.held and card._paper.angle==0.,"失焦松手，原面不动")
	drag(Vector2(808,405),true)
	slide(Vector2(1030,370))
	click(Vector2(950,378),MOUSE_BUTTON_RIGHT)
	drag(Vector2(960,410),false)
	check(g.panel.visible and not card._paper.held and not card._paper.back,"拖动中右键松手不结算翻面")
	key(KEY_SPACE)
	key(KEY_R)
	g._background(true)
	g._background(false)
	check(not card._paper._moving() and not card._paper.back and is_zero_approx(card._paper.angle),"翻到一半失焦回到原面")
	key(KEY_SPACE)
	key(KEY_SPACE)
	await wait_turn(card)
	check(card._paper.back and is_equal_approx(card._paper.angle,PI) and "2083" in card.accessibility_name and "右灯" in card.accessibility_name and "铆钉" in card.accessibility_name,"重复按键只翻一次，可读到桥灯和铆钉")
	await shot("reverse")
	key(KEY_Z)
	check(card._paper.near and not button("zoom"),"键盘放大旧画")
	await shot("zoom")
	read(card,card._ink.lines[0])
	check(card._gloss.line=="东岸　2083 年" and card._paper.near and card._paper.back,"指到背面的章，只读年份")
	await shot("zoom-cn")
	key(KEY_R)
	await wait_turn(card)
	check(not card._gloss.visible and card._paper.near and not card._paper.back,"翻回正面只保留倍率")
	for line in card._ink.lines: read(card,line)
	await shot("zoom-front-cn")
	click(Vector2(810,401),MOUSE_BUTTON_WHEEL_DOWN)
	check(not card._paper.near,"滚轮放回原大小")
	key(KEY_ESCAPE)
	check(not g.panel.visible and not home.photo_lifted and before==g.s.dump(),"住院单归位，不代取手机")
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	key(KEY_E)
	check(g.panel.page=="family_print","键盘重看")
	card=g.panel.get_child(0)
	check(card._paper.angle==0. and not card._gloss.visible,"重看从英文正面开始")
	await shot("front-large")
	key(KEY_T)
	await shot("front-large-cn")
	key(KEY_T)
	drag(Vector2(437,350),true)
	slide(Vector2(966,385))
	drag(Vector2(966,385),false)
	check(card._paper.back and "两颗铆钉" in card.accessibility_name and "花布鞋" in card.accessibility_name,"减弱动态翻面")
	await shot("reverse-large")
	key(KEY_T)
	await shot("reverse-large-cn")
	click(Vector2(804,475))
	check(card._paper.back,"轻点旧画不误翻面")
	click(Vector2(94,481))
	check(not g.panel.visible and not home.photo_lifted,"鼠标放回")
	g.s.flow.stage="trading"
	g.s.flow.acknowledged=1
	g.s.day.shop="closed"
	g.s.feet=Vector2(284,465)
	g._sync(true)
	check(m.nearby()=="bed","夜里走到床前仍可睡觉")
	check(m.at_pointer(Vector2(266,433))=="bed","床不被住院单遮住")
	# 只为检视构造拍照后的进度，不写档、不替玩家结算合影。
	g.s.pickup.photo_on=g.s.day.day
	g.s.feet=Vector2(338,465)
	g._sync(true)
	check(home.has_print and m.places.family_print[2]=="合照和住院单","拍照后两件都在墙上")
	await shot("wall-print")
	g.s.feet=Vector2(250,465)
	g._sync(true)
	key(KEY_E)
	if g.panel.page!="family_print":
		check(false,"拍过合照后从床头再开")
		quit(1)
		return
	card=g.panel.get_child(0)
	before=g.s.dump().duplicate(true)
	check(card._photo and card._sun.visible and "米洛" in card.accessibility_name and not button("switch"),"合照在最上面，可以换回住院单")
	await shot("sunny")
	key(KEY_T)
	check(not card._gloss.visible,"不在合照上翻译住院单")
	click(Vector2(1001,147))
	check(not card._photo and not card._paper.back,"可直接拿住相纸后面的住院单")
	click(Vector2(1310,372))
	check(card._photo,"再点露出的相纸换回来")
	click(Vector2(781,365))
	check(card._close and not card._paper.visible,"点合照放大")
	await shot("sunny-zoom")
	key(KEY_Z)
	check(not card._close and card._paper.visible,"键盘放远合照")
	key(KEY_F)
	check(not card._photo and not card._paper.back,"仍能看住院单正面")
	key(KEY_T)
	check(card._gloss.line=="东岸康复院","夹着合照仍能看中文")
	await shot("return-with-photo")
	key(KEY_R)
	check(card._paper.back and "右灯" in card.accessibility_name and "2083" in card.accessibility_name,"仍能看旧画")
	click(Vector2(1310,372))
	check(card._photo and card._paper.back and not card._gloss.visible,"只换上合照，不改住院单朝向，清掉浮字")
	key(KEY_SPACE)
	check(not card._photo and card._paper.back,"键盘换回原来的旧画")
	click(Vector2(808,412),MOUSE_BUTTON_WHEEL_UP)
	check(card._paper.near and not card._sun.visible,"放大旧画时合照收在纸后")
	click(Vector2(801,424),MOUSE_BUTTON_RIGHT)
	check(not g.panel.visible and not home.photo_lifted and before==g.s.dump(),"两件都归位，不改剧情和库存")
	key(KEY_E)
	card=g.panel.get_child(0)
	check(card._photo and not card._close and not card._paper.back,"重访恢复整叠纸")
	key(KEY_ESCAPE)
	g.s.pickup.photo_on=0
	g._sync(true)
	check(not home.has_print and m.places.family_print[2]=="床头的住院单","同一个机位切回拍照前，墙上合照不残留")
	g.queue_free()
	await process_frame
	await create_timer(.15).timeout
	print("Family print ",checks," checks, ",failed," failed")
	quit(int(failed>0))
