extends "res://tests/trail_access.gd"
## 在铺门预览和自留滤芯。另用鼠标与键盘分别操作锁芯和把手。
func hold(code:Key,down:bool) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=down
	root.push_input(e,true)

func pressure(at:Vector2,down:bool) -> void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	root.push_input(e,true)

func slide(from:Vector2,to:Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=to
	e.global_position=to
	e.relative=to-from
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func check_departure(large:bool) -> void:
	g.command("new")
	g._apply_access({"large":large,"ink":large,"quiet_motion":true})
	var s=g.s
	var tag:="-large" if large else ""
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=4
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=4
	s.level=1
	s.feet=Vector2(305,615)
	var keep:String=s.inv.add("spare_filter","bag",41,"手作台")
	g._sync(true)
	settle()
	g.notice.hide()
	key(KEY_E)
	check(g.panel.page=="night" and button("depart/trail")!=null,"进临街门看滤罐")
	if g.panel.page!="night": return
	var note:String=g.panel.card.accessibility_name
	check(keep!="" and "2:45" in note and "滤芯" in note and "自留" in note,"带一只可用滤芯，门笺写明 2:45 和自留")
	await shot("filter-door"+tag)
	if large: press("back")
	else: key(KEY_ESCAPE)
	check(not g.panel.visible and s.day.raid=="fresh" and s.inv.items.has(keep),"取消出发不装滤芯")
	key(KEY_E)
	key(KEY_TAB)
	check(g.panel.page=="pack","在门前打开背包")
	if g.panel.page!="pack": return
	g.panel.pack._center_on(keep)
	key(KEY_E)
	check(s.inv.items[keep].get("personal",false),"用背包实物动作标为自留")
	key(KEY_ESCAPE)
	check(g.panel.page=="night" and "1:45" in g.panel.card.accessibility_name and "2:45" not in g.panel.card.accessibility_name,"只有自留滤芯时按基础容量出发")
	if g.panel.page!="night": return
	await shot("filter-kept"+tag)
	key(KEY_ESCAPE)
	var spend:String=s.inv.add("spare_filter","bag",56,"手作台")
	var extra:String=s.inv.add("spare_filter","bag",82,"手作台")
	key(KEY_E)
	check(g.panel.page=="night" and "2:45" in g.panel.card.accessibility_name,"多带滤芯不叠加预览")
	if large: press("depart/trail")
	else: key(KEY_E)
	check(s.away() and s.run.remaining==165. and s.inv.items.has(keep) and not s.inv.items.has(spend) and s.inv.items.has(extra),"只装入一只可用滤芯，实际两分四十五秒")
	g.command("depart/trail")
	check(s.inv.items.has(keep) and s.inv.items.has(extra) and s.run.remaining==165.,"重复出发不再装滤芯")

func check_lock(pointer:bool) -> void:
	start(4)
	var s=g.s
	s.skills.saw_lock=true
	s.skills.progress.pick=0
	s.skills.studied.pick=3
	s.inv.add("lockpick","bag",70,"手作台")
	var tag:="-large" if pointer else ""
	g._apply_access({"large":pointer,"ink":pointer,"quiet_motion":pointer})
	settle()
	check(g.hud.reserves.is_visible_in_tree(),"出门有余量")
	g.notice.hide()
	await shot("full"+tag)
	s.run.remaining=67.
	s.body.stamina=42.
	s.run.health=2
	place("laundry",782,1)
	g.toast("螺丝收进背包。")
	settle(48)
	check(not g.notice.get_global_rect().intersects(g.hud.reserves.get_global_rect()),"字幕不挡滤罐")
	await shot("partial"+tag)
	var before:float=s.run.remaining
	key(KEY_TAB)
	settle(60)
	check(not g.hud.reserves.is_visible_in_tree() and s.run.remaining==before,"开包停表并让出画面")
	key(KEY_ESCAPE)
	s.run.remaining=19.
	settle(60)
	check(g.hud.reserves._time=="0:18" and not "回" in g.hud.reserves.accessibility_name,"只显示实际余量")
	await shot("low"+tag)
	s.run.remaining=100.
	g.s.feet.x=s.harbor.trail.current().door
	check(s.harbor.cross(s,"path_site")=="","进公寓")
	s.level=2
	s.feet=Vector2(725,465)
	g._sync(true)
	settle()
	key(KEY_E)
	check(g.panel.page=="lock","铁柜要单独撬锁")
	if g.panel.page!="lock": return
	var c=g.panel.get_child(0)
	c.set_process(false)
	var seat:float=c.tension.seat
	var point:Vector2=c.LOCK_PLATE+Vector2.UP.rotated(seat)*165.
	g.command("unbolt/pick")
	hold(KEY_E,true)
	c._process(1.)
	check(c.stage==0 and c.tension.jam and not s.unlocked,"直接命令和持续猛拧均无效")
	await shot("bind"+tag)
	hold(KEY_E,false)
	c._process(.4)
	pressure(point,true)
	c._process(.2)
	c._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	pressure(point,false)
	c._process(.8)
	check(c.tension.turn==0 and c.stage==0 and not s.unlocked,"失焦释放张力")
	key(KEY_ESCAPE)
	check(not s.unlocked,"取消无代价")
	settle(8)
	key(KEY_E)
	check(g.panel.page=="lock","取消后可再开 "+g.panel.page+" "+g.world.nearby())
	if g.panel.page!="lock": return
	c=g.panel.get_child(0)
	c.set_process(false)
	check(c.tension.seat==seat,"关页不换咬合点")
	if pointer:
		pressure(point,true)
	else:
		var direction:=KEY_RIGHT if seat>0. else KEY_LEFT
		hold(direction,true)
		c._process(absf(seat)/1.32)
		hold(direction,false)
		hold(KEY_E,true)
	c._process(.38)
	await shot("pick"+tag)
	c._process(.49)
	if pointer: pressure(point,false)
	else: hold(KEY_E,false)
	check(c.stage==1 and not s.unlocked,"释放锁芯后仍需压把手")
	g.command("unbolt/pick")
	check(not s.unlocked,"未压到底不解锁")
	var bag:int=s.inv.list_at("bag").size()
	if pointer:
		var grip:Vector2=c.LEVER+Vector2.RIGHT*296.
		var half:Vector2=c.LEVER+Vector2.RIGHT.rotated(c.PRESS*.5)*296.
		var end:Vector2=c.LEVER+Vector2.RIGHT.rotated(c.PRESS+.04)*296.
		pressure(grip,true)
		slide(grip,half)
		c._process(.2)
		check(c.drag and c.phase>0. and c.phase<1. and not s.unlocked,"鼠标压一半仍锁住")
		await shot("handle"+tag)
		pressure(half,false)
		c._process(.3)
		check(not c.drag and c.phase==0. and not s.unlocked,"半途松开把手弹回")
		pressure(grip,true)
		slide(grip,half)
		c._process(.18)
		slide(half,end)
		pressure(end,false)
		c._process(.3)
	else:
		hold(KEY_E,true)
		hold(KEY_DOWN,true)
		c._process(.5)
		hold(KEY_DOWN,false)
		hold(KEY_E,false)
	var earned:Dictionary=s.skills.progress.duplicate(true)
	var goods:Dictionary=s.inv.dump()
	g.command("unbolt/pick")
	check(s.unlocked and g.panel.page=="pack" and s.inv.list_at("bag").size()==bag and s.skills.progress==earned and s.inv.dump()==goods,"只解锁一次，不自动收取")
	check(g.audio._last.has("open_locker"),"外柜首次解锁有开门声")
	g.panel.clear()
	g.panel.view("lock","office")
	g.audio._last.erase("open_safe")
	g.panel.view("pack","office")
	check(not g.audio._last.has("open_safe"),"从内锁退回原柜不重播开门声")
	g.panel.clear()

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for pointer in [false,true]:
		await check_departure(pointer)
		await check_lock(pointer)
	g.queue_free()
	await create_timer(.2).timeout
	print("Night tools ",checks," checks, ",failed," failed")
	quit(int(failed!=0 or checks<32))
