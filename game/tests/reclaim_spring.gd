extends "res://tests/street_salvage.gd"
## 从打票机拆发条，回店改装分拣台。投料、整批领取和授权续做均走真实按键与鼠标。
const Catalog=preload("res://shop/facility_catalog.gd")
const Jaw=preload("res://ui/spring_jaw.gd")
const UNIT:="unit_1"

func _parts(need:Dictionary,loc:="bag")->Array:
	var ids:=[]
	for kind in need:
		for n in need[kind]:
			var id:String=g.s.inv.add(kind,loc,65,"备料")
			check(id!="","放入 "+kind)
			if id!="":
				g.s.inv.items[id].cost=5
				ids.append(id)
	return ids

func _stand()->void:
	var s=g.s
	s.level=1
	s.feet=Vector2(s.facilities.approach(s.facilities.units[UNIT]),615)
	g._sync(true)
	settle()

func _guards(uid:String)->void:
	var s=g.s
	var f=s.facilities
	var offer:Dictionary=f.spring_offer(s,UNIT)
	var it:Dictionary=s.inv.items[uid]
	check(offer.get("part",{})==it,"分拣台识别夜探原件")
	for pair in [["marked",true],["personal",true],["lock",true],["order_tags",["trial"]],["cost",0]]:
		it[pair[0]]=pair[1]
		check(not f.spring_offer(s,UNIT) and f.fit_spring(s,UNIT,offer)!="","保护 "+pair[0])
		it.erase(pair[0])
	s.inv.held=uid
	check(not f.spring_offer(s,UNIT),"手里拿着的不能自动选")
	s.inv.held=""
	var source:String=it.landed_from
	it.landed_from=""
	check(not f.spring_offer(s,UNIT),"来历不明的发条不能用")
	it.landed_from=source
	s.feet.x-=180
	check(not f.spring_offer(s,UNIT) and f.fit_spring(s,UNIT,offer)!="","不能隔空装发条")
	s.feet.x+=180
	s.market.orders.trial={"id":"trial","name":"裁缝","kind":"spring","min_q":1,"qty":1,"due":s.day.day+1}
	check(not f.spring_offer(s,UNIT),"不动最后一根能交货的发条")
	s.market.orders.erase("trial")
	s.day.day+=1
	check(f.fit_spring(s,UNIT,offer)!="","隔夜不得沿用旧报价")
	s.day.day-=1
	if offer.trained:
		check(f.auto_set(s,UNIT,"kits",2)=="" and not f.spring_offer(s,UNIT),"自动补货时不能改装")
		check(f.auto_stop(s,UNIT)=="" and f.spring_offer(s,UNIT)==offer,"停机后再改")

func _seen(text:String)->bool:
	return g.panel.find_children("*","Label",true,false).any(func(l):return l.is_visible_in_tree() and text in l.text)

func _save(tray:bool)->void:
	var data:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	var copy:=Session.new()
	var ok:=copy.restore(data.duplicate(true))
	check(ok,"同版读回 "+copy.restore_issue)
	if not ok: return
	var f=copy.facilities
	check(f.units[UNIT].return_spring and f.output(UNIT).out.kit==3,"续玩后仍是三份")
	check(Catalog.machine_recipe(f.units[UNIT],"kits").out.kit==3,"装簧后的实物产量续玩一致")
	if tray:
		check(f.claim(copy,UNIT)=="" and f.claim(copy,UNIT)!="" and copy.inv.count_kind("kit")==3,"读回托盘只领一次")
	for value in [null,1,"true"]:
		var bad:=data.duplicate(true)
		if value==null: bad.facilities.units[UNIT].erase("return_spring")
		else: bad.facilities.units[UNIT].return_spring=value
		check(not Session.new().restore(bad),"拒绝缺损的回位簧记录")

func _visit(mode:String)->void:
	g.command("new")
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":true,"show_keys":false})
	var s=g.s
	var f=s.facilities
	s.flow.stage="trading"
	s.flow.rank=1
	s.flow.flags={"mobile":true,"bag":true,"read_tip":true,"sale_days":2,"last_sale":3}
	s.inv.opening_kit=false
	s.day.day=4
	s.day.cash=260
	s.day.shop="closed"
	s.flow.acknowledged=4
	s.level=1
	s.feet=Vector2(1164,615)
	check(f.buy(s,"reclaim")=="" and s.day.cash==50,"买下分拣台图纸")
	check(f.place(s,"reclaim",_parts(Catalog.PLANS.reclaim[3]),1164,1,1,false)=="","摆下分拣台")
	if not f.units.has(UNIT): return
	var u:Dictionary=f.units[UNIT]
	var old:String=s.inv.add("spring","bag",15,"旧发条")
	check(old!="" and not f.spring_offer(s,UNIT),"普通发条不能冒充夜探货")
	s.inv.remove(old)
	var trained:=mode!="ink"
	if trained: check(f.start(s,UNIT,"kits",_parts(Catalog.LINES.kits[0]))=="","亲手试做旧配方")
	s.body.consume(100,1500)
	check(s.close_day()=="","安装后过一夜")
	_stand()
	if trained: check(f.claim(s,UNIT)=="" and s.inv.count_kind("kit")==2 and f.auto_info(s,UNIT).amount==2,"原机一批两份")
	for it in s.inv.list_at("bag"):
		if it.kind=="kit": s.inv.remove(it.id)
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.feet=Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="","沿街出发")
	var t=s.harbor.trail
	place("booth",t.SEGMENTS.booth.box,Sections.sections.booth.box)
	settle()
	var row:Dictionary=t.current()
	var original:Dictionary=s.inv.list_at(row.bin)[0].duplicate(true)
	var uid:String=original.id
	key(KEY_E)
	check(on_item(row.bin) and original.kind=="spring" and _seen("分拣台"),"在打票机上看到发条和去处")
	await shot("punch-"+mode)
	use_key(true)
	settle(90)
	use_key(false)
	check_return(original)
	s.finish(true)
	check(s.inv.items[uid].get("landed_from")==row.bin,"带回同一根发条")
	_stand()
	_guards(uid)
	key(KEY_E)
	var open:="facility/spring:"+UNIT+":"+uid
	var accept:="facility/fit_spring:"+UNIT+":"+uid
	check(button(open)!=null,"走近按 E 可以改装 "+g.panel.page+" "+g.panel.arg)
	await shot("before-"+mode)
	if not button(open): return
	press(open)
	if not g.panel.card is Jaw:
		check(false,"取到爪槽和原件")
		return
	var jaw=g.panel.card
	var coil:=Jaw.REST.get_center()
	var slot:=Jaw.SEAT.get_center()
	var crank:Vector2=jaw.handle()
	var full:Vector2=jaw.handle(1.)
	check(button(accept)!=null and button(accept).disabled and button("jaw_seat").has_focus() and original.origin in jaw._stamp and "取不下来了" in jaw._warning,"认得原件，默认不压铆")
	check(("自动补货" in jaw._warning)==trained,"第一次做修理包前不抢先介绍自动补货")
	check(g.panel._choices.all(func(b):return b.text=="" and b.accessibility_name!="") and not g.panel._motion,"仅实物，保留读屏，不拖整页")
	await shot("open-"+mode)
	g.command(accept)
	mouse(crank,true)
	_hand_at(full,true)
	mouse(full,false)
	check(not u.return_spring and s.inv.items.has(uid),"空压不装")
	mouse(coil,true)
	_hand_at(Vector2(796,520),true)
	await shot("lift-"+mode)
	mouse(Vector2(1140,746),false)
	check(not jaw._seated and s.inv.items.has(uid),"滑出爪槽回到原料位")
	mouse(coil,true)
	_hand_at(slot,true)
	mouse(slot,false)
	check(jaw._seated and not button(accept).disabled and s.inv.items.has(uid),"试装仍能取回原件")
	await shot("confirm-"+mode)
	g.command(accept)
	click(crank)
	check(not u.return_spring and s.inv.items.has(uid),"只点一下摇臂和旧命令都不装")
	mouse(crank,true)
	_hand_at(jaw.handle(.54),true)
	check(absf(jaw._grip-.54)<.01 and not u.return_spring,"手柄跟手")
	mouse(jaw.handle(.54),false)
	check(jaw._grip==0. and not u.return_spring,"压到一半松手，原位弹回")
	click(slot)
	check(not jaw._seated and s.inv.items.has(uid),"试装件能拿回桌面")
	key(KEY_ESCAPE)
	check(button(open)!=null and button(open).has_focus() and s.inv.items.has(uid),"取消回到原位，不扣料")
	press(open)
	key(KEY_ENTER)
	key(KEY_RIGHT)
	use_key(true)
	s.inv.items[uid].marked=true
	use_key(false)
	check(not u.return_spring and s.inv.items.has(uid) and "留着" in g.notice.text,"临时留货，旧确认不得扣除")
	await shot("reserved-"+mode)
	s.inv.items[uid].erase("marked")
	g.panel.clear()
	_stand()
	click(g.world.stage.to_global(f.bounds(UNIT).get_center()),MOUSE_BUTTON_RIGHT)
	check(g.panel.arg=="manage:"+UNIT and button(open)!=null,"右键管理也能改装")
	press(open)
	click(slot,MOUSE_BUTTON_RIGHT)
	check(g.panel.arg=="manage:"+UNIT and button(open).has_focus(),"返回右键管理的原位")
	press(open)
	click(coil)
	mouse(crank,true)
	_hand_at(full,true)
	g._background(true)
	g.command(accept)
	g._background(false)
	mouse(full,false)
	check(g.panel.card is Jaw and g.panel.card._seated and not g.panel.card._grab and s.inv.items.has(uid),"切出保留试装，放开摇臂")
	key(KEY_ESCAPE)
	g.command(accept)
	check(not u.return_spring and s.inv.items.has(uid),"失焦打断，不得重放确认")
	g.panel.clear()
	_stand()
	key(KEY_E)
	press(open)
	if not button(accept): return
	if mode=="normal":
		mouse(coil,true)
		_hand_at(slot,true)
		mouse(slot,false)
		mouse(crank,true)
		_hand_at(full,true)
		check(not u.return_spring and s.inv.items.has(uid),"到止点未松手")
		await shot("press-"+mode)
		mouse(full,false)
	else:
		key(KEY_E)
		key(KEY_RIGHT)
		check(button(accept).has_focus(),"键盘移到摇臂")
		use_key(true,KEY_ENTER)
		await shot("press-"+mode)
		use_key(false,KEY_ENTER)
	g.command(accept)
	check(u.return_spring and not s.inv.items.has(uid) and f.auto_set(s,UNIT,"kits",3)!="","实物用掉一次，改装后先手做")
	check(Catalog.recipe("kits",1).out.kit==2,"改装不会影响其他分拣台")
	check(button("facility/fill:"+UNIT+":kits").has_focus(),"改装后光标指向修理包")
	await shot("after-"+mode)
	var ids:=_parts(Catalog.LINES.kits[0])
	press("facility/fill:"+UNIT+":kits")
	press("facility/select:"+UNIT)
	await shot("draft-"+mode)
	press("facility/commit:"+UNIT)
	check(u.batch and u.batch.basis==20 and u.batch.left==1 and f.output(UNIT).out.kit==3,"四件料做三份，成本守恒")
	check(ids.all(func(id):return not s.inv.items.has(id)),"投料只扣一次")
	if not u.batch: return
	_save(false)
	key(KEY_ESCAPE)
	s.body.consume(100,1500)
	check(s.close_day()=="","归来后开工，隔日做好")
	_stand()
	_save(true)
	key(KEY_E)
	check(_seen("斧头") and _seen("补焊"),"领取前看得到整备用途")
	await shot("tray-"+mode)
	var filler:=[]
	while s.inv.room_for("screw","bag")=="": filler.append(s.inv.add("screw","bag",60,"零件"))
	press("facility/claim:"+UNIT)
	check(u.batch and s.inv.count_kind("kit")==0 and not f.auto_info(s,UNIT),"满包不发半批、不开放自动补货")
	await shot("full-"+mode)
	for part in filler: s.inv.remove(part)
	press("facility/claim:"+UNIT)
	g.command("facility/claim:"+UNIT)
	check(s.inv.count_kind("kit")==3 and f.auto_info(s,UNIT).amount==3,"亲领整批，授权三份续做")
	var basis:=0
	for it in s.inv.list_at("bag"):
		if it.kind=="kit": basis+=it.cost
	check(basis==20,"三份共摊原料成本，不复制进价")
	await shot("claimed-"+mode)
	var axe:String=s.inv.add("fire_axe","bag",70,"短柄斧")
	s.inv.items[axe].uses_left=1
	# 沿用旧港广播室第二笔订货规格，检查两份留单和一份自用能并行。
	var buyer:Dictionary=s.market.PARTNERS.engineer
	var terms:Array=buyer.cycle[1]
	s.market.orders.trial={"id":"trial","name":buyer.name,"kind":terms[0],"qty":terms[1],"min_q":terms[2],"due":s.day.day+1}
	var offer:=Craft.repair_offer(s,s.inv.items[axe])
	check(Craft.mend(s,offer)=="" and s.inv.count_kind("kit")==2 and not s.inv.items[axe].has("uses_left"),"用一份修好下夜的斧子")
	check(s.market.pickup_ready(s,s.market.orders.trial) and not Craft.spare(s,"kit"),"余下两份够交单，不拿去修第二件")
	s.market.orders.erase("trial")
	s.power.energy=2
	var cabinet:=_parts(Catalog.LINES.kits[0],"kitchen")
	s.inv.items[cabinet[0]].marked=true
	check(f.auto_set(s,UNIT,"kits",3)=="" and not u.batch and s.power.energy==2,"柜里少一颗能用的螺丝就先不开工")
	check(f.auto_stop(s,UNIT)=="" and cabinet.all(func(id):return s.inv.items.has(id)),"留货、原料和储能全保留")
	s.inv.items[cabinet[0]].erase("marked")
	press("facility/auto_open:"+UNIT)
	key(KEY_3)
	key(KEY_ENTER)
	await shot("auto-"+mode)
	press("facility/auto_set:"+UNIT)
	check(u.batch and u.batch.has("auto") and s.power.energy==1,"自动同样一批扣一点储能")
	key(KEY_ESCAPE)
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.body.consume(100,1500)
	check(s.close_day()=="","自动补货过夜")
	f.next_day(s,"晴天")
	check(s.inv.list_at("kitchen").filter(func(it):return it.kind=="kit").size()==3 and s.power.energy==1,"次晨仅入柜一批三份")
	_stand()
	check(f.auto_stop(s,UNIT)=="" and f.stow(s,UNIT)=="","停机收纳")
	var data:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var saved:=Session.new()
	check(saved.restore(data.duplicate(true)) and saved.facilities.units[UNIT].return_spring,"收纳后读回保留改装 "+saved.restore_issue)
	data.facilities.units[UNIT].erase("return_spring")
	check(not Session.new().restore(data),"收纳的分拣台也不得缺少改装记录")
	check(f.place(s,UNIT,[],1164,1,1,false)=="" and u.return_spring,"重摆保留改装")
	check(f.upgrade(s,UNIT,_parts(Catalog.upgrade_cost("reclaim",1)))=="" and Catalog.machine_recipe(u,"kits").out.kit==3,"升阶保留改装")
	_stand()
	key(KEY_E)
	await shot("tier2-"+mode)
	key(KEY_ESCAPE)
	check(f.dismantle(s,UNIT,true)=="" and s.inv.count_kind("spring")==0,"拆机不退发条")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for mode in ["normal","large","ink"]: await _visit(mode)
	g.queue_free()
	await create_timer(.2).timeout
	print("Reclaim spring ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<310))
