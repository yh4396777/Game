extends Control
const Relative=preload("res://core/relative_time.gd")
## One panel browses the independently packed orders that have arrived.
## Inventory ownership changes only at Supply.collect_many.
const Supply=preload("res://shop/supplies.gd")
const Grid=preload("res://pack/grid.gd")
const StockGrid=preload("res://ui/stock_grid.gd")
const Goods=preload("res://pack/consumables.gd")
const Icons=preload("res://ui/icons.gd")
const Text=preload("res://ui/item_text.gd")
const T=preload("res://ui/theme.gd")
var p
var s
var orders:={}
var order:=""
var rows:={}
var selected:=[]
var weight:=""
var overweight:=false
var cursor:=-1
var buttons:={}
var window:=Rect2(826,252,64+Supply.COLUMNS*StockGrid.CELL,165+3*StockGrid.CELL)
var clip:=Control.new()
var overlay:=Control.new()
var step:=56
var top:=0.
var limit:=0.
var drag:=""
var anchor:=Vector2.ZERO
var initial:=Rect2()
var direction:=Vector2.ZERO
var point:=Vector2.ZERO
var minus:=false
var hover:=-1
var elapsed:=0.
var menu:=Rect2()
var menu_held:=-1
var bag_window:=Rect2(65,143,0,0)
var bag_grid:=Rect2()
var bag_step:=65
var bag_visible:=true
var carry:=-1
var rotation_id:=0
var grip:=Vector2i.ZERO

func setup(panel,requested:String) -> void:
	p=panel
	s=p.s
	order=requested
	name="DeliveryBox"
	p.add_child(self)
	size=Vector2(1600,900)
	focus_mode=Control.FOCUS_ALL
	mouse_filter=Control.MOUSE_FILTER_STOP
	accessibility_name="配送箱"
	mouse_exited.connect(_clear_hover)
	clip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip.clip_contents=true
	clip.draw.connect(_grid)
	add_child(clip)
	for key in ["back","prev","next","bag","stock"]:
		var title:String={"back":"×","prev":"上一箱","next":"下一箱","bag":"放随身包","stock":"放售货柜"}[key]
		var b:=T.button(self,title,Rect2(0,0,130,52),_press.bind(key),key=="bag",T.px(20))
		b.set_meta("intent","back" if key=="back" else "delivery_"+key)
		b.accessibility_name="关闭" if key=="back" else title
		buttons[key]=b
		p._choices.append(b)
	overlay.size=size
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.gui_input.connect(_menu_pointer)
	overlay.draw.connect(_overlay)
	add_child(overlay)
	var saved=s.inv.window_layout.get("delivery",[])
	if saved is Array and saved.size()==4 and saved.all(func(n):return (n is float or n is int) and is_finite(n)):
		window=Rect2(saved[0],saved[1],saved[2],saved[3])
	var bag=s.inv.window_layout.get("delivery_bag",[])
	if bag is Array and bag.size()==3 and bag.all(func(n):return (n is float or n is int) and is_finite(n)):
		bag_window.position=Vector2(bag[0],bag[1])
		bag_step=int(bag[2])
	_refresh()
	grab_focus()

func _refresh() -> void:
	orders.clear()
	var valid:=Supply.prepare(s)
	for row in s.flow.deliveries if valid else []:
		if row.eta>s.day.day: continue
		var key:=str(row.order)
		if not orders.has(key): orders[key]={}
		orders[key][int(row.uid)]=Supply.preview(s,row)
	if not orders.has(order): order=orders.keys().front() if orders else ""
	rows=orders.get(order,{})
	selected=selected.filter(func(uid):return rows.has(uid))
	if not rows.has(cursor): cursor=rows.keys().front() if rows else -1
	hover=-1
	_close_menu()
	drag=""
	carry=-1
	_layout()
	_update()

func _layout() -> void:
	window.size=window.size.clamp(Vector2(568,330),Vector2(916,840))
	window.position=window.position.clamp(Vector2(18,20),Vector2(1582,879)-window.size)
	var dims:Vector2i=s.inv.dimensions("bag")
	bag_step=clampi(bag_step,40,mini(90,floori(637./maxi(dims.x,dims.y))))
	bag_grid.size=Vector2(dims*bag_step)
	bag_window.size=bag_grid.size+Vector2(52,139)
	bag_window.position=bag_window.position.clamp(Vector2(18,20),Vector2(1582,879)-bag_window.size)
	bag_grid.position=bag_window.position+Vector2(26,78)
	clip.position=window.position+Vector2(26,79)
	# 窄窗也给货名两行，最下一行只给重量。换货时网格不跳动。
	clip.size=window.size-Vector2(52,204 if T.large else 172)
	step=floori((clip.size.x-12)/Supply.COLUMNS)
	var lines:=0
	for item in rows.values():
		lines=maxi(lines,item.y+Grid.bounds(s.inv.info(item.kind).shape,Grid.orientation(item)).y)
	limit=maxf(0.,lines*step-clip.size.y)
	top=clampf(top,0.,limit)
	var x:=window.end.x
	var y:=window.position.y+14
	var layout:={"back":Rect2(x-74,y,50,52),"prev":Rect2(x-412,y,119,52),"next":Rect2(x-208,y,119,52),
		"bag":Rect2(x-167,window.end.y-72,137,56),"stock":Rect2(x-318,window.end.y-72,137,56)}
	for key in layout:
		buttons[key].position=layout[key].position
		buttons[key].size=layout[key].size
	_redraw()

func _redraw() -> void:
	queue_redraw()
	clip.queue_redraw()
	overlay.queue_redraw()

func _ids() -> Array:
	if selected: return selected.duplicate()
	return [cursor] if rows.has(cursor) else []

func _can_stock() -> bool:
	return s.inv.can_restock(s,"bag") and _ids().any(func(uid):return s.inv.stockable(rows[uid]))

func _update() -> void:
	var ids:=_ids()
	var token:=",".join(ids.map(func(uid):return str(uid)))
	var choosing:=not menu.has_area() and drag!="carry"
	buttons.bag.visible=choosing and not ids.is_empty()
	buttons.stock.visible=choosing and _can_stock()
	buttons.bag.set_meta("intent","receive/"+token)
	buttons.stock.set_meta("intent","receive_stock/"+token)
	if ids:
		var item:Dictionary=rows[ids.front()]
		var subject:String=Supply.title(s,item.kind) if ids.size()==1 else "%d 件"%ids.size()
		var grams:=0
		for uid in ids: grams+=s.inv.grams_of(rows[uid])
		var excess:int=s.inv.weight()+grams-s.inv.limit()
		overweight=excess>0
		weight="超重 "+Text.weight(excess) if overweight else Text.weight(grams)
		buttons.bag.accessibility_description=weight
		buttons.stock.accessibility_description=weight
		buttons.bag.accessibility_name=subject+"放随身包"
		buttons.stock.accessibility_name=subject+"放售货柜"
		var bin:=Supply.stock_bin(s,item.kind,item.q,Grid.orientation(item)) if ids.size()==1 and buttons.stock.visible else ""
		buttons.stock.tooltip_text="放到"+s.inv.bin_name(bin) if bin!="" else ""
	buttons.prev.visible=orders.size()>1
	buttons.next.visible=orders.size()>1
	_redraw()

func _press(op:String) -> void:
	_close_menu()
	if op in ["prev","next"]:
		var index:=orders.keys().find(order)
		order=orders.keys()[wrapi(index+(-1 if op=="prev" else 1),0,orders.size())]
		top=0.
		_refresh()
		grab_focus()
		return
	if buttons[op].visible: p.command.emit(buttons[op].get_meta("intent"))

func collect(g,token:String,restock:bool) -> void:
	var button:Button=buttons.stock if restock else buttons.bag
	if not button.visible or not is_visible_in_tree() or token!=str(button.get_meta("intent")).get_slice("/",1): return
	var ids:=_ids()
	var current:=ids.all(func(uid):
		return s.flow.deliveries.any(func(row):return row.uid==uid and str(row.get("order",""))==order and row.eta<=s.day.day))
	if not ids or not current:
		_refresh()
		g.toast("货对不上了，再看一眼配送箱。")
		return
	var report:Dictionary
	var first_arrival:bool=s.flow.supply_serial==s.flow.deliveries.size()
	if not restock and drag=="placing" and ids==[carry] and bag_grid.has_point(point):
		var error:=Supply.collect(s,carry,false,_bag_cell(),rotation_id)
		report={"moved":int(error==""),"remaining":int(error!=""),"reason":error}
	else:
		report=Supply.collect_many(s,ids,restock)
	_refresh()
	if report.remaining:
		var reason:String=report.reason
		if report.moved: reason="已放入 %d 件，剩余 %d 件。"%[report.moved,report.remaining]+reason
		g.toast(reason)
	elif report.moved and first_arrival and (restock or not bag_visible):
		g.toast("已放入售货柜。" if restock else "已装进随身包。")
	if report.moved:
		s.changed()
		g._sync()
		g.audio.cue("paper")
		if not orders: p.clear()
		else: grab_focus()
		g.checkpoint()

func _origin(item:Dictionary) -> Vector2:
	return Vector2(item.x,item.y)*step

func _cells(item:Dictionary) -> Array[Vector2i]:
	return Grid.cells(s.inv.info(item.kind).shape,Grid.orientation(item))

func _at(local:Vector2) -> int:
	for uid in rows:
		var item:Dictionary=rows[uid]
		for cell in _cells(item):
			if Rect2(_origin(item)+Vector2(cell)*step,Vector2.ONE*step).has_point(local): return uid
	return -1

func _box() -> Rect2:
	var stop:=point.clamp(clip.position,clip.get_rect().end)-clip.position+Vector2(0,top)
	return Rect2(anchor,stop-anchor).abs()

func _inside() -> Array:
	var box:=_box()
	var ids:=[]
	for uid in rows:
		var item:Dictionary=rows[uid]
		for cell in _cells(item):
			if box.has_point(_origin(item)+(Vector2(cell)+Vector2(.5,.5))*step):
				ids.append(uid)
				break
	return ids

func _select(ids:Array) -> void:
	for uid in ids:
		if not rows.has(uid): continue
		cursor=uid
		if minus: selected.erase(uid)
		elif uid not in selected: selected.append(uid)
	if minus and not selected: cursor=-1
	_update()

func _bag_cell() -> Vector2i:
	return Vector2i(((point-bag_grid.position)/bag_step).floor())-grip

func _drop_bag() -> void:
	if not rows.has(carry): return
	# 松手才把这件货的原编号和落格送给领取事务。预览不改原来的多选。
	drag="placing"
	cursor=carry
	selected.clear()
	_update()
	_press("bag")

func _landing()->bool:
	return bag_visible and bag_grid.has_point(point) and not window.has_point(point)

func _end_drag()->void:
	drag=""
	carry=-1
	hover=-1
	_update()

func _gui_input(event:InputEvent) -> void:
	if not event is InputEventMouse: return
	point=event.position
	var local:=point-clip.position+Vector2(0,top)
	var within:=clip.get_rect().has_point(point)
	var uid:=_at(local) if within else -1
	if hover!=uid:
		hover=uid
		elapsed=0.
	_redraw()
	if event is InputEventMouseMotion:
		if drag=="box" and carry>=0 and anchor.distance_to(local)>=5.:
			drag="carry"
			_update()
		elif drag=="move_bag":
			bag_window.position=initial.position+point-anchor
			_layout()
		elif drag=="size_bag":
			var dims:Vector2i=s.inv.dimensions("bag")
			var change:Vector2=(point-anchor)*direction
			bag_step=roundi((initial.size.x-52+change.x)/dims.x if absf(change.x)>absf(change.y) else (initial.size.y-139+change.y)/dims.y)
			_layout()
			if direction.x<0: bag_window.position.x=initial.end.x-bag_window.size.x
			if direction.y<0: bag_window.position.y=initial.end.y-bag_window.size.y
			_layout()
		elif drag=="move":
			window.position=initial.position+point-anchor
			_layout()
		elif drag=="size":
			window.size=(initial.size+(point-anchor)*direction).clamp(Vector2(568,330),Vector2(916,840))
			if direction.x<0: window.position.x=initial.end.x-window.size.x
			if direction.y<0: window.position.y=initial.end.y-window.size.y
			_layout()
		elif drag=="scroll": top=clampf(top+event.relative.y*(limit+clip.size.y)/clip.size.y,0.,limit)
		return
	if not event is InputEventMouseButton: return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed and drag=="":
			top=clampf(top+step*event.factor*(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),0.,limit)
			hover=-1
		return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
	# 拖拽始终由左键完成。交错的右键不能代替松手，也不能把另一件货装包。
	if drag!="" and event.button_index!=MOUSE_BUTTON_LEFT: return
	if not event.pressed:
		if drag in ["carry","box"] and carry>=0 and _landing():
			_drop_bag()
		elif drag=="box":
			if _box().size.length()<5:
				var first:=_at(anchor)
				if first in selected: minus=true
				if first!=-1: _select([first])
				else: selected.clear(); cursor=-1; _update()
			else: _select(_inside())
		elif drag in ["move_bag","size_bag"]:
			s.inv.window_layout.delivery_bag=[bag_window.position.x,bag_window.position.y,bag_step]
		elif drag in ["move","size"]:
			s.inv.window_layout.delivery=[window.position.x,window.position.y,window.size.x,window.size.y]
		if drag!="": _end_drag()
		return
	grab_focus()
	if not window.has_point(point):
		if event.button_index!=MOUSE_BUTTON_LEFT or not bag_visible or not bag_window.has_point(point): return
		initial=bag_window
		anchor=point
		var local_bag:=point-bag_window.position
		if minf(local_bag.x,bag_window.size.x-local_bag.x)<17 and minf(local_bag.y,bag_window.size.y-local_bag.y)<17:
			direction=(local_bag-bag_window.size*.5).sign()
			drag="size_bag"
		elif local_bag.y<69:
			if local_bag.x>bag_window.size.x-60: bag_visible=false
			else: drag="move_bag"
		return
	if event.button_index==MOUSE_BUTTON_RIGHT:
		if uid==-1: return
		cursor=uid
		if uid not in selected: selected.clear()
		_update()
		if event.ctrl_pressed: _press("stock")
		else:
			_menu_at(point)
		return
	initial=window
	anchor=point
	var pos:=point-window.position
	if minf(pos.x,window.size.x-pos.x)<17 and minf(pos.y,window.size.y-pos.y)<17:
		direction=(pos-window.size*.5).sign()
		drag="size"
	elif pos.y<69: drag="move"
	elif within:
		if local.x>clip.size.x-12 and limit>0:
			drag="scroll"
			return
		drag="box"
		anchor=local
		minus=event.shift_pressed
		# 格心抓货，空地、格线与 Ctrl 拖动仍可框选，Shift 框减。
		var offset:=local.posmod(step)
		var edge:=step*.10
		var on_prop:=Rect2(edge,edge,step-edge*2,step-edge*2).has_point(offset)
		carry=uid if on_prop and not minus and not event.ctrl_pressed else -1
		if carry>=0:
			grip=Vector2i(((local-_origin(rows[carry]))/step).floor())
			rotation_id=Grid.orientation(rows[carry])

func _menu_at(pos:Vector2) -> void:
	var dims:=Vector2(185,104 if _can_stock() else 52)
	var high:=clip.get_rect().end-dims
	var here:=pos.clamp(clip.position,high)
	# 从物件边缘往空处找位置。菜单不盖住手上那件，优先让旁边几件也露出来。
	var best:=INF
	for i in Supply.COLUMNS+1:
		var at:=Vector2(minf(clip.position.x+i*step+6.,high.x),here.y)
		var area:=Rect2(at,dims)
		var score:=at.distance_to(here)
		for uid in rows:
			var origin:=clip.position+_origin(rows[uid])-Vector2(0,top)
			for cell in _cells(rows[uid]):
				if area.intersects(Rect2(origin+Vector2(cell)*step,Vector2.ONE*step).grow(-3.)):
					score+=100000. if uid==cursor else 1000.
		if score<best:
			best=score
			menu=area
	point=menu.position+Vector2(50,26)
	menu_held=-1
	hover=-1
	# 遮住箱底的两个同名按钮。面板外点一下只收起菜单。
	overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	grab_focus()
	_update()
	_describe_menu()

func _describe_menu()->void:
	if not menu.has_area(): return
	var active:=_menu_row()
	accessibility_description=""
	if active>=0:
		var action:Button=buttons.bag if active==0 else buttons.stock
		accessibility_description=action.accessibility_name+"　"+weight

func _close_menu()->void:
	if not menu.has_area(): return
	menu=Rect2()
	menu_held=-1
	accessibility_description=""
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_update()

func _menu_row()->int:
	return int((point.y-menu.position.y)/52.) if menu.has_point(point) else -1

func _menu_pointer(event:InputEvent)->void:
	if not menu.has_area() or not event is InputEventMouse: return
	point=event.position
	_describe_menu()
	overlay.queue_redraw()
	if not event is InputEventMouseButton: return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
	var row:=_menu_row()
	if event.pressed:
		if row<0 or event.button_index!=MOUSE_BUTTON_LEFT:
			_close_menu()
		else:
			menu_held=row
	elif event.button_index==MOUSE_BUTTON_LEFT:
		var apply:=row>=0 and row==menu_held
		_close_menu()
		if apply: _press("bag" if row==0 else "stock")

func _clear_hover() -> void:
	if hover<0: return
	hover=-1
	overlay.queue_redraw()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if not buttons: return
		_close_menu()
		_end_drag()

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	var viewport:=get_viewport()
	if menu.has_area():
		viewport.set_input_as_handled()
		if event.keycode==KEY_ESCAPE:
			_close_menu()
		elif menu_held<0:
			match event.keycode:
				KEY_UP,KEY_DOWN,KEY_TAB:
					var second:=menu.size.y>52 and _menu_row()==0
					point=menu.position+Vector2(50,78 if second else 26)
					_describe_menu()
				KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
					var row:=_menu_row()
					if row>=0: _press("bag" if row==0 else "stock")
		overlay.queue_redraw()
		return
	if event.keycode==KEY_TAB and drag=="":
		bag_visible=not bag_visible
		get_viewport().set_input_as_handled()
		_redraw()
		return
	if drag in ["box","carry"] and carry>=0 and event.keycode in [KEY_R,KEY_F]:
		var shape:String=s.inv.info(rows[carry].kind).shape
		drag="carry"
		if event.keycode==KEY_R:
			grip=Grid.rotate_grip(shape,rotation_id,grip)
			rotation_id=Grid.rotate(rotation_id)
		else:
			grip.x=Grid.bounds(shape,rotation_id).x-1-grip.x
			rotation_id=Grid.mirror(rotation_id)
		get_viewport().set_input_as_handled()
		_update()
		return
	if get_viewport().gui_get_focus_owner() is Button and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		return
	if drag!="":
		if event.keycode==KEY_ESCAPE:
			_end_drag()
		viewport.set_input_as_handled()
		return
	if (event.keycode==KEY_MENU or event.keycode==KEY_F10 and event.shift_pressed) and cursor>=0:
		var item:Dictionary=rows[cursor]
		_menu_at(clip.position+_origin(item)+Vector2(_cells(item)[0])*step-Vector2(0,top))
		viewport.set_input_as_handled()
		return
	match event.keycode:
		KEY_PAGEUP,KEY_PAGEDOWN:
			if orders.size()<2: return
			_press("prev" if event.keycode==KEY_PAGEUP else "next")
		KEY_A:
			if not event.ctrl_pressed: return
			selected=rows.keys()
		KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN:
			if not rows: return
			grab_focus()
			var sign_i:=-1 if event.keycode in [KEY_LEFT,KEY_UP] else 1
			var index:=rows.keys().find(cursor)
			cursor=rows.keys()[wrapi((index+sign_i) if index>=0 else (0 if sign_i>0 else -1),0,rows.size())]
			var y:int=rows[cursor].y*step
			var height:=Grid.bounds(s.inv.info(rows[cursor].kind).shape,Grid.orientation(rows[cursor])).y*step
			top=clampf(top,maxf(0.,y+height-clip.size.y),minf(y,limit))
			hover=cursor
			elapsed=.15
			point=clip.position+_origin(rows[cursor])+Vector2(_cells(rows[cursor])[0])*step-Vector2(0,top)
		KEY_SPACE:
			if cursor<0: return
			if cursor in selected:
				selected.erase(cursor)
				if not selected: cursor=-1; hover=-1
			else: selected.append(cursor)
		KEY_ENTER,KEY_KP_ENTER:
			viewport.set_input_as_handled()
			_press("stock" if event.ctrl_pressed else "bag")
			return
		_: return
	_update()
	get_viewport().set_input_as_handled()

func _process(delta:float) -> void:
	if hover>=0 and elapsed<.15 and drag=="":
		elapsed+=delta
		if elapsed>=.15: overlay.queue_redraw()
	if drag=="box" and window.has_point(point) and limit>0 and _box().size.length()>5:
		var y:=point.y-clip.position.y
		var edge:=minf(0.,y-22.)+maxf(0.,y-clip.size.y+22.)
		if edge!=0.:
			top=clampf(top+clampf(edge,-22,22)*delta*22.,0.,limit)
			_redraw()

func _draw_bag() -> void:
	T.shade(self,bag_window.grow(122),Vector2(.5,.5),.82)
	StockGrid.bag(self,bag_window,bag_grid,T.deep)
	var title_px:=T.px(23)
	var y:=bag_window.position.y+34+title_px*.36
	draw_string(T.display(),Vector2(bag_window.position.x+33,y),"随身包",0,128,title_px,T.PAPER)
	T.text(self,"×",bag_window.end.x-51,y,T.px(25),T.SOFT)
	var mass:="%.2f/%d kg"%[s.inv.weight()/1000.,s.inv.limit()/1000.]
	var width:=T.FONT.get_string_size(mass,0,-1,T.px(18)).x
	var tint:=T.RUST if s.inv.weight()>.9*s.inv.limit() else T.SOFT
	if width+225.<=bag_window.size.x:
		T.text(self,mass,bag_window.end.x-width-77,y,T.px(18),tint)
	else:
		T.text(self,mass,bag_grid.position.x+6,bag_window.end.y-32,T.px(18),tint)
	var dims:Vector2i=s.inv.dimensions("bag")
	StockGrid.background(self,bag_grid,dims,bag_step,T.deep,true)
	if s.inv.extra_slots>0 and s.inv.extra_slots<dims.x:
		var extra:int=s.inv.extra_slots
		var at:=bag_grid.position+Vector2(extra,dims.y-1)*bag_step
		draw_rect(Rect2(at,Vector2(dims.x-extra,1)*bag_step),Color(T.DEEP,.81))
	for it in s.inv.list_at("bag"):
		var pos:=bag_grid.position+Vector2(it.x,it.y)*bag_step
		StockGrid.footprint(self,pos,_cells(it),bag_step,false,it)
		Icons.draw_pack(self,Icons.Charcoal.study(it),pos,s.inv.info(it.kind).shape,Grid.orientation(it),bag_step,Color.WHITE)

func _draw() -> void:
	if bag_visible: _draw_bag()
	T.carbon(self,window.grow(-4),.88 if T.deep else .54)
	T.rim(self,window)
	draw_string(T.display(),window.position+Vector2(28,39+T.px(23)*.36),"配送箱",0,145,T.px(23),T.PAPER)
	if orders.size()>1:
		T.text(self,"%d/%d"%[orders.keys().find(order)+1,orders.size()],window.end.x-293,window.position.y+49,T.px(18),T.SOFT,85,HORIZONTAL_ALIGNMENT_CENTER)
	if not rows:
		var note:="暂无到货"
		if s.flow.deliveries:
			var arrival:int=s.flow.deliveries[0].eta
			for row in s.flow.deliveries: arrival=mini(arrival,row.eta)
			if arrival>s.day.day: note="下一箱预计%s到。"%Relative.when(arrival,s.day.day)
		T.text(self,note,clip.position.x,clip.position.y+50,T.px(20),T.SOFT)
	var moving:=drag=="carry" and rows.has(carry)
	var ids:=[carry] if moving else _ids()
	if ids:
		var item:Dictionary=rows[ids.front()]
		var label:String=Supply.title(s,item.kind) if ids.size()==1 else "已选 %d 件"%ids.size()
		var risk:=ids.any(func(uid):return Goods.factor(rows[uid])<=0)
		if risk: label+=" · 已变质" if ids.size()==1 else " · 含变质"
		var width:=window.size.x-(360 if _can_stock() else 205)
		var detail:=weight
		var warn:=overweight
		if moving:
			width=window.size.x-60
			var reason:=Supply.can_place(s,item,_bag_cell(),rotation_id) if _landing() else ""
			warn=reason!=""
			detail=reason if warn else Text.weight(s.inv.grams_of(item))
		var px:=T.px(19)
		var lines:=preload("res://ui/reading.gd").rows(label,floori(width),px,T.FONT)
		var step_y:=T.px(24)
		for i in lines.size():
			T.text(self,lines[i],window.position.x+30,window.end.y-18-(lines.size()-i)*step_y,px,T.RUST if risk else T.PAPER,width)
		T.text(self,detail,window.position.x+30,window.end.y-18,T.px(16),T.RUST if warn else T.SOFT,width)

func _grid() -> void:
	if not rows: return
	var offset:=Vector2(0,-top)
	var w:=Supply.COLUMNS*step
	var h:=clip.size.y+limit if limit>0 else floorf(clip.size.y/step)*step
	StockGrid.background(clip,Rect2(offset,Vector2(w,h)),Vector2i(Supply.COLUMNS,floori(h/step)),step,T.deep)
	var pending:=_inside() if drag=="box" else []
	for uid in rows:
		var item:Dictionary=rows[uid]
		var origin:=_origin(item)+offset
		var cells:=_cells(item)
		var focused:bool=uid==hover or uid in pending or uid==cursor and not selected
		var active:bool=focused or uid in selected
		StockGrid.footprint(clip,origin,cells,step,active,item)
		if drag=="carry" and uid==carry: continue
		var light:=StockGrid.light(active,hover>=0)
		Icons.draw_pack(clip,Icons.Charcoal.study(item),origin,s.inv.info(item.kind).shape,Grid.orientation(item),step,Color(light,light,light))
		if uid in selected: StockGrid.selected(clip,origin+Vector2(cells[0])*step,step)
	if drag=="box":
		var box:=_box()
		box.position+=offset
		clip.draw_rect(box,Color(T.FOCUS,.09))
		clip.draw_rect(box,T.FOCUS,false,1.5)
	if limit>0:
		var share:=clip.size.y/(limit+clip.size.y)
		clip.draw_rect(Rect2(clip.size.x-6,0,3,clip.size.y),T.RULE)
		clip.draw_rect(Rect2(clip.size.x-7,share*top,5,share*clip.size.y),T.SOFT)

func _overlay() -> void:
	if drag=="carry" and rows.has(carry):
		var it:Dictionary=rows[carry]
		var pitch:=bag_step if _landing() else step
		var pos:=point-(Vector2(grip)+Vector2(.5,.5))*pitch
		var tint:=Color.WHITE
		if _landing():
			var cell:=_bag_cell()
			pos=bag_grid.position+Vector2(cell*bag_step)
			tint=T.MINT if Supply.can_place(s,it,cell,rotation_id)=="" else T.RUST
			for part in Grid.cells(s.inv.info(it.kind).shape,rotation_id):
				var box:=Rect2(pos+Vector2(part)*pitch,Vector2.ONE*pitch).grow(-1.)
				overlay.draw_rect(box,Color(tint,.12))
				overlay.draw_rect(box,tint,false,2.)
		Icons.draw_pack(overlay,Icons.Charcoal.study(it),pos,s.inv.info(it.kind).shape,rotation_id,pitch,Color(tint,.93),2.)
		return
	if menu.has_area():
		T.carbon(overlay,menu,1.)
		for n in int(menu.size.y/52):
			var rect:=Rect2(menu.position+Vector2(0,52*n),Vector2(menu.size.x,52))
			if rect.has_point(point) and menu_held in [-1,n]:
				overlay.draw_rect(rect,Color(T.MINT,.27 if menu_held==n else .15))
			T.text(overlay,buttons.bag.text if n==0 else buttons.stock.text,rect.position.x+16,rect.position.y+35,T.px(20))
		return
	if not rows.has(hover) or elapsed<.15 or drag!="": return
	var item:Dictionary=rows[hover]
	var lines:=PackedStringArray()
	var current:=_ids()==[hover]
	if not current:
		lines.append(Supply.title(s,item.kind))
		lines.append(Text.weight(s.inv.grams_of(item)))
	if item.has("age") and (not current or Goods.factor(item)>0.): lines.append(Goods.freshness(item))
	if item.get("liquid","")!="" and item.ml!=item.capacity: lines.append("%d / %d mL"%[item.ml,item.capacity])
	if item.get("liquid","")=="water": lines.append(Goods.proof(item))
	else: lines.append("品质 %d"%item.q)
	var price:int=s.inv.acquired_price(item)
	if price>=0: lines.append("购入 "+T.money(price))
	var stride:=T.px(18)+9
	var dims:=Vector2(318,stride*lines.size()+34)
	var pos:=point+Vector2(22,20)
	if window.position.x>=dims.x+60: pos=Vector2(window.position.x-dims.x-16,point.y-28)
	elif window.end.x+dims.x+60<=1600: pos=Vector2(window.end.x+16,point.y-28)
	elif pos.x+dims.x>1580: pos.x=point.x-dims.x-22
	pos=pos.clamp(Vector2(20,22),Vector2(1580,878)-dims)
	T.carbon(overlay,Rect2(pos,dims),1.)
	for i in lines.size():
		T.text(overlay,lines[i],pos.x+20,pos.y+stride+8+i*stride,T.px(18),T.PAPER if i==0 else T.SOFT,dims.x-40)
