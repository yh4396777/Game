extends "res://tests/local_containers.gd"
## 30 帧实机抽检。切换落脚点后走近实物，鼠标拖动套用当地的拉手和轴向。
func film_steps(count:int) -> void:
	for i in count:
		g.step(1./30.)
		await process_frame

func take(id:String) -> void:
	g.s.harbor.trail.road={}
	var loc:=_place(id)
	var s=g.s
	var style:String=STYLES[id]
	s.feet.x+=98.
	g._sync(true)
	g.notice.hide()
	await film_steps(39)
	g.world.request(loc)
	for i in 98:
		if g.world.goal=="": break
		await film_steps(1)
	ok(g.panel.arg==loc and g.panel.page=="pack","现场开盖 "+id)
	if not g.panel.pack: return
	var p=g.panel.pack
	var r:Rect2=p._windows[loc].rect.grow(7)
	var center:Vector2=r.position+r.size*HANDS.get(style,Vector2(.425,.515))
	var movement:Vector2=r.size*AXIS.get(style,Vector2.LEFT)*(.51 if style in AXIS else .34)
	point(center,true)
	ok(p._crate.pulling,"拉手 "+id)
	for i in 22:
		_motion(center+movement*smoothstep(.10,1.,i/21.))
		await film_steps(1)
	point(center+movement,false)
	await film_steps(82 if id in ["fridge","pantry"] else 117)
	key(KEY_ESCAPE)
	await film_steps(10)
	if id=="pantry": TrailRun._change(s,"street",s.harbor.trail.current().door)

func play() -> void:
	seed(8)
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.audio.volume(3,0.)
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=8
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	ok(s.enter("trail")=="","出门")
	for id in ["fridge","pantry","waybox_0_28","sewer_store","sewer_secret"]:
		await take(id)
		if fail: break
	g.queue_free()
	await process_frame
	print("Container reel ",n," checks, ",fail," failed")
	quit(int(fail>0))
