extends SceneTree
const Game=preload("res://main.gd")
const Store=preload("res://core/save_store.gd")
const Session=preload("res://core/session.gd")
var g
var n:=0
var fail:=0
var store=Store.new("trial_016_"+str(Time.get_ticks_usec()))
var snap:=false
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
	e.pressed=true
	g._input(e)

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

func play() -> void:
	bells=OS.get_cmdline_user_args().has("--bells")
	snap=DisplayServer.get_name()!="headless"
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
	for i in 90: g.step(1./60.)
	ok(g.world._focus_id=="closet_home","local first hint")
	await shot("first016")
	travel("closet_home","pack")
	key(KEY_ESCAPE)
	key(KEY_TAB)
	ok(g.panel.page=="pack","Tab")
	await shot("pack016")
	key(KEY_TAB)
	travel("door")
	ok(s.away() and s.flow.stage=="walk","walk")
	travel("well")
	ok(not s.wearing_glasses(),"lost")
	travel("stall")
	await shot("street016")
	travel("opening_box","pack")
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
	travel("till","tutorial_build")
	g.command("lesson/till")
	travel("shelf","tutorial_build")
	g.command("lesson/shelf")
	travel("shelf","pack")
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
	await shot("mail016")
	g.command("sms/1")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	key(KEY_P)
	for i in 14: g.step(.016)
	await shot("apps016")
	g.command("phone")
	await shot("dial016")
	key(KEY_ESCAPE)
	g.command("page/suppliers")
	await shot("supply016")
	key(KEY_ESCAPE)
	g.command("phone_close")
	travel("sign","gate")
	await shot("sign016")
	ok(g.world.closeup.target(g.world.closeup._pins.sign)=="sign","window sign hit")
	g.command("open")
	ok(s.day.shop=="open" and s.trade.current().get("id")=="first","first")
	g.step(.05)
	await shot("open016")
	for i in 20:
		g.step(1./60.)
		if i in [4,12,19]:
			var stage=g.world.closeup
			ok(stage.visitor.position.z>stage.aperture.position.z and stage.aperture.rotation.y<=0,"guest clears door")
			await shot("door016_"+str(i))
	ok(s.enter()!="" and s.close_day()!="","open gates")
	s.trade.tick(s.day,1800)
	ok(s.trade.current().get("id")=="first","never times out")
	travel("till","dialog")
	await shot("dialog016")
	g.panel.advance_line()
	g.command("goods")
	ok(g.panel.page=="retail","first sale panel")
	await shot("sale016")
	var beef:String=s.inv.list_at("shelf")[0].id
	g.panel.sale_ids.assign([beef,beef])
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
	ok(g.panel.page=="report" and s.enter()!="" and s.close_day()!="","report gates")
	key(KEY_ESCAPE)
	ok(g.panel.page=="report","esc report")
	savepoint("report")
	await shot("report016")
	g.command("ack")
	ok(not s.flow.ack(s) and s.flow.acknowledged==2,"one ack")
	savepoint("ack")
	travel("door","night")
	await shot("routes016")
	key(KEY_ESCAPE)
	ok(s.day.raid=="fresh","map cancellation")
	travel("door","night")
	g.command("depart/street")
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
	key(KEY_TAB)
	var before:float=s.run.elapsed_trip
	var start:Vector2=s.feet
	key(KEY_K)
	g.step(.1,1)
	ok(s.run.elapsed_trip>before and s.feet==start and g.panel.page=="pack","bag allows world tick but no movement")
	key(KEY_ESCAPE)
	for i in 600: s.run.tick(1.,s.run.exit_x,s.run.exit_level,true)
	ok(not s.run.escaped and s.run.exit_time==0. and s.run.health>0,"unlimited")
	savepoint("field")
	travel("exit")
	ok(not s.away() and s.enter()!="","once")
	if bells: ok(s.harbor.lines.requested.has("tools"),"resupply requested on safe return")
	travel("bed","sleep")
	g.command("settle")
	ok(s.day.day==3 and s.day.pressure==1,"survival")
	savepoint("morning")
	print("Opening 016 ",n," checks, ",fail," failed")
	g.queue_free()
	await process_frame
	# Allow the mixer to release pending WAV playback before the test process exits.
	if DisplayServer.get_name()!="headless": await create_timer(.3).timeout
	quit(int(fail>0))
