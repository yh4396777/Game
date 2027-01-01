extends Control
## 船行的样货和空舱图。落定的图签才进草稿，付钱才写入托运单。
const Relative=preload("res://core/relative_time.gd")
const C=preload("res://shop/charter.gd")
const G=preload("res://pack/grid.gd")
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Icons=preload("res://ui/icons.gd")
const BOOK=preload("res://art/chart_wallet.png")
const PAPER=preload("res://art/freight_slip.png")
const STEP:=138
const ROW:=80
const EMPTY:=Vector2i(-1,-1)
const SHADE:=Color("070909a6")
const BOARD:=Color("b5b8ad")
var host
var grid:=Vector2.ZERO
var rows:=Rect2()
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
var total:=0
var _grade:=0
var _day:=0
var _session
var _close:Button
var _repeat_slip:Button
var _cost:Label
var _hover:=""
var _dragging:=false
var _lift:=Vector2.ZERO
var _problem:=""
var _armed:=""
var _sending:=false

# 整批报价也走按下、松手两步。切出窗口时回到“先不订”，新窗口的松手不能签旧单。
class BatchOrder extends Node:
	var host
	var pay:Button
	var back:Button
	var armed:=false

	func setup(p,bill:Dictionary,box:Rect2,cancel:Button)->void:
		host=p
		back=cancel
		p.card.add_child(self)
		p.card.set_meta("freight_surface",self)
		pay=T.button(p.card,"预付 "+T.money(bill.total),box,_sign,true,T.px(T.ACTION))
		pay.set_meta("intent","deal/freight:%s:%d"%[bill.id,bill.arrival])
		pay.accessibility_description="预付后不能退单。夜里到南堤自取。"
		pay.button_down.connect(func(): armed=can_process() and host.card==get_parent())
		pay.focus_entered.connect(p._focus_tick)
		pay.mouse_entered.connect(p._hover.bind(pay))
		get_window().mouse_exited.connect(interrupt)
		p._choices.append(pay)

	func _sign()->void:
		if not armed or not can_process() or host.card!=get_parent(): return
		armed=false
		host.command.emit(pay.get_meta("intent"))

	func interrupt()->void:
		armed=false
		if not is_inside_tree() or host.card!=get_parent(): return
		pay.disabled=true
		pay.disabled=false
		back.grab_focus()

# 散件、整批和回执摊开同一本船行夹。左纸只印货名和钱，右页放样品或舱图。
static func book(p,title:String,with_close:bool)->Rect2:
	preload("res://ui/ledger.gd").open(p,"",1296,804,1432,808,with_close)
	var leaf:Control=p.card
	leaf.position.x=roundf((1600.-leaf.size.x)*.5)
	leaf.set_meta("own_surface",p.s.flow.modern)
	var sheet:=Rect2(35,34,roundi(leaf.size.x*.457)-52,leaf.size.y-98)
	leaf.draw.connect(_cover.bind(leaf,sheet))
	var x:=roundi(sheet.position.x+.236*sheet.size.x)
	T.print_on(p._label(title,x,43 if T.large else 52,roundi(sheet.end.x)-x-10,52,T.px(T.TITLE)),T.Ink.ACTION)
	return sheet.grow_individual(-21,-95,-21,-24)

static func _cover(c:Control,sheet:Rect2)->void:
	c.draw_texture_rect(BOOK,Rect2(Vector2(7,10),c.size),false,SHADE)
	c.draw_texture_rect(BOOK,Rect2(Vector2.ZERO,c.size),false,Color("dadfdc") if T.deep else Color.WHITE)
	c.draw_texture_rect(PAPER,Rect2(sheet.position+Vector2(3,7),sheet.size),false,SHADE)
	c.draw_texture_rect(PAPER,sheet,false,Color("f1f8ff") if T.deep else Color("e6effa"))

static func leaf_right(c:Control)->Rect2:
	return Rect2(roundi(c.size.x*.502),52,roundi(c.size.x*.442),673)

static func rule(c:Control,start:Vector2,width:float)->void:
	c.draw_line(start,start+Vector2(width,.6),Color("32424e4a"),1.,true)

static func lines(c:Control,rows:Rect2,count:int,pitch:int)->void:
	for i in count: rule(c,Vector2(rows.position.x+11,rows.position.y+6+pitch*(i+1)),rows.size.x-22)

static func mark(c:Control,area:Rect2)->void:
	var a:=area.position+Vector2(6,10)
	c.draw_line(a,a+Vector2(-1.7,area.size.y-24),T.print_ink(T.Ink.ACTION),3.,true)
	c.draw_line(a+Vector2(4.,6.),a+Vector2(3.,area.size.y-18.),Color("263c5299"),1.2,true)

static func binding(c:Control,x:float,y:float,span:float)->void:
	c.draw_line(Vector2(x,y),Vector2(x+span,y),Color(BOARD,.38),1.3,true)
	c.draw_line(Vector2(x,y+4),Vector2(x+span,y+5),Color(BOARD,.15),1.,true)

static func hold_origin(c:Control)->Vector2:
	return Vector2(roundf(leaf_right(c).get_center().x-STEP*1.5),156)

static func hold(c:CanvasItem,origin:Vector2,lit:bool)->void:
	var end:=origin+Vector2(C.HOLD)*STEP
	var chalk:=Color(BOARD,.7 if lit else .49)
	c.draw_rect(Rect2(origin,end-origin).grow(5),chalk,false,1.8,true)
	for i in range(1,3):
		var d:=STEP*i
		c.draw_dashed_line(origin+Vector2(d,0),Vector2(origin.x+d,end.y),chalk,1.3,7.)
		c.draw_dashed_line(origin+Vector2(0,d),Vector2(end.x,origin.y+d),chalk,1.3,7.)
	for x in [origin.x,end.x]:
		for y in [origin.y,end.y]:
			var point:=Vector2(x,y)
			c.draw_line(point-Vector2(9,0),point+Vector2(9,0),BOARD,2.,true)
			c.draw_line(point-Vector2(0,9),point+Vector2(0,9),BOARD,2.,true)

static func stowed(c:CanvasItem,inv,packing:Dictionary,raised:="",sheet:Control=null)->void:
	var origin:=hold_origin(sheet if sheet else c)
	hold(c,origin,raised!="")
	for kind in packing:
		var spot:Array=packing[kind]
		var pos:=origin+Vector2(spot[0],spot[1])*STEP
		var shape:String=inv.info(kind).shape
		var bounds:=G.bounds(shape,spot[2])
		var cells:=G.cells(shape,spot[2])
		# 货样只压在布卷的长边，粉笔划出折角占住的第三格，不能看着像空位。
		if cells.size()<bounds.x*bounds.y and raised!=kind:
			for cell in cells:
				var corner:=pos+Vector2(cell)*STEP
				c.draw_rect(Rect2(corner,Vector2.ONE*STEP).grow(-3),Color(BOARD,.09))
				for i in range(1,12):
					var dx:=i*STEP/12.
					c.draw_line(corner+Vector2(4,dx),corner+Vector2(dx,4),Color(BOARD,.22),1.15,true)
				for dir in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
					if cell+dir in cells: continue
					var a:=corner+Vector2.ONE*STEP*.5+Vector2(dir)*(STEP*.5-4)
					var edge:=Vector2(dir).orthogonal()*(STEP*.5-3)
					c.draw_line(a-edge,a+edge,Color(BOARD,.67),2.,true)
		Icons.draw_pack(c,kind,pos,shape,spot[2],STEP,Color(1,1,1,.17) if raised==kind else Color.WHITE)

# 每行是船行报的一批价。右页随同一行换样品，读屏只念货名、件数和这批的价钱。
static func price_row(p,r:Rect2,key:String,body:String,money:String,samples:Node2D,cargo:Dictionary)->Button:
	var row:Button=p._btn("","market/freight:"+key,r.position.x,r.position.y,r.size.x,false,r.size.y)
	row.accessibility_name=body+"，"+money
	row.set_meta("custom_focus",true)
	for state in ["hover","pressed","focus"]:
		row.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	row.draw.connect(func():
		if row.has_focus(): mark(row,Rect2(Vector2.ZERO,row.size))
		rule(row,Vector2(12,row.size.y-1),row.size.x-24))
	row.focus_entered.connect(func():
		samples.set_meta("cargo",cargo)
		samples.queue_redraw()
		row.queue_redraw())
	T.print_on(p._label(body,r.position.x+17,r.position.y,r.size.x-151,r.size.y,T.px(T.BODY)))
	T.print_on(T.label(p.card,money,Rect2(r.end.x-148,r.position.y,136,r.size.y),T.px(T.BODY),T.PEN,HORIZONTAL_ALIGNMENT_RIGHT),T.Ink.ACTION)
	return row

static func samples(c:Node2D,sheet:Control,inv,packing:Dictionary)->void:
	if packing:
		stowed(c,inv,packing,"",sheet)
		return
	var cargo:Dictionary=c.get_meta("cargo",{})
	if not cargo: return
	var leaf:=leaf_right(sheet)
	var mid:=Vector2(leaf.get_center().x,361)
	# 样品一类只摆一件，成套的数量以左页货单为准。大件与小件错开让出受光边。
	var slots:=[Rect2(-188,-176,376,352)]
	if cargo.size()==2: slots=[Rect2(-228,-175,279,265),Rect2(15,1,209,197)]
	elif cargo.size()==3: slots=[Rect2(-221,-212,347,168),Rect2(-173,-15,224,209),Rect2(70,-26,148,164)]
	if cargo.size()>3:
		slots=[]
		for i in cargo.size(): slots.append(Rect2(-247+(i%3)*165,-199+floori(i/3.)*137,153,128))
	for i in cargo.size():
		var slot:Rect2=slots[i]
		slot.position+=mid
		Icons.stock(c,cargo.keys()[i],slot)

func setup(p)->void:
	host=p
	_session=host.s
	_day=_session.day.day
	arrival=_day-_day%3+3
	_grade=C.grade(_session,arrival)
	rows=book(host,"返航拼舱",true)
	rows.size.y=ROW*C.LOTS.size()
	_close=host.card.get_children().filter(func(n):return n is Button and n.text=="×").front()
	_close.accessibility_name="放下拼舱单，回到船期"
	host.card.add_child(self)
	host.card.set_meta("freight_surface",self)
	size=host.card.size
	focus_mode=Control.FOCUS_ALL
	mouse_filter=MOUSE_FILTER_IGNORE
	grid=hold_origin(self)
	var r:=leaf_right(self)
	host._label("预计%s到南堤　夜里自取"%Relative.when(arrival,_day),r.position.x,56,r.size.x-67,56,T.px(T.BODY))
	T.print_on(host._label("每样一件",rows.position.x+11,688,177,46,T.px(T.TAB)),T.Ink.INFO)
	var cash:=T.label(host.card,"余额 "+T.money(_session.day.cash),Rect2(rows.end.x-287,688,275,46),T.px(T.TAB),T.PEN,HORIZONTAL_ALIGNMENT_RIGHT)
	T.print_on(cash,T.Ink.ACTION)
	status=T.label(host.card,"",Rect2(r.position.x,586,r.size.x,52),T.px(T.TAB),T.SOFT,HORIZONTAL_ALIGNMENT_CENTER)
	host.card.draw.connect(binding.bind(host.card,r.position.x,643.,r.size.x))
	_cost=host._label("",r.position.x,657,r.size.x*.6,65,T.px(T.TAB),T.PAPER)
	if _session.market.last_load!="":
		_repeat_slip=T.button(host.card,"照上回装",Rect2(r.end.x-215,657,215,64),_repeat,false,T.px(T.BODY))
		host._choices.append(_repeat_slip)
	price=T.button(host.card,"预付",Rect2(r.end.x-252,655,252,70),_pay,true,T.px(T.ACTION))
	price.button_down.connect(_arm)
	price.focus_entered.connect(_pay_note)
	host._choices.append(price)
	grab_focus()
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	get_window().mouse_exited.connect(interrupt)
	_refresh()

func sample_rect(index:int)->Rect2:
	return Rect2(rows.position+Vector2(0,index*ROW),Vector2(rows.size.x,ROW))

func _current()->bool:
	return is_inside_tree() and is_visible_in_tree() and can_process() and host and host.page=="market" and host.arg=="freight:charter" and host.card==get_parent() and host.s==_session and not _sending

func _reason()->String:
	var s=_session
	if s.day.day!=_day or not s.market.inbound.is_empty() or not s.inv.list_at("freight").is_empty() or not s.market.flags.get("landed",false) or _grade!=C.grade(s,arrival):
		return "船单换过了，重新问个价吧。"
	if s.day.hour>=18 or s.day.shop=="open": return "白天歇业时能订货。"
	if total>s.day.cash: return "还差 "+T.money(total-s.day.cash)
	return ""

func _describe()->void:
	var s=_session
	var kind:String=C.LOTS[selection]
	var item:String=s.inv.info(kind).name
	var amount:=C.Trade.purchase_price(kind,_grade)
	var line:=item+"，"+T.money(amount)
	if held!="":
		var pos:=at-grip
		line+="，拿起。第 %d 行，第 %d 列。"%[pos.y+1,pos.x+1]
		line+=_error()+"。方向键移动，"+Keys.label(KEY_R)+" 旋转，回车放下，Esc 放回。"
	elif layout.has(kind):
		var spot:Array=layout[kind]
		line+="，在第 %d 行，第 %d 列。回车拿起，退格卸下。"%[spot[1]+1,spot[0]+1]
	else: line+="，回车拿起。"
	accessibility_name=line
	accessibility_description="每样一件，三行三列。已装 %d 格，运费 %s。"%[C.occupied(s.inv,layout).size(),T.money(C.FEE)]+status.text

func _update_note()->void:
	var hot:String=C.LOTS[selection]
	var line:=_problem
	var issue:=_reason()
	if held!="" and not _dragging: line=_error()
	if line=="" and issue!="": line=issue
	var danger:=line!=""
	if not danger:
		if held!="":
			if _dragging and layout.has(held) and sample_rect(selection).has_point(pointer): line="放回货单"
			elif host.show_keys: line=Keys.label(KEY_R)+"  转向　　Esc  放回"
		elif total: line="预付后不能退单。"
		elif host.show_keys and has_focus(): line=Keys.label(KEY_E)+"  拿起"+_session.inv.info(hot).name
	status.text=line
	status.add_theme_color_override("font_color",T.RUST if danger else T.SOFT)
	_describe()
	queue_redraw()

func _refresh()->void:
	_armed=""
	var code:=C.encode(layout)
	var bill:=C.invoice(_session.inv,code,arrival,_grade)
	total=bill.get("total",0)
	price.visible=total>0
	price.disabled=held!="" or not total or _reason()!=""
	price.text="预付 "+T.money(total) if total else ""
	price.set_meta("intent","deal/charter:%d:%s"%[arrival,code] if not price.disabled else "")
	price.accessibility_description="付款后不能退单。夜里去南堤托运柜自取。"
	if _repeat_slip:
		_repeat_slip.visible=not total
		_repeat_slip.disabled=held!=""
	_cost.text="运费 "+T.money(C.FEE) if not total else "货款 %d　运费 %d G"%[total-C.FEE,C.FEE]
	_update_note()

func _repeat()->void:
	if not _current() or held!="" or layout: return
	layout=C.unpack(_session.inv,_session.market.last_load)
	grab_focus()
	_refresh()

func _pay_note()->void:
	_problem=""
	_update_note()

func _arm()->void:
	if not _current() or price.disabled: return
	if _reason()!="":
		_refresh()
		return
	_armed=price.get_meta("intent","")

func _pay()->void:
	if not _current() or held!="" or price.disabled or _armed=="": return
	var cmd:=_armed
	_armed=""
	if _reason()!="" or cmd!="deal/charter:%d:%s"%[arrival,C.encode(layout)]:
		_refresh()
		return
	_sending=true
	host.command.emit(cmd)
	if is_inside_tree() and host.card==get_parent():
		_sending=false
		_refresh()

func _draw()->void:
	if not host or not price: return
	for n in C.LOTS.size():
		var kind:String=C.LOTS[n]
		var r:=sample_rect(n)
		var picked:bool=kind==held or (held=="" and (_hover==kind or (_hover=="" and has_focus() and selection==n)))
		var stowed_here:bool=layout.has(kind)
		var pen:=T.print_ink(T.Ink.ACTION if picked else (T.Ink.DISABLED if stowed_here else T.Ink.TEXT))
		if picked: mark(self,r)
		if n>0: rule(self,r.position+Vector2(14,0),r.size.x-24)
		var sample:=Rect2(r.position+Vector2(25,3),Vector2(92,68))
		if picked and not T.reduced: sample.position.y-=2
		if stowed_here or held==kind:
			Icons.draw_item(self,kind,sample,Color("22283142"))
		else: Icons.stock(self,kind,sample,Color.WHITE,false,0,2. if picked else 0.)
		var y:=r.position.y+ROW*.5+T.px(T.BODY)*.35
		draw_string(T.print_face(),Vector2(r.position.x+131,y),_session.inv.info(kind).name,0,r.size.x-260,T.px(T.BODY),pen)
		var money:=T.money(C.Trade.purchase_price(kind,_grade))
		draw_string(T.print_face(),Vector2(r.end.x-142,y),money,HORIZONTAL_ALIGNMENT_RIGHT,129,T.px(T.BODY),pen)
		if stowed_here:
			draw_line(Vector2(r.position.x+23,y+5),Vector2(r.position.x+108,y-10),T.print_ink(T.Ink.ACTION),2.3,true)
	stowed(self,_session.inv,layout,held)
	if held=="": return
	var shape:String=_session.inv.info(held).shape
	if _dragging and not _over_hold(pointer):
		var step:=69
		Icons.draw_pack(self,held,pointer-(Vector2(grip)+Vector2.ONE*.5)*step,shape,turn,step,Color(1,1,1,.94),4.)
		return
	var origin:=grid+Vector2(at-grip)*STEP
	var tint:=T.MINT if _error()=="" else T.RUST
	for cell in G.cells(shape,turn):
		var tile:=Rect2(origin+Vector2(cell)*STEP,Vector2.ONE*STEP).grow(-4)
		draw_rect(tile,Color(tint,.2))
		for j in 3:
			var p:=tile.position+Vector2(2,5+j*5)
			draw_line(p,p+Vector2(17+j*3,-5),Color(tint,.85),1.8,true)
	Icons.draw_pack(self,held,origin,shape,turn,STEP,Color(1.12,1.08,.99,.92),3.)

func _error()->String:
	var rest:=layout.duplicate()
	rest.erase(held)
	if C.occupied(_session.inv,rest).size()==C.HOLD.x*C.HOLD.y: return "舱满了，得腾个位。"
	var pos:=at-grip
	return C.check(_session.inv,rest,held,[pos.x,pos.y,turn])

func _cue(id:String)->void:
	if host.sound: host.sound.cue(id)

func _take(kind:String,cell:=EMPTY)->void:
	grab_focus()
	_problem=""
	selection=C.LOTS.find(kind)
	held=kind
	_hover=""
	var spot:Array=layout.get(held,[0,0,0])
	turn=spot[2]
	var origin:=Vector2i(spot[0],spot[1])
	grip=cell-origin if cell.x>=0 else G.cells(_session.inv.info(kind).shape,turn)[0]
	at=origin+grip
	_cue("paper")
	_refresh()

func _cancel(why:="")->void:
	held=""
	mouse_down=false
	_dragging=false
	_problem=why
	_refresh()

func interrupt()->void:
	if not is_inside_tree() or not is_instance_valid(price) or _sending: return
	_hover=""
	_armed=""
	if held!="" or mouse_down: _cancel()
	if price.has_focus() or _repeat_slip and _repeat_slip.has_focus(): grab_focus()
	if price.button_pressed: price.disabled=true
	_refresh()

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: interrupt()

func _drop()->void:
	_clamp_to_grid()
	var why:=_error()
	if why!="":
		if mouse_down: _cancel(why)
		else: _update_note()
		return
	var pos:=at-grip
	layout[held]=[pos.x,pos.y,turn]
	_cancel()
	_cue("insert")

func _unload(kind:String)->void:
	if not layout.has(kind): return
	selection=C.LOTS.find(kind)
	layout.erase(kind)
	_cancel()
	grab_focus()
	_cue("paper")

func _rotate(times:=1)->void:
	for i in times:
		grip=G.rotate_grip(_session.inv.info(held).shape,turn,grip)
		turn=G.rotate(turn)
	_clamp_to_grid()
	_update_note()

func _clamp_to_grid()->void:
	var bounds:=G.bounds(_session.inv.info(held).shape,turn)
	at=grip+(at-grip).clamp(Vector2i.ZERO,C.HOLD-bounds)

func _cell(point:Vector2)->Vector2i:
	return Vector2i(((point-grid)/STEP).floor())

func _over_hold(point:Vector2)->bool:
	return Rect2i(Vector2i.ZERO,C.HOLD).has_point(_cell(point))

func _at(point:Vector2)->String:
	if rows.has_point(point): return C.LOTS[floori((point.y-rows.position.y)/ROW)]
	if _over_hold(point): return C.occupied(_session.inv,layout).get(_cell(point),"")
	return ""

func _point(pt:Vector2)->void:
	pointer=pt
	if held!="":
		_dragging=not _over_hold(pt)
		if not _dragging:
			at=_cell(pt)
			_clamp_to_grid()
		_update_note()
		return
	var kind:=_at(pt)
	if _hover==kind: return
	_hover=kind
	if kind!="":
		selection=C.LOTS.find(kind)
		_problem=""
		grab_focus()
	_update_note()

func _mouse(e:InputEventMouse)->bool:
	var point:=get_global_transform().affine_inverse()*e.position
	if e is InputEventMouseMotion:
		if held!="" and not mouse_down: return true
		if mouse_down and not (e.button_mask&MOUSE_BUTTON_MASK_LEFT):
			_cancel()
			return true
		_point(point)
		return held!=""
	if not e is InputEventMouseButton: return false
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if held!="" and e.pressed: _rotate(3 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		return held!=""
	var kind:=_at(point)
	if e.button_index==MOUSE_BUTTON_RIGHT:
		if e.pressed:
			if held!="": _cancel()
			elif kind!="" and layout.has(kind): _unload(kind)
			else: host.command.emit("back")
		return true
	if e.button_index!=MOUSE_BUTTON_LEFT: return false
	if e.pressed:
		if mouse_down: return true
		if held=="":
			if kind=="": return false
			_take(kind,_cell(point) if _over_hold(point) else EMPTY)
		_lift=point
		mouse_down=true
		_point(point)
	elif mouse_down and held!="":
		_point(point)
		if _over_hold(point): _drop()
		elif sample_rect(selection).has_point(point) and _over_hold(_lift): _unload(held)
		else: _cancel()
	else: return false
	return true

func _focus_step(by:int)->void:
	var choices:Array=[self]
	if _repeat_slip and _repeat_slip.visible and not _repeat_slip.disabled: choices.append(_repeat_slip)
	if price.visible and not price.disabled: choices.append(price)
	choices.append(_close)
	var n:=choices.find(get_viewport().gui_get_focus_owner())
	choices[wrapi(n+by,0,choices.size())].grab_focus()

func _intend(key:int,reverse:bool,pad:bool)->bool:
	if key==KEY_ESCAPE:
		if held!="": _cancel()
		else: host.command.emit("back")
		return true
	if mouse_down:
		if key==KEY_R: _rotate()
		return true
	var arrow:=Vector2i(int(key in [KEY_RIGHT,KEY_D])-int(key in [KEY_LEFT,KEY_A]),int(key in [KEY_DOWN,KEY_S])-int(key in [KEY_UP,KEY_W]))
	var accept:=key in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
	if held!="":
		_dragging=false
		if accept: _drop()
		elif key==KEY_R: _rotate()
		elif key in [KEY_DELETE,KEY_BACKSPACE]:
			if layout.has(held): _unload(held)
			else: _cancel()
		elif arrow!=Vector2i.ZERO:
			at+=arrow
			_clamp_to_grid()
			_update_note()
		return true
	_hover=""
	if key>=KEY_1 and key<=KEY_7:
		_take(C.LOTS[key-KEY_1])
	elif key==KEY_TAB: _focus_step(-1 if reverse else 1)
	elif arrow!=Vector2i.ZERO:
		if not has_focus() or arrow.x: _focus_step(arrow.x+arrow.y)
		else:
			_problem=""
			selection=wrapi(selection+arrow.y,0,C.LOTS.size())
			_update_note()
	elif accept and has_focus():
		_take(C.LOTS[selection])
	elif key in [KEY_DELETE,KEY_BACKSPACE] and has_focus(): _unload(C.LOTS[selection])
	elif accept and (pad or key==KEY_E):
		if price.has_focus():
			_arm()
			_pay()
		elif _repeat_slip and _repeat_slip.has_focus(): _repeat()
		elif _close.has_focus(): host.command.emit("back")
	else: return false
	return true

func _input(e:InputEvent)->void:
	if not _current(): return
	var viewport:=get_viewport()
	var used:=false
	if e is InputEventMouse:
		used=_mouse(e)
	elif e is InputEventKey and e.pressed:
		if e.alt_pressed or e.ctrl_pressed or e.meta_pressed:
			interrupt()
			return
		used=e.echo or _intend(Keys.resolve(e.keycode),e.shift_pressed,false)
	elif e is InputEventJoypadButton and e.pressed:
		var code:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,JOY_BUTTON_Y:KEY_DELETE,
			JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(e.button_index,0)
		used=_intend(code,false,true)
	if used: viewport.set_input_as_handled()
