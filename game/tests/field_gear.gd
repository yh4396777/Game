extends "res://tests/yard_breach.gd"
## 穿戴、耗用、受力、装具互斥、存取档及修理均经真实库存。
const Gear=preload("res://pack/field_gear.gd")

func put(s,kind:String) -> String:
	var uid:String=s.inv.add(kind,"bag",73,"旧货")
	check(uid!="" and s.inv.equip(uid)=="","穿戴 "+kind)
	return uid

func gear_menu(p,uid:String,keyboard:bool) -> void:
	if keyboard:
		for i in g.s.inv.list_at("bag").size():
			key(KEY_RIGHT)
			if p._focus_id()==uid: break
		check(p._focus_id()==uid,"方向键选中装备")
		key(KEY_MENU)
	else:
		p._center_on(uid)
		click(p.get_global_transform()*p._pointer,MOUSE_BUTTON_RIGHT)
	check(not p._menu.is_empty() and p._target==uid,"背包操作落在原件上")

func gear_action(p,op:String,keyboard:bool) -> void:
	var row:int=p._menu.find_custom(func(a):return a[0]==op)
	check(row>=0,"菜单提供 "+op+" "+str(p._menu))
	if row<0: return
	if op.begins_with("repair/"):
		check(op.get_slice("/",1)+" G" in p._menu[row][1],"确认前可见本件修理费")
	if keyboard:
		for i in row: key(KEY_DOWN)
		key(KEY_ENTER)
	else:
		var at:Vector2=p.get_global_transform()*(p._menu_origin+Vector2(78,24+48*row))
		click(at)
		if op.begins_with("repair/"):
			var paid:int=g.s.day.cash
			var receipts:int=g.s.day.receipts.size()
			click(at)
			check(g.s.day.cash==paid and g.s.day.receipts.size()==receipts,"同一位置连续点击不重扣费用")
			if p._held!="": key(KEY_ESCAPE)

func pack_gear() -> void:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=9
	s.day.hour=14
	s.day.cash=500
	s.day.shop="closed"
	s.flow.acknowledged=9
	s.level=1
	s.feet=Vector2(524,615)
	var ids:=[s.inv.add("boots","bag",73,"旧货"),s.inv.add("fire_axe","bag",71,"旧货")]
	check(not ids.has(""),"两件待修装备入包")
	if ids.has(""): return
	s.inv.items[ids[0]].uses_left=7
	s.inv.items[ids[1]].uses_left=0
	g._sync(true)
	settle()
	for i in ids.size():
		var keyboard:=i==1
		var uid:String=ids[i]
		var slot:="武器" if keyboard else "脚部"
		var item:Dictionary=s.inv.items[uid]
		var fee:=Gear.fee(s,item)
		var before:int=s.day.cash
		var count:int=s.day.receipts.size()
		key(KEY_TAB if keyboard else KEY_B)
		var p=g.panel.pack
		check(g.panel.page=="pack" and p and p._loc=="bag","快捷键打开背包")
		if not p: return
		gear_menu(p,uid,keyboard)
		gear_action(p,"repair/"+str(fee),keyboard)
		check(fee>0 and s.day.cash==before-fee and s.day.receipts.size()==count+1 and s.day.receipts.back().category=="修理" and s.day.receipts.back().amount==-fee,"现金和账本只结算一笔 "+slot)
		check(Gear.left(s.inv.items[uid])==Gear.LIMIT[item.kind] and s.inv.items[uid].q==73-2*i,"修复原编号且品质不变 "+slot)
		gear_menu(p,uid,keyboard)
		check(not p._menu.any(func(a):return a[0].begins_with("repair/")),"满耐久不再售卖修理")
		gear_action(p,"wear",keyboard)
		check(s.inv.equipped.get(slot)==uid and Gear.ready(s.inv,slot,item.kind) and s.inv.held=="","实际穿戴到"+slot)
		key(KEY_ESCAPE)
		check(not g.panel.visible and s.day.cash==before-fee,"返回现场不另收费")

func trading() -> void:
	var s=Session.new()
	s.start(9357)
	s.day.day=9
	s.day.hour=18
	s.day.cash=5000
	s.day.shop="closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	for site in s.harbor.STREET_DOORS: s.harbor.shortcuts[site]=true
	check(s.enter("subway")=="","进夜市")
	s.level=0
	s.feet=Vector2(760,765)
	var counter=s.records.counter
	var kinds:={}
	for date in range(9,17):
		s.day.day=date
		for it in counter.quotes(s):
			if it.id.begins_with("stock-"): kinds[it.kind]=true
	s.day.day=9
	check(kinds.has_all(Gear.STOCK),"八夜轮货")
	var offers:Array=counter.quotes(s).filter(func(o):return o.kind=="fire_axe")
	check(offers.size()==1,"当日消防斧只有一件")
	if offers.is_empty(): return
	var row:Dictionary=offers[0]
	counter.deal(s,row.id,row.amount)
	counter.deal(s,row.id,row.amount)
	var axe:Dictionary=s.carried("fire_axe")
	check(s.day.cash==5000+row.amount and axe and axe.cost==-row.amount,"单次扣款")
	if not axe: return
	check(s.inv.equip(axe.id)=="" and Gear.left(axe)==24,"夜市购入能直接使用")
	axe=s.inv.items[axe.id]
	axe.uses_left=1
	check(Gear.spend(s.inv,"武器","fire_axe") and not s.run.encounter.axe(s),"最后一次后失效")
	check(not Gear.spend(s.inv,"武器","fire_axe") and Gear.left(axe)==0,"耐久不为负")
	check(s.inv.unequip("武器")=="" and Gear.fee(s,axe)==0,"不能现场修理")
	var save:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var copy=Session.new()
	check(copy.restore(save) and Gear.left(copy.inv.items[axe.id])==0,"损坏和原编号读回")
	check(not Gear.valid({"kind":"fire_axe","uses_left":25}) and not Gear.valid({"kind":"boots","uses_left":.5}) and not Gear.valid({"kind":"cup","uses_left":1}),"拒绝错误耐久")
	s.finish(true)
	axe=s.inv.items[axe.id]
	var price:=Gear.fee(s,axe)
	var before:int=s.day.cash
	check(price>0 and Gear.repair(s,axe.id,price+1)!="" and s.day.cash==before,"报价已变不收费")
	check(Gear.repair(s,axe.id,price)=="" and Gear.left(axe)==24 and axe.q==70,"在店内修复且品质不变")
	check(Gear.repair(s,axe.id,price)!="" and s.day.cash==before-price,"二次点击不重复收费")
	check(Session.new().restore(JSON.parse_string(JSON.stringify(s.dump()))),"修理后读档")
	var depot=Session.new()
	depot.start(9357)
	preload("res://tests/trading_fixture.gd").prepare(depot)
	preload("res://raid/loot_cycles.gd").first_visit(depot,"fringe")
	check(depot.inv.list_at("relay").any(func(a):return a.kind=="fire_axe"),"中继站工具柜实际有斧")

func clothes() -> void:
	start(9)
	var s=g.s
	var boots:=put(s,"boots")
	var hat:=put(s,"cap")
	var coat:=put(s,"raincoat")
	var gloves:=put(s,"gloves")
	var run=s.run
	var enemy:Dictionary={"x":s.feet.x+82.,"floor":s.level,"gone":false,"state":"walk","delay":0.,"dir":-1}
	run.patrols=[enemy]
	run.grace=0.
	run.rest=0.
	var cost:float=run.evade_cost(s)
	var rain:bool=run._raincoat(s)
	check(cost<=4.+4.*s.inv.weight()/float(s.inv.limit()),"靴子降低闪避消耗")
	s.body.stamina=0.
	check(not run.evade(s.feet.x,s.level,1) and Gear.left(s.inv.items[boots])==40,"失败不磨损")
	s.body.stamina=100.
	check(run.evade(s.feet.x,s.level,1) and is_equal_approx(s.body.stamina,100.-cost),"扣实际体力")
	check(Gear.left(s.inv.items[boots])==39 and Gear.left(s.inv.items[coat])==32-int(rain),"雨衣只在生效时计次")
	run.slip=0.
	var previous:float=s.body.stamina
	run._bump(enemy)
	check(is_equal_approx(previous-s.body.stamina,10.) and Gear.left(s.inv.items[hat])==11,"值夜帽缓冲")
	run._bump(enemy)
	check(Gear.left(s.inv.items[hat])==11 and Gear.left(s.inv.items[gloves])==16,"保护期不重复计损")

func exercise() -> void:
	start(9)
	var s=g.s
	place("laundry",810,1)
	var k=g.world.building.keeper
	g.world.facing=1
	for i in 2:
		key(KEY_H)
		settle(4)
		check(not g.world._focus_rect.has_area(),"夜探 H 不恢复提示")
	if s.carried("flashlight").is_empty(): s.inv.add("flashlight","bag",55,"旧手电")
	s.inv.hold(s.carried("flashlight").id)
	settle(20)
	check(k.joints["Light-1"].visible and not s.lit(),"关灯时也能手持")
	key(KEY_L)
	settle(26)
	check(k.joints["Light-1"].visible and s.lit(),"点灯时左手举起")
	await photograph("tool-lamp")
	var blade:=put(s,"fire_axe")
	settle(32)
	check(k.parcel and k.parcel.name=="fire_axe" and k.parcel.visible and k.joints["Light-1"].visible,"义臂持斧左手持灯")
	check(k.grasp.x>.88 and k.grasp.y>.88,"两手握紧")
	await photograph("tool-ready")
	key(KEY_L)
	s.run.patrols=[{"x":s.feet.x+135.,"floor":s.level,"dir":-1,"state":"rest","delay":1.8,"gone":false}]
	s.run.grace=1.
	g._sync(true)
	key(KEY_K)
	settle(11)
	var e=s.run.encounter
	check(e.cycle=="chop" and not e.landed and Gear.left(s.inv.items[blade])==23,"斧的独立前摇")
	var wind:float=k.joints.Sleeve1.rotation.z
	await photograph("tool-lift")
	settle(11)
	check(e.landed and k.joints.Sleeve1.rotation.z>wind+.65,"劈落后接触")
	await photograph("tool-cut")
	settle(30)
	var gun:=put(s,"slug_pistol")
	s.inv.add("pellet","bag",69,"气枪弹")
	s.run.patrols[0].x=s.feet.x+214.
	s.run.patrols[0].state="rest"
	s.run.patrols[0].delay=1.
	s.run.grace=1.
	settle(14)
	check(k.parcel and k.parcel.name=="slug_pistol","换枪后无残留")
	await photograph("tool-pistol")
	key(KEY_K)
	settle(7)
	check(e.cycle=="shot" and Gear.left(s.inv.items[gun])==35 and s.carried("pellet").is_empty(),"远射扣弹和耐久")
	var aim:float=k.joints.Hand1.rotation.z
	await photograph("tool-aim")
	settle(3)
	check(absf(aim-k.joints.Hand1.rotation.z)>.01,"击发后回弹")
	settle(38)
	k.transit="pipe"
	k.perform("up",.26,1,0.,true,false,k.previous_time+.016)
	check(not k.parcel.visible and not k.joints["Light-1"].visible,"攀管让出双手")
	k.transit=""
	check(s.inv.unequip("武器")=="","卸下枪")
	settle(20)
	check(not k.parcel.visible,"手中无残影")

func cutting() -> void:
	for id in Breach.AXE_POINTS:
		var cart:bool=id==Breach.Routes.CART
		if cart:
			# 回空料车在厂内，卡扣属于两间房的捷径。
			start(4)
			var ends:Array=Breach.Routes.PAIRS[id]
			var gate:Dictionary=g.s.harbor.trail.gates(ends[1])["trail_"+ends[0]]
			place(ends[1],gate.x,Sections.base(ends[1]))
			settle(72)
		else: scene(id)
		var s=g.s
		var uid:=put(s,"fire_axe")
		g.notice.hide()
		key(KEY_K)
		var cut:bool=s.harbor.trail.opened.get(id)==Breach.Routes.BROKEN if cart else s.harbor.trail.breaches.has(id)
		check(cut and not g.notice.visible and Gear.left(s.inv.items[uid])==23,id+" 一次按键拆开低位卡扣")
		restore_probe(id+" 挥斧")
	scene("relay")
	var axe:=put(g.s,"fire_axe")
	key(KEY_K)
	check(not g.s.harbor.trail.breaches.has("relay") and Gear.left(g.s.inv.items[axe])==24,"斧头够不到高处")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	trading()
	pack_gear()
	clothes()
	cutting()
	await exercise()
	print("Field gear ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	quit(int(failed>0 or checks<50))
