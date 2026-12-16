extends Control

signal closed
signal changed
signal inspect_requested(id: String)
signal message(text: String)

const Inventory = preload("res://pack/inventory.gd")
const Grid = preload("res://pack/grid.gd")
const Icons = preload("res://ui/icons.gd")
const ItemText = preload("res://ui/item_text.gd")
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
		if event.keycode==KEY_A and _held=="" and _menu.is_empty():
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
	if a.loc=="bag" and (_batch.size()>1 or _inv.discard_error(_batch)==""):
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
		"discard","destroy":
			reason=_inv.discard_error(_batch) if op=="discard" else _inv.discard_batch(_batch)
			if reason!="":
				_clear()
				_notice(reason,true)
				return
			if op=="discard":
				_menu=[["destroy","确认丢弃 %d 件"%_batch.size()],["cancel","返回"]]
				return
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
	_position_inspect(focus)
	_tabs.clear()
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
		if loc=="gear": _draw_gear()
		else: _draw_grid(loc,focus)
		if loc=="store" and _inv.store_pages>1:
			for arrow in [_prev,_next]:
				var at:Vector2=arrow.get_center()
				var side:=Vector2(-8 if arrow==_prev else 8,0)
				var tone:=VALID if arrow.has_point(_pointer) else FAINT
				draw_polyline(PackedVector2Array([at+Vector2.UP*9,at+side,at+Vector2.DOWN*9]),tone,2,true)
			_text(_prev.end.x,_prev.get_center().y+T.px(20)*.36,"%d / %d" % [_page+1,_inv.store_pages],20,FAINT,105,HORIZONTAL_ALIGNMENT_CENTER)
		if loc!="bag" and loc!="gear" and _held=="" and not _page_items().is_empty():
			_button(_take,_action("F","全取"),false)
	var reason:=_preview() if _held!="" else ""
	_footer(focus,reason)
	# Even the tallest movable bag ends at y=749. Keep actions beyond its last row.
	var compact:=false
	if focus!="" and _held=="" and not _boxing:
		for win in _windows.values():
			if win.open and win.rect.intersects(Rect2(911,620,635,139)): compact=true
		_draw_details(_inv.items[focus],compact)
	var row:=805 if compact else 766
	_use=Rect2(919,row,178,54)
	_close=Rect2(1363,row,173,54)
	var op:=_verb(focus)
	var action:=op!="" or _can_quick(focus)
	var edge:=_close.position.x
	for key in _layers:
		if not _windows[key].open:
			edge-=129
			_tabs[key]=Rect2(edge,row,129,54)
	var left:=911. if action or _held!="" or focus!="" else edge-10
	if not compact: T.carbon(self,Rect2(left,757,1546-left,72),.94)
	if action:
		var verb:="拿取" if _inv.items[focus].loc!="bag" else "移出"
		if op=="light": verb="熄灯" if _session.lit() else "开灯"
		elif op=="echo": verb="回声匣"
		_button(_use,_action("E" if op!="" else "",verb),true)
	if _keys and _held!="":
		var tip:="R 旋转    F 镜像    "+("合并" if _merge!="" else ("X 交换" if _exchange!="" else "Esc 取消"))
		_text(932,row+34,tip,18,PAPER,edge-936)
	elif _keys and focus!="" and edge>1240:
		_text(edge-148,row+34,"V  检视",18,FAINT,125,HORIZONTAL_ALIGNMENT_CENTER)
	_button(_close,_action(KeyMap.label(KEY_TAB),"关闭"),false)
	for key in _tabs:
		var caption:String={"gear":"装备","store":"仓库","counterfeit":"样品柜","barter":"寄存柜","relay":"工具柜","vault":"酒柜"}.get(key,NAMES.get(key,""))
		_button(_tabs[key],caption,false)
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
	if hot:
		draw_rect(area.grow(-4),Color(VALID,.04))
		T.pointer(self,start-Vector2(12,0),VALID,3.8)
	if key!="": _text(start.x,start.y+T.px(18)*.36,key,18,FAINT,key_width)
	_text(start.x+key_width,start.y+T.px(px)*.36,verb,px,VALID if enabled and (hot or accent) else PAPER)
	if accent:
		var foot:=Vector2(start.x+key_width,start.y+T.px(px)*.64)
		_rule(foot,foot+Vector2(minf(width,42.),0),Color(VALID,.67),2.)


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


func _draw_window(key:String) -> void:
	var win:Dictionary=_windows[key]
	var box:Rect2=win.rect
	T.shade(self,box.grow(84),Vector2(.5,.5),.58)
	T.carbon(self,box.grow(5),.98 if _dark else .90)
	var title:String="个人装备" if key=="gear" else NAMES[key]
	if _session and _session.flow.stage=="trading":
		if key==Inventory.SALES_BIN: title=_inv.bin_name()
		if key=="shelf": title="主陈列柜"
	if _large and key=="store" and _inv.store_pages>1: title="仓库"
	var width:=box.size.x-130
	var face:=T.face(title,width,T.px(23))
	draw_string(face,box.position+Vector2(20,31+T.px(23)*.36),title,0,width,T.px(23),PAPER)
	var pin:Vector2=win.pin_rect.get_center()
	var tone:=VALID if win.pin_rect.has_point(_pointer) or win.pin else FAINT
	draw_set_transform(pin,0. if win.pin else .52)
	draw_colored_polygon(PackedVector2Array([Vector2(-5,-8),Vector2(5,-8),Vector2(5,-2),Vector2(8,2),Vector2(-8,2),Vector2(-5,-2)]),tone if win.pin else Color(tone,.23))
	for d in [-1,1]:
		draw_polyline(PackedVector2Array([Vector2(d*5,-8),Vector2(d*5,-2),Vector2(d*8,2)]),tone,1.4,true)
	draw_line(Vector2(-7,-8),Vector2(7,-8),tone,2,true)
	draw_line(Vector2(-8,2),Vector2(8,2),tone,1.5,true)
	draw_line(Vector2(0,2),Vector2(0,12),tone,1.6,true)
	draw_set_transform(Vector2.ZERO,0)
	var exit:Vector2=win.close.get_center()
	for i in [-1,1]:
		var vec:=Vector2(i*7,7)
		draw_line(exit-vec,exit+vec,VALID if win.close.has_point(_pointer) else FAINT,2,true)
	# The corner hit targets stay available. Expose the grip only at the pointer.
	for x in [-1,1]:
		for y in [-1,1]:
			var corner:Vector2=box.get_center()+Vector2(x,y)*(box.size*.5-Vector2(3,3))
			if corner.distance_to(_pointer)>24 and (_moving!=key or _resize!=Vector2(x,y)): continue
			for k in [6,11]:
				draw_line(corner-Vector2(k*x,0),corner-Vector2(0,k*y),FAINT,1,true)
	if key=="bag":
		var w:=_inv.weight()
		var mass:="%.2f / %d kg" % [w/1000.,_inv.limit()/1000.]
		if w>_inv.limit(): mass="超出 %d 克"%(w-_inv.limit())
		_text(box.position.x+128,box.position.y+31+T.px(18)*.36,mass,18,ERROR if w>_inv.limit()*.9 else FAINT,box.size.x-236,HORIZONTAL_ALIGNMENT_RIGHT)
		win.sort=Rect2(box.position.x+7,box.end.y-65,112,58)
		_button(win.sort,"整理",false)
		if _keys and _held=="":
			_text(box.position.x+124,box.end.y-29,"右键  操作    Ctrl  框选",16,FAINT,box.size.x-147,HORIZONTAL_ALIGNMENT_RIGHT)


# Empty slots use chalk contours. Only equipped objects receive full colour.
func _empty_slot(index:int,at:Vector2,side:float,hot:bool) -> void:
	var tone:=Color(PAPER,.72 if hot else .39)
	draw_set_transform(at,0.,Vector2.ONE*side/40.)
	match index:
		0:
			draw_polyline(PackedVector2Array([Vector2(-14,3),Vector2(-12,-7),Vector2(-7,-11),Vector2(4,-12),Vector2(10,-8),Vector2(13,2),Vector2(17,6),Vector2(15,8),Vector2(-14,6),Vector2(-14,3),Vector2(13,2)]),tone,1.6,true)
			draw_line(Vector2(-3,-10),Vector2(1,2),tone,1.2,true)
		1:
			draw_polyline(PackedVector2Array([Vector2(-5,-14),Vector2(-14,-10),Vector2(-17,8),Vector2(-12,10),Vector2(-8,-3),Vector2(-9,14),Vector2(9,14),Vector2(8,-3),Vector2(12,10),Vector2(17,8),Vector2(14,-10),Vector2(5,-14),Vector2(0,-6),Vector2(-5,-14)]),tone,1.6,true)
			draw_line(Vector2(0,-6),Vector2(0,12),tone,1.3,true)
		2:
			draw_polyline(PackedVector2Array([Vector2(-8,14),Vector2(-8,6),Vector2(-13,-2),Vector2(-12,-6),Vector2(-9,-6),Vector2(-6,-2),Vector2(-6,-13),Vector2(-2,-15),Vector2(7,-15),Vector2(11,-11),Vector2(11,1),Vector2(7,7),Vector2(7,14),Vector2(-8,14)]),tone,1.6,true)
			draw_line(Vector2(-8,8),Vector2(7,8),tone,1.2,true)
		3:
			draw_polyline(PackedVector2Array([Vector2(-12,-13),Vector2(2,-13),Vector2(4,1),Vector2(13,5),Vector2(15,8),Vector2(15,12),Vector2(-12,12),Vector2(-12,-13)]),tone,1.6,true)
			draw_line(Vector2(-12,8),Vector2(14,8),tone,1.2,true)
		4,5,6,7:
			draw_circle(Vector2(0,-9),4,tone,false,1.6,true)
			draw_polyline(PackedVector2Array([Vector2(0,-5),Vector2(9,3),Vector2(0,14),Vector2(-9,3),Vector2(0,-5)]),tone,1.6,true)
		8:
			draw_polyline(PackedVector2Array([Vector2(-11,-4),Vector2(-11,-9),Vector2(-8,-12),Vector2(9,-12),Vector2(12,-9),Vector2(12,8),Vector2(9,11),Vector2(2,11)]),tone,1.6,true)
			draw_polyline(PackedVector2Array([Vector2(-7,15),Vector2(-7,10),Vector2(-14,4),Vector2(-14,0),Vector2(-11,-1),Vector2(-7,2),Vector2(-7,-6),Vector2(-4,-8),Vector2(-1,-6),Vector2(-1,-2),Vector2(5,0),Vector2(6,4),Vector2(2,10),Vector2(2,15)]),tone,1.6,true)
	draw_set_transform(Vector2.ZERO,0.)


func _draw_gear() -> void:
	var box:Rect2=_windows.gear.rect
	var area:=Rect2(box.position+Vector2(20,64),box.size-Vector2(40,84))
	var extent:=area.size/Vector2(2,5)
	draw_style_box(_surface,area)
	for n in 3:
		var a:=area.position+Vector2(extent.x*n,0)
		_rule(a,a+Vector2(0,area.size.y),T.RULE)
	for n in 6:
		var a:=area.position+Vector2(0,extent.y*n)
		_rule(a,a+Vector2(area.size.x,0),T.RULE)
	_slot_rects.clear()
	for index in Inventory.SLOTS.size():
		var label:String=Inventory.SLOTS[index]
		var rect:=Rect2(area.position+Vector2(index%2,floori(index*.5))*extent,extent)
		_slot_rects[label]=rect
		var hot:=rect.has_point(_pointer) and _window_at()=="gear"
		if hot:
			draw_rect(rect.grow(-1),Color(VALID,.052))
			draw_rect(rect.grow(-3),VALID,false,2.)
		var id:String=_inv.held if label=="武器" else _inv.equipped.get(label,"")
		var caption:String="手部" if label=="手套" else label
		var side:=minf(extent.y-14,extent.x*.34)
		var at:=Vector2(rect.position.x+extent.x*.215,rect.get_center().y)
		if label=="背包":
			var dims:=Vector2(1.13,1.)*side
			draw_texture_rect_region(preload("res://art/wardrobe.png"),Rect2(at-dims*.5,dims),Rect2(628,628,626,626))
		elif id!="":
			Icons.draw_item(self,_inv.items[id].kind,Rect2(at-Vector2.ONE*side*.5,Vector2.ONE*side))
		else:
			_empty_slot(index,at,side*.83,hot)
		var text_at:=rect.position.x+extent.x*.425
		var tone:=PAPER if hot or id!="" or label=="背包" else FAINT
		_text(text_at,at.y+T.px(19)*.35,caption,19,tone,rect.end.x-text_at-6)


func _item_bounds(item:Dictionary) -> Rect2:
	var grid:Dictionary=_grids[item.loc]
	var start:Vector2=grid.area.position+Vector2(Vector2i(item.x,item.y)-_offset(item.loc))*grid.step
	return Rect2(start,Vector2(Grid.bounds(_inv.info(item.kind).shape,Grid.orientation(item)))*grid.step)


func _draw_details(item:Dictionary,compact:bool) -> void:
	var info:=_inv.info(item.kind)
	var count:=_inv.stack(item.id).size()
	var title:String=info.name+("  × %d"%count if count>1 else "")
	var mass:=ItemText.weight(_inv.grams_of(item)*count)
	var quality:="品质 %d"%item.q
	var notes:Array[String]=[]
	if item.home!="": notes.append("待撤离")
	if _session:
		var order:Dictionary=_session.market.orders.get(item.get("order",""),{})
		if not order.is_empty(): notes.append("第 %d 日交给%s"%[order.due,order.name])
		elif item.get("order","")!="": notes.append("订单标记")
		var familiar:String=_session.trade.held_for(item.id)
		if familiar!="": notes.append("留给"+familiar)
		var needed:String=_session.facilities.tracked_hint(_session,item.kind)
		if needed!="": notes.append(needed)
		if _session.day.shop=="open" and not _session.trade.current().is_empty():
			notes.append("基价 %d G"%info.price)
			var price:int=_session.trade.quote(_inv,item.id)
			if price>0: notes.append("出价 %d G"%price)
	if item.get("personal",false): notes.append("自留")
	if item.get("marked",false): notes.append("已标记")
	if item.get("lock",false): notes.append("固定位置")
	if _inv.held==item.id: notes.append("手持")
	var area:=Rect2(911,750,635,114) if compact else Rect2(911,622,635,127)
	T.carbon(self,area,.955)
	var top:=area.position.y+(31 if compact else 35)
	if compact: mass=quality+"    "+mass
	else: notes.push_front(quality)
	var width:=588.-_font.get_string_size(mass,0,-1,T.px(20)).x-12
	draw_string(T.face(title,width,T.px(24)),Vector2(934,top+T.px(24)*.35),title,0,width,T.px(24),VALID)
	_text(934,top+T.px(20)*.35,mass,20,FAINT,588,HORIZONTAL_ALIGNMENT_RIGHT)
	_rule(Vector2(934,top+25),Vector2(1290,top+25),T.RULE)
	_rule(Vector2(1297,top+25),Vector2(1522,top+25),T.RULE)
	# In a tall layout keep the last row free. Only extra commitments need
	# a separate slip, on the side opposite the selected object.
	var line:=""
	var lines:Array[String]=[]
	for note in notes:
		var joined:=line+"　"+note if line!="" else note
		if _font.get_string_size(joined,0,-1,T.px(20)).x>588:
			lines.append(line)
			line=note
		else: line=joined
	if line!="": lines.append(line)
	if not compact: _text(934,top+55+T.px(20)*.35,lines.pop_front(),20,PAPER,588)
	if lines.is_empty(): return
	var bounds:=_item_bounds(item)
	var step:=T.px(20)+12
	var slip:=Rect2(0,0,0,32+lines.size()*step)
	for extra in lines: slip.size.x=maxf(slip.size.x,_font.get_string_size(extra,0,-1,T.px(20)).x+46)
	if bounds.get_center().x>800: slip.position.x=maxf(56,bounds.position.x-slip.size.x-14)
	else: slip.position.x=minf(1544-slip.size.x,bounds.end.x+14)
	slip.position.y=clampf(bounds.position.y,44.,741.-slip.size.y)
	T.carbon(self,slip,.985)
	for i in lines.size():
		_text(slip.position.x+22,slip.position.y+14+step*(i+.79),lines[i],20,PAPER,588)


func _draw_overlay() -> void:
	if _boxing:
		var box:=Rect2(_box_start,_pointer-_box_start).abs()
		draw_rect(box,Color(VALID,.09))
		draw_rect(box,VALID,false,1.5)
		return
	if not _menu.is_empty():
		var size_px:=Vector2(220,_menu.size()*48)
		if _inv.items.has(_target):
			var bounds:=_item_bounds(_inv.items[_target])
			if Rect2(_menu_origin,size_px).intersects(bounds):
				_menu_origin.x=bounds.position.x-232 if bounds.position.x>=288 else bounds.end.x+12
		T.carbon(self,Rect2(_menu_origin,size_px).grow(8),1.)
		for i in _menu.size():
			var row:=Rect2(_menu_origin+Vector2(0,i*48),Vector2(220,48))
			var hot:=row.has_point(_pointer)
			var risk:bool=_menu[i][0] in ["discard","destroy"]
			if hot:
				draw_rect(row,Color(VALID,.04))
				T.pointer(self,row.position+Vector2(10,24),ERROR if risk else VALID,3.8)
			_text(row.position.x+22,row.position.y+24+T.px(19)*.35,_menu[i][1],19,ERROR if risk else (VALID if hot else PAPER),198)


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
	var grid_colour:=Color(T.RULE,.25) if _dark else T.RULE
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
	var fill:=Color("262829") if active else T.DEEP
	for cell in cells:
		var pos:=origin+Vector2(cell)*step
		var block:=Rect2(pos,Vector2.ONE*step).grow(-1)
		draw_rect(block,fill)
		for side in [Vector2i.RIGHT,Vector2i.DOWN]:
			if cells.has(cell+side): draw_rect(Rect2(block.position+Vector2(side)*step/2.0,block.size),fill)
	if active: _outline(origin,cells,VALID,step,2.5)
	if picked and _exchange!="":
		var other: Dictionary=_inv.items[_exchange]
		var shape: String=_inv.info(other.kind).shape
		_outline(origin,Grid.cells(shape,Grid.orientation(other)),VALID,step,2.5)
		Icons.draw_pack(self,other.kind,origin,shape,Grid.orientation(other),step,Color(1.,1.,1.,.78))
		return
	var light:=1.08 if active else (0.83 if focus!="" else 0.95)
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
	if note=="" and _session and _loc=="bag" and _held=="":
		var lines=_session.harbor.lines
		var site:String=lines.near(_session,119.)
		if site!="" and not lines.collected.has(site) and lines.cargo(_session,site).is_empty():
			var tune:String=lines.Chords.words(lines.tune(site))
			var pair:Dictionary=lines.Chords.strike(_inv,lines.direction)
			note="檐铃  %s    让两件硬货左右相碰，避开软垫"%tune
			if not pair.is_empty():
				var a:String=_inv.info(_inv.items[pair.left].kind).name
				var b:String=_inv.info(_inv.items[pair.right].kind).name
				var sound:String=lines.Chords.words(pair.notes)
				var weight:String=lines.load_name(_session,pair.power)
				note="檐铃 %s    %s碰%s  %s    %s"%[tune,a,b,sound,weight]
				if T.FONT.get_string_size(note,0,-1,T.px(20)).x>730:
					note="檐铃 %s    包里 %s    %s"%[tune,sound,weight]
	if note=="": return
	var width:=minf(775.,T.FONT.get_string_size(note,0,-1,T.px(20)).x+50)
	T.carbon(self,Rect2(92,765,width,72),.96)
	_text(114,810,note,20,ERROR if _warning or reason!="" else PAPER,738)
