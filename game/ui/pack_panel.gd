extends Control

signal closed
signal changed
signal inspect_requested(id: String)
signal message(text: String)
signal hardware(cue: String)

const Equipment=preload("res://pack/field_gear.gd")
const Landed=preload("res://shop/landed_goods.gd")
const Charcoal=preload("res://ui/charcoal.gd")
const ReturnLoad=preload("res://pack/return_load.gd")
const Craft=preload("res://shop/handcraft.gd")
const ReturnFilter=preload("res://shop/return_filter.gd")
const Growth=preload("res://shop/growth.gd")
const WeaponBench=preload("res://ui/weapon_bench.gd")
const Inventory = preload("res://pack/inventory.gd")
const Grid = preload("res://pack/grid.gd")
const StockGrid = preload("res://ui/stock_grid.gd")
const Icons = preload("res://ui/icons.gd")
const ItemText = preload("res://ui/item_text.gd")
const ItemView = preload("res://ui/item_view.gd")
const Prices = preload("res://shop/street_prices.gd")
const FindOrder = preload("res://shop/find_order.gd")
const Consumables = preload("res://pack/consumables.gd")
const ConsumptionDialog = preload("res://ui/consumption_dialog.gd")
const T = preload("res://ui/theme.gd")
const KeyMap=preload("res://ui/keymap.gd")
const LootCrate = preload("res://ui/loot_crate.gd")
const CaseSearch=preload("res://raid/case_search.gd")
const Dial=preload("res://ui/filter_dial.gd")
var _dial:Dial
var search:CaseSearch
const Places = preload("res://world/locations.gd")
var _crate: LootCrate

const INK := T.INK
const PAPER := T.PAPER
const FAINT := T.SOFT
const VALID := T.FOCUS
const ERROR := T.RUST
const NAMES := {
	"opening_box": "旧食堂木箱",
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
const CELL := StockGrid.CELL # 52 / 78 / 104 physical pixels at 720p / 1080p / 1440p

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
var _surface: StyleBoxFlat
var _grids := {}
var _windows:Dictionary={}
var _layers:Array=[]
var _moving:=""
var _before_motion:={}
var _swap_armed:=false
var _resize:=Vector2.ZERO
var _initial_scale:=1.
var _grasp:=Vector2.ZERO
var _last_window:=Rect2()
var _scene_key:=""
var _counter_access:=false
var _slot_rects:Dictionary={}
var _menu:Array=[]
var _menu_origin:=Vector2.ZERO
var _target:=""
var _menu_source:=""
var _stash:={}
var _replacement:={}
const STASH_NOTE:="这里的东西会定期被清走，你放进去的也一样。"
const STASH_RISK:="这件只有一份，清走就再也找不回来了。"
const STASH_WIDTH:=680.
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
var _consumption:ConsumptionDialog
var _study:ItemView
var _study_piece:Dictionary={}
var _study_area:=Rect2()
var _pour_source:Dictionary={}
var _grip := Vector2i.ZERO
var _rot := 0
var _manual_turn:=false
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
	if _dial: _dial.hide()
	_crate = null
	search=null
	accessibility_name=""
	_inv = inv
	_page = 0
	_loc = loc
	_heading = heading
	_font = font
	var host:=get_parent()
	if host and "large_type" in host: _large=host.large_type
	if host and "deep_ink" in host: _dark=host.deep_ink
	if host and "show_keys" in host: _keys=host.show_keys
	_surface=StockGrid.surface(_dark)
	size = Vector2(1600, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	if is_visible_in_tree(): grab_focus()
	_grids.clear()
	_windows.clear()
	_layers.clear()
	_before_motion.clear()
	_moving=""
	_scene_key=""
	if loc != "bag":
		_set_grid(loc, 81 if loc=="store" else 109)
	_set_grid("bag",978)
	if loc=="bag": _set_grid("gear",204)
	_layout_windows()
	var area: Rect2 = _grids[loc].area
	if loc != "bag" and area.has_area():
		_inner.position=Vector2(area.position.x,area.end.y+8)
		_take.position = Vector2(area.end.x - _take.size.x,area.end.y+8)
	if not get_viewport().size_changed.is_connected(queue_redraw):
		get_viewport().size_changed.connect(queue_redraw)
	_clear()
	_position_inspect("")


func connect_actions(session, dispatch: Callable) -> void:
	_session = session
	if session.away() and not Inventory.Field.ground(_loc) and (Inventory.Field.is_box(_loc) or _loc in ["opening_box","freight"]):
		_new_crate()
		if _crate.style=="hanging_net": _crate.stocked=not _inv.list_at(_loc).is_empty()
	if _crate or Inventory.Field.ground(_loc):
		var probe:=CaseSearch.new()
		if probe.begin(session,_loc,_crate.kind if _crate else ""):
			search=probe
			_sync_dial()
	_dispatch = dispatch
	_snap=_inv.window_layout.get("snap",true)!=false
	_scene_key=("%s/%s" % [str(session.harbor.area) if session.away() else str(session.level),_loc])
	_counter_access=not session.away() and session.level==1 and session.feet.x<=820
	var room:=_scene_key.get_slice("/",0)
	# Start the two manipulable surfaces adjacent. Per-room positions take priority.
	if _loc=="bag" and not _gear_access():
		_windows.erase("gear")
		_layers.erase("gear")
		var bag:Dictionary=_windows.bag
		bag.origin=(Vector2(800,405)-bag.rect.size*.5).floor()
		bag.base=bag.origin
	elif session.flow.modern:
		var neighbor:String="gear" if _loc=="bag" else _loc
		var left:Dictionary=_windows[neighbor]
		var right:Dictionary=_windows.bag
		var total:float=left.rect.size.x+right.rect.size.x+58.
		if total<1536.:
			var y:=maxf(62.,405.-maxf(left.rect.size.y,right.rect.size.y)*.5)
			left.origin=Vector2(floorf((1600.-total)*.5),floorf(y))
			right.origin=left.origin+Vector2(left.rect.size.x+58.,0)
			left.base=left.origin
			right.base=right.origin
	if _loc!="bag" and _gear_access() and _inv.window_layout.has(room+"/pins/gear"): _set_grid("gear",204)
	var placed:={}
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
			if win.open: placed[key]=true
	_windows[_loc].open=true
	if _windows.has("gear"):
		if _windows.gear.pin and not _windows.bag.pin: _windows.bag.scale=_windows.gear.scale
		else: _windows.gear.scale=_windows.bag.scale
	_layers.erase(_loc)
	_layers.append(_loc)
	_layout_windows()
	if session.flow.modern and not placed.is_empty(): _place_new_windows(placed)
	if _loc=="bag" and _selected=="" and not _inv.list_at("bag").is_empty():
		_selected = _inv.list_at("bag")[0].id
		for piece in _inv.list_at("bag"):
			if _inv.fresh_factor(piece)==0: continue
			if session.body.thirsty() and piece.get("ml",0)>0:
				_selected=piece.id
				break
			if session.body.hungry() and Consumables.FOOD.has(piece.kind): _selected=piece.id
	if _loc=="shelf" and session.flow.stage=="setup":
		for piece in _inv.list_at("bag"):
			if not session.flow.opening_product(piece): continue
			_selected=piece.id
			if piece.kind=="beef": break
	if _loc=="kitchen" and session.flow.stage=="trading":
		_selected=_first_provision()
	_position_inspect(_focus_id())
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
	_inv.window_layout["snap"]=_snap
	for key in _layers:
		var w:Dictionary=_windows[key]
		var saved:=[w.origin.x,w.origin.y,w.scale,w.pin,w.open]
		_inv.window_layout[_scene_key+"/"+key]=saved
		var pin:=_scene_key.get_slice("/",0)+"/pins/"+str(key)
		if w.pin and w.open: _inv.window_layout[pin]=saved
		else: _inv.window_layout.erase(pin)


# A pinned bag or gear window may be at a different size from a cabinet's
# default layout. Only relocate the windows without a saved position.
func _place_new_windows(placed:Dictionary) -> void:
	for key in _layers:
		if placed.has(key) or not _windows[key].open: continue
		var w:Dictionary=_windows[key]
		var rect:Rect2=w.rect
		var xs:=[rect.position.x,12.,1588.-rect.size.x]
		var ys:=[rect.position.y,22.,749.-rect.size.y]
		for other in placed:
			var occupied:Rect2=_windows[other].rect
			xs.append_array([occupied.end.x+10.,occupied.position.x-rect.size.x-10.])
			ys.append_array([occupied.end.y+10.,occupied.position.y-rect.size.y-10.])
		var best:=INF
		for x in xs:
			for y in ys:
				var candidate:=Vector2(x,y)
				if x<12. or y<22. or x+rect.size.x>1588. or y+rect.size.y>749.: continue
				var score:=candidate.distance_to(rect.position)
				if key=="bag" and placed.has("gear") and not placed.has(_loc):
					score+=absf(x+rect.size.x-1588.)*2.
				for other in placed:
					var overlap:=Rect2(candidate,rect.size).intersection(_windows[other].rect)
					score+=overlap.get_area()
					if _windows[other].pin and overlap.has_area(): score+=500000.
					if overlap.intersects(_windows[other].close): score+=200000.
				if score<best:
					best=score
					w.origin=candidate
		_layout_windows()
		placed[key]=true


func _layout_windows() -> void:
	for key in _layers:
		var win:Dictionary=_windows[key]
		var dims:=_display_size("bag" if key=="gear" else key)
		var limit:=mini(117,mini(floori(1510./maxi(1,dims.x)),floori(588./maxi(1,dims.y))))
		win.scale=clampf(win.scale,.6,limit/float(CELL))
		var step:=clampi(roundi(CELL*win.scale),39,limit)
		var extent:=Vector2(dims*step)
		var span:=Vector2(maxf(408,extent.x+40),maxf(384 if key in ["gear","bag"] else 230,extent.y+138))
		# 柜名、切换处和图钉各自留位。捡完最后一件散落物也不移动格子。
		var switch_width:=0.
		var page_start:=0.
		var page_width:=0.
		if _inv.is_bin(key):
			var name_width:=T.display().get_string_size(_inv.bin_name(key),0,-1,T.px(23)).x
			span.x=maxf(span.x,33+name_width+12+111)
		elif key=="store" and _inv.store_pages>1:
			# 用末页预留位数，翻页不会挪动箭头。最小缩放下仍与图钉各占自己的热区。
			page_start=33+T.display().get_string_size(NAMES.store,0,-1,T.px(23)).x+12
			var pages:="%d / %d"%[_inv.store_pages,_inv.store_pages]
			page_width=maxf(86,_font.get_string_size(pages,0,-1,T.px(20)).x+14)
			span.x=maxf(span.x,page_start+2*60+page_width+111)
		elif key==_loc and (Inventory.Field.is_box(key) or key=="freight"):
			var title:=_container_title(key,NAMES.get(key,"箱边散落物"))
			var room:=Inventory.Field.room(key)
			var other:="补给船" if key=="freight" else "散落物"
			if Inventory.Field.ground(key): other=_container_title(room,NAMES.get(room,"箱边散落物"))
			switch_width=_font.get_string_size(other,0,-1,T.px(T.ACTION)).x+26
			var title_width:=T.display().get_string_size(title,0,-1,T.px(23)).x
			span.x=maxf(span.x,33+title_width+16+switch_width+111)
		win.origin=win.origin.clamp(Vector2(12,22),Vector2(1588,749)-span)
		win.rect=Rect2(win.origin,span)
		win.close=Rect2(win.origin+Vector2(span.x-60,12),Vector2(43,43))
		win.pin_rect=Rect2(win.close.position-Vector2(47,0),Vector2(43,43))
		if key!="gear":
			var area:=Rect2(win.origin+Vector2(floorf((span.x-extent.x)*.5),64),extent)
			_grids[key]={"area":area,"step":step}
			if key!="bag":
				_manifest=Rect2(win.origin+Vector2(span.x-111-switch_width,6),Vector2(switch_width,54))
				if page_width>0:
					_prev=Rect2(win.origin+Vector2(page_start,4),Vector2(60,54))
					_next=Rect2(_prev.position+Vector2(_prev.size.x+page_width,0),_prev.size)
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
		# Minimum window padding is unrelated to the cell size. Use the actual
		# change at the grip, including for a bag already at its minimum size.
		var ratio:=clampf(_initial_scale+delta.dot(_resize)/float(CELL*maxi(1,dims.x+dims.y)),.6,1.8)
		win.origin=_last_window.position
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
		if event is InputEventMouseMotion: _move_window()
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			cancel_move()
		elif event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			_move_window()
			_moving=""
			_before_motion.clear()
			_remember()
		return true
	if _held!="" or not event is InputEventMouseButton or not event.pressed: return false
	for tab in _tabs:
		if _tabs[tab].has_point(_pointer):
			_windows[tab].open=true
			if tab==_loc and _crate:
				if _crate.manual: _new_crate()
				else: _crate.phase=1. if T.reduced else 0.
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
	var corner:=(p.x<17 or p.x>r.size.x-17) and (p.y<17 or p.y>r.size.y-17)
	if not corner and win.close.has_point(_pointer):
		if key==_loc: retire_crate()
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
	if not corner:
		if p.y>58: return false
		if key=="store" and _inv.store_pages>1 and (_prev.has_point(_pointer) or _next.has_point(_pointer)): return false
		if key==_loc and _other_hold()!="" and _manifest.has_point(_pointer): return false
		if event.double_click:
			win.origin=win.base
			win.scale=1.
			if _windows.has("gear") and key in ["bag","gear"]:
				_windows.gear.scale=1.
				_windows.bag.scale=1.
			if event.shift_pressed: _snap=not _snap
			_layout_windows()
			_remember()
			return true
	_resize=(p-r.size*.5).sign() if corner else Vector2.ZERO
	_before_motion=_windows.duplicate(true)
	_initial_scale=win.scale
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
	if _held!="" or not _session or not _dispatch.is_valid() or not _windows[_loc].open: return false
	if _session.harbor.TrailRun.Bottom.eligible(_loc):
		if not search or not _crate or _crate.phase<1. or _crate.pulling or search.current(_inv)!="": return false
	return _session.case_available(_loc)

func _other_hold() -> String:
	if _loc=="freight": return "shipment"
	if Inventory.Field.ground(_loc):
		if Inventory.Field.room(_loc)=="shipment" and not _inv.list_at("freight").is_empty(): return "freight"
		return Inventory.Field.room(_loc)
	if Inventory.Field.is_box(_loc) and not _inv.list_at("ground_"+_loc).is_empty(): return "ground_"+_loc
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


func _new_crate() -> void:
	_crate = LootCrate.new(_loc,_session.lit())
	if _crate.manual: _crate.hardware.connect(hardware.emit)

func _at_lid() -> bool:
	return _crate and _crate.manual and _crate.phase<1. and _windows[_loc].open

func retire_crate() -> void:
	if not _crate or T.reduced or not _windows[_loc].open or not _session.away(): return
	var panel := get_parent()
	if not panel or not panel.get_parent() is CanvasLayer: return
	var closing := LootCrate.Closing.new()
	if _crate.style=="hanging_net": _crate.stocked=not _inv.list_at(_loc).is_empty()
	closing.shell = _crate
	closing.box = _crate.face(_windows[_loc].rect)
	closing.area = _lid_grid(closing.box).area if _at_lid() else _grids[_loc].area
	panel.get_parent().add_child(closing)
	panel.get_parent().move_child(closing,panel.get_index())
	_new_crate()

func in_container() -> bool:
	return search!=null and _windows[_loc].open and is_visible_in_tree()

func relight()->void:
	if _crate: _crate.lit=_session.lit()
	queue_redraw()

func _sync_dial()->void:
	if not _dial:
		_dial=Dial.new()
		add_child(_dial)
	if not in_container():
		_dial.hide()
		return
	_dial.sync(_session.run,true)
	_dial.position=Vector2(800,42)-_dial.size*.5

func search_step(delta:float,quiet:bool) -> bool:
	_sync_dial()
	var animate:bool=search.highlight>0. or search.current(_inv)!=""
	var found:=search.advance(_session,delta,quiet)
	var status:="翻找中，" if search.current(_inv)!="" else ""
	var line:=status+"滤罐 "+Dial.value(_session.run.remaining)
	if search.highlight>0. and _inv.items.has(search.latest):
		var item:Dictionary=_inv.items[search.latest]
		if item.loc==_loc: line+="，找到"+CaseSearch.Grade.name_of(item)+_inv.info(item.kind).name
	if _has_case() and _loc not in _session.CASES: line+="，箱底有铅封。"+KeyMap.label(KEY_C)+" 查看锁眼。"
	if animate or line!=accessibility_name: queue_redraw()
	if line!=accessibility_name: accessibility_name=line
	return found

func _process(delta: float) -> void:
	if search and (not _dial or _dial.visible!=in_container()): _sync_dial()
	if _study_area.has_area(): _show_study()
	if _crate and _windows[_loc].open and _crate.advance(delta,_session.lit()):
		queue_redraw()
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
	if _crate and _crate.pulling:
		_crate.interrupt()
		queue_redraw()
	if is_instance_valid(_consumption): _consumption.cancel()
	_pour_source={}
	_replacement.clear()
	_stash.clear()
	if _moving!="" and not _before_motion.is_empty():
		_windows=_before_motion
		_before_motion={}
		_layout_windows()
		queue_redraw()
	_moving=""
	_menu.clear()
	if _boxing:
		_batch=_base_selection.duplicate()
		_selected=_batch.front() if _batch else ""
		_boxing=false
		queue_redraw()
	if _held.is_empty(): return
	var id := _held
	_clear()
	if _inv.items.has(id) and _grids.has(_inv.items[id].loc):
		_selected=id
		_center_on(id)


func _clear() -> void:
	_menu_source=""
	_stash.clear()
	_replacement.clear()
	_pour_source={}
	_selected = ""
	_held = ""
	_menu.clear()
	_batch.clear()
	_hover_id=""
	_boxing=false
	_exchange=""
	_swap_armed=false
	_grip = Vector2i.ZERO
	_rot = 0
	_manual_turn=false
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
	var id:String=_inv.occupied(loc).get(_cell(loc), "")
	return "" if _inv.field.concealed(id) else id


func _focus_id() -> String:
	if _held != "": return _held
	if _inv.items.has(_selected) and not _inv.field.concealed(_selected) and _grids.has(_inv.items[_selected].loc) and _windows[_inv.items[_selected].loc].open: return _selected
	return _hover()


func _compact_actions() -> bool:
	for win in _windows.values():
		if win.open and win.rect.intersects(Rect2(911,620,635,139)): return true
	return false


func _tab_caption(key:String) -> String:
	if _inv.is_bin(key): return _inv.bin_name(key).left(3)
	var caption:String={"gear":"装备","store":"仓库","counterfeit":"样品柜","barter":"寄存柜","relay":"工具柜","vault":"酒柜"}.get(key,NAMES.get(key,""))
	return _container_title(key,caption)


# Input can arrive before the first draw, including when large type changes.
# Reserve a slot for each folded container before positioning the actions.
func _position_inspect(id:String) -> void:
	var row:=805 if _compact_actions() else 766
	var folded:=_windows.values().any(func(win):return not win.open)
	_close=Rect2(1394,row,142,54) if folded else Rect2(1363,row,173,54)
	var edge:=_close.position.x
	_tabs.clear()
	for key in _layers:
		if not _windows[key].open:
			var width:=maxf(100.,_font.get_string_size(_tab_caption(key),0,-1,T.px(T.BODY)).x+26)
			edge-=width
			_tabs[key]=Rect2(edge,row,width,54)
	_inspect=Rect2()
	if id!="" and not _early() and _held=="" and not _boxing and _batch.size()<=1 and _menu.is_empty() and _pour_source.is_empty() and not is_instance_valid(_consumption):
		var width:=127 if folded else 174
		_inspect=Rect2(edge-width-4,row,width,54)
		edge=_inspect.position.x
	var start:=minf(919.,edge-164)
	_use=Rect2(start,row,minf(260,edge-start-4),54)
	if _early() and _primary(id)=="display":
		var bag:Rect2=_windows.bag.rect
		var button:=Rect2(bag.end-Vector2(171,65),Vector2(159,58))
		for key in _layers.slice(_layers.find("bag")+1):
			if _windows[key].open and button.intersects(_windows[key].rect): return
		_use=button


func _cabinet_access() -> bool:
	if _session and _session.flow.modern and _loc in ["shelf","kitchen","store"]:
		if _session.away() or _scene_key.get_slice("/",0)!=str(_session.level): return false
		if _session.flow.stage=="trading":
			if _loc=="shelf": return _session.level==1 and _session.feet.x<=820
			if _loc=="kitchen":
				if _session.level!=1 or _session.flow.report or _session.ending: return false
				# 柜旁按 E 打开与前场点击打开各自复核原来的活动范围。
				if _counter_access: return _session.feet.x<=820
				return absf(_session.feet.x-Places.SHOP.kitchen[0])<=47
			if _loc=="store": return _inv.can_restock(_session,"store")
	if not _loc.begins_with("unit_"): return true
	if _session==null or not _inv.is_bin(_loc) or _session.away(): return false
	if _scene_key.get_slice("/",0)!=str(_session.level): return false
	return _session.facilities.near(_session,_loc) or _session.facilities.remote(_session,_loc)


func _can_quick(id: String) -> bool:
	if _inv.field.concealed(id): return false
	if _loc=="bag" or _held!="" or not _inv.items.has(id): return false
	if not _windows[_loc].open or not _windows.bag.open or not _cabinet_access(): return false
	var item: Dictionary=_inv.items[id]
	return item.loc!="bag" or _inv.is_owned_location(_loc) or item.home==_loc or _inv.field.can_stash(item.loc,_loc)


func _verb(id: String) -> String:
	if _inv.field.concealed(id): return ""
	if _held!="" or not _session or not _dispatch.is_valid(): return ""
	var item: Dictionary = _inv.items.get(id,{})
	if item.get("loc")!="bag" or (not _session.flow.modern and item.get("order","")!=""): return ""
	match item.kind:
		"flashlight","lamp_oil": return "light"
		"echo": return "echo"
	return ""


func _activate(id: String) -> void:
	var op := _verb(id)
	if op=="": return
	if not (op=="light" and in_container()): _selected = id
	if op=="light" and _session.carried_light()!=id: op+="/"+id
	_dispatch.call(op)
	queue_redraw()


func _primary(id:String) -> String:
	if _held!="" or _boxing or not _menu.is_empty() or not _pour_source.is_empty() or is_instance_valid(_consumption): return ""
	if not _inv.items.has(id): return ""
	var verb:=_verb(id)
	if verb!="": return verb
	var item:Dictionary=_inv.items[id]
	if _can_return(item): return "put_back"
	if _loc!="bag":
		if _loc=="opening_box" or not _can_quick(id): return ""
		if _loc=="shelf" and _early() and item.loc=="bag":
			return "display" if _session.flow.opening_product(item) else ""
		return "take" if item.loc!="bag" else "move"
	if not _can_use(item) or _inv.fresh_factor(item)==0: return ""
	if item.kind==ReturnFilter.KIND and _session.flow.stage=="trading" and not _session.away() and _batch.size()<=1: return "filter"
	if Consumables.FOOD.has(item.kind): return "eat"
	if item.get("ml",0)>0:
		if item.liquid=="water" and item.proof==0:
			for other in _inv.items.values():
				if other.get("battery",{}).get("charge",0)>0 and _can_use(other): return "test"
		return "drink"
	if Consumables.TESTERS.has(item.kind) and item.get("battery",{}).get("charge",0)==0:
		if _has_spare_cell(): return "cell"
	if item.kind=="test_cell" and item.charge>0 and _empty_tester(): return "fit_cell"
	return ""


func _press_primary(id:String) -> void:
	var op:=_primary(id)
	if op in ["move","take","display"]: _quick(id)
	elif op=="put_back": _put_back(id)
	elif op in ["light","echo"]: _activate(id)
	elif op=="filter": _toggle_filter(_inv.items[id])
	elif op=="fit_cell": _use_item("cell",_empty_tester(),id)
	elif op!="": _use_item(op,_inv.items[id])


func _cycle(direction: int) -> void:
	_pinned=false
	# One stop per item, ordered by grid, row and column even for L shapes.
	var ids: Array[String] = []
	for loc: String in _grids:
		if not _windows[loc].open: continue
		var items := _inv.list_at(loc)
		items.sort_custom(func(a, b): return a.y < b.y if a.y != b.y else a.x < b.x)
		for item in items:
			if not _inv.field.concealed(item.id): ids.append(item.id)
	if ids.is_empty(): return
	var index := ids.find(_focus_id())
	if index < 0: index = -1 if direction > 0 else 0
	_selected = ids[wrapi(index + direction, 0, ids.size())]
	_center_on(_selected)
	_hover_id=_selected
	_hover_time=.15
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
	if dest=="": return
	var cell := _cell(dest) - _offset(dest) + delta
	if _loc != "bag" and _windows.bag.open and _windows[_loc].open and _display_size(_loc).x > 0:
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
	if _early(): return
	var id := _focus_id()
	if not _inv.items.has(id) or not _grids.has(_inv.items[id].loc): return
	# Picking up and rotating are previews. Discard both before the close-up,
	# without committing a move or changing the return slot.
	_clear()
	_selected = id
	inspect_requested.emit(id)


func _pick(id: String) -> void:
	if _inv.field.concealed(id): return
	var item: Dictionary = _inv.items[id]
	_pinned=false
	_manual_turn=false
	_held = id
	_rot = Grid.orientation(item)
	if _hover() == id:
		_grip = _cell(item.loc) - Vector2i(item.x, item.y)
	else:
		_center_on(id)
		_grip = Grid.cells(_inv.info(item.kind).shape, _rot)[0]
	_hint = ""


func _placement_error(dest: String, pos: Vector2i, turn:=-1) -> String:
	if dest == "store" and pos.y < _offset(dest).y:
		return "这一页放不下，往里挪或翻页。"
	return _inv.placement_error(_held, dest, pos.x, pos.y, _rot if turn<0 else turn)


## 预览和松手都从原握点解算。鼠标离开狭缝时，物件自动恢复手里的朝向。
func _placement(dest:String)->Dictionary:
	var cursor:=_cell(dest)
	var pos:=cursor-_grip
	var plan:={"anchor":pos,"rot":_rot,"error":""}
	if (dest==_loc or _inv.items[_held].loc==_loc) and not _cabinet_access():
		plan.error="走近些，再把柜门打开。"
		return plan
	plan.error=_placement_error(dest,pos)
	if plan.error=="" or not (_drag or _pinned): return plan
	var taken:=_inv.occupied(dest,_held,true)
	var area:=Rect2i(_offset(dest),_display_size(dest))
	if dest=="bag" and _inv.extra_slots:
		for x in range(_inv.extra_slots,area.size.x): taken[Vector2i(x,area.end.y-1)]=""
	var shape:String=_inv.info(_inv.items[_held].kind).shape
	var hit:=Grid.fit_at_pointer(area,taken,shape,_rot,_grip,cursor,_manual_turn)
	if hit.z<0: return plan
	pos=Vector2i(hit.x,hit.y)
	if _placement_error(dest,pos,hit.z)=="": return {"anchor":pos,"rot":hit.z,"error":""}
	return plan


## Store a proposal, never remove the original until the user chooses to leave it.
func _confirm_stash(ids:Array,dest:String,op:String,args:Array) -> bool:
	if not _inv.field.can_stash("bag",dest) or _inv.field.warned: return false
	var samples:={}
	var unique:=""
	for uid in ids:
		var item:Dictionary=_inv.items.get(uid,{})
		if item.is_empty(): return false
		samples[uid]=item.duplicate(true)
		if item.loc=="bag" and Inventory.Field.original(item.kind)!="": unique=uid
	if unique=="": return false
	_clear()
	_target=unique
	_stash={"samples":samples,"dest":dest,"op":op,"args":args.duplicate(),"day":_inv.field.departed}
	_menu=[["cancel","拿回来"],["leave","仍然放下"]]
	_menu_origin=Vector2(690,450)
	_pointer=_menu_origin+Vector2(44,22)
	queue_redraw()
	return true


func _leave_stash() -> void:
	var plan:=_stash.duplicate(true)
	_clear()
	if plan.is_empty() or _loc!=plan.dest or _inv.field.departed!=plan.day: return
	for id in plan.samples:
		if _inv.items.get(id,{})!=plan.samples[id]:
			_notice("包里的东西动过了，再挑一次。",true)
			return
	var reason:=""
	if plan.op=="batch":
		var result:=_inv.transfer(plan.samples.keys(),_loc)
		if result.remaining: reason="剩 %d 件  %s"%[result.remaining,result.reason]
	else:
		reason=_inv.callv(plan.op,plan.args)
	for id in plan.samples:
		if plan.samples[id].loc=="bag" and _inv.items[id].loc==_loc and Inventory.Field.original(plan.samples[id].kind)!="":
			_inv.field.warned=true
			_inv.field.advised=true
	if reason!="": _notice(reason,true)
	changed.emit()


func _stash_note(placed:bool) -> void:
	if not placed or _inv.field.advised: return
	_inv.field.advised=true
	_notice(STASH_NOTE)
	_duration=5.


func _drop(exchange := false) -> void:
	if not _inv.items.has(_held):
		cancel_move()
		return
	var dest := _hit()
	if (dest==_loc or _inv.items.get(_held,{}).get("loc","")==_loc) and not _cabinet_access():
		cancel_move()
		_notice("走近些，再把柜门打开。",true)
		return
	if dest.is_empty():
		cancel_move()
		return
	var other := _hover()
	var id := _held
	var reason := ""
	var stash:=_inv.field.can_stash(_inv.items[id].loc,dest)
	if not exchange and other!="" and other!=id and _can_use(_inv.items[id]) and _can_use(_inv.items[other]):
		var src:Dictionary=_inv.items[id]
		var dest_item:Dictionary=_inv.items[other]
		if src.get("ml",0)>0 and dest_item.has("ml"):
			_clear()
			_select_pour(src,other)
			return
		if src.get("liquid","")=="water" and Consumables.TESTERS.has(dest_item.kind):
			_clear()
			_use_item("test",src,other)
			return
		if src.kind=="test_cell" and Consumables.TESTERS.has(dest_item.kind):
			_clear()
			_use_item("cell",dest_item,id)
			return
	if not exchange and other!="" and other!=id and _inv.merge_stack(id,other,false)=="":
		reason=_inv.merge_stack(id,other)
	elif exchange and other != "" and other != id:
		stash=stash or _inv.field.can_stash(_inv.items[other].loc,_inv.items[id].loc)
		if stash and _inv.swap(id,other,_rot,false)=="" and _confirm_stash([id,other],_loc,"swap",[id,other,_rot]): return
		reason = _inv.swap(id,other,_rot)
	else:
		var plan:=_placement(dest)
		var pos:Vector2i=plan.anchor
		reason=plan.error
		if reason=="" and stash and _confirm_stash([id],dest,"move",[id,dest,pos.x,pos.y,plan.rot]): return
		if reason.is_empty(): reason = _inv.move(id, dest, pos.x, pos.y, plan.rot)
	_clear()
	if reason.is_empty():
		_selected=id
		_stash_note(stash)
		changed.emit()
	else:
		_selected = id
		_center_on(id)
		_notice(reason, true)


func _can_return(item:Dictionary) -> bool:
	return _batch.size()<=1 and _windows.bag.open and _windows[_loc].open and ReturnLoad.can_return(_session,item,_loc)

func _put_back(id:String) -> void:
	if not _inv.items.has(id) or not _windows.bag.open or not _windows[_loc].open: return
	var name:=Landed.title(_inv.items[id],_inv.info(_inv.items[id].kind).name)
	var reason:=ReturnLoad.put_back(_session,id,_loc)
	_clear()
	if reason!="":
		_notice(reason,true)
		return
	_notice(name+"已放回原处。")
	changed.emit()

func _quick(id: String) -> void:
	_pinned=false
	if _held=="" and _inv.items.has(id) and _can_return(_inv.items[id]):
		_put_back(id)
		return
	if not _can_quick(id): return
	var item: Dictionary = _inv.items[id]
	var dest := _loc if item.loc == "bag" else "bag"
	if _confirm_stash([id],dest,"move",[id,dest]): return
	var source := Vector2(item.x,item.y)
	var reason := _inv.move(id, dest)
	if reason.is_empty():
		if _crate and dest=="bag": _crate.collected(id,source,_grids[_loc])
		_selected = id
		if dest == "store":
			_page = int(_inv.items[id].y) >> 3
		_hint = ""
		_stash_note(_inv.field.can_stash("bag",dest))
		# Keyboard transfers have no mouse motion to repaint either grid.
		_hover_id=""
		_hover_time=0.
		queue_redraw()
		changed.emit()
	else:
		_notice(reason, true)


func _can_take_all() -> bool:
	if _crate and _crate.sealed(): return false
	return _loc!="bag" and _held=="" and _windows[_loc].open and _windows.bag.open and _cabinet_access() and not _page_items().is_empty()


# 夜探只试装已摸清的这一批。全取逐件落格，框选移动允许叠放，沿用各自的规则。
# 试装只改副本，不挪动实物、写回程位置或触发收货动画。
func _field_batch_error(ids:Array,merge:bool) -> String:
	if ids.size()<2 or (not _inv.field.departed and (not _session or not _session.away())): return ""
	var grams:=_inv.weight()
	for id in ids:
		var item:Dictionary=_inv.items.get(id,{})
		if item.get("loc")!=_loc or _inv.field.concealed(id): return "这批货变了，再挑一次。"
		grams+=_inv.grams_of(item)
	if grams>_inv.limit(): return "背包超出 %d 克，挑几件拿。"%(grams-_inv.limit())
	var trial:=Inventory.new()
	if not trial.restore(_inv.dump()): return "这批货没动，先单拿一件。"
	var error:=""
	if merge:
		error=trial.transfer(ids,"bag").reason
	else:
		for id in ids:
			error=trial.move(id,"bag")
			if error!="": break
	if error=="背包空间不足": return "背包空格不够，挑几件拿。"
	return error


func _take_all() -> void:
	if not _can_take_all(): return
	var stock := _page_items()
	var blocked:=_field_batch_error(stock.map(func(item): return item.id),false)
	if blocked!="":
		_notice(blocked,true)
		return
	_clear()
	var moved := 0
	var reason := ""
	for item: Dictionary in stock:
		var source := Vector2(item.x,item.y)
		var error := _inv.move(item.id, "bag")
		if error.is_empty():
			if _crate: _crate.collected(item.id,source,_grids[_loc])
			moved += 1
		elif reason.is_empty():
			reason = error
	if moved > 0:
		queue_redraw()
		changed.emit()
	if not reason.is_empty():
		_notice("剩 %d 件  ·  %s" % [stock.size() - moved, reason], true)


func _page_items() -> Array:
	var stock := _inv.list_at(_loc)
	if search: return stock.filter(func(item): return not _inv.field.concealed(item.id))
	if _loc == "store":
		return stock.filter(func(item): return int(item.y) >> 3 == _page)
	return stock


func _take_preview_pose() -> void:
	if not _manual_turn and _drag and _hit()!="":
		var dest:=_hit()
		var plan:=_placement(dest)
		if plan.error=="":
			_rot=plan.rot
			_grip=_cell(dest)-plan.anchor
	_manual_turn=true


func _rotate_grip(turns:int) -> void:
	if _held=="": return
	_take_preview_pose()
	var shape:String=_inv.info(_inv.items[_held].kind).shape
	for i in posmod(turns,4):
		_grip=Grid.rotate_grip(shape,_rot,_grip)
		_rot=Grid.rotate(_rot)
	queue_redraw()


func _mirror_grip(vertical:bool) -> void:
	if _held=="": return
	_take_preview_pose()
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
	var key:=KeyMap.resolve(event.keycode)
	if _at_lid() and _crate.sealed():
		if key in [KEY_ESCAPE,KEY_TAB,KEY_B]:
			if not _crate.pulling: return
			cancel_move()
		elif key in [KEY_E,KEY_ENTER,KEY_KP_ENTER] and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			_crate.engage()
			queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if key==KEY_C and _crate and _crate.phase<1. and _session.harbor.TrailRun.Bottom.eligible(_loc):
		get_viewport().set_input_as_handled()
		return
	if _crate and key not in [KEY_ESCAPE,KEY_TAB,KEY_B]:
		_crate.interrupt()
		queue_redraw()
	if _moving!="" or _boxing:
		if key in [KEY_ESCAPE,KEY_TAB,KEY_B]: cancel_move()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_consumption):
		if KeyMap.resolve(event.keycode) in [KEY_ESCAPE,KEY_TAB,KEY_B]:
			get_viewport().set_input_as_handled()
			_consumption.cancel()
		return
	if not _pour_source.is_empty():
		if KeyMap.resolve(event.keycode) in [KEY_ESCAPE,KEY_TAB,KEY_B]: _clear()
		elif event.keycode in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]:
			_cycle(1 if event.keycode in [KEY_RIGHT,KEY_DOWN] else -1)
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] and _focus_id()!="":
			var source:=_pour_source
			var id:=_focus_id()
			_clear()
			_select_pour(source,id)
		get_viewport().set_input_as_handled()
		return
	if key in [KEY_TAB,KEY_B]: return
	if key==KEY_ESCAPE and _held!="" and _menu.is_empty():
		cancel_move()
		get_viewport().set_input_as_handled()
		return
	if event.is_command_or_control_pressed():
		if event.keycode==KEY_A and _held=="" and _menu.is_empty():
			var source:=_window_at()
			if source=="":
				for i in range(_layers.size()-1,-1,-1):
					if _windows[_layers[i]].open:
						source=_layers[i]
						break
			if not _grids.has(source) or (source!= "bag" and not _cabinet_access()): return
			_batch=_select_cells(_grids[source].area,source)
			_selected=_batch.front() if _batch else ""
			queue_redraw()
			get_viewport().set_input_as_handled()
		return
	# Inspecting or using an item may close the pack synchronously.
	var surface := get_viewport()
	if not _menu.is_empty():
		if event.keycode==KEY_ESCAPE:
			if _menu.back()[0]=="return": _show_menu(_target)
			else: _clear()
		elif event.keycode in [KEY_UP,KEY_DOWN]:
			var active:=clampi(floori((_pointer.y-_menu_origin.y)/48),0,_menu.size()-1)
			_pointer=_menu_origin+Vector2(56,24+48*wrapi(active+(1 if event.keycode==KEY_DOWN else -1),0,_menu.size()))
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			_menu_action(_menu[clampi(floori((_pointer.y-_menu_origin.y)/48),0,_menu.size()-1)][0])
		queue_redraw()
	elif event.keycode==KEY_ESCAPE and not _batch.is_empty():
		_clear()
	elif event.keycode==KEY_ESCAPE:
		var opened:=_layers.filter(func(loc):return _windows[loc].open)
		# The companion bag opened automatically with this container. Only
		# explicitly pinned windows need a separate step to leave the room.
		if opened.size()<=1 or not opened.any(func(loc):return _windows[loc].pin): return
		var free:=opened.filter(func(loc):return not _windows[loc].pin)
		if free.is_empty(): return
		var top:Dictionary=_windows[free.back()]
		if free.back()==_loc: retire_crate()
		top.open=false
		top.pin=false
		_clear()
		_remember()
	elif (event.keycode==KEY_MENU or (event.keycode==KEY_F10 and event.shift_pressed)) and _held=="" and _focus_id()!="":
		_show_menu(_focus_id())
		_pointer=_menu_origin+Vector2(50,24)
		queue_redraw()
	elif key==KEY_H and _held=="" and _focus_id()!="":
		_request_gear(_focus_id(),true)
	elif key==KEY_C and _has_case():
		_dispatch.call("case/"+_loc)
	elif key==KEY_E and _primary(_focus_id())!="":
		_press_primary(_focus_id())
	elif key==KEY_L and _held=="" and _session and _dispatch.is_valid():
		_activate(_session.carried_light())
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
	elif key in [KEY_R,KEY_M] or (key==KEY_F and _held!=""):
		if _held == "" and _focus_id() != "": _pick(_focus_id())
		if key==KEY_R: _rotate_grip(1)
		else: _mirror_grip(event.shift_pressed)
	elif key == KEY_F and _loc != "bag" and _windows[_loc].open and _held == "":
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
		if _inv.field.concealed(taken[cell]): continue
		var center:Vector2=g.area.position+(Vector2(cell-_offset(loc))+Vector2(.5,.5))*g.step
		if area.has_point(center) and g.area.has_point(center) and not result.has(taken[cell]):
			result.append_array(_inv.stack(taken[cell]))
	return result


func _can_use(item:Dictionary) -> bool:
	if _session==null or not _session.ending.is_empty() or not _session.flow.report.is_empty(): return false
	if not _windows.has(item.loc) or not _windows[item.loc].open or not _inv.is_owned_location(item.loc): return false
	if item.loc=="bag": return true
	if item.loc==_loc and not _cabinet_access(): return false
	return not _session.away() and _scene_key.get_slice("/",0)==str(_session.level)


func _first_provision()->String:
	for it in _inv.list_at(_loc):
		if it.get("personal",false): continue
		if it.get("liquid","")=="water" and _inv.proof_floor(it)<60: continue
		if _provision_op(it.id)!="": return it.id
	return ""


func _provision_op(id:String)->String:
	if not _session or not _session.flow.modern or _session.flow.stage!="trading": return ""
	if _held!="" or _boxing or _batch.size()>1 or _menu or _pour_source or is_instance_valid(_consumption): return ""
	var item:Dictionary=_inv.items.get(id,{})
	if item.get("loc","")!=_loc or not _inv.is_bin(_loc) or not _can_use(item) or _inv.fresh_factor(item)<=0: return ""
	# 留货仍能从物品菜单处理，不随着鼠标经过变成柜边快捷操作。
	if item.get("marked",false) or item.get("lock",false) or item.get("order_tags",[]): return ""
	if item.get("order","")!="" or _session.trade.held_for(id)!="": return ""
	var body=_session.body
	if Consumables.FOOD.has(item.kind):
		if body.food<body.FOOD or (body.water<body.WATER and Consumables.FOOD[item.kind][1]>0): return "eat"
	elif item.get("ml",0)>0 and body.water<body.WATER: return "drink"
	return ""


func _provision_area()->Rect2:
	var box:Rect2=_windows[_loc].rect
	var span:=minf(156,box.size.x-292)
	return Rect2(box.get_center().x-26-span*.5,box.end.y-65,span,58)


func _select_pour(src:Dictionary,target:String) -> void:
	var error:=Consumables.pour_error(_inv,src,_inv.items.get(target,{}))
	if error!="":
		_notice(error,true)
		return
	_use_item("pour",src,target)


func _use_item(op:String,item:Dictionary,target:="") -> void:
	if not _can_use(item): return
	_clear()
	focus_mode=Control.FOCUS_NONE
	_consumption=ConsumptionDialog.new()
	add_child(_consumption)
	_consumption.finished.connect(_finish_use)
	_consumption.open(_session,op,item,_can_use,target)


func _finish_use(error:String,note:String,committed:bool) -> void:
	var source:Dictionary=_consumption._sample
	var water:Dictionary=_consumption._water
	if water and _inv.items.get(water.id,{})==water and _can_use(water): source=water
	_consumption.hide()
	_consumption.queue_free()
	_consumption=null
	_clear()
	focus_mode=Control.FOCUS_ALL
	if is_visible_in_tree(): grab_focus()
	if _inv.items.get(source.id,{}).get("kind","")==source.kind: _selected=source.id
	elif committed and source.loc=="bag" and _inv.items.get(source.id,{}).get("kind")=="empty_beef":
		_selected=source.id
	elif committed and source.get("loc","")=="kitchen" and _loc=="kitchen": _selected=_first_provision()
	if error!="": _notice(error,true)
	elif note!="": _notice(note)
	if committed: changed.emit()


func _early() -> bool:
	return _session!=null and _session.flow.modern and _session.flow.stage in ["intro","walk","setup","ready"]

func _gear_access()->bool:
	return not _early() or _inv.list_at("bag").any(func(it):return Inventory.WEARABLE.has(it.kind))


func _marking_options(a:Dictionary) -> void:
	for pair in [["personal","自留"],["lock","固定位置"]]:
		var label:String=("取消" if a.get(pair[0],false) else "")+pair[1]
		if pair[0]=="personal" and a.kind==ReturnFilter.KIND and a.loc=="bag" and _session and not _session.away() and _batch.size()==1:
			if not a.get("personal",false): label="自留，出门不用"
		_menu.append([pair[0],label])

func _toggle_filter(item:Dictionary)->void:
	var error:=_inv.set_mark([item.id],"personal",not item.get("personal",false))
	_clear()
	_selected=item.id
	if error!="":
		_notice(error,true)
		return
	var active:=ReturnFilter.available(_session)
	if active==item.id: _notice("出门用掉这一只，今晚的滤罐更耐用。")
	elif active!="": _notice("出门会用包里的另一只滤芯。")
	else: _notice("这趟不用备用滤芯。")
	changed.emit()


func _request_gear(id:String,hand:bool,index:=-1) -> void:
	if not _gear_access(): return
	var item:Dictionary=_inv.items.get(id,{})
	_clear()
	if item.get("loc","")!="bag":
		_notice("先把它装进背包。",true)
		return
	if hand and _inv.wear_slot(item.kind)==8: hand=false
	var slot:=8 if hand else _inv.wear_slot(item.kind,index)
	if slot<0:
		_notice("这儿不合适，换个位置试试。",true)
		return
	var old:String=_inv.equipped.get(Inventory.SLOTS[slot],"")
	if old!="":
		_target=id
		_replacement={"item":item.duplicate(true),"previous":_inv.items[old].duplicate(true),"slot":slot,"hand":hand}
		_menu=[["cancel","取消"],["replace","换下"+_inv.info(_inv.items[old].kind).name]]
		_place_menu()
		_pointer=_menu_origin+Vector2(50,24)
		return
	_apply_gear(id,hand,slot)


func _apply_gear(id:String,hand:bool,slot:int) -> void:
	var reason:=_inv.hold(id) if hand else _inv.equip(id,slot)
	_clear()
	if reason!="": _notice(reason,true)
	else: changed.emit()


func _replace_gear() -> void:
	var plan:=_replacement.duplicate(true)
	_clear()
	if plan.is_empty(): return
	if _inv.items.get(plan.item.id,{})!=plan.item or _inv.items.get(plan.previous.id,{})!=plan.previous \
			or _inv.equipped.get(Inventory.SLOTS[plan.slot],"")!=plan.previous.id:
		_notice("身上的装备换过了，再挑一次。",true)
		return
	_apply_gear(plan.item.id,plan.hand,plan.slot)


func _can_receive(source:Dictionary,other:Dictionary) -> bool:
	return other.id!=source.id and other.has("ml") and other.vessel!="empty_can" and other.ml<other.capacity \
		and _can_use(other) and _inv.fresh_factor(other)>0 and (other.ml==0 or source.liquid==other.liquid)


func _has_spare_cell() -> bool:
	return _inv.items.values().any(func(b):return b.kind=="test_cell" and b.charge>0 and _can_use(b))

func _empty_tester() -> Dictionary:
	# 有两台缺电的检测器时，由玩家选中具体仪器或把电池拖上去。
	var receiver:={}
	for item in _inv.items.values():
		if not Consumables.TESTERS.has(item.kind) or item.get("battery",{}).get("charge",0)>0 or not _can_use(item): continue
		if receiver: return {}
		receiver=item
	return receiver


func _menu_width() -> float:
	if WeaponBench.active(_menu): return WeaponBench.WIDTH
	var width:=220.
	for option in _menu:
		width=maxf(width,_font.get_string_size(option[1],0,-1,T.px(19)).x+42.)
	return minf(width,650.)


func _place_menu() -> void:
	var w:=_menu_width()
	_menu_origin=_pointer.clamp(Vector2(12,16),Vector2(1580-w,874-48*_menu.size()))
	if not _inv.items.has(_target): return
	var bounds:=_item_bounds(_inv.items[_target])
	if Rect2(_menu_origin,Vector2(w,_menu.size()*48)).intersects(bounds):
		_menu_origin.x=bounds.position.x-w-12 if bounds.position.x>=w+24 else minf(1580-w,bounds.end.x+12)


func _price_options(a:Dictionary) -> void:
	if a.loc!="shelf" or not _session or not Prices.pricing(_session): return
	var day:=Prices.next_day(_session)
	var kind:=Prices.kind_of(_inv,a)
	var ad:=Prices.posted(_session,day)
	var same:bool=ad.get("kind","")==kind
	var suffix:="/"+str(day)
	if same: _menu.append(["price/plain"+suffix,"摘下价牌"])
	if not Prices.can_tag(_session,a): return
	var prefix:="明天" if _session.day.shop=="closed" else "今天"
	if ad and not same: prefix="换下"+str(_inv.info(ad.kind).name)+"牌，"+prefix
	if Prices.feature(_session,a,day) and ad.get("uid","")!=a.id:
		_menu.append(["price/feature"+suffix,prefix+"挂新货牌"])
	if Growth.sale_days(_session)<2: return
	if not same or ad.mode!="sale":
		_menu.append(["price/sale"+suffix,prefix+"九折招客"])
	if Prices.grade(_inv,a) and (not same or ad.mode!="select"):
		_menu.append(["price/select"+suffix,prefix+"精选加价 15%"])


func _price_tag(a:Dictionary) -> String:
	if not _session or a.loc!="shelf": return ""
	var ad:=Prices.posted(_session,Prices.next_day(_session))
	if not ad or ad.kind!=Prices.kind_of(_inv,a) or not Prices.can_tag(_session,a): return ""
	if ad.mode=="feature": return "新货" if ad.uid==a.id and Prices.feature(_session,a,ad.day) else ""
	if ad.mode=="select" and not Prices.grade(_inv,a): return ""
	return "九折" if ad.mode=="sale" else "精选"


func _show_menu(id:String) -> void:
	_menu.clear()
	if not _inv.items.has(id) or _inv.field.concealed(id): return
	_target=id
	if not _batch.has(id): _batch=[id]
	var a:Dictionary=_inv.items[id]
	_menu_source=a.loc
	if a.loc==_loc and not _cabinet_access(): return
	if _session and _session.flow.modern and (_session.flow.report or _session.ending): return
	if _can_return(a):
		_menu.append(["put_back","放回原位"])
	elif _can_quick(id):
		var move:="拿取" if a.loc!="bag" else "移入容器"
		if a.loc=="bag" and _loc=="opening_box": move="放回木箱"
		if a.loc=="bag" and _loc=="shelf":
			move="移入薄柜" if _early() and not _session.flow.opening_product(a) else "上架"
		_menu.append(["move",move])
	if _can_restock(a.loc) and _batch.any(func(uid):return _inv.items.has(uid) and _inv.items[uid].loc==a.loc and _inv.stockable(_inv.items[uid])):
		_menu.append(["stock","补货到副柜"])
	if _batch.size()==1:
		_price_options(a)
		if a.loc=="bag" and _gear_access():
			if _inv.wear_slot(a.kind)!=8: _menu.append(["hold","取消手持" if _inv.held==id else "手持"])
			var fee:=Equipment.fee(_session,a)
			if fee>0:
				_menu.append(["repair/"+str(fee),"修理　%d G"%fee])
				var offer:=Craft.repair_offer(_session,a)
				if offer: _menu.append(["mend","修理　%s ×1（品质 %d）"%[_inv.info(offer.part.kind).name,offer.part.q],offer])
			if Equipment.Mods.available(_session,a): _menu.append(["modify","武器改造…"])
			if Inventory.WEARABLE.has(a.kind) and _inv.field.can_wear(a): _menu.append(["wear","穿戴"])
		if _inv.is_owned_location(a.loc) and _inv.stack(id).size()>1: _menu.append(["split","拆出一件"])
		if _verb(id)!="": _menu.append(["use","使用"])
	if _can_use(a):
		if Consumables.FOOD.has(a.kind) and _inv.fresh_factor(a)>0: _menu.append(["eat","食用"])
		if a.get("ml",0)>0 and _inv.fresh_factor(a)>0:
			_menu.append(["drink","饮用…"])
			var accessible:=_inv.items.values()
			if accessible.any(func(b):return _can_receive(a,b)): _menu.append(["pour","倒入…"])
			if a.liquid=="water" and accessible.any(func(b):return Consumables.TESTERS.has(b.kind) and _can_use(b)):
				_menu.append(["test","检测水质"])
		if Consumables.TESTERS.has(a.kind) and _has_spare_cell():
			_menu.append(["cell","更换电池" if a.has("battery") else "装入电池"])
		elif a.kind=="test_cell" and a.charge>0 and _empty_tester():
			_menu.append(["fit_cell","装到检测器"])
		for order in _session.market.orders.values():
			if _session.market.tagged(a,order.id) or _session.market.can_tag(_session,order,a):
				_menu.append(["orders","订单标记…"])
				break
	if not _early() and _inv.is_owned_location(a.loc): _marking_options(a)
	if not _early() and a.loc=="bag" and (_batch.size()>1 or _inv.discard_error(_batch)==""):
		_menu.append(["discard","丢弃…"])
	if not _menu: _batch.clear()
	_place_menu()
	_hover_id=""


func _menu_action(op:String) -> void:
	if op=="put_back":
		if _menu_source=="bag" and _batch==[_target] and _menu and _menu[0][0]==op:
			_put_back(_target)
		else: _clear()
		return
	if op=="replace":
		_replace_gear()
		return
	if op=="leave":
		_leave_stash()
		return
	if op=="cancel":
		_clear()
		return
	if not _inv.items.has(_target):
		_clear()
		return
	var a:Dictionary=_inv.items[_target]
	if _early() and op in ["personal","lock","marked","discard","destroy","stock"]:
		_clear()
		return
	if _session and _session.flow.modern:
		if _session.flow.report or _session.ending or (_menu_source!="" and _menu_source!=a.loc):
			_clear()
			_notice("这件没动，再挑一次吧。",true)
			return
		if op in ["personal","lock","marked","move"] and _batch.any(func(uid):
			var loc:String=_inv.items.get(uid,{}).get("loc","")
			return not _windows.has(loc) or not _windows[loc].open or (loc==_loc and not _cabinet_access()) or (op!="move" and not _inv.is_owned_location(loc))):
			_clear()
			_notice("有件东西够不着了，拿到手边再挑。",true)
			return
	if (a.loc==_loc or op=="move") and not _cabinet_access():
		_clear()
		_notice("走近些，再把柜门打开。",true)
		return
	var reason:=""
	if op=="modify":
		WeaponBench.open(self,a)
		return
	if op.begins_with("fit/"):
		for option in _menu:
			if option[0]!=op: continue
			reason=Equipment.Mods.fit(_session,option[2])
			_clear()
			_selected=a.id
			_center_on(a.id)
			if reason!="": _notice(reason,true)
			else:
				_notice(Equipment.Mods.detail(a))
				changed.emit()
			break
		return
	if op.begins_with("repair/") or op=="mend":
		if op=="mend":
			var row:=_menu.find_custom(func(entry):return entry[0]=="mend")
			if row<0 or _menu[row][2].piece.id!=_target: return
			reason=Craft.mend(_session,_menu[row][2])
		else: reason=Equipment.repair(_session,_target,int(op.get_slice("/",1)))
		_clear()
		if reason!="": _notice(reason,true)
		else:
			_notice("已修好"+_inv.info(a.kind).name)
			changed.emit()
		return
	if op.begins_with("price/") and _session:
		var mode:=op.get_slice("/",1)
		reason=Prices.sign(_session,mode,_target,int(op.get_slice("/",2)))
		_clear()
		if reason!="": _notice(reason,true)
		else:
			_notice("价牌已摘下。" if mode=="plain" else str(_inv.info(Prices.kind_of(_inv,a)).name)+"挂上了"+_price_tag(a)+"牌。")
			changed.emit()
		return
	if op.begins_with("tag/"):
		reason=_session.market.toggle_tag(_session,op.trim_prefix("tag/"),_target)
		_clear()
		if reason!="": _notice(reason,true)
		else: changed.emit()
		return
	match op:
		"return":
			_show_menu(_target)
			return
		"orders":
			_menu.clear()
			for order in _session.market.orders.values():
				var tagged:bool=_session.market.tagged(a,order.id)
				if tagged or _session.market.can_tag(_session,order,a):
					_menu.append(["tag/"+order.id,("取消 · " if tagged else "标记 · ")+str(order.name)])
			_menu.append(["return","返回"])
			_place_menu()
			return
		"eat","drink","test","cell":
			_use_item(op,a)
			return
		"fit_cell":
			var device:=_empty_tester()
			if device: _use_item("cell",device,a.id)
			else: _clear()
			return
		"pour":
			_clear()
			_pour_source=a.duplicate(true)
			_notice("用哪只瓶子接水？" if a.liquid=="water" else "把饮料倒进哪只瓶子？")
			return
		"discard","destroy":
			reason=_inv.discard_error(_batch) if op=="discard" else _inv.discard_batch(_batch)
			if reason!="":
				_clear()
				_notice(reason,true)
				return
			if op=="discard":
				var what:String=_inv.info(a.kind).name if _batch.size()==1 else "这 %d 件货"%_batch.size()
				_menu=[["destroy","丢弃%s，无法找回"%what],["cancel","留着"]]
				_place_menu()
				_pointer=_menu_origin+Vector2(50,72)
				return
		"wear","hold":
			_request_gear(_target,op=="hold")
			return
		"split": reason=_inv.split_stack(_target)
		"inspect","use":
			_selected=_target
			_menu.clear()
			if op=="use": _activate(_target)
			else: _inspect_item()
			return
		"marked","personal","lock":
			if op=="personal" and a.kind==ReturnFilter.KIND and a.loc=="bag" and not _session.away() and _batch==[a.id]:
				_toggle_filter(a)
				return
			reason=_inv.set_mark(_batch,op,not a.get(op,false))
		"stock":
			if not _can_restock(a.loc):
				_clear()
				_notice("到柜台后，打开装货的柜子。",true)
				return
			var result:=_inv.transfer(_batch,Inventory.SALES_BIN,true,_session,a.loc)
			_clear()
			var note:="副柜补了 %d 件"%result.moved
			if result.remaining: note+="，还剩 %d 件。%s"%[result.remaining,result.reason]
			_notice(note,result.remaining>0)
			if result.moved: changed.emit()
			return
		"move":
			var dest:="bag" if a.loc!="bag" else _loc
			if _confirm_stash(_batch,dest,"batch",[]): return
			if dest=="bag":
				var blocked:=_field_batch_error(_batch,true)
				if blocked!="":
					_menu.clear()
					_notice(blocked,true)
					return
			var result:=_inv.transfer(_batch,dest)
			if result.moved and _inv.field.can_stash("bag",dest) and not _inv.field.advised:
				_clear()
				_stash_note(true)
				changed.emit()
				return
			if result.remaining: reason="剩 %d 件  %s" % [result.remaining,result.reason]
	_clear()
	if reason!="": _notice(reason,true)
	changed.emit()


func _sort_area(key:String) -> Rect2:
	if not _inv.is_owned_location(key) or _held!="" or not _windows[key].open: return Rect2()
	if key!="bag" and (_early() or _has_case() or (_session and _session.away()) or not _cabinet_access()): return Rect2()
	if _inv.list_at(key).size()<2: return Rect2()
	var box:Rect2=_windows[key].rect
	return Rect2(box.position.x+(26 if key=="bag" else 7),box.end.y-(74 if key=="bag" else 65),112,58)


func _context(event:InputEventMouse,over:String) -> bool:
	if is_instance_valid(_consumption): return true
	if not _pour_source.is_empty():
		if event is InputEventMouseButton and event.pressed:
			var snapshot:=_pour_source
			_clear()
			if event.button_index==MOUSE_BUTTON_LEFT: _select_pour(snapshot,over)
		return true
	if not _menu.is_empty():
		if event is InputEventMouseButton and event.pressed:
			var cell:=floori((_pointer.y-_menu_origin.y)/48)
			if event.button_index==MOUSE_BUTTON_LEFT and cell>=0 and cell<_menu.size() and _pointer.x>=_menu_origin.x and _pointer.x<=_menu_origin.x+_menu_width():
				_menu_action(_menu[cell][0])
			elif not _stash.is_empty(): _clear()
			else: _menu.clear()
		return true
	if _boxing:
		if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT:
			if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed: cancel_move()
			return true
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
		if _early(): return true
		if over=="" or not _can_restock(_inv.items[over].loc): _notice("到店里柜台后面，挑件货补进副柜。",true)
		elif over!="":
			_target=over
			_menu_source=_inv.items[over].loc
			if not _batch.has(over): _batch=[over]
			_menu_action("stock")
		return true
	if window=="gear" and event.button_index==MOUSE_BUTTON_LEFT:
		for key in _slot_rects:
			if not _slot_rects[key].has_point(_pointer): continue
			var error:=""
			if _held!="" and not event.pressed:
				_request_gear(_held,key=="武器" and _inv.wear_slot(_inv.items[_held].kind)!=8,Inventory.SLOTS.find(key))
				return true
			elif _held=="" and event.pressed:
				if key=="武器" and _inv.held!="": _inv.hold("")
				elif _inv.equipped.has(key): error=_inv.unequip(key)
				elif key=="背包":
					if _session and Growth.allows(_session,"upgrade") and not _session.away() and _session.day.shop!="open" and _inv.bag_offer():
						_notice("手机「店铺」里能换大包。")
					else: _notice("随身包能背 %d kg。"%(_inv.limit()/1000))
					return true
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
		if window!="" and _sort_area(window).has_point(_pointer):
			var error:=_inv.tidy(window)
			if error!="": _notice(error,true)
			else: changed.emit()
			return true
	return false


func harbor_pointer()->int:
	# 跟取货共用同一格和遮挡判定。尚未翻开的东西不提前露出手势。
	if _moving!="" or _held!="" or (_crate and _crate.pulling): return CURSOR_DRAG
	if _boxing or is_instance_valid(_consumption): return CURSOR_ARROW
	if _at_lid():
		if _close.has_point(_pointer): return CURSOR_POINTING_HAND
		return CURSOR_MOVE if _crate.grip_at(_pointer) else CURSOR_ARROW
	if not _menu.is_empty():
		var area:=Rect2(_menu_origin,Vector2(_menu_width(),_menu.size()*48))
		return CURSOR_POINTING_HAND if area.has_point(_pointer) else CURSOR_ARROW
	for tab in _tabs.values():
		if tab.has_point(_pointer): return CURSOR_POINTING_HAND
	var key:=_window_at()
	if key!="":
		var win:Dictionary=_windows[key]
		if win.close.has_point(_pointer) or win.pin_rect.has_point(_pointer): return CURSOR_POINTING_HAND
		if _pointer.y-win.rect.position.y<58:
			if key=="store" and _inv.store_pages>1 and (_prev.has_point(_pointer) or _next.has_point(_pointer)): return CURSOR_POINTING_HAND
			if key==_loc and _other_hold()!="" and _manifest.has_point(_pointer): return CURSOR_POINTING_HAND
			return CURSOR_MOVE
		if _hover()!="": return CURSOR_MOVE
	return mouse_default_cursor_shape


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	_pointer = event.position
	_swap_armed=event.shift_pressed
	queue_redraw()
	if _at_lid():
		if not _crate.pulling and event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_RIGHT or (event.button_index==MOUSE_BUTTON_LEFT and _close.has_point(_pointer)):
				closed.emit()
				return
		if _crate.sealed(): _crate.handle(event)
		mouse_default_cursor_shape=CURSOR_DRAG if _crate.pulling else (CURSOR_POINTING_HAND if _crate.grip_at(_pointer) or _close.has_point(_pointer) else CURSOR_ARROW)
		return
	var over := _hover()
	if _crate:
		# 只在空格或底沿抓住锁扣。货物、另一扇窗口和既有按钮始终优先。
		if _crate.pulling or _crate.phase<1.:
			var free := over=="" and _window_at()==_loc and _held=="" and _menu.is_empty() and not _pinned
			free = free and not event.shift_pressed and not event.ctrl_pressed and not _take.has_point(_pointer)
			free = free and (_hit()==_loc or (_crate.kind=="bin" and _pointer.y>=_grids[_loc].area.end.y and not _has_case()))
			if _crate.touch(event,_windows[_loc].rect,free):
				mouse_default_cursor_shape = CURSOR_DRAG if _crate.pulling else CURSOR_POINTING_HAND
				return
		if event is InputEventMouseButton and event.pressed: _crate.interrupt()
	if _context(event,over): return
	if over!=_hover_id:
		_hover_id=over
		_hover_time=0.
	if _held == "" and over != "" and not _pinned:
		# A confirmation can disappear on mouse-down above another occupied
		# cell. Its release must not immediately erase a capacity error.
		if _selected!=over and _duration<=0: _hint=""
		_selected = over
	var focus := _focus_id()
	_position_inspect(focus)
	var use := _use.has_point(_pointer) and _primary(focus)!=""
	var hot := use or _close.has_point(_pointer) or _inspect.has_point(_pointer)
	var container_active:=_window_at()==_loc and _loc!="bag"
	var provision:=_provision_op(focus) if container_active and _provision_area().has_point(_pointer) else ""
	hot=hot or provision!=""
	var cargo := container_active and _held=="" and _manifest.has_point(_pointer) and _other_hold()!=""
	var inner := container_active and _inner.has_point(_pointer) and _has_case()
	hot = hot or cargo or inner
	var take:=container_active and _take.has_point(_pointer) and _can_take_all()
	hot=hot or take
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
		elif provision!="":
			_use_item(provision,_inv.items[focus])
		elif use:
			_press_primary(focus)
		elif _inspect.has_point(_pointer):
			_inspect_item()
		elif _close.has_point(_pointer):
			_clear()
			closed.emit()
		elif _held != "":
			_drop(event.shift_pressed)
		elif take:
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


func _lid_grid(box:Rect2) -> Dictionary:
	var grid:Dictionary=_grids[_loc]
	var ratio:Vector2=box.size/_windows[_loc].rect.size
	var step:=roundi(grid.step*ratio.x)
	var extent:Vector2=grid.area.size*step/grid.step
	return {"step":step,"area":Rect2(box.get_center()-extent*.5,extent)}

func _draw_lid() -> void:
	var box:=_crate.face(_windows[_loc].rect)
	var grid:=_lid_grid(box)
	draw_rect(Rect2(0,0,1600,900),Color(.02,.03,.04,.38*(1.-smoothstep(.56,1.,_crate.phase))))
	T.shade(self,box.grow(325),Vector2(.5,.5),.76)
	_crate.paint_box(self,box,grid.area)
	if _crate.phase>0.:
		StockGrid.background(self,grid.area,_display_size(_loc),grid.step,_dark)
		for item in _inv.list_at(_loc): _item(item,grid,"")
	_crate.paint_lid(self,box)
	if _crate.sealed():
		var verb:="向上抬盖" if _crate.unlatched else "向上提扣"
		if _keys or _crate.grip_at(_pointer) or _crate.pulling:
			var caption:=verb+("　"+KeyMap.label(KEY_E) if _keys else "")
			T.shade(self,Rect2(577,716,446,111),Vector2(.5,.5),.84)
			T.text(self,caption,602,771+T.px(22)*.36,T.px(22),T.PAPER,396,HORIZONTAL_ALIGNMENT_CENTER)
	_button(_close,_action(KeyMap.label(KEY_TAB),"关闭"),false)

func _draw() -> void:
	_study_area=Rect2()
	if _study: _study.hide()
	if _inv==null or _font==null: return
	_scale_px=StockGrid.scale_factor(self)
	if _grids.bag.area.size.y!=_display_size("bag").y*_grids.bag.step:
		_layout_windows()
	if _crate and _crate.manual:
		var label:=_opening_label()
		if accessibility_name!=label: accessibility_name=label
	if _at_lid():
		_draw_lid()
		return
	if _crate and _windows[_loc].open and _windows.bag.open:
		var span: Rect2 = _windows[_loc].rect.merge(_windows.bag.rect)
		T.shade(self,span.grow_individual(410,205,310,217),Vector2(.5,.5),.68)
	if _held!="" and not _inv.items.has(_held): _clear()
	if _loc=="store" and _held=="" and _inv.items.get(_selected,{}).get("loc")=="store":
		_page=int(_inv.items[_selected].y)>>3
	var focus:=_focus_id()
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
			_text(_prev.end.x,_prev.get_center().y+T.px(20)*.36,"%d / %d" % [_page+1,_inv.store_pages],20,FAINT,_next.position.x-_prev.end.x,HORIZONTAL_ALIGNMENT_CENTER)
		if loc==_loc and loc!="bag":
			var provision:=_provision_op(focus)
			if provision!="": _button(_provision_area(),ConsumptionDialog.TITLES[provision],false)
		if loc==_loc and _can_take_all():
			var action:="先拿走" if search and search.current(_inv)!="" else "全取"
			_button(_take,_action(KeyMap.label(KEY_F),action),loc=="opening_box")
		if _crate and loc==_loc:
			if _crate.style=="hanging_net" and _crate.phase<1.:
				_crate.stocked=not _inv.list_at(_loc).is_empty()
			_crate.paint_lid(self,win.rect)
	if _crate and _windows.bag.open: _crate.paint_transfers(self,_inv,_grids.bag)
	if is_instance_valid(_consumption):
		_inspect=Rect2()
		return
	var reason:=_preview() if _held!="" else ""
	var warning_visible:=_footer(focus,reason)
	# Even the tallest movable bag ends at y=749. Keep actions beyond its last row.
	var compact:=_compact_actions()
	var details:=false
	if focus!="" and _held=="" and not _boxing and _menu.is_empty() and _pour_source.is_empty():
		var current:Dictionary=_inv.items[focus]
		# 取件后仍选中这件货。移向“放回”时也应看得到当前分与带回分。
		details=_pinned or (_hover_id==focus and _hover_time>=.15) or _will_dampen(current)
		if details: _draw_details(current,compact,warning_visible)
	if not _menu.is_empty():
		_draw_overlay()
		return
	_position_inspect(focus)
	var row:=_close.position.y
	var op:=_primary(focus)
	var action:=op!=""
	var inline_action:=_use.position.y!=row
	var edge:=_close.position.x
	for tab:Rect2 in _tabs.values(): edge=minf(edge,tab.position.x)
	var left:=911. if (action and not inline_action) or _held!="" or (focus!="" and not _early()) else edge-10
	if not details and left<1300: T.carbon(self,Rect2(left,row-9,1546-left,72),.84)
	if action:
		var verb:String=ConsumptionDialog.TITLES.get(op,{"display":"上架","take":"拿取","move":"移出","put_back":"放回原位"}.get(op,""))
		if op=="light": verb="熄灯" if _session.lit() and _session.torch==focus else "开灯"
		elif op=="echo": verb="回声匣"
		elif op=="cell" and not _inv.items[focus].has("battery"): verb="装入电池"
		elif op=="fit_cell": verb="装到检测器"
		elif op=="filter": verb="取消自留" if _inv.items[focus].get("personal",false) else "自留"
		_button(_use,_action(KeyMap.label(KEY_E),verb),true)
	if _keys and _held!="":
		var tip:=KeyMap.label(KEY_R)+" 旋转    "+KeyMap.label(KEY_F)+" 镜像    "+("合并" if _merge!="" else ("X 交换" if _exchange!="" else "Esc 取消"))
		_text(932,row+34,tip,18,PAPER,edge-936)
	elif _inspect.has_area():
		_button(_inspect,_action("V","检视"),false)
	_button(_close,_action(KeyMap.label(KEY_TAB),"关闭"),false)
	for key in _tabs:
		_button(_tabs[key],_tab_caption(key),false)
	_draw_overlay()


func _action(key: String,verb: String) -> String:
	return key+"\t"+verb if _keys and not key.is_empty() else verb


func _container_title(key: String, fallback: String) -> String:
	if Inventory.Field.ground(key): return "散落物"
	if Inventory.Field.is_box(key) and not NAMES.has(key):
		return LootCrate.Receptacles.label(key)
	return fallback


func _text(x: float, y: float, value: String, px: int, tint: Color, width: float = -1,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font,Vector2(x,y),value,align,width,T.px(px),tint)


func _button(area: Rect2, title: String, accent: bool, enabled: bool = true) -> void:
	var hot:=area.has_point(_pointer) and enabled
	var key:=title.get_slice("\t",0) if "\t" in title else ""
	var verb:=title.get_slice("\t",1) if key!="" else title
	var px:=T.ACTION if accent else T.BODY
	var key_width:=_font.get_string_size(key,0,-1,T.px(18)).x+14 if key!="" else 0.0
	var width:=_font.get_string_size(verb,0,-1,T.px(px)).x
	var start:=area.get_center()-Vector2((width+key_width)*.5,0)
	if accent: T.action_bar(self,area.grow(-3),hot)
	if hot and not accent:
		draw_rect(area.grow(-4),Color(VALID,.04))
		T.pointer(self,start-Vector2(12,0),VALID,3.8)
	if key!="": _text(start.x,start.y+T.px(18)*.36,key,18,FAINT,key_width)
	var tint:=Color("c7eadf") if accent else (VALID if enabled and hot else PAPER)
	_text(start.x+key_width,start.y+T.px(px)*.36,verb,px,tint)


func _rule(a: Vector2, b: Vector2, tone: Color, weight := 1.0) -> void:
	StockGrid.rule(self,_scale_px,a,b,tone,weight)


func _draw_window(key:String) -> void:
	var win:Dictionary=_windows[key]
	var box:Rect2=win.rect
	if _crate and key==_loc:
		_crate.paint_box(self,box,_grids[key].area)
		if _crate.kind=="crate" and _held=="":
			if _windows.bag.open and _page_items(): T.carbon(self,_take,.94 if T.deep else .68)
			if _has_case(): T.carbon(self,_inner,.94 if T.deep else .68)
	elif key=="bag":
		T.shade(self,box.grow(122),Vector2(.5,.5),.82)
		StockGrid.bag(self,box,_grids.bag.area,_dark)
	elif key=="gear":
		T.shade(self,box.grow(94),Vector2(.5,.5),.79)
		T.carbon(self,box,.97)
		draw_style_box(_surface,box.grow(-9))
		StockGrid.lining(self,box.grow(-9),Color("acbbc4") if _dark else Color.WHITE)
	else:
		T.shade(self,box.grow(84),Vector2(.5,.5),.58)
		T.carbon(self,box,.95 if _dark else .84)
	var title:String="个人装备" if key=="gear" else NAMES.get(key,"箱边散落物")
	title=_container_title(key,title)
	if _early() and key=="shelf": title="薄柜"
	if _early() and key=="kitchen": title="老旧储物柜"
	if _session and _session.flow.stage=="trading":
		if _inv.is_bin(key): title=_inv.bin_name(key)
		if key=="shelf": title="主陈列柜"
	var width:=box.size.x-130
	draw_string(T.display(),box.position+Vector2(33,34+T.px(23)*.36),title,0,width-12,T.px(23),PAPER)
	var pin:Vector2=win.pin_rect.get_center()
	var tone:=VALID if win.pin_rect.has_point(_pointer) or win.pin else FAINT
	draw_set_transform(pin,0. if win.pin else .52)
	if win.pin:
		for x in [-3,0,3]: Charcoal.line(self,Vector2(x,-7),Vector2(x,1),tone,2.6)
	for d in [-1,1]:
		draw_polyline(PackedVector2Array([Vector2(d*5,-8),Vector2(d*5,-2),Vector2(d*8,2)]),tone,1.4,true)
	Charcoal.line(self,Vector2(-7,-8),Vector2(7,-8),tone,2.)
	Charcoal.line(self,Vector2(-8,2),Vector2(8,2),tone,1.5)
	Charcoal.line(self,Vector2(0,2),Vector2(0,12),tone,1.6)
	draw_set_transform(Vector2.ZERO,0)
	var exit:Vector2=win.close.get_center()
	for i in [-1,1]:
		var vec:=Vector2(i*7,7)
		Charcoal.line(self,exit-vec,exit+vec,VALID if win.close.has_point(_pointer) else FAINT,2.)
	# The corner hit targets stay available. Expose the grip only at the pointer.
	for x in [-1,1]:
		for y in [-1,1]:
			var corner:Vector2=box.get_center()+Vector2(x,y)*(box.size*.5-Vector2(3,3))
			if corner.distance_to(_pointer)>24 and (_moving!=key or _resize!=Vector2(x,y)): continue
			for k in [6,11]:
				draw_line(corner-Vector2(k*x,0),corner-Vector2(0,k*y),FAINT,1,true)
	if key=="bag":
		var w:=_inv.weight()
		var mass:="%.2f/%d kg" % [w/1000.,_inv.limit()/1000.]
		if w>_inv.limit(): mass="超出 %d 克"%(w-_inv.limit())
		_text(box.position.x+128,box.position.y+31+T.px(18)*.36,mass,18,ERROR if w>_inv.limit()*.9 else FAINT,box.size.x-236,HORIZONTAL_ALIGNMENT_RIGHT)
	elif key=="shelf" and _session:
		for item in _inv.list_at(key):
			var tag:=_price_tag(item)
			if tag=="": continue
			if tag=="精选": tag+="+15%"
			_text(box.position.x+160,box.position.y+34+T.px(18)*.36,tag,18,T.GOLD,box.size.x-279,HORIZONTAL_ALIGNMENT_RIGHT)
			break
	var sort_area:=_sort_area(key)
	if sort_area.has_area(): _button(sort_area,"整理",false)


# 空位是擦过的印子，装备实物才用足墨。
const SLOT_STUDIES:=["cap","raincoat","gloves","boots","memory_ring","memory_ring","memory_ring","memory_ring","fire_axe"]


func _draw_gear() -> void:
	var box:Rect2=_windows.gear.rect
	var area:=Rect2(box.position+Vector2(20,64),box.size-Vector2(40,126))
	if _session!=null:
		var need:String=_session.body.daily_need() if _session.flow.stage=="trading" else _session.body.status()
		_text(box.position.x+20,box.end.y-25,need,18,PAPER,box.size.x-40)
	var extent:=area.size/Vector2(2,5)
	for row in 6:
		var start:=area.position+Vector2(0,extent.y*row)
		Charcoal.line(self,start,start+Vector2(area.size.x,0),Color(Charcoal.SHEET,.42 if row in [0,5] else .17),1.2)
	_slot_rects.clear()
	for index in Inventory.SLOTS.size():
		var label:String=Inventory.SLOTS[index]
		var rect:=Rect2(area.position+Vector2(index%2,floori(index*.5))*extent,extent)
		_slot_rects[label]=rect
		var hot:=rect.has_point(_pointer) and _window_at()=="gear"
		if hot:
			var left:=rect.position+Vector2(5,5)
			Charcoal.line(self,left,left+Vector2(0,extent.y-10),Charcoal.SHEET,3.)
		var id:String=_inv.held if label=="武器" and _inv.held!="" else _inv.equipped.get(label,"")
		var caption:String="手部" if label=="手套" else label
		var side:=minf(extent.y-14,extent.x*.34)
		var at:=Vector2(rect.position.x+extent.x*.215,rect.get_center().y)
		var study:=Rect2(at-Vector2.ONE*side*.5,Vector2.ONE*side)
		if label=="背包":
			Icons.stock(self,"satchel",study,Color(1.12,1.12,1.12))
		elif id!="":
			var piece:Dictionary=_inv.items[id]
			Icons.stock(self,Charcoal.study(piece),study,Color(1.12,1.12,1.12))
			if Equipment.LIMIT.has(piece.kind):
				var ratio:=Equipment.left(piece)/float(Equipment.LIMIT[piece.kind])
				var left:=at+Vector2(-side*.49,side*.5+2)
				Charcoal.line(self,left,left+Vector2(side,0),Color(Charcoal.INK,.32),2.)
				if ratio>0.: Charcoal.line(self,left,left+Vector2(side*ratio,0),PAPER,2.8)
				else: Charcoal.line(self,at-Vector2.ONE*side*.32,at+Vector2.ONE*side*.32,ERROR,3.)
		else:
			Charcoal.item(self,SLOT_STUDIES[index],study.grow(-4),Color(1.,1.,1.,.65 if hot else .39))
		var text_at:=rect.position.x+extent.x*.425
		var tone:=PAPER if hot or id!="" or label=="背包" else FAINT
		_text(text_at,at.y+T.px(19)*.35,caption,19,tone,rect.end.x-text_at-6)


func _item_bounds(item:Dictionary) -> Rect2:
	var grid:Dictionary=_grids[item.loc]
	var start:Vector2=grid.area.position+Vector2(Vector2i(item.x,item.y)-_offset(item.loc))*grid.step
	return Rect2(start,Vector2(Grid.bounds(_inv.info(item.kind).shape,Grid.orientation(item)))*grid.step)


# 箱里已认出的原件和装进包里的那一件共用收工时的算法。自带货、未摸到的货都不试算。
func _arrival_grade(item:Dictionary) -> int:
	if not _session or not _session.away() or item.kind not in Landed.CORE or item.has("landed_from"): return -1
	if _inv.field.concealed(item.id) or _inv.field.protected.has(item.id): return -1
	if item.loc=="bag":
		if not Inventory.Field.is_box(item.home): return -1
	elif not _inv.field.departed or item.loc!=_loc or not _windows[_loc].open or not Inventory.Field.is_box(item.loc):
		return -1
	return Landed.kept_quality(item,_inv.bag_tier)

func _will_dampen(item:Dictionary) -> bool:
	if item.loc!="bag": return false
	var q:=_arrival_grade(item)
	return q>=0 and q<item.q

func _order_floor(item:Dictionary,q:int) -> String:
	var need:=FindOrder.for_piece(_session,item,q)
	if not need: return ""
	if need.q<=1: return "%s还差 %d 件"%[need.name,need.need]
	return "%s至少要 %d 分"%[need.name,need.q]

func _detail_plan(item:Dictionary,compact:bool) -> Dictionary:
	var info:=_inv.info(item.kind)
	var count:=_inv.stack(item.id).size()
	var title:=Landed.title(item,info.name)
	if count>1: title+="  × %d"%count
	var mass:=ItemText.weight(_inv.grams_of(item)*count)
	var notes:=ItemText.facts(_inv,item)
	if _session and item.kind==ReturnFilter.KIND and item.loc=="bag" and not _session.away():
		if item.id==ReturnFilter.available(_session): notes.append("出门用掉这一只，今晚的滤罐更耐用")
		else: notes.append("出门不装这一只")
	if Equipment.EFFECT.has(item.kind):
		for field in Equipment.detail(item).replace("　","\n").replace("。","。\n").split("\n",false):
			notes.append(field)
	var kept:=_arrival_grade(item)
	var threshold:=""
	if kept>=0:
		notes.insert(1,("防潮内衬 · " if Landed.lined(_inv.bag_tier) else "")+"带回后 %d 分"%kept)
		threshold=_order_floor(item,kept)
		if threshold!="": notes.insert(2,threshold)
	elif item.home!="": notes.append("待撤离")
	if _session:
		if threshold=="" and _session.away() and (item.home!="" or not _inv.is_owned_location(item.loc)):
			var request:=Prices.wanted(_session,item.kind)
			if request!="": notes.append(request)
		elif not _session.away() and item.kind=="spring" and item.has("landed_from") and not item.has("cost") and item.loc=="bag":
			if Landed.valid(item,_inv.Field) and Craft._free(_session,item) and not Craft._promised(_session,item) and _session.facilities.units.values().any(func(u):return u.plan=="reclaim" and u.level>=0 and not u.return_spring):
				notes.append("正好卡进分拣台的爪槽")
		notes.append_array(ItemText.order_notes(_session,item))
		var familiar:String=_session.trade.held_for(item.id)
		if familiar!="": notes.append("留给"+familiar)
		if threshold=="":
			var needed:String=_session.facilities.tracked_hint(_session,item.kind)
			if needed!="": notes.append(needed)
	if item.get("personal",false): notes.append("自留")
	if item.get("marked",false): notes.append("已标记")
	if item.get("lock",false): notes.append("固定位置")
	if _inv.held==item.id: notes.append("手持")
	if item.has("device") or item.has("sewn"): notes.append(ItemText.detail(info,item))
	if threshold=="" and not _early(): notes.append_array(ItemText.prices(_inv,item))
	if _session and _session.day.shop=="open" and _session.trade.serving:
		var offer:float=_session.trade.offer_amount(_inv,item.id)
		if offer>0: notes.append("出价 "+ItemText.price(offer))
	var width:=588.-_font.get_string_size(mass,0,-1,T.px(20)).x-12
	var title_px:=T.px(ItemText.NAME_PX)
	var px:=T.px(20)
	if T.story().get_string_size(title,0,-1,title_px).x>width:
		notes.push_front(mass)
		mass=""
		width=588.
	var lines:=ItemText.wrap_fields(notes,_font,px,588.)
	var floor_y:=741. if compact else 610.
	var first:String="" if compact or lines.is_empty() else lines.pop_front()
	var bounds:=_item_bounds(item)
	var slip:=Rect2(0,0,0,32+lines.size()*(px+12))
	for extra in lines: slip.size.x=maxf(slip.size.x,_font.get_string_size(extra,0,-1,px).x+46)
	if bounds.get_center().x>800: slip.position.x=maxf(56,bounds.position.x-slip.size.x-14)
	else: slip.position.x=minf(1544-slip.size.x,bounds.end.x+14)
	slip.position.y=clampf(bounds.position.y,24.,floor_y-slip.size.y)
	return {"title":title,"title_px":title_px,"width":width,"mass":mass,"first":first,"lines":lines,"slip":slip,"px":px}

# 鼠标停稳或键盘选中后取检视用的同一件实物，只渲染一帧。
# 不接管鼠标，也不启动检视的部件操作、声音或调频。
func _show_study() -> void:
	var item:Dictionary=_inv.items.get(_focus_id(),{})
	var area:=_study_area
	_study_area=Rect2()
	if not _session or not item or not ItemView.supports(item) or is_queued_for_deletion(): return
	if _study and (_study_piece!=item or _study.size!=area.size):
		_study.queue_free()
		_study=null
	if not _study:
		_study_piece=item.duplicate(true)
		_study=ItemView.new()
		add_child(_study)
		_study.setup(item,area,_session.tuning)
		_study.set_process(false)
	else:
		_study.position=area.position
		_study.show()

func _draw_details(item:Dictionary,compact:bool,warning_visible:=true) -> void:
	var plan:=_detail_plan(item,compact)
	var area:=Rect2(911,750,635,114) if compact else Rect2(911,622,635,201)
	var height:float=(plan.px+9)*plan.lines.size()
	var joined:=not compact and height<=60
	if joined: area.position.y-=height
	if joined:
		for win in _windows.values():
			if win.open and win.rect.intersects(area):
				joined=false
				area.position.y+=height
				break
	area.size.y=864-area.position.y if compact else 823-area.position.y
	# 大字时把短说明接在下方第二栏，保留两扇窗口的全部可见占格。
	var left:=Rect2(276,750,635,114) if compact else Rect2(276,622,635,126)
	# 扩容包占到最下沿时优先让给警告和价牌。平常把重量、用量留在
	# 下面两栏，免得在另一扇柜窗的货物上压一条说明。
	var bottom:bool=compact and not warning_visible and plan.lines.size()<=2
	if bottom and not plan.lines.is_empty(): plan.first=plan.lines.pop_front()
	var wide:bool=bottom or (not compact and not joined and plan.lines.size() in [1,2])
	if wide:
		for win in _windows.values():
			if win.open and win.rect.intersects(left):
				wide=false
				break
	var x:=left.position.x+23 if wide else 934.
	T.carbon(self,area,.965)
	if wide: T.carbon(self,left,.965)
	# 柜子可钉在任意位置。留得下时再把当前物件摊在文字旁边。
	if not compact or bottom:
		var study:=Rect2(x-215,area.position.y,192,114 if bottom else 137)
		var clear:=true
		for win in _windows.values():
			if win.open and win.rect.intersects(study): clear=false
		if clear:
			T.carbon(self,study.grow_individual(0,0,32,0),.965)
			if _session and not _early() and ItemView.supports(item) and DisplayServer.get_name()!="headless":
				if _study and _study_piece==item and _study.size==study.size:
					_study.position=study.position
					_study.show()
				else: _study_area=study
			else:
				var picture:=study.grow(-7)
				Icons.stock(self,Charcoal.study(item),picture,Color(1.02,1.04,1.02))
			Charcoal.line(self,study.end-Vector2(0,study.size.y-19),study.end-Vector2(0,20),Color(FAINT,.43),1.2)
	var top:=area.position.y+(31 if compact else 40)
	draw_string(T.story(),Vector2(x,top+plan.title_px*.35),plan.title,0,plan.width,plan.title_px,PAPER)
	_text(x,top+T.px(20)*.35,plan.mass,20,FAINT,588,HORIZONTAL_ALIGNMENT_RIGHT)
	if plan.first!="": draw_string(_font,Vector2(x,top+50+plan.px*.35),plan.first,0,588,plan.px,PAPER)
	var slip:Rect2=plan.slip
	if wide: slip.position=area.position+Vector2(0,-4 if bottom else 5)
	elif not joined and not plan.lines.is_empty(): T.carbon(self,slip,.985)
	for i in plan.lines.size():
		var at:=Vector2(934,top+50+plan.px*.35+(plan.px+9)*(i+1)) if joined else slip.position+Vector2(22,14+(plan.px+12)*(i+.79))
		draw_string(_font,at,plan.lines[i],0,588,plan.px,FAINT if joined else PAPER)


func _draw_overlay() -> void:
	if _boxing:
		var box:=Rect2(_box_start,_pointer-_box_start).abs()
		draw_rect(box,Color(VALID,.09))
		draw_rect(box,VALID,false,1.5)
		return
	if not _menu.is_empty():
		if WeaponBench.active(_menu):
			WeaponBench.draw(self)
			return
		var size_px:=Vector2(_menu_width(),_menu.size()*48)
		if _menu.back()[0]=="leave":
			T.carbon(self,Rect2(420,310,760,260),1.)
			_text(460,360,STASH_NOTE,20,PAPER,STASH_WIDTH)
			_text(460,409,STASH_RISK,T.BODY,ERROR,STASH_WIDTH)
		T.carbon(self,Rect2(_menu_origin,size_px).grow(8),1.)
		for i in _menu.size():
			var row:=Rect2(_menu_origin+Vector2(0,i*48),Vector2(size_px.x,48))
			var hot:=row.has_point(_pointer)
			var risk:bool=_menu[i][0] in ["discard","destroy","leave"]
			if hot:
				draw_rect(row,Color(VALID,.04))
				T.pointer(self,row.position+Vector2(10,24),ERROR if risk else VALID,3.8)
			_text(row.position.x+22,row.position.y+24+T.px(19)*.35,_menu[i][1],19,ERROR if risk else (VALID if hot else PAPER),size_px.x-32)


func _draw_grid(loc: String,focus: String) -> void:
	var grid:Dictionary=_grids[loc]
	var area:Rect2=grid.area
	var dims:=_display_size(loc)
	var step:int=grid.step
	if dims==Vector2i.ZERO:
		_text(area.position.x,area.position.y+38,"地下仓库还没建好。",23,PAPER,348)
		return
	if loc==_loc and loc!="bag" and _has_case():
		if loc in _session.CASES:
			_button(_inner,_action(KeyMap.label(KEY_C),_session.CASES[loc][1]),false)
		else:
			var at:=_inner.position+Vector2(31,30)
			var hot:=_inner.has_point(_pointer)
			draw_texture_rect_region(LootCrate.PROPS,Rect2(at-Vector2(26,26),Vector2(52,52)),LootCrate.CATCH,PAPER if hot else FAINT)
			var double:bool=_session.harbor.TrailRun.Bottom.double_lock(_session,loc)
			for offset in ([-9.,9.] if double else [0.]):
				preload("res://world/freight_seal.gd")._strip(self,at+Vector2(offset,4),-.18 if offset>0. else .18,PAPER,false)
			draw_set_transform(Vector2.ZERO)
			_button(_inner.grow_individual(-54,0,0,0),_action(KeyMap.label(KEY_C),"看锁眼"),false)
	if loc!="bag" and _other_hold()!="" and _held=="":
		var other := _other_hold()
		_button(_manifest,_container_title(other,NAMES.get(other,"箱边散落物")),true)
	StockGrid.background(self,area,dims,step,_dark,loc=="bag")
	if search and loc==_loc and _crate: _paint_lamplight(grid)
	if loc=="bag" and _inv.extra_slots>0:
		var n:=_inv.extra_slots
		var corner:=area.position+Vector2(n*step,(dims.y-1)*step)
		draw_rect(Rect2(corner,Vector2((dims.x-n)*step,step)),T.DEEP)
		_text(corner.x+17,corner.y+42,"临时格",18,FAINT)
	if area.has_point(_pointer) and focus=="":
		var here:=area.position+Vector2(_cell(loc)-_offset(loc))*step
		draw_rect(Rect2(here,Vector2.ONE*step).grow(-2),Color(PAPER,.12))
	var visible_ids:={}
	for item: Dictionary in _inv.list_at(loc):
		if loc=="store" and int(item.y)>>3!=_page: continue
		if _inv.field.concealed(item.id): continue
		# The top card is also the one returned by occupied() on a click.
		visible_ids[Vector2i(item.x,item.y)]=item
	for item in visible_ids.values(): _item(item,grid,focus)
	if search and loc==_loc: _draw_search(grid)


func _rummage_point(grid:Dictionary,id:String)->Vector2:
	var item:Dictionary=_inv.items[id]
	var cell:=Vector2i(item.x,item.y)+Grid.cells(_inv.info(item.kind).shape,Grid.orientation(item))[0]
	return grid.area.position+(Vector2(cell)+Vector2(.5,.5))*grid.step

func _paint_lamplight(grid:Dictionary)->void:
	if not _crate.lit or not _session.lit(): return
	var id:=search.current(_inv)
	var at:=_rummage_point(grid,id) if id!="" else _pointer
	_crate.search_light(self,grid.area,at,id!="",_inv.items[_session.torch].kind=="lamp_oil")

func _draw_search(grid:Dictionary) -> void:
	preload("res://world/gantry_test.gd").on_lid(self,_session,search.loc,grid.area)
	var id:=search.current(_inv)
	if id=="": return
	var progress:float=_inv.field.examined[id]
	var p:=_rummage_point(grid,id)
	var r:float=grid.step*.226
	draw_circle(p,r+5.,Color(.04,.06,.065,.75),true,-1.,true)
	draw_arc(p,r,0.,TAU,56,Color(T.PAPER,.27),2.,true)
	var end:float=TAU*progress-PI*.5
	draw_arc(p,r,-PI*.5,end,56,T.GOLD,2.6,true)
	if not T.reduced: draw_circle(p+Vector2.from_angle(end)*r,2.9,T.FOCUS,true,-1.,true)


func _item(item: Dictionary,grid: Dictionary,focus: String) -> void:
	if _crate and item.loc=="bag" and _crate.transfers.has(item.id): return
	var picked: bool=_held==item.id
	var active: bool=(focus==item.id and not picked) or item.id==_exchange or _batch.has(item.id)
	var step:int=grid.step
	var orientation:=Grid.orientation(item)
	var style:=_inv.info(item.kind)
	var origin: Vector2=grid.area.position+Vector2(Vector2i(item.x,item.y)-_offset(item.loc))*step
	var cells:=Grid.cells(style.shape,orientation)
	StockGrid.footprint(self,origin,cells,step,active,item)
	if search and search.latest==item.id and item.loc==_loc and search.highlight>0. and not T.reduced:
		var strength:=smoothstep(0.,.55,search.highlight)
		var at:=origin+Vector2(cells[0])*step+Vector2(7,step-8)
		Charcoal.line(self,at,at+Vector2((step-13)*strength,-2),PAPER,2.6)
	if picked:
		if _exchange=="":
			StockGrid.imprint(self,origin,cells,step)
			return
		var other: Dictionary=_inv.items[_exchange]
		var shape: String=_inv.info(other.kind).shape
		StockGrid.outline(self,origin,Grid.cells(shape,Grid.orientation(other)),PAPER,step,2.5)
		Icons.draw_pack(self,Charcoal.study(other),origin,shape,Grid.orientation(other),step,Color(1.,1.,1.,.78))
		return
	var light:=StockGrid.light(active,focus!="")
	var alpha:=1. if _held=="" else (.18 if active else .54)
	var lift:=2. if active and not T.reduced else 0.
	var kind:=Charcoal.study(item)
	Icons.draw_pack(self,kind,origin-Vector2(0,lift),style.shape,orientation,step,Color(light,light,light,alpha),lift)
	var quantity:=_inv.stack(item.id).size()
	var first:=origin+Vector2(cells[0])*step
	if _price_tag(item)!="":
		_rule(first+Vector2(8,6),first+Vector2(step-8,6),T.GOLD,3.)
	StockGrid.quantity(self,first,step,quantity)
	if item.id in _batch and _batch.size()>1: StockGrid.selected(self,first,step)
	if item.get("lock",false):
		var at:=first+Vector2(step-11,11)
		draw_arc(at,4,PI,TAU,12,PAPER,2.,true)
		Charcoal.line(self,at-Vector2(5,-3),at+Vector2(5,3),PAPER,6.)
	if _inv.held==item.id or item.get("personal",false) or item.get("marked",false):
		var at:=first+Vector2(10,step-10)
		draw_circle(at,6,Charcoal.SHEET)
		draw_circle(at,4,Charcoal.INK,item.id==_inv.held,-1. if item.id==_inv.held else 2.,true)
	if item.get("order","")!="" or not item.get("order_tags",[]).is_empty():
		var tag:=origin+Vector2(cells[0])*step+Vector2(4,4)
		for n in [5,10,15]: Charcoal.line(self,tag+Vector2(n,0),tag+Vector2(0,n),PAPER,2.8)
	elif _session and _session.trade.held_for(item.id)!="":
		var tag:=origin+Vector2(cells[0])*step+Vector2(4,4)
		Charcoal.line(self,tag+Vector2(3,0),tag+Vector2(3,18),PAPER,5.)
		Charcoal.line(self,tag+Vector2(8,0),tag+Vector2(8,14),PAPER,5.)
	elif _session and item.loc=="bag" and item.kind in ["flashlight","lamp_oil"] and _session.lit() and _session.torch==item.id:
		draw_circle(origin+Vector2(11,11),5,PAPER,false,2.,true)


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
		if _pointer.y>116 and _pointer.y<745: Icons.draw_pack(self,Charcoal.study(item),pos,shape,_rot,step,Color.WHITE,5.)
		return ""
	var plan:=_placement(dest)
	var anchor:Vector2i=plan.anchor
	var rotation:int=plan.rot
	var reason:String="" if _merge!="" else plan.error
	var exchange:=_exchange!="" and _swap_armed
	_valid_drop=reason=="" or exchange
	if exchange:
		var target: Dictionary=_inv.items[_exchange]
		anchor=Vector2i(target.x,target.y)
	var origin: Vector2=_grids[dest].area.position+Vector2(anchor-_offset(dest))*step
	var mask:=Grid.cells(shape,rotation)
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
			draw_rect(area,Color(PAPER,.16))
	StockGrid.outline(self,origin,mask,VALID if _valid_drop else ERROR,step,3.2)
	Icons.draw_pack(self,Charcoal.study(item),origin,shape,rotation,step,Color.WHITE if _valid_drop else Color(.76,.76,.76,.65),5.)
	if exchange or _merge!="": return ""
	for area in blocked: _hatch(area)
	return reason


# 先在现场听见檐铃，才有比较的依据。试摆只显示自己包里会响的接缝。
func _bag_bell() -> Dictionary:
	if not _session or _loc!="bag" or _boxing or _menu or _pour_source or not _windows.bag.open: return {}
	var lines=_session.harbor.lines
	var site:String=lines.heard
	if site=="" or lines.near(_session,119.)!=site or lines.collected.has(site) or not lines.cargo(_session,site).is_empty(): return {}
	var pair:Dictionary
	var title:String
	if _held!="":
		if _hit()!="bag" or _merge!="" or (_exchange!="" and _swap_armed): return {}
		var plan:=_placement("bag")
		if plan.error!="": return {}
		var trial:Dictionary=lines.Chords.trial(_inv,_held,plan.anchor,plan.rot,lines.direction)
		if trial.is_empty(): return {}
		pair=trial.pair
		title="试放"
	else:
		pair=lines.Chords.strike(_inv,lines.direction)
		title="檐铃 "+lines.Chords.words(lines.tune(site))
	var note:=title+"　包里没声"
	if not pair.is_empty():
		var a:String=_inv.info(_inv.items[pair.left].kind).name
		var b:String=_inv.info(_inv.items[pair.right].kind).name
		var sound:String=lines.Chords.words(pair.notes)
		var weight:String=lines.load_name(_session,pair.power)
		note="%s　%s碰%s  %s　%s"%[title,a,b,sound,weight]
		if T.FONT.get_string_size(note,0,-1,T.px(20)).x>730:
			note="%s　包里 %s　%s"%[title,sound,weight]
	return {"pair":pair,"note":note}

func _mark_contact(edge:Vector2i) -> void:
	var grid:Dictionary=_grids.bag
	var step:float=grid.step
	var center:Vector2=grid.area.position+(Vector2(edge)+Vector2(1.,.5))*step
	var dy:=Vector2.DOWN*step*.32
	Charcoal.line(self,center-dy,center+dy,Color(Charcoal.INK,.95),7.)
	Charcoal.line(self,center-dy,center+dy,T.GOLD,3.)
	for side in [-1,1]:
		var tip:Vector2=center+Vector2.RIGHT*side*step*.07
		for sign_y in [-1,1]:
			var end:Vector2=tip+Vector2(side,sign_y)*step*.09
			Charcoal.line(self,tip,end,Charcoal.INK,4.)
			Charcoal.line(self,tip,end,T.FOCUS,1.9)

func _opening_label() -> String:
	if not _windows[_loc].open: return "随身包"
	if _crate.sealed():
		return "旧食堂二十七号木箱，柜架和营业牌。西巷九号。"+("向上抬盖" if _crate.unlatched else "向上提扣")
	if _at_lid(): return "正在打开旧食堂木箱。"
	var count:=_inv.list_at(_loc).size()
	return ("旧食堂木箱，箱里还有 %d 件。"%count if count else "旧食堂木箱空了。")+_opening_note()

func _opening_note() -> String:
	if _loc!="opening_box" or not _session or not _crate or _crate.phase!=1. or not _windows[_loc].open: return ""
	if _held!="" or _menu or not _inv.list_at("bag").any(func(item):return item.home==_loc): return ""
	var missing:String=_session.flow.missing_parts(_session)
	return "还缺"+missing if missing!="" else "柜架和营业牌都齐了。"

func _footer(_focus:String,reason:String) -> bool:
	var note:=reason if reason!="" else _hint
	if note=="" and _session and _session.harbor.roaming and _menu.is_empty() and not _boxing:
		if _inv.items.has(_focus): note=ReturnLoad.preview(_session,_inv.items[_focus])
		elif _can_take_all(): note=ReturnLoad.preview_all(_session,_page_items())
	if note=="": note=_opening_note()
	if note=="" and _session and _loc=="shelf" and _held=="" and _menu.is_empty() and Prices.pricing(_session):
		var item:Dictionary=_inv.items.get(_focus,{})
		if Prices.can_tag(_session,item):
			note=Prices.display_note(_session,item)
			if note=="" and _keys and Prices.feature(_session,item,Prices.next_day(_session)) and _price_tag(item)=="":
				note="右键 / Shift + F10　挂新货牌"
			elif note=="" and _keys and Growth.sale_days(_session)>=2: note="右键 / Shift + F10　换价牌" if _price_tag(item)!="" else "右键 / Shift + F10　挂价牌"
	if note=="" and _session and _session.away() and _session.harbor.area=="depot" and _session.level==0:
		note="临水货梯　·　重伤倒下会溺亡"
	if note=="" and search and search.highlight>0. and _focus in ["",search.latest] and _held=="" and _menu.is_empty():
		var found:Dictionary=_inv.items.get(search.latest,{})
		if found.get("loc","")==_loc and CaseSearch.Grade.rank_of(found)>=3:
			var title:=Landed.title(found,_inv.info(found.kind).name)
			note="%s　%s　基价 %s"%[CaseSearch.Grade.name_of(found),title,ItemText.price(_inv.base_value(found))]
	if note=="":
		var bell:=_bag_bell()
		if bell:
			note=bell.note
			if bell.pair: _mark_contact(bell.pair.edge)
	if note=="": return false
	var width:=minf(775.,T.FONT.get_string_size(note,0,-1,T.px(20)).x+50)
	T.carbon(self,Rect2(92,765,width,72),.96)
	var color:=ERROR if (_hint!="" and _warning) or reason!="" else PAPER
	_text(114,810,note,20,color,738)
	return true
