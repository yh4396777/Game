extends Control
const Relative=preload("res://core/relative_time.gd")
## Assemble an unpaid manifest in the little return hold. Picking up a lot
## never mutates the draft, so dropping it outside or Esc is reversible.
const C=preload("res://shop/charter.gd")
const G=preload("res://pack/grid.gd")
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const STEP:=112
const GRID:=Vector2(578,64)
const LIST:=Rect2(0,23,460,476)
const L=preload("res://ui/ledger.gd")
var host
var grid:=GRID
var rows:=LIST
var layout:={}
var selection:=0
var held:=""
var turn:=0
var grip:=Vector2i.ZERO
var at:=Vector2i.ZERO
var mouse_down:=false
var pointer:=Vector2.ZERO
var price:Button
var status:Label
var arrival:=0
var quality:=0
var total:=0

func setup(p) -> void:
	host=p
	var m=p.s.market
	L.open(p,"返航拼舱")
	if p.large_type:
		grid=Vector2(767,64)
		rows=Rect2(0,34,609,476)
	p.card.add_child(self)
	position=Vector2(42,110)
	size=Vector2(p.card.size.x-84,517)
	clip_contents=true
	arrival=int(p.s.day.day)-int(p.s.day.day)%3+3
	quality=C.grade(p.s,arrival)
	L.label(p,"预计%s到南堤，夜里取货"%Relative.when(arrival,p.s.day.day),295,26,425,49,22,T.SOFT)
	L.right(p,"余额 %d G" % p.s.day.cash,745,26,227,49,22,T.GOLD)
	p._line(628)
	L.button(p,"返回","market/freight",41,658,141)
	if m.last_load!="":
		var repeat:=T.button(p.card,"沿用上船",Rect2(L.col(p,195),658,L.col(p,184),56),_repeat,false,T.px(22))
		p._choices.append(repeat)
	status=L.label(p,"",395,658,327,54,21,T.SOFT)
	price=T.button(p.card,"",Rect2(L.col(p,742),658,L.col(p,283),56),_pay,true,T.px(24))
	p._choices.append(price)
	_refresh()

func _refresh() -> void:
	var bill:=C.invoice(host.s.inv,C.encode(layout),arrival,quality)
	total=bill.get("total",0)
	var closed:bool=host.s.day.hour>=18 or host.s.day.shop=="open"
	price.disabled=closed or held!="" or total==0 or total>host.s.day.cash
	price.text="预付 %d G" % total if total else "舱位空着"
	if closed: price.text="白天停业时可订"
	elif total>host.s.day.cash: price.text="还差 %d G" % (total-host.s.day.cash)
	status.text="运费 %d G" % C.FEE
	if total: status.text="货款 %d + 运费 %d G" % [total-C.FEE,C.FEE]
	queue_redraw()

func _repeat() -> void:
	if held!="": return
	layout=C.unpack(host.s.inv,host.s.market.last_load)
	_refresh()

func _pay() -> void:
	if price.disabled or not is_inside_tree(): return
	host.command.emit("deal/charter:%d:%s" % [arrival,C.encode(layout)])

func _draw() -> void:
	var s=host.s
	T.text(self,"本船每样一件　·　%d 分" % quality,8,28 if T.large else 19,T.px(20),T.SOFT)
	for n in C.LOTS.size():
		var kind: String=C.LOTS[n]
		var y:=rows.position.y+68*n
		var tint:=T.MINT if layout.has(kind) else T.PAPER
		if n==selection:
			draw_rect(Rect2(2,y+3,rows.size.x-4,62),Color(T.PAPER,.05))
			draw_line(Vector2(2,y+7),Vector2(2,y+60),T.PAPER,3)
		if host.show_keys: T.text(self,str(n+1),15,y+43,T.px(18),T.SOFT)
		Icons.draw_item(self,kind,Rect2(51,y+5,68,57))
		T.text(self,s.inv.info(kind).name,134,y+44,T.px(22),tint)
		var amount:=C.Trade.purchase_price(kind,quality)
		if layout.has(kind): T.text(self,"已装",rows.size.x-184,y+44,T.px(18),T.SOFT)
		T.text(self,"%d G" % amount,rows.size.x-123,y+44,T.px(21),tint,110,HORIZONTAL_ALIGNMENT_RIGHT)
	var used:=C.occupied(s.inv,layout)
	T.text(self,"%d / 9 格" % used.size(),grid.x+159,36,T.px(21),T.SOFT,177,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(grid,Vector2.ONE*STEP*3).grow(8),T.RULE,false,1)
	for x in 3:
		for y in 3:
			var square:=Rect2(grid+Vector2(x,y)*STEP,Vector2.ONE*STEP)
			draw_rect(square.grow(-2),Color("202128"))
			draw_rect(square.grow(-3),T.RULE,false,1)
	for kind in layout:
		var spot: Array=layout[kind]
		_draw_good(kind,Vector2i(spot[0],spot[1]),spot[2],Color("5f847e87") if kind!=held else Color("353e4780"),1.0 if kind!=held else 0.3)
	if held!="":
		var pos: Vector2i=at-grip
		if mouse_down and not Rect2i(Vector2i.ZERO,C.HOLD).has_point(_cell(pointer)):
			var from:=pointer-Vector2(grip)*70-Vector2(35,35)
			Icons.draw_pack(self,held,from,s.inv.info(held).shape,turn,70,Color(1,1,1,0.84))
		else:
			_draw_good(held,pos,turn,Color("9caf9188") if _error()=="" else Color("c7543b77"),0.92)
		var why:=_error()
		if why!="": T.text(self,why,grid.x-40,451,T.px(19),T.RUST)
		elif host.show_keys: T.text(self,"方向键移动　R 旋转　回车放下",grid.x-40,451,T.px(18))
		if host.show_keys: T.text(self,"退格卸货　Esc 放回",grid.x-40,498,T.px(18),T.SOFT)
	elif host.show_keys:
		T.text(self,"拖放装船　右键卸货",grid.x-17,451,T.px(18),T.SOFT)
		T.text(self,"1–7 拿取　R 旋转",grid.x-17,498,T.px(18),T.SOFT)

func _draw_good(kind:String,origin:Vector2i,rot:int,fill:Color,alpha:float) -> void:
	var shape:String=host.s.inv.info(kind).shape
	for point in G.cells(shape,rot):
		draw_rect(Rect2(grid+Vector2(point+origin)*STEP,Vector2.ONE*STEP).grow(-2),fill)
	Icons.draw_pack(self,kind,grid+Vector2(origin)*STEP,shape,rot,STEP,Color(1,1,1,alpha))

func _error() -> String:
	var rest:=layout.duplicate()
	rest.erase(held)
	var pos:=at-grip
	return C.check(host.s.inv,rest,held,[pos.x,pos.y,turn])

func _take(kind:String,cell:Vector2i=Vector2i(-1,-1)) -> void:
	selection=C.LOTS.find(kind)
	held=kind
	var spot:Array=layout.get(held,[0,0,0])
	turn=spot[2]
	var origin:=Vector2i(spot[0],spot[1])
	grip=cell-origin if cell.x>=0 else G.cells(host.s.inv.info(kind).shape,turn)[0]
	at=origin+grip
	_refresh()

func _cancel() -> void:
	held=""
	mouse_down=false
	_refresh()

func _drop() -> void:
	_clamp_to_grid()
	if _error()!="": return
	var anchor:=at-grip
	layout[held]=[anchor.x,anchor.y,turn]
	_cancel()

func _rotate() -> void:
	grip=G.rotate_grip(host.s.inv.info(held).shape,turn,grip)
	turn=(turn+1)%4
	_clamp_to_grid()
	queue_redraw()

func _clamp_to_grid() -> void:
	var bounds:=G.bounds(host.s.inv.info(held).shape,turn)
	at=grip+(at-grip).clamp(Vector2i.ZERO,C.HOLD-bounds)

func _cell(point:Vector2) -> Vector2i:
	return Vector2i(((point-grid)/STEP).floor())

func _gui_input(e:InputEvent) -> void:
	var point:Vector2=e.position if e is InputEventMouse else Vector2.ZERO
	var cell:=_cell(point)
	var inside:=Rect2i(Vector2i.ZERO,C.HOLD).has_point(cell)
	var row:=int((point.y-rows.position.y)/68.0) if rows.has_point(point) else -1
	pointer=point
	if e is InputEventMouseMotion:
		if row>=0 and held=="": selection=row
		if held!="" and inside:
			at=cell
			_clamp_to_grid()
		queue_redraw()
		return
	if not e is InputEventMouseButton: return
	var kind: String=C.LOTS[row] if row>=0 else C.occupied(host.s.inv,layout).get(cell,"")
	if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed:
		if held!="": _cancel()
		elif kind!="":
			layout.erase(kind)
			_refresh()
	elif e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			if held!="" and inside:
				at=cell
				_drop()
			elif kind!="":
				_take(kind,cell if inside else Vector2i(-1,-1))
				mouse_down=true
		elif mouse_down and held!="":
			mouse_down=false
			if inside:
				at=cell
				_drop()
			elif row==-1: _cancel()
	accept_event()

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	var key:int=event.keycode
	if key>=KEY_1 and key<=KEY_7:
		_take(C.LOTS[key-KEY_1])
	elif held!="":
		match key:
			KEY_ESCAPE: _cancel()
			KEY_DELETE,KEY_BACKSPACE:
				layout.erase(held)
				_cancel()
			KEY_R: _rotate()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: _drop()
			KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT:
				at+=(Vector2i(int(key==KEY_RIGHT)-int(key==KEY_LEFT),int(key==KEY_DOWN)-int(key==KEY_UP)))
				_clamp_to_grid()
			_: return
	else: return
	queue_redraw()
	get_viewport().set_input_as_handled()
