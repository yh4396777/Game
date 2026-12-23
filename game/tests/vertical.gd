extends SceneTree
## Walk a single trip from the shop to three shortcuts. No warp or spawned
## materials. Optional -- --shots records the rooms before and after repairs.
const Main=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Vertical=preload("res://raid/vertical.gd")
var g=Main.new()
var s
var errors:=0
var checks:=0

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,label:String) -> bool:
	checks+=1
	if not ok:
		errors+=1
		push_error(label+" @ "+str(s.harbor.area)+" "+str(s.feet))
	return ok

func key(code:Key) -> void:
	var input:=InputEventKey.new()
	input.keycode=code
	input.pressed=true
	g._input(input)

func shot(name:String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for frame in 26: g.step(1./30.)
	for frame in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("user://vertical-"+name+".png")==OK,"capture "+name)

func walk(id:String) -> bool:
	if not check(g.world.places.has(id),"visible "+id): return false
	var p:Array=g.world.places[id]
	if not check(p[1]==s.level,"on floor "+id): return false
	var origin:String=s.harbor.area
	for frame in 430:
		var dx:float=p[0]-s.feet.x
		if absf(dx)<3 or s.harbor.area!=origin: break
		g.step(.04,signf(dx))
	return check(g.world.nearby()==id and s.harbor.area==origin,"walk to "+id)

func cross(area:String,axis:int) -> bool:
	var origin:String=s.harbor.area
	for frame in 430:
		g.step(.04,axis)
		if s.harbor.area!=origin: break
	return check(s.harbor.area==area,"walk through to "+area)

func stairs(to:int) -> bool:
	key(KEY_W if to>s.level else KEY_S)
	for frame in 430:
		g.step(.04)
		if not g.world.stair and s.level==to: break
	return check(s.level==to and not g.world.stair,"stairs to "+str(to))

func search(id:String,part:="") -> String:
	if not walk(id): return ""
	key(KEY_E)
	check(g.panel.page=="pack" and g.panel.arg==id and s.harbor.searched.has(id),"inspect "+id)
	var uid:=""
	if part!="":
		for item in s.inv.list_at(id):
			if item.kind==part and (part!="coil" or item.origin=="机厂余料"):
				uid=item.id
				break
		check(uid!="" and s.inv.move(uid,"bag")=="","found "+part)
	key(KEY_ESCAPE)
	check(not g.panel.visible,"closed "+id)
	return uid

func board(id:String,floor_id:int) -> void:
	if not walk(id): return
	var area:String=s.harbor.area
	var before:int=s.inv.items.size()
	var time:float=s.run.remaining
	var marker:String=s.harbor.marked
	var activated:=Vertical.opened(s,area)
	var needs_part:bool=not activated and Vertical.ROUTES[area].part!=""
	var trip:int=s.records.trip
	var x:int=g.world.places[id][0]
	var point:=Vector2(x,765-150*floor_id)
	check(g.world._objects[id].has_area(),"pointer region "+id)
	key(KEY_E)
	check(s.feet==point and g.world.player.position==point and s.level==floor_id,"landing "+id)
	check(s.inv.items.size()==before-int(needs_part),"one initial cost "+id)
	check(Vertical.opened(s,area) and s.run.remaining==time and s.records.trip==trip and s.harbor.marked==marker,"preserve trip "+id)
	var loaded:=Session.new()
	check(loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))) and Vertical.opened(loaded,area)
		and loaded.feet==point and loaded.inv.items.size()==s.inv.items.size(),"resume at "+id)

func journey() -> void:
	check(Vertical.places(s).is_empty(),"no preview at home")
	check(s.enter("street")=="","start trip")
	g._sync(true)
	g.world.quiet=true
	check(Vertical.places(s).is_empty(),"no street shortcut")
	if not cross("apartment",-1): return
	check(not g.world.places.has("vertical_apartment_1"),"folded ladder upstairs only")
	if not stairs(2) or not walk("vertical_apartment_2"): return
	key(KEY_E)
	check(not Vertical.opened(s,"apartment") and not g.notice.visible,"apartment mechanism remains closed without a route prompt")
	check(g.world._ladder_glint>0. and g.world.at_pointer(Vector2(305,387))=="vertical_apartment_2","卡住的折梯亮起，梯顶可点")
	check(g.world.at_pointer(Vector2(408,403))=="closet","反光把手命中衣柜")
	await shot("ladder-latch")
	search("closet")
	Vertical.use(s,"vertical_apartment_2")
	check(not Vertical.opened(s,"apartment"),"out of reach")
	if not walk("vertical_apartment_2"): return
	await shot("ladder-up")
	board("vertical_apartment_2",1)
	await shot("ladder-down")
	board("vertical_apartment_1",2)
	if not walk("via_ferry"): return
	for frame in 12: g.step(.04,1)
	check(s.harbor.area=="apartment" and not s.harbor.unlatched.has("washline"),"latch stops walking")
	if not walk("via_ferry"): return
	key(KEY_E)
	check(s.harbor.area=="ferry" and s.level==2 and s.harbor.unlatched.has("washline"),"unlock washline")
	check(not g.world.places.has("vertical_ferry_2"),"unpowered lift from basement only")
	if not stairs(1) or not stairs(0) or not walk("vertical_ferry_0"): return
	await shot("lift-off")
	key(KEY_E)
	check(not Vertical.opened(s,"ferry") and not g.notice.visible,"ferry mechanism remains closed without a route prompt")
	var cell:=search("cold","cell")
	if cell=="" or not walk("vertical_ferry_0"): return
	s.inv.items[cell].marked=true
	key(KEY_E)
	check(s.inv.items.has(cell) and not Vertical.opened(s,"ferry"),"protected cell")
	s.inv.items[cell].marked=false
	s.harbor.marked="factory"
	board("vertical_ferry_0",2)
	check(not s.inv.items.has(cell) and not s.inv.field.sources.has(cell),"consumed battery once")
	await shot("lift-on")
	board("vertical_ferry_2",0)
	await shot("lift-cold")
	if not cross("depot",-1): return
	check(s.level==1 and s.harbor.next_gate(s)=="via_factory","cold goods ramp")
	if not stairs(0) or not cross("factory",1): return
	check(s.level==2 and s.harbor.marked=="","industrial tunnel")
	if not walk("district_event"): return
	key(KEY_E)
	check(s.harbor.searched.has("last:factory"),"feed the lathe")
	if not stairs(1) or not walk("vertical_factory_1"): return
	key(KEY_E)
	check(not Vertical.opened(s,"factory") and not g.notice.visible,"factory mechanism remains closed without a route prompt")
	var coil:=search("lathe","coil")
	if coil=="" or not walk("vertical_factory_1"): return
	await shot("hoist-off")
	s.run.shaken=.1
	Vertical.use(s,"vertical_factory_1")
	check(s.level==1 and s.inv.items.has(coil),"no repair during knockback")
	s.run.shaken=0
	board("vertical_factory_1",0)
	check(not s.inv.items.has(coil),"installed local coil")
	await shot("hoist-base")
	board("vertical_factory_0",2)
	await shot("hoist-top")
	board("vertical_factory_2",1)
	await shot("hoist-mill")
	for bad in [{"vertical:club":true},{"vertical:ferry":0},{"vertical:factory":false}]:
		var snapshot:Dictionary=s.dump()
		snapshot.harbor.searched.merge(bad,true)
		check(not Session.new().restore(snapshot),"reject "+str(bad))
	s.finish(false)
	check(not s.inv.items.has(coil) and not s.inv.items.has(cell),"installed parts never duplicated on retreat")
	s.day.day+=4
	s.harbor.morning(s)
	for area in Vertical.ROUTES: check(Vertical.opened(s,area),"retained after turnover "+area)

func _run() -> void:
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	s=g.s
	s.day.day=4
	s.day.hour=18
	s.day.shop="closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	await journey()
	g.queue_free()
	await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(.3).timeout
	print("Vertical: %d checks, %d failures"%[checks,errors])
	quit(int(errors!=0))
