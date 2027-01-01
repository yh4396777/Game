extends "res://tests/coastal.gd"
const Step=preload("res://tests/shop_gesture.gd")
const Helm=preload("res://tests/pilot_approach.gd")
const Launch=preload("res://ui/pilot.gd")
const Run=preload("res://world/pilot_run.gd")

func pointer(point:Vector2,down:bool,button:=MOUSE_BUTTON_LEFT)->void:
	var ev:=InputEventMouseButton.new()
	ev.pressed=down
	ev.button_index=button
	ev.position=point
	ev.global_position=point
	root.push_input(ev,true)

func pull(point:Vector2)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=point
	ev.global_position=point
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(ev,true)

func _scroll(point:Vector2,direction:int)->void:
	var wheel:=MOUSE_BUTTON_WHEEL_UP if direction>0 else MOUSE_BUTTON_WHEEL_DOWN
	pointer(point,true,wheel)
	pointer(point,false,wheel)

# 回归舵手只发原生鼠标事件。从红柄推车、握舵调速到靠岸都不写船位或油门。
func _mouse_sail(to:String,stop_at:=100.)->bool:
	var b:Launch=g.panel.card
	var sim:=b.course
	if sim.pos.y<.1:
		pointer(b.lever(),true)
		pull(Launch.KNOB-Vector2(0,Launch.AHEAD))
		pointer(b.lever(),false)
		check(is_equal_approx(b._latched,1.),"推红柄后松手保留挡位")
	var rim:=Launch.WHEEL-Vector2(0,164)
	var hand:=rim
	pointer(hand,true)
	check(b._grab==Launch.Grip.HELM,"握舵")
	if b._grab!=Launch.Grip.HELM: return false
	for i in 740:
		if sim.berthed or sim.pos.y>=stop_at: break
		var left:=Run.BERTH-Run.BOW-sim.pos.y
		var desired:=atan2(sim.lane(to)-sim.pos.x,maxf(9.,Run.BERTH-sim.pos.y))
		var angle:=desired-sim.yaw-sim.heel*.13
		hand=rim+Vector2(131.*clampf(7.*angle,-1.,1.),0)
		pull(hand)
		var goal:=Launch.DETENTS if left>11. else 1
		var current:=roundi(b._latched*Launch.DETENTS)
		if current!=goal:
			_scroll(hand,signi(goal-current))
			check(b._grab==Launch.Grip.HELM and roundi(b._latched*Launch.DETENTS)==current+signi(goal-current),"握住舵轮调速不停舵")
			if b._grab!=Launch.Grip.HELM or roundi(b._latched*Launch.DETENTS)==current: return false
		b.advance(.04)
		if sim.bump>0.: break
	pointer(hand,false)
	if stop_at<Run.BERTH-Run.BOW: return sim.pos.y>=stop_at
	for i in 42: b.advance(.04)
	if not sim.berthed: printerr("鼠标靠泊 ",sim.pos," ",sim.yaw," ",sim.speed," ",sim.impact)
	return sim.berthed and b.destination()==to

func frame(label:String)->void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if not live: return
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+label+".png")==OK,"画面 "+label)

func settle_quay(steps:=30)->void:
	for i in steps:
		if g.panel.page=="quay": g.panel.card.advance(.04)

func _drive(dest:String)->bool:
	if not check_board(): return false
	var b:Launch=g.panel.card
	b.set_process(false)
	var origin:String=s.coast.landing
	var originals:Dictionary=s.inv.items.duplicate(true)
	var cash:int=s.day.cash
	g.command("pilot/hoist")
	g.command("pilot/land")
	check(s.coast.landing==origin and not b.handing_off,"跳过驾驶指令无效")
	await frame("sail-"+dest)
	if not _mouse_sail(dest):
		check(false,"握舵开往 "+dest)
		return false
	check(g.panel.page=="pilot" and s.coast.landing==origin,"贴上岸仍须先系缆")
	g.command("pilot/hoist")
	check(not b.handing_off,"停靠不能跳过拉绳")
	var post:=b.cleat()
	pointer(Launch.HAUL,true)
	pull(post)
	await frame("rope-"+dest)
	g._background(true)
	pointer(post,false)
	g._background(false)
	check(not b.handing_off and b._grab==Launch.Grip.NONE,"拖缆中断")
	pointer(Launch.HAUL,true)
	pull(post)
	pointer(post,false)
	check(b.handing_off,"套上岸桩")
	if not b.handing_off: return false
	g.command("pilot/land")
	key(KEY_ESCAPE)
	check(s.coast.landing==origin and g.panel.page=="pilot","缆绳没收紧时不切岸")
	for i in 12: b.advance(.04)
	g._background(true)
	for i in 44: b.advance(.04)
	check(s.coast.landing==origin and b.lift<Launch.TAUT,"失焦冻结收缆")
	g._background(false)
	for i in 58:
		if g.panel.page=="pilot": b.advance(.04)
	check(g.panel.page==("quay" if dest else "") and s.coast.landing==dest,"只落地本次靠近的港")
	check(s.inv.items==originals and s.day.cash==cash,"靠岸不动钱货")
	if s.coast.landing!=dest: return false
	g.command("pilot/land")
	check(s.coast.landing==dest,"过期靠岸不重复")
	return true

func check_board()->bool:
	if g.panel.page!="pilot" and not Helm.board(g):
		check(false,"走到后栈桥登船 "+g.panel.page)
		return false
	return true

func run()->void:
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	start_sea(8,7)
	await process_frame
	check(s.coast.dock_open(s) and not s.coast.launch_ready(s),"不用货单也能看见栈桥")
	g.show_page("pilot")
	check(not g.panel.visible,"远处不能登船")
	check(Helm.board(g),"空手上船")
	if g.panel.page!="pilot":
		await _farewell("Pilot")
		return
	g.panel.card.set_process(false)
	check(Helm.sail(g,"R",26.),"半途转回")
	key(KEY_ESCAPE)
	check(not g.panel.visible and s.coast.landing=="" and not s.coast.trips,"放弃航行仍在原地")
	var loose:Array=[]
	for item in s.inv.list_at("bag"):
		loose.append(item.id)
		s.inv.remove(item.id)
	var first:bool=await _drive("L")
	if not first:
		await _farewell("Pilot")
		return
	check(Helm.meet(g),"上岸步行问到守灯人")
	var q=g.panel.card
	check(q.trade.items.is_empty() and "空手" in q.trade._talk,"认路时人能告诉老雷眼前需要")
	await frame("first-empty")
	key(KEY_ESCAPE)
	check(Helm.board(g),"原路上船")
	check(Helm.sail(g,"T",34.),"港外折回")
	pointer(Vector2(65,256),true,MOUSE_BUTTON_RIGHT)
	pointer(Vector2(65,256),false,MOUSE_BUTTON_RIGHT)
	check(g.panel.page=="quay" and s.coast.landing=="L" and s.coast.launch_ready(s),"外港中途退回原栈桥，不能回家")
	for dest in ["R","T",""]:
		var arrived:bool=await _drive(dest)
		if not arrived:
			await _farewell("Pilot")
			return
		if dest:
			settle_quay()
			await frame("moored-"+dest)
	check(not g.panel.visible and g.world.nearby()=="pilot","驾驶回家停在真实栈桥")
	check(not s.coast.trips and s.coast.stamps.is_empty() and not s.coast.voyage and s.day.cash==4000,"空船四段未成交不发钱、不占当日额度")
	snapshot("空船返航")
	check(Step.walk(g,"till"),"走回柜台仍能经营")
	Step.tap(g,KEY_E)
	Step.tap(g,KEY_V)
	check(g.panel.page=="counter_stock","柜台快捷键不再开运单")
	await _farewell("Pilot")
