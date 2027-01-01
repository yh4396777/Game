extends "res://tests/production_ui.gd"
## 首炉、缺料、旧报价和改做别的批数。场景上只认眼前的设备，所有测试均用隔离存档。
const Gesture=preload("res://tests/shop_gesture.gd")
const Rack=preload("res://ui/batch_rack.gd")
const Icons=preload("res://ui/icons.gd")
const Grid=preload("res://pack/grid.gd")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await _oven()
	await _table()
	await _bottles()
	await _empty()
	await _fixed_bag()
	await _parallel_lines()
	await _poses()
	g.queue_free()
	await process_frame
	print("Batch rack ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<200))

func _begin(plan:String,large:=true)->String:
	_reset()
	g._apply_access({"large":large,"ink":large,"quiet_motion":true,"show_keys":false})
	g.world.markers=false
	for item in g.s.inv.list_at("bag"): g.s.inv.remove(item.id)
	var id:=_build_at(plan,1164)
	_at(1164)
	return id

func _rack()->Rack:
	return g.panel.card.get_node_or_null("BatchRack") as Rack

func _selected()->Array:
	return Array(g.panel.arg.get_slice(":",3).split(",",false))

func _type_check()->void:
	for b in g.panel._choices:
		if b.text=="" or not b.is_visible_in_tree(): continue
		check(b.get_theme_font("font")==Style.FONT and b.get_theme_font_size("font_size")>=Style.px(18),"机身按钮沿用操作字 "+b.text)
	for box:SpinBox in g.panel.find_children("*","SpinBox",true,false):
		var edit:=box.get_line_edit()
		if not edit.is_visible_in_tree(): continue
		var face:=edit.get_theme_font("font")
		var px:=edit.get_theme_font_size("font_size")
		check(face==Style.FONT and px==Style.px(20),"用量跟投料格同字号")
		var full:=face.get_string_size("%d mL"%int(box.max_value),0,-1,px)
		check(full.x<=edit.size.x+1 and full.y<=edit.size.y+1,"原瓶整份用量读完")

func _oven()->void:
	var id:=_begin("stove",false)
	var s=g.s
	var f=s.facilities
	var u:Dictionary=f.units[id]
	var order:="facility/fill:"+id+":bread"
	var commit:="facility/commit:"+id
	var pick:="facility/select:"+id
	var first:=supply({"grain":2})
	for uid in first: s.inv.items[uid].cost=24
	for i in 64: g.step(1./60.)
	await _picture("rack-at-stove")
	key(KEY_E)
	check(g.panel.arg=="use:"+id,"炉边按 E 进本机")
	if g.panel.arg!="use:"+id: return
	hit(order)
	check(not _has("rack:"+id) and _shows("面包 ×2"),"单层炉口没有多余调量")
	drag("facility/slot:"+first[1],"facility/undo:grain")
	check(_selected()==[first[1]] and s.inv.items.has_all(first),"取原件，没开工前留在包里")
	hit("facility/slot:"+first[0])
	_fit("first tray")
	await _picture("rack-first")
	s.inv.items[first[1]].order_tags=["requested"]
	hit(commit)
	g.command(commit)
	check(not u.batch and _selected()==[first[0]] and s.inv.items.has_all(first),"新订单使旧开工无效，只撤订单那一袋")
	hit("facility/slot:"+first[1])
	check(_shows("1 件给客人留的货") and _shows("材料 48 G"),"明确选订单原货时，成本和提醒都在")
	check(not g.notice.visible and g.panel._choices.any(func(b):return b.get_meta("intent","")==commit and "给客人留" in b.accessibility_description and "48 G" in b.accessibility_description),"撤回旧提示，提交前能读到风险与成本")
	_fit("new order")
	_type_check()
	await _picture("rack-order")
	key(KEY_ESCAPE)
	g.command(commit)
	key(KEY_ESCAPE)
	check(not u.batch and not g.panel.visible and s.inv.items.has_all(first),"退出不扣料")
	s.inv.items[first[1]].erase("order_tags")
	for n in [1,2]:
		check(f.upgrade(s,id,supply(C.upgrade_cost("stove",n)))=="","真实升级至 "+str(n+1))
	var extra:=supply({"grain":5})
	for uid in extra: s.inv.items[uid].cost=24
	s.inv.items[extra[0]].marked=true
	s.inv.items[extra[1]].personal=true
	s.inv.items[extra[2]].q=61
	_at(1164)
	key(KEY_E)
	hit(order)
	var rack:=_rack()
	if not rack:
		check(false,"重访已升级炉架")
		return
	var low:=rack.get_global_transform()*rack.shelf(1)
	var high:=rack.get_global_transform()*rack.shelf(3)
	click(low,MOUSE_BUTTON_WHEEL_UP)
	check(_shows("面包 ×4") and _rack().has_focus(),"滚轮只加一层，焦点留在同一炉架")
	click(low,MOUSE_BUTTON_WHEEL_DOWN)
	check(_shows("面包 ×2"),"滚轮反向")
	Gesture.mouse(g,low,true)
	Gesture.move(g,high)
	click(high,MOUSE_BUTTON_RIGHT)
	Gesture.mouse(g,high,false)
	check(_shows("面包 ×2") and not u.batch,"右键取消不串到下一页")
	Gesture.mouse(g,low,true)
	Gesture.move(g,high)
	Gesture.mouse(g,Vector2(650,57),false)
	check(_shows("面包 ×2"),"手拖出炉架松开恢复")
	key(KEY_END)
	check(_shows("面包 ×6") and not _has("select:"+id),"配料不足时不自动拿标记和自留")
	key(KEY_HOME)
	key(KEY_ENTER)
	check(root.gui_get_focus_owner().get_meta("intent","")==pick and _selected().is_empty(),"回车离开炉架，不替玩家投料")
	key(KEY_ENTER)
	check(_selected().size()==2 and not extra[0] in _selected() and not extra[1] in _selected(),"补选两袋普通货")
	Gesture.mouse(g,low,true)
	Gesture.move(g,high)
	g.command(commit)
	check(not u.batch and s.inv.items.has_all(first+extra),"拖动预览中，上一批留下的确认不能抢先开工")
	Gesture.mouse(g,high,false)
	click(high)
	_fit("mixed quality")
	await _picture("rack-several")
	hit("facility/slot:"+extra[1])
	hit("facility/slot:"+extra[2])
	hit("facility/slot:"+extra[3])
	hit("facility/pouch:1")
	hit("facility/slot:"+extra[4])
	check(_shows("1 件自留货") and _shows("材料 144 G") and _has("commit:"+id),"第二页点进最后一袋时能看到第一页的自留")
	_fit("page two")
	await _picture("rack-reserved")
	s.inv.items[extra[4]].cost=19
	hit(commit)
	check(_selected().size()==5 and extra[4] not in _selected() and not u.batch and s.inv.items.has_all(first+extra),"进价变化要求重看")
	hit("facility/slot:"+extra[4])
	check(_shows("材料 139 G"),"重选后按新成本")
	hit(commit)
	g.command(commit)
	check(u.batch.get("basis")==139 and s.inv.count_kind("grain")==1 and s.inv.items.has(extra[0]),"六袋同做，最后一袋标记料原件保留")
	if not u.batch: return
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities","use:"+id)
	hit("facility/claim:"+id)
	g.command("facility/claim:"+id)
	check(s.inv.count_kind("bread")==6 and s.inv.items.has(extra[0]),"整炉只领一次")

func _table()->void:
	var id:=_begin("mill")
	var s=g.s
	var f=s.facilities
	for n in [1,2]: check(f.upgrade(s,id,supply(C.upgrade_cost("mill",n)))=="","升级木工台")
	var ids:=supply({"wood":3,"cloth":3,"cord":3})
	for uid in ids: s.inv.items[uid].cost=9
	s.inv.items[ids[1]].q=73
	s.inv.items[ids[0]].marked=true
	g.show_page("facilities","use:"+id)
	hit("facility/fill:"+id+":wraps")
	var rack:=_rack()
	if not rack:
		check(false,"木工料架")
		return
	click(rack.get_global_transform()*rack.shelf(2))
	drag("facility/slot:"+ids[0],"facility/undo:cloth")
	check(_selected().is_empty(),"错放的木板回到袋中")
	hit("facility/select:"+id)
	check(_selected().size()==6 and ids[0] not in _selected() and _shows("包装材料 ×6"),"木工台逐份投料、普通货配齐")
	check(_undo_count()<=1,"三种原料只显示手边的一项撤回")
	_choice("facility/undo:cloth").grab_focus()
	check(_undo_count()==1,"键盘回到布料时露出撤回")
	_choice("facility/commit:"+id).grab_focus()
	check(_undo_count()==0,"离开料格收回动作")
	_fit("wooden rack")
	await _picture("rack-mill")
	hit("facility/commit:"+id)
	check(f.units[id].batch.get("lots")==2 and f.units[id].batch.get("basis")==54 and s.inv.items.has(ids[0]),"两批的真实用量")

func _bottles()->void:
	var id:=_begin("distiller")
	var s=g.s
	var ids:=supply({"raw":3,"energy":1,"empty_bottle":1})
	for uid in ids: s.inv.items[uid].cost=5
	var first:Dictionary=s.inv.items[ids[0]]
	first.ml=200
	first.marked=true
	g.show_page("facilities","use:"+id)
	hit("facility/fill:"+id+":distill")
	for uid in ids: hit("facility/slot:"+uid)
	g.command("facility/dose:%s:100"%ids[0])
	g.command("facility/dose:%s:400"%ids[1])
	check(_has("commit:"+id) and _shows("1 件带记号的货") and _shows("材料 ") and _shows("剩下的水"),"保留分瓶余量、成本、标记和可调剂量")
	_fit("liquid")
	await process_frame
	await _picture("rack-measure")
	_type_check()
	first.ml-=1
	hit("facility/commit:"+id)
	check(not s.facilities.units[id].batch and _selected().size()==4 and ids[0] not in _selected() and s.inv.items.has_all(ids),"旧瓶的水量变了，其他原瓶和电券都还在")
	key(KEY_ESCAPE)

func _choice(action:String)->Button:
	for b in g.panel._choices:
		if b.is_visible_in_tree() and b.get_meta("intent","")==action: return b
	return null

func _undo_count()->int:
	return g.panel.card.get_children().filter(func(l):return l is Label and l.is_visible_in_tree() and l.text=="撤回").size()

func _motion(from:Vector2,to:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	event.position=to
	event.global_position=to
	event.relative=to-from
	root.push_input(event,true)

func _separate(pins,filtered:bool)->void:
	var toggle:Button=_choice("pin_mode")
	check(toggle!=null and pins.visible!=filtered and pins._list.visible==filtered,"只显示当前这一只随身包")
	if not toggle: return
	var box:Rect2=toggle.get_global_rect()
	var bag:Rect2=pins._list.get_global_rect() if filtered else pins._windows.bag.rect
	check(bag.encloses(box) and not g.panel.card.get_global_rect().intersects(box),"切换用料跟着包，不压机身")
	if not filtered: check(not box.intersects(pins._sort_area("bag")),"整理能单独点到")
	for b in g.panel._choices:
		if b!=toggle and b.is_visible_in_tree():
			check(not box.intersects(b.get_global_rect()),"切换与 %s 可以分别选中"%b.get_meta("intent",""))

func _empty()->void:
	var lines:={"strain":"strain","still":"refine","salvage":"cans"}
	for plan in lines:
		var line:String=lines[plan]
		var id:=_begin(plan)
		key(KEY_E)
		hit("facility/fill:"+id+":"+line)
		var entry:=root.gui_get_focus_owner()
		check(entry is Button and not entry.disabled and entry.is_visible_in_tree(),"无可用材料时仍能用键盘 "+line)
		if entry and entry.get_meta("intent","")=="back":
			key(KEY_ENTER)
			check(g.panel.arg=="use:"+id,"用机身上的叉退回工序 "+line)
		else: key(KEY_ESCAPE)
		key(KEY_ESCAPE)
		check(not g.s.facilities.units[id].batch,"空包无耗料 "+line)

func _fixed_bag()->void:
	var id:=_begin("stove")
	var s=g.s
	var ids:=supply({"grain":7,"grape":1,"grape_seed":1,"water":1,"soap":1})
	s.inv.window_layout.clear()
	g.show_page("pack","bag")
	await process_frame
	click(g.panel.pack._windows.bag.pin_rect.get_center())
	key(KEY_TAB)
	await process_frame
	var pins=g.panel.pins
	check(pins.visible,"钉住整包再合上")
	key(KEY_E)
	var recipe:="facility/fill:"+id+":bread"
	hit(recipe)
	if not is_instance_valid(pins._list):
		check(false,"固定包到了炉前")
		return
	for i in 10: g.step(1./60.)
	_separate(pins,false)
	await _picture("rack-pin")
	var uid:String=ids[1]
	pins._center_on(uid)
	var start:Vector2=pins._pointer
	var drop:=_choice("facility/undo:grain").get_global_rect().get_center()
	Gesture.mouse(g,start,true)
	var halfway:=start.lerp(drop,.55)
	_motion(start,halfway)
	check(pins._source==uid and pins._carrying() and _selected().is_empty(),"固定包拿起原件，仍未投料")
	await _picture("rack-pin-grip")
	key(KEY_ESCAPE)
	Gesture.mouse(g,drop,false)
	check(_selected().is_empty() and pins._source=="" and s.inv.items.has_all(ids),"固定包中断不留拖影")
	hit("pin_mode")
	_separate(pins,true)
	check(root.gui_get_focus_owner()==pins._toggle,"换成用料袋仍能用键盘切回")
	await _picture("rack-list")
	key(KEY_ENTER)
	_separate(pins,false)
	key(KEY_ENTER)
	_separate(pins,true)
	var button:=_choice("facility/slot:"+uid)
	if not button:
		check(false,"用料袋实际开启")
		return
	check(g.harbor_cursor._control(button)==Input.CURSOR_MOVE,"未选能抓取")
	for interrupt in ["escape","focus","other"]:
		start=button.get_global_rect().get_center()
		halfway=start.lerp(drop,.4)
		Gesture.mouse(g,start,true)
		_motion(start,halfway)
		_motion(halfway,halfway+Vector2(1,0))
		check(root.gui_is_dragging() and pins._list._lifted==button,"抓着实物 "+interrupt)
		match interrupt:
			"escape":
				await _picture("rack-list-grip")
				key(KEY_ESCAPE)
			"focus": pins._list.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"other": click(halfway,MOUSE_BUTTON_RIGHT)
		Gesture.mouse(g,drop,false)
		check(not root.gui_is_dragging() and not pins._list._lifted and _selected().is_empty(),"中断后原位 "+interrupt)
	hit("facility/slot:"+uid)
	button=_choice("facility/slot:"+uid)
	check(_selected()==[uid] and g.harbor_cursor._control(button)==Input.CURSOR_POINTING_HAND,"已选同一件切到点按退回")
	hit("facility/slot:"+uid)
	hit("facility/pouch:1")
	_separate(pins,true)
	hit("facility/slot:"+ids[6])
	hit("pin_mode")
	check(_selected()==[ids[6]] and pins.visible,"回到整包仍保留翻页选中的那一件")
	key(KEY_ESCAPE)
	check(g.panel.arg=="use:"+id and pins.visible and not pins._toggle,"退出投料时收起切换")
	hit(recipe)
	_separate(pins,false)
	hit("facility/select:"+id)
	check(_selected().size()==2 and _has("commit:"+id),"原本被挡住的配齐原料能直接点中")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(pins.visible and s.inv.items.has_all(ids) and not s.facilities.units[id].batch,"合上设备，固定包、料和炉子都在原位")
	pins._windows.bag.origin=Vector2(24,119)
	pins._layout_windows()
	pins._remember()
	key(KEY_E)
	hit(recipe)
	for i in 10: g.step(1./60.)
	_separate(pins,false)
	for piece in ids:
		pins._center_on(piece)
		var note:Dictionary=pins._material_plan(s.inv.items[piece])
		check(not note.area.intersects(g.panel.card.get_global_rect()) and Rect2(0,0,1600,900).encloses(note.area),"换边后物品说明不遮开工")
		for row in note.lines:
			check(pins._font.get_string_size(row,0,-1,note.px).x<=note.area.size.x-39.,"固定包的字在纸内")
	pins._center_on(ids[0])
	Gesture.move(g,pins._pointer)
	pins._process(.25)
	pins.queue_redraw()
	await _picture("rack-pin-hover")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	click(pins._windows.bag.close.get_center())
	check(not pins.visible,"收起固定包")

func _parallel_lines()->void:
	var seen:=[]
	for plan in C.PLANS:
		var lines:=C.lines_for(plan,3).filter(func(line):return line in C.PARALLEL_LINES)
		if not lines: continue
		var id:=_begin(plan)
		var u:Dictionary=g.s.facilities.units[id]
		for line in lines:
			seen.append(line)
			for tier in [2,3]:
				u.tier=tier
				var recipe:=C.machine_recipe(u,line,tier)
				var parts:=supply(recipe.need)
				g.show_page("facilities","use:"+id)
				hit("facility/fill:"+id+":"+line)
				var rack:=_rack()
				check(rack!=null and rack.capacity==tier,"能用的层数 "+line)
				if not rack: continue
				rack.grab_focus()
				key(KEY_END)
				check(_shows(C.list_text(g.s.inv,recipe.out)),"满层产量 "+line)
				hit("facility/select:"+id)
				check(_has("commit:"+id) and _selected().size()==parts.size(),"足料 "+line)
				_fit(line+" "+str(tier))
				key(KEY_ESCAPE)
				check(not u.batch and g.s.inv.items.has_all(parts),"取消不动料 "+line)
				for uid in parts: g.s.inv.remove(uid)
	check(seen.size()==C.PARALLEL_LINES.size(),"全部可同做的配方均覆盖")

func _poses()->void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	var view:=SubViewport.new()
	view.size=Vector2i(8*154,6*154)
	view.transparent_bg=true
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var art:=Control.new()
	view.add_child(art)
	art.size=Vector2(view.size)
	var boxes:={}
	art.draw.connect(func():
		for row in Icons.CROPS_AND_SEEDS.size():
			var kind:String=Icons.CROPS_AND_SEEDS[row]
			var shape:String=g.s.inv.info(kind).shape
			for rot in 8:
				var origin:=Vector2(154*rot,154*row)
				var dims:=Vector2(Grid.bounds(shape,rot))*64
				var at:=origin+Vector2(77,77)-dims*.5
				boxes[Vector2i(origin)]=[Rect2i(Vector2i(at),Vector2i(dims)),kind+" "+str(rot)]
				Icons.draw_pack(art,kind,at,shape,rot,64,Color.WHITE))
	for frame in 2: await process_frame
	await RenderingServer.frame_post_draw
	var img:Image=view.get_texture().get_image()
	check(img.save_png(OS.get_environment("APPDATA").path_join("rack-rotations.png"))==OK,"留存种袋与作物八向图")
	check(boxes.size()==48,"六件实物各八种朝向")
	for origin in boxes:
		var count:=0
		var escaped:=0
		var area:Rect2i=boxes[origin][0]
		for x in range(origin.x,origin.x+154):
			for y in range(origin.y,origin.y+154):
				if img.get_pixel(x,y).a<.8: continue
				count+=1
				if not area.has_point(Vector2i(x,y)): escaped+=1
		check(count>500 and not escaped,"实物应完整落在格内 "+boxes[origin][1])
	view.queue_free()
	await process_frame
