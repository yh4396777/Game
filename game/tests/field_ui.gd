extends SceneTree
## V3 inventory, field timer and logbook. The test session never writes a player slot.
const Main=preload("res://main.gd")
const Journal=preload("res://ui/journal.gd")
var game
var failed:=0
var count:=0
var shots:=false
var suffix:=""

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,expected: String) -> void:
	count+=1
	if value: return
	failed+=1
	push_error("Field UI · "+expected)

func key(code: Key) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	for down in [true,false]:
		ev.pressed=down
		root.push_input(ev,true)

func click(point: Vector2) -> void:
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.global_position=point
		event.pressed=down
		root.push_input(event,true)

func frame(label:String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	var leak:=preload("res://tests/visible_copy.gd").leak(game.panel)
	check(leak.is_empty(),label+" 暴露内部编号 "+leak)
	if not shots: return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var dir:=OS.get_environment("FOG_TRAIL_SHOTS")
	if dir=="": dir=ProjectSettings.globalize_path("res://../build/v3-field").simplify_path()
	DirAccess.make_dir_recursive_absolute(dir)
	check(root.get_texture().get_image().save_png(dir.path_join(label+suffix+".png"))==OK,label)

func run() -> void:
	shots=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	for large in [false,true]:
		suffix="-large" if large else "-normal"
		game._apply_access({"large":large,"ink":large,"quiet_motion":true})
		await review()
	game.queue_free()
	await create_timer(.33).timeout
	print("Field UI · %d checks · %d failures" % [count,failed])
	quit(1 if failed else 0)

func review() -> void:
	var p=game.panel
	p.clear()
	var s=game.Session.new()
	s.start(2)
	game.s=s
	p.s=s
	game.world.s=s
	game.hud.s=s
	game._sync(true)
	game.step(.2)
	var inv=s.inv
	var food:String=inv.add("beef","bag",35,"雾港码头")
	for k in ["echo","meal","screw","cigar","wire","clock","cell","wood","raw","water"]:
		inv.add(k,"bag",35,"雾港码头")
	inv.extra_slots=2
	game.show_page("pack","bag")
	p.pack._selected=food
	await frame("bag")
	key(KEY_V)
	check(p.page=="inspect","V inspects selected item")
	await frame("inspect")
	key(KEY_ESCAPE)
	check(p.page=="pack" and p.pack._selected==food,"restore selected item")
	await process_frame
	p.pack._position_inspect(food)
	click(p.pack._inspect.get_center())
	check(p.page=="inspect","pointer inspects selected item")
	key(KEY_ESCAPE)
	check(p.page=="pack" and p.pack._selected==food,"restore after pointer inspection")
	inv.built=true
	inv.store_pages=2
	var bottle:String=inv.add("water","store",80,"补给船")
	game.show_page("pack","store")
	var pack=p.pack
	pack._selected=bottle
	key(KEY_ENTER)
	key(KEY_R)
	key(KEY_PAGEDOWN)
	check(pack._page==1 and pack._held==bottle,"turn page during preview")
	key(KEY_ESCAPE)
	check(pack._page==0 and pack._held=="" and pack._selected==bottle,"cancel restores source")
	var mass:int=inv.grams_of(inv.items[bottle])
	var old_food:int=inv._catalog.beef.grams
	inv._catalog.beef.grams+=inv.limit()+1-inv.weight()-mass
	pack._pick(bottle)
	pack._pointer=pack._grids.bag.area.position+Vector2(7.5,4.5)*pack.CELL
	check(pack._placement_error("bag",Vector2i(7,4))=="超出 1 克","exact 1g excess")
	await frame("limit")
	pack.cancel_move()
	inv._catalog.beef.grams=old_food
	pack._pick(bottle)
	pack._pointer=pack._grids.bag.area.position+Vector2(.5,.5)*pack.CELL
	pack.queue_redraw()
	await frame("exchange")
	# Water takes one cell. Leave room for the vertical torch, then block
	# the horizontal can's second cell to make the next swap impossible.
	check(inv.add("screw","store",35,"码头")!="","occupy adjacent return cell")
	check(inv.swap(bottle,food,pack._rot,false)!="","second item cannot fit at the original anchor")
	pack._pointer=pack._grids.bag.area.position+Vector2(1.5,.5)*pack.CELL
	pack.queue_redraw()
	await frame("conflict")
	if shots: check(pack._exchange.is_empty() and not pack._valid_drop,"conflict cannot swap")
	pack.cancel_move()
	key(KEY_ESCAPE)
	s.market.flags.lid=true
	s.broadcast=true
	s.tao=true
	s.harbor.driver_found=true
	s.harbor.ledger_read=true
	s.day.record("港务台")
	game.show_page("journal")
	var book
	for child in p.card.get_children():
		if child is Journal: book=child
	check(book!=null and book.locate.visible,"log opens on known place")
	await frame("journal")
	var before:Dictionary=s.dump().duplicate(true)
	click(book.locate.get_global_rect().get_center())
	check(book.on_map,"mouse opens read-only map")
	await frame("known")
	key(KEY_ESCAPE)
	check(p.page=="journal" and not book.on_map,"escape returns to current fact")
	click(book.floors.get_global_rect().get_center())
	check(is_instance_valid(book.chart),"floor plan")
	key(KEY_RIGHT)
	await frame("chart")
	key(KEY_ESCAPE)
	check(p.page=="journal" and not book.chart and book.floors.has_focus(),"chart returns focus")
	check(before==s.dump(),"reading cannot change game state")
	p.clear()
	s.day.day=9
	inv.add("star_tide","bag",88,"南堤旧磅房")
	inv.add("wax","bag",52,"杂货铺")
	game.show_page("gear","legacy")
	await frame("gear")
	p.clear()
	game.layout.begin("waterworks")
	game.layout.cycle(-1)
	for i in 40: game.step(.0167)
	check(game.layout.confirm.disabled,"blocked approach")
	await frame("placement")
	game.layout.end()
	var loops:int=s.echo_left()
	game.show_page("echo")
	var reel=p.get_child(0)
	reel.latched=true
	reel.direction=1
	reel._process(.42)
	reel._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not reel.dragging and not reel.latched and s.echo_left()==loops,"echo preview interrupted")
	await frame("echo")
	p.clear()
	s.day.hour=18
	s.day.raid="fresh"
	game.show_page("night")
	key(KEY_8)
	check(p.arg=="fringe" and not s.away(),"select a destination")
	await frame("routes")
	key(KEY_B)
	var echo: String=s.carried("echo").id
	p.pack._selected=echo
	key(KEY_E)
	check(p.page=="echo","open recorder from inventory")
	key(KEY_R)
	check(p.page=="pack" and p.pack._selected==echo,"recorder returns to selected item")
	key(KEY_ESCAPE)
	check(p.page=="routes" and p.arg=="fringe","inventory returns to destination")
	key(KEY_E)
	check(s.away() and s.harbor.marked=="fringe","depart on E")
	game.show_page("radio")
	var remain:float=s.run.remaining
	game.step(.8)
	check(s.run.remaining<remain,"tuning consumes time")
	await frame("radio")
	game.show_page("pack","bag")
	remain=s.run.remaining
	game.step(.8)
	check(s.run.remaining==remain,"inventory pauses raid")
	await frame("night-bag")
	p.clear()
	s.run.remaining=58.5
	game.step(.1)
	await frame("watch")
	var motion:=InputEventMouseMotion.new()
	motion.position=game.hud._watch_center()
	motion.global_position=motion.position
	root.push_input(motion,true)
	game.hud.refresh(false)
	check(game.hud._read_watch and "0:59" in game.hud.accessibility_name,"指向旧怀表才展开时间")
	await frame("watch-read")
	motion.position=Vector2(946,514)
	motion.global_position=motion.position
	root.push_input(motion,true)
	game.hud.refresh(false)
	check(not game.hud._read_watch,"移开后收回时间")
