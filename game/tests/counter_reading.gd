extends SceneTree
## Isolated real dialogue and checkout. Add -- --shots to capture the game viewport.
const Main=preload("res://main.gd")
var game
var p
var s
var checks:=0
var failures:=0

func _initialize():
	run.call_deferred()

func check(ok: bool, case: String):
	checks+=1
	if not ok:
		failures+=1
		push_error("Reading: "+case)

func key(code: Key):
	var e:=InputEventKey.new()
	e.keycode=code
	for down in [true,false]:
		e.pressed=down
		root.push_input(e,true)

func mouse(at: Vector2, button:=MOUSE_BUTTON_LEFT):
	var e:=InputEventMouseButton.new()
	e.button_index=button
	e.position=at
	e.global_position=at
	for down in [true,false]:
		e.pressed=down
		root.push_input(e,true)

func choose(i: int):
	if i>=p._choices.size():
		check(false,"Missing row "+str(i))
		return
	mouse(p._choices[i].get_global_rect().get_center())

func has_line(fragment: String) -> bool:
	for label in p.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and fragment in label.text.replace("\n",""): return true
	return false

func shot(name: String):
	var leak:=preload("res://tests/visible_copy.gd").leak(p)
	check(leak.is_empty(),name+" 暴露内部编号 "+leak)
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var out:=ProjectSettings.globalize_path("res://../build/counter-v3/").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	var tag: String="-large" if p.large_type else ""
	check(root.get_texture().get_image().save_png(out.path_join(name+tag+".png"))==OK,name)
	print("FRAME ",name,tag)

func begin(day: int,large: bool):
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	s=game.s
	p=game.panel
	p.instant=true
	p.quiet_motion=true
	p.large_type=large
	p.show_keys=not large
	p.deep_ink=large
	p.speaker=large
	s.level=1
	s.feet=Vector2(524,615)
	s.day.day=day
	s.market.flags.lid=large
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	game._sync(true)
	game.step(.55)
	game.interact("till")
	game.command("open")
	game.step(1.95)
	game.interact("till")
	game.step(.45)
	check(s.trade.current().get("id","")=="tao","Tao at the counter")

func run():
	begin(1,false)
	key(KEY_2)
	key(KEY_2)
	check(p.page=="talk" and p._choices.size()==2 and not p.shortcuts.has(KEY_3),"no early booking")
	key(KEY_1)
	key(KEY_1)
	game.command("breakdown")
	check(has_line("60 → 68") and has_line("2 → 1") and not has_line("没水喝"),"actual balance and free stock")
	await shot("first-sale")
	game.command("breakdown")
	var bottle: String=p.arg
	choose(p._choices.size()-1)
	check(p.page=="reserve" and s.day.cash==60 and p._choices[0].has_focus(),"protected stock")
	await shot("protected")
	choose(p._choices.size()-1)
	game.command("sell/"+bottle)
	check(s.day.cash==68 and s.inv.count_kind("water")==1 and not p.visible,"exactly one payment")
	while s.day.shop=="open": s.trade.dismiss(s.day)
	s.day.day=4
	s.day.hour=7
	s.day.shop="fresh"
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	game.command("open")
	game.step(2.0)
	game.interact("till")
	game.step(.45)
	check(p._history.is_empty() and p._said=="" and has_line("你说照常开"),"actual return visit with fresh history")
	await shot("revisit")
	game.queue_free()
	await process_frame
	for large in [false,true]:
		begin(15,large)
		await shot("short")
		key(KEY_E)
		await shot("answers")
		check(p._choices.size()==4 and has_line("盒盖") == large,"use only inspected clues")
		key(KEY_UP)
		check(p._choices[3].has_focus() and p._choices[3].get_global_rect().end.y<=852,"follow fourth reply")
		key(KEY_DOWN)
		check(p._choices[0].has_focus(),"restore first reply")
		var pointer:=InputEventMouseMotion.new()
		pointer.position=p._choices[2].get_global_rect().get_center()
		pointer.global_position=pointer.position
		pointer.relative=Vector2(0,10)
		root.push_input(pointer,true)
		check(p._choices[2].has_focus(),"moving mouse follows third reply")
		key(KEY_DOWN)
		check(p._choices[3].has_focus() and p._choices[2].get_theme_stylebox("hover") is StyleBoxEmpty,"keyboard leaves one visible reply")
		key(KEY_DOWN)
		choose(1)
		check(p.page=="more" and has_line("星期四")==large,"known and unknown text")
		await shot("follow")
		key(KEY_2)
		check(p.page=="talk" and p._choices.size()==3 and not p.shortcuts.has(KEY_4) and not p.shortcuts.has(KEY_SPACE),"only current keys")
		await shot("talk")
		var cash: int=s.day.cash
		var before: Dictionary=s.inv.dump()
		var zoom: float=game.world.zoom
		mouse(Vector2(1215,362),MOUSE_BUTTON_WHEEL_UP)
		await shot("history")
		key(KEY_3)
		key(KEY_4)
		game.command("reply/open")
		game.command("dismiss")
		check(p.page=="talk" and p._flow.reviewing and game.world.zoom==zoom and not s.market.flags.has("reply"),"history silent")
		key(KEY_ENTER)
		check(p.page=="talk" and not p._flow.reviewing and not s.market.flags.has("reply"),"confirm returns only")
		mouse(Vector2(1215,362),MOUSE_BUTTON_WHEEL_UP)
		mouse(p._flow._jump.get_global_rect().get_center())
		check(p.page=="talk" and not p._flow.reviewing and not s.market.flags.has("reply"),"mouse returns only")
		choose(2)
		check(p.page=="market" and p.arg=="tao" and s.day.cash==cash and s.market.orders.is_empty(),"read-only booking")
		await shot("booking")
		key(KEY_ESCAPE)
		check(p.page=="talk" and p._choices[2].has_focus() and before==s.inv.dump() and s.day.cash==cash,"cancel restores row")
		game.command("pause")
		p.large_type=not large
		key(KEY_ESCAPE)
		check(p.page=="talk" and p._choices[2].has_focus(),"pause and reflow")
		p.large_type=large
		key(KEY_3)
		game.command("deal/accept:tao")
		var paid: int=s.day.cash
		game.command("deal/accept:tao")
		check(p.page=="dialog" and s.market.orders.size()==1 and cash<paid and s.day.cash==paid and before==s.inv.dump(),"one booking, no inventory movement")
		key(KEY_2)
		key(KEY_2)
		check(p.page=="talk" and p._choices.size()==2 and not p.shortcuts.has(KEY_3),"no stale reservation")
		key(KEY_1)
		game.command("reply/night")
		check(p.page=="dialog" and s.market.flags.get("reply","")=="open","one spoken reply")
		check(s.trade._tao(s.market.flags).line=="你说照常开，我就照常来了。","next visit")
		key(KEY_1)
		check(p.page=="bid" and p.direct_sale,"direct quote")
		await shot("quote")
		game.command("breakdown")
		await shot("receipt")
		game.command("goods")
		await shot("goods")
		choose(1)
		key(KEY_ESCAPE)
		check(p.page=="goods" and p._choices[1].has_focus(),"selected goods")
		key(KEY_ESCAPE)
		check(p.page=="dialog" and p._responses,"exit goods")
		s.inv.remove(s.inv.owned().filter(func(item): return item.kind=="water")[0].id)
		key(KEY_1)
		check(has_line("没水喝") and p._choices[0].has_focus(),"actual last water")
		await shot("last")
		key(KEY_ESCAPE)
		key(KEY_2)
		await shot("reply")
		stress()
		await shot("story")
		for i in p._flow._chunks.size()+1:
			if not p._flow.reading: break
			key(KEY_ENTER)
		check(not p._flow.reading,"读完全部台词才出现回答")
		await shot("choices")
		for i in 6: key(KEY_DOWN)
		check(p._choices[6].has_focus() and p._choices[6].get_global_rect().end.y<=813 and not p.shortcuts.has(KEY_5),"seven choices")
		await shot("seventh")
		game.queue_free()
		await process_frame
	await create_timer(.25).timeout
	print("Reading %d checks, %d failed"%[checks,failures])
	quit(int(failures>0))

func stress():
	# Stress data exists only here, never in the player menu.
	var past: Array=p._history.duplicate()
	p.clear()
	p.page="talk"
	p.show()
	p._area(0,0,1600,900)
	p._remembered.clear()
	p._preferred.clear()
	p._answers("老梁说，风从南堤来的时候，港口的旧钟总要慢一分。".repeat(18)+"你这儿明天开吗？",
		["我先去船坞问清楚，再到码头把煤油灯送回去。","老梁没给你留过别的信儿吗？再说说他最后一班船。","照常开。","晚上再说。","你等一会儿。","先喝水。","慢走。"],
		["back","back","back","back","back","back","back"],past)
	p._present("guest",Vector2(800,540),false)
