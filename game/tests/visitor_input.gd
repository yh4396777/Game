extends SceneTree
## Standalone, no save I/O. Use -- --shots for the dialogue checkpoints.
const Main=preload("res://main.gd")

var game
var passed:=0
var failed:=0

func _initialize():
	run.call_deferred()

func check(ok:bool,why:String):
	if ok: passed+=1
	else:
		push_error("guest input: "+why)
		failed+=1

func setup(day:int, arrival:=1.):
	game = Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.panel.instant=true
	game.panel.quiet_motion=true
	var s=game.s
	s.day.day=day
	s.day.hour=7
	s.day.shop="fresh"
	s.level=1
	s.feet=Vector2(524,615)
	if day==4:
		s.market.orders={"test":{"id":"test","kind":"cloth","qty":2,"min_q":1,"name":"码头","total":14,"deposit":3,"due":4}}
		for n in 2:
			s.inv.add("cloth","shelf",35,"备货")
			s.market.execute(s,"lock:test")
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	game._sync(true)
	game.step(.55)
	game.interact("till")
	game.command("open")
	game.step(arrival)

func speaker(note: String):
	var shop=game.world.closeup
	var who: String=game.s.trade.current().get("id","")
	check(game.s.trade.serving and shop.visible and shop.visitor.visible and who!="" and shop._person==who and shop.visitor.guest_name==who,note+" speaker")
	check(not shop.between_guests() and shop.guest_x==613. and shop.customer_shadow.visible,note+" standing")
	var face: Vector2=shop.projected(shop.visitor.head.global_position)
	check(Rect2(10,10,1580,600).has_point(face),note+" face in frame")

func key(code:Key):
	var ev:=InputEventKey.new()
	ev.pressed=true
	ev.keycode=code
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)

func options():
	for n in 8:
		if game.panel._responses: break
		key(KEY_E)
	check(game.panel._responses,"options")

func click(idx:int):
	var pos:Vector2=game.panel._choices[idx].get_global_rect().get_center()
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=pos
		ev.global_position=pos
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		root.push_input(ev,true)

func capture(name:String):
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var out:=ProjectSettings.globalize_path("res://../build/visitor-stage/").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	var path:=out.path_join(name+".png")
	check(root.get_texture().get_image().save_png(path)==OK,name)

func required_pickup(refund:bool)->void:
	setup(4)
	var s=game.s
	s.flow.modern=true
	s.flow.stage="trading"
	s.flow.rank=1
	if refund:
		var row:Dictionary=s.market.locked(s,s.market.orders.test)[0]
		s.inv.remove(row.id)
	var cash:int=s.day.cash
	var has:int=s.inv.count_kind("cloth")
	key(KEY_E)
	game.step(.44)
	key(KEY_SPACE)
	options()
	check(not game.panel.shortcuts.has(KEY_SPACE),"pickup is not skippable")
	key(KEY_SPACE)
	game.command("dismiss")
	game.command("reject")
	check(s.market.orders.has("test") and s.day.cash==cash and s.inv.count_kind("cloth")==has,"skip cannot commit pickup or refund")
	await capture("refund-required" if refund else "pickup-required")
	key(KEY_1)
	game.command("collect_order")
	check(game.panel.arg.begins_with("pickup:") and s.market.orders.has("test") and s.day.cash==cash,"opening a draft is free")
	var cmd:="order_decline/test" if refund else "order_submit/test"
	for item in s.market.locked(s,s.market.orders.test): game.command("order_item/"+item.id)
	var draft:Dictionary=game.panel.get_meta("order_items").duplicate(true)
	key(KEY_TAB)
	check(game.panel.page=="pack" and s.trade.serving and s.day.cash==cash,"checking inventory during pickup")
	key(KEY_TAB)
	check(game.panel.page=="market" and game.panel.arg.begins_with("pickup:") and game.panel.get_meta("order_items")==draft,"return to exact pickup draft")
	if refund:
		game.command("order_submit/test")
		check(s.market.orders.has("test") and s.day.cash==cash,"partial draft cannot collect")
	game.command(cmd)
	game.command(cmd)
	check(not s.market.orders.has("test") and s.day.cash==cash+(-3 if refund else 11),"only deliberate resolution pays once")
	game.queue_free()
	await process_frame

func worker_offer() -> void:
	setup(3)
	game.s.flow.modern=true
	game.s.flow.stage="trading"
	game.s.flow.rank=2
	game.s.trade.event_driven=true
	game.s.inv.add("meal","bag",65,"柜里的口粮")
	# 此处专测回访的鼠标选择，初见与回访日由 trade_019 连续跑过。
	var trade=game.s.trade
	trade._remember({"id":"dockworker","kind":"meal","greeted":true,"heard":true},1)
	for i in trade.queue.size():
		if trade.queue[i].id=="dockworker": trade.queue[i]=trade._worker_visit(3,{})
	key(KEY_E)
	key(KEY_SPACE)
	game.step(1.95)
	key(KEY_E)
	game.step(.44)
	options()
	check(game.s.trade.current().get("id")=="dockworker" and "worker_order" not in game.panel._active_answers.actions,"wait for worker story")
	click(0)
	options()
	check(game.s.trade.worker_heard and game.panel._active_answers.actions[2]=="worker_order","hearing the story opens next-day commission")
	click(2)
	check(game.s.market.orders.has("worker") and game.s.market.orders.worker.due==4,"accept meal order once")
	game.queue_free()
	await process_frame

func run():
	await worker_offer()
	await required_pickup(false)
	await required_pickup(true)
	setup(1,0.)
	key(KEY_E)
	speaker("zero wait")
	game.step(.4)
	var shop=game.world.closeup
	check(shop.visitor.last_phase=="idle" and shop.held_kind=="water","preview")
	await capture("tao")
	game.command("pause")
	key(KEY_ESCAPE)
	speaker("resume")
	game.command("more")
	for i in 40: game.step(1./60.)
	check(shop.visitor.last_phase=="idle" and shop.caster.last_phase=="idle","standing only")
	game.command("goods")
	var id: String=game.s.inv.owned().filter(func(i):return i.kind=="water")[0].id
	game.command("bid/"+id)
	game.command("reserve/"+id)
	game.command("sell/"+id)
	check(game.s.day.cash==68 and not shop.item.visible,"atomic sale")
	for i in 14: game.step(1./60.)
	check(shop.departing() and shop.visitor.last_phase=="walk" and shop.caster.last_phase=="idle","no handoff pose")
	await capture("depart")
	for i in 32: game.step(1./60.)
	check(not shop.item.visible and game.s.day.cash==68 and not game.audio._last.has("register"),"no replay or till effect")
	await capture("idle-counter")
	game.queue_free()
	await process_frame
	setup(3)
	key(KEY_E)
	key(KEY_SPACE)
	game.step(1.95)
	check(game.world.closeup._person=="dockworker" and not game.world.closeup.between_guests(),"large frame carries over")
	key(KEY_E)
	check(game.s.trade.current().id=="dockworker","worker arrives")
	speaker("worker")
	await capture("worker")
	game.step(.44)
	options()
	await capture("worker_opts")
	click(0)
	check(game.panel.page=="more","mouse follow")
	options()
	key(KEY_2)
	check(game.panel.page=="goods","worker goods")
	key(KEY_ESCAPE)
	check(game.panel.page in ["dialog","more"],"escape")
	speaker("goods back")
	options()
	click(2)
	check(not game.panel.visible and game.s.trade.current().get("id","")!="dockworker","skip once")
	key(KEY_E)
	speaker("same frame after skip")
	game.world.closeup.update_stage(game.world,0.,false)
	game.show_page("dialog")
	speaker("restore view")
	game.queue_free()
	await process_frame
	setup(6)
	key(KEY_E)
	options()
	key(KEY_C)
	check(game.panel.visible and not game.s.trade.closing,"看客人不能让队伍离开")
	game.command("close_early")
	check(game.panel.visible and not game.s.trade.closing,"旧输入也不能打烊")
	# 预约者在打烊后仍须接待。门边落牌的实际操作另走 last_bottle_019。
	check(game.s.trade.early_close(game.s.day)=="","门牌翻面后有专程来客")
	game.panel.clear()
	game._next_guest()
	game._sync()
	check(game.s.trade.closing and not game.panel.visible,"close then wait")
	game.step(2.)
	key(KEY_E)
	check(game.s.trade.current().important,"required")
	speaker("required")
	game.step(.44)
	key(KEY_C)
	key(KEY_SPACE)
	check(game.panel.page=="dialog","cannot dismiss")
	options()
	key(KEY_1)
	check(game.panel.page=="more","listen")
	options()
	await capture("notice")
	click(0)
	check(game.s.day.shop=="closed" and game.s.day.hour==8,"closed after important")
	game.queue_free()
	await process_frame
	setup(4)
	key(KEY_E)
	speaker("pickup")
	game.step(.44)
	options()
	await capture("pickup")
	key(KEY_1)
	check(game.s.day.cash==71 and game.s.market.orders.is_empty() and game.s.inv.count_kind("cloth")==0,"collect exactly once")
	key(KEY_E)
	speaker("same frame after pickup")
	check(game.s.day.cash==71 and not game.s.inv.count_kind("cloth"),"no repeat delivery")
	game.queue_free()
	await process_frame
	await create_timer(.4).timeout
	print("Guest input: %d passed, %d failed"%[passed,failed])
	quit(int(failed>0))
