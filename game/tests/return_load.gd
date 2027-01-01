extends "res://tests/street_salvage.gd"
## 现场拆料、箱柜、窄渠和水管共享同一背包，原件放回后也应能续玩。
const Load=preload("res://pack/return_load.gd")
const Charcoal=preload("res://ui/charcoal.gd")
const Landed=preload("res://shop/landed_goods.gd")

func add_part(kind:String) -> String:
	var uid:String=g.s.inv.add(kind,"bag",75,"随身旧货")
	check(uid!="","装入 "+kind)
	return uid

func choose(p,id:String) -> void:
	for n in 60:
		if p._focus_id()==id: break
		key(KEY_RIGHT)
	check(p._focus_id()==id,"方向键选中原件 "+id)

func _body(p,piece:Dictionary,compact:bool) -> String:
	var plan:Dictionary=p._detail_plan(piece,compact)
	return plan.first+"".join(plan.lines)

func studies() -> void:
	start(8)
	var inv=g.s.inv
	var catalog:Dictionary=inv._catalog
	var known:Dictionary={}
	for grade in [1,2,3]:
		for kind in [[],Charcoal.SPECIAL,Charcoal.LIMITED,Charcoal.ORIGINALS][grade]:
			check(catalog.has(kind) and not known.has(kind) and Charcoal.rarity(kind)==grade,"稀缺度只分一次 "+kind)
			known[kind]=grade
	for kind in catalog:
		check((Charcoal.rarity(kind)==3)==(inv.Field.original(kind)!=""),"原件及其改制 "+kind)
	for kind in Charcoal.CROPS:
		check(catalog.has(kind) and Rect2(Vector2.ZERO,Charcoal.PACK.get_size()).encloses(Charcoal.CROPS[kind]),"炭笔样稿裁切 "+kind)
	for kind in Charcoal.POCKET_CROPS:
		check(catalog.has(kind) and Rect2(Vector2.ZERO,Charcoal.POCKET.get_size()).encloses(Charcoal.POCKET_CROPS[kind]),"随身品样稿裁切 "+kind)
	check(Charcoal.rarity("water@empty_tall")==0 and Charcoal.rarity("gloves@braid")==2,"装瓶水和系缆手套")
	var braid:=add_part("gloves")
	inv.items[braid].origin=Landed.BRAID
	inv.items[braid].braided=true
	for kind in ["gloves","spring","screw","lens","watch","wire","cord","cell","coil","soap","patch","old_lcd","dock_badge","spare_filter","cap","kit","oilskin"]:
		add_part(kind)
	check(inv.occupied("bag").size()==20 and inv.add("cup","bag",70,"随身旧货")=="","背包装满")
	var before:Dictionary=inv.items.duplicate(true)
	for style in [[false,false],[true,false],[true,true]]:
		g._apply_access({"large":style[0],"ink":style[1],"quiet_motion":true})
		key(KEY_TAB)
		var p=g.panel.pack
		check(p!=null,"打开满格背包")
		if not p: return
		key(KEY_RIGHT)
		key(KEY_LEFT)
		choose(p,braid)
		check(p._detail_plan(inv.items[braid],false).title==Landed.BRAID and "湿锚链" in _body(p,inv.items[braid],false),"编绳与普通手套有别")
		for piece in inv.list_at("bag"):
			check("带回后" not in _body(p,piece,true),"随身物件不再扣分 "+piece.kind)
		await shot("pack-studies-"+str(int(style[0]))+str(int(style[1])))
		key(KEY_ESCAPE)
		check(inv.items==before,"看物和取消不会改成色")

func limits() -> void:
	start(8)
	var s=g.s
	for i in 3: add_part("metal")
	for i in 4: add_part("cup")
	check(s.inv.weight()==25000 and s.inv.weight()==s.inv.limit() and not Load.overload(s),"正好装满旧挎包")
	check(s.inv.add("screw","bag",50,"随身旧货")=="" and s.inv.weight()==25000,"超过本档限制拒绝增加")
	check(s.inv.upgrade_bag()=="","换大一档")
	add_part("screw")
	check(s.inv.limit()==35000 and not Load.overload(s),"换包后按新上限判断")
	s.inv.bag_tier=0
	check(Load.overload(s),"意外超载不会误作正常背包")
	s.inv.bag_tier=1

func routes() -> void:
	start(8)
	var s=g.s
	var t=s.harbor.trail
	var metal:=add_part("metal")
	add_part("wood")
	add_part("cup")
	add_part("cup")
	check(s.inv.weight()==12000 and Access.blocked(s,{},"pipe")=="","正好 12 kg 可爬管")
	check("金属板" in Load.blocked_drain(s),"单件就能挡路，点明物品")
	place("laundry",905,1)
	key(KEY_E)
	check(t.at=="laundry" and g.notice.visible and "金属板" in g.notice.text and t.doors.is_empty(),"井口不耗体力破门，提示挡路原件")
	await shot("drain-bulky")
	add_part("screw")
	place("laundry",1135,2)
	key(KEY_E)
	check(t.at=="laundry" and "12 kg" in g.notice.text,"超过水管限重不能通过")
	var gloves:=add_part("gloves")
	check(s.inv.equip(gloves)=="" and Load.pipe_limit(s)==15000,"戴好手套才加 3 kg")
	check(Load.blocked_drain(s)!="","手套不能缩小大件")
	s.inv.items[gloves].uses_left=1
	key(KEY_E)
	settle(192)
	check(t.at=="pump" and Load.pipe_limit(s)==12000,"戴手套过管后最后一点耐久耗尽")
	place("pump",555,1)
	key(KEY_E)
	check(t.at=="pump" and "金属板" in g.notice.text,"反向过渠同样复核")
	place("pump",245,1)
	key(KEY_E)
	pull_bolt()
	check(t.at=="laundry" and t.doors.get("laundry")=="bolt" and s.inv.items[metal].loc=="bag","两条小路都过不去，仍能从门背抽闩")
	start(9)
	add_part("wood")
	place("laundry",905,1)
	key(KEY_E)
	check("井盖" in g.notice.text,"涨潮先提示水位")
	start(8)
	for i in 8: add_part("water_large")
	check(g.s.inv.weight()>12000 and Load.blocked_drain(g.s)=="","多件小物超过水管限重仍能钻渠")
	place("laundry",905,1)
	key(KEY_E)
	settle(240)
	check(g.s.harbor.trail.at=="pump","小物从实机井口通过")

func fixture(id:String) -> void:
	start(8)
	var s=g.s
	var t=s.harbor.trail
	var row:Dictionary=t.SEGMENTS[id]
	var level:int=Sections.sections[id].box
	var huge:=id=="forge"
	g._apply_access({"large":huge,"ink":huge,"quiet_motion":huge,"show_keys":false})
	g.world.markers=false
	if huge:
		add_part("wood")
		add_part("cup")
		add_part("cup")
		add_part("cup")
	place(id,row.box,level)
	var item:Dictionary=s.inv.items[s.inv.list_at(row.bin)[0].id]
	var original:Dictionary=item.duplicate(true)
	var title:String=s.inv.info(item.kind).name
	var note:=Load.preview(s,item)
	check(title in note and "排水渠" in note and ("水管" in note)==huge,"拆前已知通行限制 "+id)
	var weight:int=s.inv.weight()
	check(Load.blocked_drain(s,item)!="" and s.inv.weight()==weight and item==original,"试算不改库存 "+id)
	key(KEY_E)
	check(on_item(row.bin),"打开实物 "+id)
	if not on_item(row.bin): return
	await shot("load-source-"+id)
	use_key(true)
	settle(90)
	use_key(false)
	check(item.loc=="bag" and item.home==row.bin,"拆下原件 "+id)
	key(KEY_TAB)
	var p=g.panel.pack
	check(p and p._loc=="bag","打开随身包 "+id)
	if not p: return
	choose(p,item.id)
	check(p._primary(item.id)=="put_back","可在拆取点放回 "+id)
	var kept:=Landed.kept_quality(item)
	for compact in [true,false]:
		var body:=_body(p,item,compact)
		check("品相 %d"%original.q in body and "带回后 %d 分"%kept in body and item.q==original.q,"预览含真实带回成色，查看不先扣分 "+id)
	await shot("load-return-"+id)
	key(KEY_MENU)
	key(KEY_ESCAPE)
	p._menu_action("put_back")
	check(item.loc=="bag","取消后旧菜单无效 "+id)
	key(KEY_MENU)
	p._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	p._menu_action("put_back")
	check(item.loc=="bag","失焦不自动放回 "+id)
	choose(p,item.id)
	key(KEY_E)
	check(item==original and s.inv.weight()==weight,"按 E 复原唯一原件 "+id)
	check(Load.put_back(s,item.id,"bag")!="" and s.inv.list_at(row.bin).size()==1,"再次放回不复制 "+id)
	key(KEY_ESCAPE)
	restore_probe("主动放回 "+id)
	check(s.inv.field.loose.get(row.bin)==item.id,"原件独立搁在机架边 "+id)
	overnight_probe(item)
	await shot("load-aside-"+id)
	key(KEY_E)
	check(on_item(row.bin),"可以再次查看原物 "+id)
	if not on_item(row.bin): return
	var loose:=button("salvage_take")
	check(button("salvage_quiet")==null and loose.text=="" and g.panel.salvage._action.text=="" and "拿起" in loose.accessibility_name,"放回的料直接拿，不必重拆 "+id)
	check(loose.get_global_rect().has_point(g.panel.salvage._rack.ASIDE.get_center()),"取回位置就在搁下的这一件上 "+id)
	await shot("load-lift-"+id)
	var before:float=s.run.remaining
	var at:=button("salvage_take").get_global_rect().get_center()
	if item.kind=="wood":
		var corner:=loose.global_position+loose.size*Vector2(.90,.87)
		click(corner)
		check(item==original and on_item(row.bin) and g.panel.salvage.handle_cursor(corner)<0,"斜板下方空处既不显握手也不拿板")
	_double_press(at)
	mouse(at,false)
	check(item==original and on_item(row.bin),"走近时的第二次点击不会捡走散件 "+id)
	mouse(at,true)
	click(at,MOUSE_BUTTON_RIGHT)
	mouse(at,false)
	check(item==original and on_item(row.bin),"拿在手上时能用右键放回 "+id)
	mouse(at,true)
	_hand_at(Vector2(140,120),true)
	_hand_at(at,true)
	mouse(at,false)
	check(item==original and on_item(row.bin),"拖离后移回来松手也不拿 "+id)
	mouse(at,true)
	mouse(Vector2(140,120),false)
	g.command("salvage_lift")
	check(item==original and on_item(row.bin),"松在外面、重放命令均不拿 "+id)
	use_key(true)
	g._background(true)
	g._background(false)
	use_key(false)
	check(item==original and on_item(row.bin),"失焦不拿 "+id)
	press("back")
	check(item==original and not g.panel.visible,"取消不拿 "+id)
	key(KEY_E)
	check(on_item(row.bin),"取消重进 "+id)
	if not on_item(row.bin): return
	at=button("salvage_take").get_global_rect().get_center()
	if huge: mouse(at,true)
	else: use_key(true)
	check(item==original,"按下还可以反悔 "+id)
	if not huge: await shot("load-grasp-"+id)
	var guards:Array=s.run.patrols.duplicate(true)
	if huge: mouse(at,false)
	else: use_key(false)
	check(s.run.remaining==before and s.run.patrols==guards,"拿起不再扣拆解用时或惊动巡逻 "+id)
	check(item.loc=="bag" and not s.inv.field.loose.has(row.bin) and not g.panel.visible,"松手即拿原件 "+id)
	g.command("salvage_lift")
	check(s.inv.list_at(row.bin).is_empty() and s.inv.weight()==weight+s.inv.grams_of(item),"重放不复制 "+id)
	place(id,row.box-90,level)
	check(Load.put_back(s,item.id,"bag")!="" and item.loc=="bag","不可远程放回 "+id)
	place(id,row.box,level)
	check_return(original)

func overnight_probe(piece:Dictionary) -> void:
	var raw:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	var loc:String=piece.loc
	var id:String=piece.id
	for edited in [null,{}, {loc:"P00000000"},{"ground_"+loc:id}]:
		var bad:=raw.duplicate(true)
		if edited==null: bad.inventory.field.erase("loose")
		else: bad.inventory.field.loose=edited
		check(not Session.new().restore(bad),"未记或错记已拆原件，拒读 "+loc)
	var s:=Session.new()
	if not s.restore(raw):
		check(false,"恢复放回原件 "+loc+" "+s.restore_issue)
		return
	check(Salvage.loose(s,loc)==piece and Salvage.available(s,loc)==piece,"同版读回原件 "+loc)
	var crowd:Array[String]=[]
	for n in 80:
		var uid:String=s.inv.add("screw","bag",80,"随身零件")
		if uid=="": break
		crowd.append(uid)
	check(Salvage.take(s,loc,id,false)!="" and Salvage.loose(s,loc)==piece,"背包满仍留原物 "+loc)
	for uid in crowd: s.inv.remove(uid)
	s.finish(true)
	check(s.inv.field.sources.is_empty() and Salvage.loose(s,loc)==piece,"已回店，物件留在街上 "+loc)
	# 过夜再开街区，补货只填空位。同一件旧货仍在旁边，新来的货必须拆。
	s.day.day+=1
	s.harbor.TrailRun._fill(s,loc)
	check(Salvage.loose(s,loc).get("id")==id and s.inv.list_at(loc).size()==1,"隔夜原件不自动装回 "+loc)
	s.inv.remove(id)
	s.day.day+=1
	s.harbor.TrailRun._fill(s,loc)
	check(s.inv.list_at(loc).size()==1 and s.inv.list_at(loc)[0].id!=id and not Salvage.loose(s,loc),"次批新料须重新拆 "+loc)

func machines(id:String,room:String,kind:String) -> void:
	start(8)
	g._apply_access({"large":true,"ink":false,"quiet_motion":true})
	var s=g.s
	var row:Dictionary=s.harbor.trail.SEGMENTS[id]
	place(id,row.door,Sections.base(id))
	key(KEY_E)
	settle(25)
	check(s.harbor.area==row.site,"实际进楼 "+id)
	if s.harbor.area!=row.site: return
	var stock:Array=s.inv.list_at(room)
	var old:Array=stock.filter(func(it):return it.kind==kind)
	check(old.size()==1,"首次进楼有且仅有一件 "+kind)
	if old.size()!=1: return
	var item:Dictionary=s.inv.items[old.front().id]
	var original:Dictionary=item.duplicate(true)
	check(Load.blocked_drain(s)=="" and s.inv.info(kind).name in Load.blocked_drain(s,item),"试算单件大件 "+kind)
	check("排水渠" in Load.preview_all(s,stock),"全取前有大件预告 "+kind)
	# 本项独立验证重量和原格归还。先清掉巡逻，避免打断翻找。
	for guard in s.run.patrols: guard.gone=true
	approach(room)
	var p=g.panel.pack
	check(p and p._loc==room,"专用箱柜打开 "+kind)
	if not p: return
	for n in 300:
		if not s.inv.field.concealed(item.id): break
		g.step(.1)
	check(not s.inv.field.concealed(item.id),"摸清大件后能预览窄口 "+kind)
	choose(p,item.id)
	await shot("load-before-"+kind)
	key(KEY_E)
	check(item.loc=="bag" and item.home==room and p._primary(item.id)=="put_back","取后可反悔 "+kind)
	check("带回后" not in _body(p,item,false),"设备无拆料损耗 "+kind)
	check(s.inv.discard_error([item.id])=="","原装旧件允许确认后丢弃 "+kind)
	p._center_on(item.id)
	click(p.get_global_transform()*p._pointer,MOUSE_BUTTON_RIGHT)
	check(p._menu.size()>0 and p._menu[0][0]=="put_back","右键优先放回 "+kind)
	await shot("load-menu-"+kind)
	p._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	p._menu_action("put_back")
	check(p._menu.is_empty() and item.loc=="bag" and item.home==room,"箱柜失焦取消，旧动作无效 "+kind)
	p._center_on(item.id)
	click(p.get_global_transform()*p._pointer,MOUSE_BUTTON_RIGHT)
	check(p._menu.size()>0 and p._menu[0][0]=="put_back","重新选回同件货 "+kind)
	click(p.get_global_transform()*(p._menu_origin+Vector2(50,24)))
	check(item==original and Load.blocked_drain(s)=="","右键放回原格，窄渠恢复 "+kind)
	key(KEY_ESCAPE)
	restore_probe("箱柜放回 "+kind)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await studies()
	limits()
	await routes()
	for id in ["drydock","forge"]: await fixture(id)
	await machines("forge","lathe","desk_fan")
	await machines("gantry","circuit","turntable")
	g.queue_free()
	await create_timer(.2).timeout
	print("Return load ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<96))
