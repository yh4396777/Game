extends "res://tests/hands.gd"
## --headless --path game --script res://tests/handcraft.gd
const Craft=preload("res://shop/handcraft.gd")
const Growth=preload("res://shop/growth.gd")
const Plans=preload("res://shop/facility_catalog.gd")

func _still(name:String)->void:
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
	var cloth:String=s.inv.add("cloth","bag",64,"公寓衣柜")
	check(Craft.known(s) and "布料" in Craft.hint(s) and Growth.allows(s,"workshop"),"捎回才有入口")
	s.inv.items[cloth].cost=4
	s.inv.add("cord","shelf",72,"配餐台")
	game._sync(true)
	game.step(.3)
	game.show_page("management")
	_press_desk("desk/rack")
	check(_text_present("布贴"),"空工位可见小件")
	await _still("first")
	_press_desk("desk/make:0:patch",true)
	var cmd:=_action("desk_do/make:patch:")
	check(cmd!="","实物预览")
	await _still("preview")
	key(KEY_ESCAPE)
	check(game.panel.page=="management" and s.inv.items.has(cloth),"取消回经营管理")
	game.command(cmd)
	check(s.inv.items.has(cloth),"关闭后旧操作无效")
	_press_desk("desk/rack",true)
	_press_desk("desk/make")
	s.inv.items[cloth].personal=true
	_press_desk(cmd)
	check(s.inv.items.has(cloth) and _text_present("已留用"),"变更后旧票失效")
	await _still("reserved")
	s.inv.items[cloth].erase("personal")
	_press_desk("desk/make:0:patch")
	_press_desk(cmd,true)
	check(s.inv.count_kind("patch")==1 and "背包" in game.notice.text and Craft.hint(s)=="","做成、收妥、提示收起")
	check(_action("desk/stock:0:cloth")!="","用完可查看旧货行")
	await _still("made")
	game.command(cmd)
	check(s.inv.count_kind("patch")==1,"重复输入不加货")
	_press_desk("desk/make:0:gloves",true)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(s.inv.count_kind("gloves")==0 and s.inv.count_kind("patch")==1,"失焦不交割")
	_press_desk(_action("desk_do/make:gloves:"))
	check(s.inv.count_kind("gloves")==1 and s.inv.count_kind("cord")==0 and s.inv.count_kind("patch")==0,"两步手套")
	check(_action("desk/make:0:patch")!="","能回到布贴")
	for part in ["screw","wire","cloth","cord","cell","tin","lens","patch"]: s.inv.add(part,"shelf",66,"样料")
	s.inv.add("cell","bag",88,"样料")
	game.panel.large_type=true
	game.show_page("desk","make:0:flashlight")
	await _still("full")
	_press_desk("desk/make:0:flashlight:fine")
	while s.inv.add("cup","bag",40,"装满背包")!="": pass
	var before:Dictionary=s.inv.dump()
	_press_desk(_action("desk_do/make:flashlight:fine:"))
	check(before==s.inv.dump() and "背包" in game.notice.text,"满包保护所有材料")
	await _still("failure")
	game.queue_free()
	await process_frame

func _run()->void:
	_checks()
	_production()
	await _play()
	print("Handcraft ",passed," passed, ",failed," failed")
	quit(int(failed>0))
