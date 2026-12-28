extends SceneTree
## Follow the real axis, stair and interaction inputs. No set-position between rooms.
const Game=preload("res://main.gd")
var g
var s
var failures:=0
var checks:=0
var clip:=""
var step:=0
var frames:=0

func film(hold:=false)->void:
	step+=1
	if step%2 and not hold: return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:=clip.path_join("district%04d.jpg"%frames)
	if root.get_texture().get_image().save_jpg(path,.98)!=OK: failures+=1
	frames+=1

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: return
	failures+=1
	push_error("%s  %s %s  %s  %s" % [label,s.harbor.area,s.feet,g.world.nearby(),g.panel.page])

func key(code:Key)->void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.keycode=code
	g._input(event)

func settle()->void:
	for i in 22:
		g.step(1./60.)
		if clip: await film()

func take(label:String)->void:
	if DisplayServer.get_name()=="headless": return
	for n in 6: await process_frame
	await RenderingServer.frame_post_draw
	if clip and label in ["walk-plan","walk-section","walk-cold"]:
		for n in 26: await film(true)
	var file:=OS.get_environment("APPDATA").path_join(label+".png")
	check(root.get_texture().get_image().save_png(file)==OK,"save "+label)

func cross(direction:int,to:String)->void:
	# 静步按实走距离推进，留足横穿一整段街道的时间。
	for i in 1200:
		g.step(1./60.,direction)
		if clip: await film()
		if s.harbor.area==to: break
	check(s.harbor.area==to,"physical crossing to "+to)
	for i in 7:
		g.step(1./60.,direction)
		if clip: await film()
	check(s.harbor.area==to,"held axis cannot bounce")
	await settle()

func floor_to(level:int)->void:
	key(KEY_W if level>s.level else KEY_S)
	for i in 1500:
		g.step(1./60.)
		if clip: await film()
		if not g.world.stair and s.level==level: break
	check(s.level==level,"stair "+str(level))

func move_to(id:String)->void:
	var pos:Array=g.world.places.get(id,[])
	if not pos:
		check(false,"missing "+id)
		return
	for i in 1200:
		if g.world.nearby()==id: break
		g.step(1./60.,signi(pos[0]-s.feet.x))
		if clip: await film()
	check(g.world.nearby()==id,"reach "+id)

func run()->void:
	if DisplayServer.get_name()!="headless" and "--reel" in OS.get_cmdline_user_args():
		clip=OS.get_environment("APPDATA").path_join("frames")
		DirAccess.make_dir_recursive_absolute(clip)
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	s=g.s
	s.day.day=4
	s.day.hour=18
	s.day.shop="closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	var h=s.harbor
	check(s.enter("walk_factory")=="","departure")
	var trip:int=s.records.trip
	g._sync(true)
	g.world.quiet=true
	await settle()
	check(h.area=="street" and h.next_gate(s)=="to_ferry","factory starts at shop door")
	for area in ["factory","office","club","depot","fringe","subway","scrapyard"]:
		check(not g.world.places.has("to_"+area),"no plaza destination "+area)
	await take("walk-street")
	key(KEY_M)
	check(g.panel.page=="night" and g.panel.arg=="factory","map tracks plan")
	await take("walk-plan")
	key(KEY_ESCAPE)
	await cross(1,"ferry")
	await take("walk-restaurant")
	check(not g.world.places.has("exit"),"must walk home from restaurant")
	await floor_to(0)
	await settle()
	key(KEY_M)
	g.command("routes/ferry")
	await take("walk-section")
	key(KEY_E)
	check(h.marked=="","clear route here")
	key(KEY_M)
	key(KEY_E)
	check(h.marked=="exit" and h.next_gate(s)!="","route back to shop")
	key(KEY_M)
	check(g.panel.arg=="street","home is on the street")
	g.command("routes/factory")
	key(KEY_E)
	check(h.marked=="factory" and h.area=="ferry","change route without travel")
	await move_to("cold")
	key(KEY_E)
	check(g.panel.page=="pack","open cold store locally")
	await take("walk-cold")
	key(KEY_ESCAPE)
	var cargo:Dictionary=s.inv.list_at("cold").front()
	check(s.inv.move(cargo.id,"bag")=="","carry object")
	await cross(-1,"depot")
	await take("walk-depot")
	check(h.next_gate(s)=="via_factory","next level is the industrial passage")
	await floor_to(0)
	await cross(1,"factory")
	check(s.records.trip==trip and s.inv.items[cargo.id].loc=="bag","one trip, same bag")
	await settle()
	await take("walk-factory")
	clip=""
	await floor_to(1)
	await settle()
	await take("walk-lathe")
	await floor_to(0)
	await move_to("via_subway")
	check(not h.unlatched.has("rail"),"sealed rail requires deliberate action")
	key(KEY_E)
	check(h.area=="subway" and h.unlatched.has("rail"),"lift rail bolt")
	await floor_to(1)
	await cross(-1,"street")
	check(g.world.places.has("to_subway"),"storm drain is now open")
	await move_to("exit")
	key(KEY_E)
	check(not s.away() and s.day.raid=="returned" and s.inv.items[cargo.id].loc=="bag","return with goods")
	check(s.enter("walk_ferry")!="","one trip per day")
	g.queue_free()
	await create_timer(.35).timeout
	print("Route walk ",checks," checks, ",failures," failures")
	quit(int(failures!=0))
