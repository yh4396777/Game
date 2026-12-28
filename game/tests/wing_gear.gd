extends "res://tests/field_gear.gd"
## 密室入口另由 wing_inquiry 从头走通，本项从抵达现场后的实物一直核对到结算。
const Sources := {
	"villa_store":"gloves","dorm_store":"boots","mill_store":"fire_axe",
	"mill_secret":"flashlight","sewer_store":"raincoat","salon_secret":"slug_pistol",
	"tower_store":"cap","tower_secret":"compass"
}

func locate(t,room:String) -> void:
	var row:Dictionary=t.SEGMENTS[room]
	if row.role=="secret":
		for stage in ["evidence","listen","verdict"]: t.arrive(row.wing+"_"+stage)
		t.cases[row.wing]=7
		t.sources[row.wing]=t.Cases.EAR
		t.apparatus[row.wing]=t.Cases.SOLVED[row.wing]
	place(room,row.box,Sections.sections[room].box)

func search_room(room:String,keyboard:bool) -> void:
	start(9)
	var s=g.s
	var inv=s.inv
	var t=s.harbor.trail
	locate(t,room)
	var loc:String=t.current().bin
	var kind:String=Sources[room]
	var found:Array=inv.list_at(loc).filter(func(it): return it.kind==kind)
	check(found.size()==1,room+" 首访原柜唯一 "+kind)
	if found.size()!=1: return
	var uid:String=found[0].id
	var initial:Dictionary=found[0]
	if kind=="slug_pistol": check(inv.list_at(loc).any(func(it): return it.kind=="pellet"),"气枪同柜有弹")
	if keyboard: key(KEY_E)
	else: click(g.world.stage.to_global(g.world.pin(loc)))
	settle(5)
	check(g.panel.visible and g.panel.page=="pack" and g.panel.arg==loc,room+" 现场开箱")
	if not g.panel.visible or g.panel.page!="pack": return
	var p=g.panel.pack
	check(p._crate and p._crate.kind==s.harbor.TrailRun.Receptacles.kind(loc),room+" 保留原开法")
	if room=="salon_secret": await shot("wing-gear-safe")
	p.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	key(KEY_ESCAPE)
	check(not g.panel.visible and inv.items[uid]==initial,room+" 中断不拿物")
	approach(loc)
	for n in 300:
		if not inv.field.concealed(uid): break
		g.step(.1)
	check(not inv.field.concealed(uid),room+" 翻找完才看清装备")
	if room=="salon_secret":
		for frame in 95: g.panel.pack._process(1./60.)
		check(g.panel.pack._crate.phase==1. and inv.items[uid].loc==loc,"柜门已开，武器仍留原格")
		await shot("wing-gear-open")
	key(KEY_F)
	key(KEY_ESCAPE)
	check(inv.items[uid].loc=="bag" and inv.items[uid].home==loc,room+" 主动取到背包")
	check(inv.move(uid,loc)=="" and inv.items[uid]==initial,room+" 还回原格")
	restore_probe(room+" 归还")
	check(inv.move(uid,"bag")=="",room+" 再次拿取")
	key(KEY_B)
	p=g.panel.pack
	if not p:
		check(false,room+" 打开背包")
		return
	gear_menu(p,uid,keyboard)
	gear_action(p,"hold" if kind=="flashlight" else "wear",keyboard)
	key(KEY_ESCAPE)
	var slot:String="" if kind=="flashlight" else inv.SLOTS[inv.wear_slot(kind)]
	if slot=="":
		check(inv.held==uid,room+" 手电在手")
		s.switch_light()
		check(s.lit(),"现场照明")
	else:
		check(inv.equipped.values().has(uid) and inv.items[uid].home==loc,room+" 现场穿戴")
	if Gear.LIMIT.has(kind):
		check(Gear.left(initial)<Gear.LIMIT[kind] and Gear.spend(inv,slot,kind),room+" 使用旧装备")
	var left:=Gear.left(inv.items[uid])
	restore_probe(room+" 携装")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var back=Session.new()
	check(back.restore(saved),room+" 同版续玩")
	if back.inv.items.has(uid):
		back.finish(false)
		var returned:Dictionary=back.inv.items[uid]
		check(returned.loc==loc and returned.home=="" and returned.x==initial.x and returned.y==initial.y and Gear.left(returned)==left,room+" 失败归原箱，保留损耗")
		check(uid not in back.inv.equipped.values() and back.inv.held!=uid and back.harbor.last_return.count==0,room+" 解除临时装备")
		check(Session.new().restore(JSON.parse_string(JSON.stringify(back.dump()))),room+" 撤回后续玩")
	if slot!="":
		var bad:Dictionary=inv.dump()
		bad.field.sources.erase(uid)
		check(not Session.new().inv.restore(bad),room+" 拒读缺少来源的穿戴")
	s.finish(true)
	check(inv.items[uid].home=="" and Gear.left(inv.items[uid])==left and s.harbor.last_return.goods.get(kind)==1 and s.flow.counter_book.arrivals.has(uid),room+" 成功带回原件入账")
	check(Session.new().restore(JSON.parse_string(JSON.stringify(s.dump()))),room+" 结算续玩")
	for day in [9,10,13]:
		s.day.day=day
		s.harbor.TrailRun.populate(s)
		check(not inv.list_at(loc).any(func(it):return it.kind==kind),room+" 不可刷取 "+str(day))
	check(not inv.list_at(loc).is_empty(),room+" 普通物资仍轮换")

func market() -> void:
	for i in Gear.STOCK.size():
		var kind:String=Gear.STOCK[i]
		var s=Session.new()
		s.start(9357)
		s.day.day=9+i
		s.day.hour=18
		s.day.cash=5000
		s.day.shop="closed"
		preload("res://tests/trading_fixture.gd").prepare(s)
		for site in s.harbor.STREET_DOORS: s.harbor.shortcuts[site]=true
		check(s.enter("subway")=="","进废线夜市")
		s.level=0
		s.feet=Vector2(760,765)
		var counter=s.records.counter
		var offers:Array=counter.quotes(s).filter(func(row):return row.id.begins_with("stock-") and row.kind==kind)
		check(offers.size()==1,kind+" 轮换现货")
		if offers.size()!=1: continue
		var row:Dictionary=offers.front()
		var ids:Array=s.inv.items.keys()
		for repeat in 2: counter.deal(s,row.id,row.amount)
		var added:Array=s.inv.list_at("bag").filter(func(it):return it.id not in ids)
		check(added.size()==1 and added[0].kind==kind and s.day.cash==5000+row.amount,kind+" 重复成交只收取一份")
		if added.size()!=1: continue
		var uid:String=added[0].id
		check((s.inv.hold(uid) if kind=="flashlight" else s.inv.equip(uid))=="",kind+" 买来即用")
		var copy=Session.new()
		check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and not copy.records.counter.quotes(copy).any(func(r):return r.id==row.id),kind+" 读档不补货")
		s.finish(false)
		check(s.inv.items[uid].loc in ["bag","worn"] and s.inv.items[uid].home=="",kind+" 已付款物品保留")

func market_ui() -> void:
	start(9)
	var s=g.s
	s.day.cash=5000
	place("tunnel",606,Sections.base("tunnel"))
	approach("path_site")
	approach("broker")
	var desk=g.record_desk
	check(desk.visible and desk.page=="broker","从夜市站台下楼到旧货商")
	if not desk.visible: return
	var rows:Array=s.records.counter.quotes(s)
	var which:=rows.find_custom(func(row):return row.kind=="fire_axe" and row.amount<0)
	check(which>=0,"当夜摊位消防斧有报价")
	if which<0: return
	var intent:="quote:"+str(which)
	for page in 4:
		if intent in desk.allowed: break
		key(KEY_PAGEDOWN)
	for b in desk.controls.get_children():
		if b is Button and b.get_meta("intent","")==intent:
			click(b.get_global_rect().get_center())
			break
	check(desk.selected.get("id")==rows[which].id and s.day.cash==5000,"翻页点选，未成交")
	await shot("wing-market-axe")
	key(KEY_ENTER)
	var axe:Dictionary=s.carried("fire_axe")
	check(not axe.is_empty() and s.day.cash==5000+rows[which].amount,"按键成交，消防斧入包")
	key(KEY_ESCAPE)
	check(not desk.visible,"离开旧货商")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	check(Sources.values().size()==Gear.STOCK.size() and Gear.STOCK.all(func(k):return k in Sources.values()),"覆盖全部夜市装备")
	market()
	for room in Sources: await search_room(room,room.ends_with("store"))
	await market_ui()
	print("Wing gear ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0 or checks<185))
