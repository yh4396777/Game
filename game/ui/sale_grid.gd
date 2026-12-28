extends Control
## Read-only projection of real inventory anchors. Only the trade command
## commits units, so reversing a selection never has to undo inventory writes.
const T=preload("res://ui/theme.gd")
const Grid=preload("res://pack/grid.gd")
const StockGrid=preload("res://ui/stock_grid.gd")
const KeyMap=preload("res://ui/keymap.gd")
const Icons=preload("res://ui/icons.gd")
const ItemText=preload("res://ui/item_text.gd")
const Reading=preload("res://ui/reading.gd")
var _locations:Array=[]
const TITLES:={"bag":"随身包","shelf":"主陈列柜"}
const PANEL:=Rect2(34,42,564,814)
const TOTAL:=Rect2(630,637,920,218)
const CONFIRM:=Rect2(1326,787,208,59)
const TRIM:=Rect2(1010,787,268,59)
const BACK:=Rect2(653,787,151,59)

var p
var s
var _clip:=Control.new()
var _over:=Control.new()
var _folded:Dictionary={}
var _empty_defaults:Dictionary={}
var _initial_layout:=true
var _headers:Dictionary={}
var _grids:Dictionary={}
var _stock:Array=[]
var _prices:Dictionary={}
var _quote:Dictionary={}
var _guest:Dictionary={}
var _scroll:=0.
var _end:=0.
var _filter:=false
var _all_rect:=Rect2()
var _pack_rect:=Rect2()
var _versions:={}
var _stale:=""

var _window:=PANEL
var _filter_rect:=Rect2()
var _clear_rect:=Rect2()
var _point:=Vector2(-1,-1)
var _anchor:=Vector2.ZERO
var _drag:=""
var _resize:=Vector2.ZERO
var _start_box:=Rect2()
var _origin:=""
var _cursor:=""
var _hover:=""
var _wait:=0.
var _undo:Array=[]
var _pending:=false
var _minus:=false
var _name_edit:LineEdit
var _active_bin:="kitchen"

var _read_only:=false
var _managing:=false
var _stock_scroll:=0.

func setup(panel,read_only:=false) -> void:
	_read_only=read_only
	p=panel
	s=p.s
	size=Vector2(1600,900)
	p.add_child(self)
	focus_mode=Control.FOCUS_ALL
	accessibility_name="可售库存" if _read_only else "选货，方向键移动，空格选择，回车确认出售"
	grab_focus()
	mouse_filter=Control.MOUSE_FILTER_STOP
	_clip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents=true
	_clip.draw.connect(_draw_stock)
	add_child(_clip)
	_over.size=size
	_over.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_overlay)
	add_child(_over)
	_versions=p.get_meta("sale_versions",{})
	p.set_meta("sale_versions",_versions)
	var memory=s.inv.window_layout.get("sale",{})
	if memory is Dictionary:
		if memory.get("folded") is Dictionary:
			for key in memory.folded:
				if key is String and memory.folded[key] is bool: _folded[key]=memory.folded[key]
		_filter=memory.get("filter",false)==true
		if str(memory.get("scroll")).is_valid_float(): _scroll=maxf(0.,float(memory.scroll))
		var pos=memory.get("box",[])
		if pos is Array and pos.size()==4 and pos.all(func(n):return (n is float or n is int) and is_finite(n)):
			_window=Rect2(pos[0],pos[1],pos[2],pos[3])
	_refresh()

func _remember() -> void:
	var explicit:=_folded.duplicate()
	for key in _empty_defaults: explicit.erase(key)
	s.inv.window_layout.sale={"folded":explicit,"scroll":_stock_scroll if _managing else _scroll,"filter":_filter,
		"box":[_window.position.x,_window.position.y,_window.size.x,_window.size.y]}

func _refresh() -> void:
	_locations=s.inv.sale_locations(true).slice(2) if _managing else s.inv.sale_locations()
	_guest={} if _read_only else s.trade.current()
	_prices.clear()
	_stock.clear()
	if _managing:
		_layout()
		return
	for key in _locations:
		var rows:Array=s.inv.list_at(key)
		if _empty_defaults.has(key) and rows.any(func(i): return s.inv.sellable(i)):
			_empty_defaults.erase(key)
			_folded.erase(key)
		if _initial_layout and not _folded.has(key) and (rows.is_empty() if _read_only else not rows.any(func(i): return s.inv.sellable(i))):
			_folded[key]=true
			_empty_defaults[key]=true
		rows.sort_custom(func(a,b):
			if a.y!=b.y: return a.y<b.y
			if a.x!=b.x: return a.x<b.x
			return a.id<b.id)
		for item in rows:
			if not s.inv.sellable(item): continue
			_stock.append(item)
			if not _read_only: _prices[item.id]=s.trade.offer_amount(s.inv,item.id)
	_initial_layout=false
	_layout()
	_requote()

func _frame() -> Rect2:
	var rect:=_window
	if _managing: rect.size.y=minf(rect.size.y,171.+64.*_locations.size())
	return rect

func _layout() -> void:
	_window.size=_window.size.clamp(Vector2(390,460),Vector2(930,856))
	_window.position=_window.position.clamp(Vector2(14,18),Vector2(1586,880)-_window.size)
	# Keep the confirmation row unobstructed even at the largest scale.
	if not _read_only and _window.end.y>TOTAL.position.y-8 and _window.end.x>TOTAL.position.x-8:
		_window.size.y=minf(_window.size.y, TOTAL.position.y-12-_window.position.y)
		if _window.size.y<425:
			_window.size.y=425
			_window.position.y=TOTAL.position.y-437
	var width:=104 if _read_only else 136
	_filter_rect=Rect2(_window.end.x-width-14,_window.position.y+10,width,53)
	_all_rect=Rect2(_filter_rect.position.x-108,_window.position.y+10,108,53)
	_clear_rect=Rect2(_window.end.x-172,_window.end.y-60,152,50)
	_pack_rect=Rect2(_window.position.x+14,_window.end.y-60,178,50)
	_clip.position=_window.position+Vector2(20,69)
	_clip.size=_frame().size-Vector2(40,151 if _managing else 133)
	_headers.clear()
	_grids.clear()
	var top:=0.
	for loc in _locations:
		if _managing:
			_headers[loc]=Rect2(0,top,_clip.size.x-13,62)
			top+=64.
			continue
		var dims:Vector2i=s.inv.dimensions(loc)
		var step:=clampi(floori((_clip.size.x-15)/maxi(1,dims.x)),18,roundi(_window.size.x*StockGrid.CELL/PANEL.size.x))
		_headers[loc]=Rect2(0,top,_clip.size.x-13,52)
		top+=54.
		if _folded.get(loc,false): continue
		var area:=Rect2(Vector2(0,top),Vector2(dims*step))
		_grids[loc]={"area":area,"step":step}
		top=area.end.y+13
	_end=maxf(0.,top-_clip.size.y)
	_scroll=clampf(_scroll,0.,_end)
	_redraw()

func _redraw() -> void:
	queue_redraw()
	_clip.queue_redraw()
	_over.queue_redraw()

func _stale_notice(uid:String) -> String:
	var current:Dictionary=s.inv.items.get(uid,{})
	var previous:Array=_versions.get(uid,[])
	if previous.size()<3 or previous[2].size()<6: return "刚才挑的货有变动，再挑一次吧。"
	var before:Array=previous[2]
	var label:String=s.inv.info(before[0]).get("name","所选货物")
	if not current or not s.inv.sellable(current): return label+"不在柜上了，换一件吧。"
	if before[4]!=current.get("ml",0): return label+"余量变了，再看看够不够。"
	if before[5]!=current.get("proof",0): return label+"的检测结果变了，得重新挑。"
	return label+"跟刚才不一样了，得重新挑。"

func _requote() -> void:
	if _read_only: return
	_quote=s.trade.selection(s.inv,p.sale_ids,_versions)
	if _quote.stale:
		_stale=_stale_notice(_quote.stale[0])
		for uid in _quote.stale:
			p.sale_ids.erase(uid)
			_versions.erase(uid)
		_undo.clear()
		_quote=s.trade.selection(s.inv,p.sale_ids,_versions)
	_quote.notice=_stale if _stale!="" else _sale_notice(_quote.items)
	_redraw()

func _sale_notice(items:Array) -> String:
	var tagged:=0
	var personal:=0
	var marked:=0
	var ids:=[]
	for item in items:
		ids.append(item.id)
		if item.get("order","")!="" or item.get("order_tags",[]): tagged+=1
		if item.get("personal",false): personal+=1
		if item.get("marked",false): marked+=1
	var lines:=preload("res://shop/transfer_advice.gd").gaps(s,ids)
	if lines.size()>2:
		var extra:=lines.size()-2
		lines.resize(2)
		lines.append("另有 %d 项缺货"%extra)
	if lines: lines[0]="卖出后，"+lines[0]
	if tagged: lines.append("订单标记 %d 件"%tagged)
	if personal: lines.append("自留 %d 件"%personal)
	if marked: lines.append("标记 %d 件"%marked)
	return "　·　".join(lines)

func _eligible(id:String) -> bool:
	return _prices.get(id,0)>0

func _select(ids:Array,remove:=false) -> void:
	if _read_only: return
	_undo.clear()
	_stale=""
	for id in ids:
		if remove:
			p.sale_ids.erase(id)
			_versions.erase(id)
		elif _eligible(id) and not p.sale_ids.has(id):
			p.sale_ids.append(id)
			_versions[id]=s.trade.snapshot(s.inv,id)
	_requote()

func _trim() -> void:
	if _read_only: return
	if not _undo.is_empty():
		p.sale_ids.assign(_undo)
		_undo.clear()
	elif _quote.price>_guest.get("budget",0):
		_undo=p.sale_ids.duplicate()
		while not p.sale_ids.is_empty() and _quote.price>_guest.get("budget",0):
			p.sale_ids.pop_back()
			_quote=s.trade.selection(s.inv,p.sale_ids,_versions)
	_requote()

func _submit() -> void:
	if _pending or _read_only: return
	_stale=""
	_requote()
	if _stale!="":
		_refresh()
		return
	if p.sale_ids.is_empty() or _quote.error!="" or _quote.price>_guest.get("budget",0): return
	_pending=true
	_remember()
	p.command.emit("sell_group")
	if is_inside_tree():
		_pending=false
		_refresh()

func _grid_point(item:Dictionary) -> Vector2:
	var g:Dictionary=_grids[item.loc]
	return g.area.position+Vector2(item.x,item.y)*g.step

func _mask(item:Dictionary) -> Array[Vector2i]:
	return Grid.cells(s.inv.info(item.kind).shape,Grid.orientation(item))

func _box_ids(box:Rect2) -> Array:
	var ids:=[]
	for item in _stock:
		if not _grids.has(item.loc) or not _eligible(item.id): continue
		var step:int=_grids[item.loc].step
		var origin:=_grid_point(item)
		for cell in _mask(item):
			if box.has_point(origin+(Vector2(cell)+Vector2(.5,.5))*step):
				ids.append(item.id)
				break
	return ids

func _at_pointer() -> String:
	if not _clip.get_rect().has_point(_point): return ""
	var local:=_point-_clip.position+Vector2(0,_scroll)
	for item in _stock:
		if not _grids.has(item.loc): continue
		var step:int=_grids[item.loc].step
		for cell in _mask(item):
			if Rect2(_grid_point(item)+Vector2(cell)*step,Vector2.ONE*step).has_point(local):
				return item.id
	return ""

func _click(id:String,remove:bool) -> void:
	if id=="" or not s.inv.items.has(id): return
	if _read_only:
		if not remove: p.command.emit("browse/"+s.inv.items[id].loc)
		return
	var units:Array=s.inv.stack(id)
	units.sort()
	if remove:
		units.reverse()
		for uid in units:
			if uid in p.sale_ids:
				_select([uid],true)
				return
	else:
		for uid in units:
			if _eligible(uid) and not uid in p.sale_ids:
				_select([uid])
				return
		_select(units,true)

func _scroll_by(dy:float) -> void:
	_scroll=clampf(_scroll+dy,0,_end)
	_hover=""
	_remember()
	_redraw()

func _fold_all(collapse:bool) -> void:
	_empty_defaults.clear()
	for loc in _locations: _folded[loc]=collapse
	_cursor=""
	_hover=""
	_layout()
	_remember()

func _move_cursor(delta:int) -> void:
	if _grids.is_empty() and _stock: _fold_all(false)
	var candidates:Array=[]
	var previous:=Vector3i(-1,-1,-1)
	for unit in _stock:
		if not _grids.has(unit.loc): continue
		var anchor:=Vector3i(unit.x,unit.y,_locations.find(unit.loc))
		if previous!=anchor: candidates.append(unit)
		previous=anchor
	if candidates.is_empty(): return
	var at:=candidates.find_custom(func(item):return item.id==_cursor)
	var item:Dictionary=candidates[wrapi(at+delta if at>=0 else (0 if delta>0 else -1),0,candidates.size())]
	_cursor=item.id
	var y:=_grid_point(item).y
	var h:float=_grids[item.loc].step*Grid.bounds(s.inv.info(item.kind).shape,Grid.orientation(item)).y
	if y<_scroll: _scroll_by(y-_scroll-12)
	if y+h>_scroll+_clip.size.y: _scroll_by(y+h-_scroll-_clip.size.y+12)
	_hover=item.id
	_wait=.15
	_redraw()

func _can_manage() -> bool:
	return _read_only and s.inv.sale_locations(true).size()>2

func _manager(active:bool) -> void:
	if not _can_manage() or _managing==active: return
	if active: _stock_scroll=_scroll
	_managing=active
	_scroll=0. if active else _stock_scroll
	_cursor=""
	_hover=""
	_drag=""
	_refresh()
	if active and _locations and _active_bin not in _locations: _active_bin=_locations.front()

func _toggle_private(id:String) -> void:
	if not _managing or id not in _locations: return
	s.inv.set_bin_enabled(id,not s.inv.bin_enabled(id))
	_active_bin=id
	_redraw()

func _shift_bin(delta:int) -> void:
	if not _managing: return
	var index:=_locations.find(_active_bin)
	if index<0 or index+delta<0 or index+delta>=_locations.size(): return
	s.inv.shift_bin(_active_bin,delta,true)
	_refresh()
	var rect:Rect2=_headers[_active_bin]
	if rect.position.y<_scroll: _scroll_by(rect.position.y-_scroll)
	elif rect.end.y>_scroll+_clip.size.y: _scroll_by(rect.end.y-_scroll-_clip.size.y)

func _bin_actions() -> Dictionary:
	if not _managing or _active_bin not in _locations: return {}
	var actions:={}
	var left:=_window.position.x+18
	var bottom:=_frame().end.y-67
	var width:=_window.size.x-36
	var step:=floorf(width*.22)
	if _locations.size()>1:
		actions.up=Rect2(left,bottom,step,50)
		actions.down=Rect2(left+step,bottom,step,50)
		left+=step*2
	else: step=floorf(width*.5)
	actions.name=Rect2(left,bottom,step,50)
	actions.private=Rect2(left+step,bottom,_window.end.x-18-left-step,50)
	return actions

func _manage_click() -> bool:
	var actions:=_bin_actions()
	for op in actions:
		if not actions[op].has_point(_point): continue
		match op:
			"up": _shift_bin(-1)
			"down": _shift_bin(1)
			"name": _rename_bin(_active_bin)
			"private": _toggle_private(_active_bin)
		return true
	return false

func _rename_bin(id:="kitchen") -> void:
	if not _managing or is_instance_valid(_name_edit) or id not in _headers or id in TITLES: return
	_active_bin=id
	var header:Rect2=_headers[id]
	var field:=LineEdit.new()
	_name_edit=field
	add_child(field)
	field.position=(_clip.position+header.position+Vector2(33,2-_scroll)).clamp(_clip.position,_clip.get_rect().end-Vector2(280,52))
	field.size=Vector2(280,50)
	field.max_length=8
	field.text=s.inv.bin_name(id)
	field.add_theme_font_override("font",T.FONT)
	field.add_theme_font_size_override("font_size",T.px(19))
	field.text_submitted.connect(func(title:String):
		s.inv.rename_bin(title,id)
		field.queue_free()
		_redraw())
	field.focus_exited.connect(field.queue_free)
	field.grab_focus()
	field.select_all()

func _input(event:InputEvent) -> void:
	if is_instance_valid(_name_edit):
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			_name_edit.queue_free()
			get_viewport().set_input_as_handled()
		return
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed: return
	if "shortcuts" in p and p.shortcuts.get(event.keycode)=="trade_pack" and not event.ctrl_pressed: return
	var surface:=get_viewport()
	if _can_manage() and event.keycode==KEY_M:
		if not event.echo: _manager(not _managing)
		surface.set_input_as_handled()
		return
	if _managing and event.alt_pressed and event.keycode in [KEY_UP,KEY_DOWN]:
		_shift_bin(-1 if event.keycode==KEY_UP else 1)
		surface.set_input_as_handled()
		return
	if _managing and _locations:
		if event.keycode in [KEY_UP,KEY_DOWN]:
			var current:=_locations.find(_active_bin)
			_active_bin=_locations[wrapi(current+(-1 if event.keycode==KEY_UP else 1),0,_locations.size())]
			var rect:Rect2=_headers[_active_bin]
			if rect.position.y<_scroll: _scroll_by(rect.position.y-_scroll)
			elif rect.end.y>_scroll+_clip.size.y: _scroll_by(rect.end.y-_scroll-_clip.size.y)
			_redraw()
			surface.set_input_as_handled()
			return
		if event.keycode in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
			if not event.echo: _toggle_private(_active_bin)
			surface.set_input_as_handled()
			return
	match event.keycode:
		KEY_F2:
			if not _managing: return
			_scroll_by(_headers[_active_bin].position.y-_scroll)
			_rename_bin(_active_bin)
		KEY_HOME:
			if _managing: return
			_fold_all(false)
			_scroll_by(-_scroll)
			_move_cursor(1)
		KEY_A:
			if not event.ctrl_pressed: return
			if _read_only or _managing: return
			var local:=_point-_clip.position+Vector2(0,_scroll)
			if _cursor!="" and s.inv.items.has(_cursor): local=_grid_point(s.inv.items[_cursor])
			for loc in _grids:
				if _grids[loc].area.has_point(local): _select(_box_ids(_grids[loc].area))
		KEY_UP,KEY_LEFT: _move_cursor(-1)
		KEY_DOWN,KEY_RIGHT: _move_cursor(1)
		KEY_PAGEUP,KEY_PAGEDOWN: _scroll_by(_clip.size.y*(.85 if event.keycode==KEY_PAGEDOWN else -.85))
		KEY_SPACE:
			if event.echo: return
			if _cursor=="": _move_cursor(1)
			else: _click(_cursor,event.shift_pressed)
		KEY_DELETE: _trim()
		KEY_ESCAPE:
			if _drag!="":
				_drag=""
				_redraw()
			elif _managing: _manager(false)
			else: p.command.emit("back")
		KEY_ENTER,KEY_KP_ENTER:
			if not event.echo:
				if _read_only: _click(_cursor,false)
				else: _submit()
		_: return
	surface.set_input_as_handled()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_drag=""
		_hover=""
		_redraw()

func _gui_input(event:InputEvent) -> void:
	if not event is InputEventMouse: return
	_point=event.position
	_cursor=""
	_redraw()
	if event is InputEventMouseMotion:
		if _drag=="move":
			_window.position=_start_box.position+_point-_anchor
			_layout()
		elif _drag=="resize":
			var sz:=_start_box.size+(_point-_anchor)*_resize
			_window.size=sz
			if _resize.x<0: _window.position.x=_start_box.end.x-sz.x
			if _resize.y<0: _window.position.y=_start_box.end.y-sz.y
			_layout()
		elif _drag=="scroll": _scroll_by(event.relative.y*(_end+_clip.size.y)/_clip.size.y)
		else:
			var uid:=_at_pointer()
			if uid!=_hover:
				_hover=uid
				_wait=0.
				if _hover!="" and _drag=="": p.preview.emit(s.inv.items[_hover].kind)
		return
	if not event is InputEventMouseButton: return
	if not event.pressed:
		if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
		if _drag=="box":
			if _selection_box().size.length()<5: _click(_origin,_minus)
			else: _select(_box_ids(_selection_box()),_minus)
		_drag=""
		_remember()
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		if not _frame().has_point(_point) or _drag!="": return
		_scroll_by(135*event.factor*(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))
		return
	if not event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
	if event.double_click:
		if _window.has_point(_point) and _point.y<_window.position.y+65:
			_window=PANEL
			_layout()
			_remember()
		return
	# 右键只做减选。窗口按钮不能借右键成交或清空选择。
	if event.button_index==MOUSE_BUTTON_RIGHT and (_managing or _read_only or not _clip.get_rect().has_point(_point)): return
	if _managing and _manage_click(): return
	elif (_read_only and not _managing and _clear_rect.has_point(_point)) or (not _read_only and BACK.has_point(_point)): p.command.emit("back")
	elif not _read_only and _pack_rect.has_point(_point) and _can_pack():
		_remember()
		p.command.emit("trade_pack")
	elif not _read_only and CONFIRM.has_point(_point): _submit()
	elif not _read_only and TRIM.has_point(_point): _trim()
	elif _frame().has_point(_point):
		_anchor=_point
		_start_box=_window
		var local:=_point-_window.position
		if not _managing and minf(local.x,_window.size.x-local.x)<16 and minf(local.y,_window.size.y-local.y)<16:
			_resize=(local-_window.size*.5).sign()
			_drag="resize"
		elif not _read_only and _clear_rect.has_point(_point): _select(p.sale_ids.duplicate(),true)
		elif _can_manage() and _filter_rect.has_point(_point): _manager(not _managing)
		elif not _managing and _all_rect.has_point(_point):
			_fold_all(not _grids.is_empty())
		elif not _read_only and _filter_rect.has_point(_point):
			_filter=not _filter
			_remember()
		elif local.y<65: _drag="move"
		elif _clip.get_rect().has_point(_point):
			local=_point-_clip.position+Vector2(0,_scroll)
			if local.x>_clip.size.x-14 and _end>0:
				_drag="scroll"
				return
			for key in _locations:
				if _headers[key].has_point(local):
					if _managing:
						_active_bin=key
						_redraw()
						return
					_empty_defaults.erase(key)
					_folded[key]=not _folded.get(key,false)
					_hover=""
					_layout()
					_remember()
					return
			if _read_only:
				_click(_at_pointer(),false)
				return
			# Keep the starting cell fixed while the viewport scrolls.
			_anchor=local
			_origin=_at_pointer()
			_minus=event.button_index==MOUSE_BUTTON_RIGHT or event.shift_pressed
			_drag="box"

func _selection_box() -> Rect2:
	var stop:=_point.clamp(_clip.position,_clip.get_rect().end)
	stop+=Vector2(0,_scroll)-_clip.position
	return Rect2(_anchor,stop-_anchor).abs()

func _process(delta:float) -> void:
	if _drag=="box" and _selection_box().size.length()>=5:
		var y:float=_point.y-_clip.position.y
		var edge:float=minf(y-24.,0.)+maxf(y-_clip.size.y+24.,0.)
		if (edge<0 and _scroll>0) or (edge>0 and _scroll<_end):
			_scroll_by(clampf(edge,-24.,24.)*24.*delta)
	if _hover!="" and _wait<.15 and _drag=="":
		_wait+=delta
		if _wait>=.15: _over.queue_redraw()

func _text(c:CanvasItem,at:Vector2,text:String,px:int,tone:Color,width:float,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	c.draw_string(T.FONT,at,text,align,width,T.px(px),tone)

func _button(r:Rect2,text:String,enabled:=true,accent:=false) -> void:
	var hot:=r.has_point(_point) and enabled
	var toolbar:=_managing and r.position.y>_clip.position.y
	var px:=16 if toolbar else 20
	if (hot or accent) and enabled:
		var w:=T.FONT.get_string_size(text,0,-1,T.px(px)).x
		if toolbar:
			draw_line(r.get_center()+Vector2(-w*.5,20),r.get_center()+Vector2(w*.5,20),T.PAPER,1.5)
		else:
			T.pointer(self,r.get_center()-Vector2(w*.5+12,0),T.FOCUS if hot else T.SOFT,4.)
	_text(self,r.get_center()+Vector2(-r.size.x*.5,T.px(px)*.36),text,px,T.PAPER if enabled else T.DISABLED,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _can_pack() -> bool:
	return "shortcuts" in p and p.shortcuts.values().has("trade_pack")

func _summary(items:Array) -> String:
	var counts:={}
	for item in items:
		var title:=preload("res://shop/landed_goods.gd").title(item,s.inv.info(item.kind).name)
		if s.inv.liquid(item)!="": title+=" %d mL"%item.ml
		counts[title]=counts.get(title,0)+1
	var parts:=PackedStringArray()
	for title in counts:
		parts.append(title+(" × %d"%counts[title] if counts[title]>1 else ""))
	return "　".join(parts)

func _draw_bill() -> void:
	var selected:bool=not _quote.items.is_empty()
	var budget:int=_guest.get("budget",0)
	var left:int=budget-_quote.price
	var warning:String=_stale
	if warning=="" and selected:
		warning=_quote.error if _quote.error!="" else _quote.notice
		if _quote.error=="" and _quote.items.any(func(i):return i.has("device")):
			warning+=("　" if warning!="" else "")+"整机连同零件一起交出"
	var request:String=ItemText.source(preload("res://shop/visitor_dialogue.gd").sale_line(_guest))
	var body:String=_summary(_quote.items) if selected else request
	if selected and _guest.has("lot"):
		body+="　整批加价已计入 "+T.money(_quote.lot_pay,true) if _quote.has("lot_pay") else "　再选 %d 件，多收 %d G"%[_guest.lot-_quote.items.size(),preload("res://shop/street_prices.gd").lot_pay(_guest)]
	var px:=T.px(22)
	var lines:=Reading.rows(body,850,px,T.story())
	if selected and lines.size()>1:
		var first:Dictionary=_quote.items.front()
		lines.assign(["%s等 %d 件"%[preload("res://shop/landed_goods.gd").title(first,s.inv.info(first.kind).name),_quote.items.size()]])
	var caption:="确认出售"
	if not selected and _guest.get("id")=="first":
		caption="点选或框选" if _prices.values().any(func(n):return n>0) else "柜上没货了"
	var notice:=warning!=""
	var show_budget:=str(budget)+" G" not in request
	var height:=218 if selected or notice or lines.size()>1 or show_budget else 170
	T.carbon(self,Rect2(TOTAL.position+Vector2(0,218-height),Vector2(TOTAL.size.x,height)),.965)
	if notice:
		draw_multiline_string(T.FONT,Vector2(661,683),warning,0,854,T.px(21),2,T.RUST)
	elif not selected and lines.size()>1:
		draw_multiline_string(T.story(),Vector2(661,679),request,0,854,px,2,T.PAPER)
	else:
		draw_string(T.story(),Vector2(661,688 if height==218 else 749),lines.front() if lines else "",0,850,px,T.PAPER)
	if selected:
		var summary:="预算 "+T.money(budget)
		if left>=0: summary+="　余 "+T.money(left)
		if _quote.has("premiums"):
			var extra:=0
			for value in _quote.premiums.values(): extra+=int(value)
			summary="预算 %d G　含夜货加价 %d G"%[budget,extra]
		_text(self,Vector2(661,753),summary,18,T.SOFT,482)
		_text(self,Vector2(1138,753),"%d 件"%_quote.items.size(),19,T.PAPER,135,HORIZONTAL_ALIGNMENT_RIGHT)
		_text(self,Vector2(1280,753),T.money(_quote.price),30,T.RUST if left<0 else T.GOLD,236,HORIZONTAL_ALIGNMENT_RIGHT)
	elif not notice and show_budget:
		_text(self,Vector2(660,760),"预算 "+T.money(budget),18,T.SOFT,852,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(655,777),Vector2(1520,777),T.RULE,1)
	_button(BACK,"返回")
	if left<0 or not _undo.is_empty(): _button(TRIM,"撤销减选" if not _undo.is_empty() else "移除超额商品")
	if selected or caption!="确认出售":
		_button(CONFIRM,caption,selected and left>=0 and _quote.error=="" and not _pending,true)

func _draw() -> void:
	if not p: return
	T.carbon(self,_frame(),.96 if T.deep else .86)
	draw_string(T.display(),_window.position+Vector2(25,34+T.px(23)*.36),"管理副柜" if _managing else ("库存" if _read_only else "选货"),0,207,T.px(23),T.PAPER)
	if _managing:
		_button(_filter_rect,"完成")
		var actions:=_bin_actions()
		if actions.has("up"):
			_button(actions.up,"上移",_active_bin!=_locations.front())
			_button(actions.down,"下移",_active_bin!=_locations.back())
		if actions.has("name"):
			_button(actions.name,"改名")
			_button(actions.private,"设为私用" if s.inv.bin_enabled(_active_bin) else "恢复售货")
		return
	_button(_all_rect,"折叠" if not _grids.is_empty() else "展开")
	if _read_only:
		if _can_manage(): _button(_filter_rect,"管理")
		_button(_clear_rect,"关闭")
		return
	_button(_filter_rect,"标出可卖" if not _filter else "显示全部")
	if p.sale_ids: _button(_clear_rect,"清空选择")
	if _can_pack(): _button(_pack_rect,KeyMap.hint(KEY_TAB,"背包",p.show_keys))
	_draw_bill()

func _draw_stock() -> void:
	if not s: return
	var offset:=Vector2(0,-_scroll)
	for loc in _locations:
		var header:Rect2=_headers[loc]
		var amount:=0
		var matches:=0
		for item in _stock:
			if item.loc!=loc: continue
			if not _read_only and item.id in p.sale_ids: amount+=1
			matches+=1
		var at:=header.position+offset
		var cabinet:bool=loc not in TITLES
		var title:String=s.inv.bin_name(loc) if cabinet else TITLES[loc]
		if _managing:
			var selected:bool=loc==_active_bin
			if selected: _clip.draw_line(at+Vector2(1,11),at+Vector2(1,51),T.PAPER,2.)
			var private_bin:bool=not s.inv.bin_enabled(loc)
			_text(_clip,at+Vector2(16,40),title,18,T.PAPER if selected else T.SOFT,header.size.x-(92 if private_bin else 22))
			if private_bin: _text(_clip,at+Vector2(0,40),"私用",16,T.SOFT,header.size.x-8,HORIZONTAL_ALIGNMENT_RIGHT)
			continue
		var count:="%d/%d 件"%[amount,matches] if amount else "%d 件"%matches
		var count_width:=T.FONT.get_string_size(count,0,-1,T.px(16)).x
		var prefix:="＋ " if _folded.get(loc,false) else ""
		_text(_clip,at+Vector2(4,35),prefix+title,18,T.PAPER,header.size.x-count_width-20)
		_text(_clip,at+Vector2(0,35),count,16,T.SOFT,header.size.x-8,HORIZONTAL_ALIGNMENT_RIGHT)
		if not _grids.has(loc): continue
		var g:Dictionary=_grids[loc]
		var area:Rect2=g.area
		area.position+=offset
		var dims:Vector2i=s.inv.dimensions(loc)
		StockGrid.background(_clip,area,dims,g.step,T.deep)
		if loc=="bag" and s.inv.extra_slots>0:
			var extra:int=s.inv.extra_slots
			var start:Vector2=area.position+Vector2(extra,dims.y-1)*g.step
			_clip.draw_rect(Rect2(start,Vector2((dims.x-extra)*g.step,g.step)),T.DEEP)
	var seen:={}
	var pending:=_box_ids(_selection_box()) if _drag=="box" else []
	for item in _stock:
		if not _grids.has(item.loc): continue
		var origin:=_grid_point(item)+offset
		if seen.has(origin): continue
		seen[origin]=true
		var step:int=_grids[item.loc].step
		var units:Array=s.inv.stack(item.id)
		var selected:=0 if _read_only else units.filter(func(uid):return uid in p.sale_ids).size()
		var focus:bool=item.id==_hover or item.id==_cursor or item.id in pending
		var available:=_eligible(item.id)
		var alpha:=1. if _read_only or available or not _filter else .25
		var shape:String=s.inv.info(item.kind).shape
		var mask:=_mask(item)
		var active:=selected>0 or focus
		StockGrid.footprint(_clip,origin,mask,step,active,item)
		var light:=StockGrid.light(active,_hover!="" or _cursor!="")
		Icons.draw_pack(_clip,item.kind,origin,shape,Grid.orientation(item),step,Color(light,light,light,alpha))
		var mark:=origin+Vector2(mask[0])*step
		if selected: StockGrid.selected(_clip,mark,step)
		if item.get("order","")!="" or item.get("order_tags",[]):
			var tag:=mark+Vector2(4,4)
			_clip.draw_colored_polygon(PackedVector2Array([tag,tag+Vector2(21,0),tag+Vector2(0,21)]),T.PAPER)
		if item.get("personal",false): _clip.draw_circle(mark+Vector2(9,step-9),5,T.GOLD)
		StockGrid.quantity(_clip,mark,step,units.size(),selected)
	if _drag=="box":
		var box:=_selection_box()
		box.position+=offset
		_clip.draw_rect(box,Color(T.FOCUS,.09))
		_clip.draw_rect(box,T.FOCUS,false,1.5)
	if _end>0:
		var fraction:=_clip.size.y/(_clip.size.y+_end)
		_clip.draw_rect(Rect2(_clip.size.x-6,0,3,_clip.size.y),T.RULE)
		_clip.draw_rect(Rect2(_clip.size.x-7,fraction*_scroll,5,_clip.size.y*fraction),T.SOFT)

func _draw_overlay() -> void:
	if not s or _hover=="" or _wait<.15 or _drag!="" or not s.inv.items.has(_hover): return
	var item:Dictionary=s.inv.items[_hover]
	var info:Dictionary=s.inv.info(item.kind)
	var amount:int=s.inv.stack(_hover).size()
	if not _grids.has(item.loc): return
	var fields:=ItemText.facts(s.inv,item)
	var offer:=""
	if _read_only:
		offer=KeyMap.hint(KEY_ENTER,"打开"+(TITLES[item.loc] if item.loc in TITLES else "货柜"),p.show_keys)
	else:
		if _eligible(_hover):
			offer="出价 "+ItemText.price(_prices[_hover])
			var adjustment:=preload("res://shop/street_prices.gd").quote_note(s.inv,item,_guest)
			var night:int=s.trade.night_bonus(item,_guest)
			if adjustment!="" and not (night and _guest.get("placard",{}).get("mode")=="feature"): fields.append(adjustment)
			var bonus:int=s.trade.display_bonus(s.inv,item,_guest)
			if bonus>0: fields.append("主柜陈列 · 出价已加 %d%%"%bonus)
			if night: fields.append("昨夜取料 · 出价已加 %d G"%night)
		else: offer="不收这件"
	var flags:=ItemText.order_notes(s,item)
	if item.get("personal",false): flags.append("自留")
	var held:String=s.trade.held_for(_hover)
	if held!="": flags.append("留给"+held)
	var needed:String=s.facilities.tracked_hint(s,item.kind)
	if needed!="": flags.append(needed)
	var costs:=ItemText.prices(s.inv,item)
	if _read_only:
		costs.push_front(ItemText.weight(s.inv.grams_of(item)*amount))
		if item.has("device") or item.has("sewn"): costs.append(ItemText.detail(info,item))
	var title:=preload("res://shop/landed_goods.gd").title(item,info.name)+(" × %d"%amount if amount>1 else "")
	if _cursor==item.id: accessibility_description="　".join([title,offer]+fields+flags+costs)
	var width:=524.
	var px:=T.px(19)
	var header:=ItemText.wrap_fields([title,offer],T.FONT,T.px(23),width)
	var facts:=ItemText.wrap_fields(fields,T.FONT,px,width)
	var cautions:=ItemText.wrap_fields(flags,T.FONT,px,width)
	var context:=ItemText.wrap_fields(costs,T.FONT,px,width)
	var stride:=px+10
	var height:=52+header.size()*(T.px(23)+10)+(facts.size()+cautions.size()+context.size())*stride
	var y:=_clip.position.y+_grid_point(item).y-_scroll
	var x:=_window.end.x+12
	var sheet:=Vector2(width+48,height)
	if x+sheet.x>1556: x=maxf(44.,_window.position.x-sheet.x-12.)
	var floor_y:=856. if _read_only else TOTAL.position.y-12.
	var pos:=Vector2(x,clampf(y,34.,maxf(34.,floor_y-height)))
	T.carbon(_over,Rect2(pos,sheet),.985)
	var at:=pos+Vector2(24,29+T.px(23)*.65)
	_over.draw_string(T.FONT,at,title,0,width,T.px(23),T.PAPER)
	if offer!="":
		at.y+=(header.size()-1)*(T.px(23)+10)
		_over.draw_string(T.FONT,at,offer,HORIZONTAL_ALIGNMENT_RIGHT,width,T.px(23),T.GOLD if _eligible(_hover) else T.SOFT)
	at.y+=9
	for group in [[facts,T.PAPER],[cautions,T.RUST],[context,T.SOFT]]:
		for row in group[0]:
			at.y+=stride
			_over.draw_string(T.FONT,at,row,0,width,px,group[1])
