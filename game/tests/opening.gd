extends SceneTree
## Uses the real title and input chain, but a disposable session and isolated slots.
const Game = preload("res://main.gd")
const Store = preload("res://core/save_store.gd")
var game
var checks:=0
var errors:=0
var path:=""
var rendered:=false
var slot:=""

func _initialize() -> void:
	_flow.call_deferred()

func expect(ok: bool,what: String) -> void:
	checks+=1
	if not ok:
		push_error("序章 · "+what)
		errors+=1

func shot(id: String) -> void:
	preload("res://tests/visible_copy.gd").review(root,id,expect)
	if not rendered:return
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png(path.path_join(id+".png"))==OK,id)

func input(code: Key) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)

func tap(at: Vector2) -> void:
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=at
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		root.push_input(ev,true)

func walk(axis: int,steps: int) -> void:
	for i in steps:game.step(1./60,axis)

func approach(id:String,by_mouse:=false) -> bool:
	var w=game.world
	if not w.places.has(id):
		expect(false,"未出现 "+id)
		return false
	var point:float=w.places[id][0]
	for i in 420:
		var remaining:float=point-w.player.position.x
		if absf(remaining)<12: break
		walk(signi(int(remaining)),1)
	walk(0,30)
	expect(w.nearby()==id,"走近 "+id+" 实际 "+w.nearby())
	if by_mouse:
		var at:Vector2=w.pin(id)
		expect(w.at_pointer(at)==id,"命中 "+id)
		var guided:bool=game.s.flow.guiding(game.s) and id==preload("res://world/threshold.gd").guide(game.s)
		tap(w.stage.to_global(at))
		if not guided:
			expect(not game.panel.visible and w.goal=="","outside sales area requires E")
			input(KEY_E)
	else: input(KEY_E)
	for i in 200:
		game.step(1./60.)
		if w.goal=="": break
	return true

func _has_help(word:String)->bool:
	for child in game.panel.card.get_children():
		if (child is Label or child is Button) and word in child.text: return true
	return false

func _flow() -> void:
	rendered=DisplayServer.get_name()!="headless"
	path=ProjectSettings.globalize_path("res://../build/opening/"+str(root.size.x)).simplify_path()
	if rendered:DirAccess.make_dir_recursive_absolute(path)
	game=Game.new()
	slot="qa_title_%d_%d_"%[OS.get_process_id(),Time.get_ticks_usec()]
	game.sandbox=true
	game.saves=Store.new(slot)
	root.add_child(game)
	game.set_process(false)
	game.show_title()
	await process_frame
	game.step(65)
	expect(game.opening.visible and not game.world.visible and game.s.day.hour==7 and game.saves.sequence==0,"title freezes clock without saving")
	await shot("01-title")
	input(KEY_DOWN)
	input(KEY_ENTER)
	expect(game.panel.page=="settings","keyboard enters settings")
	await shot("02-settings")
	game.command("access")
	game.command("option/instant")
	input(KEY_ESCAPE)
	input(KEY_ESCAPE)
	expect(game.opening.visible and game.panel.instant and not game.panel.visible,"preferences stay and return to title")
	expect(game.opening._buttons[game.opening._selection].accessibility_name=="设置","title restores source row")
	input(KEY_UP)
	input(KEY_ENTER)
	expect(game.film.visible and game.opening.visible and game.saves.sequence==0,"选择新故事先看片头，不落新档")
	game.step(1.46)
	await shot("02a-ash")
	game.step(5.24)
	await shot("02b-window")
	expect(game.saves.sequence==0 and game.film.visible,"看旧画不代拿手机或存档")
	input(KEY_ESCAPE)
	walk(0,55)
	var s=game.s
	expect(not game.opening.visible and s.flow.stage=="intro" and s.level==2 and game.beam.visible,"first playable shot")
	expect(s.wearing_glasses() and s.day.cash==0 and s.trade.total==0 and s.inv.owned().is_empty(),"no legacy stock or customers")
	await shot("03-dawn")
	walk(0,125)
	input(KEY_F1)
	expect(game.panel.page=="help" and not _has_help("手机") and not _has_help("背包") and not _has_help("夜探"),"开场操作页只教眼下能用的按键")
	input(KEY_ESCAPE)
	approach("bedside",true)
	walk(0,95)
	expect(s.flow.flags.has("mobile") and not s.flow.pocket("bag"),"phone first")
	input(KEY_F1)
	expect(_has_help("手机") and not _has_help("背包") and not _has_help("日志"),"拿到手机只增加手机键")
	input(KEY_F1)
	await shot("04-phone")
	tap(game.hud.get_node("mobile").get_global_rect().get_center())
	expect(game.panel.page=="mobile","phone clicked")
	await process_frame
	tap(game.panel._choices.front().get_global_rect().get_center())
	expect(s.flow.flags.has("read_tip"),"message before bag")
	input(KEY_ESCAPE)
	input(KEY_ESCAPE)
	approach("closet_home",true)
	walk(0,105)
	expect(s.flow.flags.has("bag"),"bag from cupboard")
	input(KEY_F1)
	expect(_has_help("背包") and not _has_help("夜探"),"背上旧包才有背包操作页")
	input(KEY_ESCAPE)
	input(KEY_TAB)
	expect(game.panel.page=="pack" and game.panel.arg=="bag" and s.inv.limit()==25000,"equipment and real beginner bag")
	await shot("05-bag")
	input(KEY_TAB)
	input(KEY_S)
	walk(0,275)
	expect(s.level==1 and s.flow.stage=="intro","stairs do not trigger departure")
	await shot("06-stairs")
	approach("door",true)
	expect(s.away() and s.flow.stage=="walk" and s.wearing_glasses(),"E through the street door")
	await shot("07-street")
	approach("well")
	expect(s.flow.flags.has("lost") and not s.wearing_glasses(),"glasses lost only at well")
	walk(0,55)
	await shot("08-well")
	approach("stall",true)
	expect(game.panel.page=="stall_talk" and game.panel.arg=="" and not s.flow.flags.has("plan"),"先听摊主报价")
	input(KEY_1)
	expect(game.panel.page=="stall_talk" and game.panel.arg=="price" and s.day.hour==11,"问清水价的缘由")
	for stage in ["sailor","lan","crate"]:
		input(KEY_ENTER)
		expect(game.panel.arg==stage and not s.flow.flags.has("plan"),"问清黄桃与清运 "+stage)
	input(KEY_ENTER)
	expect(s.flow.flags.has("plan") and s.day.hour==13,"street conversation")
	await shot("09-plan")
	approach("opening_box")
	expect(game.panel.page=="pack" and game.panel.arg=="opening_box","opening box reached")
	await shot("10-crate")
	if game.panel.page=="pack":
		var pack=game.panel.pack
		input(KEY_E)
		input(KEY_E)
		pack._process(.5)
		var items:Array=s.inv.list_at("opening_box")
		expect(items.size()==8,"only the first day's eight items")
		if items.size()==8:
			pack._center_on(items.front().id)
			var pos:Vector2=pack._pointer
			var move:=InputEventMouseButton.new()
			move.position=pos
			move.button_index=MOUSE_BUTTON_LEFT
			move.pressed=true
			root.push_input(move,true)
			expect(pack._held==items.front().id,"start dragging a real item")
			game._background(true)
			game.step(40)
			game._background(false)
			move.pressed=false
			root.push_input(move,true)
			expect(game.panel.pack==pack and pack._held=="" and s.inv.list_at("opening_box").size()==8,"interrupted drag returns to its source")
		input(KEY_F)
	expect(s.flow.complete(s) and s.inv.list_at("opening_box").is_empty(),"take the eight real items")
	await shot("11-taken")
	input(KEY_ESCAPE)
	var items:Dictionary=s.inv.dump()
	expect(game.saves.save(game._snapshot()),"automatic save on street")
	game._has_resume=true
	game.show_title()
	game.step(600)
	await shot("12-continue")
	input(KEY_DOWN)
	input(KEY_ENTER)
	expect(game.panel.page=="reset" and game.panel._choices[0].has_focus(),"new requires explicit confirmation")
	input(KEY_ESCAPE)
	expect(game.opening.visible and game.s.inv.dump()==items and s.flow.stage=="walk","cancellation preserves cargo")
	input(KEY_ENTER)
	expect(game.panel.page=="pause" and not game.opening.visible and game.paused,"continue leaves trip paused")
	input(KEY_ESCAPE)
	approach("exit")
	expect(s.flow.stage=="setup" and not s.away() and s.inv.list_at("bag").size()==8,"exit retains cargo")
	await shot("13-return")
	input(KEY_P)
	expect(game.panel.page=="mobile","phone after return")
	input(KEY_ESCAPE)
	game.show_title()
	game._title_action("begin")
	expect(game.panel.page=="reset" and not game.film.visible,"有进度时先确认")
	game.command("new")
	game.step(1.)
	input(KEY_SPACE)
	expect(game.film.visible and game.film.paused,"空格暂停过场")
	input(KEY_ESCAPE)
	game.step(.4)
	expect(game.s.flow.stage=="intro" and not game.panel.visible and game.s.level==2 and not game.s.away(),"space cannot skip mandatory events")
	walk(0,100)
	approach("bedside")
	walk(0,90)
	expect(not game.panel.visible and game.s.flow.flags.has("mobile") and not game.s.flow.flags.has("bag"),"E at bedside")
	game.show_title()
	expect(not game._title_slots,"no manual restore entry")
	var resume=preload("res://core/session.gd").new()
	expect(resume.restore(game.saves.load_latest()) and resume.flow.stage=="walk" and resume.inv.dump()==items and not resume.wearing_glasses(),"autosave retains street state without duplicates")
	expect(resume.finish(true)=="" and resume.flow.stage=="setup" and resume.inv.list_at("opening_box").is_empty() and resume.inv.owned().size()==8,"reload cannot duplicate tutorial cargo")
	DirAccess.remove_absolute(game.saves.prefix+"1.json")
	game.queue_free()
	await process_frame
	await create_timer(.26).timeout
	print("Opening checks: %d passed, %d failed"%[checks-errors,errors])
	quit(int(errors>0))
