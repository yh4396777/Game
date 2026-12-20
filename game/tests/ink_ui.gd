extends SceneTree
## Disposable real menus, interruptible wet ink and physical workshop.
## Use -- --shots for static views, or --fixed-fps 30 --write-movie ... -- --reel.
const Main=preload("res://main.gd")
const T=preload("res://ui/theme.gd")
var game
var p
var errors:=0
var checks:=0
var shots:=false
var dir:=""

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,why:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(why)

func key(code:Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	for down in [true,false]:
		event.pressed=down
		root.push_input(event,true)

func click(action:String) -> void:
	for b in p._choices:
		if b.get_meta("intent","")==action and not b.disabled:
			var event:=InputEventMouseButton.new()
			event.position=b.get_global_rect().get_center()
			event.global_position=event.position
			event.button_index=MOUSE_BUTTON_LEFT
			for down in [true,false]:
				event.pressed=down
				root.push_input(event,true)
			return
	check(false,"missing "+action)

func frame(label:String) -> void:
	if not shots: return
	await RenderingServer.frame_post_draw
	var file:=label+("-150" if T.large else "-100")+".png"
	check(root.get_texture().get_image().save_png(dir.path_join(file))==OK,label)

func inspect(label:String) -> void:
	var leak:=preload("res://tests/visible_copy.gd").leak(p)
	check(leak.is_empty(),label+" 暴露内部编号 "+leak)
	if shots:
		for i in 4: await process_frame
		await frame(label)
	var targets: Array[Rect2]=[]
	if not p.card: return
	for node in p.card.get_children():
		if node is Button or node is Label:
			var r:Rect2=node.get_rect()
			check(r.end.x<=p.card.size.x+2. and r.end.y<=p.card.size.y+2.,label+" bounds "+node.text+" "+str(r))
			if node is Button:
				for target in targets: check(not target.intersects(r),label+" duplicate hit "+node.text)
				targets.append(r)

func play_frames(n:int) -> void:
	for i in n:
		game.step(1./30.)
		await process_frame

func reel() -> void:
	var s=game.s
	p.instant=true
	s.level=1
	s.day.day=15
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.feet=Vector2(524,615)
	game._sync(true)
	await play_frames(16)
	game.interact("till")
	await play_frames(25)
	click("market/counter")
	await play_frames(35)
	click("market/freight")
	await frame("wet-01")
	await play_frames(3)
	await frame("wet-02")
	await play_frames(14)
	await frame("wet-03")
	await play_frames(32)
	key(KEY_ESCAPE)
	await play_frames(18)
	key(KEY_ESCAPE)
	await play_frames(15)
	game.command("open")
	await play_frames(61)
	game.interact("till")
	await play_frames(38)
	key(KEY_E)
	await play_frames(34)
	key(KEY_2)
	await play_frames(47)
	var amount:int=s.day.cash
	var bottles:int=s.inv.count_kind("water")
	key(KEY_2)
	await play_frames(60)
	key(KEY_3)
	await play_frames(44)
	check(p.page=="market" and p.arg=="tao","second meal")
	key(KEY_ESCAPE)
	await play_frames(20)
	check(p.page=="talk" and s.market.orders.is_empty() and s.day.cash==amount,"cancel booking")
	key(KEY_ESCAPE)
	await play_frames(15)
	key(KEY_ESCAPE)
	await play_frames(16)
	key(KEY_1)
	await play_frames(34)
	check(p.page=="bid","direct water")
	if p.page=="bid":
		for b in p._choices:
			if b.get_meta("intent","")=="reserve/"+p.arg:
				click("reserve/"+p.arg)
				await play_frames(34)
				break
		click("sell/"+p.arg)
	await play_frames(46)
	check(s.day.cash>amount and s.inv.count_kind("water")==bottles-1,"sell one bottle")

func menus() -> void:
	var s=game.s
	var other:=CanvasLayer.new()
	game.add_child(other)
	var fresh:=Button.new()
	other.add_child(fresh)
	check(fresh.get_theme_font("font")==T.FONT and fresh.get_theme_color("font_color")==T.PAPER and fresh.get_theme_font_size("font_size")==22,"new UI inherits project theme")
	game.show_title()
	key(KEY_DOWN)
	key(KEY_ENTER)
	await inspect("settings")
	key(KEY_ENTER)
	check(p.page=="access","keyboard opens access")
	click("option/large")
	check(T.large and p._choices[0].has_focus(),"focus survives resize")
	check(fresh.get_theme_font_size("font_size")==33 and fresh.get_theme_stylebox("focus") is StyleBoxLine,"large text and focus across layers")
	other.queue_free()
	await inspect("access")
	key(KEY_ENTER)
	check(not p.large_type,"keyboard restores normal size")
	click("option/quiet_motion")
	check(p.card.modulate.a==1. and T.reduced,"no reveal when reduced")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(game.opening.visible and not p.visible,"back to title")
	key(KEY_ENTER)
	click("help")
	check(p.page=="help" and not game.paused,"title help does not pause game")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(game.opening.visible and not p.visible and not game.paused,"back from title help")
	game._leave_title()
	s.level=2
	s.feet=Vector2(656,465)
	game._sync(true)
	game.step(.3)
	for large in [false,true]:
		game._apply_access({"large":large,"quiet_motion":true,"show_keys":not large,"ink":large})
		game.show_title()
		await inspect("title")
		game._leave_title()
		game.command("pause")
		check(p._choices.front().has_focus(),"fresh pause selects continue")
		await inspect("pause")
		click("sound")
		var slider:=root.gui_get_focus_owner() as HSlider
		if slider:
			key(KEY_RIGHT)
			check(is_equal_approx(game.audio.levels[0],.46),"slider right")
			key(KEY_LEFT)
			key(KEY_TAB)
			check(root.gui_get_focus_owner()!=slider,"slider tab")
		else: check(false,"volume has focus")
		await inspect("sound")
		key(KEY_ESCAPE)
		check(root.gui_get_focus_owner()!=null and root.gui_get_focus_owner().get_meta("intent","")=="sound","return to source")
		click("reset")
		check(p._choices.front().has_focus(),"safe reset")
		key(KEY_ESCAPE)
		key(KEY_ESCAPE)
		for id in ["open","time","save_error","slots","slot_read","slot_write","reset","help","license","end","supper","build","project","make","first_note","phone"]:
			var arg:String={"project":"waterworks","slot_write":"1","slot_read":"2","save_error":"这份存档的库存无法还原。已保留原档，请另选一个位置。"}.get(id,"")
			game.show_page(id,arg)
			await inspect(id)
		game.show_page("build","waterworks")
		click("place/waterworks")
		check(game.layout.visible and game.layout.confirm.disabled and game.layout.warning.text.begins_with("缺"),"preview missing parts")
		game.step(1./60.)
		check(is_equal_approx(game.world.stage.scale.x,1.) and game.world.stage.visible,"instant placement overview")
		await frame("missing")
		key(KEY_ENTER)
		check(game.layout.visible and not s.day.waterworks,"disabled shortcut")
		key(KEY_ESCAPE)
		game.step(1./60.)
		check(p.page=="build" and p._facility=="waterworks" and game.world.stage.scale.x>1.,"return to same plan and camera")
		for code in ["01","03","05"]:
			game.show_page("phone",code)
			await inspect("phone-"+code)
		for tab in ["parts","shop","case","trip","fit","strip"]:
			game.show_page("skills","bench:"+tab)
			await inspect("bench-"+tab)
		game.show_page("desk","stock")
		if not large:
			game.command("desk_do/buy:umbrella")
			game.command("desk_do/buy:cloth")
			game.command("desk/mail")
			game.command("desk_do/accept")
		game.command("sew")
		await inspect("sew")
		key(KEY_ESCAPE)
		if not s.bench.rack.is_empty():
			game.command("hands/"+s.bench.rack.keys()[0])
			await inspect("hands")
			key(KEY_F1)
			await inspect("hands-help")
			key(KEY_F1)
			key(KEY_ESCAPE)
		game.show_page("market","freight")
		check(p._wash.material.get_shader_parameter("still"),"reduced scene")
	for k in ["wood","wood","metal","screw","screw"]:
		check(s.inv.add(k,"bag",70,"")!="","material for deadline warning")
	s.day.hour=11
	game.command("place/waterworks")
	check(not game.layout.confirm.disabled and "营业" in game.layout.warning.text,"show lost hours before commitment")
	game.step(1./60.)
	await frame("closing")
	key(KEY_ESCAPE)
	check(s.day.hour==11 and not s.day.waterworks,"cancel before closing time")
	game._apply_access({})
	s.day.day=8
	var cash:int=s.day.cash
	for i in 10:
		game.show_page("market","counter")
		click("market/freight")
		check(p.arg=="freight","immediate click reached "+p.page+"/"+p.arg)
		if i==0:
			key(KEY_DOWN)
			var saved:String=root.gui_get_focus_owner().get_meta("intent","")
			key(KEY_ENTER)
			check(p.arg.begins_with("freight:") and root.gui_get_focus_owner()==p._choices.front(),"waybill safe focus")
			key(KEY_ENTER)
			check(p.arg=="freight" and root.gui_get_focus_owner().get_meta("intent","")==saved,"back to freight row")
		key(KEY_ESCAPE)
		check(p.page=="market" and p.arg.begins_with("counter"),"interruptible return "+p.page+"/"+p.arg)
		p.clear()
		await process_frame
	check(cash==s.day.cash,"preview never buys")
	await create_timer(.20).timeout
	check(not is_instance_valid(p._outgoing),"retired wash freed")

func run() -> void:
	shots=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	dir=ProjectSettings.globalize_path("res://../build/uiv3/"+str(root.size.x)).simplify_path()
	if shots: DirAccess.make_dir_recursive_absolute(dir)
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	p=game.panel
	if "--reel" in OS.get_cmdline_user_args(): await reel()
	else: await menus()
	game.queue_free()
	await process_frame
	print("Ink: %d checks, %d errors"%[checks,errors])
	quit(int(errors>0))
