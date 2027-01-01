extends "res://tests/consumption_ui.gd"
## Inventory gestures with actual PackPanel mouse and keyboard events.
const Grid=preload("res://pack/grid.gd")
const Handset=preload("res://ui/handset.gd")
const Bag=preload("res://ui/facility_bag.gd")
const Prefs=preload("res://core/preferences.gd")

func _open(loc:String) -> void:
	panel.setup(s.inv,loc,"背包",T.FONT)
	panel.connect_actions(s,Callable())

func _mouse(at:Vector2,down:bool,button:=MOUSE_BUTTON_LEFT,ctrl:=false) -> void:
	var event:=InputEventMouseButton.new()
	event.position=at
	event.button_index=button
	event.pressed=down
	event.ctrl_pressed=ctrl
	panel._gui_input(event)

func _motion(at:Vector2) -> void:
	var ev:=InputEventMouseMotion.new()
	ev.position=at
	panel._gui_input(ev)

func _press(code:Key,ctrl:=false,shift:=false) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.ctrl_pressed=ctrl
	ev.shift_pressed=shift
	ev.pressed=true
	panel._input(ev)

func _at(loc:String,x:int,y:int) -> Vector2:
	var grid:Dictionary=panel._grids[loc]
	return grid.area.position+(Vector2(x,y)+Vector2(.5,.5))*grid.step

func _run() -> void:
	s.new_game(559)
	s.flow.stage="trading"
	s.flow.rank=3
	s.inv.opening_kit=false
	s.level=1
	s.feet=Vector2(Pack.Places.SHOP.kitchen[0],615)
	s.day.day=4
	root.add_child(panel)
	var inv=s.inv
	var raw:String=inv.add("raw","bag",50,"柜台")
	var cap:String=inv.add("cap","bag",50,"柜台")
	var obstacle:String=inv.add("cup","kitchen",50,"柜台")
	for model in [["soap",100,20,"1"],["slug_pistol",1200,500,"111/100"],["pellet",10,5,"1"]]:
		var info:Dictionary=inv.info(model[0])
		check([info.grams,info.price,info.shape]==model.slice(1),"03.01 item model "+model[0])
	_open("bag")
	await process_frame
	_tooltips(raw)
	_container_headers()
	var original:Dictionary=inv.items.duplicate(true)
	var old:Rect2=panel._windows.gear.rect
	var corner:=old.end-Vector2(5,5)
	_mouse(corner,true)
	_motion(corner+Vector2(22,25))
	_mouse(corner,false,MOUSE_BUTTON_WHEEL_UP)
	check(panel._moving=="gear","scroll release does not end resizing")
	_press(KEY_ESCAPE)
	check(panel._moving=="" and panel._windows.gear.rect==old and panel._windows.bag.rect.size==old.size,"cancel restores both windows")
	var title:=old.position+Vector2(52,32)
	_mouse(title,true)
	_motion(Vector2(70,title.y))
	_mouse(Vector2(70,title.y),false)
	check(panel._windows.gear.rect.position.x==18 and panel._windows.bag.rect.position.x>700,"move only the equipment window")
	corner=panel._windows.gear.rect.end-Vector2(5,5)
	_mouse(corner,true)
	_motion(corner+Vector2(146,146))
	_mouse(corner+Vector2(146,146),false)
	_tap(panel._windows.gear.pin_rect.get_center())
	check(panel._windows.gear.pin and panel._grids.bag.step==97,"gear scaling adjusts bag")
	var gear:Rect2=panel._windows.gear.rect
	_open("kitchen")
	check(panel._grids.bag.step==97 and panel._grids.kitchen.step==65 and panel._windows.gear.rect==gear,"T10 only gear pinned keeps shared scale")
	check(not panel._windows.kitchen.rect.intersects(gear),"new cabinet avoids pinned gear")
	var handle:Vector2=panel._windows.kitchen.rect.end-Vector2(6,6)
	_mouse(handle,true)
	_motion(handle-Vector2(65,65))
	_mouse(handle-Vector2(65,65),false)
	check(panel._grids.kitchen.step==52 and panel._windows.gear.rect==gear,"T10 independent cabinet scale")
	_open("kitchen")
	await process_frame
	check(panel._grids.bag.step==97 and panel._grids.kitchen.step==52 and inv.items==original,"T10 layout remembered without moving items")
	var grip:=_at("bag",0,1)
	_mouse(grip,true)
	check(panel._held==raw and panel._grip==Vector2i(0,1),"T08 grabbed actual occupied cell")
	var save:=KeyMap.dump()
	check(KeyMap.rebind(KEY_R,KEY_Y)=="","remap rotation")
	_press(KEY_R)
	check(panel._rot==0,"old rotation key unbound")
	for i in 4:
		_press(KEY_Y)
		check(Grid.cells("10/11",panel._rot).has(panel._grip),"T08 rotation keeps grip")
	for i in 2: _press(KEY_F,false,true)
	check(panel._grip==Vector2i(0,1) and panel._rot==0,"T08 restored after two vertical mirrors")
	_mouse(grip,true,MOUSE_BUTTON_WHEEL_DOWN)
	_mouse(grip,true,MOUSE_BUTTON_WHEEL_UP)
	check(panel._grip==Vector2i(0,1) and panel._rot==0,"wheel rotation reversible")
	KeyMap.restore(save)
	var occupied:=_at("kitchen",0,1)
	_motion(occupied)
	_mouse(occupied,false)
	check(inv.items==original and panel._held=="","T10 collision cannot swap or duplicate")
	_mouse(grip,true)
	_motion(_at("kitchen",2,2))
	_press(KEY_F)
	panel._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(inv.items==original and panel._held=="","lost focus restores source mask")
	_mouse(grip,true)
	var spot:=_at("kitchen",3,2)
	_motion(spot)
	_mouse(spot,false)
	check(inv.items[raw].loc=="kitchen" and inv.items[raw].x==3 and inv.items[raw].y==1 and inv.items[cap]==original[cap],"T10 successful target anchor uses destination scale")
	_mouse(_at("kitchen",1,1),true)
	_motion(_at("bag",3,2))
	check(not panel._batch.has(cap),"T08 marquee stays in its own grid")
	_mouse(_at("bag",3,2),true,MOUSE_BUTTON_RIGHT)
	check(not panel._boxing and panel._menu.is_empty() and panel._batch.is_empty(),"right-click cancels marquee")
	_tap(panel._windows.kitchen.close.get_center())
	_motion(Vector2(2,2))
	_press(KEY_A,true)
	check(panel._batch==[cap] and not panel._batch.has(obstacle),"Ctrl+A never targets a hidden cabinet")
	_press(KEY_ESCAPE)
	_press(KEY_ESCAPE)
	check(panel._windows.gear.open and not panel._windows.bag.open,"Esc leaves the pinned window")
	var snapshot:Dictionary=inv.items.duplicate(true)
	_press(KEY_F)
	check(snapshot==inv.items,"closed container ignores take-all key")
	var copy=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))),"load pinned layout")
	check(copy.inv.window_layout.size()==inv.window_layout.size() and copy.inv.window_layout.has_all(inv.window_layout.keys()),"T10 same layout keys")
	for name in inv.window_layout:
		if name=="snap": continue
		var actual:Array=copy.inv.window_layout[name]
		var expected:Array=inv.window_layout[name]
		check(actual.slice(0,2)==expected.slice(0,2) and actual.slice(3)==expected.slice(3) and is_equal_approx(actual[2],expected[2]),"T10 saved pose "+name)
	_open("bag")
	_motion(_at("bag",1,0))
	panel._process(.149)
	check(panel._hover_id==cap and panel._hover_time<.15,"T09 hover delay")
	panel._process(.002)
	check(panel._hover_time>=.15,"T09 hover enabled")
	_motion(Vector2(2,2))
	check(panel._hover_id=="","leaving hides item")
	check(inv.set_mark([cap],"lock",true)=="" and inv.stockable(inv.items[cap]),"position lock applies to sorting only")
	_motion(_at("bag",1,0))
	_mouse(panel._pointer,true,MOUSE_BUTTON_RIGHT,true)
	check(inv.items[cap].loc=="kitchen" and inv.items[cap].lock,"T11 explicit restock of locked location, same UID")
	for kind in ["chem","energy","relic","design","beef","water","empty_bottle","test_cell","card","document","pellet"]:
		var a:String=inv.add(kind,"kitchen",65,"来源")
		var b:String=inv.add(kind,"kitchen",65,"来源")
		check(a!="" and b!="","two real items "+kind)
		check((inv.merge_stack(a,b)=="")== (kind in ["card","document","pellet"]),"03.09 stack permissions "+kind)
		inv.remove(a)
		inv.remove(b)
	panel.queue_free()
	await process_frame
	await _workspaces()
	print("Pack windows 019 · %d checks, %d failed"%[checks,failed])
	quit(int(failed>0 or checks<156))

func _container_headers() -> void:
	var legacy:=T.large
	var view:=Pack.new()
	root.add_child(view)
	for large in [false,true]:
		T.large=large
		for key in ["trail_box_villa_store","relay","trail_box_pump"]:
			for loc:String in [key,"ground_"+key]:
				view.setup(s.inv,loc,"背包",T.FONT)
				var win:Dictionary=view._windows[loc]
				win.scale=.6
				view._layout_windows()
				var caption:=view._container_title(loc,Pack.NAMES.get(loc,""))
				var other:String=key if loc!=key else "ground_"+key
				var next:=view._container_title(other,Pack.NAMES.get(other,""))
				var end:float=win.rect.position.x+33+T.display().get_string_size(caption,0,-1,T.px(23)).x
				check(end<view._manifest.position.x and view._manifest.end.x<=win.pin_rect.position.x,caption+" 与切换按钮、图钉分开")
				check(T.FONT.get_string_size(next,0,-1,T.px(T.ACTION)).x<view._manifest.size.x,"切换处完整显示 "+next)
				win.open=false
				view._position_inspect("")
				var tab:Rect2=view._tabs[loc]
				check(T.FONT.get_string_size(view._tab_caption(loc),0,-1,T.px(T.BODY)).x<tab.size.x and tab.end.x<=view._close.position.x,"折叠后柜名不挤关闭键 "+caption)
		check(T.FONT.get_string_size(Pack.STASH_NOTE,0,-1,T.px(20)).x<=Pack.STASH_WIDTH and T.FONT.get_string_size(Pack.STASH_RISK,0,-1,T.px(T.BODY)).x<=Pack.STASH_WIDTH,"孤品放下前，两句清走风险完整可读")
	view.free()
	T.large=legacy

func _tooltips(raw:String) -> void:
	var inv=s.inv
	var sample:Dictionary=inv.items[raw].duplicate(true)
	var remembered:Dictionary=s.market.orders.duplicate(true)
	var legacy:=T.large
	var keys:=["harbor","clinic","lab","safety","new","pier"]
	for name in keys:
		s.market.orders[name]={"name":"码头联合供水站企业实验室长单采购员的紧急补充订单","due":24}
	var bottle:Dictionary=inv.items[raw]
	bottle.order_tags=keys
	bottle.personal=true
	bottle.lock=true
	bottle.quality=88.38
	bottle.cost=125
	var largest:=""
	var wrong:=[]
	for key in inv._catalog:
		var info:Dictionary=inv._catalog[key]
		if info.name.length()>largest.length(): largest=info.name
		if not info.tags.size() in [1,2,3]: wrong.append(key)
	check(wrong.is_empty(),"one to three classification tags "+str(wrong))
	for large in [false,true]:
		T.large=large
		for compact in [false,true]:
			for proof in [0,3]:
				bottle.proof=proof
				var plan:Dictionary=panel._detail_plan(bottle,compact)
				var body:String=plan.first+"".join(plan.lines)+plan.mass
				check(body.count("紧急补充订单")==keys.size() and "自留" in body and "固定位置" in body,"multiple order notes at both sizes")
				check(("88.3" in body)==(proof==3) and ("基价" in body)==(proof==3),"quality and base price only after evidence")
				check(Rect2(0,0,1600,900).encloses(plan.slip) and plan.slip.end.y<=(741 if compact else 610),"no tooltip spills into actions")
				check(plan.lines.all(func(t):return T.FONT.get_string_size(t,0,-1,plan.px).x<=588),"wrap a long contract name")
				check(plan.title_px==T.px(Pack.ItemText.NAME_PX),"物名与检视、饮用确认同字号")
				check(T.story().get_string_size(largest,0,-1,plan.title_px).x<=plan.width,"最长货名用固定宋体字号完整显示")
	T.large=legacy
	inv.items[raw]=sample
	s.market.orders=remembered

func _drag_title(origin:Vector2,delta:Vector2,reset:=false,abort:=false) -> void:
	var down:=InputEventMouseButton.new()
	down.position=origin
	down.global_position=origin
	down.button_index=MOUSE_BUTTON_LEFT
	down.double_click=reset
	down.pressed=true
	root.push_input(down,true)
	if not reset:
		var ev:=InputEventMouseMotion.new()
		ev.position=origin+delta
		ev.global_position=ev.position
		ev.relative=delta
		ev.button_mask=MOUSE_BUTTON_MASK_LEFT
		root.push_input(ev,true)
	if abort: _key(KEY_ESCAPE)
	down.position=origin+delta
	down.global_position=down.position
	down.pressed=false
	root.push_input(down,true)

func _workspaces() -> void:
	var g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.quiet_motion=true
	g.panel.instant=true
	g.s.flow.stage="trading"
	g.s.flow.rank=3
	g.s.market.flags.shop_rank=3
	g.s.trade.clues.number=2
	g.s.day.day=12
	g.s.day.cash=4000
	g.s.level=1
	g.s.feet=Vector2(1176,615)
	g._sync(true)
	g.show_page("mobile")
	var phone=g.panel.get_children().filter(func(node):return node is Handset).front()
	var apps:Array=phone.buttons.map(func(b):return b.get_meta("intent",""))
	check(apps.size()==6 and ["page/shop_rank","page/suppliers","page/local_stock","phone","page/mail","page/bulletin"].all(func(cmd):return cmd in apps),"T11 批发与旧街摊入口并存，不添加客单应用")
	var title:Vector2=phone.bezel.position+Vector2(188,53)
	_drag_title(title,Vector2(-350,0))
	var moved:Vector2=phone.bezel.position
	check(moved==Vector2(472,10),"drag phone bezel")
	g.show_page("bulletin")
	phone=g.panel.get_children().filter(func(node):return node is Handset).front()
	check(phone.bezel.position==moved,"same phone across apps")
	_drag_title(moved+Vector2(145,48),Vector2(55,0),false,true)
	check(g.panel.page=="bulletin" and phone.bezel.position==moved,"cancel phone drag, stay on page")
	_drag_title(moved+Vector2(145,48),Vector2.ZERO,true)
	check(phone.bezel.position==Handset.DEFAULT_AT,"reset phone title")
	g.panel.clear()
	var f=g.s.facilities
	check(f.buy(g.s,"stove")=="","stove plan")
	var parts:=[]
	for kind in f.PLANS.stove[3]:
		for i in f.PLANS.stove[3][kind]: parts.append(g.s.inv.add(kind,"bag",50,"材料"))
	check(f.place(g.s,"stove",parts,1164,1,1,false)=="","place stove")
	var uid:String=g.s.inv.add("grain","bag",60,"粮站")
	g.s.inv.items[uid].order_tags=["sample"]
	check(f.available(g.s,{"grain":1}).is_empty() and f.available(g.s,{"grain":1},true)==[uid],"multi-order tag remains a manual choice")
	g.s.inv.hold(uid)
	g.show_page("facilities","use:unit_1")
	g.command("facility/fill:unit_1:bread")
	check(not g.panel.arg.contains(uid),"tagged material is not silently added from hand")
	var tagged:Array=g.panel._choices.filter(func(b):return b.get_meta("intent","")=="facility/slot:"+uid)
	check(tagged.size()==1 and "订单" in tagged[0].accessibility_name and tagged[0].get_parent().get_children().any(
		func(l):return l is Label and l.is_visible_in_tree() and l.text=="订单" and absf(l.get_global_rect().get_center().y-tagged[0].get_global_rect().get_center().y)<32
	),"选料时同一行看得见也读得到订单标记")
	var card:Control=g.panel.card
	var bag=g.panel.get_children().filter(func(node):return node is Bag).front()
	var initial:=card.get_rect()
	var inventory:Dictionary=g.s.inv.items.duplicate(true)
	_drag_title(card.position+Vector2(92,44),Vector2(-37,10))
	check(card.position==initial.position+Vector2(-37,10) and card.size==initial.size,"machine position, fixed size")
	var slate:Node=card.get_node_or_null("WorkSlate")
	check(slate is NinePatchRect and slate.get_global_rect().is_equal_approx(card.get_global_rect()) and not g.panel._wash,"原木板随设备移动，不再叠一张墨纸")
	_drag_title(card.position+Vector2(92,44),Vector2(66,0),false,true)
	check(card.position==initial.position+Vector2(-37,10) and g.panel.arg=="fill:unit_1:bread","escape cancels machine drag")
	_drag_title(bag.position+bag.size-Vector2(6,6),Vector2(-48,-53))
	var zoom:Vector2=bag.scale
	check(zoom.x<1. and zoom.x==zoom.y and card.size==initial.size,"pouch scales independently")
	_drag_title(bag.position+bag.PIN.get_center()*zoom,Vector2.ZERO)
	check(bag.pinned,"pin material pouch")
	var posed:Dictionary=Prefs.select({},g.s.inv.window_layout).layout
	check(posed.has_all(["production/machine","machine/pins/pouch","phone/body"]),"preferences retain presentation only")
	g.command("facility/slot:"+uid)
	check(g.panel.arg.contains(uid) and g.s.inv.items==inventory,"draft is only a reference")
	check(g.panel.card.position==initial.position+Vector2(-37,10),"machine remains in place after selection")
	g.show_page("facilities","fill:unit_1:upgrade")
	bag=g.panel.get_children().filter(func(node):return node is Bag).front()
	check(bag.scale==zoom and bag.pinned and g.panel.card.position==initial.position,"pin persists, upgrade position separate")
	g.s.inv.items[uid].erase("order_tags")
	g.s.inv.hold("")
	await _pinned(g,uid)
	g.queue_free()
	await process_frame

func _pinned(g,uid:String) -> void:
	g.s.inv.window_layout.clear()
	g.show_page("pack","bag")
	panel=g.panel.pack
	await process_frame
	_tap(panel._windows.bag.pin_rect.get_center())
	var original:Rect2=panel._windows.bag.rect
	_key(KEY_TAB)
	await process_frame
	var pins=g.panel.pins
	check(not g.panel.visible and pins and pins.visible and pins._windows.bag.rect==original and not pins._windows.gear.open,"pinned bag remains in the shop")
	if not pins or not pins.visible: return
	check(not pins._has_point(Vector2(77,81)),"world gestures outside the bag pass through")
	_drag_title(original.position+Vector2(91,25),Vector2(80,8))
	check(pins._windows.bag.rect.position==original.position+Vector2(80,8),"drag pinned bag without a modal page")
	var moved:Rect2=pins._windows.bag.rect
	var f=g.s.facilities
	for key in ["test_station","power"]:
		var parts:=[]
		for kind in f.PLANS[key][3]:
			for n in f.PLANS[key][3][kind]: parts.append(g.s.inv.add(kind,"bag",60,"施工件"))
		check(f.buy(g.s,key)=="" and f.place(g.s,key,parts,1187 if key=="test_station" else 1210,1,1,false)=="","second and third workbench "+key)
	for id in ["unit_1","unit_2","unit_3","unit_1"]:
		if not f.units.has(id): return
		g.s.feet=Vector2(f.approach(f.units[id]),615)
		g._sync(true)
		g.interact(id)
		await process_frame
		check(g.panel.arg=="use:"+id and pins.visible and pins._windows.bag.rect==moved,"three consecutive stations "+id)
		_key(KEY_ESCAPE)
		check(not g.panel.visible and pins.visible and pins._inv==g.s.inv,"one live bag between machines")
	for view in ["use:unit_1","manage:unit_1","fill:unit_1:upgrade","use:unit_1","fill:unit_1:bread"]:
		g.show_page("facilities",view)
		await process_frame
		check(pins.visible and pins._windows.bag.rect==moved and g.panel.arg==view,"retain bag on "+view)
		check(not g.panel.card.get_rect().intersects(moved),"machine avoids bag "+view+" "+str(g.panel.card.get_rect())+" "+str(moved))
	check(pins._list and not pins._list.visible and pins._toggle.visible,"hide second material view by default")
	if not pins._list: return
	pins._toggle.pressed.emit()
	check(not pins.visible and pins._list.visible,"switch to filtered material list")
	pins._toggle.pressed.emit()
	check(pins.visible and not pins._list.visible,"return to spatial bag")
	var slot:Button=g.panel._choices.filter(func(b):return b.get_meta("intent","")=="facility/undo:grain").front()
	pins._center_on(uid)
	var from:Vector2=pins._pointer
	var drop:Vector2=slot.get_global_rect().get_center()
	_drag_title(from,drop-from,false,true)
	check(not g.panel.arg.contains(uid) and pins._source=="" and g.s.inv.items.has(uid),"cancel a drag over a material slot")
	_drag_title(from,drop-from)
	check(g.panel.arg.contains(uid) and g.s.inv.items[uid].loc=="bag","drag actual grain to machine without consuming")
	_key(KEY_ESCAPE)
	check(g.panel.arg=="use:unit_1" and pins.visible and g.s.inv.items.has(uid),"cancel material draft, leave pin")
	_key(KEY_ESCAPE)
	check(not g.panel.visible and pins.visible,"close machine, keep pin")
	g.show_page("counter_stock")
	check(not pins.visible,"one bag view at the counter")
	g.panel.clear()
	var layout:Dictionary=Prefs.select({},g.s.inv.window_layout).layout
	check(layout.has("1/pins/bag") and layout["1/pins/bag"][0]==moved.position.x,"pinned geometry saved")
	_drag_title(pins._windows.bag.close.get_center(),Vector2.ZERO)
	check(not pins.visible and not g.s.inv.window_layout.has("1/pins/bag"),"close clears pin")
	g.show_page("pack","bag")
	check(not g.panel.pack._windows.bag.pin,"unpin remains off on reopening")
