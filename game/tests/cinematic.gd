extends SceneTree
## Real UI input on a disposable world. Run graphically with -- --shots.
const Main=preload("res://main.gd")
const Phone=preload("res://shop/terminal.gd")
const Bill=preload("res://shop/statement.gd")
var game
var failed:=0
var tested:=0
var shots:=false

func _initialize():
	run.call_deferred()

func check(ok:bool,why:String):
	tested+=1
	if not ok:
		failed+=1
		push_error("cinema: "+why)

func key(code:Key):
	var ev:=InputEventKey.new()
	ev.keycode=code
	for down in [true,false]:
		ev.pressed=down
		root.push_input(ev,true)

func click(pos:Vector2):
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=pos
		ev.global_position=pos
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		root.push_input(ev,true)

func shot(name:String):
	if not shots: return
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var out:=ProjectSettings.globalize_path("res://../build/cinematic/").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,name)
	print("FRAME ",name)

func run():
	shots=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots")
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	var p=game.panel
	p.instant=true
	p.quiet_motion=true
	var s=game.s
	s.level=1
	s.feet=Vector2(524,615)
	game._sync(true)
	game.step(.55)
	game.interact("till")
	await shot("open")
	game.command("phone")
	await shot("telephone")
	click(Vector2(1165,292))
	click(Vector2(650,742))
	check(p.page=="phone" and p.arg=="01","click through directory")
	await shot("order")
	key(KEY_ESCAPE)
	key(KEY_0)
	key(KEY_3)
	game._background(true)
	game._background(false)
	key(KEY_ENTER)
	check(p.page=="phone" and p.arg=="03","keyboard directory and resume")
	key(KEY_ESCAPE)
	key(KEY_0)
	key(KEY_1)
	key(KEY_ENTER)
	var before: int=s.day.cash
	click(Vector2(1246,526))
	check(s.day.cash==before-20,"water cash")
	check(Phone.purchase(s,"01","water",s.day.day)!="" and s.day.cash==before-20,"repeat listing")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(p.page=="open","hang up")
	var id: String=s.inv.add("beef","bag",35,"样品")
	for k in ["echo","flashlight","meal","screw","cigar","wire","clock","cell"]:
		s.inv.add(k,"bag",35,"样品")
	game.show_page("pack","bag")
	p.pack._selected=id
	await shot("bag")
	key(KEY_V)
	check(p.page=="inspect","inspect")
	await shot("inspect")
	key(KEY_R)
	check(p.page=="hold","reserve")
	if p.page=="hold":
		await shot("hold")
		click(p._choices[0].get_global_rect().get_center())
		check(p.page=="inspect" and s.trade.held_for(id)!="","reserve clicked")
		key(KEY_R)
		game.command("hold_for/free")
		check(s.trade.held_for(id)=="","release")
	key(KEY_ESCAPE)
	check(p.page=="pack","restore inventory")
	p.large_type=true
	game.show_page("pack","bag")
	await shot("large-bag")
	p.large_type=false
	game.show_page("open")
	game.command("open")
	for n in 120: game.step(1./60.)
	game.interact("till")
	game.step(.3)
	await shot("dialogue")
	for n in 4:
		if p._responses: break
		key(KEY_E)
	await shot("answers")
	game.command("goods")
	await shot("goods")
	var water: Dictionary=s.inv.owned().filter(func(i):return i.kind=="water")[0]
	game.command("bid/"+water.id)
	game.command("breakdown")
	await shot("receipt")
	game.command("dialog")
	for n in 4:
		if p._responses: break
		key(KEY_E)
	key(KEY_C)
	check(s.day.shop=="open" and p.page=="dialog" and p._responses,"看完现场回到原来的回答")
	# 旧日程的机位样本没有门边的营业牌。这里按正常队列送走这几位，不能靠旧热键跳过去。
	for visit in 16:
		if s.day.shop!="open": break
		if not p.visible:
			game.step(2.)
			game.interact("till")
		for n in 8:
			if p._responses: break
			key(KEY_E)
		if not s.trade.serving: break
		if s.trade.current().get("important",false):
			if p.page=="more": game.command("conclude")
			else: game.command("more")
		else: game.command("dismiss")
	check(s.day.shop=="closed","最后一位离店才打烊")
	game.command("confirm/18")
	game.command("depart")
	check(s.away(),"depart")
	s.level=2
	for n in [516,866,1294]:
		s.feet=Vector2(n,465)
		game._sync(true)
		for i in 16: game.step(.016)
		await shot("street"+str(n))
	s.harbor._arrive(s,"depot")
	s.level=1
	s.feet=Vector2(510,615)
	if s.run.patrols:
		var actor: Dictionary=s.run.patrols[0]
		actor.x=607.
		actor.floor=1
		actor.gone=false
		s.run.grace=0.
		game._sync(true)
		for i in 24: game.step(.016)
		await shot("before")
		var hp:int=s.run.health
		key(KEY_K)
		for i in 6: game.step(.016)
		check(s.run.flare>0 and s.run.health==hp-1,"pulse begins")
		await shot("pulse")
		game.step(.45)
		check(s.run.flare<=0,"pulse expires")
		await shot("after")
	s.finish(true)
	game._sync(true)
	game.show_page("settle")
	var balance: int=Bill.forecast(s).cash
	await shot("statement")
	game.command("settle")
	game.command("settle")
	check(s.day.day==2 and s.day.cash==balance,"forecast and double submit")
	game.queue_free()
	await process_frame
	print("Cinema: %d checks, %d failed"%[tested,failed])
	quit(int(failed>0))
