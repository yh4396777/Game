extends SceneTree
## Use -- --shots with the graphics driver for the four floors and counter.
const Session = preload("res://core/session.gd")
const Items = preload("res://shop/decor.gd")
const Sites = preload("res://shop/placement.gd")
const OUT := "res://../build/decor/"
var game
var errors := 0

func _check(ok: bool, title: String) -> void:
	if not ok:
		errors+=1
		push_error(title)

func _initialize() -> void:
	_run.call_deferred()

func _shot(id: String) -> void:
	preload("res://tests/visible_copy.gd").review(root,id,_check)
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(OUT).simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	_check(root.get_texture().get_image().save_png(path.path_join(id+".png"))==OK,"capture "+id)

func _scene(id: String,x: int,level: int,follow:=true) -> void:
	game.s.feet=Vector2(x,765-150*level)
	game.s.level=level
	game.world.follow=follow
	game._sync(true)
	for i in 28: game.step(1./30)
	await _shot(id)

func _key(code: int) -> void:
	var ev:=InputEventKey.new()
	ev.pressed=true
	ev.keycode=code
	game._input(ev)

func _edge(at:Vector2,down:bool,button:=MOUSE_BUTTON_LEFT) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=button
	ev.pressed=down
	ev.position=at
	ev.global_position=at
	root.push_input(ev,true)

func _click(at:Vector2,button:=MOUSE_BUTTON_LEFT)->void:
	_edge(at,true,button)
	_edge(at,false,button)

func _move(at:Vector2)->void:
	var ev:=InputEventMouseMotion.new()
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	ev.position=at
	ev.global_position=at
	root.push_input(ev,true)

func _pad(button:int)->void:
	var ev:=InputEventJoypadButton.new()
	ev.button_index=button
	for on in [true,false]:
		ev.pressed=on
		root.push_input(ev,true)

func _checks() -> void:
	var s:=Session.new()
	s.start(41)
	_check(Items.place(s,"arcade",371,1,1)=="" and s.day.cash==51,"first charge")
	var old:=s.dump()
	_check(Items.place(s,"arcade",372,1,-1)=="" and s.day.cash==51 and s.day.receipts.size()==1,"free move")
	_check(Items.place(s,"vinyl",390,1,-1)!="" and s.day.cash==51,"overlap")
	_check(Items.place(s,"poster",971,1,-1)!="" and s.day.cash==51,"stairs")
	_check(Items.stow(s,"arcade")=="" and Items.stow(s,"arcade")!="","stow once")
	var copy:=Session.new()
	_check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and copy.installs.decor.arcade.level==-1,"stored save")
	_check(Items.place(copy,"arcade",281,2,1)=="" and copy.day.cash==51,"reuse collection")
	_check(s.restore(old) and s.installs.decor.arcade.level==1,"display save")
	s.day.shop="open"
	_check(Items.stow(s,"arcade")!="" and Items.place(s,"arcade",281,2,-1)!="","service hold")
	s.day.shop="closed"
	s.day.cash=2
	_check(Items.place(s,"neon",390,1,1)!="" and s.installs.decor.size()==1,"affordability")
	_check(Items.place(s,"arcade",704,0,1)=="" and Sites.blocked(s,"store","east",1)!="","block machine")
	s.inv.built=true
	s.installs.store={"site":"stairs","facing":-1}
	_check(Items.place(s,"arcade",891,0,1)!="","block decor")
	_check(Items.ITEMS.size()==11,"catalog size")

func _run() -> void:
	_checks()
	game=preload("res://main.gd").new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.world.markers=false
	await _scene("workshop",655,2)
	game.command("build")
	await _shot("entry")
	game.command("place/decor")
	for i in 22: game.step(1./30)
	await _shot("catalog")
	var s=game.s
	var ui=game.layout.decor
	var entry:int=s.day.cash
	_key(KEY_ENTER)
	_key(KEY_D)
	_key(KEY_R)
	ui.ghost.at=Vector2i(1148,0)
	_key(KEY_LEFT)
	_check(ui.ghost.at==Vector2i(910,0),"从右侧空地往左挪，先到中间，不跨过能用的地方")
	_key(KEY_ESCAPE)
	_check(not ui.edit and s.day.cash==entry,"cancel keyboard")
	var layout=game.layout
	var stage=game.world.stage
	var row:=Vector2(1102,205)
	var spot:Vector2=stage.to_global(Vector2(414,580))
	var blocked:Vector2=stage.to_global(Vector2(985,577))
	_edge(row,true)
	_move(spot)
	_check(ui.edit and ui.ghost.at==Vector2i(414,1) and not layout.confirm.visible,"从图册拖到地面，拿着不先买")
	_edge(spot,false)
	_check(layout.confirm.visible and "9 G" in layout.confirm.accessibility_name and s.day.cash==entry,"放下才见价格，确认前不扣钱")
	_key(KEY_ESCAPE)
	_check(not ui.edit and s.day.cash==entry,"核价时可退")
	_click(row)
	var at:Vector2i=ui.ghost.at
	var edge:Vector2=layout._edge().get_center()
	var other:Vector2=layout._foot.position-Vector2(4,0)
	_edge(edge,true)
	_move(other)
	_edge(other,false)
	_check(ui.ghost.at==at and ui.ghost.facing==-1 and not layout.confirm.visible,"抓边转向不移位")
	_edge(layout._foot.get_center(),true)
	_move(blocked)
	_check(layout.confirm.disabled and layout.warning.visible,"挪到楼梯上能看见受阻")
	_edge(blocked,false)
	_check(ui.ghost.at==at and not layout.confirm.visible and s.day.cash==entry,"挡路时放回原处")
	_check(layout._returned!="" and absf(layout._screen(layout._missed).get_center().x-blocked.x)<2. and not layout.warning.visible,"归位后留在楼梯处提示，别让人误以为原位置挡路")
	_click(spot,MOUSE_BUTTON_WHEEL_UP)
	_check(ui.ghost.facing==1,"滚轮只转向")
	_click(spot)
	await _shot("preview")
	var paid:Vector2=layout.confirm.get_global_rect().get_center()
	_click(paid)
	_edge(paid,false)
	_check(s.installs.get("decor",{}).has("arcade") and s.day.cash==entry-9,"click purchase")
	if not s.installs.get("decor",{}).has("arcade"):
		quit(1)
		return
	_check(s.installs.decor.arcade.x==414 and s.day.cash==entry-9,"连放两次只扣一次")
	_key(KEY_E)
	var target:Vector2=stage.to_global(Vector2(1170,580))
	_edge(layout._foot.get_center(),true)
	_move(target)
	_check(s.installs.decor.arcade.x==414 and ui.ghost.at.x==1170,"搬动时账上仍在原位置")
	_edge(target,false)
	_check(s.installs.decor.arcade.x==1170 and not ui.edit and s.day.cash==entry-9,"旧物在新位置松手即落下")
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_Y)
	_check(ui.edit and ui.ghost.facing==-1,"手柄可拿起转向")
	var shelf:Vector2=layout.RETURN.get_center()
	_edge(layout._foot.get_center(),true)
	_move(shelf)
	_edge(shelf,false)
	_check(s.installs.decor.arcade.level==-1 and not ui.edit,"整件拖回收藏柜")
	_click(row)
	_click(spot)
	_check(s.installs.decor.arcade.level==1 and not ui.edit and s.day.cash==entry-9,"已买旧物重新摆放不再收费")
	_key(KEY_E)
	_key(KEY_F)
	_check(s.installs.decor.arcade.level==-1,"keyboard storage")
	_key(KEY_DOWN)
	_key(KEY_E)
	_edge(spot,true)
	_move(target)
	game._background(true)
	_check(game.paused and not game.layout.visible and s.day.cash==entry-9,"interrupt preview")
	game._background(false)
	game.command("back")
	_edge(target,false)
	_check(not layout.visible and not layout._grip and not ui.edit and s.installs.decor.size()==1 and s.day.cash==entry-9,"切出再松手不误购")
	var parts:=[]
	for part in ["wood","wood","screw","screw","metal"]:
		parts.append(s.inv.add(part,"bag",35,"测试"))
	var hour:int=s.day.hour
	game.command("place/waterworks")
	game.step(.6)
	_click(layout._foot.get_center())
	_check(layout.visible and layout.confirm.visible and not s.day.waterworks and s.day.hour==hour and s.inv.items.has(parts[0]),"旧设备松手只选机位，确认前不扣料、不施工")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	for uid in parts: s.inv.remove(uid)
	s.day.cash=100
	s.day.receipts.clear()
	var plans := {"arcade":[275,2],"vinyl":[619,3],"poster":[486,3],"neon":[404,1],"clock":[469,1],"sofa":[404,1],"humidor":[702,0],"crt":[854,2],"monitor":[1199,1],"bike":[860,0],"pet":[1208,1]}
	for id in plans:
		_check(Items.place(s,id,plans[id][0],plans[id][1],1)=="",id+" footprint")
	_check(s.installs.decor.size()==11 and s.day.receipts.size()==10,"full set")
	await _scene("section",394,2,false)
	await _scene("bedroom",492,3)
	game.world.building.keeper.examining=true
	game.world.building.keeper.study_kind="clue"
	for i in 15: game.world.update_view(1./30,false)
	await _shot("inspect")
	game.world.building.keeper.examining=false
	game.world.stairs(-1)
	for i in 83:
		game.step(1./30)
		if i in [7,41,51,60,67,73]: await _shot("stairs"+str(i))
	await _scene("lounge",1132,1)
	game.s.trade.open(game.s.day)
	await _scene("counter",524,1)
	game.s.trade.start_service()
	await _scene("deal",524,1)
	for role in ["buyer","vendor","patrol"]:
		game.world.closeup.visitor.as_guest(role)
		game.world.closeup.visitor.perform("idle",0.,1,0.,false,false)
		await _shot(role)
	game.queue_free()
	await create_timer(.4).timeout
	print("Decor checks · ",errors," failures")
	quit(1 if errors else 0)
