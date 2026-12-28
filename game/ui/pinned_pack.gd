extends "res://ui/pack_panel.gd"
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
		return host.page=="facilities" and host.arg.get_slice(":",0) in ["fixed","manage","use","fill","samples"]
	return host.s.day.shop!="open" and not host.s.flow.report

func detach() -> void:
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
			_toggle=T.button(p.card,"",Rect2(60,672,207,56),_switch,false,T.px(19))
			_toggle.set_meta("intent","pin_mode")
			p._choices.append(_toggle)
			_view()
			break

func _switch() -> void:
	_contents="" if _contents!="" else "list"
	_view()

func _view() -> void:
	_list.visible=_contents=="list"
	visible=not _list.visible
	_toggle.text="随身包" if _list.visible else "材料清单"
	if _list.visible and _list.get_global_rect().intersects(host.card.get_rect()):
		var at:Vector2=_list.position
		at.x=host.card.get_rect().end.x+10 if host.card.position.x<100 else host.card.position.x-_list.size.x*_list.scale.x-10
		host._motion._set_rect(host,_list,at,_list.scale.x)

func _process(delta:float) -> void:
	if not is_instance_valid(_list) or not _list.visible: refresh()
	if visible: super._process(delta)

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
	if _window_input(event): return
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

func _draw() -> void:
	if not visible or not _inv: return
	_scale_px=StockGrid.scale_factor(self)
	_batch=Array(host.arg.get_slice(":",3).split(",",false)) if _draft!="" and host.visible else []
	for key in _layers:
		if not _windows[key].open: continue
		_draw_window(key)
		if key=="gear": _draw_gear()
		else: _draw_grid(key,_hover_id)
	if _source!="" and _inv.items.has(_source) and _pointer.distance_to(_down)>5.:
		Charcoal.item(self,Charcoal.study(_inv.items[_source]),Rect2(_pointer-Vector2.ONE*29,Vector2.ONE*58))
	elif _hover_time>=.15 and _hover_id!="" and _moving=="" and _inv.items.get(_hover_id,{}).get("loc")=="bag":
		_draw_details(_inv.items[_hover_id],true)
