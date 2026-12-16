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
	walk(0,55)
	expect(not game.opening.visible and game.prologue.current=="book" and game.s.level==3 and game.beam.visible,"first playable shot")
	await shot("03-dawn")
	walk(1,41)
	walk(0,29)
	expect(game.world.nearby()=="book" and game.prologue.action.text.contains("翻开"),"walk to desk")
	await shot("04-desk")
	input(KEY_E)
	expect(game.panel.page=="first_note","first page at desk")
	await shot("05-note")
	input(KEY_E)
	game.step(.1)
	expect(game.prologue.current=="bag","bag prompted after note")
	await shot("06-light")
	input(KEY_B)
	expect(game.panel.page=="pack" and game.s.inv.count_kind("flashlight")==1,"real inventory")
	await shot("07-bag")
	input(KEY_B)
	game.step(.1)
	expect(game.prologue.current=="stairs","stairs after returning from bag")
	input(KEY_S)
	walk(0,150)
	expect(game.s.level==2 and game.prologue.current=="stairs","workshop landing")
	await shot("08-stairs")
	tap(game.prologue.action.get_global_rect().get_center())
	walk(0,160)
	expect(game.s.level==1 and game.prologue.current=="till","mouse to store")
	await shot("09-store")
	tap(game.prologue.action.get_global_rect().get_center())
	walk(0,235)
	expect(game.panel.page=="open","request walks to till")
	await shot("10-flip")
	game.command("open")
	walk(0,98)
	expect(game.s.trade.current().id=="tao" and game.prologue.current=="till","real guest")
	await shot("11-welcome")
	input(KEY_E)
	expect(game.panel.page=="dialog" and not game.prologue.active(game.s) and game.s.trade.serving,"handoff to shop")
	await shot("12-tao")
	var items:Dictionary=game.s.inv.dump()
	expect(game.s.day.cash==60 and game.s.inv.count_kind("water")==2,"no forced trade")
	game._has_resume=true
	game.show_title()
	game.step(600)
	await shot("13-continue")
	input(KEY_DOWN)
	input(KEY_ENTER)
	expect(game.panel.page=="reset" and game.panel._choices[0].has_focus(),"new requires explicit confirmation")
	input(KEY_ESCAPE)
	expect(game.opening.visible and game.s.inv.dump()==items and game.s.trade.serving,"cancellation preserves inventory")
	input(KEY_ENTER)
	expect(game.panel.page=="dialog" and not game.prologue.visible and not game.opening.visible,"continue does not replay")
	game.show_title()
	game.command("new")
	game.step(1.)
	input(KEY_SPACE)
	game.step(.4)
	expect(not game.prologue.active(game.s) and not game.panel.visible and game.s.level==3 and game.s.day.hour==7,"skip leaves control and time unchanged")
	game.show_title()
	game.command("new")
	game.step(.8)
	tap(game.prologue.action.get_global_rect().get_center())
	walk(0,100)
	expect(game.panel.page=="first_note","mouse walk and use")
	game.command("back")
	expect(game.saves.manual_save(2,game._snapshot()),"manual during intro")
	game.show_title()
	game._title_action("load_menu")
	expect(game.panel.page=="load_menu" and game.panel._choices.size()==3,"load only")
	game._restore_slot(2)
	game.step(.1)
	expect(game.prologue.current=="bag" and game.s.level==3,"resumes the saved milestone")
	if FileAccess.file_exists(game.saves._manual_path(2)): DirAccess.remove_absolute(game.saves._manual_path(2))
	game.queue_free()
	await process_frame
	await create_timer(.26).timeout
	print("Opening checks: %d passed, %d failed"%[checks-errors,errors])
	quit(int(errors>0))
