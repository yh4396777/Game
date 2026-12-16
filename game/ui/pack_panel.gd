extends Control

signal closed
signal changed
signal inspect_requested(id: String)
signal message(text: String)

const Inventory = preload("res://pack/inventory.gd")
const Grid = preload("res://pack/grid.gd")
const Icons = preload("res://ui/icons.gd")
const T = preload("res://ui/theme.gd")
const PORTRAIT = preload("res://art/vic.png")

const INK := T.INK
const PAPER := T.PAPER
const FAINT := T.SOFT
const VALID := T.FOCUS
const ERROR := T.RUST
const NAMES := {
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
var _inner := Rect2(0,0,213,60)
var _manifest := Rect2(0,0,163,53)
var _session
var _dispatch := Callable()
var _gear := {}
var _scale_px := 1.0
var _inv: Inventory
var _loc := "bag"
var _heading := ""
var _font: Font
var _surface := StyleBoxFlat.new()
var _grids := {}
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
	# The same eight columns stay under the pointer in every scene.
	if loc != "bag":
		_set_grid(loc, 81 if loc=="store" else 109)
	_set_grid("bag",978)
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
	if _loc=="bag" and _selected=="" and not _inv.list_at("bag").is_empty():
		_selected = _inv.list_at("bag")[0].id
	queue_redraw()


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point)


func _set_grid(loc: String, left: int) -> void:
	var extent := Vector2(_display_size(loc) * CELL)
	_grids[loc] = {"area": Rect2(Vector2(left, GRID_TOP), extent), "step": CELL}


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
	if _held.is_empty(): return
	var id := _held
	_clear()
	if _inv.items.has(id) and _grids.has(_inv.items[id].loc):
		_selected=id
		_center_on(id)


func _clear() -> void:
	_selected = ""
	_held = ""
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
	for loc: String in _grids:
		if _grids[loc].area.has_point(_pointer):
			return loc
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
	if _inv.items.has(_selected) and _grids.has(_inv.items[_selected].loc): return _selected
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
	if item.get("loc")!="bag" or item.get("order","")!="": return ""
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
	var cell: Vector2i = Vector2i(item.x, item.y) + Grid.cells(_inv.info(item.kind).shape, item.rot)[0]
	_pointer = _grids[item.loc].area.position + (Vector2(cell - _offset(item.loc)) + Vector2.ONE * 0.5) * CELL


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
	_pointer = _grids[dest].area.position + (Vector2(cell) + Vector2.ONE * 0.5) * CELL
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
	_rot = item.rot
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
	if exchange and other != "" and other != id:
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


func _input(event: InputEvent) -> void:
	if _inv == null or not is_visible_in_tree() or not event is InputEventKey:
		return
	if not event.pressed or event.echo or event.is_command_or_control_pressed():
		return
	# Inspecting or using an item may close the pack synchronously.
	var surface := get_viewport()
	if event.keycode==KEY_C and _has_case():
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
	elif event.keycode == KEY_R:
		if _held == "" and _focus_id() != "":
			_pick(_focus_id())
		if _held != "":
			var kind: String = _inv.items[_held].kind
			_grip = Grid.rotate_grip(_inv.info(kind).shape, _rot, _grip)
			_rot = (_rot + 1) % 4
			queue_redraw()
	elif event.keycode == KEY_F and _loc != "bag" and _held == "":
		_take_all()
	else:
		return
	surface.set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	_pointer = event.position
	queue_redraw()
	var over := _hover()
	if _held == "" and over != "" and not _pinned:
		if _selected!=over: _hint=""
		_selected = over
	var focus := _focus_id()
	_position_inspect(focus)
	var examine := _held=="" and _inspect.has_point(_pointer) and focus != ""
	var use := _use.has_point(_pointer) and (_verb(focus)!="" or _can_quick(focus))
	var gear := ""
	if _held=="":
		for id in _gear:
			if _gear[id].has_point(_pointer): gear = id
	var hot := examine or use or gear!="" or _close.has_point(_pointer)
	var cargo := _held=="" and _manifest.has_point(_pointer) and _other_hold()!=""
	var inner := _inner.has_point(_pointer) and _has_case()
	hot = hot or cargo or inner
	if not hot and _loc!="bag": hot = _held=="" and _take.has_point(_pointer) and not _page_items().is_empty()
	if _loc=="store" and _inv.store_pages>1:
		hot = hot or _prev.has_point(_pointer) or _next.has_point(_pointer)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if hot else CURSOR_ARROW
	if not event is InputEventMouseButton:
		return
	if _loc == "store" and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _inv.store_pages > 1:
		if _prev.has_point(_pointer) or _next.has_point(_pointer):
			_turn(1 if _next.has_point(_pointer) else -1)
			return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if _held != "":
			cancel_move()
		elif _hover() != "":
			_quick(_hover())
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
		elif gear!="":
			_activate(gear)
		elif examine:
			_inspect_item()
		elif _close.has_point(_pointer):
			_clear()
			closed.emit()
		elif _held != "":
			_drop(event.shift_pressed)
		elif _loc != "bag" and _take.has_point(_pointer) and not _page_items().is_empty():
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
	if _grids.bag.area.size.y!=_display_size("bag").y*CELL:
		_set_grid("bag",int(_grids.bag.area.position.x))
	if _held!="" and not _inv.items.has(_held): _clear()
	if _loc=="store" and _held=="" and _inv.items.get(_selected,{}).get("loc")=="store":
		_page=int(_inv.items[_selected].y)>>3
	var focus:=_focus_id()
	var solo:=_loc=="bag"
	_position_inspect(focus)
	_gear.clear()
	T.shade(self,Rect2(800,18,800,874),Vector2(0.68,0.42),0.47)
	if solo and _session:
		T.shade(self,Rect2(-320,-390,2350,1840),Vector2(.5,.51),.54)
		_profile()
	_exchange=""
	if _held!="":
		var other:=_hover()
		if other!="" and other!=_held and _inv.swap(_held,other,_rot,false)=="":
			_exchange=other
	for loc: String in _grids: _draw_grid(loc,focus)
	if _loc=="store" and _inv.store_pages>1:
		_button(_prev,"上一页",false)
		_button(_next,"下一页",false)
		_text(_prev.end.x,_prev.position.y+38,"%d / %d" % [_page+1,_inv.store_pages],20,FAINT,128,HORIZONTAL_ALIGNMENT_CENTER)
	var reason:=_preview() if _held!="" else ""
	_footer(focus,reason)
	if not _large:
		T.carbon(self,Rect2(916 if focus!="" else 1335,762,628 if focus!="" else 209,78),0.98 if _dark else 0.89)
	elif focus=="":
		T.carbon(self,_close.grow(10),0.96 if _dark else 0.86)
	if focus!="" and _held=="":
		_button(_inspect,_action("V","查看"),false)
		var op:=_verb(focus)
		if op!="":
			var verb: String="熄灯" if _session.lit() else "开灯"
			if op=="echo": verb="余量 %d/5" % _session.echo_left()
			_button(_use,_action("E",verb),true)
		elif not solo:
			var item: Dictionary=_inv.items[focus]
			var verb: String="收起" if item.loc=="bag" else "拿取"
			if item.loc=="bag" and _loc not in Inventory.OWN: verb="放回"
			if _can_quick(focus):
				_button(_use,_action("右键",verb),true)
	elif _held!="" and _keys:
		var hint: String="X   交换" if _exchange!="" else ("回车   放下" if _valid_drop else "Esc   取消")
		if _large:
			_text(_use.position.x,_use.get_center().y+11,"R   旋转",21,PAPER,_use.size.x,HORIZONTAL_ALIGNMENT_CENTER)
			_text(_inspect.position.x,_inspect.get_center().y+11,hint,21,PAPER,_inspect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		else: _text(954,808,"R   旋转       "+hint,20,PAPER,420)
	_button(_close,_action("B","关闭"),false)
	if not solo and _held=="" and not _page_items().is_empty():
		_button(_take,_action("F","全取"),false)


func _action(key: String,verb: String) -> String:
	return key+"\t"+verb if _keys else verb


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


func _profile() -> void:
	# The punched pass has one job here. It shows the owner's condition.
	T.shade(self,Rect2(18,56,581,562),Vector2(0.35,0.44),0.68)
	draw_set_transform(Vector2(99,134),-0.046)
	draw_rect(Rect2(-6,4,258,341),Color("0204089b"))
	draw_rect(Rect2(0,0,250,324),Color("c5bdac"))
	draw_texture_rect_region(Icons.ATLAS,Rect2(1,1,248,322),Rect2(457,498,152,98),Color("e9d9be33"))
	draw_rect(Rect2(14,26,222,243),Color("414346"))
	draw_texture_rect(PORTRAIT,Rect2(14,26,-222,243),false,Color("eee5dc"))
	draw_rect(Rect2(14,26,222,243),Color("29231bc4"),false,2)
	# Wire clip grips the corner and the photograph shares its worn edge.
	var clip:=PackedVector2Array([Vector2(28,49),Vector2(27,-2),Vector2(29,-9),Vector2(35,-12),Vector2(42,-12),Vector2(50,-8),Vector2(51,56),Vector2(48,63),Vector2(43,64),Vector2(38,61),Vector2(37,17)])
	draw_polyline(clip,Color("55402a"),5,true)
	draw_polyline(clip,Color("d0b080"),2.4,true)
	draw_rect(Rect2(14,228,222,41),Color("090907bf"))
	_text(22,258,"老雷",18,PAPER,205)
	_text(18,306,"压力",19,Color("34312b"),77)
	_meter(Vector2(96,294),_session.day.pressure,27,T.RED)
	draw_set_transform(Vector2.ZERO,0)
	var y:=141
	var x:=380
	for kind in ["flashlight","echo"]:
		var obj: Dictionary=_session.carried(kind)
		if obj.is_empty(): continue
		var row:=Rect2(x,y,271,139)
		_gear[obj.id]=row
		var hot:=_held=="" and row.has_point(_pointer)
		T.shade(self,row.grow(36),Vector2(.46,.5),.96)
		var target:=Rect2(x+16,y+8,193,91)
		Icons.draw_item(self,kind,target,Color.WHITE if hot else Color("c6c4be"))
		if kind=="flashlight":
			draw_circle(Vector2(x+228,y+55),5,T.GOLD if _session.lit() else Color("676763"))
		else:
			_meter(Vector2(x+196,y+51),_session.echo_left(),14,PAPER)
		if hot:
			var action:="检视" if kind=="echo" else ("关灯" if _session.lit() else "开灯")
			if _dark: T.carbon(self,Rect2(x+44,y+93,147,52),.99)
			_text(x+44,y+127,action,20,VALID,147,HORIZONTAL_ALIGNMENT_CENTER)
			T.pointer(self,row.position+Vector2(6,54),VALID,4.3)
		y+=147


func _draw_grid(loc: String,focus: String) -> void:
	var grid: Dictionary=_grids[loc]
	var area: Rect2=grid.area
	var dims:=_display_size(loc)
	if dims==Vector2i.ZERO:
		_text(105,236,"尚未建仓",23,PAPER,444)
		return
	var used:=_inv.occupied(loc).size()
	var capacity:=_inv.capacity(loc)
	var footer_height:=72 if loc!="bag" and _held=="" and (_has_case() or not _page_items().is_empty()) else 11
	if loc!="bag" and _large:
		if _has_case():
			_inner.position.x=area.get_center().x-_inner.size.x/2
			_take.position=Vector2(area.get_center().x-_take.size.x/2,area.end.y+72)
			if not _page_items().is_empty(): footer_height+=64
		else:
			_take.position=Vector2(area.end.x-_take.size.x,area.end.y+8)
	if loc=="bag" and _loc=="bag":
		T.carbon(self,Rect2(900,63,650,76),.98 if _dark else .88)
		T.stamp(self,"bag",Vector2(940,99),Color("bb6650"),15)
		T.carbon(self,Rect2(area.position-Vector2(18,12),area.size+Vector2(36,22)),.98 if _dark else .89)
	else:
		T.carbon(self,Rect2(area.position-Vector2(28,73),area.size+Vector2(56,73+footer_height)),0.97 if _dark else 0.88)
	var base:=113 if loc=="bag" and _loc=="bag" else GRID_TOP-22
	_text(area.position.x,base,NAMES[loc],22,PAPER,204)
	if loc!="bag" and _has_case(): _button(_inner,_action("C",_session.CASES[loc][1]),false)
	var cargo: bool=loc!="bag" and _other_hold()!=""
	if cargo and _held=="": _button(_manifest,NAMES[_other_hold()],true)
	if not cargo:
		var usage:="%d / %d 格" % [used,capacity]
		var width:=188 if loc=="store" else 156
		_text(area.end.x-width,base-1,usage,19,
			ERROR if used==capacity else FAINT,width,HORIZONTAL_ALIGNMENT_RIGHT)
	if loc=="bag":
		var grams:=_inv.weight()
		var mass:="%.2f / 65 kg" % (grams/1000.0)
		if grams>Inventory.LIMIT: mass="超出 %d 克" % (grams-Inventory.LIMIT)
		elif grams>Inventory.LIMIT-10 and grams<Inventory.LIMIT: mass="剩 %d 克" % (Inventory.LIMIT-grams)
		_text(area.position.x+118,base-1,mass,20,
			ERROR if grams>=58000 else FAINT,238,HORIZONTAL_ALIGNMENT_CENTER)
	draw_style_box(_surface,area)
	var grid_colour:=Color("a6afb355") if _dark else Color("b6bec32b")
	for col in dims.x+1:
		var pos:=area.position+Vector2(col*CELL,0)
		_rule(pos,pos+Vector2(0,area.size.y),grid_colour)
	for row in dims.y+1:
		var pos:=area.position+Vector2(0,row*CELL)
		_rule(pos,pos+Vector2(area.size.x,0),grid_colour)
	if loc=="bag" and _inv.extra_slots>0:
		var n:=_inv.extra_slots
		var corner:=area.position+Vector2(n*CELL,6*CELL)
		draw_rect(Rect2(corner,Vector2((8-n)*CELL,CELL)),T.DEEP)
		_text(corner.x+17,corner.y+42,"临时格",18,FAINT)
	if area.has_point(_pointer) and focus=="":
		var here:=area.position+Vector2(_cell(loc)-_offset(loc))*CELL
		draw_rect(Rect2(here,Vector2.ONE*CELL),Color("d5d7da18"))
	for item: Dictionary in _inv.list_at(loc):
		if loc=="store" and int(item.y)>>3!=_page: continue
		_item(item,grid,focus)


func _item(item: Dictionary,grid: Dictionary,focus: String) -> void:
	var picked: bool=_held==item.id
	var active: bool=(focus==item.id and not picked) or item.id==_exchange
	var style:=_inv.info(item.kind)
	var origin: Vector2=grid.area.position+Vector2(Vector2i(item.x,item.y)-_offset(item.loc))*CELL
	var cells:=Grid.cells(style.shape,item.rot)
	var fill:=Color("393b3c") if active else Color("101113")
	for cell in cells:
		var pos:=origin+Vector2(cell)*CELL
		var block:=Rect2(pos,Vector2.ONE*CELL).grow(-1)
		draw_rect(block,fill)
		for side in [Vector2i.RIGHT,Vector2i.DOWN]:
			if cells.has(cell+side): draw_rect(Rect2(block.position+Vector2(side)*CELL/2.0,block.size),fill)
	if active: _outline(origin,cells,VALID,2.8)
	if picked and _exchange!="":
		var other: Dictionary=_inv.items[_exchange]
		var shape: String=_inv.info(other.kind).shape
		_outline(origin,Grid.cells(shape,other.rot),VALID,2.5)
		Icons.draw_pack(self,other.kind,origin,shape,other.rot,CELL,Color(1.,1.,1.,.78))
		return
	var light:=1.12 if active else (0.82 if focus!="" else 0.95)
	if _held!="": light=0.2 if active or picked else 0.4
	Icons.draw_pack(self,item.kind,origin,style.shape,item.rot,CELL,Color(light,light,light))
	if item.get("order","")!="":
		var tag:=origin+Vector2(cells[0])*CELL+Vector2(4,4)
		draw_colored_polygon(PackedVector2Array([tag,tag+Vector2(21,0),tag+Vector2(0,21)]),PAPER)
	elif _session and _session.trade.held_for(item.id)!="":
		var tag:=origin+Vector2(cells[0])*CELL+Vector2(4,4)
		draw_colored_polygon(PackedVector2Array([tag,tag+Vector2(12,0),tag+Vector2(12,21),tag+Vector2(6,16),tag+Vector2(0,21)]),T.GOLD)
	elif _session and item.loc=="bag" and item.kind=="flashlight" and _session.lit() and _session.torch==item.id:
		draw_circle(origin+Vector2(11,11),4,Color("fff0b1"))


func _outline(origin: Vector2,cells: Array[Vector2i],tone: Color,weight:=2.0) -> void:
	for offset in cells:
		var center:=origin+Vector2(offset)*CELL+Vector2.ONE*CELL/2
		for d: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			if cells.has(offset+d): continue
			var mid:=center+Vector2(d)*(CELL*0.5-3)
			var normal:=Vector2i(d.y,-d.x)
			var a:=_span(cells,offset,d,-normal,CELL)
			var b:=_span(cells,offset,d,normal,CELL)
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
	var shape: String=_inv.info(item.kind).shape
	if dest=="":
		var pos:=_pointer-(Vector2(_grip)+Vector2.ONE*0.5)*CELL
		if _pointer.y>116 and _pointer.y<745: Icons.draw_pack(self,item.kind,pos,shape,_rot,CELL,Color.WHITE)
		return ""
	var anchor:=_cell(dest)-_grip
	var reason:=_placement_error(dest,anchor)
	_valid_drop=reason==""
	if _exchange!="":
		var target: Dictionary=_inv.items[_exchange]
		anchor=Vector2i(target.x,target.y)
	var origin: Vector2=_grids[dest].area.position+Vector2(anchor-_offset(dest))*CELL
	var mask:=Grid.cells(shape,_rot)
	var occupied:=_inv.occupied(dest,_held,true)
	var blocked: Array[Rect2]=[]
	for offset in mask:
		var point:=anchor+offset
		var local:=point-_offset(dest)
		var area:=Rect2(origin+Vector2(offset)*CELL,Vector2.ONE*CELL).grow(-3)
		if not Rect2i(Vector2i.ZERO,_display_size(dest)).has_point(local) or (dest=="bag" and local.y==6 and local.x>=_inv.extra_slots):
			var bounds: Rect2=_grids[dest].area
			if local.y==6 and dest=="bag": bounds.size.y=6*CELL
			var edge:=area.get_center().clamp(bounds.position,bounds.end)
			var tangent:=Vector2.DOWN if local.x<0 or local.x>=_display_size(dest).x else Vector2.RIGHT
			_rule(edge-tangent*26,edge+tangent*26,ERROR,3)
		elif occupied.has(point):
			blocked.append(area)
		else:
			draw_rect(area,Color(PAPER,0.21))
	_outline(origin,mask,VALID if reason=="" or _exchange!="" else Color(PAPER,.5),2.4)
	Icons.draw_pack(self,item.kind,origin,shape,_rot,CELL,Color.WHITE if reason=="" or _exchange!="" else Color(0.76,0.76,0.76,0.65))
	if _exchange!="": return ""
	for area in blocked: _hatch(area)
	return reason


func _footer(focus: String,reason: String) -> void:
	var item: Dictionary=_inv.items.get(focus,{})
	if item.is_empty() and _hint=="": return
	var note: String=reason if reason!="" else _hint
	if note.begins_with("格子已占用，"): note="格子已占用"
	var alert:=note!="" and (reason!="" or _warning)
	var name_id:=""
	var mass:=""
	if not item.is_empty():
		var info:=_inv.info(item.kind)
		name_id=info.name
		var grams:=_inv.grams_of(item)
		mass="%d 克" % grams
		if note=="" and _held!="" and _hit()!="" and (_valid_drop or _exchange!=""):
			var diff:=int(item.loc!="bag" and _hit()=="bag")-int(item.loc=="bag" and _hit()!="bag")
			if _exchange!="": grams-=_inv.grams_of(_inv.items[_exchange])
			if diff:
				var before:=_inv.weight()
				var after:=before+diff*grams
				note="%d → %d 克" % [before,after]
		if note=="":
			if item.get("order","")!="":
				var reserved: Dictionary=_session.market.orders.get(item.order,{}) if _session else {}
				note=("%s　第 %d 日交" % [reserved.name,reserved.due]) if not reserved.is_empty() else "已预留"
			elif item.home!="": note="待撤离"
			elif _session and _session.trade.held_for(focus)!="": note="留给"+_session.trade.held_for(focus)
			else: note="%d 分" % item.q
	# 图和格子在两种字号下都不移动。大字多出的两行借用右下竖排动作左面的空白。
	var box:=Rect2(916,626,628,218 if _large else 124)
	var x:=box.position.x+24
	var width:=328 if _large else 577
	var ink:=ERROR if alert else FAINT
	var indent:=13 if alert else 0
	T.carbon(self,box,.99 if _dark else .91)
	if _large and not item.is_empty():
		_rule(Vector2(1281,648),Vector2(1281,821),T.RULE)
	if name_id!="":
		draw_string(T.story(),Vector2(x,674 if _large else 672),name_id,0,width,T.px(24),PAPER)
		if _large:
			_text(x,721,mass,20,FAINT,width)
		else:
			_text(x,672,mass,20,FAINT,width,HORIZONTAL_ALIGNMENT_RIGHT)
		_rule(Vector2(x,738 if _large else 690),Vector2(x+width,738 if _large else 690),T.RULE)
	var baseline:=777 if _large else 724
	if item.is_empty(): baseline=709 if _large else 693
	if alert: _rule(Vector2(x,baseline-T.px(21)),Vector2(x,baseline+5),ERROR,3)
	draw_multiline_string(_font,Vector2(x+indent,baseline),note,0,width-indent,T.px(21),-1,ink)
