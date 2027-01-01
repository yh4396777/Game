extends SceneTree
## godot --path game --resolution 1280x720 --script res://tests/cases.gd
## 只使用主控沙盒。一份进度连走七晚，键鼠事件经过真实视口。
const Main = preload("res://main.gd")
const STEP := 1.0/30.0
const SITES := ["shore","office","sealed"]
const GOODS := {1:["oilskin","coil","spring"],4:["cord","lens","coil"]}
var game
var directory := ""
var frames := 0
var checks := 0
var first := {}
var later := {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("实机内匣检查需要图形窗口。")
		quit(1)
		return
	root.size=Vector2i(1280,720)
	directory=ProjectSettings.globalize_path("res://../build/cases").simplify_path()
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		push_error("创建内匣截图目录失败")
		quit(1)
		return
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	var passed: bool=await _story()
	game.queue_free()
	await create_timer(.3).timeout
	print("Results: %d checks, %d frames, %d failed" % [checks,frames,0 if passed else 1])
	quit(0 if passed else 1)

func _check(ok: bool, what: String) -> bool:
	checks+=1
	if not ok:
		push_error("第 %d 夜 · %s · %s / %s · %s" % [game.s.day.day,game.s.harbor.area,game.panel.page,game.panel.arg,what])
	return ok

func _paint() -> void:
	for n in 3: await process_frame
	await RenderingServer.frame_post_draw

func _shot(label: String) -> bool:
	preload("res://tests/visible_copy.gd").review(root,label,_check)
	await create_timer(.24).timeout
	await _paint()
	var pic:=root.get_texture().get_image()
	if not _check(pic.get_size()==Vector2i(1280,720) and pic.save_png(directory.path_join(label+".png"))==OK,label): return false
	if label in ["08-success","12-timeout"]:
		# 确认底色绘于字后。只检查提示中心文字区域，排除街景和面板边缘。
		var notice=game.notice
		var pixels: Transform2D=root.get_stretch_transform()*notice.get_global_transform_with_canvas()
		var zone:=Rect2i(pixels*Rect2(Vector2.ZERO,notice.size))
		zone=zone.grow(-8).intersection(Rect2i(Vector2i.ZERO,pic.get_size()))
		var bright:=0
		for y in range(zone.position.y,zone.end.y):
			for x in range(zone.position.x,zone.end.x):
				if pic.get_pixel(x,y).get_luminance()>.60: bright+=1
		print("NOTICE ",label," ",zone," visible ",notice.visible," bright ",bright)
		if not _check(notice.visible and bright>50,"撤离提示可读"): return false
	frames+=1
	print("FRAME ",label)
	return true

func _key(code: Key, pressed: bool) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=pressed
	root.push_input(event,true)

func _tap(code: Key) -> void:
	_key(code,true)
	_key(code,false)

func _mouse(control, pos: Vector2, mode: String) -> void:
	var point: Vector2=control.get_global_transform_with_canvas()*pos
	var event: InputEventMouse
	if mode=="drag":
		event=InputEventMouseMotion.new()
		event.button_mask=MOUSE_BUTTON_MASK_LEFT
	else:
		event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=mode=="down"
		if event.pressed: event.button_mask=MOUSE_BUTTON_MASK_LEFT
	event.position=point
	event.global_position=point
	root.push_input(event,true)

func _click(control, pos: Vector2, button:=MOUSE_BUTTON_LEFT) -> void:
	# 按下可能同步换页。两个事件都用原页面在视口中的位置。
	var point: Vector2=control.get_global_transform_with_canvas()*pos
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=point
		event.global_position=point
		event.button_index=button
		event.pressed=pressed
		if pressed: event.button_mask=MOUSE_BUTTON_MASK_LEFT if button==MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
		root.push_input(event,true)

func _walk(id: String, page := "") -> bool:
	var w=game.world
	if not _check(w.places.has(id),"地点 "+id): return false
	w.request(id)
	for n in 1200:
		game.step(STEP)
		if game.panel.visible or w.goal=="": break
	if id.begins_with("to_"):
		return _check(game.s.harbor.area==id.trim_prefix("to_"),"换区 "+id)
	return _check(w.nearby()==id and game.panel.page==page,"步行到 "+id)

func _depart(day: int) -> bool:
	if day>1: game.command("settle")
	game.command("wait/18")
	game.command("confirm/18")
	if not _check(game.s.day.day==day and game.s.day.hour==18,"结算并进入傍晚"): return false
	if not _walk("door","night"): return false
	game.command("depart/street")
	_tap(KEY_CTRL)
	return _check(game.s.away() and game.world.quiet,"临街门出发")

func _open_detail(mouse: bool) -> bool:
	var panel=game.panel
	if mouse:
		await _paint()
		_click(panel.pack,panel.pack._inner.get_center())
	else: _tap(KEY_C)
	if not _check(panel.page=="lock","进入内匣"): return false
	var detail=panel.get_child(0)
	detail.set_process(false)
	return _check(detail._inner and detail._picking() and detail._allowed(),"只用已学的双潮纹")

func _operate(loc: String, mouse: bool, cancel: bool) -> bool:
	var s=game.s
	var panel=game.panel
	var xp: int=s.skills.progress.pick
	var original: Dictionary=s.inv.items.duplicate(true)
	var stamp: String="case:"+loc
	var last: int=s.market.flags.get(stamp,-3)
	var selected: String=panel.pack._selected
	if not await _open_detail(mouse): return false
	var c=panel.get_child(0)
	var duration: float=s.skills.pick_time()*.5+.02
	var before: float=s.run.remaining
	var start:=Vector2.UP.rotated(-.675)*139
	var end:=start.rotated(1.38)
	var hub: Vector2=c.LOCK_PLATE
	if mouse:
		_mouse(c,hub+start,"down")
		_mouse(c,hub+end,"drag")
	else:
		_key(KEY_E,true)
		_key(KEY_RIGHT,true)
	game.step(duration)
	c._process(duration)
	if not _check(c.phase==c.FOLD and c._return_arc and s.run.remaining<before,"半程换向，计时继续"): return false
	if not _check(original==s.inv.items and xp==s.skills.progress.pick,"半程不出货"): return false
	if cancel:
		if mouse:
			_mouse(c,hub+end,"up")
			_click(c,hub,MOUSE_BUTTON_RIGHT)
		else:
			_tap(KEY_ESCAPE)
			_key(KEY_RIGHT,false)
			_key(KEY_E,false)
		if not _check(panel.page=="pack" and panel.arg==loc and panel.pack._selected==selected,"中止后保持原容器和选中项"): return false
		if not _check(original==s.inv.items and xp==s.skills.progress.pick,"中止不消耗物品、不加熟练度"): return false
		return _check(s.case_available(loc) and last==s.market.flags.get(stamp,-3),"中止不占用三日周期")
	if loc=="shore" and not mouse and not await _shot("02-fold"): return false
	if mouse:
		_mouse(c,hub+start,"drag")
	else:
		_key(KEY_RIGHT,false)
		_key(KEY_LEFT,true)
	game.step(duration)
	c._process(duration)
	if mouse: _mouse(c,hub+start,"up")
	else: _key(KEY_LEFT,false)
	if not _check(c.stage==1 and original==s.inv.items,"把手未压下时仍无收获"): return false
	if mouse:
		var lever: Vector2=c.LEVER
		var hand:=Vector2(272,0)
		_mouse(c,lever+hand,"down")
		_mouse(c,lever+hand.rotated(.68),"drag")
		if loc=="shore":
			game.step(.21)
			c._process(.21)
			if not _check(c.drag and c.phase>.5 and not c._finished,"鼠标压柄途中"): return false
			if not await _shot("08a-handle"): return false
		_mouse(c,lever+hand.rotated(.68),"up")
	else: _key(KEY_DOWN,true)
	game.step(.42)
	c._process(.42)
	if not mouse:
		_key(KEY_DOWN,false)
		_key(KEY_E,false)
	if not _check(panel.page=="pack" and panel.arg==loc,"回到原容器"): return false
	if not _check(s.inv.items.size()==original.size()+1 and not s.unlocked,"只新增一件，不开铁柜"): return false
	return _check(s.skills.progress.pick==mini(xp+1,5) and not s.case_available(loc) and s.market.flags.get(stamp)==s.day.day,"熟练度和冷却各记一次")

func _point(item: Dictionary) -> Vector2:
	var grid: Dictionary=game.panel.pack._grids[item.loc]
	return grid.area.position+(Vector2(item.x,item.y)+Vector2(.5,.5))*grid.step

func _take(item: Dictionary, mouse: bool) -> bool:
	var pack=game.panel.pack
	if mouse:
		_click(pack,_point(item),MOUSE_BUTTON_RIGHT)
		var action:int=pack._menu.find_custom(func(entry):return entry[0]=="move")
		if not _check(action>=0 and item.loc==pack._loc,"右键展开菜单，原物不动"): return false
		_click(pack,pack._menu_origin+Vector2(pack._menu_width()*.5,action*48+24))
	else:
		# 在实际格盘把本轮奖励移入背包，避开原有手电及上一件。
		_tap(KEY_ENTER)
		if not _check(pack._held==item.id,"键盘选中新增材料"): return false
		for x in pack._display_size(item.loc).x-item.x: _tap(KEY_RIGHT)
		if not _check(pack._hit()=="bag","跨入背包网格"): return false
		for y in pack._cell("bag").y: _tap(KEY_UP)
		for n in 4: _tap(KEY_DOWN)
		for n in 2*SITES.find(item.loc): _tap(KEY_RIGHT)
		_tap(KEY_ENTER)
	return _check(item.loc=="bag" and item.home==pack._loc,"实际占用背包格位")

func _visit(loc: String, day: int) -> bool:
	var s=game.s
	var panel=game.panel
	var index:=SITES.find(loc)
	var prefix: String=["01-shore","04-office","06-sealed"][index]
	if loc=="office" and not _walk("to_ferry"): return false
	if loc=="sealed" and (not _walk("to_street") or not _walk("to_depot")): return false
	if loc=="shore" and day in [2,3]:
		return _check(not s.case_available(loc) and not game.world.places.has(loc),"涨潮时货箱不可见")
	if not _walk(loc,"pack"): return false
	if day in [2,3,7]:
		_tap(KEY_C)
		if not _check(panel.page=="pack" and not panel.pack._has_case() and not s.case_available(loc),"未到期或留货时不能再开"): return false
		if day==7:
			var old: Dictionary=later[loc]
			if not _check(s.inv.items.get(old.id)==old,"新一轮低潮保留退回原物"): return false
			var item: Dictionary=s.inv.items[old.id]
			_click(panel.pack,_point(item))
			if not _check(panel.pack._selected==old.id,"可选中上轮留下的材料"): return false
			if not await _shot(["13-retained","14-office","15-sealed"][index]): return false
			if not _take(item,true): return false
			if not _check(not s.case_available(loc),"尚未撤离不能再出一件"): return false
		_tap(KEY_B)
		return true
	if not _check(panel.pack._has_case(),"可见的内匣入口 "+loc): return false
	if day==1 and not await _shot(prefix): return false
	var mouse:=day==4
	if mouse: _click(panel.pack,_point(s.inv.list_at(loc)[0]))
	else: _tap(KEY_RIGHT)
	if not _check(panel.pack._selected!="","退出测试前选中一件普通物品"): return false
	if not await _operate(loc,mouse,true): return false
	if not await _operate(loc,mouse,false): return false
	var id: String=panel.pack._selected
	var item: Dictionary=s.inv.items.get(id,{})
	if not _check(item.get("loc")==loc and item.origin==s.CASES[loc][1] and item.kind==GOODS[day][index],"新材料先落在原容器"): return false
	print("DAY ",day," ",loc," ",item.origin," ",item.id," ",item.kind," slot ",item.x,",",item.y)
	var original: Dictionary=item.duplicate(true)
	var stamp: int=s.skills.progress.pick
	game.command("case/"+loc)
	game.command("unbolt/pick")
	if not _check(panel.page=="pack" and stamp==s.skills.progress.pick and not panel.pack._has_case(),"不可重复开匣"): return false
	var name: String=(["09-cord","10-lens","11-coil"] if mouse else ["03-oilskin","05-coil","07-spring"])[index]
	if not await _shot(name): return false
	if not _take(item,mouse): return false
	if mouse: later[loc]=original
	else: first[loc]=original
	_tap(KEY_B)
	return _check(not panel.visible and not s.case_available(loc),"关包后原地点不能再开")

func _story() -> bool:
	var s=game.s
	if not _walk("build","build"): return false
	game.command("skills/pick")
	game.command("skill/learn:pick")
	if not _check(s.skills.knows("pick") and s.skills.progress.pick==0,"在工坊学会撬锁"): return false
	_tap(KEY_ESCAPE)
	_tap(KEY_ESCAPE)
	for day in range(1,8):
		if not _depart(day): return false
		if day not in [5,6]:
			for loc: String in SITES:
				if not await _visit(loc,day): return false
				if day==2 and loc=="office":
					if not _walk("cold","pack"): return false
					_tap(KEY_F)
					_tap(KEY_B)
				if day==3 and loc=="sealed":
					if not _walk("shipment","pack"): return false
					_tap(KEY_F)
					_tap(KEY_B)
		if day==4:
			game.step(s.run.remaining+1)
		else:
			if not _walk("exit"): return false
			game.step(s.run.HOLD+.02)
		if not _check(not s.away() and s.day.hour==22 and s.harbor.last_return.success==(day!=4),"撤离结果"): return false
		for original: Dictionary in first.values():
			var item: Dictionary=s.inv.items.get(original.id,{})
			if not _check(item.get("loc")=="bag" and item.home=="" and item.kind==original.kind,"首晚带回物保留"): return false
		if day==1:
			if not _check(s.harbor.last_return.count==3,"首夜带回三件"): return false
			if not await _shot("08-success"): return false
		if day==4:
			if not _check(s.harbor.last_return.count==0 and s.run.remaining==0,"时间耗尽没有带回物"): return false
			for original: Dictionary in later.values():
				if not _check(s.inv.items.get(original.id)==original,"失败物按原编号、品质、位置、朝向原样退还"): return false
			if not await _shot("12-timeout"): return false
		if day==7:
			if not _check(s.harbor.last_return.count==3,"最后带回三件原物"): return false
			for original: Dictionary in later.values():
				var item: Dictionary=s.inv.items.get(original.id,{})
				if not _check(item.get("loc")=="bag" and item.home=="" and item.q==original.q,"第七夜找回同一件"): return false
	return _check(first.size()==3 and later.size()==3,"三处内匣各完成键鼠双路径")
