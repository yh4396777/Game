extends "res://tests/trail_map.gd"
## 从床头走到首夜归来。经同一夜的存档分岔，分别验证取消、空手、受伤和站台。
const Gesture=preload("res://tests/shop_gesture.gd")
const Notes=preload("res://story/journal.gd")
const Journal=preload("res://ui/journal.gd")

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
	check(Main.Threshold.approach(g.world,"bedside")==["拿起手机",KEY_E],"床头只提示取手机")
	key(KEY_E)
	steps(170)
	check(g.hud._phone_task=="" and g.hud._unread and s.flow.guide(s)=="closet_home","拒赔短信可晚点读，下一步能拿包")
	key(KEY_P)
	await process_frame
	key(KEY_ENTER)
	check(g.panel.page=="mail" and g.panel.arg=="opening","读海通的拒赔消息")
	await shot("amos-opening"+suffix)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_E)
	steps(180)
	check(Main.Threshold.approach(g.world,"door")==["下楼",KEY_S] and g.hud._phone_task=="","背包上肩后目标在楼下")
	await shot("stairs"+suffix)
	key(KEY_E)
	steps(600)
	check(s.flow.stage=="walk" and not g.hud.has_node("OpeningStep") and g.world.nearby()=="","旧街不在角落教人走路")
	check(g.world.facing==1 and g.world._on_screen(g.world.pin("well")),"出门朝着可见的路障")
	check(Main.Threshold.approach(g.world,"well")[1]==KEY_D,"从来路向右，不提示隔空操作")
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
		g._apply_access({"quiet_motion":false})
		steps(33,1)
		check(g.world.nearby()=="well" and s.feet.x<g.world.places.well[0] and not g.hud.has_node("OpeningStep"),"走近路障")
		await shot("well")
		key(KEY_E)
		steps(1,-1)
		check(g.world.goal=="" and not s.flow.flags.has("lost"),"按反方向可以取消最后几步")
		var initial_scale:float=g.world.stage.scale.x
		key(KEY_E)
		for i in 12:
			steps(1,1)
			if g.world.goal=="": break
		check(g.world.building.opening.scene=="well" and s.feet.x==460.,"边向前走边按 E 仍能停在井沿")
		await drop_glasses(s,initial_scale)
		g._apply_access({"quiet_motion":true})
	else: click(g.world.stage.to_global(Vector2(447,561)))
	steps(180)
	check(s.flow.flags.has("lost") and not g.hud.has_node("OpeningStep"),"就近交互或点路障")
	g.command("stall_ask")
	g.command("stall_decide")
	check(not g.panel.visible and s.flow.guide(s)=="stall","没走到摊前不能隔空说话")
	if suffix=="":
		await pass_stall(1)
		check(g.world.nearby()=="stall","走近水摊")
		await shot("stall")
		key(KEY_E)
	else: click(g.world.stage.to_global(Vector2(664,544)))
	steps(260)
	await stall_talk(s,suffix)
	steps(60)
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
	check("短木板×2" in s.flow.missing_parts(s) and "营业牌" in s.flow.missing_parts(s),"两块木板和招牌都算在内")
	check(Main.T.FONT.get_string_size("开店还缺"+s.flow.missing_parts(s),0,-1,Main.T.px(20)).x<=738,"缺件信息在背包底栏内")
	await shot("opening-crate"+suffix)
	key(KEY_E)
	key(KEY_E)
	check(g.panel.pack._crate.lifted and s.inv.list_at("opening_box").size()==8,"提扣抬盖后仍由自己挑货")
	for it in s.inv.list_at("opening_box"):
		if it.kind in ["plank","fitting","electronic","open_plate"]:
			check(s.inv.move(it.id,"bag")=="","拿走建材 "+it.kind)
	var piece:Dictionary=s.inv.list_at("bag").filter(func(item):return item.kind=="fitting").front()
	check(s.inv.move(piece.id,"opening_box")=="" and s.flow.missing_parts(s)=="金属零件","放回物件后重新计算缺件")
	check("金属零件" in s.flow.return_home(s) and s.away() and s.flow.guide(s)=="opening_box","报出没拿走的那件货")
	check(s.inv.move(piece.id,"bag")=="" and s.flow.guide(s)=="exit","带齐建材后能自行选择是否再拿商品")
	key(KEY_ESCAPE)
	steps(8)
	check(s.flow.complete(s) and not s.inv.list_at("opening_box").is_empty(),"有建材但箱中还有东西")
	key(KEY_E)
	check(g.panel.page=="pack" and s.away(),"非空箱不误回家")
	key(KEY_E)
	key(KEY_E)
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
		await pass_stall(-1)
		steps(30,-1)
		check(g.world.nearby()=="exit" and s.away(),"走到街口再互动")
		await shot("entrance")
		key(KEY_E)
	else: click(g.world.stage.to_global(g.world.pin("exit")))
	steps(230)
	check(s.flow.stage=="setup" and not s.away(),"街口见到灯才能回家")

func drop_glasses(s,initial_scale:float) -> void:
	var clip=g.world.building.opening
	var keeper=g.world.building.keeper
	var start:Vector2=s.feet
	steps(34,1)
	check(clip.scene=="well" and keeper._frames.visible and not clip._glasses.visible and not g.notice.visible,"探身时镜架还在脸上，台词不抢先")
	check(s.feet==start and g.world.stage.scale.x>initial_scale*1.5,"按住移动键也站在井沿，推近看清手和眼镜")
	await shot("well-lean")
	key(KEY_E)
	click(g.world.stage.to_global(g.world.pin("stall")))
	steps(15,1)
	check(g.world.goal=="" and not keeper._frames.visible and clip._glasses.visible and s.feet==start,"只有一个镜架脱落，重复输入不能跳去水摊")
	var falling:Vector3=clip._glasses.to_global(clip.LENS)
	await shot("well-fall")
	var held:float=clip.seconds
	g._background(true)
	steps(40,1)
	g._background(false)
	check(clip.seconds==held and s.feet==start and g.paused,"失焦冻结演出")
	key(KEY_ESCAPE)
	steps(15)
	check(clip._glasses.visible and clip._glasses.to_global(clip.LENS).y<falling.y and not g.notice.visible,"回到原进度继续下落")
	steps(12)
	check(not clip._glasses.visible and g.notice.visible and "比我这条腿还贵" in g.notice.text and "铜缝" in s.day.log.back() and s.inv.field.state("shades")=="well","入水才惋惜墨镜和自己补过的镜腿")
	await shot("well-water")
	g._apply_access({"auto_zoom":false})
	steps(4)
	check(clip.scene=="well" and is_equal_approx(g.world.stage.scale.x,initial_scale),"关闭镜头推近可保留原有视野")
	steps(53)
	check(clip.scene=="" and s.feet==start and s.flow.guide(s)=="stall","回到井沿再认水摊")

func stall_text() -> String:
	var text:=""
	if g.panel.card:
		for label in g.panel.card.find_children("*","Label",true,false):
			if label.is_visible_in_tree(): text+=label.text
	return text

func stall_talk(s,suffix:String) -> void:
	var p=g.panel
	var mouse:=suffix!=""
	var log_before:Array=s.day.log.duplicate()
	var feet:Vector2=s.feet
	check(p.page=="stall_talk" and p.arg=="" and is_equal_approx(feet.x,g.world.places.stall[0]),"到摊前站定才听报价")
	check(p._choices.size()==2 and button("stall_ask") and button("stall_ask").has_focus() and button("back"),"可追问或离开，默认选中追问")
	var text:=stall_text()
	check("邻店老板" in text and "两升，80 G" in text and s.inv.info("water").price*4==80 and not "黄桃" in text,"先看两升水的实价，不提前谈黄桃")
	check(not g.world.building.opening.sailor_talking,"先和摊主说话")
	await shot("stall-offer"+suffix)
	g.command("stall_decide")
	check(p.page=="stall_talk" and p.arg=="" and not s.flow.flags.has("plan"),"不能跳过追问")
	if mouse: press("back")
	else:
		key(KEY_DOWN)
		check(button("back") and button("back").has_focus(),"方向键选中我就看看")
		key(KEY_ENTER)
	g.command("stall_ask")
	check(not p.visible and s.feet==feet and s.flow.guide(s)=="stall" and s.day.log==log_before,"我就看看，留在摊前且旧回应无效")
	key(KEY_E)
	key(KEY_1)
	g.command("stall_ask")
	var held:=InputEventKey.new()
	held.keycode=KEY_1
	held.pressed=true
	held.echo=true
	root.push_input(held,true)
	check(p.page=="stall_talk" and p.arg=="price" and s.day.hour==11 and not s.flow.flags.has("plan"),"重复追问和按键连发不能替老雷回应")
	check("壶人家的" in stall_text() and button("stall_trade").has_focus() and not button("stall_decide"),"东家说明壶的来历")
	await shot("stall-price"+suffix)
	g.command("stall_case")
	check(p.arg=="price","不能跳过船工")
	for answer in ["stall_trade","stall_lan","stall_case"]:
		if mouse: press(answer)
		else: key(KEY_ENTER)
		steps(12)
		if answer=="stall_trade":
			check(p.arg=="sailor" and g.world.building.opening.sailor_talking and "拉环" in stall_text() and not "岚姨" in stall_text(),"提到开店，女船工才问黄桃")
			await shot("stall-peach"+suffix)
		elif answer=="stall_lan":
			check(p.arg=="lan" and "岚姨" in stall_text() and "下趟" in stall_text(),"对上那部公用电话才说名字")
		else: check(p.arg=="crate" and "西巷九号" in stall_text(),"留好地点")
	check(p._choices.size()==3 and button("stall_decide") and button("stall_decide").has_focus() and button("back") and button("stall_notice"),"可取柜架、离开或看清运单")
	text=stall_text()
	check("邻店老板" in text and "搬了" in text and "木箱" in text and "牌子" in text,"邻店老板说明柜架和营业牌来源")
	var water:Dictionary=preload("res://shop/supplies.gd").LOCAL.water
	check("最多 %d 瓶，一瓶收你 %d G"%[water.limit,water.cost] in text.replace("\n","") and "西巷九号" in text.replace("\n",""),"先问清供货量、进价和谁会来买，再决定开店")
	steps(36)
	check(g.world.building.opening.sailor_x>0. and not g.world.building.opening.sailor_talking,"汽笛响后船工转身走开")
	await shot("stall-crate"+suffix)
	g.command("stall_name")
	check(p.arg=="crate" and not s.water_book.public_name,"没看清运单不能留名")
	if mouse: press("stall_notice")
	else: key(KEY_3)
	check(p.arg=="notice" and button("stall_price") and button("stall_price").has_focus(),"停在清运单，默认不留名")
	check("清运单" in stall_text() and "摊前" in stall_text() and "都看得见" in stall_text().replace("\n",""),"签字前知道原因和公开范围")
	await shot("stall-witness"+suffix)
	var sheet=p.card.get_node_or_null("CanteenSlip")
	check(sheet!=null,"清运单交给玩家自己看")
	if sheet:
		check(sheet.ink.lines.size()==4 and sheet.gloss.line=="","原件没有常驻中文或翻译按钮")
		for i in 4:
			var over:=InputEventMouseMotion.new()
			over.position=sheet.ink.center(i)
			over.global_position=over.position
			over.relative=Vector2(0,4)
			root.push_input(over,true)
			var item:Dictionary=sheet.ink.lines[i]
			check(sheet.gloss.index==i and sheet.gloss.line==item.zh and sheet.gloss.accessibility_name==item.zh,"只译指着的第 %d 行"%i)
			check(not sheet.gloss.get_rect().intersects(p._slip) and item.rect.size.x<=410,"译文避让回答，英语印字不穿纸边")
			if i==2: await shot("stall-gloss"+suffix)
			over.position=Vector2(120,33)
			root.push_input(over,true)
			check(not sheet.gloss.visible and sheet.gloss.accessibility_name=="","离开即收")
		key(KEY_T)
		check(sheet.gloss.index==0 and button("stall_price").has_focus(),"键盘读原件不挪开拒签项")
		key(KEY_C)
		check(not sheet.gloss.visible and not p.look.active(),"抬头后译文不残留")
		key(KEY_T)
		check(not s.water_book.public_name and s.day.log==log_before,"读清运单不代签")
	g._background(true)
	g.command("stall_name")
	g._background(false)
	check(not s.water_book.public_name and s.day.log==log_before,"切出去不许代签")
	press("stall_price")
	g.command("stall_name")
	check(p.arg=="crate" and not s.water_book.public_name,"收手后旧签名无效")
	if mouse:
		g._background(true)
		g.command("stall_decide")
		steps(60)
		g._background(false)
		check(s.day.log==log_before and not s.flow.flags.has("plan"),"失焦不能作决定")
	key(KEY_ESCAPE)
	g.command("stall_decide")
	check(not p.visible and s.feet==feet and s.day.hour==11 and s.day.log==log_before and not g.world.places.has("opening_box"),"中断追问后仍在原地，不开木箱也不记账")
	key(KEY_E)
	check(p.page=="stall_talk" and p.arg=="" and not button("stall_decide"),"再来先听报价")
	if mouse:
		for step in ["stall_ask","stall_trade","stall_lan","stall_case"]: press(step)
		press("stall_notice")
		press("stall_name")
	else:
		key(KEY_E)
		for n in 4: key(KEY_ENTER)
	g.command("stall_decide")
	g.command("stall_name")
	check(s.water_book.public_name==mouse and ("签了名" in s.day.log.back())==mouse,"摊前留名只认这一次决定")
	var trial:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var loaded:=Main.Session.new()
	check(loaded.restore(trial) and loaded.water_book.public_name==mouse,"续玩保留是否署名")
	trial.water_book.erase("public_name")
	check(not Main.Session.new().restore(trial),"留名状态缺失，拒绝读档")
	check(not p.visible and s.flow.flags.has("plan") and s.day.hour==13 and s.flow.guide(s)=="opening_box" and not g.hud.has_node("OpeningStep"),"亲口回应后才去找木箱")
	check(s.day.log.size()==log_before.size()+1 and "黄桃罐头" in s.day.log.back() and "营业牌" in s.day.log.back() and s.day.cash==0,"只记一次开店等取货人的打算，不预支货款")

func pass_stall(direction:int) -> void:
	var b=g.world.building
	var stable:=true
	for i in 80:
		steps(1,direction)
		for actor in b._residents:
			if actor._guest_id=="neighbour" and direction<0:
				stable=stable and not actor.visible
			elif actor._guest_id in ["stallholder","neighbour"]:
				stable=stable and actor.visible and actor.position==b.RESIDENTS[actor._guest_id][1]
		if i==23 and direction>0: await shot("pass-stall")
	check(stable,"穿过水摊不会拖走摊主和船工，回程时船工已离开")

func first_shop(s,suffix:String) -> void:
	check(not g.hud.has_node("OpeningStep") and g.hud._unread,"回店仅在手机标出图纸")
	check(g.hud._phone_task==("看图纸" if g.world.markers else "") and s.flow.guide(s)=="","收好图纸前不引导施工")
	key(KEY_P)
	g.command("page/supply_log")
	await shot("amos-plans"+suffix)
	g.command("lesson/prints")
	key(KEY_P)
	check(not g.panel._choices.any(func(b):return b.get_meta("intent","") in ["follow_task","page/supply_log"]),"收好图纸后不重复指挥施工")
	key(KEY_ESCAPE)
	var markings:bool=g.world.markers
	var hotkeys:bool=g.panel.show_keys
	g.world.markers=false
	g.panel.show_keys=false
	g.world.show_keys=false
	travel("till")
	var kit:int=s.inv.owned().size()
	var hour:int=s.day.hour
	g.command("lesson/till")
	check(not g.panel.visible and g.grip.focus_id=="till" and not s.flow.flags.has("till"),"走到空台不弹窗，旧安装命令不能隔空花料")
	await shot("bare-till"+suffix)
	Gesture.button(g,KEY_E,true)
	steps(22)
	check(g.grip.progress>.4 and not s.flow.flags.has("till") and s.day.hour==hour and s.inv.owned().size()==kit,"按住随手抬起，未松手不结算")
	await shot("lift-till"+suffix)
	Gesture.button(g,KEY_E,false)
	check(not g.panel.visible and not s.flow.flags.has("till") and s.inv.owned().size()==kit,"未到位，松手退回原件")
	key(KEY_ESCAPE)
	Gesture.hold(g)
	check(s.flow.flags.has("till") and s.inv.owned().size()==kit-2 and s.day.hour==hour+1,"安好后才扣一组，实际用时一小时")
	travel("shelf")
	var origin:Vector2=g.world.stage.to_global(g.world.pin("shelf"))
	Gesture.mouse(g,origin,true)
	Gesture.move(g,origin+Vector2(0,-100))
	Gesture.move(g,origin+Vector2(0,-25))
	Gesture.mouse(g,origin+Vector2(0,-25),false)
	check(not s.flow.flags.has("shelf") and s.day.hour==hour+1,"柜子滑回原处可收手")
	Gesture.mouse(g,origin,true)
	Gesture.move(g,origin+Vector2(0,-71))
	steps(5)
	await shot("lift-shelf"+suffix)
	Gesture.move(g,origin+Vector2(0,-91))
	Gesture.mouse(g,origin+Vector2(0,-91),false)
	g.command("lesson/shelf")
	check(s.flow.flags.has("shelf") and s.inv.owned().size()==kit-4 and s.day.hour==hour+2 and not g.panel.visible,"手动架起薄柜，重复输入不扣第二次")
	g.world.markers=markings
	g.panel.show_keys=hotkeys
	g.world.show_keys=hotkeys
	check(Main.Threshold.approach(g.world,"shelf")==["摆第一件货",KEY_E],"架起薄柜后留在原地摆货")
	travel("shelf")
	key(KEY_E)
	key(KEY_ESCAPE)
	travel("sign")
	check(s.flow.stage=="ready" and s.day.hour==21 and s.day.day==1 and s.day.cash==0 and "电车道" in s.day.log.back(),"第一晚挂歇业牌，不开张也不卖货")
	travel("bed")
	g.command("settle")
	for i in 300:
		if not g.overnight.visible: break
		g.step(1./60.)
	steps(163)
	check(g.notice.visible and not g.hud.has_node("OpeningStep") and "去翻" not in g.notice.text and "副柜" in g.notice.text,"开门前只交代东西放在哪儿")
	await shot("morning-gift"+suffix)
	g.command("follow_lesson")
	check(g.world.goal=="" and not g.panel.visible,"旧按钮不能代走到营业牌")
	var morning:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	for branch in [[false,false],[false,true],[true,false],[true,true]]:
		if branch!=[false,false]: resume(morning)
		await first_counter(g.s,suffix,branch[0],branch[1])
	travel("door")
	key(KEY_E)
	steps(4)
	check(g.s.away() and not g.hud.has_node("OpeningStep"),"首夜不继续白天的教学")

func read_first() -> void:
	for i in 12:
		if g.panel._responses and (not g.panel._flow or not g.panel._flow.reading): return
		key(KEY_ENTER)
	check(false,"首客说完再给回应")

func answer_first(action:String,mouse:bool) -> void:
	var p=g.panel
	var idx:int=p._active_answers.get("actions",[]).find(action)
	check(idx>=0 and p._flow!=null,"首客回应 "+action)
	if idx<0 or not p._flow: return
	var b:Button=p._flow._buttons[idx]
	if mouse: click(b.get_global_rect().get_center())
	else: key(KEY_1+idx)

func note_text(s,title:String) -> String:
	for row in Notes.new().collect(s):
		if row.title==title: return row.body
	return ""

func shift_note(s) -> String:
	return note_text(s,"夜班的路")

func read_journal(s,suffix:String) -> void:
	key(KEY_J)
	press("journal")
	check(g.panel.page=="journal","从港区日志翻回手记")
	if g.panel.page!="journal": return
	await process_frame
	await process_frame
	for book in g.panel.card.get_children():
		if not book is Journal: continue
		for title in ["临街的小店","夜班的路"]:
			var idx:int=book.records.find_custom(func(row):return row.title==title)
			check(idx>=0,"手记 "+title)
			if idx<0: continue
			click(book.rows[idx].get_global_rect().get_center())
			check(book.selected==idx,"翻到 "+title)
			var line:String=book.records[idx].body
			if title=="临街的小店":
				check("楼下" in line and "西巷" in line and "老梁" not in line,"手记只回想亲历的开店经过")
				await shot("first-shop"+suffix)
			else:
				check(s.flow.FIRST_SHIFT in line and s.flow.FOG_ROUTE in line,"追问得到的路和地标能回看")
				await shot("first-route"+suffix)
	key(KEY_ESCAPE)
	for i in 2:
		if g.panel.visible: key(KEY_ESCAPE)
	check(not g.panel.visible and not s.away(),"合上手记，仍在铺子")

func first_counter(s,suffix:String,ask:bool,sell:bool) -> void:
	var mouse:=suffix!=""
	check(shift_note(s)=="" and s.flow.closing_thought(s)=="","开张前不认识首客，也没有打烊感想")
	var before:String=note_text(s,"临街的小店")
	check("七号仓" in before and "海通" in before and "西巷九号" in before and "拍卖" not in before and "雨巷" not in before,"开门前记得押车和家里的铺子，没见过雨巷来客")
	travel("sign")
	g.command("open")
	check(s.day.shop=="fresh" and not g.panel.visible,"在牌前、无弹窗、旧开门动作无效")
	if mouse:
		var origin:Vector2=g.world.closeup._pins.sign if g.world.closeup.visible else g.world.stage.to_global(g.world.pin("sign"))
		Gesture.mouse(g,origin,true)
		Gesture.move(g,origin+Vector2(47,0))
		steps(6)
		if not ask and not sell: await shot("turn-sign"+suffix)
		Gesture.move(g,origin+Vector2(95,0))
		Gesture.mouse(g,origin+Vector2(95,0),false)
	else:
		key(KEY_E)
		check(s.day.shop=="fresh","轻触可反悔")
		key(KEY_ENTER)
	for i in 360:
		g.step(1./60.)
		if g.panel.page=="dialog": break
	check(g.panel.page=="dialog" and s.day.day==2 and s.trade.current().get("id")=="first","开店首客")
	if g.panel.page!="dialog": return
	steps(48)
	read_first()
	var speaker=g.audio.awning
	check(speaker.stream==(speaker.SIGNED if s.water_book.public_name else speaker.REGULAR) and speaker.bus==&"HarborDialogue","街坊英文与水摊署名一致")
	check(("摊上那张纸" in g.panel._spoken)==s.water_book.public_name,"只有亲自署名，首客才知道老雷的名字")
	check(g.panel._spoken.ends_with("老板，有吃的吗？") and "105" not in g.panel._spoken and "有钱吗？" in stall_text(),"先听老丁问吃的，老雷还没问价")
	if ask and sell: await shot("first-hello"+suffix)
	g.command("more")
	check(g.panel.page=="dialog" and not s.trade.current().get("heard",false),"开口前不能代问七号仓")
	answer_first("first_cash",mouse)
	check(g.panel._spoken==s.trade.FIRST_BUDGET and speaker.stream==speaker.CASH,"问钱才亮出一百零五")
	read_first()
	check("雨巷" in g.panel._spoken and "檐下" in g.panel._spoken and "夜班" in g.panel._spoken and "105 G" in g.panel._spoken,"下夜班要赶车，买现成的")
	check("漏风" in g.panel._spoken and "补窗" in stall_text(),"先发现漏风，老雷才有理由打听旧料")
	check("晾衣巷" not in g.panel._spoken and shift_note(s)=="" and note_text(s,"临街的小店")==before,"问货不等于问路，也不算成交")
	var cash:int=s.day.cash
	var item:String=s.inv.list_at("shelf")[0].id
	if ask:
		if sell: await shot("first-request"+suffix)
		answer_first("more",mouse)
		check(speaker.stream==speaker.CLOTHESLINE,"追问才听到路线的回答")
		check(g.panel._phrases.is_empty(),"普通和大字都能在同一段话里听完地点和由来")
		read_first()
		check(g.panel.page=="more" and "晾衣巷" in g.panel._spoken and "滤罐" in g.panel._spoken,"追问说清旧料来处和雾里的路")
		check("七号仓" in g.panel._spoken and "我们班在拆" in g.panel._spoken and "往东" in g.panel._spoken and "旧工衣" in g.panel._spoken and "谁都能挑" in g.panel._spoken and "木架" in g.panel._spoken,"拆仓班组处理旧工衣，架上余料谁都能翻")
		var spoken:=stall_text().replace("\n","")
		check("晾衣巷" in spoken and "门灯" in spoken,"大字和普通版回应时保留去处和回来的地标")
		check(s.flow.FIRST_SHIFT in shift_note(s) and s.inv.items.has(item) and s.day.cash==cash,"听完就能回看，尚未成交")
		check("工衣" in shift_note(s) and "守柜" in shift_note(s) and "还剩" in shift_note(s) and "食堂" not in shift_note(s),"白天守柜，收摊再去不保证还剩旧料")
		if sell: await shot("first-more"+suffix)
		var log_before:Array=s.day.log.duplicate()
		speaker.stop()
		answer_first("repeat_line",mouse)
		check(speaker.playing and speaker.stream==speaker.CLOTHESLINE,"请求复述只重播刚才的回答")
		read_first()
		check(g.panel.page=="more" and "晾衣巷" in g.panel._spoken and s.day.log==log_before,"复述路线不重记、不跳回问货")
	if sell:
		answer_first("goods",mouse)
		check(g.panel.page=="retail","亲自挑第一件货")
		check(not speaker.playing,"挑货时不再继续说路线")
		g.panel.sale_ids.assign([item])
		g.panel.set_meta("sale_versions",{item:s.trade.snapshot(s.inv,item)})
		g.command("sell_group")
		g.command("sell_group")
		check(not s.inv.items.has(item) and s.day.cash>cash and s.trade.served==1,"首单只收一笔")
	else:
		answer_first("no_stock",mouse)
		g.command("no_stock")
		check(s.inv.items.has(item) and s.day.cash==cash and not s.trade.serving,"拒绝不移货、不收款")
	g.command("more")
	check(not s.trade.serving and s.trade.memories.get("first",{}).get("asked")==ask,"旧回应不能补问")
	if g.panel.page!="report":
		check(g.notice.visible and g.notice.line and g.notice._byline.text=="老丁","老丁道别仍在字幕栏，买不买都不用再按一次确认")
		check(("吊篮" in g.notice.text)==sell and ("回头" in g.notice.text)!=sell,"成交才提雨巷门铃，空手走只道别")
		if ask: await shot(("first-sold" if sell else "first-bye")+suffix)
	var visit:=note_text(s,"临街的小店")
	check("老丁" in visit and ("头一笔买卖" in visit)==sell and ("没买到吃的" in visit)!=sell,"手记按实际成交或谢绝回忆首客")
	check(("走过一趟" not in shift_note(s)) and (shift_note(s)!="")==ask,"听说不等于亲自去过，没问就不知道路线")
	if s.day.shop=="open":
		travel("till")
		g.show_page("shutter")
		g.command("shut")
	steps(180)
	check(g.panel.page=="report" and s.flow.closing_thought(s)=="","看过报告才想起夜里的打算")
	if ask and sell: await shot("first-report"+suffix)
	key(KEY_ESCAPE)
	check(g.panel.page=="report" and not s.flow.acknowledged,"退出不替玩家确认报告")
	g.command("ack")
	var thought:String=s.flow.closing_thought(s)
	check(thought!="" and thought in s.day.log.back() and not s.away(),"感想只记在看完报告后")
	check(("晾衣巷" in thought)==ask and ("篷布" in thought)==(sell and not ask),"只回想亲耳听到的去处或做过的买卖")
	if ask: check("窗" in thought and "滤罐" in thought,"出门有实际用途，也有代价")
	var after:Array=s.day.log.duplicate()
	g.command("ack")
	check(s.day.log==after and (shift_note(s)!="")==ask,"重复确认不重记，没问路不补写")
	var copy=Main.Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and shift_note(copy)==shift_note(s) and note_text(copy,"临街的小店")==visit,"同版续玩只记得问过的事和做过的买卖")
	check(copy.flow.sleep_error(copy)=="","问没问路都可以留在家里过夜")
	if not ask:
		check(copy.enter("trail")=="","未打听也能自己出门")
		var t=copy.harbor.trail
		var found:Array=t.cargo(t.LAUNDRY_BOX,copy.day.day,copy.draw_seed)
		copy.feet.x=t.gates().trail_laundry.x
		check(copy.harbor.cross(copy,"trail_laundry")=="" and not found.is_empty(),"没听过线索，照样能走到公用晾衣架")
		var stock:Array=copy.inv.list_at(t.LAUNDRY_BOX)
		check(shift_note(copy)=="" and stock.size()==found.size() and stock.all(func(i): return i.kind in found),"不补写对话，也不靠说过话领物资")
	check(not s.flow.guiding(s) and s.flow.guide(s)=="" and Main.Threshold.approach(g.world,"door")==["",0],"确认报告后不再主动指路")
	if ask and sell:
		await shot("first-thought"+suffix)
		await read_journal(s,suffix)

func doorway(s,suffix:String) -> void:
	key(KEY_E)
	key(KEY_E)
	check(s.away() and not g.panel.visible and "结束今晚" in g.grip.accessibility_name,"连按不结束今夜，门前看得到后果")
	await shot("doorway"+suffix)
	key(KEY_ESCAPE)
	check(not g.panel.visible and s.away(),"取消仍在夜里")
	key(KEY_TAB)
	key(KEY_ESCAPE)
	steps(120)
	click(g.world.stage.to_global(g.world.pin("exit")))
	steps(5)
	check(not g.panel.visible and s.away(),"开包、等候和点门不消耗今夜")
	g.command("finish_at_door")
	check(not g.panel.visible and s.away(),"过期确认无效")
	Gesture.hold(g)
	check(not s.away() and not s.flow.flags.has("hand_hint"),"明确回店，空手不报材料")

func night_walk(s,suffix:String) -> void:
	steps(207,1)
	check(s.harbor.trail.at=="laundry" and not g.world.still_at_door,"实际离开门前")
	check("走过一趟" in shift_note(s) and "滤罐" in shift_note(s),"亲自走到才记下走过和空气消耗")
	travel(s.harbor.trail.current().bin)
	var pack=g.panel.pack
	check(g.panel.page=="pack" and pack!=null and pack.search!=null,"打开晾衣巷木架再翻找")
	if not pack or not pack.search: return
	var start:float=s.run.remaining
	for i in 300:
		if not g.panel.pack or pack.search.current(s.inv)=="": break
		g.step(.05)
	check(g.panel.pack!=null and pack.search.current(s.inv)=="" and s.run.remaining<start and s.inv.count_kind("screw")==0,"花时间翻出螺丝后，仍要自己拿")
	var scraps:Array=s.inv.list_at(s.harbor.trail.LAUNDRY_BOX)
	check(scraps.size()==1 and scraps[0].kind=="screw" and scraps[0].origin=="晾衣巷 · 旧料自取盒" and "紧窗框" in shift_note(s),"这次只翻到一枚能紧窗框的旧螺丝")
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
	check(g.panel.page=="barrier" and g.panel.card.has_focus() and not g.panel.card.selected and not g.panel._choices,"钉板门先留在实物上，不预选撞门")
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

func _phone_reads(snippet:String)->bool:
	return g.panel.find_children("*","Label",true,false).any(func(v):return v.is_visible_in_tree() and snippet in v.text)

func review(large:bool) -> void:
	g.command("new")
	g.panel.instant=true
	g._apply_access({"large":large,"ink":large,"quiet_motion":true})
	var suffix:="-large" if large else ""
	var t=g.s.harbor.trail
	for seed_value in range(1,101):
		if t.cargo(t.LAUNDRY_BOX,2,seed_value)==["screw"]:
			g.s.draw_seed=seed_value
			break
	await opening_day(g.s,suffix)
	await first_shop(g.s,suffix)
	var door:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	await doorway(g.s,suffix)
	resume(door)
	key(KEY_E)
	check(not g.panel.visible and g.grip.focus_id=="exit" and g.s.away(),"门口续玩也有保护")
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
	check(not button("desk/rack") and not button("page/management"),"夜间手机没有空工位入口")
	await shot("closed-workshop"+suffix)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	travel("bed")
	g.command("settle")
	for i in 240:
		if not g.overnight.visible: break
		g.step(1./60.)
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
	var feet:Vector2=g.s.feet
	var goods:Dictionary=g.s.inv.dump().duplicate(true)
	check(not button("desk/make:0:kit"),"主页不出现代走捷径")
	g.command("desk/make:0:kit")
	check(g.panel.page=="mobile" and g.world.goal=="","旧通知命令不能直达工位")
	press("page/shop_rank")
	check(not button("page/management") and not button("desk/rack"),"店铺不替代现场")
	await shot("workshop"+suffix)
	key(KEY_ESCAPE)
	press("page/bulletin")
	for i in 16:
		if _phone_reads("手作台") or not button("page/bulletin:"+str(i+1)): break
		press("page/bulletin:"+str(i+1))
	var origin:String=g.panel.arg
	await shot("recipe-link"+suffix)
	g.command("desk/make:0:kit")
	check(g.panel.page=="bulletin" and g.panel.arg==origin and _phone_reads("台灯下") and _phone_reads(g.s.inv.info("kit").name),"只读实物、位置和原料，旧配方链接失效")
	check(g.s.feet==feet and g.world.goal=="" and g.s.inv.dump()==goods,"读信和查账不代走、不锁料")
	press("phone_close")
	key(KEY_E)
	check(g.panel.page=="desk" and g.world.nearby()=="handbench","收起手机后回到真实的灯下")
	await shot("desk"+suffix)
	press("desk/make")
	press("desk/make:0:kit")
	await shot("recipe"+suffix)
	key(KEY_ESCAPE)
	check(not g.panel.visible and g.s.inv.dump()==goods,"工位回看后取消，原料没动")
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
		if not _phone_reads("台灯下"): g.show_page("bulletin","1")
		check(not button("desk/make:0:"+recipe) and _phone_reads(g.s.inv.info(recipe).name) and _phone_reads("台灯下"),"回看成品与灯下工位 "+part)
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
	check(g.s.away() and button("board_home")!=null and not g.s.flow.flags.has("hand_hint"),"站台上车前仍在街上")
	press("board_home")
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
