extends "res://tests/trail_map.gd"
## 连续走过阈值，用世界脚点去取物和回店。图结构的静态检查见 trail_content。
const Session = preload("res://core/session.gd")
const Sections = preload("res://raid/trail_layout.gd")

func settle(frames:=48) -> void:
	for i in frames: g.step(1./60.)

func gate_key(down:bool,code:=KEY_E,echo:=false)->void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=down
	ev.echo=echo
	root.push_input(ev,true)

func pull_bolt()->void:
	check(g.panel.page=="barrier" and not g.panel.card.route.front,"闩在手边，走到门前不会自动开门")
	if g.panel.page!="barrier": return
	gate_key(true)
	settle(45)
	gate_key(false)

func approach(id:String) -> void:
	check(g.world.places.has(id),"缺少现场目标 "+id)
	if not g.world.places.has(id): return
	g.world.request(id)
	for n in 680:
		g.step(1./60.)
		if g.world.goal=="" and not g.world.gate_work: break
	check(g.world.goal=="" and not g.world.gate_work,"未走到 "+id)

func cross_edge(dir:int,target:String) -> void:
	var t=g.s.harbor.trail
	var prior:String=t.at
	for i in 480:
		g.step(1./60.,dir)
		if t.at!=prior: break
	check(t.at==target,"步行到 "+target+" 实际 "+t.at)
	settle(12)

func restore_probe(hint:String) -> void:
	var restored=Session.new()
	var saved:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	var ok:bool=restored.restore(saved)
	check(ok and restored.harbor.roaming and restored.harbor.trail.dump()==g.s.harbor.trail.dump() and restored.level==g.s.level,"读档 "+hint)

func tour() -> void:
	var s=g.s
	var t=s.harbor.trail
	if "--shots" not in OS.get_cmdline_user_args(): return
	for target in ["pump","fish","turntable","forge","kite","chain","tunnel","court","beacon","rooftank","drydock","crane","turbine","sluice"]:
		t.arrive(target)
		s.level=Sections.base(target)
		s.feet=Vector2(818,765-s.level*150)
		s.harbor.TrailRun._land(s)
		g._sync(true)
		settle()
		await shot("street-"+target)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	await process_frame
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
	settle()
	key(KEY_E)
	g.command("depart/trail")
	var t=s.harbor.trail
	check(s.away() and s.harbor.roaming and t.at=="shop","夜晚从店门走出")
	if not s.away():
		quit(1)
		return
	settle()
	await shot("street-shop")
	check(t.gates().keys()==["trail_laundry"] and not g.world.places.has("road_board"),"店前单向沿街出发")
	s.flow.rank=1
	s.flow.flags.sale_days=0
	check(not s.coast.unlocked(s),"未成交、未认人、未解锁街坊")
	approach("street_contact_R")
	check(g.panel.page=="street_talk","邮差停下交谈")
	check(s.feet.x==769. and g.world.facing==1,"留出说话的距离，和邮差相向站立")
	settle(36)
	await shot("street-meeting")
	key(KEY_ESCAPE)
	check(not s.flow.flags.has("street_R"),"先走没告诉邮差门牌")
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	key(KEY_E)
	settle(36)
	await shot("street-meeting-large")
	g._apply_access({"large":false,"ink":false,"quiet_motion":true})
	press("street_accept")
	check(s.flow.flags.get("street_R",false) and not g.panel.visible,"认识街坊")
	check(s.coast.unlocked(s) and not s.coast.available(s) and s.local_trade.progress.is_empty(),"夜里只告诉邮差门牌，回店再交易")
	cross_edge(1,"laundry")
	check(not g.world.places.has("exit") and g.world.places.has("path_site"),"离店没有快捷返回")
	var bin_id:String=t.current().bin
	check(not s.inv.list_at(bin_id).is_empty(),"首次抵达有物资")
	var total:int=s.inv.list_at(bin_id).size()
	approach("path_site")
	check(s.harbor.area=="apartment" and g.world.places.has("to_street"),"从街面进公寓")
	approach("to_street")
	check(s.harbor.area=="street" and t.at=="laundry" and s.feet.x==t.current().door,"原门出楼")
	settle()
	await shot("street-laundry")
	key(KEY_W)
	settle(240)
	check(s.level==2 and s.feet.y==465,"W 走实梯到上层")
	await shot("street-landing")
	restore_probe("楼顶")
	approach("trail_kite")
	check(t.at=="kite" and s.level==Sections.base("kite"),"从晾衣梯到风筝架")
	approach("trail_laundry")
	check(t.at=="laundry" and s.level==2,"回到外廊")
	key(KEY_S)
	settle(240)
	check(s.level==1 and s.feet.y==615,"S 下楼")
	settle()
	var at:Vector2=g.world.stage.to_global(g.world.pin(bin_id))
	check(Rect2(Vector2.ZERO,g.world.CENTER*2.).has_point(at),"柜子在当前视野")
	click(at)
	for n in 250:
		g.step(1./60.)
		if g.panel.visible: break
	check(g.panel.page=="pack" and g.panel.arg==bin_id,"鼠标走近开箱")
	if g.panel.page=="pack":
		key(KEY_F)
		check(s.inv.list_at(bin_id).size()==total,"没摸清前不能直接全取")
		settle(160)
		key(KEY_F)
		key(KEY_ESCAPE)
	var left:int=s.inv.list_at(bin_id).size()
	check(left<total,"取走箱中物资")
	restore_probe("路边箱")
	approach("trail_pump")
	check(g.panel.page=="barrier","第一次要查看钉板门")
	await shot("door-pump")
	key(KEY_ESCAPE)
	approach("bypass_drain")
	check(t.at=="pump" and t.doors.is_empty(),"从排水渠绕过钉板门")
	check(s.run.patrols.size()==1,"泵房有人巡逻")
	if s.run.patrols:
		s.run.patrols[0].gone=true
	approach("trail_laundry")
	pull_bolt()
	check(t.at=="laundry" and t.doors.get("laundry")=="bolt","从泵房里面抽闩")
	check(s.inv.list_at(bin_id).size()==left,"折返不刷箱")
	cross_edge(1,"pump")
	check(s.run.patrols.size()==1 and s.run.patrols[0].gone,"同夜巡逻不再生")
	cross_edge(-1,"laundry")
	cross_edge(-1,"shop")
	approach("exit")
	check(not s.away() and not s.harbor.roaming and s.day.raid=="returned","回到店门结算")
	check(s.coast.available(s) and s.flow.rank==1 and s.flow.flags.sale_days==0,"认人未虚增成交日或店铺等级")
	var cloth:String=s.inv.add("cloth","shelf",68,"旧街")
	var cash:int=s.day.cash
	var quote:int=s.local_trade.quote(s,"R",s.inv.items[cloth])
	for action in ["voyage/sample:R","voyage/send:R:"+cloth,"voyage/deal:R","voyage/gift:R","voyage/tailor"]:
		g.command(action)
	check(quote>0 and s.day.cash==cash and s.inv.items.has(cloth) and s.local_trade.progress.is_empty(),"回店不能隔空卖布、领回礼或叫裁缝")
	g.panel.clear()
	s.flow.rank=2
	check(s.enter("trail")!="","当天不能重开")
	s.day.day+=1
	s.flow.acknowledged=s.day.day
	s.day.raid="fresh"
	s.day.hour=18
	check(s.enter("trail")=="","翌晚再出发")
	g._sync(true)
	cross_edge(1,"laundry")
	check(t.stamps.get(bin_id)==s.day.day-1 and s.inv.list_at(bin_id).size()==left,"修晾衣架的旧料次夜不再添")
	cross_edge(1,"pump")
	check(t.stamps.get(t.current().bin)==s.day.day and not s.inv.list_at(t.current().bin).is_empty(),"泵房次夜照旧补货")
	check(s.run.patrols.size()==1 and not s.run.patrols[0].gone,"次夜重置巡逻")
	# 测试从闩侧回店和读档后双向重走。
	t.arrive("chain")
	s.level=Sections.base("chain")
	s.feet=Vector2(470,765-150*s.level)
	s.harbor.TrailRun._land(s)
	g._sync(true)
	settle()
	key(KEY_E)
	check(t.at=="pump" and t.opened.has("anchor"),"暗门内侧开闩")
	restore_probe("锚链")
	settle()
	key(KEY_E)
	check(t.at=="chain","从泵房一侧反穿")
	await tour()
	g.queue_free()
	await create_timer(.22).timeout
	print("Trail walk ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<33))
