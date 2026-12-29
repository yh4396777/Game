extends "res://tests/dock_bakery.gd"
## 继承炉边试单。生活物资与工位沿用测试场景，发车、近身操作、归店走正式入口。
const Stop=preload("res://raid/return_crates.gd")
const Sections=preload("res://raid/trail_layout.gd")
const Roads=preload("res://raid/avenues.gd")

func _night()->void:
	var s=g.s
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.inv.opening_kit=false
	s.harbor.registered=true
	check(s.enter("trail")=="","今晚从九号铺出门")
	g._sync(true)
	g.notice.hide()

func _visit(segment:String,x:int,level:int=0)->void:
	var s=g.s
	s.harbor.trail.road={}
	s.harbor.trail.arrive(segment)
	s.level=level
	s.feet=Vector2(x,765-150*level)
	s.harbor.TrailRun._land(s)
	g._sync(true)
	for n in 15: g.step(.016)

func _scene(label:String)->void:
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_environment("FOG_TRAIL_SHOTS")
	if not path: path=ProjectSettings.globalize_path("res://../build/trail-map/crates")
	DirAccess.make_dir_recursive_absolute(path)
	check(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK,"实机 "+label)

func _copy_state(label:String)->void:
	var s=g.s
	var restored:=Session.new()
	var raw:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var ok:=restored.restore(raw)
	check(ok,label+" 读回 "+restored.restore_issue)
	if not ok: return
	check(s.facilities.production.bakery.dump()==restored.facilities.production.bakery.dump() and s.day.cash==restored.day.cash,label+" 签收和货款只记一次")
	check(Stop.waiting(s)==Stop.waiting(restored) and restored.day.raid==s.day.raid,label+" 下车后不能重搭")

func _bench()->String:
	_reset()
	var s=g.s
	var id:=_build_at("stove",1164)
	_at(1164)
	s.facilities.production.train(id,s.facilities.units[id],"bread")
	s.facilities.production.bakery.referred(s,"porter")
	return id

func _load(id:String)->void:
	var s=g.s
	var b=s.facilities.production.bakery
	var before:int=s.day.cash
	check(s.facilities._grant(s,{"bread":2},81,"炉",{"basis":34},"谷物","kitchen")=="","刚烤完两个")
	check(b.send(s,id,b.quote(s,id,2))=="" and s.day.cash==before+52,"两只签收，一笔脚钱")

func _empty()->void:
	var id:=_bench()
	var s=g.s
	var b=s.facilities.production.bakery
	var cash:int=s.day.cash
	check(b.send(s,id,b.quote(s,id,2))!="" and not b.received_today(s),"没装上车")
	_night()
	_visit("drydock",Stop.STOP)
	check(not Stop.waiting(s) and not g.world.places.has(Stop.PLACE),"只有票不来车")
	g.command(Stop.RIDE)
	check(s.away() and s.day.cash==cash,"远程不捎人")
	await _scene("no-truck")
	id=_bench()
	_load(id)
	s=g.s
	s.day.day+=1
	_night()
	_visit("drydock",Stop.STOP)
	check(not Stop.waiting(s) and not g.world.places.has(Stop.PLACE),"昨天的箱子已经还了")

func _tug(amount:float,blur:bool,shot_name:="")->void:
	var cab=g.panel.card.get_node("CabDoor")
	var at:Vector2=cab.get_global_transform()*(cab.GRIP*cab._zoom())
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=at
	e.global_position=at
	e.pressed=true
	root.push_input(e,true)
	var m:=InputEventMouseMotion.new()
	m.button_mask=MOUSE_BUTTON_MASK_LEFT
	m.position=at-Vector2(amount,0.)
	m.global_position=m.position
	m.relative=m.position-at
	root.push_input(m,true)
	check(cab.held and cab.swing>0.,"把手跟着走")
	if shot_name!="": await _scene(shot_name)
	if blur: cab.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	e.position=m.position
	e.global_position=m.position
	e.pressed=false
	root.push_input(e,true)
	if is_instance_valid(cab): check(not cab.held and cab.swing==0.,"松手或失焦后复位")

func _ride(mode:String)->void:
	var id:=_bench()
	var s=g.s
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":mode!="normal","show_keys":false})
	g.world.markers=false
	g.panel.show_keys=false
	_load(id)
	var cash:int=s.day.cash
	var t=s.harbor.trail
	_night()
	var fuel:float=s.run.remaining
	_visit("sluice",Stop.STOP)
	check(not Stop.waiting(s) and not g.world.places.has(Stop.PLACE),"隔壁分洪闸不能上车")
	_visit("drydock",Stop.STOP,1)
	check(Stop.waiting(s) and not Stop.beside(s) and not g.world.places.has(Stop.PLACE),"上层看得到，够不到")
	_visit("drydock",601)
	await _scene("approach-"+mode)
	check(g.world.places.has(Stop.PLACE) and Stop.ticket(s).is_empty(),"走到车边才能问")
	g.show_page("retreat","crates")
	check(not g.panel.visible,"不能远程开门")
	g.command(Stop.RIDE)
	check(s.away() and s.day.cash==cash,"没开门不能乘车")
	if mode=="normal": click(g.world.stage.to_global(Vector2(339,707)))
	else: _visit("drydock",Stop.STOP)
	if mode=="normal":
		for n in 240:
			g.step(.016)
			if g.world.goal=="": break
	else: key(KEY_E)
	check(g.panel.page=="retreat" and g.panel.arg=="crates","敲门 "+mode+" "+g.panel.page+" "+g.panel.arg)
	if g.panel.arg!="crates": return
	check(root.gui_get_focus_owner().get_meta("intent","")=="back","默认不上车")
	var air:float=s.run.remaining
	check(air<fuel,"走到船坞没有补气")
	var seen:=Stop.ticket(s)
	var before:Dictionary=s.inv.dump().duplicate(true)
	for n in 26: g.step(.016)
	check(g.world.player._direction==1 and g.world.player._phase=="idle","老雷站住向司机说话")
	await _scene("cab-"+mode)
	await _tug(37.,false)
	await _tug(116.,true,"pull-"+mode)
	check(g.panel.arg=="crates" and s.away() and s.inv.dump()==before,"停手仍在船坞")
	key(KEY_ESCAPE)
	g.command(Stop.RIDE)
	check(not g.panel.visible and s.away() and s.run.remaining<=air,"退回街上不能迟到提交")
	await _scene("cancel-"+mode)
	_copy_state("船坞")
	key(KEY_E)
	if g.panel.arg!="crates":
		check(false,"可再敲门")
		return
	g.panel.card.set_meta("truck_receipt",[1,1,2,"keeper"])
	g.command(Stop.RIDE)
	check(s.away() and not g.panel.visible and s.day.cash==cash,"票过期不能走")
	key(KEY_E)
	if g.panel.arg!="crates":
		check(false,"还能重访")
		return
	_fit("还九号箱 "+mode)
	if mode=="normal": await _tug(129.,false)
	elif mode=="ink": hit(Stop.RIDE)
	else:
		key(KEY_RIGHT)
		key(KEY_ENTER)
	check(not s.away() and s.day.raid=="returned" and s.day.hour==22 and s.flow.can_leave(s)!="","同一趟结束 "+mode)
	g.command(Stop.RIDE)
	check(Stop.board(s,seen)=="" and s.day.cash==cash and t.platform.is_empty(),"不重付、不记长街站")
	_copy_state("还箱")
	for n in 24: g.step(.016)
	await _scene("home-"+mode)
	check(s.facilities.production.bakery.crate_at_home(s),"还箱后再看票")
	_at(1164)
	g.show_page("facilities","use:"+id)
	hit("facility/dock_open:"+id)
	_fit("晚班签收 "+mode)
	await _scene("receipt-"+mode)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)

func _tomorrow(s)->void:
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.body.consume(100,1500)
	check(s.close_day()=="","睡到第二天")

func _regular()->void:
	const Landed=preload("res://shop/landed_goods.gd")
	var id:=_bench()
	var s=g.s
	var f=s.facilities
	var b=f.production.bakery
	g._apply_access({"large":false,"ink":false,"quiet_motion":false,"show_keys":false})
	g.world.markers=false
	# 沙盒的第八晚押货人在吊机旁，分洪闸是普通值班柜，不改锁和巡逻。
	s.day.day=6
	_load(id)
	check(not b.crate_at_home(s),"早班发车，空箱不在炉边")
	_tomorrow(s)
	_at(1164)
	check(b.crate_at_home(s),"没出门，隔天也还箱")
	_load(id)
	check(b.schedule(s,id,b.quote(s,id,2),true)=="","两车签收，谈定常供")
	check(f._grant(s,{"bread":4},81,"炉",{"basis":68},"谷物","kitchen")=="","常供四个")
	_tomorrow(s)
	check(s.day.day==8 and b.trips==3 and b.received_today(s) and b.count==4 and not b.crate_at_home(s),"早班签收四个")
	var cash:int=s.day.cash
	check(s.day.receipts[-2].amount==128 and s.day.receipts[-1].amount==-12,"一趟实收 116 G")
	b.morning(s)
	check(s.day.cash==cash and b.trips==3,"重进不再收款")
	_night()
	var t=s.harbor.trail
	# 站牌是先前长街的去向。回空车不负责接驳，不应覆盖它。
	t.arrive("berth")
	var old:={"line":0,"index":Roads.PLATFORM}
	t.platform=old.duplicate()
	_visit("sluice",1017,Sections.sections.sluice.box)
	var machines:Array=s.inv.list_at(Landed.SLUICE).filter(func(it): return it.kind=="dynamo")
	check(machines.size()==1,"分洪闸原件")
	if machines.size()!=1: return
	var uid:String=machines[0].id
	var quality:int=machines[0].q
	key(KEY_E)
	for n in 500:
		if not g.panel.pack or not s.inv.field.concealed(uid): break
		g.step(.075)
	check(g.panel.pack!=null and not s.inv.field.concealed(uid) and s.inv.items[uid].loc==Landed.SLUICE,"翻柜不代拿 "+g.panel.page+" / "+g.world.nearby())
	if not g.panel.pack: return
	g.panel.pack._center_on(uid)
	g.panel.pack._quick(uid)
	key(KEY_ESCAPE)
	# 关门壳走真实帧，不能把数百步逻辑和一趟车塞进合页的同一帧。
	await create_timer(.28).timeout
	check(s.inv.items[uid].loc=="bag" and s.inv.items[uid].home==Landed.SLUICE,"4.6 千克背在身上")
	var gate:Dictionary=t.gates().trail_drydock
	_visit("sluice",gate.x,Sections.floor_at("sluice",gate))
	var air:float=s.run.remaining
	s.harbor.TrailRun.cross(s,"trail_drydock")
	g._sync(true)
	check(t.at=="drydock" and t.road.is_empty() and s.run.remaining==air and Stop.waiting(s),"沿分洪闸东口走到船坞，没有换罐")
	g.world.request(Stop.PLACE)
	for n in 300:
		g.step(.016)
		if g.world.goal=="": break
	check(g.panel.arg=="crates" and s.run.remaining<air,"常供的车也能捎人")
	if g.panel.arg!="crates": return
	var seen:=Stop.ticket(s)
	s.run.shaken=1.
	check(Stop.board(s,seen)=="" and s.away(),"受击时不能搭车")
	s.run.shaken=0.
	var left:float=s.run.remaining
	s.run.remaining=0.
	check(Stop.board(s,seen)=="" and s.away(),"滤罐耗尽不能借车脱身")
	s.run.remaining=left
	g._background(true)
	g.command(Stop.RIDE)
	check(g.paused and s.away() and s.inv.items[uid].loc=="bag","失焦不带走货")
	g._background(false)
	key(KEY_ESCAPE)
	check(not g.paused and s.away(),"恢复仍在原地")
	if g.panel.arg!="crates": key(KEY_E)
	if g.panel.arg!="crates":
		check(false,"失焦后可重访")
		return
	_copy_state("常供带货")
	hit(Stop.RIDE)
	check(not s.away() and s.day.raid=="returned" and b.crate_at_home(s),"乘车回铺")
	check(t.platform==old and s.day.cash==cash and b.trips==3,"原站未动，不扣第二份脚钱")
	var it:Dictionary=s.inv.items[uid]
	check(it.get("landed_from","")==Landed.SLUICE and it.q==quality,"防潮包保住原机和品相")
	_copy_state("带机回店")
	_at(785)
	for n in 30: g.step(.016)
	await _scene("empty-box")
	check(f._grant(s,{"bread":3},78,"炉",{"basis":51},"谷物","kitchen")=="","明早还差一只")
	_tomorrow(s)
	check(b.station==id and b.trips==3 and b.checked==9 and not b.received_today(s) and b.crate_at_home(s),"常供缺一整车不动")
	_night()
	_visit("drydock",Stop.STOP)
	check(not Stop.waiting(s) and not g.world.places.has(Stop.PLACE),"缺货当晚没有返程车")
	_copy_state("常供停趟")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	g._apply_access({"show_keys":false,"quiet_motion":true})
	g.world.markers=false
	await _empty()
	for mode in ["normal","large","ink"]: await _ride(mode)
	await _regular()
	g.queue_free()
	await create_timer(.15).timeout
	print("Return trip ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<78))
