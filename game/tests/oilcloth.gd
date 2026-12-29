extends "res://tests/trail_map.gd"
## 相同的背包位置、物品方向和灯光，对比不同字号下的实物和操作。
const Icons=preload("res://ui/icons.gd")
const View=preload("res://ui/item_view.gd")
const ItemText=preload("res://ui/item_text.gd")
const Book=preload("res://story/water_book.gd")
const Visits=preload("res://story/pickup.gd")

func _crops(inv)->void:
	for kind in inv._catalog:
		if not View.supports({"kind":kind}): continue
		check(Icons.RENDERS.has(Icons.model_key(kind)),"背包和检视共用原物 "+kind)
	for kind in ["water","rainwater","distilled"]:
		check(Icons.model_key(kind)=="water","未测水不因来源换色")
	for drink in inv.Consumables.DRINKS:
		check(Icons.model_key(drink+"@empty_jug")=="raw","回灌后保留提梁和缺角 "+drink)
		check(Icons.model_key(drink+"@flask")=="flask","回灌后保留布套 "+drink)
	check(Icons.RENDERS.archive_reel!=Icons.RENDERS.lullaby and Icons.RENDERS.beef!=Icons.RENDERS.peach,"两种录音带和两种罐头可分辨")
	if DisplayServer.get_name()=="headless": return
	var sampler:=Icons.GOODS.get_image()
	for kind in Icons.RENDERS:
		var crop:=Rect2i(Icons.RENDERS[kind])
		check(Rect2i(Vector2i.ZERO,sampler.get_size()).encloses(crop) and sampler.get_region(crop).get_used_rect().has_area(),"图集取样 "+kind)
	var jug:=sampler.get_region(Rect2i(Icons.RENDERS.raw))
	var notch:=Rect2i(jug.get_width()>>1,0,jug.get_width()>>1,jug.get_height()>>1)
	check(not jug.get_region(notch).get_used_rect().has_area(),"旧壶右上格留空")

func _originals(inv)->void:
	g._apply_access({"large":false,"ink":false,"quiet_motion":false,"show_keys":false,"markers":false})
	var ids:={}
	for kind in ["archive_reel","beef","lullaby","peach"]:
		var origin:String={"archive_reel":Book.ORIGIN,"lullaby":Visits.FOUND}.get(kind,"旧街")
		var uid:String=inv.add(kind,"bag",78 if kind=="archive_reel" else (71 if kind=="lullaby" else 49),origin)
		check(uid!="","放入原件 "+kind)
		if uid!="": ids[kind]=uid
	if ids.has_all(["archive_reel","lullaby"]):
		var state:={"water_book":Book.new(),"pickup":Visits.new()}
		state.water_book.reel=ids.archive_reel
		state.pickup.tape_id=ids.lullaby
		state.pickup.tape="stored"
		var reel:Dictionary=inv.items[ids.archive_reel]
		var tape:Dictionary=inv.items[ids.lullaby]
		check(ItemText.order_notes(state,reel).is_empty() and ItemText.order_notes(state,tape).is_empty(),"尚未签收、介绍前不写后续去向")
		state.water_book.filing="full"
		state.pickup.mother_on=4
		check("收条" in "".join(ItemText.order_notes(state,reel)) and "闺女" in "".join(ItemText.order_notes(state,tape)),"只在签收或引见后写去向")
	var before:Dictionary=inv.items.duplicate(true)
	g.show_page("pack","bag")
	await process_frame
	for unit in inv.list_at("bag"):
		if unit.kind!="gloves": continue
		var panel=g.panel.pack
		panel._center_on(unit.id)
		click(panel._pointer)
		key(KEY_V)
		check(g.panel.page=="inspect" and not g.panel.get_child(0)._model_view,"没有模型的线手套保留原幅手绘")
		await shot("study-gloves")
		key(KEY_ESCAPE)
		check(g.panel.pack._focus_id()==unit.id and inv.items==before,"手套复查不动原格")
	for kind in ids:
		var panel=g.panel.pack
		panel._center_on(ids[kind])
		click(panel._pointer)
		check(panel._focus_id()==ids[kind],"选中对应实物 "+kind)
		if kind in ItemText.RECORDINGS:
			var plan:Dictionary=panel._detail_plan(inv.items[ids[kind]],false)
			var body:String=plan.first+"".join(plan.lines)
			check(inv.items[ids[kind]].origin in body and "基价" not in body and "品相" not in body and "安德烈" not in body,"只显示已知来处 "+kind)
		if kind=="archive_reel": await shot("bag-originals")
		key(KEY_V)
		check(g.panel.page=="inspect","检视原件 "+kind)
		if g.panel.page!="inspect": continue
		var view:View=g.panel.get_child(0)._model_view
		var title:="纸签" if kind in ["archive_reel","lullaby"] else "拉环"
		check(view!=null and view.parts.has(title),"眼前部件 "+kind)
		if view:
			var angle:=view.angle
			key(KEY_D)
			check(view.angle!=angle,"转动物件 "+kind)
			for i in view.parts.size():
				key(KEY_TAB)
				if view.selected==title: break
			check(view.selected==title,"键盘选择 "+title)
			await shot("study-"+kind)
			if kind in ItemText.RECORDINGS and DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args():
				var text:String=g.panel.get_child(0).accessibility_description
				check(text.count(inv.items[ids[kind]].origin)==1 and "基价" not in text and "品相" not in text and "安德烈" not in text,"检视朗读不报普通货价 "+kind)
			key(KEY_HOME)
			check(view.angle==angle and view.selected=="","复位 "+kind)
		key(KEY_ESCAPE)
		check(g.panel.page=="pack" and g.panel.pack._focus_id()==ids[kind] and inv.items==before,"放回同一格 "+kind)
	if ids.has("peach"): await _eat(ids.peach,inv)
	key(KEY_ESCAPE)

func _eat(id:String,inv)->void:
	var panel=g.panel.pack
	var before:Dictionary=inv.items.duplicate(true)
	var start:Dictionary=before[id]
	for accept in [false,true]:
		panel._center_on(id)
		click(panel._pointer)
		key(KEY_E)
		var dialog=panel._consumption
		check(is_instance_valid(dialog),"黄桃可被选中食用")
		if not is_instance_valid(dialog): return
		check("留下空罐" in dialog._preview.text,"食用之前知道有空罐")
		if not accept:
			await shot("peach-eat")
			key(KEY_ESCAPE)
			check(inv.items==before,"取消不拆罐")
		else:
			dialog._ok.pressed.emit()
			check("留下一个空罐" in panel._hint,"食用后反馈空罐")
			var can:Dictionary=inv.items[id]
			check(can.kind=="empty_beef" and [can.loc,can.x,can.y,can.rot]==[start.loc,start.x,start.y,start.rot],"罐子留在原格")
			check(panel._selected==id,"空罐还是同一件")
			key(KEY_V)
			check(g.panel.page=="inspect","空罐可检视")
			if g.panel.page=="inspect":
				var view:View=g.panel.get_child(0)._model_view
				check(view and view.parts.has("开口") and not view.parts.has("罐标"),"黄桃吃完不露牛肉标签")
				await shot("peach-empty")
				key(KEY_ESCAPE)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.flow.acknowledged=3
	s.inv.opening_kit=false
	s.day.day=4
	s.level=2
	s.feet=Vector2(403,465)
	g._sync(true)
	for n in 20: g.step(1./60.)
	var id:String=s.inv.add("water","bag",58,"旧街")
	for kind in ["shades","raw","compass","flashlight","medicine","gloves","brass","spare_filter","cell"]:
		s.inv.add(kind,"bag",57,"旧街")
	var inv=s.inv
	_crops(inv)
	var before:Dictionary=inv.items.duplicate(true)
	for mode in ["normal","large","deep"]:
		g._apply_access({"large":mode=="large","ink":mode=="deep","quiet_motion":false,"show_keys":false,"markers":false})
		g.show_page("pack","bag")
		var p=g.panel.pack
		await process_frame
		p._center_on(id)
		click(p._pointer)
		check(p._focus_id()==id and p._held.is_empty(),"鼠标选中水瓶")
		await shot("bag-"+mode)
		if DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args():
			check(p._study and p._study.visible and p._study_piece==inv.items[id],"选中后是同一瓶的只读模型")
			check(p._study.mouse_filter==Control.MOUSE_FILTER_IGNORE,"预览不抢鼠标")
		key(KEY_V)
		check(g.panel.page=="inspect","进入原件")
		await shot("study-"+mode)
		key(KEY_ESCAPE)
		p=g.panel.pack
		check(g.panel.page=="pack" and p._focus_id()==id,"回到同一瓶")
		key(KEY_ENTER)
		key(KEY_R)
		await shot("turn-"+mode)
		key(KEY_ESCAPE)
		check(inv.items==before and p._held.is_empty(),"转动后取消还原")
		key(KEY_ESCAPE)
	await _originals(inv)
	for n in inv.dimensions("bag").x*inv.dimensions("bag").y:
		if inv.add("screw","bag",51,"旧街")=="": break
	g.show_page("pack","bag")
	await process_frame
	check(inv.occupied("bag").size()==inv.dimensions("bag").x*inv.dimensions("bag").y,"装满旧挎包")
	await shot("full")
	key(KEY_ESCAPE)
	inv.upgrade_bag()
	inv.upgrade_bag()
	g.show_page("pack","kitchen")
	await process_frame
	var pack=g.panel.pack
	pack._center_on(id)
	click(pack._pointer)
	await shot("expanded")
	check(pack._focus_id()==id and not pack._windows.bag.rect.intersects(pack._windows.kitchen.rect),"扩容后货格和收纳柜分别选取")
	key(KEY_ENTER)
	key(KEY_R)
	var preserved:Dictionary=inv.items.duplicate(true)
	pack._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(pack._held=="" and inv.items==preserved,"失焦只撤销预览")
	g.queue_free()
	await create_timer(.25).timeout
	print("Oilcloth · ",checks," checks, ",failed," failed")
	quit(int(failed>0))
