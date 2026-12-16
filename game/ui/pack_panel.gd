extends Control

signal closed
signal changed
signal inspect_requested(id: String)
signal message(text: String)

const Inventory = preload("res://pack/inventory.gd")
const Grid = preload("res://pack/grid.gd")
const Icons = preload("res://ui/icons.gd")
const T = preload("res://ui/theme.gd")
const KeyMap=preload("res://ui/keymap.gd")

const INK := T.INK
const PAPER := T.PAPER
const FAINT := T.SOFT
const VALID := T.FOCUS
const ERROR := T.RUST
const NAMES := {
	"opening_box": "旧街木箱",
	"lathe": "车床料箱",
	"counterfeit": "商场样品柜",
	"barter": "旧线寄存柜",
	"circuit": "拆机台",
	"relay": "中继站工具柜",
	"vault": "会所酒柜",

	"bag": "随身包", "shelf": "货架", "kitchen": "后厨", "store": "地下仓库",
	"tools": "工具箱", "closet": "衣柜", "fridge": "冰箱", "tank": "水箱",
	"locker": "铁柜", "relief": "救济箱", "cold": "冷藏室", "office": "办公室",
	"galley": "配餐台", "unload": "卸货区", "sealed": "封存区",
	"manifest": "磅房车厢", "shipment": "补给船", "trunk": "后备箱", "shore": "潮滩货箱",
	"freight": "托运柜"
}
const GRID_TOP := 158
const CELL := 65 # 52 / 78 / 104 physical pixels at 720p / 1080p / 1440p

var _close := Rect2(1378,766,154,65)
var _take := Rect2(0,0,159,60)
var _inspect := Rect2(1169,766,183,65)
var _use := Rect2(919,766,234,65)
var _large:=false
var _dark:=false
var _keys:=true
var _exchange:=""
var _merge:=""
var _inner := Rect2(0,0,213,60)
var _manifest := Rect2(0,0,163,53)
var _session
var _dispatch := Callable()
var _tabs:Dictionary={}
var _scale_px := 1.0
var _inv: Inventory
var _loc := "bag"
var _heading := ""
var _font: Font
var _surface := StyleBoxFlat.new()
var _grids := {}
var _windows:Dictionary={}
var _layers:Array=[]
var _moving:=""
var _resize:=Vector2.ZERO
var _grasp:=Vector2.ZERO
var _last_window:=Rect2()
var _scene_key:=""
var _slot_rects:Dictionary={}
var _menu:Array=[]
var _menu_origin:=Vector2.ZERO
var _target:=""
var _hover_id:=""
var _hover_time:=0.
var _boxing:=false
var _box_start:=Vector2.ZERO
var _batch:Array=[]
var _marked_box:=""
var _base_selection:Array=[]
var _box_mode:=0
var _snap:=true
var _pointer := Vector2(-1, -1)
var _selected := ""
var _held := ""
var _grip := Vector2i.ZERO
var _rot := 0
var _start := Vector2.ZERO
var _drag := false
var _pinned := false
var _valid_drop := false
var _hint := ""
var _warning := false
var _duration := 0.0
var _page := 0
var _prev := Rect2(0, 0, 104, 52)
var _next := Rect2(0, 0, 104, 52)


func setup(inv: Inventory, loc: String, heading: String, font: Font) -> void:
	_inv = inv
	_page = 0
	_loc = loc
	_heading = heading
	_font = font
	var host:=get_parent()
	if host and "large_type" in host: _large=host.large_type
	if host and "deep_ink" in host: _dark=host.deep_ink
	if host and "show_keys" in host: _keys=host.show_keys
	if _large:
		_use=Rect2(1291,630,245,64)
		_inspect=Rect2(1291,696,245,64)
		_close=Rect2(1291,762,245,64)
	else:
		_use=Rect2(919,766,234,65)
		_inspect=Rect2(1169,766,183,65)
		_close=Rect2(1378,766,154,65)
	_surface.bg_color = Color(T.DEEP,.98 if _dark else .82)
	_surface.shadow_size = 6
	_surface.shadow_color = Color("02030684")
	size = Vector2(1600, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_grids.clear()
	_windows.clear()
	_layers.clear()
	if loc != "bag":
		_set_grid(loc, 81 if loc=="store" else 109)
	_set_grid("bag",978)
	if loc=="bag": _set_grid("gear",204)
	_layout_windows()
	var area: Rect2 = _grids[loc].area
	_manifest=Rect2(area.end.x-176,GRID_TOP-66,176,54)
	if loc != "bag" and area.has_area():
		_prev=Rect2(area.position+Vector2(194,-65),Vector2(126,56))
		_next=Rect2(area.position+Vector2(448,-65),Vector2(126,56))
		_inner.position=Vector2(area.position.x,area.end.y+8)
		_take.position = Vector2(area.end.x - _take.size.x,area.end.y+8)
	if not get_viewport().size_changed.is_connected(queue_redraw):
		get_viewport().size_changed.connect(queue_redraw)
	_clear()


func connect_actions(session, dispatch: Callable) -> void:
	_session = session
	_dispatch = dispatch
	_scene_key=("%s/%s" % [str(session.harbor.area) if session.away() else str(session.level),_loc])
	var room:=_scene_key.get_slice("/",0)
	if _loc!="bag" and _inv.window_layout.has(room+"/pins/gear"): _set_grid("gear",204)
	for key in _layers:
		var entry=_inv.window_layout.get(room+"/pins/"+key,_inv.window_layout.get(_scene_key+"/"+key,[]))
		if entry is Array and entry.size()==5 and (entry[0] is float or entry[0] is int):
			if not (entry[1] is float or entry[1] is int) or not (entry[2] is float or entry[2] is int): continue
			if not is_finite(entry[0]) or not is_finite(entry[1]) or not is_finite(entry[2]): continue
			var win:Dictionary=_windows[key]
			win.origin=Vector2(entry[0],entry[1])
			win.scale=clampf(entry[2],.6,1.8)
			win.pin=entry[3]==true
			win.open=entry[4]==true
	_windows[_loc].open=true
	if _windows.has("gear"):
		_windows.gear.scale=_windows.bag.scale
	_layers.erase(_loc)
	_layers.append(_loc)
	_layout_windows()
	if _loc=="bag" and _selected=="" and not _inv.list_at("bag").is_empty():
		_selected = _inv.list_at("bag")[0].id
	queue_redraw()


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point)


func _set_grid(loc: String, left: int) -> void:
	_layers.append(loc)
	var origin:=Vector2(left-20,GRID_TOP-64)
	_windows[loc]={"origin":origin,"base":origin,"scale":1.0,"pin":false,"open":true}
	if loc!="gear": _grids[loc]={}


func _remember() -> void:
	if _scene_key=="": return
	for key in _layers:
		var w:Dictionary=_windows[key]
		var saved:=[w.origin.x,w.origin.y,w.scale,w.pin,w.open]
		_inv.window_layout[_scene_key+"/"+key]=saved
		var pin:=_scene_key.get_slice("/",0)+"/pins/"+str(key)
		if w.pin and w.open: _inv.window_layout[pin]=saved
		else: _inv.window_layout.erase(pin)


func _layout_windows() -> void:
	for key in _layers:
		var win:Dictionary=_windows[key]
		var dims:=_display_size("bag" if key=="gear" else key)
		var step:=clampi(roundi(CELL*win.scale),39,mini(117,mini(floori(1510./maxi(1,dims.x)),floori(588./maxi(1,dims.y)))))
		var extent:=Vector2(dims*step)
		var span:=Vector2(maxf(408,extent.x+40),maxf(384 if key in ["gear","bag"] else 230,extent.y+138))
		win.origin=win.origin.clamp(Vector2(12,22),Vector2(1588,749)-span)
		win.rect=Rect2(win.origin,span)
		win.close=Rect2(win.origin+Vector2(span.x-49,9),Vector2(43,43))
		win.pin_rect=Rect2(win.close.position-Vector2(47,0),Vector2(43,43))
		if key!="gear":
			var area:=Rect2(win.origin+Vector2(20,64),extent)
			_grids[key]={"area":area,"step":step}
			if key!="bag":
				_manifest=Rect2(win.origin+Vector2(140,4),Vector2(156,54))
				_prev=Rect2(win.origin+Vector2(126,4),Vector2(91,54))
				_next=Rect2(win.origin+Vector2(323,4),Vector2(91,54))
				_inner.position=win.origin+Vector2(8,span.y-66)
				_take.position=win.origin+Vector2(span.x-170,span.y-66)


func _window_at() -> String:
	for i in range(_layers.size()-1,-1,-1):
		var key:String=_layers[i]
		var win:Dictionary=_windows[key]
		if win.open and win.rect.has_point(_pointer): return key
	return ""


func _move_window() -> void:
	var win:Dictionary=_windows[_moving]
	var delta:=_pointer-_grasp
	if _resize==Vector2.ZERO:
		win.origin=_last_window.position+delta
		if _snap:
			for key in _layers:
				if key==_moving or not _windows[key].open: continue
				var box:Rect2=_windows[key].rect
				for side in [box.position.x,box.end.x+10,box.position.x-10-_last_window.size.x]:
					if absf(win.origin.x-side)<=10: win.origin.x=side
				if absf(win.origin.y-box.position.y)<=10: win.origin.y=box.position.y
	else:
		var dims:=_display_size("bag" if _moving=="gear" else _moving)
		var span:=(_last_window.size+delta*_resize)-Vector2(40,138)
		var ratio:=clampf((span.x+span.y)/float(CELL*maxi(1,dims.x+dims.y)),.6,1.8)
		win.scale=ratio
		if _windows.has("gear") and _moving in ["bag","gear"]:
			_windows.gear.scale=ratio
			_windows.bag.scale=ratio
		_layout_windows()
		if _resize.x<0: win.origin.x=_last_window.end.x-win.rect.size.x
		if _resize.y<0: win.origin.y=_last_window.end.y-win.rect.size.y
	_layout_windows()


func _window_input(event:InputEventMouse) -> bool:
	if _moving!="":
		if event is InputEventMouseButton and not event.pressed:
			_moving=""
			_remember()
		else: _move_window()
		return true
	if _held!="" or not event is InputEventMouseButton or not event.pressed: return false
	for tab in _tabs:
		if _tabs[tab].has_point(_pointer):
			_windows[tab].open=true
			_layers.erase(tab)
			_layers.append(tab)
			_remember()
			return true
	var key:=_window_at()
	if key=="": return false
	_layers.erase(key)
	_layers.append(key)
	var win:Dictionary=_windows[key]
	var r:Rect2=win.rect
	var p:=_pointer-r.position
	if event.button_index!=MOUSE_BUTTON_LEFT: return false
	if win.close.has_point(_pointer):
		win.open=false
		win.pin=false
		_clear()
		_remember()
		if _layers.all(func(k):return not _windows[k].open): closed.emit()
		return true
	if win.pin_rect.has_point(_pointer):
		win.pin=not win.pin
		_remember()
		return true
	var corner:=(p.x<17 or p.x>r.size.x-17) and (p.y<17 or p.y>r.size.y-17)
	if not corner:
		if p.y>58: return false
		if key=="store" and _inv.store_pages>1 and (_prev.has_point(_pointer) or _next.has_point(_pointer)): return false
		if key=="freight" and _other_hold()!="" and _manifest.has_point(_pointer): return false
		if event.double_click:
			win.origin=win.base
			win.scale=1.
			if _windows.has("gear") and key in ["bag","gear"]:
				_windows.gear.scale=1.
				_windows.bag.scale=1.
			_snap=not event.shift_pressed
			_layout_windows()
			_remember()
			return true
	_resize=(p-r.size*.5).sign() if corner else Vector2.ZERO
	_moving=key
	_grasp=_pointer
	_last_window=r
	return true


func _display_size(loc: String) -> Vector2i:
	if loc == "store" and _inv.built:
		return Inventory.SIZES.store
	return _inv.dimensions(loc)


func _offset(loc: String) -> Vector2i:
	return Vector2i(0, 8 * _page) if loc == "store" else Vector2i.ZERO


func _turn(direction: int) -> void:
	if _loc != "store" or _inv.store_pages == 1:
		return
	_page = wrapi(_page + direction, 0, _inv.store_pages)
	_selected = ""
	_pinned=false
	queue_redraw()

func _has_case() -> bool:
	return _held=="" and _session!=null and _dispatch.is_valid() and _session.case_available(_loc)

func _other_hold() -> String:
	if _loc=="freight": return "shipment"
	if _loc=="shipment":
		for item in _inv.items.values():
			if item.loc=="freight" or item.home=="freight": return "freight"
	return ""

func _swap_hold() -> void:
	var dest := _other_hold()
	if _held!="" or dest=="": return
	# Reopen through the same panel so inspecting a waybill item and returning
	# to it preserves the selected container.
	var panel := get_parent()
	if panel.has_method("view"): panel.view("pack",dest)
	else: setup(_inv,dest,_heading,_font)


func _process(delta: float) -> void:
	if _hover_id!="" and _hover_time<.15 and not _boxing and _held=="":
		_hover_time+=delta
		if _hover_time>=.15: queue_redraw()
	if _duration > 0:
		_duration -= delta
		if _duration <= 0:
			_hint = ""
			queue_redraw()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		cancel_move()


func cancel_move() -> void:
	# Cancel previews only. A page turn while carrying is undone with the grip.
	_moving=""
	_menu.clear()
	_boxing=false
	if _held.is_empty(): return
	var id := _held
	_clear()
	if _inv.items.has(id) and _grids.has(_inv.items[id].loc):
		_selected=id
		_center_on(id)


func _clear() -> void:
	_selected = ""
	_held = ""
	_menu.clear()
	_batch.clear()
	_hover_id=""
	_boxing=false
	_exchange=""
	_grip = Vector2i.ZERO
	_rot = 0
	_start = Vector2.ZERO
	_drag = false
	_pinned=false
	_hint = ""
	mouse_default_cursor_shape = CURSOR_ARROW
	queue_redraw()


func _notice(text: String, warning: bool = false) -> void:
	if warning and ("背包" in text or "超出" in text): message.emit("full")
	_hint = text
	_warning = warning
	_duration = 2.4
	queue_redraw()


func _hit() -> String:
	var loc:=_window_at()
	if _grids.has(loc) and _grids[loc].area.has_point(_pointer): return loc
	return ""


func _cell(loc: String) -> Vector2i:
	var grid: Dictionary = _grids[loc]
	return Vector2i((_pointer - grid.area.position) / float(grid.step)) + _offset(loc)


func _hover() -> String:
	var loc := _hit()
	if loc.is_empty():
		return ""
	return _inv.occupied(loc).get(_cell(loc), "")


func _focus_id() -> String:
	if _held != "": return _held
	if _inv.items.has(_selected) and _grids.has(_inv.items[_selected].loc) and _windows[_inv.items[_selected].loc].open: return _selected
	return _hover()


func _position_inspect(id: String) -> void:
	if _large: return
	_inspect.position.x=1170 if _verb(id)!="" or _loc!="bag" else 950


func _can_quick(id: String) -> bool:
	if _loc=="bag" or _held!="" or not _inv.items.has(id): return false
	var item: Dictionary=_inv.items[id]
	return item.loc!="bag" or _loc in Inventory.OWN or item.home==_loc


func _verb(id: String) -> String:
	if _held!="" or not _session or not _dispatch.is_valid(): return ""
	var item: Dictionary = _inv.items.get(id,{})
	if item.get("loc")!="bag" or (not _session.flow.modern and item.get("order","")!=""): return ""
	match item.kind:
		"flashlight": return "light"
		"echo": return "echo"
	return ""


func _activate(id: String) -> void:
	var op := _verb(id)
	if op=="": return
	_selected = id
	_dispatch.call(op)
	queue_redraw()


func _cycle(direction: int) -> void:
	_pinned=false
	# One stop per item, ordered by grid, row and column even for L shapes.
	var ids: Array[String] = []
	for loc: String in _grids:
		if not _windows[loc].open: continue
		var items := _inv.list_at(loc)
		items.sort_custom(func(a, b): return a.y < b.y if a.y != b.y else a.x < b.x)
		for item in items: ids.append(item.id)
	if ids.is_empty(): return
	var index := ids.find(_focus_id())
	if index < 0: index = -1 if direction > 0 else 0
	_selected = ids[wrapi(index + direction, 0, ids.size())]
	_center_on(_selected)
	_hint = ""
	queue_redraw()


func _center_on(id: String) -> void:
	var item: Dictionary = _inv.items[id]
	if item.loc == "store":
		_page = int(item.y) >> 3
	var cell: Vector2i = Vector2i(item.x, item.y) + Grid.cells(_inv.info(item.kind).shape, Grid.orientation(item))[0]
	_pointer = _grids[item.loc].area.position + (Vector2(cell - _offset(item.loc)) + Vector2.ONE * 0.5) * _grids[item.loc].step


func _nudge(delta: Vector2i) -> void:
	var dest := _hit()
	if dest == "":
		_center_on(_held)
		dest = _hit()
	var cell := _cell(dest) - _offset(dest) + delta
	if _loc != "bag" and _display_size(_loc).x > 0:
		if dest == _loc and cell.x >= _display_size(_loc).x:
			dest = "bag"
			cell.x = 0
		elif dest == "bag" and cell.x < 0:
			dest = _loc
			cell.x = _display_size(_loc).x - 1
	cell = cell.clamp(Vector2i.ZERO, _display_size(dest) - Vector2i.ONE)
	_pointer = _grids[dest].area.position + (Vector2(cell) + Vector2.ONE * 0.5) * _grids[dest].step
	queue_redraw()


func _inspect_item() -> void:
	var id := _focus_id()
	if not _inv.items.has(id) or not _grids.has(_inv.items[id].loc): return
	# Picking up and rotating are previews. Discard both before the close-up,
	# without committing a move or changing the return slot.
	_clear()
	_selected = id
	inspect_requested.emit(id)


func _pick(id: String) -> void:
	var item: Dictionary = _inv.items[id]
	_pinned=false
	_held = id
	_rot = Grid.orientation(item)
	if _hover() == id:
		_grip = _cell(item.loc) - Vector2i(item.x, item.y)
	else:
		_center_on(id)
		_grip = Grid.cells(_inv.info(item.kind).shape, _rot)[0]
	_hint = ""


func _placement_error(dest: String, pos: Vector2i) -> String:
	if dest == "store" and pos.y < _offset(dest).y:
		return "物品不能跨仓页摆放"
	return _inv.placement_error(_held, dest, pos.x, pos.y, _rot)


func _drop(exchange := false) -> void:
	var dest := _hit()
	if dest.is_empty():
		cancel_move()
		return
	var pos := _cell(dest) - _grip
	var other := _hover()
	var id := _held
	var reason := ""
	if not exchange and other!="" and other!=id and _inv.merge_stack(id,other,false)=="":
		reason=_inv.merge_stack(id,other)
	elif exchange and other != "" and other != id:
		reason = _inv.swap(id,other,_rot)
	else:
		reason = _placement_error(dest, pos)
		if reason.is_empty(): reason = _inv.move(_held, dest, pos.x, pos.y, _rot)
	_clear()
	if reason.is_empty():
		_selected=id
		changed.emit()
	else:
		_selected = id
		_center_on(id)
		_notice(reason, true)


func _quick(id: String) -> void:
	_pinned=false
	if _loc == "bag":
		return
	var item: Dictionary = _inv.items[id]
	var dest := _loc if item.loc == "bag" else "bag"
	var reason := _inv.move(id, dest)
	if reason.is_empty():
		_selected = id
		if dest == "store":
			_page = int(_inv.items[id].y) >> 3
		_hint = ""
		changed.emit()
	else:
		_notice(reason, true)


func _take_all() -> void:
	if _loc == "bag":
		return
	_clear()
	var moved := 0
	var reason := ""
	var stock := _page_items()
	for item: Dictionary in stock:
		var error := _inv.move(item.id, "bag")
		if error.is_empty():
			moved += 1
		elif reason.is_empty():
			reason = error
	if moved > 0:
		changed.emit()
	if not reason.is_empty():
		_notice("剩 %d 件  ·  %s" % [stock.size() - moved, reason], true)


func _page_items() -> Array:
	var stock := _inv.list_at(_loc)
	if _loc == "store":
		return stock.filter(func(item): return int(item.y) >> 3 == _page)
	return stock


func _rotate_grip(turns:int) -> void:
	if _held=="": return
	var shape:String=_inv.info(_inv.items[_held].kind).shape
	for i in posmod(turns,4):
		_grip=Grid.rotate_grip(shape,_rot,_grip)
		_rot=Grid.rotate(_rot)
	queue_redraw()


func _mirror_grip(vertical:bool) -> void:
	if _held=="": return
	var dims:=Grid.bounds(_inv.info(_inv.items[_held].kind).shape,_rot)
	if vertical: _grip.y=dims.y-1-_grip.y
	else: _grip.x=dims.x-1-_grip.x
	_rot=Grid.mirror(_rot)
	if vertical: _rot=Grid.rotate(Grid.rotate(_rot))
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _inv == null or not is_visible_in_tree() or not event is InputEventKey:
		return
	if not event.pressed or event.echo: return
	if event.is_command_or_control_pressed():
		if event.keycode==KEY_A and _held=="":
			var source:=_hit()
			if source=="": source=_loc
			_batch=_select_cells(_grids[source].area,source)
			if not _batch.is_empty(): _selected=_batch.front()
			queue_redraw()
			get_viewport().set_input_as_handled()
		return
	# Inspecting or using an item may close the pack synchronously.
	var surface := get_viewport()
	if not _menu.is_empty():
		if event.keycode==KEY_ESCAPE: _menu.clear()
		elif event.keycode in [KEY_UP,KEY_DOWN]:
			var active:=clampi(floori((_pointer.y-_menu_origin.y)/48),0,_menu.size()-1)
			_pointer=_menu_origin+Vector2(56,24+48*wrapi(active+(1 if event.keycode==KEY_DOWN else -1),0,_menu.size()))
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			_menu_action(_menu[clampi(floori((_pointer.y-_menu_origin.y)/48),0,_menu.size()-1)][0])
		queue_redraw()
	elif event.keycode==KEY_ESCAPE and (_boxing or not _batch.is_empty()):
		_clear()
	elif event.keycode==KEY_MENU and _held=="" and _focus_id()!="":
		_show_menu(_focus_id())
		queue_redraw()
	elif event.keycode==KEY_H and _held=="" and _focus_id()!="":
		var reason:=_inv.hold(_focus_id())
		if reason!="": _notice(reason,true)
		else: changed.emit()
		queue_redraw()
	elif event.keycode==KEY_C and _has_case():
		_dispatch.call("case/"+_loc)
	elif event.keycode==KEY_E and _verb(_focus_id())!="":
		_activate(_focus_id())
	elif event.keycode==KEY_L and _held=="" and _session and _dispatch.is_valid():
		_activate(_session.carried("flashlight").get("id",""))
	elif event.keycode == KEY_V:
		_inspect_item()
	elif event.keycode == KEY_X and _held!="" and _hover()!="":
		_drop(true)
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		if _held != "":
			_drop(event.shift_pressed)
		else:
			if _focus_id() == "": _cycle(1)
			if _focus_id() != "":
				var id := _focus_id()
				_center_on(id)
				_pick(id)
				queue_redraw()
	elif event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN] and _loc == "store":
		_turn(1 if event.keycode == KEY_PAGEDOWN else -1)
	elif event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN] and _other_hold()!="":
		_swap_hold()
	elif event.keycode in [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]:
		if _held == "":
			_cycle(1 if event.keycode in [KEY_RIGHT, KEY_DOWN] else -1)
		else:
			_nudge({KEY_LEFT:Vector2i.LEFT, KEY_RIGHT:Vector2i.RIGHT, KEY_UP:Vector2i.UP, KEY_DOWN:Vector2i.DOWN}[event.keycode])
	elif event.keycode in [KEY_R,KEY_M] or (event.keycode==KEY_F and _held!=""):
		if _held == "" and _focus_id() != "": _pick(_focus_id())
		if event.keycode==KEY_R: _rotate_grip(1)
		else: _mirror_grip(event.shift_pressed)
	elif event.keycode == KEY_F and _loc != "bag" and _held == "":
		_take_all()
	else:
		return
	surface.set_input_as_handled()


func _can_restock(source:="bag") -> bool:
	if not _grids.has(source) or not _windows[source].open or not _inv.can_restock(_session,source): return false
	return _scene_key.get_slice("/",0)==str(_session.level)


func _select_cells(area:Rect2,loc:String) -> Array:
	var result:=[]
	if not _grids.has(loc): return result
	var g:Dictionary=_grids[loc]
	var taken:=_inv.occupied(loc)
	for cell:Vector2i in taken:
		var center:Vector2=g.area.position+(Vector2(cell-_offset(loc))+Vector2(.5,.5))*g.step
		if area.has_point(center) and g.area.has_point(center) and not result.has(taken[cell]):
			result.append_array(_inv.stack(taken[cell]))
	return result


func _show_menu(id:String) -> void:
	_menu.clear()
	_target=id
	if not _batch.has(id): _batch=[id]
	var a:Dictionary=_inv.items[id]
	if _can_quick(id): _menu.append(["move","拿取" if a.loc!="bag" else "移入容器"])
	if _can_restock(a.loc) and (_inv.stockable(a) or _batch.size()>1): _menu.append(["stock","补货到副柜"])
	if _batch.size()==1:
		if a.loc=="bag":
			_menu.append(["hold","收起" if _inv.held==id else "手持"])
			if Inventory.WEARABLE.has(a.kind): _menu.append(["wear","穿戴"])
		if _inv.stack(id).size()>1: _menu.append(["split","拆出一件"])
		if _verb(id)!="": _menu.append(["use","使用"])
		_menu.append(["inspect","检视"])
	for pair in [["marked","标记"],["personal","个人保留"],["lock","固定位置"]]:
		_menu.append([pair[0],("取消" if a.get(pair[0],false) else "")+pair[1]])
	if a.loc=="bag" and not a.kind in Inventory.PROTECTED and "剧情" not in _inv.info(a.kind).tags:
		_menu.append(["discard","丢弃…"])
	_menu_origin=_pointer.clamp(Vector2(12,16),Vector2(1360,874-48*_menu.size()))
	_hover_id=""


func _menu_action(op:String) -> void:
	if not _inv.items.has(_target):
		_clear()
		return
	var a:Dictionary=_inv.items[_target]
	var reason:=""
	match op:
		"discard":
			_menu=[["destroy","确认丢弃 %d 件"%_batch.size()],["cancel","返回"]]
			return
		"destroy":
			for id in _batch:
				var error:=_inv.discard(id)
				if error!="": reason=error
		"wear": reason=_inv.equip(_target)
		"hold": reason=_inv.hold(_target)
		"split": reason=_inv.split_stack(_target)
		"inspect","use":
			_selected=_target
			_menu.clear()
			if op=="use": _activate(_target)
			else: _inspect_item()
			return
		"marked","personal","lock":
			_inv.set_mark(_batch,op,not a.get(op,false))
		"stock":
			if not _can_restock(a.loc):
				_clear()
				_notice("请在店内非售货区打开来源容器。",true)
				return
			var result:=_inv.transfer(_batch,Inventory.SALES_BIN,true,_session,a.loc)
			_clear()
			var note:="成功放入 %d 件"%result.moved
			if result.remaining: note+="，剩余 %d 件。%s"%[result.remaining,result.reason]
			_notice(note,result.remaining>0)
			if result.moved: changed.emit()
			return
		"move":
			var result:=_inv.transfer(_batch,"bag" if a.loc!="bag" else _loc)
			if result.remaining: reason="剩 %d 件  %s" % [result.remaining,result.reason]
	_clear()
	if reason!="": _notice(reason,true)
	changed.emit()


func _context(event:InputEventMouse,over:String) -> bool:
	if not _menu.is_empty():
		if event is InputEventMouseButton and event.pressed:
			var cell:=floori((_pointer.y-_menu_origin.y)/48)
			if event.button_index==MOUSE_BUTTON_LEFT and cell>=0 and cell<_menu.size() and absf(_pointer.x-_menu_origin.x-110)<=110:
				_menu_action(_menu[cell][0])
			else: _menu.clear()
		return true
	if _boxing:
		var units:=_select_cells(Rect2(_box_start,_pointer-_box_start).abs(),_marked_box)
		_batch=_base_selection.duplicate()
		for uid in units:
			if _box_mode<0: _batch.erase(uid)
			elif not _batch.has(uid): _batch.append(uid)
		if event is InputEventMouseButton and not event.pressed:
			_boxing=false
			if _batch.is_empty(): return true
			_selected=_batch.front()
			if _box_mode==0: _show_menu(_selected)
		return true
	if _window_input(event): return true
	if not event is InputEventMouseButton: return false
	var window:=_window_at()
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var turn:=1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1
		if _held!="": _rotate_grip(turn)
		elif window=="store": _turn(-turn)
		return true
	if _held=="" and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and event.ctrl_pressed:
		if over=="" or not _can_restock(_inv.items[over].loc): _notice("请在店内非售货区补货",true)
		elif over!="":
			_target=over
			if not _batch.has(over): _batch=[over]
			_menu_action("stock")
		return true
	if window=="gear" and event.button_index==MOUSE_BUTTON_LEFT:
		for key in _slot_rects:
			if not _slot_rects[key].has_point(_pointer): continue
			var error:=""
			if _held!="" and not event.pressed:
				error=_inv.hold(_held) if key=="武器" else _inv.equip(_held,Inventory.SLOTS.find(key))
				_clear()
			elif _held=="" and event.pressed:
				if key=="武器": _inv.hold("")
				elif _inv.equipped.has(key): error=_inv.unequip(key)
				elif key=="背包": _notice("从手机订购更大的背包")
			if error!="": _notice(error,true)
			changed.emit()
			return true
	if _held=="" and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var modifier:bool=event.ctrl_pressed or (event.shift_pressed and _session!=null and _session.flow.modern)
		if modifier and over!="":
			if _batch.has(over): _batch.erase(over)
			elif not event.shift_pressed: _batch.append(over)
			_selected=_batch.front() if not _batch.is_empty() else ""
			return true
		if _hit()!="" and (modifier or (over=="" and not _pinned)):
			_base_selection=_batch.duplicate() if modifier else []
			_box_mode=(-1 if event.shift_pressed else 1) if modifier else 0
			_clear()
			_boxing=true
			_box_start=_pointer
			_marked_box=_hit()
			return true
		if window!="" and _windows[window].get("sort",Rect2()).has_point(_pointer):
			var error:=_inv.tidy(window)
			if error!="": _notice(error,true)
			else: changed.emit()
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	_pointer = event.position
	queue_redraw()
	var over := _hover()
	if _context(event,over): return
	if over!=_hover_id:
		_hover_id=over
		_hover_time=0.
	if _held == "" and over != "" and not _pinned:
		if _selected!=over: _hint=""
		_selected = over
	var focus := _focus_id()
	_position_inspect(focus)
	var use := _use.has_point(_pointer) and (_verb(focus)!="" or _can_quick(focus))
	var hot := use or _close.has_point(_pointer)
	var container_active:=_window_at()==_loc and _loc!="bag"
	var cargo := container_active and _held=="" and _manifest.has_point(_pointer) and _other_hold()!=""
	var inner := container_active and _inner.has_point(_pointer) and _has_case()
	hot = hot or cargo or inner
	if not hot and _loc!="bag": hot = _held=="" and _take.has_point(_pointer) and not _page_items().is_empty()
	if _loc=="store" and _inv.store_pages>1:
		hot = hot or _prev.has_point(_pointer) or _next.has_point(_pointer)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if hot else CURSOR_ARROW
	if not event is InputEventMouseButton:
		return
	if container_active and _loc == "store" and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _inv.store_pages > 1:
		if _prev.has_point(_pointer) or _next.has_point(_pointer):
			_turn(1 if _next.has_point(_pointer) else -1)
			return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if _held != "":
			cancel_move()
		elif _hover() != "":
			_show_menu(_hover())
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			if _drag and _start.distance_to(_pointer) > 5:
				_drop(event.shift_pressed)
			elif _drag and _held!="":
				# Stop a click from changing target as the pointer crosses
				# other items on its way down to the selected item's actions.
				_selected=_held
				_held=""
				_pinned=true
			_drag = false
		elif inner:
			_dispatch.call("case/"+_loc)
		elif cargo:
			_swap_hold()
		elif use:
			if _verb(focus)!="": _activate(focus)
			else: _quick(focus)
		elif _close.has_point(_pointer):
			_clear()
			closed.emit()
		elif _held != "":
			_drop(event.shift_pressed)
		elif container_active and _take.has_point(_pointer) and not _page_items().is_empty():
			_take_all()
		elif _pinned and _inv.items.has(_selected) and _hit()!="" and (over=="" or event.shift_pressed):
			_held=_selected
			_drop(event.shift_pressed)
		elif _hover() != "":
			if event.shift_pressed:
				_quick(_hover())
			else:
				_pick(_hover())
				_drag = true
				_start = _pointer
		else:
			_clear()


func _draw() -> void:
	if _inv==null or _font==null: return
	_scale_px=maxf(0.01,get_viewport_transform().get_scale().x)
	if _grids.bag.area.size.y!=_display_size("bag").y*_grids.bag.step:
		_layout_windows()
	if _held!="" and not _inv.items.has(_held): _clear()
	if _loc=="store" and _held=="" and _inv.items.get(_selected,{}).get("loc")=="store":
		_page=int(_inv.items[_selected].y)>>3
	var focus:=_focus_id()
	var solo:=_loc=="bag"
	_position_inspect(focus)
	_tabs.clear()
	T.shade(self,Rect2(800,18,800,874),Vector2(0.68,0.42),0.47)
	if solo and _session:
		T.shade(self,Rect2(-320,-390,2350,1840),Vector2(.5,.51),.54)
	_exchange=""
	_merge=""
	if _held!="":
		var other:=_hover()
		if other!="" and other!=_held:
			if _inv.merge_stack(_held,other,false)=="": _merge=other
			elif _inv.swap(_held,other,_rot,false)=="": _exchange=other
	for loc:String in _layers:
		var win:Dictionary=_windows[loc]
		if not win.open: continue
		_draw_window(loc)
		if loc=="gear": _profile()
		else: _draw_grid(loc,focus)
		if loc=="store" and _inv.store_pages>1:
			_button(_prev,"上一页",false)
			_button(_next,"下一页",false)
			_text(_prev.end.x,_prev.position.y+38,"%d / %d" % [_page+1,_inv.store_pages],20,FAINT,105,HORIZONTAL_ALIGNMENT_CENTER)
		if loc!="bag" and loc!="gear" and _held=="" and not _page_items().is_empty():
			_button(_take,_action("F","全取"),false)
	var reason:=_preview() if _held!="" else ""
	_footer(focus,reason)
	T.carbon(self,Rect2(911,762,635,78),.95)
	if focus!="" and _held=="":
		var op:=_verb(focus)
		if op!="":
			_button(_use,_action("E",("熄灯" if _session.lit() else "开灯") if op=="light" else "回声匣"),true)
		elif _can_quick(focus):
			_button(_use,_action("","拿取" if _inv.items[focus].loc!="bag" else "移出"),true)
	elif _held!="" and _keys:
		_text(932,810,"R 旋转    F 镜像    "+("合并" if _merge!="" else ("X 交换" if _exchange!="" else "Esc 取消")),18,PAPER,407)
	_button(_close,_action(KeyMap.label(KEY_TAB),"关闭"),false)
	for key in _layers:
		if not _windows[key].open:
			_tabs[key]=Rect2(1118+119*_tabs.size(),768,112,60)
			_button(_tabs[key],"装备" if key=="gear" else NAMES[key],false)
	_draw_overlay()


func _action(key: String,verb: String) -> String:
	return key+"\t"+verb if _keys and not key.is_empty() else verb


func _text(x: float, y: float, value: String, px: int, tint: Color, width: float = -1,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font,Vector2(x,y),value,align,width,T.px(px),tint)


func _button(area: Rect2, title: String, accent: bool, enabled: bool = true) -> void:
	var hot:=area.has_point(_pointer) and enabled
	var key:=title.get_slice("\t",0) if "\t" in title else ""
	var verb:=title.get_slice("\t",1) if key!="" else title
	var px:=24 if accent else 22
	var key_width:=_font.get_string_size(key,0,-1,T.px(18)).x+14 if key!="" else 0.0
	var width:=_font.get_string_size(verb,0,-1,T.px(px)).x
	var start:=area.get_center()-Vector2((width+key_width)*.5,0)
	if hot: T.pointer(self,start-Vector2(13,0),VALID,4.3)
	if key!="": _text(start.x,start.y+T.px(18)*.36,key,18,FAINT,key_width)
	_text(start.x+key_width,start.y+T.px(px)*.36,verb,px,VALID if enabled and (hot or accent) else PAPER)


# Snap both sides of a stroke after applying the viewport stretch. Rectangles
# have no antialiased half-pixel edges and remain uniform on fractional scales.
func _rule(a: Vector2, b: Vector2, tone: Color, weight := 1.0) -> void:
	var start := (a.min(b) * _scale_px).round()
	var extent := (a.max(b) * _scale_px).round() - start
	var width := maxf(1.0, roundf(weight * _scale_px))
	if a.x == b.x:
		start.x -= floorf(width * 0.5)
		extent.x = width
	else:
		start.y -= floorf(width * 0.5)
		extent.y = width
	draw_rect(Rect2(start / _scale_px, extent / _scale_px), tone)


func _meter(p: Vector2,count: int,step: int,tone: Color) -> void:
	for i in 5:
		var r := Rect2(p+Vector2(step*i,0),Vector2(step-3,6))
		draw_rect(r.grow(1),Color("171719"))
		draw_rect(r,tone if i<count else Color("474747"))


func _draw_window(key:String) -> void:
	var win:Dictionary=_windows[key]
	var box:Rect2=win.rect
	T.carbon(self,box,.98 if _dark else .93)
	var name_text:String="装备" if key=="gear" else NAMES[key]
	if _session and _session.flow.stage=="trading":
		if key==Inventory.SALES_BIN: name_text=_inv.bin_name()
		if key=="shelf": name_text="主陈列柜"
	_text(box.position.x+20,box.position.y+41,name_text,22,PAPER,150)
	var pin:Vector2=win.pin_rect.get_center()
	draw_circle(pin-Vector2(0,4),6,VALID if win.pin else FAINT,win.pin,2)
	draw_line(pin+Vector2(0,2),pin+Vector2(0,11),FAINT,2)
	var exit:Vector2=win.close.get_center()
	for i in [-1,1]:
		var vec:=Vector2(i*8,8)
		draw_line(exit-vec,exit+vec,PAPER,2,true)
	for x in [-1,1]:
		for y in [-1,1]:
			var corner:Vector2=box.get_center()+Vector2(x,y)*(box.size*.5-Vector2(3,3))
			draw_line(corner,corner-Vector2(12*x,0),FAINT,1.6)
			draw_line(corner,corner-Vector2(0,12*y),FAINT,1.6)
	if key=="bag":
		var w:=_inv.weight()
		var mass:="%.2f / %d kg" % [w/1000.,_inv.limit()/1000.]
		_text(box.position.x+125,box.position.y+40,mass,18,ERROR if w>_inv.limit()*.9 else FAINT,box.size.x-240,HORIZONTAL_ALIGNMENT_RIGHT)
		win.sort=Rect2(box.position.x+7,box.end.y-65,112,58)
		_button(win.sort,"整理",false)
		if _held=="": _text(box.position.x+130,box.end.y-27,"右键  操作    Ctrl  框选",16,FAINT,box.size.x-152,HORIZONTAL_ALIGNMENT_RIGHT)
	elif key=="gear":
		_text(box.position.x+110,box.position.y+40,"老雷",18,FAINT,130)


func _profile() -> void:
	var box:Rect2=_windows.gear.rect
	var extent:=(box.size-Vector2(32,80))/Vector2(2,5)
	_slot_rects.clear()
	for index in Inventory.SLOTS.size():
		var label:String=Inventory.SLOTS[index]
		var rect:=Rect2(box.position+Vector2(16,64)+Vector2(index%2,floori(index*.5))*extent,extent).grow(-3)
		_slot_rects[label]=rect
		var id:String=_inv.held if label=="武器" else _inv.equipped.get(label,"")
		var hot:=rect.has_point(_pointer) and _window_at()=="gear"
		draw_rect(rect,Color("515250" if hot else "191b1a"))
		var title:="" if id=="" else str(_inv.info(_inv.items[id].kind).name)
		var art:=Rect2(rect.position+Vector2(5,5),Vector2(minf(rect.size.x*.32,rect.size.y)-10,rect.size.y-10))
		if label=="背包":
			title=Inventory.BAGS[_inv.bag_tier][0]
			Icons.draw_item(self,"satchel",art)
		elif id!="":
			Icons.draw_item(self,_inv.items[id].kind,art)
		var x:=art.end.x+6
		_text(x,rect.get_center().y+(6 if title.is_empty() else -4),label,16,FAINT,rect.end.x-x-3)
		if not title.is_empty(): _text(x,rect.get_center().y+17,title,17,PAPER,rect.end.x-x-2)


func _draw_overlay() -> void:
	if _boxing:
		var box:=Rect2(_box_start,_pointer-_box_start).abs()
		draw_rect(box,Color(VALID,.09))
		draw_rect(box,VALID,false,1.5)
		return
	if not _menu.is_empty():
		var size_px:=Vector2(220,_menu.size()*48)
		T.carbon(self,Rect2(_menu_origin,size_px).grow(6),1.)
		for i in _menu.size():
			var row:=Rect2(_menu_origin+Vector2(0,i*48),Vector2(220,48))
			if row.has_point(_pointer): draw_rect(row,Color(VALID,.18))
			_text(row.position.x+17,row.position.y+32,_menu[i][1],19,ERROR if _menu[i][0]=="destroy" else PAPER,195)
		return
	if _held!="" or _moving!="" or _hover_time<.15 or not _inv.items.has(_hover_id) or _hover()!=_hover_id: return
	var item:Dictionary=_inv.items[_hover_id]
	var info:=_inv.info(item.kind)
	var amount:=_inv.stack(item.id).size()
	var lines:Array[String]=[" · ".join(info.tags),"%.2f kg    品质 %d    %s %d G" % [_inv.grams_of(item)*amount/1000.,item.q,"单价" if Inventory.STACKS.has(item.kind) else "基础价",info.price]]
	var cost:=_inv.purchase_price(item.id)
	if cost>=0: lines.append("购入价 %d G"%cost)
	if item.get("order","")!="": lines.append("订单标记 · 仍可出售")
	if _session:
		var familiar:String=_session.trade.held_for(item.id)
		if familiar!="": lines.append("留给"+familiar)
		var needed:String=_session.facilities.tracked_hint(_session,item.kind)
		if needed!="": lines.append(needed)
		if _session.day.shop=="open" and not _session.trade.current().is_empty():
			var price:int=_session.trade.quote(_inv,item.id)
			if price>0: lines.append("顾客出价 %d G"%price)
	if item.get("personal",false): lines.append("个人保留")
	if item.get("marked",false): lines.append("已标记")
	if _inv.held==item.id: lines.append("手持")
	var spacing:=T.px(18)+14
	var h:=110+spacing*(lines.size()+3)
	var pos:=(_pointer+Vector2(22,16)).clamp(Vector2(16,16),Vector2(1115,890-h))
	if _pointer.x>1100: pos.x=_pointer.x-488
	T.carbon(self,Rect2(pos,Vector2(462,h)),.99)
	_text(pos.x+20,pos.y+40,info.name+("  × %d"%amount if amount>1 else ""),23,PAPER,418)
	for i in lines.size(): _text(pos.x+20,pos.y+78+i*spacing,lines[i],18,FAINT,422)
	draw_multiline_string(_font,pos+Vector2(20,85+lines.size()*spacing),info.description,0,422,T.px(18),3,PAPER)


func _draw_grid(loc: String,focus: String) -> void:
	var grid:Dictionary=_grids[loc]
	var area:Rect2=grid.area
	var dims:=_display_size(loc)
	var step:int=grid.step
	if dims==Vector2i.ZERO:
		_text(area.position.x,area.position.y+38,"尚未建仓",23,PAPER,348)
		return
	if loc!="bag" and _has_case(): _button(_inner,_action("C",_session.CASES[loc][1]),false)
	if loc!="bag" and _other_hold()!="" and _held=="": _button(_manifest,NAMES[_other_hold()],true)
	draw_style_box(_surface,area)
	var grid_colour:=Color("a6afb355") if _dark else Color("b6bec32b")
	for col in dims.x+1:
		var pos:=area.position+Vector2(col*step,0)
		_rule(pos,pos+Vector2(0,area.size.y),grid_colour)
	for row in dims.y+1:
		var pos:=area.position+Vector2(0,row*step)
		_rule(pos,pos+Vector2(area.size.x,0),grid_colour)
	if loc=="bag" and _inv.extra_slots>0:
		var n:=_inv.extra_slots
		var corner:=area.position+Vector2(n*step,(dims.y-1)*step)
		draw_rect(Rect2(corner,Vector2((dims.x-n)*step,step)),T.DEEP)
		_text(corner.x+17,corner.y+42,"临时格",18,FAINT)
	if area.has_point(_pointer) and focus=="":
		var here:=area.position+Vector2(_cell(loc)-_offset(loc))*step
		draw_rect(Rect2(here,Vector2.ONE*step),Color("d5d7da18"))
	var visible_ids:={}
	for item: Dictionary in _inv.list_at(loc):
		if loc=="store" and int(item.y)>>3!=_page: continue
		# The top card is also the one returned by occupied() on a click.
		visible_ids[Vector2i(item.x,item.y)]=item
	for item in visible_ids.values(): _item(item,grid,focus)


func _item(item: Dictionary,grid: Dictionary,focus: String) -> void:
	var picked: bool=_held==item.id
	var active: bool=(focus==item.id and not picked) or item.id==_exchange or _batch.has(item.id)
	var step:int=grid.step
	var orientation:=Grid.orientation(item)
	var style:=_inv.info(item.kind)
	var origin: Vector2=grid.area.position+Vector2(Vector2i(item.x,item.y)-_offset(item.loc))*step
	var cells:=Grid.cells(style.shape,orientation)
	var fill:=Color("393b3c") if active else Color("101113")
	for cell in cells:
		var pos:=origin+Vector2(cell)*step
		var block:=Rect2(pos,Vector2.ONE*step).grow(-1)
		draw_rect(block,fill)
		for side in [Vector2i.RIGHT,Vector2i.DOWN]:
			if cells.has(cell+side): draw_rect(Rect2(block.position+Vector2(side)*step/2.0,block.size),fill)
	if active: _outline(origin,cells,VALID,step,2.8)
	if picked and _exchange!="":
		var other: Dictionary=_inv.items[_exchange]
		var shape: String=_inv.info(other.kind).shape
		_outline(origin,Grid.cells(shape,Grid.orientation(other)),VALID,step,2.5)
		Icons.draw_pack(self,other.kind,origin,shape,Grid.orientation(other),step,Color(1.,1.,1.,.78))
		return
	var light:=1.12 if active else (0.82 if focus!="" else 0.95)
	if _held!="": light=0.2 if active or picked else 0.4
	Icons.draw_pack(self,item.kind,origin,style.shape,orientation,step,Color(light,light,light))
	var quantity:=_inv.stack(item.id).size()
	var first:=origin+Vector2(cells[0])*step
	if quantity>1: _text(first.x+2,first.y+step-4,"×%d"%quantity,15,PAPER,step-5,HORIZONTAL_ALIGNMENT_RIGHT)
	if item.get("lock",false): draw_rect(Rect2(first+Vector2(step-13,4),Vector2(9,9)),FAINT)
	if _inv.held==item.id or item.get("personal",false) or item.get("marked",false):
		draw_circle(first+Vector2(9,step-9),5,VALID if item.id==_inv.held else T.GOLD)
	if item.get("order","")!="":
		var tag:=origin+Vector2(cells[0])*step+Vector2(4,4)
		draw_colored_polygon(PackedVector2Array([tag,tag+Vector2(21,0),tag+Vector2(0,21)]),PAPER)
	elif _session and _session.trade.held_for(item.id)!="":
		var tag:=origin+Vector2(cells[0])*step+Vector2(4,4)
		draw_colored_polygon(PackedVector2Array([tag,tag+Vector2(12,0),tag+Vector2(12,21),tag+Vector2(6,16),tag+Vector2(0,21)]),T.GOLD)
	elif _session and item.loc=="bag" and item.kind=="flashlight" and _session.lit() and _session.torch==item.id:
		draw_circle(origin+Vector2(11,11),4,Color("fff0b1"))


func _outline(origin: Vector2,cells: Array[Vector2i],tone: Color,step:int,weight:=2.0) -> void:
	for offset in cells:
		var center:=origin+Vector2(offset)*step+Vector2.ONE*step/2
		for d: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			if cells.has(offset+d): continue
			var mid:=center+Vector2(d)*(step*0.5-3)
			var normal:=Vector2i(d.y,-d.x)
			var a:=_span(cells,offset,d,-normal,step)
			var b:=_span(cells,offset,d,normal,step)
			_rule(mid-Vector2(normal)*a,mid+Vector2(normal)*b,tone,weight)


func _span(cells: Array[Vector2i], origin: Vector2i, side: Vector2i,
		along: Vector2i, step: int) -> float:
	# Continue into an inside corner by the same inset used for a free edge.
	if not cells.has(origin + along):
		return step * 0.5 - 3
	return step * 0.5 + 3 if cells.has(origin + along + side) else step * 0.5


func _hatch(area: Rect2) -> void:
	draw_rect(area,Color(ERROR,0.19))
	var side:=area.size.x
	for d in range(1,int(side*2),11):
		var a:=Vector2(maxf(0,d-side),minf(side,d))
		var b:=Vector2(a.y,a.x)
		draw_line(area.position+a,area.position+b,Color(ERROR,0.88),2.0,true)


func _preview() -> String:
	_valid_drop=false
	var dest:=_hit()
	var item: Dictionary=_inv.items[_held]
	var step:int=_grids[item.loc if dest=="" else dest].step
	var shape: String=_inv.info(item.kind).shape
	if dest=="":
		var pos:=_pointer-(Vector2(_grip)+Vector2.ONE*0.5)*step
		if _pointer.y>116 and _pointer.y<745: Icons.draw_pack(self,item.kind,pos,shape,_rot,step,Color.WHITE)
		return ""
	var anchor:=_cell(dest)-_grip
	var reason:="" if _merge!="" else _placement_error(dest,anchor)
	_valid_drop=reason==""
	if _exchange!="":
		var target: Dictionary=_inv.items[_exchange]
		anchor=Vector2i(target.x,target.y)
	var origin: Vector2=_grids[dest].area.position+Vector2(anchor-_offset(dest))*step
	var mask:=Grid.cells(shape,_rot)
	var occupied:=_inv.occupied(dest,_held,true)
	var blocked: Array[Rect2]=[]
	for offset in mask:
		var point:=anchor+offset
		var local:=point-_offset(dest)
		var area:=Rect2(origin+Vector2(offset)*step,Vector2.ONE*step).grow(-3)
		if not Rect2i(Vector2i.ZERO,_display_size(dest)).has_point(local) or (dest=="bag" and _inv.extra_slots>0 and local.y==_display_size(dest).y-1 and local.x>=_inv.extra_slots):
			var bounds: Rect2=_grids[dest].area
			if dest=="bag" and _inv.extra_slots>0: bounds.size.y-=step
			var edge:=area.get_center().clamp(bounds.position,bounds.end)
			var tangent:=Vector2.DOWN if local.x<0 or local.x>=_display_size(dest).x else Vector2.RIGHT
			_rule(edge-tangent*26,edge+tangent*26,ERROR,3)
		elif occupied.has(point):
			blocked.append(area)
		else:
			draw_rect(area,Color(PAPER,0.21))
	_outline(origin,mask,VALID if reason=="" or _exchange!="" else Color(PAPER,.5),step,2.4)
	Icons.draw_pack(self,item.kind,origin,shape,_rot,step,Color.WHITE if reason=="" or _exchange!="" else Color(0.76,0.76,0.76,0.65))
	if _exchange!="" or _merge!="": return ""
	for area in blocked: _hatch(area)
	return reason


func _footer(_focus:String,reason:String) -> void:
	var note:=reason if reason!="" else _hint
	if note=="": return
	T.carbon(self,Rect2(92,765,775,72),.96)
	_text(114,810,note,20,ERROR if _warning or reason!="" else PAPER,738)
