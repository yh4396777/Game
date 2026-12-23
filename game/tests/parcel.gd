extends SceneTree
## Run with -- --shots to capture the production page.
const Session=preload("res://core/session.gd")
const SaveStore=preload("res://core/save_store.gd")
const Parcel=preload("res://shop/parcel.gd")
const UI=preload("res://ui/parcel.gd")
const T=preload("res://ui/theme.gd")
const SOLUTIONS:=[
	[[1,0,1],[1,1,0],[1,2,0]],
	[[4,1,1],[2,1,0],[1,1,1]],
	[[0,1,1],[1,1,1],[3,1,1],[4,2,0]],
	[[1,4,0],[1,3,0],[1,1,0],[1,0,0]]
]
var checks:=0
var errors:=0
var game
var store=SaveStore.new("parcels_"+str(Time.get_ticks_usec()))

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,where:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(where)

func reload_game(s):
	check(store.save(s.dump()),"SaveStore persisted, "+store.warning)
	var save:Dictionary=store.load_latest()
	var clone:=Session.new()
	check(clone.restore(save),"reload")
	check(clone.parcel.dump()==s.parcel.dump(),"preserve pose uid and due")
	return clone

func setup_shop(s) -> void:
	s.new_game(13)
	s.day.day=6
	s.day.cash=60
	s.flow.rank=2
	s.flow.stage="trading"
	s.market.flags.shop_rank=2
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.parcel.accepted=true

func parcels() -> void:
	var s:=Session.new()
	setup_shop(s)
	var q=s.parcel
	check(q.post(s)!="","reject empty")
	check(q.place(s,"lunch",Vector2i(0,0),1)=="","outside neck allowed")
	check(q.place(s,"ticket",Vector2i(0,1),0)=="","true L gap")
	check(q.place(s,"family",Vector2i(1,1),0)!="","real collision")
	check(q.place(s,"family",Vector2i(0,2),0)=="","photo")
	check(q.trial(0).contains("包沿"),"blocked mouth")
	q.layout.clear()
	q.place(s,"lunch",Vector2i(1,0),1)
	q.place(s,"ticket",Vector2i(1,1),0)
	q.place(s,"family",Vector2i(2,2),0)
	check(q.trial(0)=="" and q.trial(1).contains("露出来") and q.post(s)!="","early exposure on second layer")
	for key in ["count","unread","due","accepted","layout"]:
		var bad:Dictionary=q.dump()
		bad[key]="damaged"
		check(not Parcel.new().restore(bad),"reject "+key)
	var crossed:Dictionary=q.dump()
	crossed.layout.family.y=1
	check(not Parcel.new().restore(crossed),"restore rejects intersecting cells")
	for index in SOLUTIONS.size():
		var job:Dictionary=q.current()
		var from_store:=""
		var staged:=""
		for i in job.order.size():
			var id:String=job.order[i]
			var kind:String=Parcel.GOODS[id][2]
			var solution:Array=SOLUTIONS[index][i]
			var anchor:=Vector2i(solution[0],solution[1])
			var rot:int=solution[2]
			var uid:=""
			if kind!="":
				check(q.place(s,id,anchor,rot,"absent")!="","reject missing stock")
				uid=s.inv.add(kind,"bag",50,"包裹测试")
				check(uid!="" and s.inv.info(kind).shape==Parcel.GOODS[id][1],"real footprint")
				from_store=id
				staged=uid
			check(q.place(s,id,anchor,rot,uid)=="","layout "+id)
		for i in job.order.size(): check(q.trial(i)=="","extraction "+job.order[i])
		s=reload_game(s)
		q=s.parcel
		var extra:=""
		if staged!="":
			extra=s.inv.add(Parcel.GOODS[from_store][2],"kitchen",50,"同类备件")
			s.inv.set_mark([staged],"personal",true)
			check(q.post(s)!="" and s.inv.items.has(staged),"protect personal originals")
			s.inv.set_mark([staged],"personal",false)
			# The held item is not available to the packing table. A position
			# lock only limits sorting and must not block explicit dispatch.
			check(s.inv.hold(staged)=="","reserve the chosen UID in hand")
			check(q.post(s)!="" and s.inv.items.has_all([staged,extra]) and not q.due,"no silent substitution")
			check(s.inv.hold("")=="" and s.inv.set_mark([staged],"lock",true)=="","position lock permits dispatch")
		var money:int=s.day.cash
		check(q.post(s)=="" and q.post(s)!="","post once")
		check( not s.inv.items.has(staged) and (extra=="" or s.inv.items.has(extra)),"consume specific uid")
		check(q.place(s,"lunch",Vector2i.ZERO,0)!="","no editing posted contents")
		s=reload_game(s)
		q=s.parcel
		for n in 2:
			s.body.consume(100,1500)
			s.day.shop="closed"
			s.flow.acknowledged=s.day.day
			check(s.close_day()=="","advance")
			q.morning(s)
			if n==0: check(not q.unread and s.day.cash==money,"in transit")
			else: check(q.unread and s.day.cash==money+job.price,"arrival paid exactly once")
		s=reload_game(s)
		q=s.parcel
		q.morning(s)
		check(q.unread and s.day.cash==money+job.price,"reloading delivered item does not pay twice")
		q.read_reply()
		q.read_reply()
		check(q.count==index+1 and q.layout.is_empty(),"next letter")
		s=reload_game(s)
		q=s.parcel
		check(q.offered and q.introduction()!="" and q.place(s,q.current().order[0],Vector2i.ZERO,0)!="","看完回信没有代接下一单")
		check(q.start_next() and not q.start_next(),"选了试包才开始")
		if extra!="": s.inv.remove(extra)

func key(code:Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	for state in [true,false]:
		event.pressed=state
		root.push_input(event,true)

func mouse(at:Vector2,down:bool,button:=MOUSE_BUTTON_LEFT) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=down
	event.position=at
	event.global_position=at
	root.push_input(event,true)

func drag(from:Vector2,to:Vector2) -> void:
	mouse(from,true)
	var motion:=InputEventMouseMotion.new()
	motion.position=to
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	mouse(to,false)

func shot(label:String) -> void:
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var dest:=ProjectSettings.globalize_path("res://../build/parcel-check/").simplify_path()
	DirAccess.make_dir_recursive_absolute(dest)
	check(root.get_texture().get_image().save_png(dest.path_join(label+".png"))==OK,"shot "+label)

func page() -> void:
	game=load("res://main.gd").new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	var s=game.s
	setup_shop(s)
	s.level=1
	s.feet=Vector2(520,615)
	game._sync(true)
	game.panel.quiet_motion=true
	game.show_page("parcel")
	await process_frame
	var ui=game.panel.get_child(0)
	check(ui is UI,"opens packing table")
	await shot("empty")
	key(KEY_1)
	key(KEY_R)
	key(KEY_UP)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(s.parcel.layout.has("lunch") and s.parcel.layout.lunch.rot==1,"keyboard turn and place")
	key(KEY_2)
	key(KEY_ESCAPE)
	check(game.panel.page=="parcel" and ui.picked=="","cancel pick")
	drag(ui._row(1).get_center(),UI.ORIGIN+Vector2(150,150))
	drag(ui._row(2).get_center(),UI.ORIGIN+Vector2(150,250))
	check(s.parcel.layout.size()==3,"mouse moves")
	key(KEY_3)
	key(KEY_LEFT)
	ui._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(ui.picked=="" and s.parcel.layout.family.x==1,"focus loss keeps original")
	await shot("mother")
	game.panel.large_type=true
	ui.queue_redraw()
	await shot("large")
	key(KEY_ENTER)
	check(ui.step==0 and s.parcel.exposure(0).keys()==["lunch"],"first sight")
	await shot("first")
	key(KEY_ENTER)
	check(ui.step==1,"test open")
	click_next()
	check(ui.step==2,"reveal photo")
	await shot("preview")
	key(KEY_ENTER)
	check(ui.step==3 and not s.parcel.due,"explicit last confirmation")
	key(KEY_ENTER)
	check(s.parcel.due==8,"posted")
	await shot("sent")
	s.day.day=s.parcel.due
	s.parcel.morning(s)
	click_next()
	check(s.parcel.offered and not ui._active(),"寄件人介绍和用料先于试包")
	check("半句" in s.parcel.current().brief and "半句" in s.parcel.current().letter,"卡片上的半句歌词在回信中有下文")
	await shot("referral")
	game.panel.large_type=false
	ui.queue_redraw()
	await shot("referral-normal")
	game.panel.deep_ink=true
	ui.queue_redraw()
	await shot("referral-ink")
	game.panel.deep_ink=false
	game.panel.large_type=true
	key(KEY_ENTER)
	await shot("birthday")
	check(ui._active(),"玩家自己接下新包裹")
	game.panel.large_type=false
	key(KEY_ESCAPE)
	check(game.panel.page!="parcel","return")
	game.queue_free()
	await process_frame

func click_next() -> void:
	mouse(UI.NEXT.get_center(),true)
	mouse(UI.NEXT.get_center(),false)

func run() -> void:
	parcels()
	if "--rules" not in OS.get_cmdline_user_args(): await page()
	print("Parcel ",checks," checks, ",errors," failed")
	quit(int(errors>0))
