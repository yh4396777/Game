extends SceneTree
## 使用真实视口事件，测试档与玩家存档隔离。
const Main = preload("res://main.gd")
const T=preload("res://ui/theme.gd")
const Index=preload("res://ui/paper_index.gd")
const Copy = preload("res://tests/visible_copy.gd")
var g
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, reason: String) -> void:
	checks += 1
	if not value:
		push_error(reason)
		failed += 1

func key(code: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.pressed = down
		ev.keycode = code
		ev.physical_keycode = code
		root.push_input(ev,true)

func button(id: String) -> Button:
	for b in g.panel._choices:
		if b.get_meta("intent","")==id: return b
	return null

func click(at: Vector2, code := MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = code
		ev.position = at
		ev.global_position = at
		ev.pressed = down
		root.push_input(ev,true)

func press(id: String) -> void:
	var b := button(id)
	check(b != null, "缺少动作 " + id)
	if b: click(b.get_global_transform() * (b.size * .5))

func _left_edge(point:Vector2,down:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	event.position=point
	event.global_position=point
	root.push_input(event,true)

func _map_arrow(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_LEFT
	event.physical_keycode=KEY_LEFT
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

# 场景键改到左右箭头时，翻图仍要走真实 InputMap。夹着地图按键收起不能偷偷挪步。
func _close_on_direction()->void:
	var bindings:=Main.KeyMap.dump()
	check(Main.KeyMap.rebind(KEY_A,KEY_LEFT)=="","方向和上一张共用同一枚实体按键")
	for via_phone in [false,true]:
		var feet:Vector2=g.s.feet
		var face:int=g.world.facing
		if via_phone: key(KEY_P)
		key(KEY_M)
		check(page_is("lanes"),"从原来夹的纸开始")
		_map_arrow(true)
		check(page_is("signal"),"先翻上一张，老雷不动")
		for i in 3: g._process(1./60.)
		check(g.s.feet==feet and g.world.facing==face and g.world.goal=="","方向只翻纸，不改变朝向与目的地")
		key(KEY_M)
		if via_phone:
			check(g.panel.page=="mobile","按着方向收图，先退回手机")
			key(KEY_P)
		for i in 3: g._process(1./60.)
		_map_arrow(false)
		check(not g.panel.visible and g.s.feet==feet and g.world.facing==face and g.world.goal=="","松手前收起旧图不会带走一步")
	var feet_before:Vector2=g.s.feet
	_map_arrow(true)
	key(KEY_M)
	key(KEY_ESCAPE)
	for i in 3: g._process(1./60.)
	_map_arrow(false)
	check(g.s.feet==feet_before and not g.panel.visible,"路上按着箭头掏出纸图，收起后也不自动跟走")
	_map_arrow(true)
	for i in 6: g._process(1./60.)
	_map_arrow(false)
	check(g.world.facing==-1 and g.s.feet.x<feet_before.x and not g.panel.visible,"再按方向能照常向左")
	Main.KeyMap.restore(bindings)

func _interrupt_clip()->void:
	var at:=button("clip_paper").get_global_transform()*Vector2(42,42)
	var original:Dictionary=g.s.dump().duplicate(true)
	_left_edge(at,true)
	check(button("clip_paper").button_pressed,"纸夹按下能看到受力")
	var slide:=InputEventMouseMotion.new()
	slide.button_mask=MOUSE_BUTTON_MASK_LEFT
	slide.position=Vector2(70,80)
	slide.global_position=slide.position
	slide.relative=slide.position-at
	root.push_input(slide,true)
	_left_edge(slide.position,false)
	check(button("clip_paper").get_meta("distant") and page_is("harbor"),"手指滑出纸夹再松手，仍夹住西巷")
	_left_edge(at,true)
	_left_edge(slide.position,false)
	check(button("clip_paper").get_meta("distant"),"低帧时只收到远处松手，也不移夹")
	_left_edge(at,true)
	key(KEY_1)
	_left_edge(at,false)
	check(page_is("lanes") and button("clip_paper").get_meta("marked"),"按住别页的夹子再翻页，松手不摘掉原来的夹子")
	_left_edge(at,true)
	key(KEY_2)
	key(KEY_1)
	_left_edge(at,false)
	check(button("clip_paper").get_meta("marked"),"已经翻回原图，也不能收到旧的松手")
	button("clip_paper").grab_focus()
	key(KEY_ENTER)
	check(not button("clip_paper").get_meta("marked"),"中断后可重新聚焦并用键盘完整取夹")
	key(KEY_ENTER)
	check(button("clip_paper").get_meta("marked"),"再次用键盘夹牢")
	key(KEY_2)
	_left_edge(at,true)
	g._background(true)
	_left_edge(at,false)
	g._background(false)
	check(g.paused and g.panel.page=="pause","手按纸夹失焦，先回暂停页")
	key(KEY_ESCAPE)
	check(not g.panel.visible and not g.paused,"从暂停回到街上，不自动追上之前的操作")
	key(KEY_M)
	check(page_is("lanes") and button("clip_paper").get_meta("marked"),"失焦不把夹子留到上一张刚翻开的图")
	key(KEY_ESCAPE)
	check(original==g.s.dump() and g.world.goal=="","松手、失焦和返回都不移动、不扣货")

func check_tab_ink() -> void:
	var clip:=button("clip_paper")
	var label:=Index.clip_label(clip,g.panel.show_keys)
	var text_end:=Index.CLIP_TEXT_X+T.story().get_string_size(label,0,-1,T.px(T.LINE_ITEM)).x
	check(text_end+clip.position.x<720. and clip.size.x<128.,"纸夹按实物命中，浮字不越过折痕 "+label)
	for page in g.s.harbor.trail.stories.maps():
		var name_tag:String=Index.NAMES[page.motif]
		var width:=T.PENCIL.get_string_size(name_tag,0,-1,T.px(T.LINE_ITEM)).x
		check(Index.TAB_TEXT_X+width<Index.TAB_WIRE_X-73*Index.TAB_WIRE_SCALE,"纸夹不压签名 "+name_tag)

func _check_drawn_copy()->void:
	var sheet:=preload("res://ui/trail_map.gd")
	for page in g.s.harbor.trail.stories.maps():
		for char_text in str(page.title)+str(page.note)+str(Index.NAMES[page.motif]):
			check(T.PENCIL.has_char(char_text.unicode_at(0)),"纸图手迹齐全 "+char_text)
		check(T.PENCIL.get_string_size(page.title,0,-1,T.px(sheet.HEADING)).x<=sheet.COPY_WIDTH,"纸图标题完整 "+page.title)
		check(T.story().get_string_size(page.source,0,-1,T.px(T.LINE_ITEM)).x<=sheet.COPY_WIDTH,"来路完整 "+page.source)
		for line in page.note.replace("，","，\n").split("\n",false):
			check(T.PENCIL.get_string_size(line,0,-1,T.px(sheet.LONG_NOTE)).x<=sheet.COPY_WIDTH,"手记未漏字 "+line)
		check(not Copy.editorial(page.note+page.title+page.source),"手记没有工程字眼 "+page.title)
	for intent in ["back","previous_paper","next_paper"]:
		check(not button(intent),"不再重复画纸底按钮 "+intent)

func _pull_map(delta_x:float,lose_focus:=false)->void:
	var origin:=Vector2(830,463)
	_left_edge(origin,true)
	var move:=InputEventMouseMotion.new()
	move.position=origin+Vector2(delta_x,0)
	move.relative=Vector2(delta_x,0)
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true)
	if lose_focus:
		root.focus_exited.emit()
		root.focus_entered.emit()
	_left_edge(move.position,false)

func _door_extremes()->void:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.flow.flags.sale_days=2
	s.flow.counter_book.night=3
	s.flow.acknowledged=4
	s.inv.opening_kit=false
	s.day.day=4
	s.day.hour=18
	s.day.shop="closed"
	s.day.pressure=3
	s.trade.memories.john={"asked":true,"kind":"grain_seed","wanted":"grain_seed"}
	s.harbor.rewards.append({"kind":"custom","q":100,"day":2})
	s.level=1
	s.feet=Vector2(305,615)
	g.world.markers=false
	for style in ["normal","large","ink"]:
		g._apply_access({"large":style=="large","ink":style=="ink","show_keys":false,"quiet_motion":true})
		g._sync(true)
		for n in 20: g.step(1./60.)
		key(KEY_E)
		check(button("filter_offer/4") and button("aid") and button("claim"),"换芯、领取和求助可同时出现 "+style)
		check(g.panel.page=="night" and "在找" in g.panel.card.accessibility_name,"纸笺只有听过的缺货 "+style)
		if g.panel.page!="night": return
		var rects:Array[Rect2]=[]
		for b in g.panel._choices:
			for rect in rects: check(not b.get_rect().intersects(rect),"夜探动作热区互不重叠 "+b.text)
			rects.append(b.get_rect())
			for corner in [Vector2.ZERO,b.size]:
				check(Rect2(0,0,1600,900).has_point(b.get_global_transform()*corner),"夜探按钮在画面内 "+b.text)
			var face:Font=b.get_theme_font("font")
			var width:=face.get_string_size(b.text,0,-1,b.get_theme_font_size("font_size")).x
			check(width<=b.size.x,"全名能放下 "+b.text)
		await shot("door-full-"+style)
		key(KEY_ESCAPE)
		check(not g.panel.visible and s.day.raid=="fresh" and s.harbor.rewards.size()==1 and g.world.goal=="","不操作也可原位收起 "+style)

func shot(label: String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if button("clip_paper"): check_tab_ink()
	var leak:=Copy.leak(g.overlay)
	check(leak.is_empty(), label + " 核对含台面、提示与读屏在内的界面 "+leak)
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var folder := OS.get_environment("FOG_TRAIL_SHOTS")
	if folder=="": folder=ProjectSettings.globalize_path("res://../build/trail-map").simplify_path()
	DirAccess.make_dir_recursive_absolute(folder)
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"保存图 "+label)

func review(large: bool) -> void:
	g.command("new")
	g._apply_access({"large":large,"ink":large,"quiet_motion":true})
	var s = g.s
	s.flow.stage = "trading"
	s.flow.rank = 2
	s.inv.opening_kit = false
	s.day.day = 4
	s.day.hour = 18
	s.day.shop = "closed"
	s.flow.acknowledged = 4
	s.day.pressure = 3 if large else 0
	if large: s.harbor.rewards.append({"kind":"custom","q":100,"day":2})
	s.level = 1
	s.feet = Vector2(305,615)
	g._sync(true)
	for n in 20: g.step(1./60.)
	await process_frame
	key(KEY_M)
	check(not g.panel.visible and g.notice.text=="还没捡到旧纸图。","开局 M 不展开地图或泄露信息")
	key(KEY_P)
	check(g.panel.page=="mobile" and not button("atlas"),"开局手机无旧纸图")
	key(KEY_ESCAPE)
	key(KEY_E)
	check(g.panel.page=="night","临街门按 E")
	if g.panel.page!="night": return
	check(button("depart/trail")!=null and button("mark/exit")==null,"只有沿街出发")
	await shot("door-large" if large else "door")
	key(KEY_ESCAPE)
	check(s.day.raid=="fresh" and not g.panel.visible,"离开不消耗当晚")
	s.flow.acknowledged = 0
	key(KEY_E)
	check(not button("depart/trail") and not g.panel.shortcuts.has(KEY_E),"未确认报告禁止出发")
	key(KEY_ESCAPE)
	s.flow.acknowledged = 4
	key(KEY_E)
	key(KEY_TAB)
	check(g.panel.page=="pack","出发前可整理背包")
	key(KEY_ESCAPE)
	check(g.panel.page=="night" and s.day.raid=="fresh","从背包回到铺门")
	if large:
		check(button("aid")!=null and button("claim")!=null, "保留求助和待领物")
		press("claim")
		check(s.harbor.rewards.is_empty() and not button("claim"),"鼠标领取且消除动作")
		key(KEY_E)
	else: press("depart/trail")
	check(s.away() and s.harbor.roaming and s.harbor.trail.at=="shop", "进入连续主图")
	if not s.away(): return
	var t = s.harbor.trail
	for n in 24: g.step(1./60.)
	var suffix := "-large" if large else ""
	var shop_markers:bool=g.world.markers
	var light:bool=s.lit()
	var echo:int=s.echo_left()
	var rounds:int=s.inv.count_kind("pellet")
	for code in [KEY_H,KEY_K,KEY_Q,KEY_T,KEY_L]:
		key(code)
		g.step(1./60.)
		check(not g.notice.visible and not g.panel.visible and g.world._focus_id=="" and not g.world._focus_rect.has_area(),"夜探无现场文字 "+OS.get_keycode_string(code)+suffix)
	if light!=s.lit(): key(KEY_L)
	check(g.world.markers==shop_markers and s.echo_left()==echo and s.inv.count_kind("pellet")==rounds,"空街没有目标时不扣弹药或回声，H 不改变店内设置")
	key(KEY_M)
	check(not g.panel.visible and not g.notice.visible and t.stories.maps().is_empty(),"出发不送图，空手按 M 没有现场提示")
	key(KEY_P)
	check(not button("atlas"),"未拾取时在街上也不显示入口")
	key(KEY_M)
	check(g.panel.page=="mobile","无图在手机按 M 保留当前页")
	key(KEY_ESCAPE)
	for id in t.SEGMENTS: t.arrive(id)
	key(KEY_M)
	check(not g.panel.visible,"逛遍街区仍须亲手拾取")
	pick("laundry","story_coat")
	var snapshot: Dictionary = t.dump()
	key(KEY_M)
	check(g.panel.page=="night" and g.panel.arg=="papers" and not button("back"),"M 翻看捡到的旧纸图")
	if g.panel.page!="night": return
	check(g.panel._choices.is_empty() and not g.panel.shortcuts.has(KEY_E),"仅一张时只可收起")
	check(page_is("lanes"),"无其他地段进度与文字")
	await shot("yard"+suffix)
	click(Vector2(813,453))
	key(KEY_3)
	key(KEY_E)
	key(KEY_RIGHT)
	check(page_is("lanes") and t.dump()==snapshot and s.harbor.marked=="","不能选点、翻出未收集的图或传送")
	if large: key(KEY_M)
	else: click(Vector2(782,431),MOUSE_BUTTON_RIGHT)
	check(not g.panel.visible and s.away(),"关闭地图仍在途中")
	s.feet = Vector2(t.HOME_X,615)
	s.level = 1
	g._sync(true)
	Main.Actions.interact(g,"exit")
	check(s.away() and t.at=="laundry","其他街段即使同坐标也不能回店")
	pick("chain","story_oar")
	var before_clip:Dictionary=s.dump().duplicate(true)
	key(KEY_M)
	check(page_is("harbor") and button("paper/lanes")!=null and button("paper/harbor")!=null,"第二张到手才露出两张纸签，另一个新局不沿用旧夹")
	check(not button("paper/works") and not button("paper/signal") and g.panel._choices.size()==3,"未捡的图没有占位签和动作")
	check(button("clip_paper")!=null,"拿到第二张以后才有纸夹")
	if not button("clip_paper"): return
	key(KEY_6)
	check(page_is("harbor"),"没有第六张时不能翻出北岸")
	await shot("pair"+suffix)
	var tab_button:=button("paper/lanes")
	click(tab_button.get_global_transform()*Vector2(15,34),MOUSE_BUTTON_RIGHT)
	check(not g.panel.visible and g.world.goal=="","图签上右键只收图，不选签或移动")
	key(KEY_M)
	check(page_is("harbor"),"再次摊开仍是上次的图")
	tab_button=button("paper/lanes")
	tab_button.grab_focus()
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(page_is("harbor"),"上下选签与回车只操作焦点所在图签")
	key(KEY_UP)
	key(KEY_ENTER)
	check(page_is("lanes"),"焦点键移动到第一张签后能用回车抽图")
	key(KEY_2)
	press("paper/lanes")
	check(page_is("lanes") and button("clip_paper").accessibility_name=="夹住这张","直接抽出第一张旧图")
	press("clip_paper")
	check(button("paper/lanes").get_meta("marked") and button("clip_paper").accessibility_name=="取下纸夹","鼠标夹住眼前旧图")
	key(KEY_ESCAPE)
	key(KEY_M)
	check(page_is("lanes"),"从现场再揭开仍是原来夹的一张")
	key(KEY_M)
	key(KEY_P)
	press("atlas")
	check(page_is("lanes"),"手机和夜路上的纸夹指向同一页")
	key(KEY_2)
	check(page_is("harbor") and button("clip_paper").accessibility_name=="移到这张","翻另一张不会移动纸夹")
	key(KEY_M)
	check(g.panel.page=="mobile","从手机翻阅后按 M 收回机身")
	key(KEY_ESCAPE)
	check(s.dump()==before_clip,"翻图、夹页、手机往返不写存档，不动老雷或物品")
	key(KEY_M)
	key(KEY_2)
	_interrupt_clip()
	pick("forge","story_punch")
	pick("booth","story_ticket")
	pick("plaza","story_lost")
	pick("trestle","story_knot")
	check(t.stories.maps().size()==6,"拾取六张")
	t.arrive("laundry")
	g._sync(true)
	snapshot = t.dump()
	key(KEY_M)
	check(page_is("signal"),"最近拾取优先，和脚下街段无关")
	_check_drawn_copy()
	await shot("mast"+suffix)
	check(button("paper/lanes").get_meta("marked"),"新到的图摊开一次，不挤掉原来的夹子")
	key(KEY_ESCAPE)
	g.panel.show_keys=false
	g.world.markers=false
	key(KEY_M)
	check(page_is("lanes"),"新图已看过，复访回到夹页")
	await shot("clip"+suffix)
	press("paper/works")
	key(KEY_C)
	check(button("paper/works").get_meta("marked") and not button("paper/lanes").get_meta("marked"),"用键盘移夹，每次只夹一张")
	key(KEY_6)
	check(page_is("signal"),"关按键提示后直抽末张")
	await shot("clip-other"+suffix)
	key(KEY_ESCAPE)
	key(KEY_P)
	press("atlas")
	check(page_is("works"),"换夹后手机同样打开天车图")
	press("clip_paper")
	check(not button("paper/works").get_meta("marked") and button("clip_paper").accessibility_name=="夹住这张","取下夹子即可反悔")
	key(KEY_ESCAPE)
	key(KEY_P)
	g.panel.show_keys=true
	g.world.markers=shop_markers
	key(KEY_M)
	check(page_is("signal"),"取下后仍按原来顺序先翻最近一张")
	_pull_map(180.,true)
	check(page_is("signal"),"按住图页时失焦，回到原页")
	_pull_map(27.)
	check(page_is("signal"),"短拖不换页")
	_pull_map(141.)
	check(page_is("heights"),"鼠标翻至前一张")
	await shot("hill"+suffix)
	key(KEY_LEFT)
	check(page_is("market"),"左键翻页")
	await shot("rail"+suffix)
	key(KEY_PAGEUP)
	check(page_is("works"),"向上翻页")
	await shot("mill"+suffix)
	key(KEY_LEFT)
	check(page_is("harbor"),"按拾取顺序回看")
	await shot("wharf"+suffix)
	key(KEY_RIGHT)
	check(page_is("works"),"右键翻页")
	_pull_map(-157.)
	check(page_is("market") and snapshot==t.dump(),"翻页不改存档")
	click(Vector2(7,8),MOUSE_BUTTON_WHEEL_DOWN)
	check(page_is("market"),"黑边上的滚轮不翻纸图")
	_pull_map(-1990.)
	check(page_is("market") and snapshot==t.dump(),"拖出游戏窗口松手不翻页")
	click(Vector2(772,397),MOUSE_BUTTON_WHEEL_DOWN)
	check(page_is("heights"),"滚轮向下翻一张")
	click(Vector2(772,397),MOUSE_BUTTON_WHEEL_UP)
	check(page_is("market"),"滚轮翻回")
	key(KEY_ESCAPE)
	for edge in t.EDGES:
		if edge.latch!="": t.opened[edge.latch]=true
	key(KEY_P)
	press("atlas")
	check(page_is("signal"),"手机翻看同一张，打开捷径不改变纸图")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","收图回手机")
	key(KEY_P)
	var binds := Main.KeyMap.dump()
	check(Main.KeyMap.rebind(KEY_M,KEY_U)=="","改绑翻图")
	key(KEY_M)
	check(not g.panel.visible,"改键后原键不生效")
	key(KEY_U)
	check(page_is("signal") and not button("back"),"新地图键打开，纸面不排按键行")
	key(KEY_U)
	g.panel.show_keys=false
	key(KEY_U)
	check(page_is("signal") and not button("back") and not button("next_paper"),"隐藏键位提示")
	click(Vector2(95,575))
	check(not g.panel.visible and g.world.goal=="","图外按下松开收回纸张，不穿透场景")
	g.panel.show_keys=true
	check(Main.KeyMap.rebind(KEY_M,KEY_3)=="","把地图键换到数字键")
	key(KEY_3)
	check(page_is("signal"),"绑定数字键时仍能翻开图")
	key(KEY_3)
	check(not g.panel.visible,"改绑后的收图键优先于纸签")
	Main.KeyMap.restore(binds)
	t.arrive(t.HOME)
	s.feet = Vector2(t.HOME_X+96,615)
	s.level=1
	g._sync(true)
	Main.Actions.interact(g,"exit")
	check(s.away(),"未走近铺门仍不能回店")
	s.feet = Vector2(t.HOME_X,615)
	t.road = {"line":0,"index":29}
	Main.Actions.interact(g,"exit")
	check(s.away(),"从铺门乘车到长街后不能在同坐标直接回店")
	t.road.clear()
	g._sync(true)
	key(KEY_E)
	check(not s.away(),"铺门按 E 回店")
	key(KEY_M)
	check(page_is("signal") and not button("depart/trail"),"回店后仍能看图，不会误入出发页")
	key(KEY_ESCAPE)
	key(KEY_P)
	await shot("phone"+suffix)
	key(KEY_M)
	check(page_is("signal"),"店内手机 M 可翻图")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","Esc 回到手机")
	press("atlas")
	check(page_is("signal"),"在店内从手机翻阅")
	key(KEY_M)
	check(g.panel.page=="mobile","店内收图也回到手机")
	key(KEY_ESCAPE)
	key(KEY_M)
	key(KEY_1)
	key(KEY_C)
	key(KEY_ESCAPE)
	key(KEY_M)
	check(page_is("lanes") and not button("depart/trail") and not s.away(),"店内仍可夹页，不会在纸上出发")
	key(KEY_ESCAPE)
	_close_on_direction()

func page_is(zone: String) -> bool:
	var row: Dictionary = g.s.harbor.trail.stories.map_for(zone)
	if row.is_empty() or not g.panel.card or g.panel.arg!="papers": return false
	return g.panel.card.accessibility_name=="%s。%s。%s"%[row.title,row.source,row.note]

# 只布置角色与物件的相对位置，拾取、详情、收起均经真实输入入口。
func pick(place: String, id: String) -> void:
	var s = g.s
	var t = s.harbor.trail
	t.arrive(place)
	var spot: Dictionary = t.stories.props(s)[id]
	s.level = spot.level
	s.feet = Vector2(spot.x,765-150*spot.level)
	g._sync(true)
	var before: int = t.stories.maps().size()
	key(KEY_E)
	check(g.panel.page=="field_detail" and t.stories.maps().size()==before+1, "按 E 拾取 "+id)
	key(KEY_ESCAPE)

func run() -> void:
	g = Main.new()
	g.sandbox = true
	root.add_child(g)
	g.set_process(false)
	for large in [false,true]: await review(large)
	await _door_extremes()
	g.queue_free()
	await create_timer(.25).timeout
	print("Trail map ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<110))
