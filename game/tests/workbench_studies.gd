extends "res://tests/air.gd"
## 同一库存中换装、拆件和出发。实机截图可由 --shots 开启。
const Studies=preload("res://ui/workbench_studies.gd")

func gear_pages(big:bool) -> void:
	var s=night()
	s.day.shop="fresh"
	s.day.hour=9
	s.day.cash=150
	g._apply_access({"large":big,"ink":big,"quiet_motion":true})
	var suffix:="-large" if big else ""
	var original:String=s.inv.add("star_tide","bag",63,"旧磅房")
	var wax:String=s.inv.add("wax","bag",45,"潮滩货箱")
	var cell:String=s.inv.add("cell","bag",77,"冷藏室")
	check(not [original,wax,cell].has(""),"定制用原件")
	if "" in [original,wax,cell]: return
	s.gear.remember(s)
	g._sync(true)
	settle()
	var cash:int=s.day.cash
	g.show_page("gear")
	await shot("legacy"+suffix)
	key(KEY_3)
	check(g.panel.arg=="night" and s.day.cash==cash and s.inv.items.has(cell),"看样不扣款")
	await shot("night"+suffix)
	key(KEY_ESCAPE)
	check(s.inv.items.has(cell) and s.day.cash==cash,"取消保留原件")
	g.show_page("gear")
	press("gear/night")
	press("gear_commit/night")
	check(s.day.cash==cash-12 and s.gear.current(s).id==original and not s.inv.items.has(cell),"装夜航只扣电池和装配费")
	var entries:Array=g.panel.card.find_children("*","Label",false,false).map(func(l):return l.text)
	check("取回干电池 ×1" in entries and "装入蜡块 ×1" in entries,"换装前同时看见取回和装入的饰件")
	await shot("swap"+suffix)
	press("gear/base")
	await shot("remove"+suffix)
	press("gear_commit/base")
	check(s.inv.items.has(cell) and s.inv.items.has(wax) and s.day.cash==cash-12,"拆下归还原编号电池")
	key(KEY_ESCAPE)

func _dial_hold(code:Key,down:bool)->void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.pressed=down
	root.push_input(ev,true)

func _dial_point(at:Vector2)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=at
	ev.global_position=at
	root.push_input(ev,true)

func reserves(big:bool) -> void:
	var s=night()
	g._apply_access({"large":big,"ink":big,"quiet_motion":true})
	var suffix:="-large" if big else ""
	key(KEY_E)
	key(KEY_E)
	settle(42)
	var hud=g.hud.reserves
	check(hud.visible and Air.active(s),"出门显示当前余量")
	await shot("air"+suffix)
	s.run.remaining=19.25
	s.body.stamina=33.
	s.run.health=1
	g._sync()
	check(hud.accessibility_name=="滤罐 0:20，体力 33，健康 1","剩余零头、体力和受伤同步")
	check(is_equal_approx(hud._amount[0],19.25/Air.capacity(s)) and is_equal_approx(hud._amount[1],.33),"墨条与实值一致")
	await shot("wounded"+suffix)
	var dial=hud.dial
	var corners:Vector2=dial.get_global_transform()*Vector2.ONE
	var center:Vector2=dial.get_global_transform()*(dial.size*.5)
	_dial_point(corners)
	check(not dial.inspecting() and not dial.low,"表盘外角不冒出数字")
	_dial_point(center)
	check(dial.inspecting() and dial.reading=="0:20","悬停核对滤罐实际余量")
	await shot("hover"+suffix)
	_dial_point(corners)
	var bindings=preload("res://ui/keymap.gd")
	var before:Dictionary=bindings.dump()
	check(bindings.rebind(KEY_T,KEY_U)=="","滤罐随目标键改绑")
	_dial_hold(KEY_T,true)
	check(not dial.inspecting() and not g.panel.visible,"旧键不继续弹字")
	_dial_hold(KEY_T,false)
	_dial_hold(KEY_U,true)
	check(dial.inspecting() and not g.panel.visible and s.run.remaining==19.25,"按住查看只读，不触发就寝")
	_dial_hold(KEY_U,false)
	check(not dial.inspecting(),"松手恢复图标")
	_dial_hold(KEY_U,true)
	dial._put_away()
	check(not dial.inspecting(),"失焦后恢复图标")
	_dial_hold(KEY_U,false)
	bindings.restore(before)
	s.run.remaining=9.5
	g._sync()
	check(dial.low and dial.reading=="9.5 秒" and not dial.inspecting(),"低余量默认只有警示和缩短的环")
	await shot("low"+suffix)
	s.run.remaining=.05
	g._sync()
	_dial_hold(KEY_T,true)
	check(dial.inspecting() and dial.reading=="不足 0.1 秒" and dial.reading in hud.accessibility_name,"不足十分之一秒不显示整秒或零秒")
	await shot("last"+suffix)
	key(KEY_TAB)
	check(not dial.inspecting(),"开包收回手表数字")
	_dial_hold(KEY_T,false)
	check(not hud.visible,"查看背包时收起")
	key(KEY_ESCAPE)
	check(hud.visible and hud._health==1 and hud._stamina==33,"返回仍显示原有余量")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for crop in Studies.CROPS.values():
		check(Rect2(Vector2.ZERO,Studies.SHEET.get_size()).encloses(crop),"图集采样未越界")
	for big in [false,true]:
		await gear_pages(big)
		await reserves(big)
	g.queue_free()
	await process_frame
	print("Workbench ",checks," checks, ",failed," failed")
	quit(int(failed>0))
