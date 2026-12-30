extends "res://tests/handcraft.gd"
## 桌上的这一份料能不能拿去隔夜做。工位只比较产量，实际投料仍在机器旁。
const BenchView=preload("res://ui/handcraft.gd")
const Gesture=preload("res://tests/shop_gesture.gd")

func _parts(need:Dictionary)->Array:
	var ids:=[]
	for kind in need:
		for i in need[kind]:
			var id:String=game.s.inv.add(kind,"bag",55,"店内余料")
			check(id!="","备料 "+kind)
			if id!="": ids.append(id)
	return ids

func _note(kind:String)->String:
	return BenchView.machine_note(game.s,Craft.quote(game.s,kind))

func _at_bench(kind:String,picture:String,large:=false)->void:
	var s=game.s
	game._apply_access({"large":large,"ink":large,"quiet_motion":true,"show_keys":false})
	game.world.markers=false
	game._sync(true)
	if not check(Gesture.walk(game,"handbench"),"自行上楼走到手作台"): return
	for i in 64: game.step(1./60.)
	var before:Dictionary=s.inv.dump()
	var cash:int=s.day.cash
	if picture=="kits": await _still("at-window")
	key(KEY_E)
	if not check(game.panel.page=="desk","从工作台开样册"): return
	_press_desk("desk/make",true)
	var target:="desk/"+BenchView.view(kind)
	if _action(target)=="": _press_desk(_action("desk/make:1:"),true)
	_press_desk(target)
	var text:=_note(kind)
	check(text!="" and _text_present(text),"实际工位显示 "+text)
	for label:Label in game.panel.card.find_children("*","Label",true,false):
		if label.text==text:
			var width:=label.get_theme_font("font").get_string_size(text,0,-1,label.get_theme_font_size("font_size")).x
			check(width<=label.size.x+1,"单批数量和手工成品同屏")
	await _still(picture)
	key(KEY_ESCAPE)
	check(not game.panel.visible and game.world.nearby()=="handbench" and s.day.cash==cash and s.inv.dump()==before,"取消未记账、未耗料，也没替玩家走到机器旁")

func _scenario(station:String,kind:String,line:String,addon:String)->void:
	game.command("new")
	game.panel.clear()
	var s=game.s
	_workshop(s)
	s.bench.handmade=true
	s.flow.rank=2
	s.day.cash=2400
	s.inv.upgrade_bag()
	var f=s.facilities
	check(f.buy(s,station)=="","买图纸 "+station)
	if not check(f.place(s,station,_parts(Plans.PLANS[station][3]),1164,1,1,false)=="","摆下设备"): return
	var u:Dictionary=f.units.unit_1
	var ids:=_parts(Plans.LINES[line][0])
	var extra:String=ids.filter(func(id):return s.inv.items[id].kind==addon).back()
	var available:=_note(kind)
	check("隔夜每批 %d"%Plans.machine_recipe(u,line).out[kind] in available,"工位与单批配方相同")
	s.inv.items[extra].personal=true
	check(_note(kind)=="","另留一份不能当成有余料")
	s.inv.items[extra].erase("personal")
	s.market.orders.trial={"id":"trial","name":"五金行","kind":addon,"min_q":1,"qty":1,"due":s.day.day+1}
	check(_note(kind)=="","一起投料会失约，不提议这一批")
	s.market.orders.erase("trial")
	check(s.inv.move(extra,"shelf")=="" and _note(kind)=="","机器不会隔空取柜里的货")
	check(s.inv.move(extra,"bag")=="" and _note(kind)==available,"自己拿回材料后还可比较")
	await _at_bench(kind,line)
	if not check(Gesture.walk(game,"unit_1"),"自行下楼到场"): return
	if station=="reclaim":
		var part:String=s.inv.add("spring","bag",68,"拆机件")
		s.inv.items[part].landed_from="trail_box_laundry"
		check(f.fit_spring(s,"unit_1",f.spring_offer(s,"unit_1"))=="" and not s.inv.items.has(part),"装入带回的发条")
		check("每批 3 包" in _note(kind),"带簧后不再说每批两包")
		await _at_bench(kind,"spring-large",true)
		if not check(Gesture.walk(game,"unit_1"),"回到机前"): return
		if not check(f.place(s,station,_parts(Plans.PLANS[station][3]),1204,1,1,false)=="","在带簧机旁摆一台普通机"): return
		check("每批 2 包" in _note(kind) and "带簧 3 包" in _note(kind),"两种空机各列一批实际产出")
		await _at_bench(kind,"mixed-large",true)
		if not check(Gesture.walk(game,"unit_2"),"下楼走到普通机"): return
		check(f.stow(s,"unit_2")=="" and "带簧" not in _note(kind),"收起普通机后只剩一种产量")
		game._sync(true)
		if not check(Gesture.walk(game,"unit_1"),"回到带簧机"): return
	var one:=_note(kind)
	if not check(f.upgrade(s,"unit_1",_parts(Plans.upgrade_cost(station,1)))=="","升级产能"): return
	check(_note(kind)==one and Plans.lot_capacity(u,line)>1,"可并行多批也只列出单批用料和产量")
	check(f.stow(s,"unit_1")=="" and _note(kind)=="","有图纸、机器已收起，不作比较")
	check(f.place(s,"unit_1",[],1164,1,1,false)=="" and _note(kind)!="","重摆后再比较")
	var note:=_note(kind)
	if not check(f.start(s,"unit_1",line,ids)=="","由玩家到场投料"): return
	_parts(Plans.LINES[line][0])
	check(_note(kind)=="","另有一批料，机器仍在忙")
	var actual:int=f.output("unit_1").out[kind]
	s.day.day+=1
	f.next_day(s,"晴天")
	check(_note(kind)=="","成品未取，托盘仍占用")
	check(f.claim(s,"unit_1")=="" and s.inv.count_kind(kind)==actual and _note(kind)==note,"实收对应工位单批数量，空机再可比较")

func _run()->void:
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	await process_frame
	await _scenario("reclaim","kit","kits","screw")
	await _scenario("mill","packaging","wraps","wood")
	game.queue_free()
	await process_frame
	await create_timer(.2).timeout
	print("Bench materials ",passed," passed, ",failed," failed")
	quit(int(failed>0 or passed<45))
