extends "res://tests/trail_access.gd"
## --write-movie D:/.../inspection.avi --fixed-fps 30 --script ../tools/night_collectibles_reel.gd
## 三次独立、可复现的补货。第一段完整开盖、翻找和取走，后两段只拍检视。
func film(count:int,turn=false) -> void:
	for n in count:
		g.step(1./30.)
		if turn and g.panel.page=="inspect":
			var v=g.panel.get_child(0)._model_view
			v.angle=v.REST+Vector2(.51*sin(TAU*n/count),.105*sin(TAU*2.*n/count))
			v._pose()
		await process_frame

func collect(wing:String,seed_value:int,kind:String,full:bool) -> void:
	start(8)
	g.audio.volume(3,0.)
	var s=g.s
	var t=s.harbor.trail
	var room:=wing+"_secret"
	var row:Dictionary=t.SEGMENTS[room]
	s.draw_seed=seed_value
	for step in ["evidence","listen","verdict"]: t.arrive(wing+"_"+step)
	t.cases[wing]=7
	t.sources[wing]=t.Cases.EAR
	t.apparatus[wing]=t.Cases.SOLVED[wing]
	place(room,row.box,Sections.sections[room].box)
	g.notice.hide()
	settle(60)
	var loot:Array=s.inv.list_at(row.bin).filter(func(it):return it.kind==kind)
	check(loot.size()==1,"现场有藏品 "+kind)
	if failed: return
	var uid:String=loot[0].id
	if full: await film(34)
	else: g.audio.suspend(true)
	key(KEY_E)
	var p=g.panel.pack
	check(p!=null,"进箱")
	if not p: return
	if full:
		for n in 850:
			await film(1)
			if not s.inv.field.concealed(uid): break
		await film(38)
	else:
		p._process(2.)
		for i in 10:
			var front:String=p.search.current(s.inv)
			if front=="": break
			g.step(p.search.duration_for(s.inv,s.inv.items[front]))
		g.audio.suspend(false)
	p._center_on(uid)
	key(KEY_V)
	check(g.panel.page=="inspect","检视 "+kind)
	if failed: return
	await film(144,true)
	if full:
		key(KEY_ESCAPE)
		await film(11)
		key(KEY_E)
		await film(25)
		check(s.inv.items[uid].loc=="bag","已入包")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await collect("salon",262,"tide_chronometer",true)
	await collect("villa",138,"harbor_compass",false)
	await collect("tower",30,"pilot_lantern",false)
	g.queue_free()
	await process_frame
	print("Red reel ",checks," checks, ",failed," failed")
	quit(int(failed>0))
