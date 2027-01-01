extends "res://tests/handcraft.gd"
## --path game --script res://tests/wrist_oiler.gd -- --shots
## 固定机位独立量过铜扣、油孔、壶身和压把，不用绘制函数倒推命中点。
const LATCH:=Vector2(1140,400)
const ABOVE:=Vector2(1140,96)
const POT:=Vector2(211,592)
const HOLE:=Vector2(1225,530)
const PUMP:=Vector2(984,331)
var _room

func _picture(tag:String)->void:
	if not capture: return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var dir:=OS.get_environment("FOG_TRAIL_SHOTS")
	if dir=="": dir=OS.get_environment("APPDATA").path_join("wrist_oiler")
	DirAccess.make_dir_recursive_absolute(dir)
	check(root.get_texture().get_image().save_png(dir.path_join(tag+".png"))==OK,"截屏 "+tag)

func _press(code:int,down:bool,repeat:=false)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=down
	e.echo=repeat
	root.push_input(e,true)

func _hold(code:int,time:=.66)->void:
	_press(code,true)
	_press(code,true,true)
	await create_timer(time).timeout
	_press(code,false)

func _right(at:Vector2)->void:
	var ev:=InputEventMouseButton.new()
	ev.position=at
	ev.button_index=MOUSE_BUTTON_RIGHT
	for flag in [true,false]:
		ev.pressed=flag
		root.push_input(ev,true)

func _drag(from:Vector2,to:Vector2)->void:
	mouse(from,"down")
	for i in range(1,10): mouse(from.lerp(to,i*.1))
	mouse(to,"up")

func _look()->bool:
	_room=game.panel.get_node_or_null("WristOil")
	if not check(_room!=null,"灯下有那只红油壶"): return false
	check(root.gui_get_focus_owner()!=_room.trigger,"进工位保留原来焦点")
	for b in game.panel._choices:
		if b!=_room.trigger and b.is_visible_in_tree():
			check(not b.get_global_rect().intersects(_room.trigger.get_global_rect()),"油壶没有盖住 "+b.text)
	return true

func _mouse_pass()->void:
	var p=game.panel
	var paper:String=p.arg
	var jar:=Vector2(414,75)
	_drag(jar,Vector2(600,325))
	check(not _room.visible,"划出壶身松开不拿壶")
	click(jar)
	if not check(_room.visible,"从实物进右腕近景"): return
	await _picture("02-closed")
	key(KEY_TAB)
	click(POT)
	check(_room.visible and not _room._open and not _room._wet,"背包键不穿透，未开板不能注油")
	mouse(LATCH,"down")
	mouse(Vector2(1140,270))
	check(_room._slide>.28 and _room._slide<.65,"半拉时护板跟手")
	await _picture("03-half")
	mouse(Vector2(1140,270),"up")
	check(_room._slide==0. and not _room._open,"不到头退回")
	mouse(LATCH,"down")
	mouse(ABOVE)
	_room.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	mouse(ABOVE,"up")
	check(not _room._open and _room._slide==0.,"失焦不拆板")
	_drag(LATCH,ABOVE)
	check(_room._open and not _room._docked,"拉出护板露出铜孔")
	await _picture("04-bare")
	_drag(POT,Vector2(699,358))
	check(not _room._docked and not _room._wet,"壶嘴偏了就搁回桌上")
	_drag(POT,Vector2(967,446))
	check(_room._docked,"抓着壶身，壶嘴落到油孔")
	_right(Vector2(967,446))
	check(not _room._docked and _room._open,"放下壶没合板")
	mouse(POT,"down")
	mouse(HOLE)
	_right(HOLE)
	mouse(HOLE,"up")
	check(_room.visible and not _room._docked,"油壶拿到半路可撤回")
	_drag(POT,HOLE)
	check(_room._docked and not _room._wet,"壶嘴对上还没有放油")
	await _picture("05-spout")
	mouse(PUMP,"down")
	mouse(PUMP+Vector2(0,13))
	mouse(PUMP+Vector2(0,13),"up")
	check(_room._docked and _room._drip==0.,"没有压到底不滴油")
	mouse(PUMP,"down")
	mouse(PUMP+Vector2(0,63))
	check(_room._pressure>.9,"压把受力")
	_room.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	mouse(PUMP+Vector2(0,63),"up")
	check(_room._drip==0. and not _room._wet,"失焦松手不放油")
	_drag(PUMP,PUMP+Vector2(0,60))
	check(_room._drip>0. and not _room._wet,"亲手压油后有一滴落下")
	click(PUMP)
	check(_room._drip>0. and not _room._wet,"连按不再滴第二次")
	await create_timer(.57).timeout
	check(_room._wet and not _room._complete,"有油膜，仍须合板")
	await _picture("06-film")
	_drag(ABOVE,LATCH)
	await create_timer(.72).timeout
	check(_room._complete and not _room._open,"板合入槽，试腕收住")
	await _picture("07-seated")
	key(KEY_ESCAPE)
	check(not _room.visible and p.page=="desk" and p.arg==paper,"退出回同一工位")
	click(jar)
	_drag(LATCH,ABOVE)
	check(_room._wet and not _room._docked,"同次复看还带油，不能重复压")
	click(Vector2(1480,83))
	check(not _room.visible and p.arg==paper,"收起近景，不关闭制作品")

func _key_pass()->void:
	var old:String=game.panel.arg
	for i in game.panel._choices.size()+1:
		if root.gui_get_focus_owner()==_room.trigger: break
		key(KEY_RIGHT)
	if not check(root.gui_get_focus_owner()==_room.trigger,"从原焦点用方向键找到油壶"): return
	key(KEY_ENTER)
	if not check(_room.visible,"键盘拿起油壶"): return
	_press(KEY_ENTER,true)
	_room.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_press(KEY_ENTER,false)
	check(not _room._open,"失焦取消按住")
	key(KEY_E)
	check(not _room._open,"轻触不会跳过拆板")
	await _hold(KEY_E)
	check(_room._open,"按住提板")
	await _hold(KEY_SPACE)
	check(_room._docked,"按住移动到油孔")
	key(KEY_ESCAPE)
	check(_room.visible and not _room._docked,"停在开板，壶嘴可以退回")
	await _hold(KEY_ENTER)
	await _picture("09-keyboard")
	await _hold(KEY_E)
	await create_timer(.56).timeout
	await _hold(KEY_SPACE)
	check(_room._complete,"键盘压油、合板")
	key(KEY_ESCAPE)
	check(not _room.visible and root.gui_get_focus_owner()==_room.trigger and game.panel.arg==old,"回到原物原配方")

func _run()->void:
	capture="--shots" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	game.panel.clear()
	game.panel.quiet_motion=false
	game.world.markers=false
	game.panel.show_keys=false
	await process_frame
	var s=game.s
	_workshop(s)
	var cloth:String=s.inv.add("cloth","bag",64,"公寓衣柜")
	s.inv.add("cord","shelf",72,"配餐台")
	game._sync(true)
	game.step(.3)
	check(preload("res://tests/shop_gesture.gd").walk(game,"handbench"),"从一楼上楼，走到手作灯边")
	for i in 64: game.step(1./60.)
	key(KEY_E)
	await process_frame
	if _look():
		await _picture("01-rack")
		var before:Dictionary=s.inv.dump().duplicate(true)
		var cash:int=s.day.cash
		await _mouse_pass()
		check(s.inv.dump()==before and s.day.cash==cash,"工位不凭空领货、扣款或耗油")
		game.panel.large_type=true
		game.panel.deep_ink=true
		game.panel.show_keys=true
		_press_desk("desk/make:0:patch",true)
		await process_frame
		if _look():
			var ticket:=_action("desk_do/make:patch:")
			await _picture("08-large")
			await _key_pass()
			check(ticket!="" and ticket==_action("desk_do/make:patch:") and s.inv.dump()==before,"仍是原制作单，原件没动")
			_press_desk(ticket)
			check(not s.inv.items.has(cloth) and s.inv.count_kind("patch")==1,"回工位按原单做一块布贴")
			await _picture("10-product")
	game.queue_free()
	await process_frame
	print("Wrist oiler ",passed+failed," checks, ",failed," failed")
	quit(int(failed>0 or passed<30))
