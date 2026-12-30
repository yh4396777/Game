extends SceneTree
const Game=preload("res://main.gd")
const Store=preload("res://core/save_store.gd")
const Session=preload("res://core/session.gd")
var g
var n:=0
var fail:=0
var store=Store.new("trial_016_"+str(Time.get_ticks_usec()))
var snap:=false
var clip:=""
var frames:=0
var bells:=false

func _initialize() -> void:
	play.call_deferred()

func ok(value:bool,what:String) -> void:
	n+=1
	if not value:
		printerr("FAIL ",what,"  ",g.s.flow.stage,"  ",g.panel.page,"  ",g.s.feet," near ",g.world.nearby(),"  ",g.notice.text)
		fail+=1

func travel(id:String,page:="") -> void:
	var w=g.world
	w.request(id)
	for i in 720:
		g.step(1./60.)
		if w.goal=="": break
	ok(g.panel.page==page,"travel "+id+" -> "+page)

func key(code:Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	for down in [true,false]:
		e.pressed=down
		root.push_input(e,true)

func savepoint(label:String) -> void:
	var data:Dictionary=g._snapshot()
	ok(store.save(data),"write "+label)
	var persisted:Dictionary=store.load_latest()
	var clone=Session.new()
	ok(clone.restore(persisted) and clone.flow.stage==g.s.flow.stage and clone.day.day==g.s.day.day and clone.day.cash==g.s.day.cash and clone.inv.items.size()==g.s.inv.items.size(),"reload "+label+" "+store.warning)

func shot(label:String) -> void:
	if not snap: return
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+label+".png")

# Optional real-time study. Every recorded frame advances the same two
# 60 Hz animation steps. Files are isolated from saves and release exports.
func film() -> void:
	if clip=="": return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:=clip.path_join("cast%04d.png"%frames)
	if root.get_texture().get_image().save_png(path)!=OK: fail+=1
	frames+=1

func pickup_gear() -> void:
	var h=g.hud
	var f=g.s.flow
	for code in [KEY_P,KEY_TAB,KEY_B,KEY_J]: key(code)
	ok(not g.panel.visible and not h.get_node("mobile").visible and not h.get_node("bag").visible,"no pockets before picking up")
	travel("bedside")
	key(KEY_P)
	ok(not g.panel.visible and not h.get_node("mobile").visible,"finish unplugging first")
	for i in 45: g.step(1./60.)
	await shot("pickup-phone")
	savepoint("pickup-phone")
	for i in 50: g.step(1./60.)
	ok(h.get_node("mobile").visible and not h.get_node("bag").visible and g.world.places.has("closet_home") and not f.flags.has("read_tip"),"拿到手机即可去柜边，不代读信")
	await shot("phone-only")
	key(KEY_P)
	ok(g.panel.page=="mobile","read notification")
	await shot("notification")
	key(KEY_ENTER)
	ok(g.panel.page=="mail" and f.flags.has("read_tip"),"opening SMS")
	await shot("opening-sms")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	ok(not g.panel.visible and g.world.places.has("closet_home"),"back to room")
	key(KEY_TAB)
	ok(not g.panel.visible,"need to pick up the bag")
	travel("closet_home")
	for i in 48: g.step(1./60.)
	await shot("pickup-bag")
	savepoint("pickup-bag")
	for i in 60: g.step(1./60.)
	ok(h.get_node("bag").visible and f.can_leave(g.s)=="","bag usable after fitting")
	await shot("both-pockets")

func visit_stall() -> void:
	travel("stall","stall_talk")
	for i in 36: g.step(1./60.)
	ok(g.panel.arg=="" and not g.s.flow.flags.has("plan"),"听到报价还没有开店打算")
	var neighbour:bool=false
	for row in g.world.building._actors:
		if row.actor._guest_id=="neighbour" and row.model:
			neighbour=is_instance_valid(row.model.parcel) and row.model.parcel.visible and row.model.parcel.name=="water"
	ok(neighbour,"witness holds one physical water prop")
	key(KEY_E)
	ok(g.panel.page=="stall_talk" and g.panel.arg=="price" and g.s.day.hour==11,"追问水价")
	for stage in ["sailor","lan","crate"]:
		key(KEY_1)
		ok(g.panel.arg==stage and not g.s.flow.flags.has("plan"),"先谈清楚来历 "+stage)
	key(KEY_1)
	ok(not g.panel.visible and g.s.flow.flags.has("plan") and g.s.flow.guide(g.s)=="opening_box","回应卖水人后去找木箱")

func play() -> void:
	bells=OS.get_cmdline_user_args().has("--bells")
	snap=DisplayServer.get_name()!="headless"
	if snap and "--reel" in OS.get_cmdline_user_args():
		clip=OS.get_environment("APPDATA").path_join("frames")
		DirAccess.make_dir_recursive_absolute(clip)
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.instant=true
	var s=g.s
	ok(s.inv.owned().is_empty() and s.day.cash==0 and s.trade.total==0 and s.wearing_glasses(),"empty shop")
	ok(s.enter()!="" and s.close_day()!="","intro gates")
	savepoint("start")
	for i in 90:
		g.step(1./60.)
		if i%2 and clip: await film()
	await shot("ash016")
	for i in 84:
		g.step(1./60.)
		if i%2 and clip: await film()
	ok(g.world._focus_id=="bedside","local first hint")
	await shot("first016")
	if clip:
		for axis in [1,0,-1,0]:
			for i in (18 if axis else 10):
				for k in 2: g.step(1./60.,axis)
				await film()
	await pickup_gear()
	key(KEY_TAB)
	ok(g.panel.page=="pack","Tab")
	await shot("pack016")
	key(KEY_TAB)
	travel("door")
	ok(s.away() and s.flow.stage=="walk","walk")
	travel("well")
	ok(not s.wearing_glasses(),"lost")
	for i in 134:
		g.step(1./60.)
		if i%2 and clip: await film()
		if i==50: await shot("well016")
		if i==82: savepoint("well")
	ok(not s.wearing_glasses() and g.world.building.opening.scene=="","loss is committed before animation ends")
	visit_stall()
	await shot("street016")
	travel("opening_box","pack")
	key(KEY_E)
	key(KEY_E)
	ok(g.panel.pack._crate.lifted,"提扣，抬盖")
	ok(s.inv.list_at("opening_box").size()==8,"kit")
	for item in s.inv.list_at("opening_box"):
		ok(s.inv.move(item.id,"bag")=="","pick "+item.kind)
	ok(s.inv.discard(s.inv.list_at("bag")[0].id)!="","opening materials protected")
	savepoint("crate")
	key(KEY_ESCAPE)
	travel("exit")
	ok(s.flow.stage=="setup","return home")
	savepoint("setup")
	key(KEY_P)
	ok(g.panel.page=="mobile","mobile")
	await shot("phone016")
	g.command("page/supply_log")
	g.command("lesson/prints")
	travel("till")
	ok(g.grip.focus_id=="till" and not g.panel.visible,"装柜台不进菜单")
	preload("res://tests/shop_gesture.gd").hold(g)
	travel("shelf")
	preload("res://tests/shop_gesture.gd").hold(g)
	travel("shelf","pack")
	var stock=g.panel.pack
	var initial:String=stock._focus_id()
	ok(initial!="" and stock._primary(initial)=="display","default display selection")
	var paints:=[0]
	stock.draw.connect(func():paints[0]+=1)
	if snap: await RenderingServer.frame_post_draw
	var count:int=paints[0]
	key(KEY_E)
	ok(s.inv.items[initial].loc=="shelf","one keystroke displays the selected goods")
	if snap:
		await shot("display016")
		ok(paints[0]>count,"keyboard repaints without mouse motion")
	key(KEY_E)
	ok(s.inv.items[initial].loc=="bag","second stroke returns goods")
	for item in s.inv.list_at("bag"):
		if item.kind=="beef" or (not bells and item.kind in ["water","cup"]): ok(s.inv.move(item.id,"shelf")=="","display "+item.kind)
	key(KEY_ESCAPE)
	travel("sign")
	ok(s.flow.stage=="ready","hang")
	travel("bed","sleep")
	g.command("settle")
	ok(s.day.day==2 and s.day.cash==100 and s.shop_level()==1 and s.day.pressure==0,"day two")
	ok(s.enter()!="" and s.close_day()!="","day two gates")
	savepoint("before")
	ok(not g.panel.visible,"no unsolicited phone dialog")
	for i in 300:
		if not g.overnight.visible: break
		g.step(1./60.)
	ok(not g.overnight.visible,"morning control")
	await shot("morning016")
	key(KEY_P)
	g.command("page/mail")
	await shot("mail016")
	g.command("draft_sms/1")
	g.command("sms/1")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_P)
	for i in 14: g.step(.016)
	await shot("apps016")
	g.command("phone")
	ok(g.panel.page=="mobile","no switchboard before a contact")
	g.command("page/suppliers")
	await shot("supply016")
	key(KEY_ESCAPE)
	g.command("phone_close")
	if clip:
		g.world.request("sign")
		for i in 720:
			g.step(1./60.)
			if g.world.goal=="": break
		g.panel.clear()
		for i in 48: g.step(1./60.)
		await shot("window016")
		var model=g.world.closeup.caster
		for age in [5.,12.]:
			model._idle_time=age-.25
			for i in 15: g.step(1./60.)
			await shot("stomach016" if age==5. else "dry016")
		for i in 90: g.step(1./60.)
	travel("sign")
	ok(not g.panel.visible and g.grip.focus_id=="sign" and s.day.shop=="fresh","走到牌子前仍歇业")
	key(KEY_P)
	ok(g.panel._choices.any(func(b):return b.get_meta("intent","")=="page/local_stock"),"补货只用已有的手机入口")
	g.command("page/local_stock")
	ok(g.panel.page=="local_stock","show same-day goods")
	key(KEY_ESCAPE)
	ok(g.panel.page=="mobile","补货后回手机")
	key(KEY_ESCAPE)
	g.step(1./60.)
	ok(g.grip.focus_id=="sign" and not g.panel.visible,"收起手机仍在门前")
	await shot("sign016")
	ok(g.world.closeup.target(g.world.closeup._pins.sign)=="sign","window sign hit")
	var counter=g.world.closeup
	ok(counter.PLATE_AREA.end.x<=353. and counter.PLATE_AREA.position.x>0.,"fixed pane left of hinge")
	ok(counter.target(counter._pins.door)=="door","sign does not mask the door")
	preload("res://tests/shop_gesture.gd").hold(g)
	ok(s.day.shop=="open" and s.trade.current().get("id")=="first","first")
	g.step(.05)
	await shot("open016")
	for i in 53:
		g.step(1./60.)
		if i%2==1 and clip: await film()
		if i in [34,44,52]:
			var stage=g.world.closeup
			ok(stage.visitor.position.z>stage.aperture.position.z and stage.aperture.rotation.y<=0,"guest clears door")
			await shot("door016_"+str(i))
	ok(s.enter()!="" and s.close_day()!="","open gates")
	s.trade.tick(s.day,1800)
	ok(s.trade.current().get("id")=="first","never times out")
	ok(g.world.goal=="till","flip sign leads to first guest")
	if clip:
		for i in 240:
			g.step(1./60.)
			if i%2: await film()
			if g.world.goal=="": break
		ok(g.panel.page=="dialog","serve after approach")
	else:
		for i in 240:
			g.step(1./60.)
			if g.world.goal=="": break
		ok(g.panel.page=="dialog","walk from window to service")
	await shot("greet016")
	for frame in (150 if clip else 32):
		g.step(1./60.)
		if frame%2 and clip: await film()
	ok(g.world.closeup._seals==(0 if bells else 1) and "beef" in g.world.closeup._shown,"only displayed goods project onto shelf")
	if not bells:
		var bottle:Dictionary=s.inv.list_at("shelf").filter(func(v):return v.kind=="water").front()
		ok(s.inv.move(bottle.id,"bag")=="","move bottle off shelf")
		g.step(1./60.)
		ok(g.world.closeup._seals==0 and "beef" in g.world.closeup._shown,"no bottle projected from bag")
		ok(s.inv.move(bottle.id,"shelf")=="","return bottle")
		g.step(1./60.)
	if s.flow.modern:
		for other in g.world.closeup._waiting: ok(not other.visible,"future visitors not visible")
		var opening:Dictionary=g._snapshot().reading
		ok(opening.get("page")=="dialog" and opening.get("guest")=="first","speaking visit saved")
		g.panel.clear()
		g.panel.reopen_speech(opening,g.show_page)
		ok(g.panel.page=="dialog" and s.trade.serving,"resume exact speech")
	await shot("dialog016")
	for j in 4: g.panel.advance_line()
	g.command("first_cash")
	for j in 4: g.panel.advance_line()
	g.command("goods")
	ok(g.panel.page=="retail","first sale panel")
	if clip:
		for frame in 35:
			for k in 2: g.step(1./60.)
			await film()
	else:
		for frame in 44: g.step(1./60.)
	await shot("sale016")
	var beef:String=s.inv.list_at("shelf")[0].id
	g.panel.sale_ids.assign([beef,beef])
	g.panel.set_meta("sale_versions",{beef:s.trade.snapshot(s.inv,beef)})
	g.command("sell_group")
	g.command("sell_group")
	if bells and s.day.shop=="open":
		ok("雨巷口" in g.notice.text,"first clue")
		await shot("first_clue")
	ok(s.day.cash==205 and not s.inv.items.has(beef),"sale atom")
	if s.day.shop=="open":
		travel("till","dialog")
		g.show_page("shutter")
		g.command("shut")
	if g._closing:
		key(KEY_ESCAPE)
		g.command("ack")
		ok(not g.panel.visible and not s.flow.report.is_empty(),"no early report or ack")
		var saw_drop:=false
		for i in 180:
			g.step(1./60.)
			if i%2 and clip: await film()
			if g.world.closeup._lift>0. and g.world.closeup._lift<1.:
				saw_drop=true
				ok(not g.world.closeup.visitor.visible,"visitor outside before drop")
			if not g._closing: break
		ok(saw_drop and g.world.closeup.shutter_down(),"shutter shut before report")
	ok(g.panel.page=="report" and s.enter()!="" and s.close_day()!="","report gates")
	key(KEY_ESCAPE)
	ok(g.panel.page=="report","esc report")
	savepoint("report")
	await shot("report016")
	g.command("ack")
	ok(not s.flow.ack(s) and s.flow.acknowledged==2,"one ack")
	ok(not s.flow.guiding(s) and not g.hud.has_node("OpeningStep"),"no guidance after first report")
	savepoint("ack")
	travel("door","night")
	await shot("routes016")
	key(KEY_ESCAPE)
	ok(s.day.raid=="fresh","map cancellation")
	travel("door","night")
	g.command("depart/trail")
	ok(s.away(),"depart")
	if bells:
		var lines=s.harbor.lines
		ok(lines.bells.apartment.serial==beef,"first guest's actual tin")
		ok(lines.Chords.strike(s.inv).get("notes")=="gm","starter items still touching")
		travel("rope_apartment")
		for i in 66: g.step(1./60.)
		ok(not lines.cargo(s,"apartment").is_empty(),"first night delivery")
		savepoint("suspended")
		await shot("first_bell")
		key(KEY_E)
		ok(lines.collected.has("apartment"),"collect from actual opening")
	for i in 36: g.step(1./60.)
	key(KEY_TAB)
	var before:float=s.run.elapsed_trip
	var air:float=s.run.remaining
	var start:Vector2=s.feet
	key(KEY_K)
	g.step(.1,1)
	ok(s.run.elapsed_trip>before and s.run.remaining==air and s.feet==start and g.panel.page=="pack","bag allows world tick but no movement or air loss")
	key(KEY_ESCAPE)
	for i in 60: s.run.tick(1.,s.run.exit_x,s.run.exit_level,true)
	ok(not s.run.escaped and s.run.exit_time==0. and s.run.health>0 and is_equal_approx(s.run.remaining,air-60.),"standing at the door uses air without automatic escape")
	savepoint("field")
	if not bells:
		key(KEY_E)
		ok(not g.panel.visible and g.grip.focus_id=="exit" and s.away(),"waiting in doorway keeps the trip safe")
		key(KEY_ESCAPE)
		for i in 14: g.step(1./60.,1)
	travel("exit")
	ok(not s.away() and s.enter()!="","once")
	if bells: ok(s.harbor.lines.requested.has("tools"),"resupply requested on safe return")
	travel("bed","sleep")
	g.command("settle")
	ok(s.day.day==3 and s.body.hunger==200 and s.body.thirst==3000 and s.body.pace()==0.8,"survival")
	savepoint("morning")
	print("Opening 016 ",n," checks, ",fail," failed")
	g.queue_free()
	await process_frame
	# Allow the mixer to release pending WAV playback before the test process exits.
	if DisplayServer.get_name()!="headless": await create_timer(.3).timeout
	quit(int(fail>0))
