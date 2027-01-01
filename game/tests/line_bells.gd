extends SceneTree
## 独立沙盒。-- --shots 记录画面和两声样本，-- --play 从第一次打烊后直接试走。
const Game=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Demo=preload("res://tests/wharf_demo.gd")
var g
var checks:=0
var errors:=0
var out:=""
var shots:=false

func _initialize() -> void:
	start.call_deferred()

func check(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(what)

func key(k:Key) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=k
	ev.pressed=true
	g._input(ev)

func click(p:Vector2) -> void:
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=p
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		root.push_input(ev,true)

func walk(frames:int,axis:=0) -> void:
	for i in frames:
		g.step(1./60.,axis)
		g.hud._process(1./60.)

func pack_key(k:Key) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=k
	ev.pressed=true
	g.panel.pack._input(ev)

func frames(count:int,axis:=0) -> void:
	for i in count:
		g.step(1./30.,axis)
		await process_frame

func reel(cup:String) -> void:
	# 实时演示只在开场设置一次物品位置。用同一套背包按键和行走逻辑完成试错。
	var s=g.s
	var lines=s.harbor.lines
	check(s.inv.move(cup,"bag",2,0)=="" and lines.Chords.strike(s.inv).is_empty(),"separated")
	await frames(30)
	await frames(11,1)
	await frames(28)
	key(KEY_E)
	await frames(77)
	key(KEY_TAB)
	await frames(22)
	pack_key(KEY_RIGHT)
	check(g.panel.pack._focus_id()==cup,"keyboard selected cup")
	await frames(19)
	pack_key(KEY_ENTER)
	await frames(20)
	pack_key(KEY_LEFT)
	await frames(20)
	pack_key(KEY_ENTER)
	check(lines.Chords.strike(s.inv).get("notes","")=="gm","moved cup left")
	await frames(68)
	key(KEY_ESCAPE)
	await frames(12)
	key(KEY_E)
	await frames(59)
	check(lines.cargo(s,"apartment").get("kind")=="metal","metal arrives")
	key(KEY_E)
	await frames(69)
	check(lines.collected.has("apartment"),"collected on film")
	key(KEY_TAB)
	await frames(55)
	key(KEY_ESCAPE)
	await frames(12)
	await frames(16,-1)
	print("Reel ",checks," checks, ",errors," failures")
	g.queue_free()
	await process_frame
	quit(int(errors>0))

func shot(id:String) -> void:
	preload("res://tests/visible_copy.gd").review(root,id,check)
	if not shots: return
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK,id)

func copy(s):
	var back=Session.new()
	check(back.restore(JSON.parse_string(JSON.stringify(s.dump()))),"round trip")
	return back

func start() -> void:
	shots=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots")
	out=ProjectSettings.globalize_path("res://../build/wharf-lab/"+str(root.size.x)).simplify_path()
	if shots: DirAccess.make_dir_recursive_absolute(out)
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	var inv=s.inv
	for item in inv.owned(): inv.remove(item.id)
	inv.starter_bag()
	s.day.day=2
	s.day.cash=100
	s.market.day_start=100
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,{})
	s.trade.teach()
	var lines=s.harbor.lines
	var beef:String=inv.add("beef","shelf",50,"旧街 · 木箱")
	inv.add("water","bag",50,"旧街 · 木箱")
	var cup:String=inv.add("cup","bag",50,"旧街 · 木箱")
	check(s.trade.open(s.day)=="" and s.trade.start_service()=="","opening")
	var before:int=s.day.cash
	check(s.trade.sell_group(s,[cup])!="" and lines.bells.is_empty(),"rejected offer")
	check(s.trade.sell_group(s,[beef,beef])=="" and s.day.cash==before+105,"one genuine sale")
	check(not inv.items.has(beef) and lines.bells.apartment.serial==beef and lines.tune("apartment")=="gm","sale identity")
	check(s.trade.early_close(s.day)=="","shutter")
	s.flow.close(s)
	check(s.flow.ack(s),"close report")
	s.day.pressure=2
	check(s.enter("street")=="" and s.run.health==3,"no pressure wounds")
	g._sync(true)
	walk(50)
	# The shop is now in the middle of the street. Cross the D2 flood on
	# the upper walkway and descend near the west bell, without warping.
	check(Demo.flight(g,2),"onto the upper walkway")
	check(Demo.west_landing(g),"west side of the flooded street")
	check(s.level==1 and not g.world.stair,"lower street")
	walk(11,-1)
	if OS.get_cmdline_user_args().has("--reel"):
		await reel(cup)
		return
	if OS.get_cmdline_user_args().has("--play"):
		Demo.arrange(inv,cup)
		g.toast("街坊　「往右走，听见两声，照着回。轻响捎小件，重响捎大件。」")
		g.set_process(true)
		return
	if shots:
		for chord in ["gm","mg","wm","mm"]: g.audio.bell_sample(chord).save_to_wav(out.path_join(chord+".wav"))
	await shot("street")
	var w=g.world
	check(w.places.has("rope_apartment"),"rope installed")
	var shop_cash:int=s.day.cash
	var normal=copy(s)
	var l=normal.harbor.lines
	check(normal.inv.items[l._cargo(normal,"apartment",60.)].kind=="screw","light signal")
	check(normal.inv.items[l._cargo(normal,"apartment",130.)].kind=="wood","medium signal")
	normal.market.targets={"screw":1}
	check(normal.inv.items[l._cargo(normal,"apartment",200.)].kind=="screw","unmet demand before mass")
	check(s.inv.items[lines._cargo(s,"apartment",200.)].kind=="metal","heavy signal")
	walk(15,1)
	walk(84)
	check(lines.cargo(s,"apartment").get("kind")=="metal","answer on real footfall")
	await shot("automatic")
	check(Demo.leave_rope(g),"return along upper walkway")
	check(lines.lowered.is_empty() and lines.collected.is_empty(),"walk away without claiming")
	w.quiet=true
	check(Demo.west_landing(g),"quiet return to west side")
	check(s.level==1 and not g.world.stair,"silent lower landing")
	walk(10)
	check(w.nearby()=="rope_apartment" and lines.lowered.is_empty(),"silent walk to bell")
	await shot("quiet")
	key(KEY_TAB)
	check(g.panel.page=="pack","Tab")
	await shot("pack")
	g._background(true)
	var t:float=s.run.elapsed_trip
	walk(10)
	check(s.run.elapsed_trip==t and lines.lowered.is_empty(),"focus lost")
	g._background(false)
	key(KEY_ESCAPE)
	check(g.panel.page=="","return")
	w.quiet=false
	w.facing=-1
	key(KEY_E)
	check(lines.lowered.is_empty() and not g.notice.visible,"wrong direction sounds without a text instruction")
	await shot("miss")
	walk(2,1)
	walk(18)
	key(KEY_E)
	walk(22)
	check(not lines.cargo(s,"apartment").is_empty(),"answer")
	await shot("lowering")
	var branch=copy(s)
	var rig=branch.harbor.lines
	var item:Dictionary=rig.cargo(branch,"apartment")
	check(not item.is_empty() and rig.progress(branch,"apartment")>0. and rig.progress(branch,"apartment")<1.,"still on rope")
	var id:String=item.id
	var original:Dictionary=item.duplicate(true)
	var count:int=inv.items.size()
	walk(42)
	await shot("ready")
	var point:Vector2=w.stage.to_global(w.pin("rope_apartment"))
	check(w.at_pointer(w.stage.to_local(point))=="rope_apartment","click bounds")
	click(point)
	walk(10)
	check(inv.items[id].loc=="tools" and lines.collected.is_empty(),"offsite mouse click cannot take item")
	key(KEY_E)
	check(inv.items[id].loc=="bag" and inv.items[id].home=="tools" and lines.collected.size()==1,"nearby E pickup")
	key(KEY_E)
	check(inv.items.size()==count and lines.cargo(s,"apartment").is_empty() and s.day.cash==shop_cash,"no duplicate")
	await shot("taken")
	var fail=copy(s)
	fail.finish(false)
	check(fail.inv.items[id]==original and fail.harbor.lines.requested.is_empty(),"withdrawal restores exact source")
	var snap:Dictionary=s.dump()
	snap.harbor.erase("lines")
	snap.flow.design="design-v0.16.0"
	var old=Session.new()
	check(not old.restore(snap),"不迁移旧版吊篮记录")
	snap.flow.design="future"
	check(not Session.new().restore(snap),"unknown version")
	var bad:Dictionary=branch.dump()
	bad.harbor.lines.lowered.apartment.start=99999.
	check(old.restore(bad) and old.harbor.lines.lowered.is_empty(),"impossible timestamp")
	bad.harbor.lines.lowered.apartment.start=0
	bad.harbor.lines.lowered.apartment.maximum=1500
	check(old.restore(bad) and old.harbor.lines.lowered.is_empty(),"overweight hook")
	check(old.restore(branch.dump()) and not old.harbor.lines.lowered.is_empty(),"load valid rig")
	old.harbor.lines.restore(null,old.harbor)
	check(old.harbor.lines.lowered.is_empty() and old.harbor.lines.bells.is_empty(),"reset for another save")
	# 满包不能吞货。测试继续从下放途中的另一条存档分支。
	var back=g.s
	g.s=branch
	g.world.s=branch
	g.hud.s=branch
	g.panel.s=branch
	g._sync(true)
	walk(50)
	var used:=[]
	while true:
		var extra:String=branch.inv.add("screw","bag",55,"填格测试")
		if extra=="": break
		used.append(extra)
	key(KEY_E)
	check(branch.inv.items[id]==original and rig.collected.is_empty(),"full bag")
	for extra in used: branch.inv.remove(extra)
	key(KEY_E)
	check(branch.inv.items[id].loc=="bag" and rig.collected.apartment==id,"keyboard retry")
	branch.finish(true)
	check(branch.inv.items[id].home=="" and rig.requested.get("tools")==original.kind,"arrived")
	var tomorrow=copy(branch)
	var h=tomorrow.harbor
	check(tomorrow.inv.field.cycles.tools.first==2,"first supply date from actual pickup")
	for day in [3,4,5]:
		# 用餐、结算、报告、次日名单和补给互相独立。为试验每天备足餐水。
		tomorrow.inv.add("meal","kitchen",35,"过夜试验")
		tomorrow.inv.add("water","kitchen",35,"过夜试验")
		check(tomorrow.close_day()=="" and tomorrow.day.day==day,"real sleep "+str(day))
		check(tomorrow.trade.open(tomorrow.day)=="","day opens")
		for visit in tomorrow.trade.total:
			if tomorrow.day.shop!="open": break
			if not tomorrow.trade.current().get("important",false):
				var close_error:String=tomorrow.trade.early_close(tomorrow.day)
				check(close_error=="","regular close")
				if close_error!="": break
				continue
			tomorrow.trade.start_service()
			tomorrow.trade.greet(tomorrow)
			if tomorrow.trade.current().id=="rain": check(tomorrow.trade.answer_rain(tomorrow.day,0)=="","required rain visitor")
			var reason:String=tomorrow.trade.conclude(tomorrow.day)
			check(reason=="","finish required story")
			if reason!="": break
		tomorrow.flow.close(tomorrow)
		check(tomorrow.flow.ack(tomorrow),"report")
		check(tomorrow.enter("street")=="" and (h.lines.requested.get("tools")==original.kind if day<5 else h.lines.requested.is_empty()),"refill on due morning only")
		if day==3: tomorrow.finish(true)
		else:
			tomorrow.feet.x=362
			h.cross(tomorrow,"to_apartment")
			check(h.area=="apartment","walk through real door")
			if day==4:
				check(h.lines.requested.has("tools"),"too early on day four")
				tomorrow.finish(true)
	var n:int=tomorrow.inv.list_at("tools").size()
	h._arrive(tomorrow,"apartment",true)
	check(tomorrow.inv.list_at("tools").size()==n and h.lines.requested.is_empty(),"one slot only")
	check(tomorrow.inv.list_at("tools").filter(func(it):return it.origin.ends_with("第 5 日补货")).size()==1,"one replacement")
	check(tomorrow.inv.list_at("tools").front().kind==original.kind,"replacement matches")
	check(tomorrow.inv.items[id].loc=="bag","original still in bag")
	for date in [1,16]:
		tomorrow.day.day=date
		var selected:String=h.lines._cargo(tomorrow,"apartment")
		var grams:int=tomorrow.inv.grams_of(tomorrow.inv.items[selected])
		check(grams==(8000 if date==1 else 150),"hoist load in weather "+str(date))
	# 检查长时间不走动和伤势提示，旧计时模式仍由 expedition.gd 覆盖。
	g.s=back
	g.world.s=back
	g.hud.s=back
	g.panel.s=back
	g._sync(true)
	check(back.run.tick(481.,back.feet.x,1,false)=="" and back.run.health==3,"no passive drain")
	g.hud.refresh(false)
	g.hud._process(481.)
	check(not g.notice.visible,"no persistent status")
	back.run.grace=0.
	back.run._bump({"floor":back.level})
	g.hud.refresh(false)
	check(back.run.health==2 and back.run.last_hit and not g.notice.visible,"wound changes health without a message")
	g.hud._process(3.)
	check(not g.notice.visible,"no delayed wound text")
	g.queue_free()
	await create_timer(.26).timeout
	print("Line bells ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
