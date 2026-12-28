extends "res://tests/loot_variants.gd"
## 沙盒进入实景，用真实窗口坐标操作。-- --shots 将对照图保存至隔离的 APPDATA。
const Locations=preload("res://world/locations.gd")
const STYLES:={"fridge":"fridge","pantry":"cupboard","closet":"wardrobe","cold":"cold","galley":"cupboard",
	"villa_store":"greenhouse","salon_store":"drinks","dorm_store":"wardrobe","sewer_store":"hanging_net",
	"sewer_secret":"catch_basket","waybox_0_28":"manhole"}
const HANDS:={"hanging_net":Vector2(.5,.78),"catch_basket":Vector2(.5,.23),"manhole":Vector2(.3,.5),
	"cold":Vector2(.5,.7),"fridge":Vector2(.865,.54)}
const AXIS:={"hanging_net":Vector2.UP,"catch_basket":Vector2.DOWN,"manhole":Vector2.RIGHT,
	"cold":Vector2.UP,"fridge":Vector2.LEFT}

func _place(id:String) -> String:
	var s=g.s
	var h=s.harbor
	var t=h.trail
	var loc:=id
	if id.begins_with("waybox_"):
		t.arrive("pump")
		TrailRun.Roads.enter(s,0,true)
		t.road.index=id.get_slice("_",2).to_int()
		s.level=TrailRun.Decks.street(s)
		TrailRun.Roads._arrive(s)
		s.feet=Vector2(TrailRun.places(s)[loc][0],765-150*s.level)
	elif id in Locations.RAID or id in Locations.FERRY:
		var apartment:=id in Locations.RAID
		var site:="apartment" if apartment else "ferry"
		if h.area!=site:
			for zone in t.SEGMENTS:
				if t.SEGMENTS[zone].site!=site: continue
				t.arrive(zone)
				TrailRun._change(s,site,h.BACK_DOORS[site])
				break
		var prop:Array=Locations.RAID[id] if apartment else Locations.FERRY[id]
		s.level=prop[1]
		s.feet=Vector2(prop[0],765-150*s.level)
	else:
		t.arrive(id)
		var row:Dictionary=t.current()
		loc=row.bin
		s.level=TrailRun.Layout.sections[id].box
		s.feet=Vector2(row.box,765-150*s.level)
		TrailRun._land(s)
	g._sync(true)
	for i in 9: g.step(1./60.)
	return loc

func _motion(at:Vector2) -> void:
	var move:=InputEventMouseMotion.new()
	move.position=at
	move.global_position=at
	move.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true)

func _dismiss() -> void:
	key(KEY_ESCAPE)
	for child in g.overlay.get_children():
		if child is Crate.Closing and not child.is_queued_for_deletion(): child._process(.30)

func _kitchen(loc:String) -> void:
	var w=g.world
	ok(w.nearby()==loc,loc+" 靠近正确实物")
	for id in ["fridge","pantry"]:
		var bounds:Rect2=Locations.OBJECTS[id]
		for x in [bounds.position.x+2.,bounds.get_center().x,bounds.end.x-2.]:
			ok(w.at_pointer(Vector2(x,580))==id,"厨房柜门可点 "+id)
	key(KEY_E)
	ok(g.panel.page=="pack" and g.panel.arg==loc,"E 键打开 "+loc)
	_dismiss()
	var other:="fridge" if loc=="pantry" else "pantry"
	mouse(w.stage.to_global(w.pin(other)))
	for frame in 120:
		g.step(1./60.)
		if w.goal=="": break
	ok(g.panel.page=="pack" and g.panel.arg==other,"隔柜点开 "+other)
	_dismiss()
	mouse(w.stage.to_global(w.pin(loc)))
	for frame in 120:
		g.step(1./60.)
		if w.goal=="": break
	ok(g.panel.page=="pack" and g.panel.arg==loc,"点回 "+loc)
	_dismiss()

func _empty_net(loc:String) -> void:
	var inv=g.s.inv
	g.interact(loc)
	var p=g.panel.pack
	p.set_process(false)
	var shell=p._crate
	ok(shell.stocked,loc+" 网中有货")
	for item in inv.list_at(loc): inv.remove(item.id)
	_dismiss()
	ok(not shell.stocked,loc+" 取空后原网收拢")
	g.interact(loc)
	p=g.panel.pack
	p.set_process(false)
	ok(not p._crate.stocked and inv.list_at(loc).is_empty(),loc+" 空网复访不重生")
	await shot("sewer_store-empty")
	_dismiss()
	var id:String=inv.add("screw",loc,45,"测试")
	g.interact(loc)
	ok(id!="" and g.panel.pack._crate.stocked,loc+" 存回后恢复网兜")
	_dismiss()

func _try(id:String) -> void:
	var loc:=_place(id)
	var style:String=STYLES[id]
	var s=g.s
	var stock:Array=s.inv.list_at(loc).duplicate(true)
	ok(not stock.is_empty(),loc+" 已备货")
	if snap:
		var at:Vector2=s.feet
		s.feet.x+=111.
		g._sync(true)
		await shot(id+"-site")
		s.feet=at
		g._sync(true)
	if loc in ["fridge","pantry"]: _kitchen(loc)
	travel(loc,"pack")
	if g.panel.page!="pack": return
	var p=g.panel.pack
	p.set_process(false)
	ok(p._crate.style==style and p._crate.phase==0.,loc+" 原样式")
	var title:String=p._container_title(loc,p.NAMES.get(loc,"箱边散落物"))
	ok(title==TrailRun.Receptacles.label(loc),loc+" 箱内标题和现场一致")
	await shot(id+"-closed")
	var r:Rect2=p._windows[loc].rect.grow(7)
	var center:Vector2=r.position+r.size*HANDS.get(style,Vector2(.425,.515))
	var delta:Vector2=r.size*AXIS.get(style,Vector2.LEFT)*(.28 if style in AXIS else .16)
	point(center,true)
	p._process(.26)
	ok(p._crate.pulling and p._crate.phase==0.,id+" 拉手可抓")
	if id=="pantry" and p.search:
		var left:float=s.run.remaining
		var prior:Dictionary=s.inv.field.examined.duplicate()
		g.step(.33)
		ok(is_equal_approx(left-s.run.remaining,.33) and s.inv.field.examined==prior,"抓住柜门还没拉开时只耗气，不隔门翻找")
		ok(p.search._heard=="","柜门没拉开，巡逻听不到翻找声")
	_motion(center-delta)
	ok(p._crate.phase==0.,id+" 反向不误开")
	_motion(center+delta)
	ok(p._crate.phase>.24 and p._crate.phase<.55 and p._held=="",id+" 顺向操作")
	await shot(id+"-grip")
	point(center+delta,false)
	p._process(1.)
	ok(p._crate.phase==1. and not p._crate.pulling and p._held=="",id+" 松开不拿物")
	if id=="pantry" and p.search:
		g.step(.05)
		ok(p.search._heard!="" and p.search._heard==p.search.current(s.inv),"松开柜门开始翻找才惊动巡逻")
	await shot(id+"-open")
	_dismiss()
	ok(g.panel.page=="" and stock==s.inv.list_at(loc),loc+" 键盘返回")
	g.interact(loc)
	p=g.panel.pack
	p.set_process(false)
	point(center,true)
	ok(p._crate.pulling,id+" 再开")
	p.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	point(center,false)
	ok(not p._crate.pulling and p._held=="" and stock==s.inv.list_at(loc),loc+" 失焦")
	_dismiss()
	g.interact(loc)
	p=g.panel.pack
	p.set_process(false)
	point(center,true)
	mouse(center,MOUSE_BUTTON_RIGHT)
	point(center,false)
	ok(not p._crate.pulling and p._held=="" and stock==s.inv.list_at(loc),loc+" 右键停手")
	_dismiss()
	g.interact(loc)
	p=g.panel.pack
	p.set_process(false)
	point(center,true)
	_motion(center+delta)
	_dismiss()
	point(center,false)
	ok(g.panel.page=="" and stock==s.inv.list_at(loc),loc+" 拖动中取消回现场")
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	g.interact(loc)
	ok(g.panel.pack._crate.phase==1.,loc+" 减弱动态")
	_dismiss()
	g._apply_access({})
	if style=="hanging_net": await _empty_net(loc)
	if id in ["closet","galley"]: TrailRun._change(s,"street",s.harbor.trail.current().door)

func play() -> void:
	snap=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.instant=true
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
	ok(s.enter("trail")=="","从铺门出发")
	for id in STYLES: await _try(id)
	g.queue_free()
	await process_frame
	print("Local containers ",n," checks, ",fail," failed")
	quit(int(fail>0 or n<125))
