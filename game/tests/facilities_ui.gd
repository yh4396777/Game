extends SceneTree
const Main=preload("res://main.gd")
const C=preload("res://shop/facility_catalog.gd")
var g
var errors:=0
var checks:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,msg:String) -> void:
	checks+=1
	if not ok:
		push_error(msg)
		errors+=1

func click(at:Vector2,button:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=button
	for state in [true,false]:
		e.pressed=state
		root.push_input(e,true)

func hit(cmd:String) -> void:
	for b in g.panel._choices:
		if b.get_meta("intent","")==cmd and b.is_visible_in_tree() and not b.disabled:
			click(b.get_global_rect().get_center())
			return
	check(false,"No active button "+cmd+" on "+g.panel.arg)

func drag(source:String,target:String,point:=Vector2.ZERO) -> void:
	var start:=Vector2.ZERO
	var finish:=point
	for b in g.panel._choices:
		if b.get_meta("intent","")==source: start=b.get_global_rect().get_center()
		if target!="" and b.get_meta("intent","")==target: finish=b.get_global_rect().get_center()
	var e:=InputEventMouseButton.new()
	e.position=start
	e.global_position=start
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	root.push_input(e,true)
	for step in 5:
		var motion:=InputEventMouseMotion.new()
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT
		motion.position=start.lerp(finish,(step+1)*.2)
		motion.global_position=motion.position
		motion.relative=(finish-start)*.2
		root.push_input(motion,true)
	e.pressed=false
	e.position=finish
	e.global_position=finish
	root.push_input(e,true)

func key(code:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	for state in [true,false]:
		e.pressed=state
		root.push_input(e,true)

func capture(label:String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path("res://../build/work-action/").simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	check(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK,label)

func supply(need:Dictionary) -> Array:
	var ids:=[]
	for kind in need:
		for i in need[kind]:
			var id:String=g.s.inv.add(kind,"bag",45,"供应站")
			check(id!="","supply "+kind)
			ids.append(id)
	return ids

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	g.panel.quiet_motion=true
	s.new_game(23)
	s.level=1
	s.feet=Vector2(405,615)
	g._sync(true)
	g.step(.5)
	await capture("before-fit")
	s.flow.stage="setup"
	s.flow.flags.till=true
	s.feet.x=701
	g._sync(true)
	g.step(.5)
	await capture("counter-only")
	s.flow.stage="trading"
	s.flow.rank=7
	s.day.cash=20000
	s.inv.upgrade_bag()
	s.inv.upgrade_bag()
	g._sync(true)
	g.step(.4)
	g.show_page("mobile")
	hit("page/shop_rank")
	hit("shop/shop")
	check(g.panel.page=="facilities","phone opens plans")
	key(KEY_ESCAPE)
	check(g.panel.page=="shop_rank","从图纸返回店铺")
	hit("shop/shop")
	await capture("blueprints")
	hit("facility/go:shop:all:0")
	hit("facility/plan:purifier")
	await capture("blueprint-cost")
	hit("facility/buy:purifier")
	check(s.day.cash==19200,"purchase")
	await capture("blueprint-shortage")
	g.panel.set_meta("cart",["metal","cup"])
	hit("facility/next")
	check(g.panel.page=="facilities" and g.panel.get_meta("cart",[])==["metal","cup"],"stale offer refreshed without replacing new cart")
	hit("facility/next")
	var cart:Array=g.panel.get_meta("cart",[])
	check(g.panel.page=="cart" and cart.count("metal")==4 and cart.count("cup")==1 and cart.size()==11,"only missing materials added")
	check(s.day.cash==19200 and not s.flow.deliveries,"review before paying")
	await capture("blueprint-cart")
	key(KEY_ESCAPE)
	check(g.panel.arg=="plan:purifier" and not g.panel.has_meta("facility_cart_back"),"back to the purchased plan")
	hit("facility/next")
	check(g.panel.page=="cart" and g.panel.get_meta("cart",[])==cart,"reopening does not double the cart")
	key(KEY_ESCAPE)
	g.panel.set_meta("cart",[])
	var parts:=supply(C.PLANS.purifier[3])
	s.facilities.tracked="purifier"
	g.show_page("facilities","plan:purifier")
	hit("facility/track:purifier")
	check(s.facilities.tracked=="" and g.panel._choices.size()==1 and g.panel._choices[0].get_meta("intent","")=="facility/place:purifier","料齐的图纸还可撤销原追踪，撤销后只留机身")
	await capture("plan")
	hit("facility/place:purifier")
	check(g.layout.visible,"layout open")
	key(KEY_F)
	key(KEY_R)
	g.step(.5)
	await capture("layout")
	key(KEY_ESCAPE)
	check(s.inv.items.has(parts[0]) and s.facilities.units.is_empty(),"cancel with Esc")
	hit("facility/place:purifier")
	click(Vector2(707,407),MOUSE_BUTTON_RIGHT)
	check(not g.layout.visible and s.facilities.units.is_empty(),"cancel by right click")
	var at:Vector2=g.world.stage.to_global(Vector2(1163,573))
	drag("facility/place:purifier","",at)
	check(g.layout.visible and g.layout.confirm.visible and s.inv.items.has(parts[0]) and s.facilities.units.is_empty(),"图纸上的净水机直接拖到一楼，只递出用料单")
	if g.layout.confirm.visible:
		var piece:Dictionary=s.inv.items[parts[0]]
		var quality:int=piece.q
		piece.q-=1
		click(g.layout.confirm.get_global_rect().get_center())
		check(not g.layout.confirm.visible and s.facilities.units.is_empty() and s.inv.items.has(parts[0]),"料已换过，过期报价不能安装")
		piece.q=quality
		g.layout.confirm.pressed.emit()
		check(s.facilities.units.is_empty(),"旧的确认不能重放")
	if g.layout.visible: key(KEY_ESCAPE)
	hit("facility/place:purifier")
	g.step(.6)
	click(g.world.stage.to_global(Vector2(1163,573)))
	check(g.layout.visible and g.layout.confirm.visible and s.inv.items.has(parts[0]) and s.facilities.units.is_empty(),"选位置不先吃料")
	if g.layout.confirm.visible:
		check(g.layout.confirm.accessibility_name.contains("金属板") and g.layout.confirm.accessibility_name.contains("密封材料"),"安装前可读两端材料")
		click(g.layout.confirm.get_global_rect().get_center())
	check(s.facilities.units.has("unit_1"),"click place")
	if not s.facilities.units.has("unit_1"):
		quit(1)
		return
	check(s.facilities.units.unit_1.x==1163 and not s.inv.items.has(parts[0]),"committed mouse position and cost")
	s.level=1
	s.feet=Vector2(1175,615)
	g._sync(true)
	g.step(.6)
	await capture("installed")
	click(g.world.stage.to_global(s.facilities.bounds("unit_1").get_center()),MOUSE_BUTTON_RIGHT)
	check(g.panel.arg=="manage:unit_1","right click manage")
	var upgrade:=supply(C.upgrade_cost("purifier",1))
	hit("facility/fill:unit_1:upgrade")
	drag("facility/slot:"+upgrade[0],"facility/undo:metal")
	check(g.panel.arg.contains(upgrade[0]),"drag to matching slot")
	drag("facility/slot:"+upgrade[1],"facility/undo:filter")
	check(not g.panel.arg.contains(upgrade[1]),"reject wrong slot")
	await capture("upgrade")
	key(KEY_ESCAPE)
	check(g.panel.arg=="manage:unit_1" and s.inv.items.has(upgrade[0]),"cancel upgrade leaves materials")
	key(KEY_ESCAPE)
	key(KEY_E)
	check(g.panel.arg=="use:unit_1","E opens machine")
	var stock:=supply(C.LINES.distill[0])
	s.inv.held=stock[0]
	hit("facility/fill:unit_1:distill")
	check(g.panel.arg.contains(stock[0]),"preselect hand")
	for n in [1,2]: hit("facility/slot:"+stock[n])
	await capture("distill")
	hit("facility/commit:unit_1")
	check(s.facilities.units.unit_1.batch.get("left")==1 and s.inv.held=="","start clears hand")
	s.day.day+=1
	s.facilities.next_day(s,"晴天")
	g.show_page("mobile")
	hit("shop/owned")
	check(g.panel.arg.get_slice(":",0)=="owned","phone receipt opens installed equipment")
	var before:Vector2=s.feet
	check(g.panel.card.find_children("*","Label",true,false).any(func(l):return l.get_meta("installed_unit","")=="unit_1"),"收据列有机器房间")
	g.command("facility/locate:unit_1")
	check(g.world.goal=="" and g.panel.visible and s.feet==before and s.inv.count_kind("distilled")==0,"安装簿不代走、不收货")
	await capture("tray-notice")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","放下安装簿回手机")
	hit("phone_close")
	check(preload("res://tests/shop_gesture.gd").walk(g,"unit_1"),"自行走到蒸馏器")
	key(KEY_E)
	check(g.panel.arg=="use:unit_1","打开实物托盘")
	await capture("complete")
	hit("facility/claim:unit_1")
	check(s.inv.count_kind("distilled")==2,"claim")
	await capture("claim-water")
	hit("facility/next")
	check(g.panel.arg=="plan:test_station","offer testing after distillation")
	key(KEY_ESCAPE)
	check(g.panel.arg=="use:unit_1","leave blueprint without losing tray location")
	for large in [false,true]:
		g.panel.large_type=large
		g.show_page("facilities","shop")
		for page in ["go:expand","quote:up" if large else "quote:ground"]:
			hit("facility/"+page)
		if large: await capture("expand-offer")
		if not large:
			hit("facility/expand:ground")
			check(s.facilities.expansions.has("ground"),"paid expansion")
		g.show_page("facilities","fill:unit_1:upgrade")
		if large: await capture("large")
	g.panel.large_type=false
	await roof()
	print("FACILITIES_UI checks=%d failures=%d"%[checks,errors])
	g.queue_free()
	await process_frame
	# 图形模式下，节点退出后仍需等待混音线程释放最后一批 WAV 播放实例。
	if DisplayServer.get_name()!="headless": await create_timer(.3).timeout
	quit(1 if errors else 0)

func roof() -> void:
	var s=g.s
	var f=s.facilities
	g.panel.clear()
	for item in s.inv.list_at("bag"): s.inv.remove(item.id)
	g.command("hall/roof")
	check(not g.halls.visible and not g.world.places.has("roof_access"),"roof permission")
	check(f.buy(s,"roof",true)=="","buy roof")
	s.level=2
	s.feet=Vector2(1284,465)
	s.day.hour=16
	s.day.day=16
	g._sync(true)
	g.step(.5)
	await capture("roof-ladder")
	key(KEY_E)
	check(g.halls.visible and g.halls.hall=="roof","enter from upstairs")
	if not g.halls.visible: return
	await capture("roof-entry")
	for n in 27: g.step(1./30.,1)
	check(f.roof_station==1 and f.near(s,"intake"),"walk to collector")
	key(KEY_E)
	hit("facility/fill:intake:catch")
	hit("facility/commit:intake")
	check(f.units.intake.batch.get("line")=="catch","begin collection")
	check(g.work_action.active,"roof valve movement")
	for n in 22: g.step(1./30.)
	check(g.halls.actor.station!=null and g.halls.actor.station.contact,"hand on intake valve")
	await capture("roof-valve")
	for n in 21: g.step(1./30.)
	check(not g.work_action.active and g.panel.arg=="use:intake","automatic return after valve movement")
	key(KEY_ESCAPE)
	await capture("roof-water")
	click(Vector2(C.PAD_X+g.halls.pan,537))
	check(not g.panel.visible and g.halls.aim<0,"outside sales area needs walking and E")
	for n in 160:
		if absf(g.halls.place-C.PAD_X)<=6: break
		g.step(1./30.,int(signf(C.PAD_X-g.halls.place)))
	key(KEY_E)
	check(f.roof_station==2 and g.panel.arg=="roof","click and approach the mount")
	hit("facility/plan:strain")
	check(g.panel.arg=="plan:strain","roof pad has a direct blueprint route")
	key(KEY_ESCAPE)
	check(g.panel.arg=="roof","leave blueprint at same pad")
	hit("facility/fit:purifier")
	hit("facility/mount:purifier")
	check(f.roof_device()=="" and g.panel.arg=="fit:purifier","failed mounting is atomic")
	supply(C.PLANS.purifier[3])
	hit("facility/mount:purifier")
	check(f.roof_device()=="unit_2" and f.near(s,"unit_2"),"install device on roof")
	if f.roof_device()=="": return
	await capture("roof-mounted")
	var copy=preload("res://shop/facilities.gd").new()
	check(copy.restore(JSON.parse_string(JSON.stringify(f.dump()))) and copy.roof_device()=="unit_2","roof reload")
	check(not copy.near(s,"unit_2"),"no remote access after load")
	click(Vector2(C.PAD_X+g.halls.pan,537),MOUSE_BUTTON_RIGHT)
	check(g.panel.arg=="manage:unit_2","right click roof management")
	hit("facility/stow:unit_2")
	check(f.roof_device()=="" and f.units.unit_2.level<0,"store rooftop unit")
	key(KEY_E)
	hit("facility/fit:unit_2")
	hit("facility/mount:unit_2")
	check(f.roof_device()=="unit_2","free reinstallation")
	key(KEY_E)
	var feed:=supply(C.LINES.clean[0])
	hit("facility/fill:unit_2:clean")
	for uid in feed: hit("facility/slot:"+uid)
	hit("facility/commit:unit_2")
	for n in 17: g.step(1./30.)
	check(g.halls.actor.station!=null and g.halls.actor.station.contact,"hand on device valve")
	await capture("roof-pump")
	key(KEY_ESCAPE)
	check(not g.work_action.active and g.panel.arg=="use:unit_2" and f.units.unit_2.batch.get("line")=="clean","interruption leaves one committed job")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(not g.halls.visible and f.roof_station==0 and not f.near(s,"unit_2"),"roof exit")
	s.day.day+=1
	s.day.hour=19
	f.next_day(s,"暴雨")
	g._sync(true)
	g.step(.4)
	key(KEY_E)
	click(Vector2(C.GUTTER_X+g.halls.pan,525))
	check(not g.panel.visible and g.halls.aim<0,"outside sales area needs walking and E")
	for n in 160:
		if absf(g.halls.place-C.GUTTER_X)<=6: break
		g.step(1./30.,int(signf(C.GUTTER_X-g.halls.place)))
	key(KEY_E)
	hit("facility/claim:intake")
	check(s.inv.count_kind("rainwater")==4,"storm fills both halves of the gutter")
	key(KEY_ESCAPE)
	await capture("roof-night")
	click(Vector2(158+g.halls.pan,503))
	check(not g.panel.visible and g.halls.aim<0,"outside sales area needs walking and E")
	for n in 160:
		if absf(g.halls.place-158)<=6: break
		g.step(1./30.,int(signf(158-g.halls.place)))
	key(KEY_E)
	check(not g.halls.visible and s.level==2,"ladder returns to same floor")
