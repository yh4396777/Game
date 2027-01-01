extends Control
## 「玻璃上的倒影」只看当时的底片和手里的存根。看清三处才可比对，付钱另行签收。
const T=preload("res://ui/theme.gd")
const Leaf=preload("res://ui/paper_leaf.gd")
const Print=preload("res://ui/trace_print.gd")
const Case=preload("res://shop/casebook.gd")
const Keys=preload("res://ui/keymap.gd")
const Stock=preload("res://core/stock_text.gd")
const ALBUM=preload("res://art/chart_wallet.png")
const OFFER:="找到原件    +120 G\n只查到去向    +35 G"
const PHOTO:=Vector2(451,312)
const LETTER:=Rect2(895,39,639,310)
const RECEIPT:=Rect2(951,345,531,269)
const ACTION:=Rect2(974,743,490,67)
const EXIT:=Rect2(1496,17,66,62)
const ENTRY:=Rect2(58,622,840,193)
const KEYS:={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_F,JOY_BUTTON_Y:KEY_Z,
	JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}
var host
var session
var book:Case
var paper:=Leaf.new()
var options:Array=[]
var photo:Dictionary
var top:Node2D
var _ready_write:=""
var _action:=""
var _targets:={}
var _over:=""
var _aim:=""
var _taken:=""
var _moving:=false
var _origin:=Vector2.ZERO
var _point:=Vector2.ZERO
var _armed:=""
var _key:=0
var _candidate:=""
var _quote:={}
var _remark:=""
var _name:=""
var _handwritten:=""
var _where:=""
var _passed:=false
var _expired:=false
var _started:=false

func setup(p)->void:
	host=p
	session=p.s
	book=session.neighbours.casebook
	photo=book.plate.duplicate(true)
	_name=session.inv.info(photo.kind).name
	options=book.samples(session)
	host._area(0,0,1600,900)
	host.card.set_meta("own_surface",true)
	host.card.set_meta("trace_desk",self)
	host.card.add_child(self)
	size=host.card.size
	mouse_filter=MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.setup(PHOTO,Print.EXTENT,_face,p.quiet_motion,.035)
	paper.set_process_input(false)
	paper.settled.connect(_settled)
	paper.magnified.connect(func(_near:bool): _refresh())
	top=Node2D.new()
	add_child(top)
	top.draw.connect(_foreground)
	_target("paper",Rect2(PHOTO-Print.EXTENT*.5,Print.EXTENT))
	_target("letter",LETTER)
	_target("receipt",RECEIPT)
	for index in options.size(): _target(_token(index),slot(index))
	_target("commit",ACTION)
	_target("exit",EXIT)
	get_window().mouse_exited.connect(interrupt)
	_refresh()
	_targets.paper.grab_focus()
	_started=true

func _face(c:CanvasItem,back:bool)->void:
	Print.photo_face(c,back,photo,_name)

func slot(i:int)->Rect2:
	return Rect2(ENTRY.position+Vector2(i*285,0),Vector2(264,ENTRY.size.y))

func _target(id:String,r:Rect2)->void:
	var b:=Button.new()
	b.size=r.size
	b.position=r.position
	b.mouse_filter=MOUSE_FILTER_IGNORE
	b.focus_mode=FOCUS_ALL
	b.flat=true
	for k in ["normal","pressed","hover","disabled","focus","hover_pressed"]: b.add_theme_stylebox_override(k,StyleBoxEmpty.new())
	b.set_meta("custom_focus",true)
	b.focus_entered.connect(_focus.bind(id))
	b.pressed.connect(_access.bind(id))
	add_child(b)
	_targets[id]=b

func _token(index:int)->String:
	return "sample"+str(index)

func _live()->bool:
	return is_visible_in_tree() and can_process() and not is_queued_for_deletion() and host.page=="neighbours" and host.arg=="case" and host.card==get_parent() and session==host.s and session.neighbours.casebook==book

func _can_offer()->bool:
	return book.active and not book.finished and book.evidence==7

func _loose()->bool:
	return book.active and (book.evidence&4)!=0

func _label(id:String)->String:
	match id:
		"paper":
			if paper.back: return _name+"，"+Stock.source(photo.origin)+"，"+Case.mark(photo.uid)+"，成色 %d。"%int(photo.q)
			return "橱窗旧照，"+_name+("，表上有红鸟的倒影。" if photo.bird else "。")
		"letter": return "橱窗客人的信。"+(_handwritten if book.evidence&1 else "封蜡还在。")
		"receipt": return "存根。"+_where if _loose() else "一叠绑好的小照和存根。"
		"commit":
			if _quote: return _action+"。"+_price()+"。"
			return _handwritten+"。"+OFFER+"。"+_action
		"exit": return "收起旧照"
	return _kind(id)+"，"+_wear(id)

func _kind(id:String)->String:
	var code:String=options[_index(id)]
	var prop:Dictionary=photo.scene.get(code,session.inv.items.get(code,{}))
	if prop.is_empty(): return "空位"
	return session.inv.info(prop.kind).name

func _wear(id:String)->String:
	return Case.mark(options[_index(id)])

func _index(id:String)->int:
	return int(id.trim_prefix("sample"))

func _price()->String:
	if not _quote: return ""
	return ("拍照酬金" if _quote.fee==Case.REWARD else "查件酬金")+"    "+T.money(_quote.fee,true)

func _refresh()->void:
	_handwritten="雷老板，\n我妈用过这样的%s。能借我拍张照给她吗？"%_name
	if book.finished:
		_handwritten="雷老板，\n多谢你还留着橱窗那张旧照。"
	elif book.active and book.evidence&1:
		_handwritten=book.witness_description()+"\n那会儿，"+str(photo.witness)+"刚进店。"
	elif not book.active and not session.neighbours.can_accept(session,"case"):
		_handwritten="拍立得翘了角。等照片的主人回来。"
	_where=book.clues(session)[2] if book.evidence&4 else ""
	_action=""
	if not book.active and session.neighbours.can_accept(session,"case"): _action="接下寻物"
	if _quote:
		_action="借给客人拍照" if _quote.fee==Case.REWARD else "把去向告诉客人"
		if _quote.buying: _action="赎回原件    "+T.money(-_quote.cost,true)
	for id:String in _targets:
		var b:Button=_targets[id]
		b.visible=not (id.begins_with("sample") and not _loose() or id=="commit" and _action=="" or id=="receipt" and not book.active or id=="letter" and not book.active)
		if b.visible:
			b.accessibility_name=_label(id)
			b.accessibility_description=_hint(id,true)
	if not _targets.get(_aim,_targets.paper).visible:
		_targets.paper.grab_focus()
		_aim=""
	_redraw()

func _redraw()->void:
	queue_redraw()
	top.queue_redraw()

func _hint(id:String,access:=false)->String:
	match id:
		"paper": return "翻回照片" if paper.back else "看照片背面"
		"letter": return "客人的信" if book.evidence&1 else "展开信纸"
		"receipt": return "销货存根" if book.evidence&4 else "拆开那叠小照"
		"commit": return "拿到酬金后，原件仍归店里。" if access and _quote and _quote.fee==Case.REWARD else ""
		"exit","": return ""
	return "把小照放回去" if _taken==id else "对照大照片"

func _focus(id:String)->void:
	if not _started: return
	_aim=id
	_over=""
	_redraw()

func _access(id:String)->void:
	if not _live() or _armed!="" or _taken!="" or _key or paper._moving(): return
	_activate(id)

func _cue(kind:="paper")->void:
	if host.sound: host.sound.cue(kind)

func _settled(back:bool)->void:
	if not _live(): return
	_cue()
	if back: _read("paper")
	_refresh()

func _read(id:String)->void:
	if book.active and not book.finished: _emit(id)

func _emit(id:String)->void:
	if not _live() or _ready_write!="": return
	_ready_write=id
	host.command.emit("trace/"+id)
	_ready_write=""

func transact(g,id:String)->void:
	if not _live() or _ready_write!=id or _ready_write=="" or g.focus_lost or g.paused or g.s!=session: return
	_ready_write=""
	if session.level!=1 or session.feet.x>820 or session.day.shop=="open" or session.away() or session.flow.stage!="trading": return
	if photo!=book.plate:
		_expired=true
		interrupt()
		return
	if id in ["letter","paper","receipt"]:
		var flag:int={"letter":1,"paper":2,"receipt":4}[id]
		if not book.active or book.finished or book.evidence&flag: return
		if id=="paper" and (not paper.back or paper._moving()): return
		book.evidence|=flag
		_refresh()
	elif id=="commit":
		if not _quote or _candidate=="" or not _can_offer(): return
		var uid:String=options[_index(_candidate)]
		var pending:Dictionary=_quote
		_quote={}
		_candidate=""
		if pending!=book.offer(session,uid) or options!=book.samples(session):
			_expired=true
			_refresh()
			return
		_remark=book.resolve(session,uid)
		_passed=book.finished
		_cue("insert" if _passed else "paper")
		_refresh()
		if not _passed: return
		_remark+="　"+T.money(pending.fee-pending.cost,true)
		_targets.paper.accessibility_description=_remark
		_redraw()
	else: return
	session.changed()
	g.checkpoint()

func interrupt()->void:
	if not is_inside_tree(): return
	paper.cancel()
	_taken=""
	_armed=""
	_key=0
	_moving=false
	_quote={}
	_candidate=""
	_aim=""
	_over=""
	_remark=""
	if _started:
		_refresh()
		_targets.paper.grab_focus()
		_aim=""

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and _started: interrupt()

func _back()->void:
	if _taken!="" or _armed!="" or _key or paper._moving() or _candidate!="":
		interrupt()
	elif paper.near:
		paper.zoom()
	else: host.command.emit("back")

func _pair(id:String)->void:
	_taken=""
	_moving=false
	_candidate=""
	_quote={}
	if not _can_offer() or _expired:
		if not _expired: _remark="信封还没拆。" if not book.evidence&1 else "相纸背后还有笔迹。"
		_refresh()
		return
	if options!=book.samples(session) or photo!=book.plate:
		_expired=true
		_refresh()
		return
	var uid:String=options[_index(id)]
	if uid!=photo.uid:
		_remark="痕迹不对。"
	else:
		_quote=book.offer(session,uid)
		if _quote:
			_candidate=id
			_cue("insert")
		else: _remark="原件还没带回店里。"
	_refresh()

func _hit(at:Vector2)->String:
	if EXIT.has_point(at): return "exit"
	if _expired: return ""
	if _action!="" and ACTION.has_point(at): return "commit"
	if book.active and LETTER.has_point(at): return "letter"
	if book.active and RECEIPT.has_point(at): return "receipt"
	if _loose():
		for i in options.size():
			var id:=_token(i)
			if _candidate==id:
				if _mount().has_point(at): return id
			elif slot(i).has_point(at): return id
	if paper._on_sheet(at): return "paper"
	return ""

func handle_cursor(at:Vector2)->int:
	if _taken!="" or paper.held or _armed in ["letter","receipt"]: return Input.CURSOR_DRAG
	var id:=_hit(at)
	if id in ["letter","receipt","paper"] or id.begins_with("sample"): return Input.CURSOR_MOVE
	return Input.CURSOR_POINTING_HAND if id!="" else Input.CURSOR_ARROW

func _activate(id:String)->void:
	if id=="exit": host.command.emit("back"); return
	if _expired or id=="" or not _targets[id].visible: return
	_remark=""
	match id:
		"paper":
			if _taken!="": _pair(_taken)
			else: paper.flip()
		"letter","receipt":
			_cue()
			_read(id)
		"commit":
			if _quote: _emit("commit")
			elif not book.active and session.neighbours.can_accept(session,"case"): host.command.emit("agree/case")
			return
		_:
			if _candidate==id:
				interrupt()
				return
			if _taken==id: _pair(id)
			else:
				_candidate=""
				_quote={}
				_taken=id
				_point=PHOTO+Vector2(195,66)
				_refresh()
	_redraw()

func _point_event(ev:InputEventMouse)->void:
	var at:Vector2=ev.position
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT:
		if ev.pressed: _back()
		return
	if _key: return
	if paper.held:
		if ev is InputEventMouseMotion and not (ev.button_mask&MOUSE_BUTTON_MASK_LEFT):
			interrupt()
			return
		paper._input(ev)
		_redraw()
		return
	if paper._moving(): return
	if ev is InputEventMouseMotion:
		if _taken!="" and not _moving: return
		if _armed!="" and not ev.button_mask&MOUSE_BUTTON_MASK_LEFT:
			interrupt()
			return
		_over=_hit(at)
		_aim=""
		_point=at
		_redraw()
		return
	if not ev is InputEventMouseButton: return
	var id:=_hit(at)
	if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if id=="paper" and _taken=="" and _armed=="": paper._input(ev)
		return
	if ev.button_index!=MOUSE_BUTTON_LEFT: return
	if ev.pressed:
		if _armed!="": return
		if _taken!="":
			if not _moving:
				if paper._on_sheet(at): _pair(_taken)
				else: interrupt()
			return
		_aim=""
		_over=id
		_remark=""
		_point=at
		_origin=at
		if id=="paper":
			paper._input(ev)
		elif id.begins_with("sample"):
			_armed=id
			_moving=true
			_taken=id
			_candidate=""
			_quote={}
			_cue()
			_refresh()
		elif id=="":
			if _candidate!="": interrupt()
			elif not ENTRY.has_point(at): _back()
			return
		else: _armed=id
	elif _armed!="":
		var held:=_armed
		_armed=""
		if _moving:
			_moving=false
			_taken=""
			if paper._on_sheet(at) and _origin.distance_to(at)>15.: _pair(held)
			else: _refresh()
		elif id==held or held in ["letter","receipt"] and Rect2(Vector2.ZERO,size).has_point(at) and _origin.distance_to(at)>40.:
			_activate(held)
			return
	_redraw()

func _navigate(delta:int)->void:
	if _taken!="":
		_targets.paper.grab_focus()
		_focus("paper")
		return
	var order:=_targets.keys().filter(func(id): return _targets[id].visible and (not _expired or id=="exit"))
	var idx:=order.find(_aim)
	var next:String=order[wrapi(idx+delta,0,order.size())] if idx>=0 else (order.front() if delta>0 else order.back())
	_targets[next].grab_focus()
	_focus(next)

func _press(k:int,on:bool,reverse:=false)->void:
	if k==KEY_ESCAPE:
		if on: _back()
		return
	if _armed!="" or paper._moving(): return
	if not on:
		if k==_key:
			_key=0
			_activate(_aim)
		return
	if _key: return
	if k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB,KEY_A,KEY_D]:
		_navigate(-1 if k in [KEY_LEFT,KEY_UP,KEY_A] or (k==KEY_TAB and reverse) else 1)
	elif k in [KEY_Z,KEY_PLUS,KEY_MINUS,KEY_EQUAL] and _taken=="":
		if k==KEY_Z or paper.near!=(k!=KEY_MINUS): paper.zoom()
	elif k==KEY_F and _taken=="": paper.flip()
	elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]:
		if _aim=="":
			_targets.paper.grab_focus()
			_focus("paper")
		_key=k
		_redraw()

func _input(ev:InputEvent)->void:
	if not _live(): return
	if ev is InputEventMouse:
		get_viewport().set_input_as_handled()
		_point_event(ev)
	elif ev is InputEventKey:
		var k:=Keys.resolve(ev.keycode)
		if k not in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_E,KEY_SPACE,KEY_F,KEY_Z,KEY_PLUS,KEY_MINUS,KEY_EQUAL,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_TAB] and _key!=k: return
		get_viewport().set_input_as_handled()
		if ev.alt_pressed or ev.meta_pressed or ev.ctrl_pressed: interrupt()
		elif not ev.echo: _press(k,ev.pressed,ev.shift_pressed)
	elif ev is InputEventJoypadButton:
		var k:int=KEYS.get(ev.button_index,0)
		if k:
			get_viewport().set_input_as_handled()
			_press(k,ev.pressed)

func _mount()->Rect2:
	return Rect2(585,388,259,187)

func _lit(id:String)->bool:
	return id in [_aim,_over,_armed]

func _shift(id:String)->Vector2:
	if _armed==id: return (_point-_origin).limit_length(48)
	return Vector2.UP*5. if _lit(id) and not T.reduced else Vector2.ZERO

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("05090cef" if T.deep else "05090cc3"))
	T.shade(self,Rect2(0,0,1600,900),Vector2(.56,.62),.56)
	draw_texture_rect(ALBUM,Rect2(27,12,1546,890),false,Color("959b9c" if T.deep else "c5ced1"))
	var ink:=T.print_ink()
	var blue:=T.print_ink(T.Ink.ACTION)
	var px:=T.px(T.BODY)
	var lit:=_lit("letter")
	var note:=LETTER
	note.position+=_shift("letter")
	if book.active and not book.evidence&1:
		note=note.grow_individual(-69,-38,-71,-26)
		Print.sheet(self,4,note,19. if lit else 10.,lit)
	else:
		Print.sheet(self,2,note,17. if lit else 9.,lit)
		Print.write(self,_handwritten,Rect2(note.position+Vector2(94,33),note.size-Vector2(236,52)),px,ink,T.story())
	if book.active:
		var ticket:=RECEIPT
		ticket.position+=_shift("receipt")
		lit=_lit("receipt")
		Print.sheet(self,3,ticket,16. if lit else 8.,lit)
		if not _loose():
			var pack:=ticket.grow_individual(-92,-25,-9,-28)
			Print.sheet(self,5,pack,13.,lit)
		else:
			var nameplate:=Rect2(ticket.position+Vector2(83,37),Vector2(ticket.size.x-122,56))
			Print.write(self,"留底    "+_name,nameplate,px,blue)
			draw_line(nameplate.position+Vector2(0,51),nameplate.position+Vector2(nameplate.size.x-9,51),Color(blue,.49),1.4,true)
			Print.write(self,_where,Rect2(nameplate.position+Vector2(0,63),Vector2(nameplate.size.x,151)),T.px(T.LINE_ITEM),ink)
	var edge:=T.FOCUS if _lit("exit") else T.SOFT
	T.text(self,"×",EXIT.position.x,EXIT.position.y+43,T.px(25),edge,EXIT.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if _action!="":
		if _quote: T.text(self,_price(),ACTION.position.x,695,px,T.PAPER,ACTION.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var fee_lines:=OFFER.split("\n")
			for i in fee_lines.size():
				var pair:=fee_lines[i].split("    ")
				T.text(self,pair[0],ACTION.position.x+45,587+i*61,px,T.PAPER,231)
				T.text(self,pair[1],ACTION.end.x-196,587+i*61,px,T.PAPER,148,HORIZONTAL_ALIGNMENT_RIGHT)
		var hot:=_lit("commit")
		var tint:=T.FOCUS if hot else T.GOLD
		T.text(self,_action,ACTION.position.x,ACTION.position.y+42,T.px(T.ACTION),tint,ACTION.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		var edge_len:=minf(ACTION.size.x-34,T.FONT.get_string_size(_action,0,-1,T.px(T.ACTION)).x+14)
		var pen:=Vector2(ACTION.get_center().x-edge_len*.5,ACTION.end.y-9)
		draw_line(pen,pen+Vector2(edge_len,-1),tint,2.4 if hot else 1.2,true)
	if _expired:
		T.text(self,"这几张存根换过了，收起再查。",100,712,px,T.RUST)
	elif _remark!="":
		var note_box:=Rect2(124,643,1290,163) if _passed else Rect2(950,650,573,172)
		Print.write(self,_remark,note_box,px,T.PAPER if _passed else T.RUST,T.story())
	if _loose() and not _expired:
		for i in options.size():
			var id:=_token(i)
			if id not in [_taken,_candidate]:
				var r:=slot(i)
				r.position+=_shift(id)
				_sample(id,r,_lit(id))

func _sample(id:String,box:Rect2,lit:bool)->void:
	var uid:String=options[_index(id)]
	var row:Dictionary=photo.scene.get(uid,session.inv.items.get(uid,{}))
	if row.is_empty(): return
	Print.sample(self,box,row.kind,_wear(id),lit,18. if lit else 7.)

func _foreground()->void:
	if _expired: return
	if _taken!="" or _candidate!="":
		var id:=_candidate if _taken=="" else _taken
		var box:=_mount()
		if _taken!="":
			box.position=(_point-box.size*.5).clamp(Vector2.ZERO,size-box.size)
			if paper._on_sheet(_point):
				_corners(top)
		_sample_on_top(id,box)
	if _aim=="paper" and not paper._moving(): _corners(top)
	var title:=_aim if _aim!="" else _over
	if title=="" or _taken!="" or paper._moving() or _expired: return
	var line:=""
	if title.begins_with("sample"): line=_kind(title)
	elif T.hints: line=_hint(title)
	if line!="": T.text(top,line,105,865,T.px(T.BODY),T.SOFT,751,HORIZONTAL_ALIGNMENT_CENTER)
	if _aim!="" and _targets[_aim].visible and _aim!="paper":
		var r:Rect2=_mount() if _candidate==_aim else _targets[_aim].get_rect()
		T.pointer(top,r.position+Vector2(-6,r.size.y*.5),T.GOLD,6)

func _sample_on_top(id:String,box:Rect2)->void:
	var ref:String=options[_index(id)]
	var row:Dictionary=photo.scene.get(ref,session.inv.items.get(ref,{}))
	if row.is_empty(): return
	Print.sample(top,box,row.kind,_wear(id),true,18.)

func _corners(c:CanvasItem)->void:
	var trans:=paper.sheet_frame()
	for side in [Vector2(0,0),Vector2(1,1),Vector2(0,1),Vector2(1,0)]:
		var local:Vector2=side*Print.EXTENT
		var a:=trans*local
		c.draw_line(a,trans*(local+Vector2((1.-side.x*2)*25.,0)),T.GOLD,2.,true)
		c.draw_line(a,trans*(local+Vector2(0,(1.-side.y*2)*25.)),T.GOLD,2.,true)
