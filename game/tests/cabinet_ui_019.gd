extends "res://tests/facilities_ui.gd"

func _position(x:float) -> void:
	g.s.level=1
	g.s.feet=Vector2(x,615)
	g._sync(true)
	g.step(.5)

func _place(x:int) -> void:
	supply(C.PLANS.cabinet[3])
	g.show_page("facilities","plan:cabinet")
	hit("facility/place:cabinet")
	check(g.layout.visible,"cabinet preview")
	if not g.layout.visible: return
	g.step(.5)
	if x==472:
		key(KEY_RIGHT)
		check(g.layout.ghost.facilities.preview.x==604,"right goes to next recess")
		key(KEY_LEFT)
		check(g.layout.ghost.facilities.preview.x==472,"left goes back to first recess")
		await capture("cabinet-preview")
	var before:int=g.s.facilities.units.size()
	# Clicking the upper edge of the cabinet must place it on this floor.
	var rect:=C.drawer_face(x)
	click(g.world.stage.to_global(rect.position+Vector2(8,4)))
	check(g.layout.visible and g.layout.confirm.visible and g.s.facilities.units.size()==before,"点柜面只核用料，尚未安装")
	if g.layout.confirm.visible:
		check(g.layout.ghost.facilities.preview.x==C.COUNTER_SITES[C.drawer_index(x)] and g.layout.ghost.facilities.preview.level==1,"柜面边沿对应同层凹位")
		click(g.layout.confirm.get_global_rect().get_center())
	check(not g.layout.visible and g.s.facilities.units.size()==before+1,"mouse placement on cabinet face")
	if g.layout.visible: g.layout.cancel()

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.panel.quiet_motion=true
	var s=g.s
	s.new_game(123)
	s.flow.stage="trading"
	s.flow.rank=3
	s.market.flags.shop_rank=3
	s.day.day=9
	s.day.cash=5000
	_position(490)
	g.show_page("facilities","plan:cabinet")
	hit("facility/buy:cabinet")
	var f=s.facilities
	check(f.known.has("cabinet"),"purchase")
	for x in [472,604,720]: await _place(x)
	if f.units.size()==3: await _installed()
	else: check(false,"missing cabinet")
	print("Cabinet UI 019 ",checks," checks, ",errors," failed")
	g.queue_free()
	await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(.3).timeout
	quit(1 if errors or checks<35 else 0)

func _installed() -> void:
	var s=g.s
	var f=s.facilities
	check(f.units.unit_1.level==1 and f.units.unit_2.level==1 and f.units.unit_3.level==1,"first floor")
	_position(650)
	await capture("cabinet-wall")
	var anchor:Vector2=s.feet
	var till:Vector2=g.world.stage.to_global(g.world.pin("till"))
	click(till)
	check(g.panel.page=="counter_stock" and g.world.goal=="" and s.feet==anchor,"stock in place by click")
	key(KEY_ESCAPE)
	for id in f.units:
		var centre:Vector2=f.bounds(id).get_center()
		check(g.world.at_pointer(centre)==id,"cabinet face clickable")
		click(g.world.stage.to_global(centre))
		check(g.panel.page=="pack" and g.panel.arg==id and g.panel.pack._cabinet_access(),"open sale cabinet remotely")
		key(KEY_ESCAPE)
		check(not g.panel.visible,"escape returns to room")
	_position(463)
	key(KEY_E)
	check(g.panel.page=="pack" and g.panel.arg=="unit_1","E opens nearest storage")
	var milk:String=s.inv.add("milk","bag",72,"测试")
	check(milk!="","stock milk")
	if g.panel.page=="pack":
		g.panel.pack._quick(milk)
		check(s.inv.items[milk].loc=="unit_1","physical move to cabinet")
		await capture("cabinet-open")
	key(KEY_ESCAPE)
	_position(484)
	var counter=g.world.closeup
	check(counter.visible and counter._drawer_state.size()==3,"close-up has all three drawers")
	await capture("cabinet-counter")
	for id in f.units:
		check(counter.target(counter._pins[id])==id,"projected cabinet face")
		click(counter._pins[id])
		check(g.panel.page=="pack" and g.panel.arg==id,"open cabinet from perspective view")
		key(KEY_ESCAPE)
	click(counter._pins.unit_1,MOUSE_BUTTON_RIGHT)
	check(g.panel.arg=="manage:unit_1","right-click management")
	check(not g.panel._choices.any(func(b):return b.get_meta("intent","") in ["facility/stow:unit_1","facility/remove:unit_1"]),"stock cannot be dismantled")
	hit("facility/use:unit_1")
	check(g.panel.page=="pack" and g.panel.arg=="unit_1","management opens same cabinet")
	key(KEY_ESCAPE)
	check(f.buy(s,"chiller")=="","cooling blueprint")
	var parts:=supply(C.PLANS.chiller[3])
	check(f.place(s,"chiller",parts,1162,1,1,false)=="","place chiller")
	# 只有两台争用同一份储能时，才有可调整的供电顺序。
	_position(604)
	check(f.stow(s,"unit_2")=="","clear a bay for the second chiller")
	check(f.place(s,"chiller",supply(C.PLANS.chiller[3]),604,1,1,false)=="","place competing chiller")
	_position(1174)
	click(g.world.stage.to_global(f.bounds("unit_1").get_center()))
	check(not g.panel.visible,"non-sales area has no remote access")
	click(g.world.stage.to_global(g.world.pin("till")))
	check(not g.panel.visible and g.world.goal=="","keep till on sales floor")
	key(KEY_E)
	check(g.panel.page=="pack" and g.panel.arg=="unit_4","E opens adjacent refrigerator")
	check(s.inv.move(milk,"bag")=="" and s.inv.move(milk,"unit_4")=="","move dairy to independent fridge")
	key(KEY_ESCAPE)
	click(g.world.stage.to_global(f.bounds("unit_4").get_center()),MOUSE_BUTTON_RIGHT)
	check(g.panel.arg=="manage:unit_4","near fridge management")
	s.power.energy=1
	s.inv.rename_bin("乳品","unit_4")
	hit("facility/priority:unit_4")
	await capture("cabinet-cold")
	var trial:=preload("res://shop/facilities.gd").new()
	check(trial.restore(JSON.parse_string(JSON.stringify(f.dump()))) and trial.units.unit_4.priority==0,"power priority survives load")
	check(f.cooling(s)=={"unit_4":1} and s.power.energy==0,"one charge cools the fridge only")
	check(f.stow(s,"unit_4")!="" and s.inv.items[milk].loc=="unit_4","full refrigerator cannot be stowed")
	key(KEY_ESCAPE)
	_position(484)
	s.inv.remove(milk)
	check(f.stow(s,"unit_1")=="" and s.inv.is_bin("unit_4"),"normal cabinet independent from fridge")
	_position(650)
	s.day.hour=8
	s.day.shop="fresh"
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	check(s.trade.open(s.day,s.market.orders)=="","open shop")
	g._sync()
	click(g.world.stage.to_global(g.world.pin("till")))
	check(g.panel.page=="dialog" and s.trade.serving and s.feet==anchor and g.world.goal=="","talk from sale floor")
