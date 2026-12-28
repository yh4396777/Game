extends SceneTree
## Godot --headless --path game --script res://tests/districts.gd
## 去掉 --headless 可将实机图保存到 build/city-qa。仅操作沙盒和内存快照。
const Session = preload("res://core/session.gd")
const City = preload("res://raid/districts.gd")
const Routes = preload("res://ui/routes.gd")
const Main = preload("res://main.gd")
var passed := 0
var failed := 0
var game
var directory := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if ok:
		passed+=1
	else:
		failed+=1
		push_error(label)

func _frame(name_id: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await create_timer(.3).timeout
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	_check(shot.save_png(directory.path_join(name_id+".png"))==OK,name_id)
	if name_id=="seven":
		var scale_by := Vector2(shot.get_size())/Vector2(1600,900)
		for n in 7:
			var p := Vector2(City.SITES.fringe.event[0]-80+n*10,274)
			var at: Vector2 = game.world.stage.to_global(p)*scale_by
			var light := shot.get_pixelv(Vector2i(at))
			_check(light.r>.75 and light.g>.55,"控制台第 %d 盏灯可见" % (n+1))

func _key(key: Key) -> void:
	var press := InputEventKey.new()
	press.keycode = key
	press.pressed = true
	game._input(press)

func _wait(steps: int) -> void:
	for i in steps: game.step(1./30)

func _walk(id: String) -> void:
	game.world.request(id)
	# 远端的街口要静步绕过梯口，再横穿楼层。
	for n in 36*30:
		game.step(1./30)
		if game.world.goal=="": break
	_check(game.world.goal=="","走到 "+id)

func _press(at: Vector2) -> void:
	for pressed in [true,false]:
		var click := InputEventMouseButton.new()
		click.pressed = pressed
		click.button_index = MOUSE_BUTTON_LEFT
		if pressed: click.button_mask=MOUSE_BUTTON_MASK_LEFT
		click.position = at
		click.global_position = at
		root.push_input(click,true)

func _click(id: String) -> void:
	var at: Vector2 = game.world.stage.to_global(game.world.pin(id))
	if DisplayServer.get_name()!="headless" and game.s.harbor.city.preview!="":
		await RenderingServer.frame_post_draw
		_check(game.world._focus_rect.has_area(),"报价按钮 "+id)
		at = game.world._focus_rect.get_center()
	_press(at)
	_check(game.world.goal==id,"点击 "+id)
	_wait(2)

func _run() -> void:
	directory = ProjectSettings.globalize_path("res://../build/city-qa/").simplify_path()
	DirAccess.make_dir_recursive_absolute(directory)
	game = Main.new()
	game.sandbox = true
	root.add_child(game)
	game.set_process(false)
	var s = game.s
	var districts := {}
	for name_id: String in s.harbor.DISTRICTS.values(): districts[name_id]=true
	_check(districts.size()==9,"九区")
	_orders()
	_rejections()
	_walk_markers()
	for area: String in City.SITES:
		if await _route(area)!=true: _check(false,"中断 "+area)
	game.queue_free()
	await create_timer(.35).timeout
	print("City: %d passed, %d failed" % [passed,failed])
	quit(1 if failed else 0)

func _walk_markers() -> void:
	for id: String in Routes.PINS:
		var s = Session.new()
		s.start(42)
		s.day.hour=18
		_check(s.enter("walk_"+id)=="" and s.harbor.area=="street" and s.harbor.marked==id,"临街路标 "+id)
		var other = Session.new()
		_check(other.restore(JSON.parse_string(JSON.stringify(s.dump()))) and other.harbor.marked==id,"读档保留路线 "+id)
		other.level = other.harbor.street_level(id)
		other.feet = Vector2(other.harbor.STREET_DOORS[id],765-other.level*150)
		other.harbor.cross(other,"to_"+id)
		_check(other.harbor.area==id and other.harbor.marked=="","抵达后收起路标 "+id)

func _orders() -> void:
	var s=Session.new()
	s.start(42)
	for area: String in City.CONTRACTS:
		var h=s.harbor
		s.day.hour=18
		s.day.raid="fresh"
		h.shortcuts[area]=true
		_check(s.enter(area)=="","委托地点")
		_check(h.inspect(s,"district_event")=="" and h.city.preview=="","不能跨层问价")
		var point: Array=City.SITES[area].event
		s.level=point[1]
		s.feet=Vector2(point[0],765-s.level*150)
		h.inspect(s,"district_event")
		s.run.tick(.6,s.feet.x,s.level,true)
		h.inspect(s,"district_event")
		s.finish(true)
		var order: Dictionary=s.market.orders.values()[0]
		_check(s.market.execute(s,"deliver:"+order.id)!="","空单不付款")
		s.inv.add(order.kind,"bag",order.min_q-1,"测试")
		_check(s.market.execute(s,"lock:"+order.id)!="","品质不够")
		for n in order.qty:
			s.inv.add(order.kind,"bag",order.min_q,"测试")
			_check(s.market.execute(s,"lock:"+order.id)=="","锁定现货")
		var before: int=s.day.cash
		_check(s.market.execute(s,"deliver:"+order.id)=="" and s.day.cash==before+order.total,"按实价交付")
		_check(s.market.execute(s,"deliver:"+order.id)!="" and s.day.cash==before+order.total,"重复交付不发奖")

func _rejections() -> void:
	for area in ["office","club","subway"]:
		var s = Session.new()
		s.start(243)
		s.day.hour = 18
		s.harbor.shortcuts[area]=true
		s.enter(area)
		var point: Array = City.SITES[area].event
		s.level = point[1]
		s.feet = Vector2(point[0],765-s.level*150)
		match area:
			"office": s.day.pressure=4
			"club": s.market.orders={"a":{},"b":{},"c":{}}
			"subway": s.day.cash=City.PRICE-1
		var cash: int = s.day.cash
		var orders: int = s.market.orders.size()
		_check(_accept(s)!="" and City.available(s),"失败仍可再试 "+area)
		_check(s.day.cash==cash and s.market.orders.size()==orders and s.inv.count_kind("relic")==0,"无损失败 "+area)
		if area=="subway":
			s.day.cash=City.PRICE
			for i in s.inv.capacity("bag"): s.inv.add("screw","bag",22,"测试")
			_check(_accept(s)!="" and s.day.cash==City.PRICE and City.available(s),"满包不扣款")
			continue
		s.day.pressure=0
		s.market.orders.clear()
		_accept(s)
		_check(s.market.orders.size()==1 and not City.available(s),"重新签单 "+area)
		s.finish(false)
		s.day.rep=45
		s.day.day+=3
		s.market.settle(s)
		_check(s.market.orders.is_empty() and s.day.rep==39,"失约扣声望 "+area)
		_check(not City.available(s),"间隔未到 "+area)
		s.day.day+=3
		_check(City.available(s),"第六天可再接 "+area)

func _accept(s) -> String:
	s.harbor.inspect(s,"district_event")
	s.run.tick(.5,s.feet.x,s.level,true)
	return s.harbor.inspect(s,"district_event")

func _route(area: String) -> bool:
	var site: Dictionary = City.SITES[area]
	var s = game.s
	var h = s.harbor
	var w = game.world
	s.day.hour=18
	s.day.raid="fresh"
	game._sync(true)
	w.weather._process(4.)
	game.panel.large_type = area=="club"
	game.panel.show_keys = area!="club"
	game.show_page("night")
	if area in ["office","club","scrapyard"]:
		await process_frame
		_press(game.panel.card.get_global_transform_with_canvas()*Routes.PINS[area])
	else: _key(KEY_4+City.SITES.keys().find(area))
	_check(game.panel.arg==area,"地图选点 "+area)
	if area=="fringe": await _frame("route")
	if area=="club":
		await _frame("route-large")
		_press(game.panel.card.get_global_transform_with_canvas()*Vector2(805,473))
		game.panel.large_type=false
		game.panel.show_keys=true
	else:
		_key(KEY_E)
	_check(s.away() and h.area=="street" and h.marked==area,"从街边出发 "+area)
	w.quiet=true
	_wait(24)
	if area=="factory": await _frame("upper")
	var at: int=h.STREET_DOORS[area]
	s.feet.x=at
	h.cross(s,"to_"+area)
	_check(h.area=="street","地面不能穿楼 "+area)
	s.feet=w.player.position
	_walk("to_"+area)
	_check(h.area==area and h.marked=="","栈桥换区 "+area)
	_wait(27)
	await _frame(area)
	_walk(site.room)
	_check(game.panel.page=="pack" and game.panel.arg==site.room,"容器 "+area)
	var stock: Array=s.inv.list_at(site.room)
	if stock.is_empty(): return false
	var specimen: String=stock[0].id
	_check(s.inv.move(specimen,"bag")=="" and s.inv.items[specimen].home==site.room,"实物入包 "+area)
	_key(KEY_ESCAPE)
	_walk("district_event")
	_wait(35)
	await _frame(area+"-event")
	if area in ["office","club","subway"]:
		_check(h.city.preview!="","显示报价 "+area)
		_key(KEY_B)
		_wait(1)
		_check(h.city.preview=="","开包中断 "+area)
		_key(KEY_ESCAPE)
		_wait(3)
		_key(KEY_E)
		_key(KEY_E)
		_check(h.city.preview!="","防重复提交 "+area)
		_wait(12)
		var balance: int=s.day.cash
		var count: int=s.market.orders.size()
		await _click("district_event")
		_check(h.city.preview=="","确认交易 "+area)
		_key(KEY_E)
		if area=="subway":
			_check(s.day.cash==balance-City.PRICE and s.inv.count_kind("relic")==1,"黑市采购一次")
		else:
			_check(s.market.orders.size()==count+1 and s.day.cash==balance,"仅签一单 "+area)
	elif area=="fringe":
		_check(h.searched.has("relay_call") and not h.searched.has("relay_lit"),"七人线索")
		s.harbor.registered=true
		_key(KEY_E)
		_check(h.searched.has("relay_lit"),"七盏灯")
		_wait(3)
		if DisplayServer.get_name()!="headless":
			await create_timer(.9).timeout
			await _frame("seven")
	else:
		_key(KEY_E)
		_check(s.inv.list_at(site.room).size()==stock.size(),"设备只产出一次 "+area)
	var other=Session.new()
	_check(other.restore(JSON.parse_string(JSON.stringify(s.dump()))) and other.harbor.area==area and other.harbor.city.preview=="","现场读档 "+area)
	_walk("to_street")
	_check(h.area=="street" and s.level==2 and s.feet==Vector2(at,465),"原路返回 "+area)
	_walk("to_"+area)
	_check(h.area==area and s.inv.items[specimen].home==site.room,"再入不刷货 "+area)
	for kind in ["wood","screw"]: s.inv.add(kind,"bag",8,"修路测试")
	_walk("fix_"+area)
	_check(not h.can_start(area),"待确认 "+area)
	_key(KEY_E)
	_check(h.can_start(area),"修通 "+area)
	s.finish(false)
	_check(s.inv.items[specimen].loc==site.room,"撤离失败归还 "+area)
	if area=="subway": _check(s.inv.count_kind("relic")==1,"付款藏品保留")
	s.day.hour=18
	s.day.raid="fresh"
	_check(s.enter(area)=="" and h.area==area,"近路直达 "+area)
	s.finish(true)
	return true
