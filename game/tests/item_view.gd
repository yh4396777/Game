extends "res://tests/field_ui.gd"
## Inspect the same inventory ID through the real pack and return path.
const Device=preload("res://shop/device.gd")
const View=preload("res://ui/item_view.gd")

func mouse(at:Vector2,button:int,down:=true) -> void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)

func move(at:Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func pad(button:JoyButton) -> void:
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.button_index=button
		e.pressed=down
		root.push_input(e,true)

func snap(label:String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if not shots: return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if not folder: folder="user://"
	check(root.get_texture().get_image().save_png(folder.path_join("inspect-"+label+".png"))==OK,label)

func _open_cabinet()->void:
	# 单独造打开背盖的画面，验证检视层只读眼前铭牌和试过的触点。
	# 正常背包里合着盖，下面的实物输入还会验证不能穿透外壳。
	for kind in ["scrap_radio","turntable","desk_fan"]:
		var item:={"id":"bench","kind":kind,"q":65,"origin":"工位"}
		var d:=Device.make(item)
		d.parts.erase("cover")
		d.parts.erase("screw")
		item.device=d
		for tested in [false,true]:
			if tested: Device.check_part(d,"plug")
			var before:=d.duplicate(true)
			var view:=View.new()
			root.add_child(view)
			view.setup(item,Rect2(250,140,500,380),913)
			check(view.parts.has("插头") and "四根铜针" in view.notes["插头"],"打开后认实物 "+kind)
			check(("上次读数" in view.notes["插头"])==tested,"碰过探笔才给读数 "+kind)
			check(not view.notes.values().any(func(line):return "指示灯就不亮" in line or "才能听见合唱" in line or "得查查" in line),"不代判症状 "+kind)
			if kind=="turntable": check("回潮" in view.notes["音色板"],"音色板读原件铭牌")
			if kind=="desk_fan": check("黄铜" in view.notes["摆头轮"],"摆头轮读外观")
			if kind=="scrap_radio": check("春城电声" in view.notes["扬声器"],"扬声器读铭牌")
			check(before==d,"查看不会执行新一轮测试")
			view.free()

func run() -> void:
	shots=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	var s=game.Session.new()
	s.start(2)
	game.s=s
	game.panel.s=s
	game.world.s=s
	game.hud.s=s
	game._sync(true)
	game.step(.2)
	var inventory=s.inv
	var p=game.panel
	_open_cabinet()
	for kind in ["receiver","turntable","port_box","desk_fan","scrap_radio","water","beef","wire","ledger","lockpick"]:
		var large:bool=kind in ["turntable","desk_fan","water","lockpick"]
		game._apply_access({"large":large,"ink":large,"quiet_motion":true,"show_keys":false})
		var id:String=inventory.add(kind,"bag",47,"码头")
		check(id!="","add "+kind)
		if not id: continue
		if kind in ["receiver","desk_fan"]:
			inventory.items[id].device=Device.make(inventory.items[id])
		var before:Dictionary=inventory.items[id].duplicate(true)
		game.show_page("pack","bag")
		p.pack._selected=id
		key(KEY_V)
		check(p.page=="inspect","inspect "+kind)
		var detail=p.get_child(0)
		var view:View=detail._model_view
		await process_frame
		if kind in ["wire","ledger"]:
			check(view==null,"art or paper retained")
			if kind=="wire": await snap("wire")
			var center:Vector2=detail._sheet().get_center()
			click(center)
			check(p.page=="inspect" and not detail._zoom,"轻触不收起 "+kind)
			mouse(center,MOUSE_BUTTON_WHEEL_UP)
			check(detail._zoom,"滚轮看近处 "+kind)
			center=detail._pose2d()*(detail._sheet().size*.5)
			mouse(center,MOUSE_BUTTON_LEFT)
			move(center+Vector2(77,11))
			check(detail._turning and absf(detail._roll)>.01,"按住转动 "+kind)
			if kind=="wire":
				await snap("wire-turned")
				if shots: check(detail._figure.transform.is_equal_approx(detail._pose2d()),"图标落笔随手转动")
			root.focus_exited.emit()
			mouse(center+Vector2(77,11),MOUSE_BUTTON_LEFT,false)
			root.focus_entered.emit()
			check(not detail._turning and detail._roll==0.,"失焦撤回 "+kind)
			if kind=="ledger":
				check(not detail._gloss.visible and detail._options.is_empty(),"值班簿只留原文")
				pad(JOY_BUTTON_Y)
				check(detail._gloss.line=="轮渡食堂　值班簿","手柄看一行")
				key(KEY_D)
				check(not detail._gloss.visible,"转动收起释读")
				move(detail._pose2d()*detail._ink.center(2))
				check("代班" in detail._gloss.line,"转动后的原文逐行读")
				await snap("ledger")
				move(Vector2(129,119))
				check(not detail._gloss.visible,"离开原文")
			click(Vector2(18,438))
		elif not view:
			check(false,"missing model "+kind)
			key(KEY_ESCAPE)
		else:
			check(view.scene.own_world_3d and view.scene.transparent_bg,"isolated viewport")
			check(view.parts.size()>1 and view.notes.size()>=view.parts.size(),"parts "+kind)
			if kind=="lockpick": check(view.parts.has_all(["布卷","探针","扭杆"]) and not s.skills.knows("pick"),"检视不替代学锁")
			var start:=view.angle
			var at:=view.get_rect().get_center()
			await snap(kind)
			for action in ["next","reset","back"]:
				check(not detail._options.has(action),"检视不保留按钮 "+action)
			if shots and kind in ["receiver","water","turntable"]:
				check(detail._detail_limit==0,"short description fits "+kind)
			if Device.MODELS.has(kind):
				check(not view.parts.has("插头"),"no shortcut through the cover")
				var knob:Vector2=view.camera.unproject_position(view.parts["旋钮"].global_position)
				check(view.pick(knob)=="旋钮","visible knob is picked on "+kind)
				click(knob+view.position)
				check(view.selected=="旋钮" and p.page=="inspect","ray click "+kind)
				if kind=="receiver": await snap("knob")
			else:
				click(at)
				check(view.selected!="" and view.notes.has(view.selected),"physical body "+kind)
				if kind=="water":
					check("基价" not in detail.accessibility_description,"unknown water value")
					check("水质以检测结果为准" not in detail.accessibility_description,"one water quality status")
					await snap("water-part")
			var selected:=view.selected
			mouse(at,MOUSE_BUTTON_LEFT)
			move(at+Vector2(242,43))
			mouse(at+Vector2(242,43),MOUSE_BUTTON_LEFT,false)
			check(view.angle!=start and not view.dragging and view.selected==selected,"drag rotates without picking")
			mouse(at,MOUSE_BUTTON_WHEEL_UP)
			check(view.zoom>1.,"wheel zoom")
			key(KEY_MINUS)
			check(is_equal_approx(view.zoom,1.),"keyboard zoom")
			key(KEY_HOME)
			check(view.angle==start and view.selected=="","reset")
			key(KEY_A)
			check(view.angle.x!=start.x,"key rotation")
			key(KEY_TAB)
			check(view.selected!="","keyboard part")
			if Device.MODELS.has(kind):
				for i in view.parts.size():
					if view.selected=="背盖": break
					key(KEY_TAB)
				check(view.selected=="背盖" and is_equal_approx(view.angle.x,PI),"reverse view")
				var rear:Vector2=view.camera.unproject_position(view.parts["背盖"].global_position)
				check(view.pick(rear)=="背盖","backmost part selected from rear")
				if kind=="receiver": await snap("rear")
			var original_angle:=view.angle
			mouse(at,MOUSE_BUTTON_LEFT)
			move(at+Vector2(108,-32))
			mouse(at,MOUSE_BUTTON_LEFT)
			detail._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			check(not view.dragging and view.angle==original_angle,"focus interruption")
			mouse(at,MOUSE_BUTTON_LEFT,false)
			if kind=="receiver":
				pad(JOY_BUTTON_RIGHT_SHOULDER)
				check(view.zoom>1.,"肩键拉近")
				pad(JOY_BUTTON_B)
			elif large: mouse(at,MOUSE_BUTTON_RIGHT)
			else: key(KEY_ESCAPE)
		check(p.page=="pack" and p.pack._selected==id,"restore "+kind)
		check(inventory.items[id]==before,"read-only unit "+kind)
		inventory.remove(id)
		await process_frame
	game.queue_free()
	await process_frame
	print("Item view · %d checks · %d failures"%[count,failed])
	quit(1 if failed else 0)
