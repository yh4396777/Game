extends SceneTree
const Session=preload("res://core/session.gd")
const Display=preload("res://shop/window_display.gd")
const Editor=preload("res://ui/window_display.gd")
const Lens=preload("res://shop/window_optics.gd")
const T=preload("res://ui/theme.gd")
class TestPanel extends Control:
	signal command(id:String)
	var s
	var sound
var checks:=0
var failures:=0
var saves:=0
var backs:=0

func check(test:bool,label:String)->void:
	checks+=1
	if not test:
		push_error(label)
		failures+=1

func _initialize()->void:
	run.call_deferred()

func key(code:Key)->void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	for down in [true,false]:
		ev.pressed=down
		root.push_input(ev,true)

func button(at:Vector2,down:bool,what:=MOUSE_BUTTON_LEFT)->void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=what
	ev.position=at
	ev.global_position=at
	ev.pressed=down
	root.push_input(ev,true)

func click(at:Vector2)->void:
	button(at,true)
	button(at,false)

func shot(label:String)->void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+label+".png")

func run()->void:
	T.prepare()
	T.reduced=true
	var s=Session.new()
	s.new_game(43)
	s.flow.rank=2
	s.flow.stage="trading"
	s.day.day=7
	s.level=1
	s.day.cash=170
	s.inv.built=true
	var win=s.display
	var ids:={}
	for kind in Display.KINDS:
		var id:String=s.inv.add(kind,"store",50,"橱窗")
		if id=="": id=s.inv.add(kind,"bag",50,"橱窗")
		check(id!="","stock "+kind)
		ids[kind]=id
		check(not Lens.model(kind).is_empty(),"volume "+kind)
		check(win.place(s,id,50,50,50,-15)=="","place "+kind)
		check(win.placements[id].rot==345,"wrap "+kind)
		for angle in [-1,1]:
			var point:=Lens.pivot(win.placements[id],73.,angle)
			check(Lens.at_depth(point,50.,73.,angle).distance_to(Vector2(50,50))<.01,"pick "+kind)
	check(win.deliver(s)!="","no offer")
	win.accepted=true
	check(win.deliver(s)!="","low similarity")
	win.placements.clear()
	var panel:=TestPanel.new()
	panel.s=s
	panel.command.connect(func(id):
		if id=="back": backs+=1
		if id=="keepsave": saves+=1)
	root.add_child(panel)
	var ui:=Editor.new()
	panel.add_child(ui)
	ui.setup(panel)
	await process_frame
	await shot("empty")
	key(KEY_SPACE)
	check(win.placements.has(ids.umbrella),"space mounts")
	key(KEY_R)
	check(win.placements[ids.umbrella].rot==15,"rotate")
	key(KEY_DELETE)
	check(win.placements.is_empty(),"remove")
	key(KEY_TAB)
	key(KEY_SPACE)
	check(win.placements.has(ids.desk_fan),"select")
	var old:Dictionary=win.dump()
	button(ui._pin(win.placements[ids.desk_fan]),true)
	ui._drag(Vector2(775,290))
	check(win.dump()==old,"no mid-drag writes")
	ui._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(ui.dragging=="" and win.dump()==old,"interruption")
	click(Editor.LIGHT.get_center()+Vector2(130,0))
	check(win.light!=50,"lamp moves")
	click(Editor.LIGHT.get_center())
	check(win.light==50,"lamp centred")
	key(KEY_DELETE)
	for kind in Lens.STUDY:
		var id:String=ids[kind]
		var row:Dictionary=Lens.study()[kind]
		click(Vector2(144,242+64*Display.KINDS.find(kind)))
		check(ui.selected==id and win.placements.has(id),"mouse selection "+kind)
		if not win.placements.has(id): continue
		var depth:=Editor.DEPTH
		click(depth.position+Vector2(depth.size.x*float(row.z)*.01,20))
		var to:Vector2=ui._pin(row)
		button(ui._pin(win.placements[id]),true)
		ui._drag(to)
		button(to,false)
		check(win.placements[id].z==row.z,"depth "+kind)
		check(absf(win.placements[id].x-row.x)<1. and absf(win.placements[id].y-row.y)<1.,"drag "+kind)
	check(win.scores()==Vector2i(100,100),"matched pair")
	key(KEY_G)
	key(KEY_V)
	check(ui.rack,"object view")
	await shot("rack")
	key(KEY_V)
	var motion:=InputEventMouseMotion.new()
	motion.position=Vector2(344,65)
	root.push_input(motion,true)
	await shot("whale")
	key(KEY_F)
	check(ui.view==-1.,"tram")
	await shot("ship")
	T.large=true
	ui.queue_redraw()
	await shot("large")
	T.large=false
	var copy=Display.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(win.dump()))) and copy.scores()==Vector2i(100,100),"load")
	var bad:Dictionary=win.dump()
	bad.placements[ids.desk_fan].z=-40
	check(not copy.restore(bad) and copy.scores()==Vector2i(100,100),"reject damage")
	key(KEY_ENTER)
	key(KEY_ENTER)
	check(s.day.cash==170+Display.FEE and win.delivered==s.day.day,"single payment")
	var serial=ids.umbrella
	s.inv.move(serial,"shelf")
	s.day.shop="open"
	s.trade.queue=[{"id":"tailor","name":"裁缝","kind":"umbrella","budget":100,"qty":1,"story":false,"seller":false}]
	s.trade.patience=60
	s.trade.start_service()
	check(s.trade.sell_group(s,[serial])=="","sell actual prop")
	check(not win.placements.has(serial) and win.scores().x<90,"sale leaves gap")
	check(win.place(s,serial,44,28,75,0)!="","cannot place sold prop")
	check(s.inv.add("umbrella","shelf",51,"另一把伞")!="" and not win.placements.has(serial),"replacement must be placed")
	win.placements.clear()
	var rig:={"bird_neon":[32,21],"watch":[28,50],"desk_fan":[44,38],"cell":[74,48],"bulb":[82,34],"bottle":[93,49],"tin":[93,21]}
	for k in rig:
		check(win.place(s,ids[k],rig[k][0],rig[k][1],52,0)=="","street prop "+k)
	ui._save()
	check("retro" in ui.projects and "night" in ui.projects and "rain" in ui.projects,"project feedback")
	s.neighbours.casebook.expose(s)
	check(s.neighbours.casebook.plate.bird,"reflection in archive")
	await shot("street-projects")
	key(KEY_V)
	await shot("props")
	check(saves>=10,"requests checkpoint")
	key(KEY_ESCAPE)
	check(backs==1,"back")
	panel.queue_free()
	await process_frame
	await integrated()
	print("Vitrine ",checks," checks ",failures," failed")
	quit(int(failures>0))


func integrated()->void:
	var g=preload("res://main.gd").new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.market.flags.shop_rank=2
	s.day.day=5
	s.day.cash=355
	s.level=1
	s.feet=Vector2(530,615)
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.trade.clues["asked:vitrine"]=s.day.day
	s.trade.clues["read:vitrine"]=s.day.day
	g._sync(true)
	var gesture=preload("res://tests/shop_gesture.gd")
	check(gesture.stand(g,"old_barrow"),"旧货车在门外")
	gesture.tap(g,KEY_E)
	var cart=g.panel.card.get_meta("old_stall")
	for kind in Lens.STUDY:
		click(cart.slots[kind].get_center())
		click(cart.CASH.get_center())
	check(s.inv.owned().size()==5,"five charged goods")
	gesture.tap(g,KEY_ESCAPE)
	check(gesture.open_book(g,KEY_N),"拿着买来的旧货回柜台")
	g.command("keep/vitrine")
	g.command("agree/vitrine")
	g.command("studio/vitrine")
	check(g.panel.page=="vitrine" and s.display.accepted,"commission entry")
	if g.panel.page=="vitrine":
		var ui=g.panel.get_child(0)
		await process_frame
		for kind in Lens.STUDY:
			var info:Dictionary=Lens.study()[kind]
			click(Vector2(132,243+64*Display.KINDS.find(kind)))
			var uid:String=ui.selected
			if uid not in s.display.placements:
				check(false,"mount "+kind)
				continue
			var depth:=Editor.DEPTH
			click(depth.position+Vector2(depth.size.x*float(info.z)*.01,20))
			var to:Vector2=ui._pin(info)
			button(ui._pin(s.display.placements[uid]),true)
			var ev:=InputEventMouseMotion.new()
			ev.position=to
			root.push_input(ev,true)
			button(to,false)
		check(s.display.scores()==Vector2i(100,100),"full interactive solution")
		key(KEY_G)
		var motion:=InputEventMouseMotion.new()
		motion.position=Vector2(344,65)
		root.push_input(motion,true)
		await process_frame
		await process_frame
		await shot("shop-whale")
		click(Vector2(612,104))
		for i in 14: ui._process(.04)
		await shot("shop-ship")
		click(Vector2(1368,763))
		check(s.display.delivered==5,"confirmed")
		var clone=Session.new()
		check(clone.restore(JSON.parse_string(JSON.stringify(s.dump()))) and clone.display.delivered==5 and clone.display.scores()==Vector2i(100,100),"whole save")
		key(KEY_ESCAPE)
		check(g.panel.page=="neighbours","back to street book")
	g.queue_free()
	await process_frame
