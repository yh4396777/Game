extends "res://tests/cable_freight.gd"
## 手作台修旧机，装包后在货运绞盘听本站货号，松手、换索和空箱均不发货。

func repair(s) -> String:
	var b=s.bench
	var id:String=s.inv.add("scrap_radio","bag",65,"旧磅房")
	check(id!="" and Life.receiver(s)=="","坏收音机不能报货")
	check(b.receive(s,id)=="","收音机上台")
	if not b.rack.has(id): return ""
	var d:Dictionary=b.rack[id]
	var fault:=""
	for part in d.parts.values():
		if part.broken: fault=part.slot
	var slots:=["screw","cover"]
	if fault=="board": slots.append("plug")
	slots.append(fault)
	check(b.turn(s,id,4.4)=="","松开螺钉")
	for slot in slots: check(b.detach(s,id,slot)=="","拆 "+slot)
	var kit:String=s.inv.add("kit","bag",60,"修理包")
	check(b.mend(s,id,d.original[fault],kit)=="" and not s.inv.items.has(kit),"消耗修理包")
	slots.reverse()
	for slot in slots: check(b.install(s,id,d.original[slot],slot)=="","装 "+slot)
	check(b.turn(s,id,-4.4)=="","合好背盖")
	d.freq=936
	check(not Life.Device.tuned(d),"拧到频率还要试收")
	check(Life.Device.listen(d,1).sound=="radio" and Life.Device.tuned(d),"试收到港务台")
	check(b.pack(s,id)=="" and Life.receiver(s)=="","留在柜里听不到报货")
	check(s.inv.move(id,"bag")=="" and Life.receiver(s)==id,"修好装入背包")
	return id

func arrive_with_radio() -> String:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=17
	s.day.shop="closed"
	s.flow.acknowledged=8
	s.level=1
	s.feet=Vector2(305,615)
	# 此夜二号索的普通货下藏有罗盘，三号索仍只有一个常规货位。
	s.draw_seed=33566
	var uid:=repair(s)
	if uid=="": return ""
	g._sync(true)
	check(s.enter("trail")=="","背着收音机出发")
	var t=s.harbor.trail
	t.arrive(Roads.LINKS[0][0])
	t.road={"line":0,"index":Roads.SPAN+2}
	s.level=Decks.street(s)
	var row:=Life.fixture(s)
	if not row: return ""
	s.feet=Vector2(row.x,765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle(60)
	if g.notice.visible: g.step(g.countdown+.01)
	return uid

func listen(uid:String) -> void:
	var s=g.s
	var t=s.harbor.trail
	var lines:=Life.lines_at_winch(s)
	check(lines.size()==3 and Life.cable(s)==lines[0],"默认挂原索")
	if lines.size()!=3: return
	var radio:Dictionary=s.inv.items[uid].device
	radio.freq=912
	check(Life.lines_at_winch(s).size()==1 and not Life.cable(s,1),"收不到信号只能拉原索")
	check(not s.harbor.TrailRun.haul(s,lines[2]),"收音机失效，不能凭旧货签交货")
	key(KEY_E)
	check(manifest(lines[0].loc) and not button("wire_1"),"失谐时沿用单张货签")
	key(KEY_ESCAPE)
	radio.freq=936
	var stale:Dictionary=lines[1].duplicate()
	stale.day-=1
	check(not s.harbor.TrailRun.haul(s,stale),"拒收昨日货签")
	stale=lines[1].duplicate()
	stale.loc=Roads.bin_id({"line":0,"index":27})
	check(not s.harbor.TrailRun.haul(s,stale) and not s.inv.list_at(stale.loc),"拒绝跨站拉货")
	var bag:int=s.inv.list_at("bag").size()
	var count:int=s.inv.items.size()
	var air:float=s.run.remaining
	for mode in ["normal","large","ink"]:
		g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":false,"show_keys":false})
		g.world.markers=false
		key(KEY_E)
		check(manifest(lines[0].loc) and button("wire_2")!=null and g.audio._radio_target>0.,"港务台报本站三箱")
		if not button("wire_2"): return
		for i in 3:
			var line:Dictionary=lines[i]
			check(line.loc==Roads.bin_id({"line":0,"index":Roads.SPAN+Life.BERTHS[i]}),"只列本站真实货位")
			var row:=button("wire_%d"%i)
			check(R.label(line.loc) in row.accessibility_name,"货号对应原容器")
			check(row.get_global_rect().has_point(g.panel.salvage.Rig.position(i,false)) and row.text=="","实物悬箱可选，旁边不再列操作清单")
			check(g.panel.salvage._tags[i].sample!="harbor_compass","夹层不画到外签")
			for kind in t.cargo(line.loc,s.day.day,s.draw_seed):
				check(s.inv.info(kind).name in row.accessibility_name,"报货和晚间补货一致")
			check(s.inv.info("harbor_compass").name not in row.accessibility_name,"未开箱不报出夹层罗盘")
		key(KEY_RIGHT)
		check(manifest(lines[1].loc),"右键切到二号")
		click(Vector2(1381,172))
		check(manifest(lines[1].loc),"吊索旁的水面不能切索")
		click(g.panel.salvage.Rig.position(2,false))
		check(manifest(lines[2].loc) and button("haul").has_focus(),"点击三号挂索")
		await shot("radio-"+mode)
		key(KEY_LEFT)
		check(manifest(lines[1].loc),"左键回到二号")
		settle(15)
		key(KEY_ESCAPE)
		check(not g.panel.visible and s.inv.items.size()==count and s.run.remaining==air and g.audio._radio_target<0.,"放下即停播，不落货、不扣气")
	key(KEY_E)
	use_key(true)
	settle(18)
	key(KEY_LEFT)
	settle(24)
	use_key(false)
	check(manifest(lines[2].loc) and not g.panel.salvage.holding() and is_equal_approx(air-s.run.remaining,.3),"换索先松手，不能接着拉另一只箱")
	var point:=button("haul").get_global_rect().get_center()
	mouse(point,true)
	settle(21)
	air=s.run.remaining
	g._background(true)
	settle(12)
	g._background(false)
	settle(18)
	mouse(point,false)
	check(manifest(lines[2].loc) and not g.panel.salvage.holding() and s.run.remaining==air,"失焦停手，回来仍在同一号")
	use_key(true)
	settle(106)
	await shot("radio-cross")
	check(manifest(lines[2].loc) and t.due(lines[2].loc,s.day.day),"三号越过停放的箱子，仍没入手")
	key(KEY_ESCAPE)
	use_key(false)
	check(not g.panel.visible and s.inv.items.size()==count,"途中放下不生成物资")
	for line in lines: check(t.due(line.loc,s.day.day),"换索未盖日戳")
	key(KEY_E)
	press("wire_1")
	var loc:String=lines[1].loc
	var goods:Array=s.harbor.TrailRun.manifest(s,lines[1])
	check(goods==["cord","harbor_compass"],"同一张二号货签含常规货与夹层货")
	air=s.run.remaining
	mouse(point,true)
	settle(138)
	await shot("radio-turn")
	settle(101)
	check(manifest(loc) and t.due(loc,s.day.day) and not s.inv.list_at(loc),"拉足四秒才出货")
	settle(1)
	mouse(point,false)
	check(g.panel.page=="pack" and g.panel.arg==loc and is_equal_approx(air-s.run.remaining,4.),"按足时间进入选中货箱")
	if g.panel.page!="pack": return
	var original:Array=s.inv.list_at(loc).duplicate(true)
	check(g.panel.pack._crate.kind==R.kind(loc) and g.panel.pack._crate.phase<1.,"保留原箱开法")
	check(original.map(func(it): return it.kind)==goods and s.inv.list_at("bag").size()==bag,"拉到只补原箱，不自动拿")
	search_freight()
	key(KEY_F)
	key(KEY_ESCAPE)
	check(not s.inv.list_at(loc) and s.inv.list_at("bag").size()==bag+original.size(),"开箱后亲手装包")
	for it in original:
		check(s.inv.items[it.id].loc=="bag" and s.inv.field.sources.get(it.id)==[loc,it.x,it.y,it.rot],"报货装包保留货号与原格 "+it.id)
	key(KEY_E)
	click(g.panel.salvage.Rig.position(1,false))
	check(manifest(lines[0].loc),"原箱位已空，不能点水面选索")
	press("wire_1")
	check(manifest(loc) and button("haul").disabled and "已空" in button("wire_1").accessibility_name,"收走后货号标空")
	if DisplayServer.get_name()!="headless": await create_timer(.35).timeout
	await shot("radio-empty")
	key(KEY_ESCAPE)
	var copy=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and Life.receiver(copy)==uid,"原机原货续玩 "+copy.restore_issue)
	for it in original:
		check(copy.inv.items.has(it.id) and copy.inv.items[it.id]==s.inv.items[it.id] and copy.inv.field.sources.get(it.id)==[loc,it.x,it.y,it.rot],"续玩保留原件、装包格与原格 "+it.id)
	check(Life.cable(copy,1)==lines[1] and not s.harbor.TrailRun.haul(copy,lines[1]),"续玩不可再刷同箱")
	check(t.due(lines[0].loc,s.day.day) and t.due(lines[2].loc,s.day.day),"其余货位仍未动")
	await powered(lines[2])
	s.finish(false)
	check(s.inv.list_at(loc)==original and Life.receiver(s)==uid,"撤回归还原箱原格，收音机仍在包里")

func powered(prior:Dictionary) -> void:
	var s=g.s
	var t=s.harbor.trail
	t.road.index=Roads.SPAN+30
	var supply:=Life.fixture(s)
	check(supply.get("kind")=="supply","本站配电闸")
	if not supply: return
	s.feet.x=supply.x
	g._sync(true)
	settle()
	key(KEY_E)
	check(t.power.has(Life.key(0,t.road.index)),"先亲手拉闸送电")
	t.road.index=prior.origin
	s.feet.x=Life.fixture(s).x
	g._apply_access({"large":true,"ink":true,"quiet_motion":false,"show_keys":false})
	g.world.markers=false
	g._sync(true)
	settle()
	check(not s.harbor.TrailRun.haul(s,prior),"通电后旧手摇货签失效")
	var target:=Life.cable(s,2)
	check(target.powered and target.loc==prior.loc,"同一只箱通电后仍在原处")
	t.stamp(target.loc,s.day.day-1)
	var water:String=s.inv.add("water",target.loc,53,s.harbor.title()+" · "+R.label(target.loc))
	check(water!="" and s.harbor.TrailRun.manifest(s,target)==["water"],"昨日留下的整瓶水仍占唯一货位")
	s.run.remaining=5.
	key(KEY_E)
	var scan:=InputEventMouseMotion.new()
	scan.position=g.panel.salvage._dial.get_global_rect().get_center()
	root.push_input(scan,true)
	g.panel.salvage._check_dial()
	check(g.panel.salvage._dial.inspecting() and g.panel.salvage._air.visible,"指向低余量表才补充实际读数和后果")
	await shot("radio-read")
	scan.position=Vector2(333,808)
	root.push_input(scan,true)
	g.panel.salvage._check_dial()
	check(not g.panel.salvage._dial.inspecting() and not g.panel.salvage._air.visible,"移开后表上不再报秒")
	key(KEY_UP)
	check(button("wire_2").has_focus(),"上键移到第三条货索")
	key(KEY_ENTER)
	check(manifest(target.loc) and button("haul").has_focus(),"回车挂索")
	use_key(true,KEY_ENTER)
	settle(59)
	check(manifest(target.loc) and t.due(target.loc,s.day.day) and g.panel.salvage._dial.low and not g.panel.salvage._air.visible,"未到一秒不盖戳，滤罐只有表针示警")
	await shot("radio-powered")
	settle(1)
	use_key(false,KEY_ENTER)
	check(g.panel.page=="pack" and g.panel.arg==target.loc and is_equal_approx(s.run.remaining,4.),"通电后一秒拉近所选箱")
	check(not t.due(target.loc,s.day.day) and s.inv.list_at(target.loc)==[s.inv.items[water]],"预报与真实余货一致，不额外补货")
	key(KEY_ESCAPE)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	var id:=arrive_with_radio()
	check(id!="","带修好的机器到绞盘旁")
	if id!="": await listen(id)
	g.queue_free()
	await create_timer(.2).timeout
	print("Radio freight ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<65))
