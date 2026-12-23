extends Control
const Relative=preload("res://core/relative_time.gd")
## 鼠标和键盘共用一次落格事务。试拆只移动影像，寄件时再复核整单和库存。
const Q=preload("res://shop/parcel.gd")
const Stock=preload("res://core/stock_text.gd")
const Grid=preload("res://pack/grid.gd")
const T=preload("res://ui/theme.gd")
const Art=preload("res://ui/postbag.gd")
const ORIGIN=Vector2(180,174)
const BOARD=Rect2(180,174,500,500)
const SLIP=Rect2(807,57,728,781)
const BACK=Rect2(1346,74,152,55)
const TURN=Rect2(88,764,160,65)
const FLIP=Rect2(248,764,160,65)
const LIFT=Rect2(408,764,172,65)
const NEXT=Rect2(1103,728,384,72)
const RESET=Rect2(845,728,212,72)
const STOCK=Rect2(574,764,201,65)
var p
var s
var order
var job:Dictionary
var cursor:=Vector2(-100,-100)
var picked:=""
var uid:=""
var rot:=0
var grip:=Vector2i.ZERO
var anchor:=Vector2i.ZERO
var dragging:=false
var message:=""
var step:=-1
var flying:=""
var fly_time:=0.
var choices:=[]

func setup(host) -> void:
	p=host
	s=p.s
	order=s.parcel
	job=order.current()
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_STOP
	texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	set_process(false)
	queue_redraw()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_cancel()

func _save() -> void:
	p.command.emit("keepsave")
	queue_redraw()

func _cue(kind:String) -> void:
	if p.sound: p.sound.cue(kind)
	queue_redraw()

func _row(i:int) -> Rect2:
	return Rect2(855,312+77*i,628,76)

func _cell(point:Vector2) -> Vector2i:
	return Vector2i(((point-ORIGIN)/100.).floor())

func _active() -> bool:
	return order.accepted and order.due==0 and not order.unread and not order.offered

func _pick(id:String,cell:=Vector2i(-1,-1)) -> void:
	if not _active() or step>=0: return
	picked=id
	message=""
	dragging=false
	var pose:Dictionary=order.layout.get(id,{})
	rot=pose.get("rot",0)
	anchor=Vector2i(pose.x,pose.y) if pose else Vector2i(1,1)
	grip=cell-anchor if cell.x>=0 else Grid.cells(Q.GOODS[id][1],rot)[0]
	choices=order.stock(s,id)
	uid=""
	if Q.GOODS[id][2]!="":
		if choices.is_empty():
			message="还差一件%s，得自己带。"%Q.GOODS[id][0]
			picked=""
			_cue("warn")
			return
		uid=choices[0].id
		if pose and choices.any(func(item):return item.id==pose.uid): uid=pose.uid
	_cue("paper")

func _change_stock() -> void:
	if choices.is_empty() or picked=="": return
	var index:=choices.find_custom(func(item):return item.id==uid)
	uid=choices[(index+1)%choices.size()].id
	_cue("click")

func _rotate(mirror:=false) -> void:
	if picked=="": return
	var shape:String=Q.GOODS[picked][1]
	var fixed:=anchor+grip
	if mirror:
		grip.x=Grid.bounds(shape,rot).x-1-grip.x
		rot=Grid.mirror(rot)
	else:
		grip=Grid.rotate_grip(shape,rot,grip)
		rot=Grid.rotate(rot)
	anchor=fixed-grip
	if not dragging: anchor=anchor.clamp(Vector2i.ZERO,Q.SIZE-Grid.bounds(shape,rot))
	_cue("click")

func _put() -> void:
	if picked=="": return
	dragging=false
	message=order.place(s,picked,anchor,rot,uid)
	if message!="":
		_cue("warn")
		return
	picked=""
	_cue("insert")
	_save()

func _lift(id:String) -> void:
	if not order.layout.has(id): return
	order.take_out(id)
	_cancel()
	_cue("paper")
	_save()

func _cancel() -> void:
	picked=""
	dragging=false
	message=""
	flying=""
	step=-1
	set_process(false)
	queue_redraw()

func _back() -> void:
	if picked!="" or step>=0: _cancel()
	else: p.command.emit("back")

func _proceed() -> void:
	if not order.accepted or order.due:
		p.command.emit("back")
		return
	if order.offered:
		if order.start_next(): _save()
		return
	if order.unread:
		order.read_reply()
		job=order.current()
		_cancel()
		_save()
		return
	if picked!="":
		_put()
		return
	if flying!="":
		flying=""
		set_process(false)
		queue_redraw()
		return
	if step==job.order.size():
		message=order.post(s)
		step=-1
		if message=="": _save()
		_cue("paper" if message=="" else "warn")
		return
	var opening:=step<0
	step=maxi(0,step)
	message=order.trial(step)
	if message!="":
		step=-1
		_cue("warn")
		return
	if opening:
		_cue("paper")
		return
	flying=job.order[step]
	step+=1
	fly_time=0.
	if T.reduced: flying=""
	else: set_process(true)
	_cue("paper")

func _process(delta:float) -> void:
	fly_time+=delta
	if fly_time>=.37:
		flying=""
		set_process(false)
	queue_redraw()

func _mouse(event:InputEventMouseButton) -> void:
	cursor=event.position
	if not event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and dragging:
			dragging=false
			if BOARD.has_point(cursor):
				anchor=_cell(cursor)-grip
				_put()
			else:
				# A click on a swatch picks it up, ready for a second click.
				anchor=anchor.clamp(Vector2i.ZERO,Q.SIZE-Grid.bounds(Q.GOODS[picked][1],rot))
		return
	var cell:=_cell(cursor)
	var id:String=order.occupied().get(cell,"")
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			if _active() and id!="" and step<0 and picked=="": _lift(id)
			else: _back()
		MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP: _rotate()
		MOUSE_BUTTON_LEFT:
			if BACK.has_point(cursor) and step<0 and picked=="": _back()
			elif NEXT.has_point(cursor) and order.accepted and not order.due: _proceed()
			elif not _active(): return
			elif RESET.has_point(cursor) and (step>=0 or picked!=""): _cancel()
			elif step>=0: return
			elif TURN.has_point(cursor): _rotate()
			elif FLIP.has_point(cursor): _rotate(true)
			elif LIFT.has_point(cursor): _lift(picked)
			elif STOCK.has_point(cursor): _change_stock()
			elif BOARD.has_point(cursor):
				if picked!="":
					anchor=cell-grip
					_put()
				elif id!="":
					_pick(id,cell)
					dragging=picked!=""
			else:
				for i in job.order.size():
					if _row(i).has_point(cursor):
						_pick(job.order[i])
						dragging=picked!=""
						break

func _keyboard(key:Key) -> void:
	if key==KEY_ESCAPE: _back()
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _proceed()
	elif not _active() or step>=0: return
	elif key>=KEY_1 and key<KEY_1+job.order.size(): _pick(job.order[key-KEY_1])
	elif picked!="":
		var dirs:={KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_DOWN:Vector2i.DOWN,KEY_UP:Vector2i.UP}
		match key:
			KEY_R: _rotate()
			KEY_F: _rotate(true)
			KEY_TAB: _change_stock()
			KEY_DELETE,KEY_BACKSPACE: _lift(picked)
			_:
				if key in dirs:
					anchor=(anchor+dirs[key]).clamp(Vector2i.ZERO,Q.SIZE-Grid.bounds(Q.GOODS[picked][1],rot))

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not is_inside_tree() or not can_process(): return
	if event is InputEventMouseMotion:
		cursor=event.position
		if picked!="" and BOARD.has_point(cursor): anchor=_cell(cursor)-grip
	elif event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		_mouse(event)
	elif event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		if not event.echo or event.keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]: _keyboard(event.keycode)
	if is_inside_tree(): queue_redraw()

func _caption(line:String,y:int,ink:=T.PAPER,px:=22) -> void:
	draw_multiline_string(T.story(),Vector2(862,y),line,HORIZONTAL_ALIGNMENT_LEFT,617,T.px(px),-1,ink)

func _tray() -> void:
	Art.bag(self,BOARD.get_center(),job.dir)
	var visible_now:Dictionary=order.exposure(step) if step>=0 else {}
	var lifted:Dictionary={}
	for i in job.order.size():
		var id:String=job.order[i]
		if id==picked or not order.layout.has(id): continue
		var pose:Dictionary=order.layout[id]
		if i<step and id!=flying: continue
		var corner:=ORIGIN+Vector2(pose.x,pose.y)*100
		if id==flying:
			lifted=pose
			continue
		Art.prop(self,id,corner,pose.rot,100)
		if step>=0 and not visible_now.has(id):
			for cell in order.cells(id,pose):
				draw_rect(Rect2(ORIGIN+Vector2(cell)*100,Vector2(100,100)),Color("171e1cf2"))
	if lifted:
		var advance:=smoothstep(0.,.37,fly_time)
		var at:=ORIGIN+Vector2(lifted.x,lifted.y)*100+Vector2(job.dir)*advance*740.
		Art.prop(self,flying,at,lifted.rot,100)
	if picked!="":
		var error:String=order.check(picked,anchor,rot)
		var color:=T.MINT if error=="" else T.RUST
		var pos:=ORIGIN+Vector2(anchor)*100
		for cell in Grid.cells(Q.GOODS[picked][1],rot):
			var r:=Rect2(pos+Vector2(cell)*100,Vector2(100,100))
			draw_rect(r,Color(color,.16))
			draw_rect(r.grow(-1),color,false,2)
		Art.prop(self,picked,pos,rot,100)
		T.carbon(self,Rect2(76,755,708,82),.92)
		T.tool(self,TURN,"旋转","R",false,TURN.has_point(cursor))
		T.tool(self,FLIP,"翻面","F",false,FLIP.has_point(cursor))
		if order.layout.has(picked): T.tool(self,LIFT,"取回","Del",false,LIFT.has_point(cursor))
		if choices.size()>1: T.tool(self,STOCK,"换货","Tab",false,STOCK.has_point(cursor))

func _contents() -> void:
	_caption(job.brief,216,T.PAPER,21)
	var front:Dictionary=order.exposure(step) if step>=0 else {}
	for i in job.order.size():
		var id:String=job.order[i]
		var row:=_row(i)
		var title:String=Q.GOODS[id][0]
		if id==picked or (step<0 and row.has_point(cursor)):
			draw_rect(row,Color(T.PAPER,.064))
			T.pointer(self,Vector2(row.position.x+13,row.get_center().y),T.GOLD,5)
		var y:=row.get_center().y
		var color:=T.SOFT if step>i else T.PAPER
		T.text(self,"0"+str(i+1),883,y+9,T.px(18),T.GOLD)
		var dim:=Vector2(Grid.bounds(Q.GOODS[id][1]))
		var pitch:=54./maxf(dim.x,dim.y)
		Art.prop(self,id,Vector2(961,y)-dim*pitch*.5,0,pitch)
		T.text(self,title,1012,y+9,T.px(20),color)
		var label:="已放" if order.layout.has(id) else "客人自带"
		if Q.GOODS[id][2]!="":
			if order.layout.has(id): label="店货 · 已放"
			else: label="店里缺货" if order.stock(s,id).is_empty() else "店里出"
			var ref:String=uid if picked==id else order.layout.get(id,{}).get("uid","")
			if s.inv.items.has(ref):
				var item:Dictionary=s.inv.items[ref]
				var origin:=Stock.source(item.origin).get_slice(" · ",0).left(7)
				label="%s　品质 %d"%[origin,item.q]
				if order.layout.has(id) and picked!=id: label="已放　品质 %d"%item.q
		if step>=0: label="已取" if i<step else ("可取" if front.has(id) else "遮住")
		T.text(self,label,1143,y+9,T.px(18),T.SOFT,318,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_line(Vector2(869,y+38),Vector2(1476,y+38),T.RULE)
	var line:=message
	var ink:=T.RUST
	if line=="":
		ink=T.SOFT
		if picked!="":
			line=order.check(picked,anchor,rot)
			if line!="": ink=T.RUST
			elif T.hints: line="方向键移动"
		elif step==job.order.size():
			line="封口后不可撤回，预计两夜后签收付款。"
			for id in job.order:
				if Q.GOODS[id][2]!="": line="扣除%s一件。"%Q.GOODS[id][0]+line
			ink=T.RUST
		elif step>0: line=Q.GOODS[job.order[step-1]][3]
		elif step==0: line="打开包口，只看得见%s。"%Q.GOODS[job.order[0]][0]
		else:
			line="从金色包口取出，每次只露一件。"
			if T.hints and not order.layout: line+="\n数字键选件。"
	_caption(line,662,ink,19)
	if step>=0 or picked!="": T.tool(self,RESET,"取消" if picked!="" else "重排","Esc",false,RESET.has_point(cursor))

func _draw() -> void:
	if not p: return
	T.shade(self,Rect2(-160,-110,1960,1120),Vector2(.46,.54),.85)
	_tray()
	T.carbon(self,SLIP,.961)
	var sender:String=job.from
	T.text(self,sender,862,112,T.px(18),T.SOFT)
	if step<0 and picked=="": T.tool(self,BACK,"返回","Esc",false,BACK.has_point(cursor))
	draw_string(T.story(),Vector2(860,169),job.title,HORIZONTAL_ALIGNMENT_LEFT,414,T.px(32),T.PAPER)
	if not order.unread: T.text(self,"%d G"%job.price,1270,167,T.px(24),T.GOLD,200,HORIZONTAL_ALIGNMENT_RIGHT)
	var action:="试拆"
	if not order.accepted:
		_caption("还没有人来托寄。",251)
		return
	elif order.due:
		_caption("包裹已寄出，预计%s送到。"%Relative.when(order.due,s.day.day),251)
		return
	elif order.unread:
		_caption("已签收     +%d G"%job.price,246,T.GOLD)
		_caption("“"+job.letter+"”",354,T.PAPER,25)
		T.stamp(self,"beacon",Vector2(1378,586),T.GOLD,54)
		action="收好回信"
	elif order.offered:
		_caption(order.introduction(),237,T.PAPER,21)
		_caption(job.brief,421,T.SOFT,20)
		_caption(order.materials(s)+"\n寄出两天后签收，款项到账。",584,T.GOLD,19)
		action="接下委托"
	else:
		_contents()
		if picked!="": action="放下"
		elif step==job.order.size(): action="封口寄出"
		elif step>=0: action="取出"+Q.GOODS[job.order[step]][0]
	draw_rect(NEXT,Color(T.GOLD,.06))
	T.tool(self,NEXT,"跳过" if flying!="" else action,"Enter",true,NEXT.has_point(cursor))
