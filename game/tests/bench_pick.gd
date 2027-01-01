extends "res://tests/handcraft.gd"
## --headless --path game --script res://tests/bench_pick.gd
## 二楼手作台与夜探原料共用实物操作。持物期间不动库存，松手处和手上原件一起复核。
const Goods=preload("res://shop/landed_goods.gd")
const Sort=preload("res://shop/sorting.gd")
const Mat=preload("res://ui/bench_pick.gd")
const Gesture=preload("res://tests/shop_gesture.gd")
const Copy=preload("res://tests/visible_copy.gd")

func _mat()->Mat:
	return game.panel.card.get_node("BenchPicks")

func _button_at(name:String)->Button:
	return game.panel.card.get_node(name)

func _at(node:Control)->Vector2:
	return node.get_global_rect().get_center()

func _roll(pos:Vector2,button:int)->void:
	var ev:=InputEventMouseButton.new()
	ev.position=pos
	ev.global_position=pos
	ev.button_index=button
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)

func _drag(pos:Vector2)->void:
	var ev:=InputEventMouseMotion.new()
	ev.position=pos
	ev.global_position=pos
	ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(ev,true)

func _pick(b:Button,dest:Button,take:="")->void:
	var p:=_at(b)
	var q:=_at(dest)
	var table:=_mat()
	mouse(p,"down")
	check(table.grip==b,"从原处拎起 "+b.name)
	_drag(p.lerp(q,.41))
	if take!="": await _still("pick-"+take+"-lift")
	_drag(q)
	check(table.over==dest,"触及目标 "+dest.name)
	if take!="": await _still("pick-"+take+"-land")
	mouse(q,"up")

func _stand()->void:
	game._sync(true)
	check(Gesture.stand(game,"handbench"),"到二楼灯下")
	game.world.markers=false
	game.panel.show_keys=false
	for i in 64: game.step(1./60.)
	key(KEY_E)
	check(game.panel.page=="desk" and not game.world.markers and not game.panel.show_keys,"无标记、无按键提示进手作台")

func _paper(where:String)->void:
	check(Copy.leak(game.panel)=="",where+" 清除内部编号和操作说明")
	for l in game.panel.card.find_children("*","Label",false,false):
		if not l.has_meta("reading_area"): continue
		var area:Rect2=l.get_meta("reading_area")
		check(l.size.x<=area.size.x+1 and l.get_minimum_size().y<=area.size.y+1,where+" 排字 "+l.text+" "+str(l.get_minimum_size())+" / "+str(area.size))

func _imprint(area:Rect2,what:String)->void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	var scale:=Vector2(frame.get_size())/Vector2(1600,900)
	var dark:=1.
	var light:=0.
	var start:=_mat().global_position+area.position
	for x in 42:
		for y in 42:
			var at:=Vector2i((start+Vector2(x,y)*area.size/42.)*scale)
			var value:=frame.get_pixelv(at).get_luminance()
			dark=minf(dark,value)
			light=maxf(light,value)
	check(light-dark>.105,what+" 应画在垫纸上，不被底图盖住 "+str(light-dark))

func _abort(s,material:Button,tool:Button)->void:
	var before:Dictionary=s.inv.dump().duplicate(true)
	var table:=_mat()
	var q:=_at(material)
	var t:=_at(tool)
	for stop in ["outside","right","escape","blur","window","missed"]:
		mouse(t,"down")
		_drag(q)
		check(table.grip==tool and table.over==material,"落点可见 "+stop)
		match stop:
			"outside": q=Vector2(55,791)
			"right": _roll(q,MOUSE_BUTTON_RIGHT)
			"escape": key(KEY_ESCAPE)
			"blur": table.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"window": table.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"missed": mouse(q)
		mouse(q,"up")
		q=_at(material)
		check(not table.grip and not table.over and game.panel.page=="desk" and _mat()==table and s.inv.dump()==before,"取消后仍留在原件上 "+stop)
		check(not tool.has_focus(),"撤手后回车不会按下工具 "+stop)

func _pieces(s)->void:
	s.flow.flags.hand_hint="screw"
	var low:String=s.inv.add("cloth","bag",42,"补给箱")
	var mid:String=s.inv.add("cloth","shelf",68,"旧衣柜")
	var high:String=s.inv.add("cloth","shelf",91,"卸货场")
	var pin:String=s.inv.add("screw","bag",72,"旧衣柜")
	var copper:String=s.inv.add("wire","bag",55,"旧电箱")
	var bright:String=s.inv.add("wire","shelf",95,"拆机台")
	var held:String=s.inv.add("cloth","shelf",21,"留样")
	s.inv.items[held].personal=true
	s.inv.items[mid].cost=7
	s.inv.items[bright].cost=8
	s.inv.items[pin].cost=2
	_stand()
	var initial:=_action("desk_do/make:kit:")
	check(initial!="" and _mat().picks=={"cloth":low,"screw":pin,"wire":copper},"直接摊着手上能用的三件料")
	check(_button_at("Material_cloth").get_meta("lots")==[low,mid,high],"不拿留用的布")
	_paper("三件")
	await _still("pick-kit")
	var start:Dictionary=s.inv.dump().duplicate(true)
	_press_desk("material/cloth",true)
	check(_mat().picks.cloth==mid and _button_at("Material_cloth").has_focus(),"键盘翻到第二块布，焦点留下")
	key(KEY_PAGEDOWN)
	check(_mat().picks.cloth==high,"向后一件")
	key(KEY_PAGEUP)
	check(_mat().picks.cloth==mid,"向前一件")
	_roll(_at(_button_at("Material_cloth")),MOUSE_BUTTON_WHEEL_UP)
	check(_mat().picks.cloth==low,"滚轮往回翻")
	_roll(_at(_button_at("Material_cloth")),MOUSE_BUTTON_WHEEL_DOWN)
	_press_desk("material/wire")
	check(_mat().picks=={"cloth":mid,"screw":pin,"wire":bright} and _text_present("材料成本 17 G"),"换铜线不动已选布和螺丝")
	check(_text_present("拆机台") and not _text_present("主柜散客") and not _text_present("成品品质") and s.inv.dump()==start,"核对原件来源，不预报收款和成品分数")
	await _still("pick-compare")
	_press_desk("desk/make:1:kit",true)
	check(_mat().picks.cloth==mid and _mat().picks.wire==bright and s.inv.dump()==start,"翻样册不替换手上两件料")
	key(KEY_ESCAPE)
	check(_mat().picks.cloth==mid and _mat().picks.wire==bright and _text_present("材料成本 17 G"),"收起样册还是这两件料")
	var valid:=_action("desk_do/make:kit:")
	game.command(initial)
	check(initial!=valid and s.inv.dump()==start and _action("desk_do/make:kit:")==valid,"前一份料的旧操作作废")
	_abort(s,_button_at("Material_cloth"),_button_at("BenchTool"))
	var pad:=_at(_button_at("Material_cloth"))
	var tip:=_at(_button_at("BenchTool"))
	mouse(tip,"down")
	_drag(pad)
	s.inv.items[mid].personal=true
	mouse(pad,"up")
	check(s.inv.count_kind("kit")==0 and s.inv.items.has(pin) and s.inv.items.has(bright) and s.inv.items.has(mid),"松手前原料被留用，无替料、无交割")
	check(_text_present("另挑一件") and _action("desk_do/make:")=="" and _mat().picks.cloth==mid,"被留货后不能拿相同的另一件顶替，原位可重挑")
	await _still("pick-locked")
	await _imprint(Rect2(635,489,80,60),"缺料处的布卷")
	await _imprint(Rect2(1117,350,188,187),"暂不能使用的钳子")
	for b in game.panel._choices:
		if "另挑一件" in b.accessibility_name:
			click(_at(b))
			break
	check(_mat().picks.cloth==low and _mat().picks.wire==bright,"只重挑布料，保留原来的铜线")
	s.inv.items[mid].erase("personal")
	key(KEY_ESCAPE)
	check(not game.panel.visible and s.inv.dump()==start,"退出仍是原来这批货")
	game.notice.hide()
	key(KEY_E)
	check(_mat().picks.cloth==low and _mat().picks.wire==copper,"重进不沿用上次手上那件")
	_press_desk("material/cloth")
	_press_desk("material/wire")
	var cash:int=s.day.cash
	await _pick(_button_at("BenchTool"),_button_at("Material_cloth"),"kit")
	check(s.inv.count_kind("kit")==1 and not s.inv.items.has(mid) and not s.inv.items.has(bright) and not s.inv.items.has(pin),"松手只用亲自选过的三件")
	check(s.day.cash==cash and s.inv.items.has(low) and s.inv.items.has(copper) and s.inv.items.has(high) and s.inv.items.has(held),"没动其余旧货与钱")
	var product:=s.inv.list_at("bag").filter(func(it):return it.kind=="kit") as Array
	check(product.size()==1 and product[0].cost==17 and product[0].q==78 and "品质 78" in game.notice.text,"出成品后才见成本与实际品质")
	var settled:Dictionary=s.inv.dump().duplicate(true)
	mouse(pad,"up")
	game.command(valid)
	check(settled==s.inv.dump(),"重复松手和旧操作不多做")
	await _still("pick-made")
	game.panel.clear()

func _night(s)->void:
	game._apply_access({"large":true,"ink":true,"show_keys":false,"quiet_motion":true})
	game.notice.hide()
	var cord:String=s.inv.add("cord","bag",72,"引船桩")
	s.inv.items[cord].landed_from=Goods.BERTH
	var low:String=s.inv.add("patch","bag",57,"裁衣房")
	var high:String=s.inv.add("patch","shelf",85,"手作台")
	s.inv.items[high].cost=3
	s.day.temperature=8
	s.body.stamina=61.
	_stand()
	_press_desk("desk/sort",true)
	check(_action("desk/rack")=="" and _action("desk/make")!="","分料不另开通往同一处的空工位")
	var start:Dictionary=s.inv.dump().duplicate(true)
	var choices:=_mat()
	check(choices.actions.size()==3 and choices.pieces.size()==1,"一根原绳对三种用处")
	await _still("pick-sort")
	await _pick(choices.pieces[0],choices.actions[1],"cord")
	var addr:="sort:0:"+cord
	check(game.panel.arg==addr+":pack" and _mat().picks.patch==low and s.inv.dump()==start,"原绳移向手套只试拼，不扣料")
	_paper("分拣")
	_press_desk("material/patch",true)
	var plan:Dictionary=game.panel.get_meta("sort_quote")
	check(_mat().picks.patch==high and plan.parts[0].id==cord and plan.parts[1].id==high,"更换辅料，主件仍为原绳")
	_paper("分拣换料")
	await _still("pick-braid")
	key(KEY_ESCAPE)
	check(game.panel.arg==addr and s.inv.dump()==start,"退回同一根绳，辅料放回")
	_press_desk("desk/"+addr+":sell")
	await _still("pick-sell")
	_paper("出售")
	key(KEY_ESCAPE)
	_press_desk("desk/"+addr+":upkeep")
	await _still("pick-upkeep")
	_paper("保暖")
	key(KEY_ESCAPE)
	_press_desk("desk/"+addr+":pack")
	_roll(_at(_button_at("Material_patch")),MOUSE_BUTTON_WHEEL_DOWN)
	_abort(s,_button_at("Material_patch"),_button_at("BenchTool"))
	var cash:int=s.day.cash
	await _pick(_button_at("Material_patch"),_button_at("BenchTool"),"sew")
	check(s.day.cash==cash and s.inv.count_kind("gloves")==1 and not s.inv.items.has(cord) and not s.inv.items.has(high) and s.inv.items.has(low),"把选好的辅料放在针线处，只缝一次")
	var made:=s.inv.list_at("bag").filter(func(it):return it.kind=="gloves") as Array
	check(made.size()==1 and made[0].get("braided",false) and made[0].q==78 and made[0].cost==3 and "品质 78" in game.notice.text,"成品保留系缆绳与所选布贴的品相和成本")
	check(Sort.commit(s,plan)!="","分料的旧操作不能复用")

func _only_night(s)->void:
	var piece:String=s.inv.add("wood","bag",62,"旧木栈桥")
	s.inv.items[piece].landed_from="trail_box_laundry"
	_stand()
	check(not Craft.known(s) and _action("desk/rack")=="" and _action("desk/make")=="" and _action("desk/sort:0:"+piece+":sell")!="","只有夜料就摊开这一根木头")
	check(_mat().actions[1].disabled and _text_present("缺螺丝"),"缺料的去向不接货")
	var before:Dictionary=s.inv.dump().duplicate(true)
	var src:=_at(_mat().pieces[0])
	var dest:=_at(_mat().actions[1])
	mouse(src,"down")
	_drag(dest)
	mouse(dest,"up")
	check(s.inv.dump()==before and not _mat().grip and _mat().actions.size()==3,"放在缺料处自动放回")
	await _still("pick-lone")
	_press_desk("desk/sort:0:"+piece+":upkeep",true)
	await _imprint(Rect2(871,424,213,226),"修补后的暖炉")
	key(KEY_ESCAPE)
	var cash:int=s.day.cash
	var offer:=Sort.quote(s,piece,"sell")
	await _pick(_mat().pieces[0],_mat().actions[0])
	check(s.day.cash==cash and s.inv.dump()==before,"试放到硬币上不立刻卖掉")
	await _pick(_mat().pieces[0],_button_at("BenchTool"),"sale")
	game.command("desk_do/sort:"+piece+":sell")
	check(s.day.cash==cash+offer.coins and not s.inv.items.has(piece),"亲手交出这一件，旧请求不重复收款")
	game.panel.clear()
	game.notice.hide()

func _three_rows()->void:
	game.panel.clear()
	game.command("new")
	game.panel.clear()
	var s=game.s
	_workshop(s)
	game._apply_access({"large":true,"ink":true,"show_keys":false,"quiet_motion":true})
	s.inv.rename_bin("底层右边的旧货柜")
	var lot:String=s.inv.add("cell","bag",77,"码头仓库")
	s.inv.items[lot].landed_from="trail_box_laundry"
	var newer:={}
	for kind in ["tin","wire","lens"]:
		s.inv.add(kind,"bag",65,"旧货行")
		var uid:String=s.inv.add(kind,"kitchen",65,"港口配送 · #374")
		check(uid!="","副柜余料 "+kind)
		newer[kind]=uid
	_stand()
	_press_desk("desk/sort")
	_press_desk("desk/sort:0:"+lot+":pack")
	var before:Dictionary=s.inv.dump().duplicate(true)
	for kind in ["tin","wire","lens"]: _press_desk("material/"+kind,true)
	var quote:Dictionary=game.panel.get_meta("sort_quote")
	check(_mat().picks==newer and _text_present("底层右边的旧货柜"),"同品质也能各选副柜里的原件")
	_paper("最满三样辅料")
	await _still("pick-long")
	check(s.inv.dump()==before,"换三样辅料尚未移货")
	var moved:String=newer.wire
	check(s.inv.move(moved,"shelf")=="","把其中一件挪到别处")
	var changed:Dictionary=s.inv.dump().duplicate(true)
	_press_desk("desk_do/sort:"+lot+":pack",true)
	check(s.inv.dump()==changed and Sort.commit(s,quote)!="" and s.inv.count_kind("flashlight")==0,"同品相移柜也要重挑")
	check(game.panel.arg=="sort:0:"+lot and _action("desk_do/sort:")=="","原料移动后留在同一节电池，旧操作撤掉")

func _run()->void:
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
	await _only_night(s)
	await _pieces(s)
	await _night(s)
	await _three_rows()
	game.queue_free()
	await process_frame
	print("Bench pick ",passed," passed, ",failed," failed")
	quit(int(failed>0 or passed<70))
