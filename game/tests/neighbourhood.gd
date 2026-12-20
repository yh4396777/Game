extends SceneTree
const Game=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Save=preload("res://core/save_store.gd")
const Device=preload("res://shop/device.gd")
var errors:=0
var checks:=0
var g
var s
var live:=false

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		push_error(msg)
		errors+=1

func check_no_serial(label:String)->void:
	var serial:=RegEx.create_from_string(r"(?:P|R)\d{5,}")
	for node in g.panel.card.find_children("*","Control",true,false):
		var text:String=node.accessibility_name
		if node is Label or node is Button: text+=" "+node.text
		if serial.search(text):
			check(false,label+" exposed internal number")
			return
	check(true,label+" clean copy")

func shot(name:String)->void:
	if not live: return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+name+".png")

func key(code:Key)->void:
	for state in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=state
		root.push_input(e,true)

func hit(cmd:String)->void:
	for b in g.panel._choices:
		if b.get_meta("intent","")==cmd and b.is_visible_in_tree() and not b.disabled:
			for state in [true,false]:
				var e:=InputEventMouseButton.new()
				e.button_index=MOUSE_BUTTON_LEFT
				e.pressed=state
				e.position=b.get_global_rect().get_center()
				e.global_position=e.position
				root.push_input(e,true)
			return
	check(false,"button "+cmd+" in "+g.panel.page+" "+g.panel.arg)

func snapshot(msg:String)->void:
	var store=Save.new("neighbours_"+str(Time.get_ticks_usec()))
	var data:Dictionary=g._snapshot()
	check(store.save(data),"save "+msg)
	var clone=Session.new()
	check(clone.restore(store.load_latest()),"load "+msg)
	check(clone.day.cash==s.day.cash and clone.display.placements.size()==s.display.placements.size() and clone.neighbours.theatre.uid==s.neighbours.theatre.uid and clone.foley.master.size()==s.foley.master.size(),"identity "+msg)

func fresh(date:int)->void:
	s.day.day=date
	s.day.hour=7
	s.day.shop="fresh"
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.bench.morning(s)
	s.neighbours.morning(s)

func run()->void:
	live=DisplayServer.get_name()!="headless"
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	s=g.s
	g.panel.quiet_motion=true
	g.panel.instant=true
	s.flow.stage="trading"
	s.flow.rank=4
	s.market.flags.shop_rank=4
	s.day.cash=1000
	s.level=2
	s.feet=Vector2(654,465)
	fresh(3)
	g._sync(true)
	await process_frame
	var n=s.neighbours
	var old:Dictionary=s.dump()
	for field in ["foley","parcel","neighbours","display"]: old.erase(field)
	check(Session.new().restore(old),"pre-update saves")
	key(KEY_P)
	hit("page/shop_rank")
	hit("page/management")
	hit("neighbours")
	check(g.panel.page=="neighbours","entry from phone")
	await shot("book")
	hit("keep/stock")
	hit("stall/watch")
	var cash:int=s.day.cash
	g.command("stall/watch")
	check(s.day.cash==cash and s.inv.count_kind("watch")==1,"stock once")
	hit("keep/foley")
	hit("studio/foley")
	check(g.panel.page=="foley","instrument opens")
	key(KEY_ESCAPE)
	check(g.panel.page=="neighbours","back from studio")
	hit("keep/vitrine")
	hit("studio/vitrine")
	check(g.panel.page=="vitrine","display opens")
	key(KEY_ESCAPE)
	check(g.panel.page=="neighbours","back from window")
	hit("keep/theatre")
	hit("theatre/buy")
	var t=n.theatre
	var id:String=t.uid
	check(s.bench.rack.has(id),"unique turntable")
	check_no_serial("theatre")
	hit("theatre/inspect")
	check(g.panel.page=="hands","enter 3D")
	var hands=g.panel.get_child(0)
	key(KEY_SPACE)
	check(hands.running and hands.stage.playing,"start playing")
	hands.stage.model.animate(7.,true,0,true)
	hands._process(.01)
	check(not t.heard,"fewer than four turns")
	hands.stage.model.animate(.35,true,0,true)
	hands._process(.01)
	check(t.heard,"four-turn cue")
	await shot("record")
	key(KEY_H)
	check(s.foley.archive_click,"archive the cue")
	key(KEY_ESCAPE)
	check(g.panel.page=="neighbours","return from 3D")
	await shot("theatre")
	snapshot("heard")
	check(s.bench.turn(s,id,Device.TURNS)=="" and s.bench.detach(s,id,"screw")=="" and s.bench.detach(s,id,"cover")=="","real open machine")
	hit("keep/theatre")
	hit("theatre/study")
	check(t.studied,"theatre history")
	var intact:Dictionary=s.dump()
	hit("keep/confirm")
	hit("theatre/align")
	check(t.aligned and t.record(s)!="","noise cannot be re-recorded")
	check(reassemble(s,id),"reassembly")
	Device.listen(s.bench.rack[id],0)
	hit("keep/theatre")
	hit("theatre/music")
	g.step(.1)
	check(t.background and g.keepsake_audio.key=="waltz","shop music")
	hit("theatre/dance")
	check(s.bench.outside.has(id) and t.sell(s,false)!="","repaired sale once")
	var second=Session.new()
	check(second.restore(intact) and reassemble(second,id),"load before repair")
	second.neighbours.theatre.sell(second,true)
	check(second.neighbours.theatre.buyer=="退休放映员杜师傅" and second.day.cash==s.day.cash+72,"original worth more")
	key(KEY_ESCAPE)
	g.panel.clear()
	var watch:String=s.inv.owned().filter(func(item):return item.kind=="watch")[0].id
	check(s.display.place(s,watch,56,60,31,0)=="","watch on glass")
	for row in [["bird_neon",55,37],["crate",72,68],["bottle",14,75],["tin",14,45],["cell",27,65],["bulb",24,66],["receiver",72,49]]:
		var item:String=s.inv.add(row[0],"shelf",54,"旧街")
		check(s.display.place(s,item,row[1],row[2],30,0)=="","place "+row[0])
	check(n.projects(s).size()==4,"four different functional ensembles")
	s.level=1
	s.feet=Vector2(524,615)
	g._sync(true)
	g.show_page("gate")
	g.command("open")
	check(n.casebook.plate.get("bird",false),"captured reflected bird at opening")
	for i in 44: g.step(.04)
	await shot("shop")
	var met:=false
	while s.day.shop=="open":
		s.trade.start_service()
		var guest:Dictionary=s.trade.current()
		if guest.get("keepsake","")=="foley":
			g.show_page("dialog")
			g.panel.advance_line()
			g.command("more")
			g.panel.advance_line()
			await shot("visit")
			g.command("keep_accept")
			met=s.foley.accepted
			if not met: s.trade.dismiss(s.day)
		elif guest.get("important",false): s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	check(met,"Xiaoman real visit")
	s.flow.close(s)
	s.flow.ack(s)
	g.panel.clear()
	for i in 4: s.foley.draft.append(s.foley.hit(s,i,1600*i,71))
	check(s.foley.deliver(s)=="" and s.foley.deliver(s)!="","delivery only once")
	check(s.close_day()=="" and n.rates().get("lamp",0)<0 and n.rates().get("receiver",0)>0,"morning changes")
	check(s.trade.queue.any(func(who): return who.has("street")),"quotes affected")
	snapshot("linked")
	g.show_page("mobile")
	hit("page/shop_rank")
	hit("page/management")
	hit("neighbours")
	hit("keep/street")
	await shot("street")
	g.panel.clear()
	# A second, similar watch never satisfies this witness.
	var same:String=s.inv.add("watch","bag",70,"第二只")
	var article:Dictionary=s.inv.items[watch]
	s.inv.remove(watch)
	s.market.sold(s,[article],{"name":"林女士","id":"clerk","story":true,"kind":"watch"},35,false)
	check(not s.display.placements.has(watch) and n.casebook.plate.scene.has(watch),"immutable evidence after sale")
	s.display.placements.clear()
	fresh(17)
	check(not n.casebook.ready(s),"too early")
	fresh(18)
	check(n.casebook.ready(s) and s.trade.queue.any(func(r):return r.get("keepsake")=="case"),"witness after 15 days")
	g.show_page("neighbours","case")
	hit("agree/case")
	for i in 3:
		hit("clue/"+str(i))
		check_no_serial("case clue "+str(i))
	var marks:=[]
	for button in g.panel._choices:
		var intent:String=button.get_meta("intent","")
		if not intent.begins_with("solve/"): continue
		check(button.text==n.casebook.mark(intent.get_slice("/",1)) and button.text not in marks,"identifiable trace")
		marks.append(button.text)
	check(marks.size()>1 and n.casebook.mark(watch) in marks,"original trace amongst alternatives")
	await shot("case")
	var before:int=s.day.cash
	check(n.casebook.resolve(s,same)!="" and not n.casebook.finished and s.day.cash==before,"wrong original")
	snapshot("case")
	hit("solve/"+watch)
	check(s.inv.items.has(watch) and s.inv.items.has(same) and s.day.cash==before+99,"buyback restores original UID")
	n.casebook.resolve(s,watch)
	check(s.day.cash==before+99,"no repeat payment")
	g.panel.clear()
	s.day.shop="closed"
	s.day.hour=18
	s.harbor.shortcuts.ferry=true
	s.flow.acknowledged=18
	check(s.enter("ferry")=="","night outing")
	s.feet=Vector2(794,615)
	s.level=1
	g._sync(true)
	for i in 60: g.step(.016)
	await shot("ferry")
	g.interact("listening")
	check(g.panel.page=="listening" and n.father_day==18,"listen with Liang")
	for i in 25: g.step(.016)
	await shot("father")
	snapshot("ferry")
	key(KEY_ESCAPE)
	print("Neighbourhood ",checks," checks, ",errors," failed")
	g.queue_free()
	await process_frame
	await create_timer(.35).timeout
	quit(int(errors>0))

func reassemble(session,id:String)->bool:
	var machine:Dictionary=session.bench.rack[id]
	for slot in ["cover","screw"]:
		if session.bench.install(session,id,machine.original[slot],slot)!="": return false
	return session.bench.turn(session,id,-Device.TURNS)==""
