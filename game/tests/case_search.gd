extends "res://tests/trail_access.gd"
## 从打烊后的店门出发，保留首夜的实际库存、鼠标命中、场景时钟和门闩。
const Air=preload("res://raid/air.gd")
const Save=preload("res://core/save_store.gd")

func rummage() -> void:
	start(2)
	var s=g.s
	var inv=s.inv
	var t=s.harbor.trail
	var base:float=s.run.air_capacity
	check(Air.active(s) and base==Air.BASE,"首晚用基础罐")
	check(g.hud.reserves.visible and not g.hud.reserves._bar.visible and g.hud.reserves.size.x<180,"满体力和满健康不占位置")
	g.notice.hide()
	await shot("01-depart")
	cross_edge(1,"laundry")
	var box:String=t.current().bin
	approach(box)
	check(g.panel.page=="pack" and g.panel.arg==box,"走到晾衣巷再翻找")
	var p=g.panel.pack
	if not p or not p.search: return
	var ids:Array=p.search.pending.duplicate()
	check(ids.size()>=2 and p._page_items().is_empty(),"至少两件未揭晓")
	if ids.size()<2: return
	var first:String=ids[0]
	var second:String=ids[1]
	var stock:Dictionary=inv.items.duplicate(true)
	var start_air:float=s.run.remaining
	p._center_on(first)
	key(KEY_F)
	key(KEY_V)
	click(p._pointer,MOUSE_BUTTON_RIGHT)
	g.command("inspect/"+first)
	check(p._hover()=="" and p._menu.is_empty() and g.panel.page=="pack","点击、检视和旧指令都不能偷看")
	check(p._select_cells(p._grids[box].area,box).is_empty(),"未发现的货不能框选")
	p._quick(first)
	p._pick(first)
	check(p._held=="" and inv.move(first,"bag")!="" and inv.items==stock,"整取、快取、拖放和底层搬运不能越过搜索")
	g.step(.73)
	var progress:float=inv.field.examined[first]
	check(progress>0. and progress<1. and is_equal_approx(start_air-s.run.remaining,.73),"翻找时扣滤罐")
	await shot("02-search")
	g._background(true)
	g.step(4.)
	g._background(false)
	check(progress==inv.field.examined[first] and is_equal_approx(start_air-s.run.remaining,.73),"失焦保留进度且不扣气")
	key(KEY_ESCAPE)
	check(not g.panel.visible and inv.items==stock,"收手不拿货")
	var state:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var copy=Session.new()
	check(copy.restore(state) and is_equal_approx(copy.inv.field.examined[first],progress) and is_equal_approx(copy.run.remaining,s.run.remaining),"同版续玩保留进度与余量")
	for invalid in [-.1,1.1,"1",null]:
		var bad:=state.duplicate(true)
		bad.inventory.field.examined[first]=invalid
		check(not Save.new()._valid(bad),"拒绝坏进度 "+str(invalid))
	state.inventory.field.erase("examined")
	check(not Session.new().restore(state),"缺失翻找状态不能读档")
	key(KEY_E)
	p=g.panel.pack
	if not p: return
	check(is_equal_approx(inv.field.examined[first],progress) and inv.items==stock,"同夜重开不重抽")
	for i in 80:
		if not inv.field.concealed(first): break
		g.step(.05)
	g.step(.44)
	check(p._page_items().size()==1 and inv.field.concealed(second) and inv.items==stock,"逐件揭晓，不自动拿取")
	p._crate.interrupt()
	await shot("03-one")
	p._center_on(first)
	click(p._pointer)
	check(p._focus_id()==first,"鼠标可选已摸到的东西")
	key(KEY_V)
	check(g.panel.page=="inspect","已揭晓允许检视")
	var before:float=s.run.remaining
	g.step(.9)
	check(s.run.remaining==before and inv.items==stock,"看细节时不继续翻找或扣气")
	key(KEY_ESCAPE)
	p=g.panel.pack
	if not p: return
	check(p._selected==first and p._crate.phase==1.,"检视返回原物件")
	key(KEY_F)
	key(KEY_F)
	check(inv.items[first].loc=="bag" and inv.items[second].loc==box and inv.items.size()==stock.size(),"重复取货只拿到已发现的一件")
	check(inv.move(first,box)=="" and inv.items[first]==stock[first],"允许归还原格")
	key(KEY_ESCAPE)
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	key(KEY_E)
	p=g.panel.pack
	if not p: return
	check(p._crate.phase==1. and not inv.field.concealed(first) and inv.field.concealed(second),"放回不重搜，减弱动态不跳过翻找")
	await shot("04-return-large")
	for n in 150:
		if p.search.current(inv)=="": break
		g.step(.1)
	check(p._page_items().size()==ids.size(),"全部摸清才显示全部物品")
	await shot("05-open-large")
	click(p._take.get_center())
	key(KEY_ESCAPE)
	check(inv.list_at(box).is_empty() and inv.items.size()==stock.size(),"鼠标全取一次")
	restore_probe("翻找后带回")
	cross_edge(-1,"shop")
	approach("exit")
	check(not s.away() and s.harbor.last_return.success and inv.field.examined.is_empty(),"带货回店并结束本夜进度")
	print("First run ",base-s.run.remaining," filter seconds, ",ids.size()," finds, remaining ",s.run.remaining)
	g._apply_access({})

const Lids=preload("res://raid/receptacles.gd")

func _in_frame(label:String,box:String,expected:int)->void:
	var s=g.s
	var anchor:float=s.harbor.trail.current().box-135.
	for n in 70:
		if absf(s.feet.x-anchor)<10.: break
		g.step(.045,signf(anchor-s.feet.x))
	settle(19)
	g.notice.hide()
	check(not g.world.markers and not g.world.show_keys,label+" 实物可辨，不靠地标或按键")
	check(not g.panel.visible and Lids.shell(s.inv,box,s.inv.list_at(box))==expected,label+" 实物外壳与余量相符")
	var copy=Session.new()
	var ok:bool=copy.restore(JSON.parse_string(JSON.stringify(s.dump())))
	check(ok and Lids.shell(copy.inv,box,copy.inv.list_at(box))==expected,label+" 同版续玩不另抽外观 "+copy.restore_issue)
	await shot(label)

func return_to_box()->void:
	start(2)
	g._apply_access({"show_keys":false,"quiet_motion":true,"large":"--large" in OS.get_cmdline_user_args(),"ink":"--large" in OS.get_cmdline_user_args()})
	g.world.markers=false
	var s=g.s
	var t=s.harbor.trail
	var box:String=t.LAUNDRY_BOX
	cross_edge(1,"laundry")
	var before:Array=s.inv.list_at(box).duplicate(true)
	if before.is_empty():
		check(false,"第一晚进街能看到旧料")
		return
	await _in_frame("box-shut",box,Lids.Shell.SHUT)
	var target:Vector2=g.world.stage.to_global(g.world._objects[box].get_center())
	click(target)
	for n in 120:
		if g.panel.visible: break
		g.step(1./60.)
	check(g.panel.page=="pack" and g.panel.arg==box,"关闭标记后仍能点中桌上的盒子")
	if not g.panel.pack: return
	g.step(.42)
	key(KEY_ESCAPE)
	check(before==s.inv.list_at(box),"中断不拿物")
	await _in_frame("box-searched",box,Lids.Shell.SEARCHED)
	approach(box)
	if not g.panel.pack:
		check(false,"翻到一半仍可开")
		return
	for n in 180:
		if g.panel.pack.search.current(s.inv)=="": break
		g.step(.07)
	key(KEY_F)
	key(KEY_ESCAPE)
	check(not Lids.empty_feedback(s,box) and s.inv.list_at(box).is_empty(),"取空仍可归还原件")
	await _in_frame("box-empty",box,Lids.Shell.EMPTY)
	var open:Rect2=g.world._objects[box]
	var raised:=Vector2(open.get_center().x,open.position.y+4.)
	check(open.size.y>83 and g.world.at_pointer(raised)==box,"取空返回现场后，纸耳上沿也可点 "+str(open)+" "+g.world.at_pointer(raised))
	click(g.world.stage.to_global(raised))
	for n in 120:
		if g.panel.visible: break
		g.step(1./60.)
	check(g.panel.page=="pack" and g.panel.arg==box,"原件还在包里时可再开")
	if not g.panel.pack: return
	var id:String=before[0].id
	check(s.inv.move(id,box)=="" and s.inv.items[id]==before[0],"放回原格")
	key(KEY_ESCAPE)
	await _in_frame("box-return",box,Lids.Shell.SEARCHED)
	approach(box)
	if not g.panel.pack:
		check(false,"退回原格后可再拿")
		return
	key(KEY_F)
	key(KEY_ESCAPE)
	cross_edge(-1,"shop")
	approach("exit")
	check(not s.away() and s.harbor.last_return.success,"回店才算带回")
	var sleep:String=s.close_day()
	check(sleep=="" and s.day.day==3,"隔夜 "+sleep)
	if sleep!="": return
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	var leave:String=s.enter("trail")
	check(leave=="","次夜回街 "+leave)
	if leave!="": return
	g._sync(true)
	settle()
	cross_edge(1,"laundry")
	check(t.stamps[box]==2 and s.inv.list_at(box).is_empty() and Lids.empty_feedback(s,box)!="","隔夜没有第二份旧料")
	await _in_frame("box-revisit",box,Lids.Shell.EMPTY)
	var saved:Dictionary=s.inv.items.duplicate(true)
	approach(box)
	check(not g.panel.visible and g.notice.visible and "空纸盒" in g.notice.text,"复访空壳不过空背包")
	key(KEY_E)
	g.interact(box)
	check(not g.panel.visible and s.inv.items==saved,"重复键和直接调用不发第二份货")
	g._apply_access({})

func timeout() -> void:
	start(2)
	var s=g.s
	var box:String=s.harbor.trail.LAUNDRY_BOX
	cross_edge(1,"laundry")
	approach(box)
	var stock:Array=s.inv.list_at(box).duplicate(true)
	s.run.remaining=.25
	g.step(.25)
	check(not s.away() and s.run.remaining==0. and not s.harbor.last_return.success,"搜索中耗尽先撤回")
	check(s.inv.list_at(box)==stock and not g.panel.visible,"没有代拿或留着失效箱柜")
	var receipt:Dictionary=s.harbor.last_return.duplicate(true)
	key(KEY_F)
	g.step(.5)
	check(s.harbor.last_return==receipt and s.inv.list_at(box)==stock,"重放输入不重复结算")

func crossing() -> void:
	start(8)
	place("laundry",905,1)
	var s=g.s
	var t=s.harbor.trail
	g.notice.hide()
	settle()
	var air:float=s.run.remaining
	key(KEY_E)
	settle(114)
	check(t.at=="laundry" and g.world.gate_work and is_equal_approx(s.run.remaining,air-1.9),"钻排水渠要在原地动手")
	await shot("06-drain")
	click(Vector2(760,460),MOUSE_BUTTON_RIGHT)
	check(g.world.gate_work.is_empty() and t.at=="laundry","右键提前停手")
	key(KEY_E)
	settle(106)
	g._background(true)
	check(g.world.gate_work.is_empty(),"失焦撤销未完成的动作")
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	settle()
	check(t.at=="laundry" and t.doors.is_empty(),"恢复焦点不会代为钻过去")
	key(KEY_E)
	settle(240)
	check(t.at=="pump" and t.doors.is_empty(),"主动重试可通过排水渠")

func tower() -> void:
	start(8)
	g.notice.hide()
	var level:=Sections.sections.tower_store.top as int
	place("tower_store",929,level)
	settle()
	approach("trail_tower_weights")
	settle(39)
	check(g.s.harbor.trail.at=="tower_weights" and g.world.bearings.arrival()=="重锤井","同楼层间不重复塔名或来路")
	await shot("07-tower")
	g.s.body.stamina=46.
	g.s.run.health=2
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	settle(18)
	check(g.hud.reserves._bar.visible and g.hud.reserves._health==2,"受伤和消耗体力后按需显示")
	await shot("08-wounded")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await rummage()
	var markers:bool=g.world.markers
	await return_to_box()
	g.world.markers=markers
	timeout()
	await crossing()
	await tower()
	g.queue_free()
	await create_timer(.2).timeout
	print("Search ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<37))
