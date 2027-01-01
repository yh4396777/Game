extends Control
## Read-only projection of real inventory anchors. Only the trade command
## commits units, so reversing a selection never has to undo inventory writes.
const Study=preload("res://ui/charcoal.gd")
const T=preload("res://ui/theme.gd")
const Grid=preload("res://pack/grid.gd")
const StockGrid=preload("res://ui/stock_grid.gd")
const KeyMap=preload("res://ui/keymap.gd")
const Icons=preload("res://ui/icons.gd")
const ItemText=preload("res://ui/item_text.gd")
const Reading=preload("res://ui/reading.gd")
const Prices=preload("res://shop/street_prices.gd")
const Count=preload("res://ui/count_entry.gd")
var _locations:Array=[]
const TITLES:={"bag":"随身包","shelf":"主陈列柜"}
const MAT=preload("res://art/cash_mat.png")
const COVER=preload("res://art/chart_wallet.png")
const PANEL:=Rect2(34,42,564,814)
const TOTAL:=Rect2(630,637,920,218)
const CONFIRM:=Rect2(1326,787,208,59)
const TRIM:=Rect2(1010,787,268,59)
const UNITS:=Rect2(1066,787,156,59)
const BACK:=Rect2(653,787,151,59)
const Till=preload("res://world/till_view.gd")
const Goods=preload("res://ui/till_goods.gd")
const Props=preload("res://ui/counter_props.gd")
const Shelf=preload("res://ui/counter_shelf.gd")
var _shelf:=Shelf.new()
var _comparing:=false
var _compare_at:=0
var _register_key:=Vector2.ZERO
const GLASS:=Till.GLASS
const KEYS:=Rect2(1302,465,171,103)
const TRAY:=Rect2(652,558,578,128)
var _tray:Array[Rect2]=[]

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
var _next_lot:=0
var _entry:Count
var _written:={}
var _count_issue:=""
var _count_quote:={}
var _mixed_material:=false
var _mixed_origin:=false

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
	# 翻包再回来仍认得手挑和补入。换客、重开买卖时只认这一次的原件快照。
	if not read_only:
		var marks:Dictionary=p.get_meta("sale_count_marks",{})
		if is_same(marks.get("versions"),_versions): _written=marks.written
		p.set_meta("sale_count_marks",{"versions":_versions,"written":_written})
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
	if not read_only and (p.get_meta("shelf_turn",false) or (p.get_meta("prefer_rack",false) and s.flow.modern)):
		if p.has_meta("shelf_turn"): p.remove_meta("shelf_turn")
		_shelf.open(self,true)

func _remember() -> void:
	var explicit:=_folded.duplicate()
	for key in _empty_defaults: explicit.erase(key)
	if _read_only and p.get("counter_tools") and _window==Rect2(34,42,564,604):
		s.inv.window_layout.sale={"folded":explicit,"scroll":_stock_scroll if _managing else _scroll,"filter":_filter,
			"box":[PANEL.position.x,PANEL.position.y,PANEL.size.x,PANEL.size.y]}
		return
	if _guest.has("shift_limit"):
		# 代买只看主柜，不改动日常选货时各柜的开合和阅读位置。
		return
	s.inv.window_layout.sale={"folded":explicit,"scroll":_stock_scroll if _managing else _scroll,"filter":_filter,
		"box":[_window.position.x,_window.position.y,_window.size.x,_window.size.y]}

func _refresh() -> void:
	_locations=s.inv.sale_locations(true).slice(2) if _managing else s.inv.sale_locations()
	_guest={} if _read_only else s.trade.current()
	var batch:=_guest.has("shift_limit")
	var free:=Prices.batch_stock(s) if batch else {}
	if batch:
		_locations=["shelf"]
		if _initial_layout:
			_folded.erase("shelf")
			_scroll=0.
			_filter=true
	_prices.clear()
	_stock.clear()
	_mixed_material=false
	_mixed_origin=false
	var sample:Dictionary={}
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
			if not _read_only:
				var permitted:bool=not batch or free.has(item.id)
				if _guest.has("neighbour"): permitted=s.local_trade.saleable(s,_guest.neighbour,item)
				_prices[item.id]=s.trade.offer_amount(s.inv,item.id) if permitted else 0.
			if batch and item.kind==_guest.kind and _eligible(item.id):
				if sample.is_empty(): sample=item
				_mixed_material=_mixed_material or item.get("material","")!=sample.get("material","")
				_mixed_origin=_mixed_origin or item.get("origin","")!=sample.get("origin","")
	_initial_layout=false
	_layout()
	_requote()

func _frame() -> Rect2:
	if _shelf.active: return Shelf.AREA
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
	_filter_rect=Rect2(_window.end.x-width-(29 if _window.size.x>=465. else 14),_window.position.y+10,width,53)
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
	if _guest.has("shift_limit"):
		if current.loc!="shelf": return label+"撤下主柜了，看看剩下的货吧。"
		if current.get("marked",false) or current.get("personal",false) or current.get("lock",false):
			return "有%s要留用，已从这笔买卖里拿掉。"%label
		if not Prices.batch_stock(s).has(uid): return "有%s要留给别人，先看看剩下的货。"%label
	if before[4]!=current.get("ml",0): return label+"余量变了，再看看够不够。"
	if before[5]!=current.get("proof",0): return label+"的检测结果变了，得重新挑。"
	return label+"跟刚才不一样了，得重新挑。"

func _requote() -> void:
	if _read_only: return
	_quote=s.trade.selection(s.inv,p.sale_ids,_versions,s)
	if _quote.stale:
		_stale=_stale_notice(_quote.stale[0])
		for uid in _quote.stale:
			p.sale_ids.erase(uid)
			_versions.erase(uid)
			_written.erase(uid)
		_undo.clear()
		_quote=s.trade.selection(s.inv,p.sale_ids,_versions,s)
	_tray=Goods.place(_quote.items,TRAY)
	_shelf.refresh(self)
	_quote.notice=_stale if _stale!="" else _sale_notice(_quote.items)
	_next_lot=0
	if _guest.has("shift_limit") and _stale=="" and (_quote.items.is_empty() or _quote.error==""):
		var limit:=mini(_guest.shift_limit,_prices.values().filter(func(v):return v>0).size())
		_next_lot=Prices.next_batch(_quote.items.size(),limit)
		accessibility_description=_batch_line()+"　合计 "+T.money(_quote.price)
	elif _guest.has("shift_limit"): accessibility_description=_stale if _stale!="" else _quote.error
	elif _quote.items:
		accessibility_description=_summary(_quote.items)+"　合计 "+T.money(_quote.price)+"　"+(_quote.error if _quote.error!="" else _quote.notice)
	else: accessibility_description=_stale
	_redraw()

func _writing()->bool:
	return is_instance_valid(_entry) and _entry.active

# 点过的那一包永远留在原选择里。只有输入件数补上的同批货可以按后进先出退回。
func _batch_signature(item:Dictionary)->Dictionary:
	var signature:=item.duplicate(true)
	for key in ["id","loc","x","y","rot"]: signature.erase(key)
	return signature

# 库存簿、实物货架和台面比较都从这一件取用料。整批一样就不重复抄。
func _batch_note(item:Dictionary)->String:
	if not _guest.has("shift_limit") or item.kind!=_guest.kind: return ""
	var notes:=PackedStringArray()
	if _mixed_material and item.get("material","")!="": notes.append(ItemText.source(item.material))
	if _mixed_origin and item.get("origin","")!="": notes.append(ItemText.source(item.origin))
	return "　".join(notes)

func _picked_as(id:String)->String:
	if not _guest.has("shift_limit") or id not in p.sale_ids: return ""
	return "按数补上" if _written.has(id) else "手挑"

func _pick_mark(canvas:CanvasItem,corner:Vector2,step:int,units:Array)->void:
	var suggested:=_guest.has("shift_limit") and units.any(func(uid):return uid in p.sale_ids and _written.has(uid))
	if not suggested or units.any(func(uid):return uid in p.sale_ids and not _written.has(uid)):
		StockGrid.selected(canvas,corner,step)
		return
	# 补上的货能改数退回，用空心的铅笔圈，与亲手点下的实勾分开。
	var center:=corner+Vector2(step-12,12)
	canvas.draw_circle(center,10.,T.INK,true,-1,true)
	canvas.draw_arc(center,9.,0,TAU,32,T.GOLD,1.65,true)
	canvas.draw_polyline(PackedVector2Array([center+Vector2(-5,0),center+Vector2(-1,4),center+Vector2(6,-5)]),T.GOLD,2.,true)

func _available_batch()->Dictionary:
	var result:={}
	for item in Prices.batch_stock(s).values():
		if item.kind!=_guest.kind or not _eligible(item.id): continue
		var snapshot:Array=s.trade.snapshot(s.inv,item.id)
		if snapshot.is_empty() or snapshot[3]!=_prices[item.id]: continue
		result[item.id]=[snapshot,_batch_signature(item)]
	return result

func _plan_count(n:int,held:Array,available:Dictionary)->String:
	_count_quote={}
	if n<0: return ""
	var unit:String=Prices.SHIFT_GOODS[_guest.kind]
	if n<1: return "至少填 1 "+unit+"。"
	if n>_guest.shift_limit: return "这趟最多带 %d %s。"%[_guest.shift_limit,unit]
	if not s.trade.serving or held!=p.sale_ids or available!=_available_batch():
		return "柜上的货有变，请重新挑。"
	var ids:=held.duplicate()
	var manual:=0
	for id in held:
		if not available.has(id) or _versions.get(id)!=available[id][0]:
			return "刚挑的货有变，请重新核对。"
		if not _written.has(id): manual+=1
	if n<manual: return "手挑的 %d %s，先在柜上取回。"%[manual,unit]
	for i in range(ids.size()-1,-1,-1):
		if ids.size()<=n: break
		if _written.has(ids[i]): ids.remove_at(i)
	if n>ids.size():
		var mark:Dictionary={}
		for id in ids if ids else available.keys():
			if not mark: mark=available[id][1]
			elif mark!=available[id][1]: return "货色不同，先在柜上挑一"+unit+"。"
		for item in _stock:
			if not available.has(item.id) or item.id in ids or mark!=available[item.id][1]: continue
			ids.append(item.id)
			if ids.size()==n: break
	if ids.size()!=n: return "柜上能卖的同批货只有 %d %s。"%[ids.size(),unit]
	var versions:={}
	for id in ids: versions[id]=available[id][0]
	var quote:Dictionary=s.trade.selection(s.inv,ids,versions,s)
	if quote.error!="": return quote.error
	_count_quote=quote
	return ""

func _put_count(_n:int)->void:
	var ids:Array=_count_quote.items.map(func(item):return item.id)
	for id in p.sale_ids:
		if id not in ids:
			_versions.erase(id)
			_written.erase(id)
	for id in ids:
		if id not in p.sale_ids:
			_written[id]=true
			_versions[id]=s.trade.snapshot(s.inv,id)
	p.sale_ids.assign(ids)
	_undo.clear()
	_stale=""
	if _folded.get("shelf",false): _fold_all(false)
	_requote()

func _edit_count(first:=-1)->void:
	if _writing() or _pending or _read_only or _drag!="" or not _guest.has("shift_limit"): return
	_hover=""
	var edit:=Count.new()
	_entry=edit
	edit.digits=2
	edit.validate=_plan_count.bind(p.sale_ids.duplicate(),_available_batch())
	edit.changed.connect(func(_n:int,reason:String):
		_count_issue=reason
		_redraw())
	edit.cancelled.connect(_redraw)
	edit.committed.connect(_put_count)
	edit.begin(self,UNITS,T.px(20),Prices.SHIFT_GOODS[_guest.kind],s.inv.info(_guest.kind).name,
		str(p.sale_ids.size()) if p.sale_ids else "",first)

func _batch_line()->String:
	var title:String=s.inv.info(_guest.kind).name
	var unit:String=Prices.SHIFT_GOODS[_guest.kind]
	var count:int=_quote.items.size()
	if count==0:
		if not _prices.values().any(func(v):return v>0): return "主柜没有可卖的这批%s了。"%title
		if not _next_lot: return title+"只剩一"+unit+"，客人也收。"
		return "%s　两%s多收 %d G　最多带 %d %s"%[title,unit,Prices.SHIFT_PAY[2],_guest.shift_limit,unit]
	var pay:int=_quote.get("lot_pay",0)
	if pay: title+="　含加价 %d G"%pay
	if _next_lot: title+="　凑到 %d %s再加 %d G"%[_next_lot,unit,Prices.batch_pay(_next_lot)-pay]
	return title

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
	if items and _guest.get("id")=="rain_return" and _guest.kind=="cell":
		lines.append("邱平会当场录下证词，师徒俩可能丢饭碗")
	return "　·　".join(lines)

func _eligible(id:String) -> bool:
	return _prices.get(id,0)>0

func _select(ids:Array,remove:=false) -> void:
	if _read_only: return
	_hover=""
	_undo.clear()
	_stale=""
	if _guest.has("neighbour") and not remove and ids.size()>1:
		var candidates:Array=ids.filter(func(id):return _eligible(id))
		if candidates.size()>1:
			_stale="只带一件。你挑哪件？"
			_redraw()
			return
	for id in ids:
		if remove:
			_written.erase(id)
			p.sale_ids.erase(id)
			_versions.erase(id)
		elif _eligible(id) and not p.sale_ids.has(id):
			if _guest.has("neighbour"):
				p.sale_ids.clear()
				_versions.clear()
			_written.erase(id)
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
			_quote=s.trade.selection(s.inv,p.sale_ids,_versions,s)
	_requote()

func _submit() -> void:
	if _writing() or _pending or _read_only or _drag!="": return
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
	field.add_theme_font_size_override("font_size",T.px(T.LINE_ITEM))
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
	if _comparing:
		if event.keycode in [KEY_LEFT,KEY_RIGHT] and _quote.items:
			_compare_at=wrapi(_compare_at+(-1 if event.keycode==KEY_LEFT else 1),0,_quote.items.size())
		elif not event.echo and event.keycode in [KEY_ESCAPE,KEY_Q,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]: _comparing=false
		_redraw()
		get_viewport().set_input_as_handled()
		return
	if not _read_only and _drag=="":
		if _guest.has("shift_limit") and (event.keycode==KEY_END or Count.digit(event)>=0):
			get_viewport().set_input_as_handled()
			if not event.echo: _edit_count(Count.digit(event))
			return
		if _shelf.key(self,event):
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_S,KEY_Q] and not event.echo:
			if event.keycode==KEY_S: _shelf.open(self,not _shelf.active)
			elif _quote.items: _compare(0)
			get_viewport().set_input_as_handled()
			return
	if "shortcuts" in p and p.shortcuts.get(event.keycode)=="trade_pack" and not event.ctrl_pressed: return
	var surface:=get_viewport()
	if _drag=="register" and event.keycode!=KEY_ESCAPE:
		surface.set_input_as_handled()
		return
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
		KEY_BACKSPACE:
			if _read_only: return
			if not event.echo and p.sale_ids: _select([p.sale_ids.back()],true)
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
		if _writing(): _entry.cancel()
		_drag=""
		_hover=""
		_shelf.abort()
		_comparing=false
		_redraw()

func _gui_input(event:InputEvent) -> void:
	if not event is InputEventMouse: return
	_point=event.position
	_cursor=""
	_redraw()
	if _comparing:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT and _quote.items.size()>2 and Rect2(556,752,238,89).has_point(_point):
				_compare_at=wrapi(_compare_at+(-1 if _point.x<675 else 1),0,_quote.items.size())
			elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and _quote.items:
				_compare_at=wrapi(_compare_at+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1),0,_quote.items.size())
			else: _comparing=false
		return
	if _shelf.mouse(self,event): return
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
		if _drag=="register":
			_drag=""
			_redraw()
			if event.button_index==MOUSE_BUTTON_LEFT and KEYS.has_point(_point) and not _frame().has_point(_point): _submit()
			return
		if _drag=="box":
			if _selection_box().size.length()<5: _click(_origin,_minus)
			else: _select(_box_ids(_selection_box()),_minus)
		_drag=""
		_remember()
		return
	if _drag=="register": return
	if not _read_only and not _shelf.active and event.button_index==MOUSE_BUTTON_LEFT and _shelf_button().has_point(_point):
		_shelf.open(self,true)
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
	if not _read_only and not _frame().has_point(_point) and _drag=="":
		var id:=_on_wood(_point)
		if id!="":
			if event.button_index==MOUSE_BUTTON_RIGHT:
				_compare(p.sale_ids.find(id))
				return
			_select([id],true)
			return
		if event.button_index==MOUSE_BUTTON_LEFT and _can_ring() and KEYS.has_point(_point):
			_drag="register"
			_register_key=_point
			return
	# 右键只做减选。窗口按钮不能借右键成交或清空选择。
	if event.button_index==MOUSE_BUTTON_RIGHT and (_managing or _read_only or not _clip.get_rect().has_point(_point)): return
	if _managing and _manage_click(): return
	elif (_read_only and not _managing and _clear_rect.has_point(_point)) or (not _read_only and BACK.has_point(_point)): p.command.emit("back")
	elif not _read_only and _pack_rect.has_point(_point) and _can_pack():
		_remember()
		p.command.emit("trade_pack")
	elif not _read_only and CONFIRM.has_point(_point): _submit()
	elif not _read_only and _guest.has("shift_limit") and UNITS.has_point(_point): _edit_count()
	elif not _read_only and TRIM.has_point(_point):
		if not _guest.has("shift_limit"): _trim()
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
	_shelf.update(self,delta)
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
	var px:=T.CAPTION if toolbar else T.LINE_ITEM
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

func _can_ring()->bool:
	return not _quote.items.is_empty() and _quote.error=="" and not _pending

# 小件保留便于点取的范围，撤下的仍是这一件。
func _on_wood(point:Vector2)->String:
	if _frame().has_point(point): return ""
	var n:=_tray.size()
	for i in range(n-1,-1,-1):
		if _tray[i].grow(6.).has_point(point): return _quote.items[_quote.items.size()-n+i].id
	return ""

func _on_counter()->void:
	var n:=_tray.size()
	var active:=_on_wood(_point)
	for i in n:
		var item:Dictionary=_quote.items[_quote.items.size()-n+i]
		var box:=_tray[i]
		var foot:=Vector2(box.get_center().x,box.end.y-6)
		draw_set_transform(foot,0.,Vector2(1,.17))
		for j in 5: draw_circle(Vector2.ZERO,box.size.x*(.59-.08*j),Color("08090948"))
		draw_set_transform(Vector2.ZERO,0.)
		if item.id==active and not T.reduced: box.position.y-=9.
		Goods.draw(self,Study.study(item),box)
		if item.id==active:
			Props.caption(self,"放回　·　右键细看" if p.show_keys else "放回",Vector2(foot.x,box.position.y-33),328 if p.show_keys else 160,18)
	if n<_quote.items.size():
		_text(self,Vector2(1237,679),"＋%d"%(_quote.items.size()-n),18,T.PAPER,95)
	if _can_ring() and KEYS.has_point(_point) and not _frame().has_point(_point):
		if _drag=="register":
			var texture:=preload("res://art/behind_till.png")
			var key:=Rect2(_register_key-Vector2(13,15),Vector2(26,30))
			draw_texture_rect_region(texture,Rect2(key.position+Vector2(0,6),key.size),Rect2(key.position*texture.get_size()/size,key.size*texture.get_size()/size),Color(.72,.72,.72))
		T.carbon(self,Rect2(1275,567,235,55),.95)
		_text(self,Vector2(1275,604),"松开收款" if _drag=="register" else "确认出售",20,T.FOCUS,235,HORIZONTAL_ALIGNMENT_CENTER)

# 货簿与桌边收银垫跟原来的拖拽和落笔区域走。卷起的一行仍露出上沿的铜钉。
func _mat(area:Rect2)->void:
	var src:=Rect2(0,MAT.get_height()*.235,MAT.get_width(),MAT.get_height()*.53)
	var bounds:=area.grow(5.)
	draw_texture_rect_region(MAT,Rect2(bounds.position+Vector2(0,6),bounds.size),src,Color("080706be"))
	draw_texture_rect_region(MAT,bounds,src,Color("bfc3c4") if T.deep else Color.WHITE)

func _cover()->void:
	var sheet:=_frame().grow(6.)
	var sz:=COVER.get_size()
	var leaf:=Rect2(sz*Vector2(.47,0.),sz*Vector2(.53,.963))
	draw_texture_rect_region(COVER,Rect2(sheet.position+Vector2(4,8),sheet.size),leaf,Color("060504bb"))
	draw_texture_rect_region(COVER,sheet,leaf,Color("9e9fa2") if T.deep else Color.WHITE)

func _draw_bill() -> void:
	var selected:bool=not _quote.items.is_empty()
	var budget:int=_guest.get("budget",0)
	if _writing():
		_mat(TOTAL)
		var name_line:String=s.inv.info(_guest.kind).name
		var unit:String=Prices.SHIFT_GOODS[_guest.kind]
		if _count_quote and _count_issue=="":
			var bonus:int=_count_quote.get("lot_pay",0)
			if bonus: name_line+="　含加价 "+T.money(bonus)
			_text(self,Vector2(1190,752),"合计　"+T.money(_count_quote.price),T.BODY,T.GOLD,315,HORIZONTAL_ALIGNMENT_RIGHT)
		_text(self,Vector2(661,696),name_line,22,T.PAPER,835)
		_text(self,Vector2(661,752),_count_issue if _count_issue!="" else "最多 %d %s"%[_guest.shift_limit,unit],
			20,T.RUST if _count_issue!="" else T.SOFT,835 if _count_issue!="" else 492)
		draw_line(Vector2(655,777),Vector2(1520,777),T.RULE,1)
		return
	var left:int=budget-_quote.price
	var warning:String=_stale
	if warning=="" and selected:
		warning=_quote.error if _quote.error!="" else _quote.notice
		if _quote.error=="" and _quote.items.any(func(i):return i.has("device")):
			warning+=("　" if warning!="" else "")+"整机连同零件一起交出"
	var request:String=ItemText.source(preload("res://shop/visitor_dialogue.gd").sale_line(_guest))
	var body:String=_summary(_quote.items) if selected else request
	if _guest.has("shift_limit"): body=_batch_line()
	elif selected and _guest.has("lot"):
		body+="　含凑单加价 "+T.money(_quote.lot_pay) if _quote.has("lot_pay") else "　再选 %d 件，多收 %d G"%[_guest.lot-_quote.items.size(),Prices.lot_pay(_guest)]
	var px:=T.px(22)
	var face:=T.FONT if selected or _guest.has("shift_limit") else T.story()
	var lines:=Reading.rows(body,850,px,face)
	if selected and lines.size()>1:
		var first:Dictionary=_quote.items.front()
		lines.assign(["%s等 %d 件"%[preload("res://shop/landed_goods.gd").title(first,s.inv.info(first.kind).name),_quote.items.size()]])
	var caption:="确认出售"
	if not selected and _guest.get("id")=="first":
		caption="点选或框选" if _prices.values().any(func(n):return n>0) else "柜上没货了"
	var notice:=warning!=""
	var show_budget:=not _guest.has("neighbour") and str(budget)+" G" not in request
	var price:=T.money(_quote.price)
	var on_glass:=selected and not _frame().intersects(GLASS) and Till.register_total(self,price,T.GOLD if left>=0 else T.RUST)
	if selected: _on_counter()
	var height:=218 if not selected and (notice or lines.size()>1 or show_budget) else 178
	_mat(Rect2(TOTAL.position+Vector2(0,218-height),Vector2(TOTAL.size.x,height)))
	if notice and T.FONT.get_string_size(warning,0,-1,T.px(T.LINE_ITEM)).x>850:
		var notes:=Reading.rows(warning,570,T.px(T.LINE_ITEM),T.FONT)
		var step:=T.px(29)
		var start:=544-step*notes.size()
		T.carbon(self,Rect2(626,start-10,611,step*notes.size()+18),.99)
		for i in notes.size():
			_text(self,Vector2(646,start+step*(i+.78)),notes[i],T.LINE_ITEM,T.RUST,570)
	elif notice:
		_text(self,Vector2(661,722),warning,T.LINE_ITEM,T.RUST,854)
	elif not selected and lines.size()>1:
		draw_multiline_string(face,Vector2(661,679),body,0,854,px,2,T.PAPER)
	else:
		draw_string(face,Vector2(661,722 if selected else (688 if height==218 else 749)),lines.front() if lines else "",0,850,px,T.PAPER)
	if selected:
		var summary:="预算 "+T.money(budget)
		if left>=0: summary+="　余 "+T.money(left)
		if _guest.has("shift_limit"):
			var remain:int=_stock.filter(func(i):return i.kind==_guest.kind).size()-_quote.items.size()
			summary="客人有 %d G　卖后柜上剩 %d %s"%[budget,remain,Prices.SHIFT_GOODS[_guest.kind]]
		if _quote.has("premiums"):
			var extra:=0
			for value in _quote.premiums.values(): extra+=int(value)
			summary="预算 %d G　含夜货加价 %d G"%[budget,extra]
		if _guest.has("neighbour"):
			summary=_guest.name+"　"+s.local_trade.BONDS[_guest.neighbour].name
		_text(self,Vector2(661,753),summary,18,T.SOFT,482)
		if not _guest.has("shift_limit"):
			_text(self,Vector2(1381 if on_glass else 1138,753),"%d 件"%_quote.items.size(),T.LINE_ITEM,T.PAPER,135,HORIZONTAL_ALIGNMENT_RIGHT)
		if not on_glass: _text(self,Vector2(1280,753),price,30,T.RUST if left<0 else T.GOLD,236,HORIZONTAL_ALIGNMENT_RIGHT)
	elif not notice and show_budget:
		_text(self,Vector2(660,760),"预算 "+T.money(budget),18,T.SOFT,852,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(655,777),Vector2(1520,777),T.RULE,1)
	_button(BACK,"返回")
	if _guest.has("shift_limit"):
		var amount:String=str(_quote.items.size())+" "+Prices.SHIFT_GOODS[_guest.kind] if selected else "件数"
		_button(UNITS,amount)
		draw_line(UNITS.position+Vector2(13,54),UNITS.end-Vector2(13,5),T.FOCUS if UNITS.has_point(_point) else T.SOFT,1.5)
	elif left<0 or not _undo.is_empty(): _button(TRIM,"撤销减选" if not _undo.is_empty() else "移除超额商品")
	if selected or caption!="确认出售":
		_button(CONFIRM,caption,selected and left>=0 and _quote.error=="" and not _pending,true)

func _draw() -> void:
	if not p: return
	if _shelf.active:
		_draw_bill()
		_shelf.draw(self)
		return
	_cover()
	_text(self,_window.position+Vector2(25,34+T.px(T.BODY)*.36),"管理副柜" if _managing else ("库存" if _read_only else "选货"),T.BODY,T.PAPER,207)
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
	_button(_shelf_button(),KeyMap.hint(KEY_S,"货架",p.show_keys) if _window.size.x>=510 else "架")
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
			if private_bin: _text(_clip,at+Vector2(0,40),"私用",T.CAPTION,T.SOFT,header.size.x-8,HORIZONTAL_ALIGNMENT_RIGHT)
			continue
		var count:="%d/%d 件"%[amount,matches] if amount else "%d 件"%matches
		var count_width:=T.FONT.get_string_size(count,0,-1,T.px(T.CAPTION)).x
		var prefix:="＋ " if _folded.get(loc,false) else ""
		_text(_clip,at+Vector2(4,35),prefix+title,18,T.PAPER,header.size.x-count_width-20)
		_text(_clip,at+Vector2(0,35),count,T.CAPTION,T.SOFT,header.size.x-8,HORIZONTAL_ALIGNMENT_RIGHT)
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
		Icons.draw_pack(_clip,Study.study(item),origin,shape,Grid.orientation(item),step,Color(light,light,light,alpha))
		var mark:=origin+Vector2(mask[0])*step
		if selected:
			var corner:=mark
			if _guest.has("shift_limit"):
				for cell in mask:
					if cell.y==mask[0].y: corner.x=maxf(corner.x,origin.x+cell.x*step)
			_pick_mark(_clip,corner,step,units)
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
	if _comparing and not _read_only:
		_comparison()
		return
	if _shelf.active: return
	if not s or _hover=="" or _wait<.15 or _drag!="" or not s.inv.items.has(_hover): return
	var item:Dictionary=s.inv.items[_hover]
	var info:Dictionary=s.inv.info(item.kind)
	var amount:int=s.inv.stack(_hover).size()
	if not _grids.has(item.loc): return
	var fields:=ItemText.facts(s.inv,item)
	var material:=_batch_note(item)
	if material!="": fields.push_front(material)
	var how:=_picked_as(item.id)
	if how!="": fields.append(how)
	var offer:=""
	if _read_only:
		offer=KeyMap.hint(KEY_ENTER,"打开"+(TITLES[item.loc] if item.loc in TITLES else "货柜"),p.show_keys)
	else:
		if _eligible(_hover):
			offer="出价 "+ItemText.price(_prices[_hover])
			var adjustment:=Prices.quote_note(s.inv,item,_guest)
			var night:int=s.trade.night_bonus(item,_guest)
			if adjustment!="" and not (night and _guest.get("placard",{}).get("mode")=="feature"): fields.append(adjustment)
			var bonus:int=s.trade.display_bonus(s.inv,item,_guest)
			if bonus>0: fields.append("主柜陈列 · 出价已加 %d%%"%bonus)
			if night: fields.append("昨夜取料 · 出价已加 %d G"%night)
		elif _guest.has("shift_limit") and item.kind==_guest.kind:
			offer="只收店里做的" if not item.has("material") else "这件得留着"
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
	accessibility_description="　".join([title,offer]+fields+flags+costs)
	var width:=524.
	var px:=T.px(T.CAPTION)
	var heading:=T.px(T.BODY)
	var header:=ItemText.wrap_fields([title,offer],T.FONT,heading,width)
	var facts:=ItemText.wrap_fields(fields,T.FONT,px,width)
	var cautions:=ItemText.wrap_fields(flags,T.FONT,px,width)
	var context:=ItemText.wrap_fields(costs,T.FONT,px,width)
	var stride:=px+10
	var height:=52+header.size()*(heading+10)+(facts.size()+cautions.size()+context.size())*stride
	var y:=_clip.position.y+_grid_point(item).y-_scroll
	var x:=_window.end.x+12
	var sheet:=Vector2(width+48,height)
	if x+sheet.x>1556: x=maxf(44.,_window.position.x-sheet.x-12.)
	var floor_y:=856. if _read_only else TOTAL.position.y-12.
	var pos:=Vector2(x,clampf(y,34.,maxf(34.,floor_y-height)))
	if not _read_only:
		# 货物说明先借用格子上下的空位，给顾客、台面和机窗留出视线。
		var grid:Dictionary=_grids[item.loc]
		var under:float=y+grid.step*Grid.bounds(info.shape,Grid.orientation(item)).y+8.
		if _guest.has("shift_limit"):
			for unit in _stock:
				var end:=_clip.position.y+_grid_point(unit).y-_scroll+float(grid.step)*Grid.bounds(s.inv.info(unit.kind).shape,Grid.orientation(unit)).y+12.
				under=maxf(under,end)
		if under+height<_clip.get_rect().end.y:
			pos=Vector2(_window.position.x,under)
		elif y-height>_clip.position.y:
			pos=Vector2(_window.position.x,y-height-8)
		else:
			pos=Vector2(minf(pos.x,GLASS.position.x-sheet.x-12),maxf(34.,TRAY.position.y-height-10.))
	T.carbon(_over,Rect2(pos,sheet),.985)
	var at:=pos+Vector2(24,29+heading*.65)
	_over.draw_string(T.FONT,at,title,0,width,heading,T.PAPER)
	if offer!="":
		at.y+=(header.size()-1)*(heading+10)
		_over.draw_string(T.FONT,at,offer,HORIZONTAL_ALIGNMENT_RIGHT,width,heading,T.GOLD if _eligible(_hover) else T.SOFT)
	at.y+=9
	for group in [[facts,T.PAPER],[cautions,T.RUST],[context,T.SOFT]]:
		for row in group[0]:
			at.y+=stride
			_over.draw_string(T.FONT,at,row,0,width,px,group[1])

func _shelf_button()->Rect2:
	return Rect2(_pack_rect.end.x,_pack_rect.position.y,_clear_rect.position.x-_pack_rect.end.x,50)

func _compare(index:int)->void:
	if index<0 or index>=_quote.items.size(): return
	_compare_at=index
	_comparing=true
	_hover=""
	_redraw()

func _comparison()->void:
	var items:Array=_quote.items
	if items.is_empty(): return
	T.shade(_over,Rect2(-380,-420,2360,1740),Vector2(.5,.62),.96)
	var count:=mini(2,items.size())
	for i in count:
		var j:=(_compare_at+i)%items.size()
		var item:Dictionary=items[j]
		var center:=Vector2(800.+(i-(count-1)*.5)*576.,493.)
		var shape:=Goods.size_for(item.kind)
		shape*=minf(408./shape.x,288./shape.y)
		var box:=Rect2(center-Vector2(shape.x*.5,shape.y),shape)
		Props.shadow(_over,center,shape.x)
		Goods.draw(_over,Study.study(item),box)
		var r:=Rect2(center-Vector2(273,-24),Vector2(546,211))
		T.carbon(_over,r,.99)
		var title:=_summary([item])
		var line:="品相 %d　出价 %s"%[item.q,T.money(int(_prices.get(item.id,0)))]
		var rows:=Reading.rows(title,498,T.px(T.BODY),T.FONT)
		for k in mini(2,rows.size()):
			_text(_over,r.position+Vector2(24,45+41*k),rows[k],T.BODY,T.PAPER,498,HORIZONTAL_ALIGNMENT_CENTER)
		_text(_over,r.position+Vector2(24,138),line,20,T.GOLD,498,HORIZONTAL_ALIGNMENT_CENTER)
		var source:String=ItemText.source(item.get("origin",""))
		var material:=_batch_note(item)
		if material!="": source=material
		if T.FONT.get_string_size(source,0,-1,T.px(18)).x<=490:
			_text(_over,r.position+Vector2(24,182),source,18,T.SOFT,498,HORIZONTAL_ALIGNMENT_CENTER)
	if items.size()>2: Props.caption(_over,"‹　%d / %d　›"%[_compare_at+1,items.size()],Vector2(675,799),238)
	Props.caption(_over,"放回台上",Vector2(915 if items.size()>2 else 800,799),216)
