extends "res://tests/trail_access.gd"
## 分段落地，库存由街区生成。点击、按住、放下和回店走真实视口事件。
const Salvage=preload("res://raid/salvage.gd")
const Craft=preload("res://shop/handcraft.gd")
const MATERIALS:={
	"shop":"cloth","photo":"lens","berth":"cord","drydock":"wood",
	"forge":"metal","ridge":"cloth","booth":"spring","vent":"filter",
	"lobby":"soap","trestle":"cord","cable":"wire","tower_hall":"cell"
}

func search_freight()->void:
	var pack=g.panel.pack
	pack._process(1.)
	if not pack.search: return
	var count:int=g.s.inv.list_at("bag").size()
	for n in 300:
		if not g.panel.pack or pack.search.current(g.s.inv)=="": break
		g.step(.05)
	check(g.panel.pack!=null and pack.search.current(g.s.inv)=="" and g.s.inv.list_at("bag").size()==count,"翻找完仍需亲手拿走")

func use_key(down:bool,code:=KEY_E) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=down
	root.push_input(ev,true)

func mouse(at:Vector2,down:bool) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	ev.position=at
	ev.global_position=at
	ev.pressed=down
	root.push_input(ev,true)

func _hand_at(at:Vector2,held:=false)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=at
	ev.global_position=at
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(ev,true)

func _double_press(at:Vector2)->void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	ev.double_click=true
	ev.position=at
	ev.global_position=at
	ev.pressed=true
	root.push_input(ev,true)

func on_item(loc:String) -> bool:
	return g.panel.page=="salvage" and g.panel.arg==loc and button("salvage_take")!=null

func check_return(original:Dictionary) -> void:
	var s:=Session.new()
	var ok:bool=s.restore(JSON.parse_string(JSON.stringify(g.s.dump())))
	var uid:String=original.id
	var loc:String=original.loc
	check(ok and s.harbor.roaming and s.harbor.trail.current().bin==loc,"带原件续玩 "+loc+" "+s.restore_issue)
	if not ok: return
	check(s.inv.items[uid].loc=="bag" and s.inv.items[uid].home==loc and s.inv.list_at(loc).is_empty(),"读档后保留唯一在途原件 "+loc)
	s.finish(false)
	check(not s.away() and s.inv.list_at(loc).size()==1 and s.inv.items[uid]==original,"撤回原格、朝向、品质及编号不变 "+loc)
	check(not s.flow.flags.has("hand_hint") and uid not in s.flow.counter_book.arrivals,"退回的原件不计为带回 "+loc)

func visit(id:String,by_mouse:bool) -> void:
	start(8)
	g._apply_access({"show_keys":false})
	g.world.markers=false
	var s=g.s
	var t=s.harbor.trail
	if id=="shop":
		check(t.at==id and s.inv.list_at(t.current().bin).size()==1,"首次出发铺门口已有一件旧料")
	# start() 从新开局跳到第八天，等首次独白消退再检查实物脚点。
	if g.notice.visible and g.notice.text==s.flow.INTRO_LINE: g.step(g.countdown+.01)
	var x:int=t.SEGMENTS[id].box
	var level:int=Sections.sections[id].box
	place(id,x-83,level)
	settle(20)
	var loc:String=t.current().bin
	var stock:Array=s.inv.list_at(loc)
	check(stock.size()==1 and stock[0].kind==MATERIALS[id],"唯一一件对应材料 "+id)
	check(g.world.places.has(loc) and g.world._objects.has(loc),"现场标出旧物 "+id)
	if stock.size()!=1 or not g.world._objects.has(loc): return
	var original:Dictionary=stock.front().duplicate(true)
	var uid:String=original.id
	var total:int=s.inv.items.size()
	var bag:int=s.inv.list_at("bag").size()
	var bounds:Rect2=g.world._objects[loc]
	var pin:Vector2=g.world.pin(loc)
	check(is_equal_approx(bounds.end.y,765.-150.*level) and is_equal_approx(pin.x,x),"接地且触点居中 "+id)
	check(g.world.at_pointer(pin)==loc and Salvage.available(s,loc).is_empty(),"远处可选、不能隔空取物 "+id)
	await shot("place-"+id)
	click(g.world.stage.to_global(pin))
	for n in 80:
		g.step(1./60.)
		if g.panel.visible: break
	check(on_item(loc) and s.harbor._close(s,x,level),"鼠标指向实物走近再打开 "+id)
	if not on_item(loc): return
	var air:float=s.run.remaining
	settle(100)
	check(air==s.run.remaining and s.inv.items[uid]==original,"查看时不扣滤罐、不取物 "+id)
	check(button("salvage_take").has_focus() and button("salvage_quiet")!=null,"默认选中普通拆取，另有慢拆 "+id)
	var direct:=button("salvage_take")
	var slow:=button("salvage_quiet")
	var reach:=direct.get_global_rect()
	var latch:=slow.get_global_rect()
	var rack=g.panel.salvage._rack
	var mount:Vector2=preload("res://world/rack_parts.gd").FITS[rack.style][0]
	check(reach.has_point(rack._place(mount)) and latch.has_point(rack._place(rack.LATCHES[rack.style][0])),"原画的料头和机柄各自命中 "+id)
	check(not reach.intersects(latch) and minf(reach.size.x,reach.size.y)>=70. and minf(latch.size.x,latch.size.y)>=70.,"小窗下两个握点有余量且不相碰 "+id)
	check(direct.text=="" and slow.text=="" and button("back").text=="×" and "有响声" in direct.accessibility_description and "慢拆无声" in slow.accessibility_description,"去掉按钮清单，读屏分别说清噪声 "+id)
	check(g.panel.salvage.handle_cursor(reach.get_center())==Input.CURSOR_POINTING_HAND and g.panel.salvage.handle_cursor(latch.get_center())==Input.CURSOR_POINTING_HAND and g.panel.salvage.handle_cursor(Vector2(1032,444))<0,"实物可握，右侧字样不可拆 "+id)
	check(g.panel.salvage._action.text=="","默认不提前显示动作或噪声 "+id)
	await shot("salvage-"+id)
	_hand_at(reach.get_center())
	check(g.panel.salvage._action.text=="有响声","真正摸到料头才给噪声风险 "+id)
	_hand_at(Vector2(1010,428))
	check(g.panel.salvage._action.text=="","移开后噪声退回 "+id)
	mouse(latch.get_center(),true)
	check(g.panel.salvage.quiet() and "无声" in g.panel.salvage._action.text,"握住对应机件只松料 "+id)
	settle(55)
	check(is_equal_approx(air-s.run.remaining,55./60.) and s.inv.items[uid]==original,"握柄时只扣实耗，原件仍在机上 "+id)
	await shot("salvage-release-"+id)
	air=s.run.remaining
	mouse(latch.get_center(),false)
	_hand_at(reach.get_center())
	check(not g.panel.salvage.holding() and direct.has_focus() and air==s.run.remaining,"停手后退回料头不再扣滤罐 "+id)
	var cancelled=g.panel.salvage
	use_key(true)
	settle(36)
	check(is_equal_approx(air-s.run.remaining,.6),"只扣实际操作的时间 "+id)
	key(KEY_ESCAPE)
	use_key(false)
	check(not is_instance_valid(cancelled) or cancelled.take()!="","重放已取消的手势无效 "+id)
	check(not g.panel.visible and g.world.goal=="" and s.inv.items[uid]==original,"中途放下不拿货 "+id)
	key(KEY_E)
	check(on_item(loc),"按 E 重新打开 "+id)
	if not on_item(loc): return
	if id=="shop":
		use_key(true)
		settle(45)
		air=s.run.remaining
		g._background(true)
		settle(100)
		g._background(false)
		settle(70)
		use_key(false)
		check(on_item(loc) and s.inv.items[uid]==original and s.run.remaining==air,"失焦时松手，回来后不继续扣滤罐")
		if not on_item(loc): return
	air=s.run.remaining
	var at:=button("salvage_take").get_global_rect().get_center()
	if by_mouse: mouse(at,true)
	else: use_key(true)
	settle(67)
	if id in ["drydock","forge","tower_hall","berth","photo","shop"]:
		await shot("salvage-pull-"+id)
	settle(22)
	check(on_item(loc) and s.inv.items[uid]==original,"重开后未满 1.5 秒不取货 "+id)
	settle(1)
	check(not g.panel.visible and s.inv.items[uid].loc=="bag" and s.inv.items[uid].home==loc,"满 1.5 秒原件入包，关闭特写 "+id)
	check(is_equal_approx(air-s.run.remaining,1.5),"普通拆取耗时一次 "+id)
	settle(12)
	if by_mouse: mouse(at,false)
	else: use_key(false)
	if s.inv.items[uid].loc!="bag": return
	check(s.inv.field.sources.get(uid,[])==[loc,original.x,original.y,original.rot],"保留原格 "+id)
	check(Salvage.take(s,loc,uid,false)!="","过期操作无效 "+id)
	s.harbor.TrailRun.populate(s)
	key(KEY_E)
	check(not g.panel.visible and g.world.goal=="","空架不会再次打开 "+id)
	check(s.inv.items.size()==total and s.inv.list_at(loc).is_empty() and s.inv.list_at("bag").size()==bag+1,"重放和同夜刷新均不增货 "+id)
	check(not s.flow.flags.has("hand_hint"),"未带回时不开手作 "+id)
	check_return(original)
	if id=="shop":
		approach("exit")
		check(not s.away() and s.inv.items[uid].home=="" and uid in s.flow.counter_book.arrivals,"店门回店，原件入账")
		check(s.flow.flags.get("hand_hint")=="cloth" and Craft.discovered(s)=="patch","带回布料才发现布贴")
		check(s.finish(true)=="" and s.day.log.filter(func(line):return "手作台" in line).size()==1,"重复结算不重复记手作")
		settle(48)
		await shot("salvage-home")

func slow_and_full() -> void:
	start(8)
	var s=g.s
	var row:Dictionary=s.harbor.trail.current()
	place("shop",row.box,1)
	var stock:Array=s.inv.list_at(row.bin)
	if stock.size()!=1: return
	var uid:String=stock.front().id
	var filler:Array[String]=[]
	for n in 80:
		var part:String=s.inv.add("screw","bag",80,"随身零件")
		if part=="": break
		filler.append(part)
	key(KEY_E)
	check(on_item(row.bin) and button("salvage_take").disabled and button("salvage_quiet").disabled and button("back").has_focus(),"满包禁用拆取并聚焦放下")
	if not on_item(row.bin): return
	await shot("salvage-full")
	var air:float=s.run.remaining
	use_key(true)
	settle(100)
	use_key(false)
	check(s.run.remaining==air and s.inv.items[uid].loc==row.bin,"满包不扣滤罐，不移动原件")
	press("back")
	for part in filler: s.inv.remove(part)
	key(KEY_E)
	check(on_item(row.bin) and not button("salvage_take").disabled,"挪出空间后可重新拆取")
	if not on_item(row.bin): return
	var at:=button("salvage_quiet").get_global_rect().get_center()
	mouse(at,true)
	settle(30)
	var away:=InputEventMouseMotion.new()
	away.position=Vector2(170,180)
	away.global_position=away.position
	away.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(away,true)
	settle(160)
	mouse(away.position,false)
	check(is_equal_approx(air-s.run.remaining,.5) and s.inv.items[uid].loc==row.bin,"鼠标移出机柄即停手")
	air=s.run.remaining
	mouse(at,true)
	settle(80)
	mouse(at,false)
	settle(120)
	check(is_equal_approx(air-s.run.remaining,80./60.) and s.inv.items[uid].loc==row.bin,"提早松手，停在原处")
	air=s.run.remaining
	mouse(at,true)
	settle(110)
	await shot("salvage-quiet")
	settle(69)
	check(s.inv.items[uid].loc==row.bin and on_item(row.bin),"慢拆松手重来，不沿用前次进度")
	settle(1)
	mouse(at,false)
	check(not g.panel.visible and s.inv.items[uid].loc=="bag" and is_equal_approx(air-s.run.remaining,3.),"慢拆满三秒入包")

func _alternate_grips()->void:
	start(8)
	g._apply_access({"ink":true,"show_keys":false})
	g.world.markers=false
	var s=g.s
	var row:Dictionary=s.harbor.trail.current()
	place("shop",row.box,1)
	var original:Dictionary=s.inv.list_at(row.bin).front().duplicate(true)
	key(KEY_E)
	if not on_item(row.bin):
		check(false,"从店门口实物进入特写")
		return
	var surface=g.panel.salvage
	var part:=button("salvage_take").get_global_rect().get_center()
	var knob:=button("salvage_quiet").get_global_rect().get_center()
	var air:float=s.run.remaining
	_double_press(part)
	settle(10)
	mouse(part,false)
	click(Vector2(1120,403))
	check(not surface.holding() and s.run.remaining==air and s.inv.items[original.id]==original,"从街面双击进来、点击原清单位置都不开始拆")
	mouse(part,true)
	settle(6)
	_hand_at(knob,true)
	settle(6)
	mouse(knob,false)
	check(not surface.holding() and is_equal_approx(air-s.run.remaining,.1),"从料头拖到摇柄只中止，不偷换安静动作")
	mouse(knob,true)
	key(KEY_E)
	check(surface.quiet() and surface.handle_cursor(knob)==Input.CURSOR_DRAG,"握着机柄，另一只手点交互键不改变拆法")
	settle(12)
	click(knob,MOUSE_BUTTON_RIGHT)
	mouse(knob,false)
	check(not surface.holding() and on_item(row.bin) and s.inv.items[original.id]==original,"握住时右键松手，仍在原件")
	mouse(part,true)
	settle(10)
	air=s.run.remaining
	g._background(true)
	settle(15)
	g._background(false)
	settle(120)
	mouse(part,false)
	check(not surface.holding() and s.run.remaining==air and s.inv.items[original.id]==original,"鼠标握住原料失焦后不续拆")
	mouse(knob,true)
	root.mouse_exited.emit()
	mouse(knob,false)
	check(not surface.holding() and s.run.remaining==air,"指针离开游戏窗口就松开")
	click(knob,MOUSE_BUTTON_RIGHT)
	check(not g.panel.visible and s.inv.items[original.id]==original,"空手右键离开，原件不动")
	key(KEY_E)
	key(KEY_DOWN)
	surface=g.panel.salvage
	use_key(true)
	check(surface.quiet(),"方向键移到机柄后，交互键也按当前握点")
	_hand_at(part)
	check(surface.quiet() and button("salvage_quiet").has_focus(),"键盘按住机柄期间不因鼠标漂移变成响拆")
	key(KEY_UP)
	use_key(false)
	check(not surface.holding() and button("salvage_take").has_focus(),"移动键盘焦点先停手")
	var old:=Main.KeyMap.dump()
	check(Main.KeyMap.rebind(KEY_E,KEY_G)=="","交互另绑到 G")
	use_key(true)
	check(not surface.holding(),"旧交互键不拆")
	use_key(false)
	key(KEY_DOWN)
	use_key(true,KEY_G)
	check(surface.quiet(),"新交互键保持慢拆")
	use_key(false,KEY_G)
	Main.KeyMap.restore(old)
	key(KEY_DOWN)
	use_key(true)
	check(button("back").has_focus() and not surface.holding(),"停在关闭处时交互键不误拆")
	use_key(false)
	key(KEY_ESCAPE)

func _noise(slow:bool)->void:
	start(8)
	g._apply_access({"large":slow,"show_keys":false})
	g.world.markers=false
	var s=g.s
	var row:Dictionary=s.harbor.trail.current()
	place("shop",row.box,1)
	var original:Dictionary=s.inv.list_at(row.bin).front().duplicate(true)
	key(KEY_E)
	if not on_item(row.bin):
		check(false,"复查实物响声")
		return
	var at:=button("salvage_quiet" if slow else "salvage_take").get_global_rect().get_center()
	mouse(at,true)
	if slow:
		settle(39)
		var rack=g.panel.salvage._rack
		_hand_at(rack._pin(39./180.)+Vector2(35,0),true)
		check(g.panel.salvage.quiet(),"手随木把转动仍能慢拆")
		await shot("salvage-wind")
		settle(140)
	else: settle(89)
	check(s.inv.items[original.id]==original,"最后一帧前不挪原件")
	var guard:={"x":s.feet.x+306.,"dir":1,"floor":s.level,"gone":false,"state":"walk","delay":0.}
	s.run.patrols.append(guard)
	settle(1)
	mouse(at,false)
	check(not g.panel.visible and s.inv.items[original.id].loc=="bag" and s.inv.list_at(row.bin).is_empty(),"完成时才把唯一原件装包")
	check((guard.get("sense",{}).get("task")=="listen")==(not slow),"同楼巡逻只被响拆惊动")

func last_breath() -> void:
	start(8)
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	g.world.markers=false
	var s=g.s
	var row:Dictionary=s.harbor.trail.current()
	place("shop",row.box,1)
	var stock:Array=s.inv.list_at(row.bin)
	if stock.size()!=1: return
	var original:Dictionary=stock.front().duplicate(true)
	s.run.remaining=3.
	key(KEY_E)
	key(KEY_DOWN)
	check(on_item(row.bin) and button("salvage_quiet").has_focus(),"方向键可选慢拆")
	check(not g.panel.salvage._air.visible and "撤回" in g.panel.salvage._dial.accessibility_description,"风险只在查表和读屏里说")
	use_key(true,KEY_T)
	g.panel.salvage._check_dial()
	check(g.panel.salvage._dial.inspecting() and g.panel.salvage._air.visible,"按住查表能核对余量和撤回风险")
	use_key(false,KEY_T)
	g.panel.salvage._check_dial()
	check(not g.panel.salvage._air.visible,"松开查表收起风险")
	use_key(true,KEY_ENTER)
	settle(179)
	check(on_item(row.bin) and is_equal_approx(s.run.remaining,1./60.),"按住回车慢拆到最后一帧")
	check("不足" in g.panel.salvage._dial.reading and not g.panel.salvage._air.visible,"最后一帧仍可查表，默认不报秒")
	await shot("salvage-last-large")
	settle(1)
	use_key(false,KEY_ENTER)
	check(not g.panel.visible and not s.away() and s.run.remaining==0.,"滤罐与拆取同时到点，先撤回")
	check(s.inv.items[original.id]==original and not s.flow.flags.has("hand_hint") and s.flow.counter_book.arrivals.is_empty(),"没气时不交货也不触发手作")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	var by_mouse:=true
	for id in MATERIALS:
		await visit(id,by_mouse)
		by_mouse=not by_mouse
	await slow_and_full()
	await _alternate_grips()
	await _noise(false)
	await _noise(true)
	await last_breath()
	g.queue_free()
	await create_timer(.2).timeout
	print("Street salvage ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<330))
