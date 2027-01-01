extends "res://tests/trail_access.gd"
## 四道前门，同一把闩的另一侧，均从真实门槛发 E。鼠标、键盘、手柄只走视口。
const Face=preload("res://ui/gate_iron.gd")
const Tool=preload("res://ui/gate_hand.gd")
const TOOLS:={"laundry":"plank","turntable":"metal","loom":"fitting","trestle":"metal"}

func _motion(pos:Vector2,left:=false)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=pos
	ev.global_position=pos
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT if left else 0
	root.push_input(ev,true)

func _pad(which:int,down:bool,device:=0)->void:
	var ev:=InputEventJoypadButton.new()
	ev.button_index=which
	ev.pressed=down
	ev.device=device
	root.push_input(ev,true)

func _beside(id:String,front:=true,tool:="",big:=false,hints:=false,motion:=false)->void:
	if g.panel.visible: g.panel.clear()
	start(8)
	g._apply_access({"show_keys":hints,"large":big,"ink":big,"quiet_motion":not motion})
	g.world.markers=false
	var s=g.s
	if tool!="": check(s.inv.add(tool,"bag",76,"随身旧料")!="",id+" 带工具 "+tool)
	var t=s.harbor.trail
	var dest:String=Access.DOORS[id].to
	if not front: t.arrive(id)
	var here:=id if front else dest
	var gate:="trail_"+(dest if front else id)
	var floor_id:int=Sections.sections[here].east if front else Sections.sections[here].west
	place(here,t.RIGHT if front else t.LEFT,floor_id)
	key(KEY_E)
	check(g.world.nearby()==gate and g.panel.page=="barrier" and g.panel.arg==gate,id+" 只打开就在手边的闩")
	check(g.panel.card is Tool and not g.panel._choices and not g.panel.shortcuts and not g.world.gate_work,id+" 门上没有动作按钮或后台计时")
	check(g.panel.card.dial.reading==g.panel.card.Dial.value(s.run.remaining),id+" 只显示真余量")

func _safe(reason:String)->void:
	check(g.s.harbor.trail.doors.is_empty() and g.s.body.stamina==100 and g.s.harbor.trail.at=="laundry" and not g.world.gate_work,reason)

func _outside(id:String)->void:
	start(8)
	g._apply_access({"show_keys":false,"quiet_motion":true})
	g.world.markers=false
	var t=g.s.harbor.trail
	for front in [true,false]:
		var here:String=id if front else Access.DOORS[id].to
		var gate:String="trail_"+(Access.DOORS[id].to if front else id)
		var floor_id:int=Sections.sections[here].east if front else Sections.sections[here].west
		place(here,t.RIGHT-138 if front else t.LEFT+138,floor_id)
		g.notice.hide() # 此处直接构建夜间场景，清掉测试新开局产生的清晨独白。
		g.world.facing=1 if front else -1
		settle(53)
		await shot("00-"+id+("-front" if front else "-back"))
		click(g.world.stage.to_global(g.world.pin(gate)))
		for i in 90:
			if g.panel.visible: break
			g.step(1./60.)
		check(g.panel.page=="barrier" and g.panel.arg==gate and t.at==here and not t.doors,gate+" 从街上点实物走近只查看")
		if g.panel.page=="barrier": key(KEY_ESCAPE)
		if not front: break

func _look()->void:
	_beside("laundry",true,"",true)
	var s=g.s
	var hand=g.panel.card
	var grip:=Face.tip(hand.door)
	var air:float=s.run.remaining
	await shot("01-board-idle")
	for old in [KEY_1,KEY_2]:
		key(old)
		settle(60)
		check(not hand.holding() and s.run.remaining==air,"旧数字键不能动手")
	for cmd in ["gate/smash","gate/pry","gate/bolt"]:
		g.command(cmd)
	g._crossing("trail_pump","smash",true)
	g._crossing("trail_pump","smash")
	click(Vector2(1188,153))
	_safe("旧确认、伪完成、空木板都不起作用")
	_motion(grip)
	_left_edge(grip,true)
	settle(52)
	check(not hand.holding() and "短木板" in hand._reason and s.run.remaining==air,"空手撬不动，没开始不耗时")
	await shot("02-empty-hand-large")
	_left_edge(grip,false)
	s.body.stamina=Access.FORCE-1
	var hit:=Vector2(hand.door.split,hand.door.beam.get_center().y)
	_motion(hit)
	_left_edge(hit,true)
	settle(64)
	check(not hand.holding() and "体力不足" in hand.cost() and s.run.remaining==air,"体力不够的前门")
	await shot("03-tired")
	_left_edge(hit,false)
	s.body.stamina=100
	click(Vector2(19,418))
	check(not g.panel.visible and not s.harbor.trail.doors,"点门边退后")
	s.feet.x-=120.
	g.world.player.position=s.feet
	g.show_page("barrier","trail_pump")
	check(not g.panel.visible,"隔空不能叫出门")

func _front(id:String)->void:
	_beside(id,true,TOOLS[id],id=="loom",id=="loom",id=="laundry")
	var s=g.s
	var hand=g.panel.card
	var d:Dictionary=hand.door
	var uid:String=hand._tool_id
	var air:float=s.run.remaining
	var stock:Dictionary=s.inv.items[uid].duplicate(true)
	var start_at:=Face.lever(Face.tip(d),0.)
	var end_at:=start_at+Vector2(62,Face.PUSH+1.)
	_motion(start_at)
	check(hand.hover=="pry" and hand.harbor_pointer()==Input.CURSOR_MOVE,id+" 认准撬片")
	_left_edge(start_at,true)
	settle(25)
	check(not hand.holding() and hand.amount==0. and s.run.remaining==air,id+" 只握不撬")
	_motion(start_at+Vector2(1,Face.PUSH*.41),true)
	settle(97)
	check(hand.holding() and absf(hand.amount-.41)<.001 and s.harbor.trail.at==id,id+" 停在手压到的位置")
	check(absf(s.run.remaining-air+97./60.)<.001 and hand.dial.reading==hand.Dial.value(s.run.remaining),id+" 施力期间滤罐实时计时")
	_left_edge(end_at,false)
	check(not hand.holding() and hand.amount==0. and not s.harbor.trail.doors,id+" 松手杆回原位")
	air=s.run.remaining
	settle(32)
	check(s.run.remaining==air,id+" 松手不续时")
	_motion(start_at)
	if id=="laundry" and DisplayServer.get_name()!="headless": await create_timer(.15).timeout
	await shot("04-"+id+"-tool")
	_left_edge(start_at,true)
	_motion(end_at,true)
	settle(131)
	await shot("05-"+id+"-pressed")
	check(hand.holding() and hand.amount>.7 and hand.harbor_pointer()==Input.CURSOR_DRAG,id+" 重试")
	restore_probe(id+" 正在施力")
	settle(48)
	check(not s.harbor.trail.doors,id+" 差一帧不穿门")
	g.step(.02 if id=="laundry" else .52)
	_left_edge(end_at,false)
	check(s.harbor.trail.at==Access.DOORS[id].to and s.harbor.trail.doors.get(id)=="pry" and not g.panel.visible,id+" 门开")
	check(s.inv.items[uid]==stock and s.body.stamina==100 and absf(air-s.run.remaining-3.)<.001,id+" 撬片不消耗，长帧只用剩余工时")
	if id=="laundry":
		g.step(.18)
		await shot("06-planks-open")
	restore_probe(id+" 撬开后")
	settle(48)
	await shot("10-"+id+"-revisit")
	approach("trail_"+id)
	check(not g.panel.visible and s.harbor.trail.at==id and s.harbor.trail.doors.get(id)=="pry",id+" 从里面回来无需再拉闩")

func _inside(id:String)->void:
	_beside(id,false,"",id=="turntable",id=="turntable")
	var s=g.s
	var hand=g.panel.card
	var grip:=Face.ball(hand.door)
	var end_at:=grip+Face.PULL
	var air:float=s.run.remaining
	_motion(grip)
	check(hand.hover=="bolt" and Face.hit(hand.door,false,hand.door.beam.get_center())=="",id+" 背面只摸闩")
	_left_edge(grip,true)
	_motion(grip+Vector2(90,0),true)
	settle(48)
	_left_edge(grip,false)
	check(not hand.holding() and not s.harbor.trail.doors and s.run.remaining==air,id+" 反向推不通")
	_left_edge(grip,true)
	_motion(end_at,true)
	settle(29)
	await shot("07-"+id+"-inside")
	check(hand.amount>.60 and hand.amount<.72 and s.harbor.trail.at==Access.DOORS[id].to,id+" 闩舌走到一半")
	_motion(Vector2(40,28),true)
	_left_edge(end_at,false)
	check(not hand.holding() and hand.amount==0. and not s.harbor.trail.doors,id+" 拖出门面取消")
	air=s.run.remaining
	_left_edge(grip,true)
	_motion(end_at,true)
	settle(45)
	_left_edge(end_at,false)
	check(s.harbor.trail.at==id and s.harbor.trail.doors.get(id)=="bolt" and absf(air-s.run.remaining-.75)<.001 and s.body.stamina==100,id+" 亲手拉开背闩")
	restore_probe(id+" 里侧")

func _impact(id:String)->void:
	_beside(id,true,"",id=="loom",id=="loom",id=="turntable")
	var s=g.s
	var hand=g.panel.card
	var hit:=Vector2(hand.door.split,hand.door.beam.get_center().y)
	_motion(hit)
	check(hand.hover=="smash" and "−12" in hand.cost() and "巡逻" in hand.cost(),id+" 决定前有代价")
	_left_edge(hit,true)
	settle(53)
	check(hand.action=="smash" and hand.amount>.96 and not s.harbor.trail.doors,id+" 未撞前不落账")
	_left_edge(hit,false)
	var air:float=s.run.remaining
	settle(60)
	check(not hand.holding() and s.body.stamina==100 and s.run.remaining==air and not s.harbor.trail.doors,id+" 撞前一帧松手")
	_left_edge(hit,true)
	_motion(hit-Vector2(0,180),true)
	check(not hand.holding() and not hand.action,id+" 从木板滑到门页松手")
	_left_edge(hit,false)
	_left_edge(hit,true)
	settle(37)
	await shot("08-"+id+"-break")
	_left_edge(hit,true)
	settle(17)
	_left_edge(hit,false)
	var gate:String="trail_"+Access.DOORS[id].to
	g.command("gate/smash")
	g._crossing(gate,"smash",true)
	check(s.harbor.trail.at==Access.DOORS[id].to and s.harbor.trail.doors.get(id)=="smash" and s.body.stamina==100-Access.FORCE and absf(s.run.remaining-air+.9)<.001,id+" 撞门只扣一次")
	if s.run.patrols.any(func(a):return not a.gone and a.floor==s.level):
		check(s.run.patrols.any(func(a):return a.state=="alert" and a.floor==s.level),id+" 确有声响")
	if id=="turntable":
		g.step(.13)
		await shot("09-girder-break")
	restore_probe(id+" 撞门后")
	settle(38)
	await shot("11-"+id+"-damage")

func _break_off()->void:
	_beside("laundry",true,"metal")
	var s=g.s
	var hand=g.panel.card
	key(KEY_DOWN)
	gate_key(true)
	gate_key(true,KEY_E,true)
	settle(41)
	check(hand.holding() and hand.action=="smash","方向选中后按住才动手")
	g._background(true)
	gate_key(false)
	g._background(false)
	check(g.paused and g.panel.page=="pause","失焦暂停")
	key(KEY_ESCAPE)
	settle(66)
	_safe("恢复不续撞")
	key(KEY_E)
	key(KEY_DOWN)
	gate_key(true)
	settle(36)
	g._freeze(true)
	g._freeze(false)
	gate_key(false)
	settle(66)
	check(not g.panel.card.holding(),"原地暂停也要松手")
	_safe("暂停后不续撞")
	key(KEY_UP)
	gate_key(true)
	settle(54)
	var id:String=g.panel.card._tool_id
	check(id!="" and s.inv.discard(id)=="","模拟手里的撬片离开背包")
	settle(180)
	gate_key(false)
	check(not g.panel.card.holding(),"工具离手")
	_safe("旧撬片不再生效")
	key(KEY_DOWN)
	gate_key(true)
	settle(18)
	click(Vector2(716,704),MOUSE_BUTTON_RIGHT)
	gate_key(false)
	check(not g.panel.visible,"右键退后")
	_safe("右键撤销")
	key(KEY_E)
	_pad(JOY_BUTTON_DPAD_DOWN,true)
	_pad(JOY_BUTTON_DPAD_DOWN,false)
	_pad(JOY_BUTTON_A,true)
	settle(40)
	_pad(JOY_BUTTON_A,false,1)
	check(g.panel.card.action=="smash","另一支手柄不能误放")
	_pad(JOY_BUTTON_A,false)
	settle(20)
	_safe("手柄松开")
	_pad(JOY_BUTTON_A,true)
	settle(24)
	s.run.shaken=.4
	settle(3)
	_pad(JOY_BUTTON_A,false)
	check(not g.panel.visible,"站不稳时手离开门")
	_safe("受击中断")
	_beside("laundry",true,"metal")
	s=g.s
	# 不给晾衣巷加固定敌人。用一名已冲到门边的值守者复现接触和完工落在同一帧。
	s.run.prepare(480,[303,1],[1],[],true)
	s.run.grace=0.
	var guard:Dictionary=s.run.patrols[0]
	guard.x=s.feet.x-56.
	guard.dir=1
	guard.state="rush"
	guard.delay=s.run.RUSH
	key(KEY_DOWN)
	gate_key(true)
	g.step(1.)
	gate_key(false)
	check(not g.panel.visible and not s.harbor.trail.doors and s.run.last_hit and s.run.health==2 and s.body.stamina==85,"撞门前先受伤，只扣受击的体力")
	_beside("laundry",true,"metal")
	s=g.s
	s.run.remaining=.125
	gate_key(true)
	settle(35)
	gate_key(false)
	check(not s.away() and not s.harbor.trail.doors and g.panel.page!="barrier","滤罐抢先耗尽时不撬门")
	_beside("laundry",true,"plank")
	var bindings:=Main.KeyMap.dump()
	check(Main.KeyMap.rebind(KEY_E,KEY_Z)=="","就近交互换键")
	gate_key(true,KEY_E)
	check(not g.panel.card.holding(),"旧键不再施力")
	gate_key(false,KEY_E)
	gate_key(true,KEY_Z)
	settle(182)
	gate_key(false,KEY_Z)
	check(g.s.harbor.trail.doors.get("laundry")=="pry","重绑后按住撬开")
	Main.KeyMap.restore(bindings)

func _stale()->void:
	_beside("laundry",true,"metal")
	var s=g.s
	var hand=g.panel.card
	var uid:String=hand._tool_id
	gate_key(true)
	settle(155)
	var replacement:String=s.inv.add("metal","bag",86,"备用")
	check(replacement!="" and s.inv.discard(uid)=="" and Access.tool(s)!="","背包里还有一块同名金属板")
	var air:float=s.run.remaining
	settle(30)
	gate_key(false)
	check(not hand.holding() and s.run.remaining==air and s.inv.items[replacement].loc=="bag","不能自动换成另一块接着撬")
	_safe("同名工具没有替原件过门")
	gate_key(true)
	check(hand._tool_id==replacement and hand.amount==0.,"重新握住另一块板")
	settle(60)
	s.feet.x-=87.
	g.step(.25)
	gate_key(false)
	check(not g.panel.visible,"地图脚点已经离开，不能沿用画面里的老位置")
	_safe("离开门槛")
	_beside("laundry")
	s=g.s
	hand=g.panel.card
	var grip:=Vector2(hand.door.split,hand.door.beam.get_center().y)
	_left_edge(grip,true)
	settle(53)
	s.body.stamina=Access.FORCE-1
	g.step(.1)
	_left_edge(grip,false)
	check(not hand.holding() and s.body.stamina==Access.FORCE-1 and not s.harbor.trail.doors,"真正撞上前复核体力")
	s.body.stamina=Access.FORCE
	_left_edge(grip,true)
	settle(14)
	_motion(grip)
	settle(48)
	check(not hand.holding() and s.body.stamina==Access.FORCE and not s.harbor.trail.doors,"漏发松手事件时，移动不带左键也得停手")
	_left_edge(grip,true)
	settle(54)
	_left_edge(grip,false)
	check(s.body.stamina==0 and s.harbor.trail.doors.get("laundry")=="smash","刚好够撞一次")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await _look()
	for id in Access.DOORS:
		await _outside(id)
		await _front(id)
		await _inside(id)
		await _impact(id)
	_break_off()
	_stale()
	g.queue_free()
	await create_timer(.2).timeout
	print("Gate hands ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<260))
