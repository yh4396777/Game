extends "res://tests/trail_access.gd"
const Grade=preload("res://raid/find_grade.gd")
const District=preload("res://raid/district_stock.gd")
const Sounds=preload("res://world/search_sound.gd")
const View=preload("res://ui/item_view.gd")

func spread() -> void:
	var kinds:=[]
	for index in Grade.TIERS.size():
		for k in Grade.TIERS[index]:
			check(not kinds.has(k) and not g.s.inv.info(k).is_empty(),"物种只属于一档 "+k)
			kinds.append(k)
			check(Grade.rank_of({"kind":k,"q":1})==index and Grade.rank_of({"kind":k,"q":100})==index,"品相与档次分离 "+k)
	for k in Grade.RED: check(View.COLLECTION.has(k) and Sounds.INSPECT.has(k),"每件红货都有独立检视 "+k)
	for loc in ["fridge","trail_box_laundry","trail_box_berth","waybox_0_46","ground_locker","relief","trunk","tools","galley"]:
		check(District.rate(loc)==0,"专用货位不能出红 "+loc)
	for loc in ["trail_box_villa_secret","trail_box_salon_secret","vault","trail_box_tower_secret","trail_box_sewer_store","waybox_0_28"]:
		var reds:=0
		var illegal:=false
		for seed_value in 20000:
			var k:=District.draw(seed_value,8,loc)
			if not Grade.is_red(k): continue
			reds+=1
			if loc in ["waybox_0_28","trail_box_sewer_store"] and k!="harbor_compass": illegal=true
		var expected:=District.rate(loc)*2.
		check(reds>0 and absf(reds-expected)<6.*sqrt(expected) and not illegal,"区域样本 "+loc)
		print(loc," red / 20000 = ",reds," expected ",expected)
	for loc in Roads.MANHOLES:
		check(Sounds.opening(loc)=="open_manhole","井盖材质 "+loc)
		for seed_value in 12:
			for k in g.s.harbor.trail.cargo(loc,2,seed_value): check(k in ["wire","metal","screw","seal"],"井下散件 "+k)

func sample(loc:String,day:int,kind:String) -> int:
	for seed_value in range(1,30000):
		if District.draw(seed_value,day,loc)==kind: return seed_value
	return -1

func collectible(wing:String,kind:String) -> void:
	start(8)
	var s=g.s
	var t=s.harbor.trail
	var room:=wing+"_secret"
	var row:Dictionary=t.SEGMENTS[room]
	var loc:String=row.bin
	s.draw_seed=sample(loc,s.day.day,kind)
	check(s.draw_seed>0,"真实抽取样例 "+kind)
	for step in ["evidence","listen","verdict"]: t.arrive(wing+"_"+step)
	t.cases[wing]=7
	t.sources[wing]=t.Cases.EAR
	t.apparatus[wing]=t.Cases.SOLVED[wing]
	place(room,row.box,Sections.sections[room].box)
	g.notice.hide()
	settle(60)
	var chosen:Array=s.inv.list_at(loc).filter(func(it):return it.kind==kind)
	check(chosen.size()==1,"夹藏货实际入箱 "+loc)
	if chosen.size()!=1: return
	var item:Dictionary=chosen[0]
	var uid:String=item.id
	var before:Array=s.inv.list_at(loc).map(func(it):return it.id)
	s.harbor.TrailRun.populate(s)
	check(before==s.inv.list_at(loc).map(func(it):return it.id),"重进不改货 "+loc)
	key(KEY_E)
	check(g.panel.pack!=null,"现场开箱 "+room)
	if not g.panel.pack: return
	var p=g.panel.pack
	var seconds:float=p.search.duration_for(s.inv,item)
	check(seconds>=8. and Grade.rank_of(item)==5 and s.inv.info(kind).price>=180,"红货费时且值钱")
	print(room," seed ",s.draw_seed," ",kind," seconds ",seconds," q ",item.q," base ",s.inv.base_value(item))
	check(g.audio._last.has(Sounds.opening(loc)),"开盖声 "+loc)
	p._process(1.)
	for i in 8:
		var front:String=p.search.current(s.inv)
		if front==uid or front=="": break
		g.step(p.search.duration_for(s.inv,s.inv.items[front]))
		if not g.panel.pack: break
	if not g.panel.pack or p.search.current(s.inv)!=uid:
		check(false,"可翻到藏品 "+kind)
		return
	var air:float=s.run.remaining
	g.step(1.2)
	g.step(4.8)
	check(s.inv.field.concealed(uid) and not g.audio._last.has("find_red") and g.audio._last.has("rummage"),"未揭晓无音效剧透")
	await shot(wing+"-search")
	key(KEY_ESCAPE)
	var data:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var copy:=Session.new()
	check(copy.restore(data) and copy.inv.field.concealed(uid) and is_equal_approx(copy.inv.field.examined[uid],s.inv.field.examined[uid]),"同版续搜 "+kind+" "+copy.restore_issue)
	for field in ["find_grade","find_source"]:
		var bad:=data.duplicate(true)
		bad.inventory.items[uid][field]=5 if field=="find_grade" else loc
		check(not Session.new().restore(bad),"拒读旧的独立档次")
	key(KEY_E)
	p=g.panel.pack
	if not p:
		check(false,"重开 "+loc)
		return
	p._process(1.)
	g.step(seconds-6.-.02)
	check(s.inv.field.concealed(uid),"最后一刻不能偷看")
	g.step(.02)
	check(not s.inv.field.concealed(uid) and is_equal_approx(air-s.run.remaining,seconds) and g.audio._last.has("find_red"),"耗气和揭晓声一致")
	p._center_on(uid)
	p.queue_redraw()
	await shot(wing+"-found")
	check(p._focus_id()==uid and "绝品" in p._detail_plan(item,false).first,"能读出档次")
	key(KEY_V)
	check(g.panel.page=="inspect" and g.panel.arg==uid and g.audio._last.has(Sounds.INSPECT[kind]),"V 检视和机械声 "+kind)
	if g.panel.page!="inspect": return
	var v=g.panel.get_child(0)._model_view
	if not v:
		check(false,"检视缺模型 "+kind)
		return
	var saved:Dictionary=item.duplicate(true)
	await shot(wing+"-inspect")
	key(KEY_TAB)
	check(v.selected!="" and not v.notes[v.selected].is_empty() and v.parts.size()>=4,"键盘切部件 "+kind)
	key(KEY_D)
	key(KEY_EQUAL)
	check(v.zoom>1. and v.angle!=v.REST,"旋转放大")
	await shot(wing+"-detail")
	key(KEY_HOME)
	check(v.zoom==1. and v.selected=="","归位")
	click(v.position+v.size*.5)
	check(v.selected!="","中心可点选 "+kind)
	key(KEY_ESCAPE)
	check(g.panel.page=="pack" and s.inv.items[uid]==saved and g.panel.pack._focus_id()==uid,"检视后原格原件")
	if not g.panel.pack: return
	key(KEY_E)
	check(s.inv.items[uid].loc=="bag" and Grade.rank_of(s.inv.items[uid])==5,"亲手入包 "+kind)
	key(KEY_ESCAPE)
	s.finish(true)
	check(s.inv.items[uid].kind==kind and s.inv.items[uid].home=="" and s.inv.base_value(s.inv.items[uid])>0,"回店保留原物和估值")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	spread()
	await collectible("villa","harbor_compass")
	await collectible("salon","tide_chronometer")
	await collectible("tower","pilot_lantern")
	g.queue_free()
	await create_timer(.2).timeout
	print("Find grade ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<300))
