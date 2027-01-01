extends "res://ui/pack_panel.gd"
const SpringJaw=preload("res://ui/spring_jaw.gd")
## A pinned window keeps its geometry and its live inventory when a cabinet or
## machine closes. Empty screen space passes through to the shop and its UI.
const MaterialList=preload("res://ui/facility_bag.gd")
var host
var game
var _room:=""
var _contents:=""
var _source:=""
var _down:=Vector2.ZERO
var _list:Control
var _toggle:Button
var _draft:=""

func bind(p) -> void:
	host=p
	game=p.get_parent().get_parent()
	hide()
	focus_mode=FOCUS_NONE
	mouse_exited.connect(func():
		_hover_id=""
		_hover_time=0.
		queue_redraw())

func _eligible() -> bool:
	if not is_instance_valid(host) or not is_instance_valid(game) or not host.s: return false
	if not host.s.flow.modern or host.s.flow.stage!="trading" or host.s.away(): return false
	if game.opening.visible or game.layout.visible or game.record_desk.visible or game.paused: return false
	if host.visible:
		return host.page=="facilities" and not host.card is SpringJaw and host.arg.get_slice(":",0) in ["fixed","manage","use","fill","samples"]
	return host.s.day.shop!="open" and not host.s.flow.report

func detach() -> void:
	if is_instance_valid(_toggle) and _toggle.get_parent()==self:
		remove_child(_toggle)
		_toggle.queue_free()
	_list=null
	_toggle=null
	_source=""
	if visible: cancel_move()
	hide()

func refresh(force:=false) -> void:
	if not _eligible():
		if visible: cancel_move()
		_source=""
		hide()
		return
	var room:=str(host.s.level)
	var layout:Dictionary=host.s.inv.window_layout
	if not layout.has(room+"/pins/bag") and not layout.has(room+"/pins/gear"):
		hide()
		return
	if force or _session!=host.s or _room!=room or not visible:
		_room=room
		_source=""
		setup(host.s.inv,"bag","随身包",T.FONT)
		focus_mode=FOCUS_NONE
		_dark=host.deep_ink
		_large=host.large_type
		connect_actions(host.s,Callable())
		for win in _windows.values(): win.open=win.pin
		_selected=""
		_pointer=Vector2(-1,-1)
		visible=_windows.bag.open or _windows.gear.open
		queue_redraw()
	if visible and is_instance_valid(_list):
		if not _windows.bag.open:
			_list.show()
			_toggle.hide()
		elif _list.visible: hide()

func machine(p) -> void:
	_list=null
	_toggle=null
	var draft:String=p.arg.get_slice(":",1)+"/"+p.arg.get_slice(":",2) if p.arg.begins_with("fill:") else ""
	if draft!=_draft: _contents=""
	_draft=draft
	refresh(true)
	if not visible: return
	var focus:Dictionary=_windows.bag if _windows.bag.open else _windows.gear
	var occupied:Rect2=focus.rect
	if not p.s.inv.window_layout.has(p._motion.panes[p.card].key):
		var at:Vector2=p.card.position
		if occupied.intersects(p.card.get_rect()):
			at.x=p._motion.PAD.x if occupied.get_center().x>800 else 1600.-p._motion.PAD.x-p.card.size.x
			p._motion._set_rect(p,p.card,at,1.)
		# Shift the companion only for this page. The saved shop layout stays put.
		if occupied.intersects(p.card.get_rect()):
			var start:float=p.card.get_rect().end.x+10 if at.x<100 else at.x-occupied.size.x-10
			focus.origin.x=start
			_layout_windows()
	if not _windows.bag.open: return
	for node in p.get_children():
		if node is MaterialList:
			_list=node
			_toggle=T.button(self,"只看用料",Rect2(0,0,184,52),_switch,false,T.px(19))
			_toggle.set_meta("intent","pin_mode")
			p._choices.append(_toggle)
			_list.make_room()
			_view()
			break

func _switch() -> void:
	if not is_instance_valid(_list) or not host.visible or not _windows.bag.open: return
	_contents="" if _contents!="" else "list"
	_view()
	_toggle.grab_focus()

func _move_filter()->void:
	if not is_instance_valid(_toggle) or _toggle.get_parent()!=self: return
	var bag:Rect2=_windows.bag.rect
	_toggle.position=bag.end-Vector2(_toggle.size.x+39,72)
	_toggle.visible=_windows.bag.open and not (_layers.back()=="gear" and _windows.gear.open and _windows.gear.rect.intersects(_toggle.get_rect()))

func _view() -> void:
	var focused:=get_viewport().gui_get_focus_owner()
	var from_list:bool=focused and _list.is_ancestor_of(focused)
	_list.visible=_contents=="list"
	visible=not _list.visible
	# 始终随包靠右下角。机身底部只留配料、缺料和开工。
	var bag:Control=_list if _list.visible else self
	if _toggle.get_parent()!=bag: _toggle.reparent(bag,false)
	_toggle.text="看全包" if _list.visible else "只看用料"
	if _list.visible:
		_toggle.position=Vector2(278,562)
		_toggle.show()
	else:
		_move_filter()
		if from_list: _toggle.grab_focus()
	if _list.visible and _list.get_global_rect().intersects(host.card.get_rect()):
		var at:Vector2=_list.position
		at.x=host.card.get_rect().end.x+10 if host.card.position.x<100 else host.card.position.x-_list.size.x*_list.scale.x-10
		host._motion._set_rect(host,_list,at,_list.scale.x)

func _process(delta:float) -> void:
	if not is_instance_valid(_list) or not _list.visible: refresh()
	if visible:
		_move_filter()
		super._process(delta)

func _has_point(point:Vector2) -> bool:
	return _windows.values().any(func(w):return w.open and w.rect.has_point(point))

func owns(point:Vector2)->bool:
	return visible and (_moving!="" or _source!="" or _has_point(point))

func _remember() -> void:
	for key in _layers:
		var w:Dictionary=_windows[key]
		var pin:=_room+"/pins/"+str(key)
		if w.pin and w.open:
			_inv.window_layout[pin]=[w.origin.x,w.origin.y,w.scale,true,true]
		else:
			_inv.window_layout.erase(pin)
			for name in _inv.window_layout:
				if not name.begins_with(_room+"/") or not name.ends_with("/"+key): continue
				var saved=_inv.window_layout[name]
				if saved is Array and saved.size()==5: saved[3]=false
			w.open=false
	if not _windows.bag.open and is_instance_valid(_list):
		_list.show()
		_toggle.hide()
	visible=_windows.bag.open or _windows.gear.open
	game._save_preferences()

func _input(event:InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed: return
	if _source!="" or _moving!="":
		if event.keycode==KEY_ESCAPE:
			_source=""
			cancel_move()
			queue_redraw()
		get_viewport().set_input_as_handled()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_source=""
		cancel_move()

func _gui_input(event:InputEvent) -> void:
	if not event is InputEventMouse or not visible: return
	_pointer=event.position
	queue_redraw()
	if _window_input(event):
		_move_filter()
		return
	var uid:=_hover()
	if uid!=_hover_id:
		_hover_id=uid
		_hover_time=0.
	if not event is InputEventMouseButton: return
	if _source!="" and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		_source=""
		return
	if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and _sort_area("bag").has_point(_pointer):
		var reason:=_inv.tidy("bag")
		if reason!="": game.toast(reason)
		else: host.command.emit("inventory")
		return
	if not host.visible:
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			host.command.emit("bag")
			if host.pack and uid!="":
				host.pack._center_on(uid)
				host.pack._selected=uid
				if event.button_index==MOUSE_BUTTON_RIGHT: host.pack._show_menu(uid)
		return
	if not is_instance_valid(_list): return
	if event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		_source=uid
		_down=event.position
	elif event.button_index==MOUSE_BUTTON_LEFT and _source!="":
		var from:=_source
		_source=""
		if not _inv.items.has(from): return
		if _pointer.distance_to(_down)>5.:
			var data:={"uid":from,"kind":_inv.items[from].kind}
			for b in host._choices:
				if b.has_meta("accept_material") and b.get_global_rect().has_point(_pointer):
					if b.get_meta("accept_material").call(_pointer-b.global_position,data): host.command.emit("facility/slot:"+from)
					return
			return
		host.command.emit("facility/slot:"+from)

func _carrying()->bool:
	return _source!="" and _inv.items.has(_source) and _pointer.distance_to(_down)>5.

func _origin(item:Dictionary)->Vector2:
	return _grids.bag.area.position+Vector2(item.x,item.y)*_grids.bag.step

func _item(item:Dictionary,grid:Dictionary,focus:String)->void:
	if _source==item.id and _carrying():
		StockGrid.imprint(self,_origin(item),Grid.cells(_inv.info(item.kind).shape,Grid.orientation(item)),grid.step)
	else:
		super._item(item,grid,focus)

# 固定包可以换边。炉前只看手边这件东西，把开工键和留货代价让出来。
func _material_plan(item:Dictionary)->Dictionary:
	var bag:Rect2=_windows.bag.rect
	var panel:Rect2=host.card.get_global_rect()
	var left:bool=bag.get_center().x<panel.get_center().x
	if panel.position.x<320.: left=false
	elif panel.end.x>1280.: left=true
	var start:=18. if left else panel.end.x+10.
	var end:=panel.position.x-10. if left else 1582.
	var w:=minf(end-start,clampf(bag.size.x,320.,640.))
	var x:=clampf(bag.get_center().x-w*.5,start,end-w)
	var title:=Landed.title(item,_inv.info(item.kind).name)
	var fields:=[title,MaterialList.status_for(host.s,item)]
	if item.get("liquid")=="water": fields.append("%d mL"%item.ml)
	fields.append_array(ItemText.facts(_inv,item))
	var px:=T.px(20)
	var lines:=ItemText.wrap_fields(fields,_font,px,w-40.)
	var line:=maxi(px+9,ceili(_font.get_height(px)))
	var h:=line*lines.size()+26.
	var y:=bag.end.y+8.
	if y+h>880.:
		y=bag.position.y-h-8.
		if y<18.: y=bag.end.y-83.-h if _pointer.y<bag.get_center().y else bag.position.y+74.
	return {"area":Rect2(x,y,w,h),"px":px,"line":line,"lines":lines}

func _material_detail(item:Dictionary)->void:
	var plan:=_material_plan(item)
	var area:Rect2=plan.area
	T.carbon(self,area,.985)
	var at:=area.position+Vector2(20,13+ceilf(_font.get_ascent(plan.px)))
	for row in plan.lines:
		draw_string(_font,at,row,0,area.size.x-40.,plan.px,T.PAPER)
		at.y+=plan.line

func _draw() -> void:
	if not visible or not _inv: return
	_scale_px=StockGrid.scale_factor(self)
	_batch=Array(host.arg.get_slice(":",3).split(",",false)) if _draft!="" and host.visible else []
	for key in _layers:
		if not _windows[key].open: continue
		_draw_window(key)
		if key=="gear": _draw_gear()
		else: _draw_grid(key,_hover_id)
	if _carrying():
		var item:Dictionary=_inv.items[_source]
		Icons.draw_pack(self,Charcoal.study(item),_origin(item)+_pointer-_down,_inv.info(item.kind).shape,Grid.orientation(item),_grids.bag.step,Color.WHITE,4.)
	elif _hover_time>=.15 and _hover_id!="" and _moving=="" and _inv.items.get(_hover_id,{}).get("loc")=="bag":
		if host.visible and is_instance_valid(host.card): _material_detail(_inv.items[_hover_id])
		else: _draw_details(_inv.items[_hover_id],true)
