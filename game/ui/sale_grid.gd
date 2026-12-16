extends Control
## Read-only projection of real inventory anchors. Only the trade command
## commits units, so reversing a selection never has to undo inventory writes.
const T=preload("res://ui/theme.gd")
const Grid=preload("res://pack/grid.gd")
const Icons=preload("res://ui/icons.gd")
const ItemText=preload("res://ui/item_text.gd")
const LOCATIONS:=["bag","shelf","kitchen"]
const TITLES:={"bag":"背包","shelf":"主陈列柜","kitchen":"副柜"}
const EXCLUDED:=["open_plate","shades","disc_seat"]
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
var _headers:Dictionary={}
var _grids:Dictionary={}
var _stock:Array=[]
var _prices:Dictionary={}
var _quote:Dictionary={}
var _guest:Dictionary={}
var _scroll:=0.
var _end:=0.
var _filter:=true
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

func setup(panel) -> void:
	p=panel
	s=p.s
	size=Vector2(1600,900)
	p.add_child(self)
	mouse_filter=Control.MOUSE_FILTER_STOP
	_clip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_clip.clip_contents=true
	_clip.draw.connect(_draw_stock)
	add_child(_clip)
	_over.size=size
	_over.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_overlay)
	add_child(_over)
	var memory=s.inv.window_layout.get("sale",{})
	if memory is Dictionary:
		if memory.get("folded") is Dictionary:
			for key in LOCATIONS: _folded[key]=memory.folded.get(key,false)==true
		_filter=memory.get("filter",true)==true
		if str(memory.get("scroll")).is_valid_float(): _scroll=maxf(0.,float(memory.scroll))
		var pos=memory.get("box",[])
		if pos is Array and pos.size()==4 and pos.all(func(n):return (n is float or n is int) and is_finite(n)):
			_window=Rect2(pos[0],pos[1],pos[2],pos[3])
	_refresh()
	# A first visit should reveal a matching shelf even when a large backpack
	# fills the viewport. Subsequent visits keep the player's own scroll.
	if not memory is Dictionary or not memory.has("scroll"):
		for item in _stock:
			if not _grids.has(item.loc) or item.kind!=_guest.get("kind","") or not _eligible(item.id): continue
			var bottom:float=_grid_point(item).y+_grids[item.loc].step*Grid.bounds(s.inv.info(item.kind).shape,item.rot).y
			if bottom>_clip.size.y: _scroll=clampf(bottom-_clip.size.y+15.,0.,_end)
			break

func _remember() -> void:
	s.inv.window_layout.sale={"folded":_folded.duplicate(),"scroll":_scroll,"filter":_filter,
		"box":[_window.position.x,_window.position.y,_window.size.x,_window.size.y]}

func _refresh() -> void:
	_guest=s.trade.current()
	_prices.clear()
	_stock.clear()
	for key in LOCATIONS:
		var rows:Array=s.inv.list_at(key)
		rows.sort_custom(func(a,b):
			if a.y!=b.y: return a.y<b.y
			if a.x!=b.x: return a.x<b.x
			return a.id<b.id)
		for item in rows:
			if item.kind in EXCLUDED or item.home!="": continue
			_stock.append(item)
			_prices[item.id]=s.trade.unit_offer(s.inv,item.id)
	_layout()
	_requote()

func _layout() -> void:
	_window.size=_window.size.clamp(Vector2(390,460),Vector2(930,856))
	_window.position=_window.position.clamp(Vector2(14,18),Vector2(1586,880)-_window.size)
	# Keep the confirmation row unobstructed even at the largest scale.
	if _window.end.y>TOTAL.position.y-8 and _window.end.x>TOTAL.position.x-8:
		_window.size.y=minf(_window.size.y, TOTAL.position.y-12-_window.position.y)
		if _window.size.y<425:
			_window.size.y=425
			_window.position.y=TOTAL.position.y-437
	_filter_rect=Rect2(_window.end.x-201,_window.position.y+10,179,53)
	_clear_rect=Rect2(_window.end.x-148,_window.end.y-60,118,50)
	_clip.position=_window.position+Vector2(20,69)
	_clip.size=_window.size-Vector2(40,133)
	_headers.clear()
	_grids.clear()
	var top:=0.
	for loc in LOCATIONS:
		var dims:Vector2i=s.inv.dimensions(loc)
		var step:=clampi(floori((_clip.size.x-15)/maxi(1,dims.x)),37,roundi(_window.size.x*.097))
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

func _requote() -> void:
	_quote=s.trade.selection(s.inv,p.sale_ids)
	_quote.notice=_sale_notice(_quote.items) if _quote.error=="" else ""
	_redraw()

func _sale_notice(items:Array) -> String:
	var notes:=PackedStringArray()
	var counts:={"water":0,"meal":0,"beef":0}
	var personal:=0
	var tagged:=0
	for item in items:
		if item.get("personal",false): personal+=1
		if item.get("order","")!="": tagged+=1
		elif counts.has(item.kind): counts[item.kind]+=1
	# Match the evening settlement, including the fallback to canned food.
	var food:int=counts.meal+counts.beef
	var hungry:bool=food>0 and food==s.inv.count_kind("meal")+s.inv.count_kind("beef")
	var thirsty:bool=counts.water>0 and counts.water==s.inv.count_kind("water")
	if hungry or thirsty:
		notes.append("今晚缺餐缺水" if hungry and thirsty else ("今晚缺餐" if hungry else "今晚缺水"))
	if personal: notes.append("自留 %d 件"%personal)
	var risks:Array=s.market.risks(s,items,true)
	if risks.is_empty():
		if tagged: notes.append("订单标记 %d 件"%tagged)
		return "　·　".join(notes)
	var first:Dictionary=risks.front()
	var refund:=0
	for risk in risks: refund+=int(risk.deposit)
	var terms:="　逾期退 %d G"%refund if refund else ""
	var order:String="第 %d 日　%s缺 %d 份"%[first.due,first.name,first.after]
	if risks.size()>1: order="第 %d 日起　%d 笔订单缺货"%[first.due,risks.size()]
	else:
		var goods:String=s.inv.info(first.kind).name
		if T.FONT.get_string_size(order+goods+terms,0,-1,T.px(22)).x<=854: order+=goods
	order+=terms
	return order+("\n"+"　·　".join(notes) if notes.size() else "")

func _eligible(id:String) -> bool:
	return _prices.get(id,0)>0

func _select(ids:Array,remove:=false) -> void:
	_undo.clear()
	for id in ids:
		if remove: p.sale_ids.erase(id)
		elif _eligible(id) and not p.sale_ids.has(id): p.sale_ids.append(id)
	_requote()

func _trim() -> void:
	if not _undo.is_empty():
		p.sale_ids.assign(_undo)
		_undo.clear()
	elif _quote.price>_guest.get("budget",0):
		_undo=p.sale_ids.duplicate()
		while not p.sale_ids.is_empty() and _quote.price>_guest.get("budget",0):
			p.sale_ids.pop_back()
			_quote=s.trade.selection(s.inv,p.sale_ids)
	_requote()

func _submit() -> void:
	if _pending: return
	_requote()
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
	if id=="": return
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

func _move_cursor(delta:int) -> void:
	var candidates:=_stock.filter(func(item):return _grids.has(item.loc) and _eligible(item.id))
	if candidates.is_empty(): return
	var at:=candidates.find_custom(func(item):return item.id==_cursor)
	var item:Dictionary=candidates[wrapi(at+delta,0,candidates.size())]
	_cursor=item.id
	var y:=_grid_point(item).y
	var h:float=_grids[item.loc].step*Grid.bounds(s.inv.info(item.kind).shape,item.rot).y
	if y<_scroll: _scroll_by(y-_scroll-12)
	if y+h>_scroll+_clip.size.y: _scroll_by(y+h-_scroll-_clip.size.y+12)
	_hover=item.id
	_wait=.15
	_redraw()

func _rename_bin() -> void:
	if is_instance_valid(_name_edit): return
	var header:Rect2=_headers.kitchen
	var field:=LineEdit.new()
	_name_edit=field
	add_child(field)
	field.position=(_clip.position+header.position+Vector2(33,2-_scroll)).clamp(_clip.position,_clip.get_rect().end-Vector2(280,52))
	field.size=Vector2(280,50)
	field.max_length=8
	field.text=s.inv.bin_name()
	field.add_theme_font_override("font",T.FONT)
	field.add_theme_font_size_override("font_size",T.px(19))
	field.text_submitted.connect(func(title:String):
		s.inv.rename_bin(title)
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
	var surface:=get_viewport()
	match event.keycode:
		KEY_F2:
			_scroll_by(_headers.kitchen.position.y-_scroll)
			_rename_bin()
		KEY_A:
			if not event.ctrl_pressed: return
			var local:=_point-_clip.position+Vector2(0,_scroll)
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
			else: p.command.emit("back")
		KEY_ENTER,KEY_KP_ENTER:
			if not event.echo: _submit()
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
		if _drag=="box":
			if _point.distance_to(_anchor)<5: _click(_origin,_minus)
			else: _select(_box_ids(_selection_box()),_minus)
		_drag=""
		_remember()
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		_scroll_by(135*event.factor*(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))
		return
	if not event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
	if event.double_click:
		if _window.has_point(_point) and _point.y<_window.position.y+65:
			_window=PANEL
			_layout()
			_remember()
		return
	if BACK.has_point(_point): p.command.emit("back")
	elif CONFIRM.has_point(_point): _submit()
	elif TRIM.has_point(_point): _trim()
	elif _window.has_point(_point):
		_anchor=_point
		_start_box=_window
		var local:=_point-_window.position
		if minf(local.x,_window.size.x-local.x)<16 and minf(local.y,_window.size.y-local.y)<16:
			_resize=(local-_window.size*.5).sign()
			_drag="resize"
		elif _clear_rect.has_point(_point): _select(p.sale_ids.duplicate(),true)
		elif _filter_rect.has_point(_point):
			_filter=not _filter
			_remember()
		elif local.y<65: _drag="move"
		elif _clip.get_rect().has_point(_point):
			local=_point-_clip.position+Vector2(0,_scroll)
			if local.x>_clip.size.x-14 and _end>0:
				_drag="scroll"
				return
			for key in LOCATIONS:
				if _headers[key].has_point(local):
					if key=="kitchen" and (event.button_index==MOUSE_BUTTON_RIGHT or local.x>_headers[key].size.x-77):
						_rename_bin()
						return
					_folded[key]=not _folded.get(key,false)
					_layout()
					_remember()
					return
			_origin=_at_pointer()
			_minus=event.button_index==MOUSE_BUTTON_RIGHT or event.shift_pressed
			_drag="box"

func _selection_box() -> Rect2:
	var stop:=_point.clamp(_clip.position,_clip.get_rect().end)
	var box:=Rect2(_anchor,stop-_anchor).abs()
	box.position+=Vector2(0,_scroll)-_clip.position
	return box

func _process(delta:float) -> void:
	if _hover!="" and _wait<.15 and _drag=="":
		_wait+=delta
		if _wait>=.15: _over.queue_redraw()

func _text(c:CanvasItem,at:Vector2,text:String,px:int,tone:Color,width:float,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	c.draw_string(T.FONT,at,text,align,width,T.px(px),tone)

func _button(r:Rect2,text:String,enabled:=true,accent:=false) -> void:
	var hot:=r.has_point(_point) and enabled
	if (hot or accent) and enabled:
		var w:=T.FONT.get_string_size(text,0,-1,T.px(20)).x
		T.pointer(self,r.get_center()-Vector2(w*.5+12,0),T.FOCUS if hot else T.SOFT,4.)
	_text(self,r.get_center()+Vector2(-r.size.x*.5,T.px(20)*.36),text,20,T.PAPER if enabled else T.DISABLED,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	if not p: return
	T.carbon(self,_window,.95 if T.deep else .91)
	_text(self,_window.position+Vector2(25,43),"库存",23,T.PAPER,207)
	_button(_filter_rect,"只看匹配" if not _filter else "显示全部")
	_button(_clear_rect,"清空选择",not p.sale_ids.is_empty())
	if p.show_keys: _text(self,Vector2(_window.position.x+20,_window.end.y-28),"右键减选",17,T.SOFT,_window.size.x-167)
	T.carbon(self,TOTAL,.96)
	var blocked:bool=_quote.error!="" and not p.sale_ids.is_empty()
	var notice:String=_quote.error if blocked else _quote.notice
	if notice!="":
		draw_multiline_string(T.FONT,Vector2(661,677),notice,0,854,T.px(22),2,T.RUST)
	else:
		draw_multiline_string(T.story(),Vector2(661,677),ItemText.source(_guest.get("line","")),0,854,T.px(20),2,T.PAPER)
	var left:int=int(_guest.get("budget",0))-_quote.price
	_text(self,Vector2(660,766),"预算 %d G"%_guest.get("budget",0),18,T.SOFT,220)
	if left>=0 and _quote.price>0: _text(self,Vector2(888,766),"剩 %d G"%left,18,T.SOFT,207)
	_text(self,Vector2(1102,766),"已选 %d 件"%p.sale_ids.size(),18,T.PAPER,182)
	_text(self,Vector2(1286,766),"%d G"%_quote.price,24,T.RUST if left<0 else T.GOLD,230,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(655,778),Vector2(1520,778),T.RULE,1)
	_button(BACK,"返回")
	if left<0 or not _undo.is_empty(): _button(TRIM,"撤销减选" if not _undo.is_empty() else "移除超额")
	_button(CONFIRM,"确认出售",not p.sale_ids.is_empty() and left>=0 and _quote.error=="" and not _pending,true)

func _draw_stock() -> void:
	if not s: return
	var offset:=Vector2(0,-_scroll)
	for loc in LOCATIONS:
		var header:Rect2=_headers[loc]
		var amount:=0
		var matches:=0
		for item in _stock:
			if item.loc!=loc: continue
			if item.id in p.sale_ids: amount+=1
			if _eligible(item.id): matches+=1
		var at:=header.position+offset
		var title:String=s.inv.bin_name() if loc=="kitchen" else TITLES[loc]
		var margin:=82 if loc=="kitchen" else 10
		_text(_clip,at+Vector2(4,35),("＋   " if _folded.get(loc,false) else "－   ")+title,18,T.PAPER,header.size.x-margin-107)
		if amount or matches: _text(_clip,at+Vector2(0,35),"已选 %d"%amount if amount else "可售 %d"%matches,16,T.SOFT,header.size.x-margin,HORIZONTAL_ALIGNMENT_RIGHT)
		if loc=="kitchen": _text(_clip,at+Vector2(0,35),"改名",16,T.SOFT,header.size.x-8,HORIZONTAL_ALIGNMENT_RIGHT)
		if not _grids.has(loc): continue
		var g:Dictionary=_grids[loc]
		var area:Rect2=g.area
		area.position+=offset
		_clip.draw_rect(area,Color("121415"))
		for col in range(0,roundi(area.size.x)+1,g.step):
			var start:=area.position+Vector2(col,0)
			_clip.draw_line(start,start+Vector2(0,area.size.y),T.RULE,1)
		for row in range(0,roundi(area.size.y)+1,g.step):
			var start:=area.position+Vector2(0,row)
			_clip.draw_line(start,start+Vector2(area.size.x,0),T.RULE,1)
	var seen:={}
	var pending:=_box_ids(_selection_box()) if _drag=="box" else []
	for item in _stock:
		if not _grids.has(item.loc): continue
		var origin:=_grid_point(item)+offset
		if seen.has(origin): continue
		seen[origin]=true
		var step:int=_grids[item.loc].step
		var units:Array=s.inv.stack(item.id)
		var selected:=units.filter(func(uid):return uid in p.sale_ids).size()
		var focus:bool=item.id==_hover or item.id==_cursor or item.id in pending
		var available:=_eligible(item.id)
		var alpha:=1. if available or not _filter else .25
		var shape:String=s.inv.info(item.kind).shape
		var mask:=_mask(item)
		for cell in mask:
			var block:=Rect2(origin+Vector2(cell)*step,Vector2.ONE*step)
			_clip.draw_rect(block.grow(-1),Color("46504b" if selected else "202223"))
			if selected or focus: _clip.draw_rect(block.grow(-1),T.PAPER if focus else T.MINT,false,2)
		Icons.draw_pack(_clip,item.kind,origin,shape,Grid.orientation(item),step,Color(1,1,1,alpha))
		var mark:=origin+Vector2(mask[0])*step
		if selected:
			_clip.draw_circle(mark+Vector2(10,10),7,T.PAPER)
			_clip.draw_circle(mark+Vector2(10,10),3,T.INK)
		if item.get("order","")!="" or item.get("personal",false):
			_clip.draw_rect(Rect2(mark+Vector2(step-11,2),Vector2(8,15)),T.GOLD)
		if units.size()>1: _text(_clip,mark+Vector2(1,step-3),"%d/%d"%[selected,units.size()],14,T.PAPER,step-2,HORIZONTAL_ALIGNMENT_RIGHT)
	if _drag=="box":
		var box:=_selection_box()
		box.position+=offset
		_clip.draw_rect(box,Color(T.PAPER,.09))
		_clip.draw_rect(box,T.PAPER,false,1.5)
	if _end>0:
		var fraction:=_clip.size.y/(_clip.size.y+_end)
		_clip.draw_rect(Rect2(_clip.size.x-6,0,3,_clip.size.y),T.RULE)
		_clip.draw_rect(Rect2(_clip.size.x-7,fraction*_scroll,5,_clip.size.y*fraction),T.SOFT)

func _draw_overlay() -> void:
	if not s or _hover=="" or _wait<.15 or _drag!="" or not s.inv.items.has(_hover): return
	var item:Dictionary=s.inv.items[_hover]
	var info:Dictionary=s.inv.info(item.kind)
	var amount:int=s.inv.stack(_hover).size()
	var cost:int=s.inv.purchase_price(_hover)
	var lines:=PackedStringArray([" · ".join(info.tags),"%s　品质 %d"%[ItemText.weight(s.inv.grams_of(item)*amount),item.q]])
	if cost>=0: lines.append("购入价 %d G"%cost)
	if item.get("order","")!="": lines.append("订单标记 · 仍可出售")
	if item.get("personal",false): lines.append("自留")
	if _eligible(_hover):
		var bell:Dictionary=s.harbor.lines.preview(_guest,[item])
		if not bell.is_empty(): lines.append("可挂上"+s.harbor.lines.SITES[bell.site].name+"的夜班吊绳")
	var hint:String=s.facilities.tracked_hint(s,item.kind)
	if hint!="": lines.append(hint)
	lines.append("基价 %d G　 "%info.price+("出价 %d G"%_prices[_hover] if _eligible(_hover) else "不符合需求"))
	var pos:=Vector2(_window.position.x+17,_point.y+21)
	if _cursor!="": pos=_window.end-Vector2(490,330)
	var stride:=float(T.px(19)+10)
	var height:=84+stride*(lines.size()+3)
	if pos.y+height>875 and _cursor=="": pos.y=_point.y-height-18
	pos=pos.clamp(Vector2(28,24),Vector2(1096,875-height))
	if Rect2(pos,Vector2(470,height)).intersects(TOTAL): pos.y=TOTAL.position.y-height-12
	T.carbon(_over,Rect2(pos,Vector2(470,height)),1.)
	_text(_over,pos+Vector2(20,41),info.name+(" × %d"%amount if amount>1 else ""),21,T.PAPER,429)
	for i in lines.size():
		var tone:=T.GOLD if i==lines.size()-1 and _eligible(_hover) else T.PAPER
		_text(_over,pos+Vector2(20,81+i*stride),lines[i],18,tone,430)
	_over.draw_multiline_string(T.FONT,pos+Vector2(20,81+lines.size()*stride),ItemText.detail(info,item),0,428,T.px(17),3,T.SOFT)
