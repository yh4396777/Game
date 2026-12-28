extends SceneTree
## godot --headless --path game --script res://tests/play.gd
## Seed 2, isolated slots, synchronous input and navigation. No renderer required.
const Main = preload("res://main.gd")
const Store = preload("res://core/save_store.gd")
const DT := 1.0 / 30.0
var game
var passed := 0
var failed := 0
var slot: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for test in [_accessibility, _counter, _staging, _equipment, _last_water, _inner_cases, _expedition, _failure, _manual, _carry]:
		slot = "qa_play_%d_%d_" % [OS.get_process_id(), Time.get_ticks_usec()]
		game = Main.new()
		game.sandbox = true
		game.saves = Store.new(slot)
		root.add_child(game)
		game.set_process(false)
		if not game._loaded:
			_check(false, "main scene did not load")
			game.queue_free()
			break
		game.step(0)
		if test.call() != true:
			_check(false, "%s did not finish" % test.get_method())
		game.queue_free()
		await process_frame
		for index in 2:
			var path := "user://%s%d.json" % [slot, index]
			if FileAccess.file_exists(path):
				_check(DirAccess.remove_absolute(path) == OK, "remove isolated save")
	await create_timer(0.3).timeout
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FAIL " + message)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	if code == KEY_F:
		game.panel.pack._input(event)
	else:
		game._input(event)
		if code==KEY_CTRL:
			event.pressed=false
			game._input(event)


func _mouse(button: MouseButton, position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = position
	event.pressed = true
	game._unhandled_input(event)


func _travel(id: String, page: String, click := false, destination := "") -> bool:
	var w = game.world
	if click:
		var pos: Vector2 = w.stage.to_global(w.pin(id))
		_check(Rect2(0, 0, 1600, 900).has_point(pos), id + " visible on screen")
		_mouse(MOUSE_BUTTON_LEFT, pos)
	else:
		w.request(id)
	_check(w.goal == id and not game.panel.visible, id + " schedules movement first")
	for i in 1200:
		game.step(DT)
		if game.panel.visible or w.goal.is_empty():
			break
	var reached: bool = game.s.harbor.area==destination if destination!="" else w.nearby()==id
	var arrived: bool = reached and game.panel.page == page
	_check(arrived, "%s expected %s, got %s at %s" % [id, page, game.panel.page, w.nearby()])
	return arrived


func _reload() -> bool:
	if game.saves.prefix != "user://" + slot or not game.saves.save(game.s.dump()):
		return false
	var reader := Store.new(slot)
	if not game.s.restore(reader.load_latest()):
		return false
	game.panel.clear()
	game._sync(true)
	if game.s.trade.serving:
		game.show_page("dialog")
	return reader.sequence == game.saves.sequence


func _fallback() -> bool:
	# Damage only the checksum of the newest test generation.
	var n: int = game.saves.sequence
	if n < 2: return false
	var path := "user://%s%d.json" % [slot, n % 2]
	var wrapper: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	wrapper.digest = "corrupt"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify(wrapper))
	file.close()
	var reader := Store.new(slot)
	var state := reader.load_latest()
	return reader.sequence == n - 1 and state.trade.serving and int(state.day.cash) == 60


func _accessibility() -> bool:
	game.command("pause")
	game.command("access")
	var panel=game.panel
	_check(panel.speaker,"dialogue names enabled by default")
	for k in panel.OPTIONS:
		game.command("option/"+k)
	_check(not panel.speaker,"a player may hide names")
	game.command("option/speaker")
	_check(panel.instant and panel.speaker and panel.captions and panel.quiet_motion,"independent assistance settings")
	_check(not game.world.show_keys and game.world.large_type and game.world.deep_ink and not game.world.auto_zoom,"linked view settings")
	var state: Dictionary=game._snapshot()
	game._apply_access({})
	_check(panel.speaker and game.world.auto_zoom,"defaults when settings are absent")
	game._apply_access(state.settings)
	_check(panel.speaker and not game.world.auto_zoom and game.saves.save(state),"save and restore settings")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	if not _travel("till","open"): return false
	game.command("open")
	_key(KEY_E)
	_check(panel._speech.visible_ratio==1.0 and panel._byline.text=="陶叔","instant dialogue with name")
	panel.advance_line()
	_check(panel._choices.size()==4 and panel._choices[0].position.y<panel._choices[1].position.y,"single column at large type")
	return true

func _counter() -> bool:
	var s = game.s
	var w = game.world
	_check(s.level == 3 and s.day.cash == 60, "new shop")
	if not w.follow:
		_key(KEY_C)
	game.step(0.5)
	var initial_scale: float = w.stage.scale.x
	for i in 3:
		_mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(800, 450))
	game.step(0.5)
	_check(w.follow, "follow camera")
	_check(w.stage.scale.x > initial_scale, "mouse wheel enlarges the follow view")
	for i in 3:
		_mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2(800, 450))
	game.step(0.5)
	_check(is_equal_approx(w.zoom,1.0),"return to the initial field of view")
	if not _travel("book", "journal", true): return false
	_key(KEY_ESCAPE)
	_key(KEY_H)
	game.step(DT)
	_key(KEY_S)
	for i in 180:
		game.step(DT)
		if s.level == 2: break
	_check(s.level == 2 and not w.markers, "keyboard stairs without markers")
	_key(KEY_H)
	_key(KEY_C)
	game.step(0.5)
	_check(not w.follow, "overview camera")
	if not _travel("till", "open", true): return false
	game.panel.command.emit("open")
	_check(s.day.shop == "open" and s.trade.current().id == "tao", "open with Tao")
	_key(KEY_TAB)
	game.step(3)
	_check(game.panel.page == "pack" and s.trade.patience == 57, "bag keeps patience running")
	_key(KEY_B)
	_key(KEY_ESCAPE)
	game.step(10)
	_check(game.paused and s.trade.patience == 57, "pause freezes patience")
	_key(KEY_ESCAPE)
	_key(KEY_E)
	game.step(65)
	_check(game.panel.page == "dialog" and s.trade.patience == 57, "service freezes patience")
	_key(KEY_2)
	_check(game.panel.page == "more" and s.tao, "listen without accepting a deal")
	_key(KEY_1)
	_check(game.panel.page=="bid" and game.panel.direct_sale,"indistinguishable stock goes directly to quote")
	game.command("goods")
	_check(game.panel.page == "goods", "alternative items remain available")
	var water: String = s.inv.owned().filter(func(i): return i.kind == "water")[0].id
	var stock: Dictionary = s.inv.dump()
	game.command("bid/" + water)
	game.command("reserve/" + water)
	_check(game.panel.page == "reserve" and s.after_sale(water) == 1, "protected preview")
	_key(KEY_ESCAPE)
	_check(game.panel.page == "bid" and s.inv.dump() == stock and s.day.cash == 60, "cancel")
	game.command("reserve/" + water)
	_check(_reload() and s.trade.serving and s.day.cash == 60 and s.tao, "reload before sale")
	_key(KEY_1)
	game.command("bid/" + water)
	game.command("sell/" + water)
	_check(game.panel.page == "reserve" and s.inv.dump() == stock, "cannot bypass confirmation")
	game.command("sell/" + water)
	game.command("sell/" + water)
	_check(_reload() and s.day.cash == 68 and s.inv.count_kind("water") == 1
		and s.trade.queue.size() == s.trade.buyers - 1, "sale commits exactly once")
	_check(_fallback(), "invalid checksum falls back to the prior open transaction")
	for i in s.trade.queue.size():
		_key(KEY_E)
		_key(KEY_SPACE)
	_check(s.day.shop == "closed" and s.day.hour == 8 and s.day.rep == 50, "one closing")
	return _travel("shelf", "pack")


func _staging() -> bool:
	var w = game.world
	var c = w.closeup
	_key(KEY_H)
	_key(KEY_C)
	game.step(0.4)
	w.camera(0.3)
	game.step(0.4)
	_check(not w.markers and game.hud.tip=="till" and is_equal_approx(w.zoom,1.3), "guide works with hidden pins")
	game.command("action")
	for i in 380: game.step(DT)
	if not c.visible: return false
	_check(game.panel.page=="open" and absf(w.player.position.x-w.places.till[0])<1, "behind till before opening")
	game.command("open")
	for i in 12: game.step(DT)
	_check(c.visitor.visible and c.openness>0.7 and game.audio._target>0.55, "door reveals rain during entry")
	for i in 30: game.step(DT)
	_check(c.guest_x==613 and c.openness<0.01 and game.audio._target<0.01, "arrival and shelter")
	_check(c.caster.position.z < -c.TABLE and c.visitor.position.z > -c.TABLE, "table separates both lanes on arrival")
	_check(c.set3.has_node("WetThreshold") and c.visible and c.visitor.visible, "floor mesh and visible visitor")
	for z: float in [1.3,0.8,1.0]:
		w.zoom = z
		game.step(DT)
		for p in [[453,510,c.DOOR,"door"],[825,579,c.TABLE,"till"],[1175,405,c.GLASS,"shelf"]]:
			var at: Vector2 = c.projected(c._point(p[0],p[1],p[2]))
			_check(w.at_pointer(w.stage.to_local(at))==p[3], "projected target "+p[3]+" at "+str(z))
	for direction: float in [0.24,-0.24]:
		w.weather.wind = direction
		game.step(DT)
		_check(is_equal_approx(c.wind,direction), "matching harbor wind")
	_key(KEY_E)
	game.step(DT)
	_check(c._person=="tao" and c.held_kind=="water" and c._seals==1 and game.s.inv.count_kind("water")==2, "one bottle on the counter, no transfer yet")
	_key(KEY_1)
	game.command("goods")
	game.panel._choices[0].grab_focus()
	game.step(DT)
	_check(c.held_kind=="water" and c.item.visible, "preview follows focused offer")
	_key(KEY_ESCAPE)
	game.step(DT)
	_check(c.held_kind=="water" and game.s.day.cash==60, "back to the original bottle without handover")
	_key(KEY_1)
	var id: String = game.s.inv.owned().filter(func(i): return i.kind == "water")[0].id
	game.command("bid/"+id)
	game.command("sell/"+id)
	game.command("sell/"+id)
	game.step(0.25)
	_check(not c.item.visible and c.between_guests() and game.s.day.cash==68 and not game.hud.interact.visible, "sale clears preview")
	for i in 84: game.step(DT)
	_check(c._person==game.s.trade.current().id and not c.item.visible and not c.between_guests(), "one new arrival")
	if not _travel("shelf","pack"): return false
	_check(game.s.inv.move(id,"shelf",0,0,0)!="", "no restocking a sold item")
	var bottle: String = game.s.inv.owned().filter(func(i): return i.kind=="water")[0].id
	_check(game.s.inv.move(bottle,"shelf",0,0,0)=="","restock remaining water")
	game.command("inventory")
	_key(KEY_B)
	if not _travel("till","dialog"): return false
	_check(c._seals==1 and not c.item.visible, "stock projection after returning to till")
	return true


func _equipment() -> bool:
	var s = game.s
	var w = game.world
	var sites = preload("res://shop/placement.gd")
	if not _travel("build","build"): return false
	game.command("project/waterworks")
	game.panel._choices.back().pressed.emit()
	_check(game.layout.visible and w.machines.site=="pier","project opens a placement preview")
	if not game.layout.visible: return false
	_key(KEY_LEFT)
	_check(w.machines.site=="stairs" and game.layout.confirm.disabled,"approach must clear the stairs")
	_key(KEY_R)
	_check(sites.blocked(s,"waterworks","stairs",w.machines.dir)=="","turning clears the stairs")
	_check(game.layout.confirm.disabled and game.layout.warning.text.begins_with("缺"),"show shortage before commit")
	_key(KEY_ENTER)
	_check(game.layout.visible and s.day.hour==7 and s.installs.is_empty(),"no materials, no change")
	_key(KEY_ESCAPE)
	_check(game.panel.page=="build" and not game.layout.visible and w.machines.picking=="","cancel ghost")
	for kind in ["wood","wood","screw","screw","metal"]:
		_check(s.inv.add(kind,"bag",35,"测试")!="","load materials")
	game.command("place/waterworks")
	_key(KEY_LEFT)
	_key(KEY_R)
	_check(not game.layout.confirm.disabled,"clear approach and sufficient materials")
	_key(KEY_ENTER)
	_check(s.day.waterworks and s.day.hour==8 and s.inv.count_kind("wood")==0 and not game.layout.visible,
		"charge materials and an hour only on confirmation")
	_check(_reload() and sites.site(s,"waterworks")=="stairs" and sites.facing(s,"waterworks")==-1,
		"installed position and facing survive save")
	_check(w.places.waterworks[0]==820,"dynamic working side")
	_check(sites.blocked(s,"store","stairs",-1)!="" and sites.blocked(s,"store","east",1)!=""
		and sites.blocked(s,"store","east",-1)=="","protect footprint and approaches")
	if not _travel("waterworks","industry"): return false
	_check(game.panel.arg=="item:water","waterworks opens its batch plan")
	_key(KEY_ESCAPE)
	game.command("place/waterworks")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_check(s.day.hour==8 and sites.site(s,"waterworks")=="pier" and w.places.yard[0]==1343
		and not w.places.has("waterworks"),"relocation updates use point without billing twice")
	var placed:Dictionary=s.installs.duplicate(true)
	var old: Dictionary = s.dump()
	old.world.erase("installs")
	_check(not s.restore(old) and s.installs==placed,"reject missing placements without moving equipment")
	s.day.shop="open"
	_check(sites.apply(s,"waterworks","middle",1)!="" and s.installs==placed,"no moving machinery mid-service")
	return true


func _last_water() -> bool:
	# A zero-day reserve can hide the loss of the final bottle.
	var s = game.s
	for item in s.inv.owned():
		if item.kind == "meal" or s.inv.count_kind("water") > 1:
			s.inv.remove(item.id)
	if not _travel("till", "open"): return false
	game.command("open")
	_key(KEY_E)
	_key(KEY_1)
	for button in game.panel.find_children("*", "Button", true, false):
		if s.inv.info("water").name in button.accessibility_name:
			button.pressed.emit()
			break
	_check(game.panel.page == "bid" and s.day.days_left(s.inv) == 0, "click water row")
	var lines := []
	for label in game.panel.find_children("*", "Label", true, false):
		lines.append(label.text.replace(" ", ""))
	_check("卖掉这瓶，今晚就没水喝了。" in lines and game.panel._choices.front().has_focus(), "last usable water, safe focus")
	game.command("breakdown")
	lines.clear()
	var receipt_rows:={}
	for label in game.panel.find_children("*", "Label", true, false):
		var text:String=label.text.replace(" ", "").replace("　","")
		lines.append(text)
		var row:=[label.get_parent(),label.position.y]
		receipt_rows[row]=receipt_rows.get(row,"")+text
	_check("瓶装水1→0" in receipt_rows.values() and "余额60→68G" in receipt_rows.values(), "actual water and balance change")
	_check("未检测" in lines and not lines.any(func(t):return t.ends_with("分") or t.begins_with("参考价")), "no quality or estimated value for untested water")
	game.command("breakdown")
	_check(not game.panel.expanded and s.inv.count_kind("water")==1, "review is read only")
	_key(KEY_ESCAPE)
	_check(game.panel.page=="dialog" and game.panel._responses and s.inv.count_kind("water")==1,"keep last bottle and continue speaking")
	return true


func _journal(kept: bool) -> bool:
	game.command("pause")
	game.command("journal")
	var view = game.panel.find_children("*", "RichTextLabel", true, false)[0]
	var body: String = view.get_parsed_text()
	var copy: Dictionary = game.s.copy
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	return (body.count(copy["story.seen"]) == 1 and copy["story.tao"] not in body
		and (copy["story.kept"] in body) == kept and (copy["story.gone"] in body) != kept)


func _depart(hour := 7) -> bool:
	_key(KEY_T)
	game.command("wait/18")
	_check(game.panel.page == "skip" and game.s.day.hour == hour, "confirm skipped shop")
	_key(KEY_ESCAPE)
	_check(game.panel.page == "time" and game.s.day.shop == "fresh", "cancel skipped shop")
	game.command("wait/18")
	game.command("confirm/18")
	if not _travel("door", "night"): return false
	game.panel.command.emit("depart/street")
	_key(KEY_CTRL)
	_check(game.s.away() and game.world.quiet and game.s.level == 1 and game.s.harbor.area=="street", "walk onto the street in stealth")
	_key(KEY_B)
	var time: float = game.s.run.remaining
	game.step(2)
	_check(game.panel.page == "pack" and game.s.run.remaining == time, "bag freezes exploration")
	_key(KEY_B)
	game.focus_lost = true
	game.step(4)
	game.focus_lost = false
	_check(game.s.run.remaining == time, "focus loss freezes raid")
	game.step(2)
	_check(game.s.run.remaining==time-2,"resume without catch-up")
	if not _travel("to_apartment","",false,"apartment"): return false
	_check(game.s.run.remaining < time-2 and game.s.day.raid=="away","one clock across thresholds")
	return true


func _press_detail(control, code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	control.get_viewport().push_input(event,true)

func _operate(duration: float) -> void:
	var detail = game.panel.get_child(0)
	var forward := KEY_DOWN if detail.kind=="trunk" else KEY_RIGHT
	var second := KEY_UP if detail.kind=="trunk" else KEY_DOWN
	_press_detail(detail,KEY_E)
	detail._process(duration*2)
	_check(detail.stage==0 and detail.phase==0,"grip alone does nothing")
	_press_detail(detail,KEY_LEFT)
	detail._process(duration)
	_check(detail.phase==0,"resists incorrect direction")
	_press_detail(detail,KEY_LEFT,false)
	if detail._picking():
		_check(not detail.held and not game.s.unlocked,"a missed seal releases the grip")
		_press_detail(detail,KEY_E)
	_press_detail(detail,forward)
	detail._process(duration*0.42)
	_check(detail.held and detail.phase>0 and detail.phase<1,"turn in progress")
	_press_detail(detail,KEY_E,false)
	detail._process(0.5)
	_check(not detail.held and detail.phase==0,"returns on incomplete release")
	_press_detail(detail,KEY_E)
	_press_detail(detail,forward)
	detail._process(duration*0.31)
	detail.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	detail._process(duration*2.0)
	_check(not detail.held and detail.phase==0 and detail.stage==0,"focus loss cancels grip")
	_press_detail(detail,KEY_E)
	_press_detail(detail,forward)
	game.step(duration)
	detail._process(duration+0.04)
	if detail._picking():
		detail._process(duration)
		_check(detail.phase==detail.FOLD and detail.stage==0 and not game.s.unlocked,"holding one direction cannot pass the fold")
		_press_detail(detail,forward,false)
		_press_detail(detail,KEY_LEFT)
		detail._process(duration*0.55)
		_press_detail(detail,KEY_LEFT,false)
		_check(game.s.skills.progress.pick==0,"no practice before the handle moves")
	_check(detail.stage==1 and game.panel.page!="pack","one latch does not open the container")
	_press_detail(detail,forward,false)
	_press_detail(detail,second)
	game.step(0.54)
	detail._process(0.54)

func _tune(control) -> void:
	var start: int = game.s.tuning
	_press_detail(control,KEY_RIGHT)
	control._process(1.0)
	_press_detail(control,KEY_RIGHT,false)
	_check(game.s.tuning==start,"dial requires grip")
	_press_detail(control,KEY_E)
	for n in range(936-start):
		_press_detail(control,KEY_RIGHT)
		if game.s.tuning==936: control._process(0.45)
		_press_detail(control,KEY_RIGHT,false)
	_press_detail(control,KEY_E,false)
	_check(game.s.tuning==936,"keyboard dial")


func _take(place: String) -> bool:
	if place=="locker" and not game.s.unlocked:
		if not _travel(place,"lock"): return false
		game.command("unbolt/pick")
		_check(not game.s.unlocked and game.panel.page=="lock","unfinished gesture cannot dispatch success")
		_operate(0.53 if game.s.key_in_bag() else game.s.skills.pick_time())
		_check(game.panel.page=="pack" and game.s.unlocked,"locker is open")
	elif not _travel(place, "pack"): return false
	_check(game.panel.arg == place, "correct container " + place)
	_key(KEY_F)
	_check(game.s.inv.list_at(place).is_empty(), "take all from " + place)
	_key(KEY_B)
	return true


func _settle() -> void:
	_key(KEY_T)
	_check(game.panel.page == "settle", "night review")
	game.panel.command.emit("settle")


func _inner_cases() -> bool:
	var s=game.s
	if not _depart(): return false
	# Each test session uses the real door location and inventory, with a fixture
	# for the night and learned rank. No extra turn is spent moving between tests.
	for loc in ["shore","office","sealed"]:
		s.harbor._arrive(s,s.CASES[loc][0])
		game._sync(true)
		var spot: Array=game.world.places[loc]
		s.level=spot[1]
		s.feet=Vector2(spot[0],765-s.level*150)
		game._sync(true)
		game.interact(loc)
		if not _check_case(game.panel.page=="pack",loc+" ordinary access"): return false
		if loc=="shore":
			game.command("case/"+loc)
			var locked=game.panel.get_child(0)
			_check(game.panel.page=="lock" and not locked._allowed(),"no skill, ordinary contents still accessible")
			_key(KEY_ESCAPE)
			s.skills.progress.pick=0
		var before:int=s.inv.list_at(loc).size()
		var xp:int=s.skills.progress.pick
		_press_detail(game.panel.pack,KEY_C)
		if not _check_case(game.panel.page=="lock",loc+" keyboard inset"):return false
		var detail=game.panel.get_child(0)
		_press_detail(detail,KEY_E)
		_press_detail(detail,KEY_RIGHT)
		detail._process(6)
		_check(detail.phase==detail.FOLD and s.inv.list_at(loc).size()==before,"no part granted at the fold")
		_press_detail(detail,KEY_RIGHT,false)
		_press_detail(detail,KEY_LEFT)
		detail._process(6)
		_press_detail(detail,KEY_LEFT,false)
		_press_detail(detail,KEY_DOWN)
		detail._process(.5)
		if not _check_case(game.panel.page=="pack",loc+" open"): return false
		_check(s.skills.progress.pick==xp+1 and not s.unlocked,"one practical credit and independent door")
		var item=s.inv.items[game.panel.pack._selected]
		_check(item.origin==s.CASES[loc][1] and item.loc==loc and not s.case_available(loc),"new part remains in the container")
		_check(s.open_case(loc)!="" and s.inv.list_at(loc).size()==before+1,"no repeated award")
		_check(s.inv.move(item.id,"bag")=="" and item.home==loc,"uses real backpack space")
		_key(KEY_B)
	_check(_reload(),"case state survives reload")
	s.finish(false)
	for loc in s.CASES:
		_check(s.inv.list_at(loc).any(func(it):return it.origin==s.CASES[loc][1]),"failed return to "+loc)
	return true

func _check_case(ok: bool, context: String) -> bool:
	_check(ok,context)
	return ok

func _expedition() -> bool:
	var s = game.s
	if not _travel("build","build"): return false
	game.command("skills/pick")
	game.command("skill/learn:pick")
	_check(s.skills.knows("pick") and s.day.hour==8,"study before departing")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	if not _depart(8): return false
	for place in ["tools", "tank", "fridge", "locker"]:
		if not _take(place): return false
	_check(s.skills.progress.pick==1 and not s.key_in_bag(),"skill opens locker without key")
	_check(s.note and not s.tao and s.inv.count_kind("clue") == 1, "note before meeting Tao")
	if not _travel("exit", ""): return false
	game.step(1.5-s.run.exit_time)
	_check(s.away() and is_equal_approx(s.run.exit_time,1.5), "exit hold required")
	_key(KEY_B)
	var seconds: float = s.run.remaining
	var origin=game.panel.pack
	game._background(true)
	game.step(3)
	game._background(false)
	game.step(10)
	_check(game.panel.pack==origin and not game.paused and s.run.remaining==seconds,"focus returns to the same bag without unpausing the raid")
	_check(s.away() and s.run.remaining==seconds and is_equal_approx(s.run.exit_time,1.5),"packing freezes extraction")
	_key(KEY_B)
	game.step(0.5)
	_check(not s.away() and s.day.hour == 22 and s.inv.count_kind("metal") == 1, "retained haul")
	_check(not s.lid_read() and not _journal(true), "a closed lunchbox has no visible dates")
	_key(KEY_B)
	var found: String = s.inv.owned().filter(func(i): return i.kind=="clue")[0].id
	game.command("inspect/"+found)
	var detail = game.panel.get_child(0)
	_press_detail(detail,KEY_E)
	_press_detail(detail,KEY_UP)
	detail._process(0.5)
	_key(KEY_ESCAPE)
	_key(KEY_B)
	_check(s.lid_read() and _journal(true), "journal records only the turned over note without prior testimony")
	if not _travel("kitchen", "pack"): return false
	_check(game.panel.arg == "kitchen", "unload at 22")
	_key(KEY_B)
	_settle()
	_check(s.day.day == 2 and s.level == 3 and s.day.hour == 7, "next morning upstairs")
	if not _travel("build", "build"): return false
	game.command("project/waterworks")
	game.command("execute/waterworks")
	_check(s.day.waterworks and s.day.hour == 8 and s.inv.count_kind("metal") == 0, "build once")
	_key(KEY_E)
	game.command("industry/item:water")
	var raw: String = s.inv.owned().filter(func(i): return i.kind == "raw")[0].id
	game.command("work/pick:water:" + raw)
	game.command("industry/review")
	_check(s.day.hour==8 and s.inv.items.has(raw),"review does not spend")
	game.command("work/submit")
	_check(_reload() and s.day.hour == 9 and s.day.made and not s.inv.items.has(raw)
		and s.inv.count_kind("water") == 2, "production persisted")
	if not _travel("till", "open"): return false
	game.command("open")
	_key(KEY_E)
	_key(KEY_1)
	game.command("goods")
	var clue: String = s.inv.owned().filter(func(i): return i.kind == "clue")[0].id
	game.command("bid/" + clue)
	game.command("sell/" + clue)
	_check(_reload() and s.note and not s.inv.items.has(clue), "sold clue leaves note only")
	_check(_journal(false), "journal after selling the lunchbox")
	return true


func _failure() -> bool:
	var s = game.s
	if not _depart(): return false
	if not _travel("locker","lock"): return false
	_press_detail(game.panel.get_child(0),KEY_E)
	_press_detail(game.panel.get_child(0),KEY_RIGHT)
	game.panel.get_child(0)._process(6.0)
	_check(not s.unlocked and not game.panel.get_child(0).held,"locked without a key or skill")
	_key(KEY_ESCAPE)
	if not _travel("radio","radio"): return false
	_tune(game.panel.get_child(0))
	_check(s.broadcast,"radio points to the car")
	_key(KEY_ESCAPE)
	if not _travel("trunk","trunk"): return false
	_operate(0.34)
	_check(game.panel.arg=="trunk" and game.panel.page=="pack","lift trunk lid")
	var before: Dictionary = s.inv.dump()
	_key(KEY_F)
	_key(KEY_B)
	_check(s.key_in_bag(),"car key in the pack")
	if not _take("locker") or not _take("relief"): return false
	_check(_reload() and s.note and s.relief and s.away(), "save in progress")
	_key(KEY_B)
	game.step(s.run.remaining + 1)
	_check(s.away() and game.panel.page=="pack","no deadline in pack")
	_key(KEY_B)
	game.step(s.run.remaining + 1)
	_check(not game.panel.visible and s.day.hour == 22 and not s.away(), "deadline after unpacking")
	_check(_reload() and s.note and not s.tao and s.relief and s.inv.dump() == before,
		"return original items and preserve note and relief record")
	_check(not s.lid_read() and not _journal(false), "unexamined paper is not disclosed after failed extraction")
	_settle()
	_check(s.day.day == 2 and s.day.raid == "fresh" and s.day.pressure == 0, "can continue")
	return true


func _manual() -> bool:
	var s = game.s
	if not _travel("build","build"): return false
	game.command("skills/assembly")
	game.command("skill/learn:assembly")
	game.command("skill/make:assembly")
	_check(s.day.hour==8 and s.inv.count_kind("receiver")==0,"missing materials preserve hour")
	for kind in ["screw","screw","metal","cloth"]: s.inv.add(kind,"bag",77,"测试")
	game.command("skill/make:assembly")
	_check(s.day.hour==9 and s.inv.count_kind("receiver")==1,"hand radio made")
	_check(_reload() and s.skills.knows("assembly") and s.skills.progress.assembly==1,"persist skills")
	if not _travel("shelf","pack"): return false
	var id: String = s.inv.list_at("shelf")[0].id
	game.panel.pack._selected = id
	game.panel.pack._inspect_item()
	_check(game.panel.page=="inspect" and game.panel.arg==id,"physical radio selected")
	game.panel.get_child(0)._use()
	_check(game.panel.page=="radio","inspect to tune")
	_tune(game.panel.get_child(0))
	game.command("tune/936")
	_check(s.broadcast and s.skills.progress.assembly==2 and s.inv.count_kind("receiver")==1,"tuning experience once")
	_key(KEY_ESCAPE)
	_check(game.panel.page=="pack" and game.panel.pack._selected==id,"return to selected radio")
	return true


func _carry() -> bool:
	var s = game.s
	var lamp: Dictionary = s.carried("flashlight")
	if lamp.is_empty(): return false
	_key(KEY_B)
	var pack = game.panel.pack
	pack._selected = lamp.id
	pack._position_inspect(lamp.id)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = pack._use.get_center()
	pack._gui_input(click)
	_check(s.lit() and not game.panel.visible,"turn on from bag")
	_check(_reload() and s.lit(),"lit equipment restored")
	_key(KEY_B)
	var cmd := InputEventKey.new()
	cmd.keycode = KEY_L
	cmd.pressed = true
	game.panel.pack._input(cmd)
	_check(not s.lit() and not game.panel.visible,"keyboard light off")
	if not _travel("build","build"): return false
	game.command("skills/assembly")
	game.command("skill/learn:assembly")
	for kind in ["tin","spring","wire","wire"]:
		s.inv.add(kind,"bag",80,"测试")
	game.command("skills/bench:parts:coil")
	game.command("skill/join:coil")
	game.command("skills/bench:shop:echo")
	game.command("skill/join:echo")
	_check(s.day.hour==10 and s.inv.count_kind("echo")==1,"intermediate component consumed")
	if not _reload(): return false
	var unit: String = s.skills.available(s,["echo"])[0].id
	_check(s.inv.move(unit,"bag")=="","carry assembled unit")
	_key(KEY_B)
	game.panel.pack._selected = unit
	cmd.keycode = KEY_E
	game.panel.pack._input(cmd)
	_check(game.panel.page=="echo" and s.echo_left()==5,"check remaining use from pack")
	return true
