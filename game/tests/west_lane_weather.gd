extends "res://tests/trail_map.gd"
## 关掉按键和标记，复查同一间屋的明暗与降雨。图形模式传 -- --shots。
const Home=preload("res://world/west_lane_home.gd")
const Climate=preload("res://world/climate.gd")

func _drops() -> void:
	var basin:=Home.new()
	basin.advance(8.,0.)
	check(basin.impacts==0,"干天不落水")
	basin.advance(.5,1.)
	check(basin.until_drop>0. and basin.until_drop<Home.FALL,"一滴水离开窗台")
	basin.advance(basin.until_drop+.02,0.)
	check(basin.impacts==1 and is_equal_approx(basin.ripple,.02),"雨停后在途的水仍会碰到盆底")
	for i in 90: basin.advance(.1,0.)
	check(basin.impacts==1,"停雨后不再敲盆")
	var curtain:=Home.new()
	var shower:=Home.new()
	for i in 600:
		curtain.advance(.05,.96)
		shower.advance(.05,.24)
	check(curtain.impacts>shower.impacts and shower.impacts>1,"雨急时汇水快")
	for item in [basin,curtain,shower]: item.free()

func _step(n:int) -> void:
	for i in n: g.step(1./60.)

func run() -> void:
	_drops()
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g._apply_access({"quiet_motion":false,"show_keys":false})
	g.world.markers=false
	var m=g.world
	var s=g.s
	var home:Home=m.house._home
	_step(25)
	check(home.is_visible_in_tree() and m.weather.intensity>0.,"七点醒来，窗外仍在下雨")
	for pane in Home.GLASS: check(pane in m.house._panes,"窗格随同一场雨变化")
	await shot("rain-wake")
	_step(180)
	check(m.places.has("bedside") and not m.markers and not m.show_keys,"床头仍能取手机")
	await shot("rain-bedroom")
	s.flow.stage="trading"
	s.flow.rank=1
	s.flow.flags={"mobile":true,"read_tip":true,"bag":true,"till":true,"shelf":true,"sign":true}
	s.day.shop="closed"
	s.day.day=2
	s.day.hour=18
	s.inv.opening_kit=false
	s.flow.acknowledged=2
	s.trade.queue.clear()
	for n in range(1,101):
		if Climate.forecast(2,n)=="雨天":
			s.draw_seed=n
			break
	s.level=1
	s.feet=Vector2(475,615)
	g._sync(true)
	_step(68)
	var till=m.closeup
	check(till.visible and not home.is_visible_in_tree(),"柜台机位不透出楼上的雨")
	till.clock=21.7
	_step(2)
	var beam:Vector2=till._lens.get_shader_parameter("headlights")
	check(beam.y>.05,"雨夜车灯掠过玻璃")
	await shot("rain-till")
	g._apply_access({"quiet_motion":true,"show_keys":false})
	_step(2)
	beam=till._lens.get_shader_parameter("headlights")
	check(beam.y==0.,"减少动态时不扫光")
	g._apply_access({"quiet_motion":false,"show_keys":false})
	s.feet=Vector2(305,615)
	check(s.enter("trail")=="","出门到铺子门前")
	g._sync(true)
	_step(61)
	check(m.street.trail_stage.visible and m.at_night_door(),"从门前出发")
	await shot("rain-porch")
	s.finish(true)
	s.level=2
	s.feet=Vector2(417,465)
	g._sync(true)
	_step(70)
	check(home.is_visible_in_tree() and home._night,"归来仍是同一扇窗")
	await shot("rain-back")
	g.queue_free()
	await create_timer(.25).timeout
	print("West Lane weather ",checks," checks, ",failed," failed")
	quit(int(failed>0))
