extends "res://tests/hands.gd"
## --headless --path game --script res://tests/handcraft.gd
const Craft=preload("res://shop/handcraft.gd")
const Growth=preload("res://shop/growth.gd")
const Plans=preload("res://shop/facility_catalog.gd")
const Filter=preload("res://shop/return_filter.gd")
const Air=preload("res://raid/air.gd")

func _still(name:String)->void:
	var card:Control=game.panel.card
	if game.panel.page=="desk" and game.notice.visible:
		var text_rect:Rect2=game.notice.get_global_rect()
		for b in game.panel._choices:
			check(not b.get_global_rect().intersects(text_rect),name+" 回执避开 "+b.get_meta("intent",""))
		for l in card.find_children("*","Label",true,false):
			check(not l.get_global_rect().intersects(text_rect),name+" 回执避开 "+l.text)
	if card:
		var spills:PackedStringArray=[]
		for label in card.find_children("*","Label",false,false):
			if label.position.x+label.get_minimum_size().x>card.size.x-32: spills.append(label.text)
		check(spills.is_empty(),name+" · 文字越界 "+", ".join(spills))
	var folder:=OS.get_environment("FOG_HANDCRAFT_SCREEN")
	if folder=="" or DisplayServer.get_name()=="headless": return
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join("handcraft-"+name+".png"))==OK,"截图 "+name)

func _action(prefix:String)->String:
	for b in game.panel._choices:
		var cmd:String=b.get_meta("intent","")
		if cmd.begins_with(prefix): return cmd
	return ""

func _workshop(s)->void:
	s.flow.stage="trading"
	s.flow.rank=1
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":1,"last_sale":2,"shelf":true,"till":true}
	s.flow.acknowledged=2
	s.day.day=3
	s.day.hour=8
	s.day.cash=360
	s.inv.opening_kit=false
	s.level=1
	s.feet=Vector2(509,615)
	s.market.flags.shop_rank=1
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)

func _production()->void:
	for q in [["stove","fish_soup",{"fish":1,"water":1},{"soup":2}],["mill","wraps",{"wood":1,"cloth":1,"cord":1},{"packaging":3}],["reclaim","kits",{"screw":2,"wire":1,"cloth":1},{"kit":2}]]:
		var s=Session.new()
		s.new_game(90)
		_workshop(s)
		s.flow.rank=2
		s.day.cash=2000
		for n in 4: s.inv.upgrade_bag()
		var f=s.facilities
		var req:Dictionary=Plans.PLANS[q[0]][3]
		var ids:=[]
		for part in req:
			for n in req[part]: ids.append(s.inv.add(part,"bag",57,"样料"))
		check(f.buy(s,q[0])=="" and f.place(s,q[0],ids,1164,1,1,false)=="","建机 "+q[0])
		var id:="unit_1"
		if not f.units.has(id): continue
		s.feet.x=f.approach(f.units[id])
		var batch:=[]
		for part in q[2]:
			for n in q[2][part]:
				var uid:String=s.inv.add(part,"bag",57,"样料")
				s.inv.items[uid].cost=7
				batch.append(uid)
		check(f.start(s,id,q[1],batch)=="","开工 "+q[1])
		check(f.claim(s,id)!="","不能提前收取")
		s.day.day+=1
		f.next_day(s,"晴天")
		check(f.claim(s,id)=="" and f.claim(s,id)!="","产品只领一次")
		for kind in q[3]: check(s.inv.count_kind(kind)==q[3][kind],"实收 "+kind)
		var total:=0
		for item in s.inv.owned(): total+=item.cost
		check(total==7*batch.size(),"整批成本 "+q[1])

func _checks()->void:
	for kind in Craft.RECIPES:
		var s=Session.new()
		s.new_game(74)
		_workshop(s)
		if kind=="lockpick":
			s.skills.saw_lock=true
			s.skills.studied.pick=2
			s.skills.progress.pick=0
		for part in Craft.RECIPES[kind]:
			var uid:String=s.inv.add(part,"shelf",63,"样料")
			s.inv.items[uid].cost=5
		var plan:=Craft.quote(s,kind)
		var received:=[]
		var first:String=plan.ids[0]
		for flag in ["lock","marked","personal","order_tags","order"]:
			s.inv.items[first][flag]={"order_tags":["q1"],"order":"q1"}.get(flag,true)
			check(Craft.make(s,kind,false,plan.ticket,received)!="" and received.is_empty(),"保护 "+flag)
			s.inv.items[first].erase(flag)
		s.market.orders["q1"]={"kind":s.inv.items[first].kind,"qty":1,"min_q":1}
		check(Craft.make(s,kind,false,plan.ticket,received)!="","未标记的履约存货")
		s.market.orders.clear()
		s.day.shop="open"
		check(Craft.make(s,kind,false,plan.ticket,received)!="","营业中禁止手作")
		s.day.shop="fresh"
		check(Craft.make(s,kind,false,plan.ticket,received)=="" and received.size()==1,"产出 "+kind)
		check(Craft.make(s,kind,false,plan.ticket,received)!="" and received.size()==1,"旧票作废")
		var item:Dictionary=s.inv.items[received[0]]
		check(item.kind==kind and item.q==63 and item.cost==5*plan.ids.size() and item.loc=="bag","品质和成本")
		check(s.inv.sellable(item) and s.inv.owned().size()==1,"可出售")
		if kind=="flashlight": check(s.switch_light()=="" and s.lit(),"手电开灯")
		if kind=="gloves": check(s.inv.equip(item.id)=="" and item.id in s.inv.equipped.values(),"戴上手套")
		var live=Session.new()
		var data:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
		check(live.restore(data.duplicate(true)) and live.bench.handmade and live.inv.items.has(item.id),"同版续玩 "+kind)
		data.bench.erase("handmade")
		check(not Session.new().restore(data),"缺制作经历拒读")
		data.bench.handmade=1
		check(not Session.new().restore(data),"错误制作记录拒读")

func _filter_trip()->void:
	var s:=Session.new()
	s.new_game(11)
	_workshop(s)
	s.day.day=2
	s.day.shop="closed"
	s.day.hour=18
	s.day.raid="fresh"
	s.harbor.morning(s)
	check(s.enter("trail")=="" and s.run.remaining==Air.BASE,"未带备用滤芯")
	var t=s.harbor.trail
	s.feet.x=t.gates().trail_laundry.x
	check(s.harbor.cross(s,"trail_laundry")=="","走到晾衣巷")
	s.feet.x=t.current().door
	check(s.harbor.cross(s,"path_site")=="" and s.harbor.area=="apartment","走进公寓")
	for pair in [["tank","filter"],["closet","cloth"]]:
		var items:=s.inv.list_at(pair[0]).filter(func(it):return it.kind==pair[1])
		var problem:String=s.inv.move(items[0].id,"bag") if items else "缺货 "+str(s.inv.list_at(pair[0]).map(func(it): return it.kind))
		check(problem=="","从公寓带回 "+pair[1]+" "+problem)
	s.finish(true)
	check(s.close_day()=="" and Craft.shown(s,Filter.KIND),"带回原料才看见备用滤芯")
	var cash:int=s.day.cash
	var plan:=Craft.quote(s,Filter.KIND)
	var made:=[]
	check(Craft.make(s,Filter.KIND,false,plan.ticket,made)=="" and made.size()==1 and s.day.cash==cash,"只耗用过滤组件和布料")
	if not made: return
	var uid:String=made[0]
	var it:Dictionary=s.inv.items[uid]
	check(s.inv.count_kind("filter")==0 and s.inv.count_kind("cloth")==0 and Filter.available(s)==uid,"只产出一只")
	for flag in ["personal","marked","lock","order","order_tags"]:
		it[flag]={"order":"lab","order_tags":["lab"]}.get(flag,true)
		check(Filter.available(s)=="" and not Filter.spend(s,uid) and s.inv.items.has(uid),"保护 "+flag)
		it.erase(flag)
	s.market.orders["lab"]={"kind":Filter.KIND,"qty":1,"min_q":1}
	check(not Filter.spend(s,uid),"只剩履约货时不动")
	s.market.orders.clear()
	check(s.inv.hold(uid)=="" and Filter.available(s)=="","不动手持件")
	s.inv.hold("")
	check(s.inv.move(uid,"kitchen")=="" and Air.capacity(s)==Air.BASE and not Filter.spend(s,uid),"留在副柜就不带")
	check(s.inv.move(uid,"bag")=="" and Air.capacity(s)==Air.BASE+Air.BONUS,"拿回包中，出发前能看见真实时长")
	check(s.enter("trail")!="" and s.inv.items.has(uid),"白天不能误耗")
	var buyer:=preload("res://shop/walk_ins.gd")._match(s,[s.inv.items[uid]],{})
	check(buyer.get("id","")=="porter" and s.trade.price_for(s.inv,uid,buyer)>0,"也能卖给码头搬运工")
	s.day.shop="closed"
	s.day.hour=18
	s.flow.acknowledged=s.day.day
	check(s.enter("trail")=="" and s.run.remaining==Air.BASE+60 and not s.inv.items.has(uid),"出发消耗一只并多出 60 秒")
	check(s.enter("trail")!="" and not Filter.spend(s,uid),"重复输入不再装入")
	s.run.breathe(19.)
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and copy.run.remaining==146. and copy.run.air_capacity==165.,"夜探同版续玩 "+copy.restore_issue)
	check(not copy.inv.items.has(uid),"读档不补发")

func _play()->void:
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	game.panel.clear()
	game.panel.quiet_motion=true
	await process_frame
	var s=game.s
	_workshop(s)
	check(not Craft.known(s) and not Growth.allows(s,"workshop"),"空店无陌生入口")
	var cord:String=s.inv.add("cord","shelf",72,"配餐台")
	game._sync(true)
	game.step(.3)
	game.show_page("shop_rank")
	check(_action("desk/")=="" and _action("page/management")=="","手机不另开工位")
	game.command("desk/rack")
	check(game.panel.page=="shop_rank" and game.world.goal=="","旧入口不走路")
	check(preload("res://tests/shop_gesture.gd").stand(game,"handbench"),"站到二楼灯下")
	game.world.markers=false
	game.panel.show_keys=false
	for step in 64: game.step(1./60.)
	await _still("entrance")
	key(KEY_E)
	check(_text_present("线手套") and _text_present("棉绳") and _text_present("布贴") and _text_present("缺 1 样料") and _text_present("品质 72"),"工位直接摊开已选原件与空位")
	check(game.panel._choices.all(func(b):return b.text!="查看用料") and game.panel.card.get_meta("bench_picks").get("cord")==cord,"进门已是原绳，没有重复入口")
	await _still("gloves")
	_press_desk("desk/make:0:gloves",true)
	check(_action("desk_do/make:")=="" and _text_present("裁布贴") and _text_present("品质 72"),"缺料时只可查看布贴")
	await _still("gloves-missing")
	for b in game.panel._choices:
		if b.accessibility_name=="缺布贴，裁布贴":
			click(b.get_global_rect().get_center())
			break
	check(game.panel.arg=="make:0:patch" and _action("desk/stock:0:cloth")!="" and s.inv.items.has(cord),"从缺布贴转去看布")
	key(KEY_ESCAPE)
	check(not game.panel.visible and game.world.nearby()=="handbench","取消停在工位前")
	var cloth:String=s.inv.add("cloth","bag",64,"公寓衣柜")
	check(Craft.known(s) and "布料" in Craft.hint(s) and Growth.allows(s,"workshop"),"捎回才有入口")
	s.inv.items[cloth].cost=4
	game._sync(true)
	game.step(.3)
	key(KEY_E)
	check(_text_present("布贴"),"空工位可见小件")
	await _still("first")
	_press_desk("desk/make:0:patch",true)
	check(_action("desk/make:0:spare_filter")=="","没见过过滤组件时不展开滤芯")
	var cmd:=_action("desk_do/make:patch:")
	check(cmd!="" and _text_present("材料成本 4 G") and not _text_present("只耗材料"),"只列本次成本和成品")
	await _still("preview")
	key(KEY_ESCAPE)
	check(not game.panel.visible and game.world.nearby()=="handbench" and s.inv.items.has(cloth),"取消退回桌边")
	game.command(cmd)
	check(s.inv.items.has(cloth),"关闭后旧操作无效")
	key(KEY_E)
	_press_desk("desk/make")
	s.inv.items[cloth].personal=true
	_press_desk(cmd)
	check(s.inv.items.has(cloth) and _text_present("已留用"),"变更后旧票失效")
	await _still("reserved")
	s.inv.items[cloth].erase("personal")
	_press_desk("desk/make:0:patch")
	_press_desk(cmd,true)
	check(s.inv.count_kind("patch")==1 and "背包" in game.notice.text and Craft.hint(s)=="","做成、收妥、提示收起")
	check(_action("desk/make:0:gloves")!="" and _action("desk/make:0:flashlight")=="" and _action("desk/make:0:kit")=="" and _action("desk/make:0:spare_filter")=="","裁出布贴只接着看布活")
	check(_action("desk/stock:0:cloth")!="","用完可查看旧货行")
	await _still("made")
	_press_desk("desk/make:1:patch",true)
	check(_action("desk/make:0:flashlight")!="" and _action("desk/make:0:lockpick")=="","主动翻样册仍需亲手学撬锁")
	await _still("book")
	key(KEY_ESCAPE)
	check(game.panel.arg=="make:0:patch" and _action("desk/make:0:flashlight")=="" and s.inv.count_kind("patch")==1,"收起样册回原件")
	game.command(cmd)
	check(s.inv.count_kind("patch")==1,"重复输入不加货")
	_press_desk("desk/make:0:gloves",true)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(s.inv.count_kind("gloves")==0 and s.inv.count_kind("patch")==1,"失焦不交割")
	_press_desk(_action("desk_do/make:gloves:"))
	check(s.inv.count_kind("gloves")==1 and s.inv.count_kind("cord")==0 and s.inv.count_kind("patch")==0,"两步手套")
	check(_action("desk/make:0:patch")!="","能回到布贴")
	var piece:String=s.inv.add("filter","bag",65,"公寓水箱")
	var fabric:String=s.inv.add("cloth","bag",55,"公寓衣柜")
	s.inv.items[piece].cost=22
	s.inv.items[fabric].cost=4
	game.notice.hide()
	_press_desk("desk/make:1:gloves")
	_press_desk("desk/make:0:spare_filter",true)
	check(_text_present("出门用掉一只") and _text_present("今晚的滤罐") and not _text_present("秒"),"明确消耗一只备用滤芯，制作用途不报时长")
	check(_text_present("过滤组件") and _text_present("材料成本 26 G"),"制作前保留材料和成本")
	await _still("filter")
	var make:=_action("desk_do/make:spare_filter:")
	var cash:int=s.day.cash
	_press_desk(make)
	game.command(make)
	check(s.day.cash==cash and s.inv.count_kind("spare_filter")==1 and Filter.available(s)!="","重复确认不多做，成品直接放进背包")
	s.inv.add("filter","shelf",66,"公寓水箱")
	for part in ["screw","wire","cloth","cord","cell","tin","lens","patch"]: s.inv.add(part,"shelf",66,"样料")
	s.inv.add("cell","bag",88,"样料")
	game.notice.hide()
	game.panel.deep_ink=true
	_press_desk("desk/make:1:spare_filter")
	_press_desk("desk/make:0:flashlight",true)
	await _still("full-ink")
	game.panel.large_type=true
	_press_desk("desk/make",true)
	await _still("first-large-ink")
	game.panel.deep_ink=false
	_press_desk("desk/make")
	_press_desk("desk/make:0:spare_filter",true)
	await _still("filter-large")
	_press_desk("desk/make:1:spare_filter",true)
	await _still("book-large")
	_press_desk("desk/make:0:flashlight",true)
	await _still("full")
	_press_desk("material/cell")
	check(game.panel.card.get_meta("bench_picks").has("cell") and _text_present("品质 88"),"只翻这一节电池")
	var chosen:Dictionary=game.panel.card.get_meta("bench_picks").duplicate()
	while s.inv.add("cup","bag",40,"装满背包")!="": pass
	var before:Dictionary=s.inv.dump()
	_press_desk(_action("desk_do/make:flashlight:low:"))
	check(before==s.inv.dump() and "背包" in game.notice.text,"满包保护所有材料")
	check(game.panel.card.get_meta("bench_picks")==chosen and _text_present("品质 88"),"腾包前不把自选的电池换回第一节")
	await _still("failure")
	game.queue_free()
	await process_frame

func _run()->void:
	_checks()
	_production()
	_filter_trip()
	await _play()
	print("Handcraft ",passed," passed, ",failed," failed")
	quit(int(failed>0))
