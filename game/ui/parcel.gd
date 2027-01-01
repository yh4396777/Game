extends Control
## 在桌上装一次包。只有拉合到末端并松手才会交寄，查看实物不改变装包朝向。
const Q=preload("res://shop/parcel.gd")
const Stock=preload("res://core/stock_text.gd")
const Grid=preload("res://pack/grid.gd")
const T=preload("res://ui/theme.gd")
const Leaf=preload("res://ui/paper_leaf.gd")
const Art=preload("res://ui/postbag.gd")
const Note=preload("res://ui/postal_note.gd")
const Gloss=preload("res://ui/print_gloss.gd")
const ORIGIN=Vector2(180,174)
const BOARD=Rect2(180,174,500,500)
const NEXT=Rect2(583,712,434,73)
const PHOTO=Rect2(194,188,472,472)
const DESK=Rect2(67,35,1466,823)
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
var choices:=[]
var _photo:Leaf
var _near:=false
var _peek:=""
var _angle:=0
var _turning:=0
var _twisted:=false
var _corner_turn:=false
var _edge_turn:=false
var _held_cell:=false
var _outside:=false
var _down:=Vector2.ZERO
var _contact:=Vector2.ZERO
var _bag:TextureRect
var _pulling:=false
var _armed:=false
var _travel:=0.
var _ticket:Dictionary={}
var _problem:Dictionary={}
var _gloss:=Gloss.new()

func setup(host) -> void:
	p=host
	s=p.s
	order=s.parcel
	job=order.current()
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_STOP
	_bag=Art.table(self,BOARD.get_center())
	add_child(_gloss)
	get_window().focus_exited.connect(_cancel)
	_refresh()

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and p:
		_cancel()

func _refresh()->void:
	_problem={}
	if _active() and order.layout.size()==job.order.size():
		_problem=order.snag()
		if not _problem:
			var check:Dictionary=order.charge(s)
			if check.has("why"): _problem=check
	_bag.rotation=Vector2.UP.angle_to(Vector2(job.dir))
	_bag.visible=_active()
	for node in get_children():
		if node.has_meta("bag_shadow"):
			node.visible=_active()
			node.rotation=_bag.rotation
	accessibility_name=Note.spoken(self)
	queue_redraw()

func _save() -> void:
	p.command.emit("keepsave")
	_refresh()

func _cue(kind:String) -> void:
	if p.sound: p.sound.cue(kind)
	queue_redraw()

func _row(i:int) -> Rect2:
	return Rect2(865+313*(i%2),424+191*floori(i*.5),276,169)

func _bed(i:int)->Rect2:
	var id:String=job.order[i]
	var box:=_row(i)
	var dims:=Vector2(Grid.bounds(Q.GOODS[id][1]))
	var pitch:=minf(90.,minf(268./dims.x,156./dims.y))
	if id in ["tag","seal"]: pitch=106.
	return Rect2(box.get_center()-dims*pitch*.5,dims*pitch)

func _home(at:Vector2)->String:
	for i in job.order.size():
		var id:String=job.order[i]
		if order.layout.has(id) or not _bed(i).grow(5.).has_point(at): continue
		var r:=_bed(i)
		var span:=Vector2(Grid.bounds(Q.GOODS[id][1]))
		var cell:=Vector2i(((at-r.position)/r.size*span).floor().clamp(Vector2.ZERO,span-Vector2.ONE))
		if cell in Grid.cells(Q.GOODS[id][1]): return id
	return ""

func _piece_at(at:Vector2)->String:
	if not _active(): return ""
	if BOARD.has_point(at): return order.occupied().get(_cell(at),"")
	return _home(at)

func _can_seal()->bool:
	return _active() and order.layout.size()==job.order.size() and not _problem

func _track()->Vector2:
	return Vector2(job.dir).orthogonal()*-1.

func _handle(travel:=0.)->Vector2:
	return BOARD.get_center()+(Art.GRIP+Vector2(Art.TRACK*travel,0)).rotated(_bag.rotation)

func _on_handle(at:Vector2)->bool:
	var d:Vector2=(at-_handle(_travel)).rotated(-_bag.rotation)
	return Geometry2D.get_closest_point_to_segment(d,Vector2(-29,25),Vector2(39,-26)).distance_to(d)<=22.

func _capture()->Dictionary:
	var items:=[]
	for pose in order.layout.values():
		if pose.uid!="": items.append(s.inv.items.get(pose.uid,{}).duplicate(true))
	return {"job":order.count,"day":s.day.day,"layout":order.layout.duplicate(true),"items":items}

func _start_zip(mouse:bool)->void:
	_refresh()
	_down=cursor
	_ticket=_capture()
	_pulling=mouse
	_armed=not mouse and _can_seal()
	_travel=1. if _armed else 0.
	_gloss.clear()
	message="" if _can_seal() else _issue()
	_cue("click" if _can_seal() else "warn")

func _issue()->String:
	if _problem: return _problem.why
	return order.snag().get("why","")

func _slide_zip(at:Vector2)->void:
	var dist:=(at-_down).dot(_track())/Art.TRACK
	_travel=clampf(dist,0.,1. if _can_seal() else .12)

func _end_zip(commit:bool)->void:
	var expected:=_ticket
	_pulling=false
	_armed=false
	_ticket={}
	_travel=0.
	if not commit:
		_cue("paper")
		return
	if not _can_seal() or expected!=_capture():
		message="袋里的东西换过了。"
	else:
		message=order.post(s)
	if message=="":
		_save()
		_cue("insert")
	else:
		_refresh()
		_cue("warn")

func _cell(point:Vector2) -> Vector2i:
	return Vector2i(((point-ORIGIN)/100.).floor())

func _active() -> bool:
	return order.accepted and order.due==0 and not order.unread and not order.offered

func _pick(id:String,cell:=Vector2i(-1,-1)) -> void:
	if not _active() or _armed or _pulling: return
	_gloss.clear()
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

func _rotate(mirror:=false,way:=1) -> void:
	if picked=="": return
	var shape:String=Q.GOODS[picked][1]
	var fixed:=anchor+grip
	if mirror:
		grip.x=Grid.bounds(shape,rot).x-1-grip.x
		rot=Grid.mirror(rot)
	else:
		for i in (3 if way<0 else 1):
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
		var reason:=message
		_cancel()
		message=reason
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
	_distance(false,cursor)
	_ticket={}
	_pulling=false
	_armed=false
	_outside=false
	_travel=0.
	_turning=0
	_corner_turn=false
	_edge_turn=false
	picked=""
	dragging=false
	message=""
	_gloss.clear()
	queue_redraw()

func _back() -> void:
	if _near: _distance(false,cursor)
	elif picked!="" or _armed or _pulling or _outside: _cancel()
	else: p.command.emit("back")

func _offer()->bool:
	return order.accepted and (order.offered or order.unread)

func _proceed() -> void:
	if _turning or _pulling or dragging or _near: return
	if not order.accepted or order.due:
		p.command.emit("back")
		return
	if order.offered:
		if order.start_next(): _save()
	elif order.unread:
		order.read_reply()
		job=order.current()
		_cancel()
		_save()
	elif picked!="": _put()
	elif _armed: _end_zip(true)
	else: _start_zip(false)

func _photo_face(surface:Node2D,back:bool) -> void:
	surface.draw_set_transform(Vector2.ZERO,0.,PHOTO.size/200.)
	Art._photo(surface,back,true)

func _detail_rect() -> Rect2:
	var dim:=Vector2(Grid.bounds(Q.GOODS[_peek][1],_angle))
	var extent:=dim*minf(640./dim.x,552./dim.y)
	if _peek in ["tag","seal"]: extent=Vector2.ONE*370.
	return Rect2(BOARD.get_center()-extent*.5,extent)

func _distance(close:bool,at:Vector2) -> void:
	if close==_near: return
	_gloss.clear()
	_turning=0
	if close:
		if dragging or _pulling or _armed or not _active(): return
		_peek=picked if picked!="" else _piece_at(at)
		if _peek=="": return
		_angle=rot if picked!="" else order.layout.get(_peek,{}).get("rot",0)
		if _peek=="family":
			_photo=Leaf.new()
			add_child(_photo)
			_photo.setup(PHOTO.get_center(),PHOTO.size,_photo_face,p.quiet_motion or T.reduced,-.023,bool(_angle&4))
			_photo.set_process_input(false)
			_photo.tap_to_turn=true
	else:
		if _photo:
			_photo.cancel()
			_photo.hide()
			_photo.queue_free()
			_photo=null
		_angle=0
		_peek=""
	_near=close
	queue_redraw()

func _twist(mirror:bool,way:=1) -> void:
	if not _near: _rotate(mirror,way)
	elif _photo: _photo.flip()
	else:
		_angle=Grid.mirror(_angle) if mirror else ((_angle&4)|posmod(_angle+way,4))
		_gloss.clear()
		_cue("click")

func _corner(id:String,at:Vector2) -> bool:
	if id=="": return false
	var pose:Dictionary=order.layout[id]
	var q:=at-ORIGIN-Vector2(pose.x,pose.y)*100.
	var span:=Vector2(Grid.bounds(Q.GOODS[id][1],pose.rot))*100.
	return minf(q.x,span.x-q.x)<22. and minf(q.y,span.y-q.y)<22.

func _edge(id:String,at:Vector2)->bool:
	if id=="" or id not in ["ticket","card","slip","map","tag","family"]: return false
	var pose:Dictionary=order.layout[id]
	var across:float=at.x-ORIGIN.x-pose.x*100.
	return minf(across,Grid.bounds(Q.GOODS[id][1],pose.rot).x*100.-across)<19.

func _settle_turn() -> void:
	var error:String=order.check(picked,anchor,rot)
	if error=="":
		_put()
	else:
		_cancel()
		message=error
		_cue("warn")

func _begin_turn(button:int) -> void:
	_turning=button
	_down=cursor
	_twisted=false

func _motion(at:Vector2) -> void:
	cursor=at
	if _pulling:
		_slide_zip(at)
		return
	if _armed: return
	if _turning:
		var delta:=at-_down
		if _edge_turn:
			# 按住宽边从一边掀到另一边，越过中心才算翻面。退回这一侧可当场反悔。
			var pose:Dictionary=order.layout[picked]
			var bounds:=Grid.bounds(Q.GOODS[picked][1],pose.rot)
			var middle:float=ORIGIN.x+(pose.x+bounds.x*.5)*100.
			_twisted=(_down.x-middle)*(at.x-middle)<0.
			rot=Grid.mirror(pose.rot) if _twisted else pose.rot
			anchor=Vector2i(pose.x,pose.y)
			return
		if _corner_turn:
			var center:=ORIGIN+(Vector2(anchor)+Vector2(Grid.bounds(Q.GOODS[picked][1],rot))*.5)*100.
			var arc:=(_down-center).angle_to(at-center)
			if absf(arc)>.62:
				_twist(false,1 if arc>0. else -1)
				_twisted=true
				_down=at
			return
		if _near:
			if absf(delta.x)>=72. and not _twisted:
				_twist(true)
				_twisted=true
			elif absf(delta.y)>=72. and absf(delta.y)>absf(delta.x):
				_twist(false,signi(int(delta.y)))
				_twisted=true
				_down=at
		elif absf(delta.x)>=62. and absf(delta.x)>=absf(delta.y):
			_twist(false,signi(int(delta.x)))
			_twisted=true
			_down=at
		elif absf(delta.y)>62. and not _twisted:
			_twist(true)
			_twisted=true
		return
	if not _near and picked!="" and BOARD.has_point(at):
		anchor=_cell(at)-grip
		message=""
	_probe(at)

func _release(button:int) -> void:
	if _turning:
		if button==_turning:
			var tap:=not _twisted and _down.distance_to(cursor)<7.
			_turning=0
			if _edge_turn or _corner_turn:
				_edge_turn=false
				_corner_turn=false
				if _twisted and get_viewport_rect().has_point(cursor): _settle_turn()
				else: _cancel()
			elif tap:
				if button==MOUSE_BUTTON_RIGHT: _back()
				else: _twist(true)
		elif button==MOUSE_BUTTON_LEFT:
			# 松掉拿着东西的手时，不能让另一只按键延后落格。
			_cancel()
		return
	if button!=MOUSE_BUTTON_LEFT: return
	if _outside:
		_outside=false
		if not DESK.has_point(cursor) and get_viewport_rect().has_point(cursor): _back()
		return
	if _pulling:
		_slide_zip(cursor)
		var d:=cursor-_down
		var aligned:=absf(d.cross(_track()))<=59. and d.dot(_track())<=Art.TRACK+62.
		_end_zip(_travel>=.94 and aligned and get_viewport_rect().has_point(cursor))
		return
	if not dragging: return
	dragging=false
	if BOARD.has_point(cursor):
		anchor=_cell(cursor)-grip
		if _held_cell and cursor.distance_to(_contact)<7.: return
		_put()
	elif _held_cell and get_viewport_rect().has_point(cursor):
		_lift(picked)
	elif cursor.distance_to(_contact)>=7.: _cancel()

func _mouse(event:InputEventMouseButton) -> void:
	cursor=get_global_transform().affine_inverse()*event.position
	var button:=event.button_index
	if button==MOUSE_BUTTON_LEFT and event.pressed and event.double_click: return
	if _photo and (_photo.held or _photo._on_sheet(cursor) and button==MOUSE_BUTTON_LEFT):
		_photo._input(event)
		return
	if not event.pressed:
		if _edge_turn and button==_turning: _motion(cursor)
		_release(button)
		return
	if _turning or _pulling:
		if button==MOUSE_BUTTON_RIGHT: _cancel()
		return
	if _armed:
		if button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: _cancel()
		return
	if button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if _near:
			if button==MOUSE_BUTTON_WHEEL_DOWN: _distance(false,cursor)
		elif picked!="":
			_rotate(false,1 if button==MOUSE_BUTTON_WHEEL_UP else -1)
		elif button==MOUSE_BUTTON_WHEEL_UP:
			_distance(true,cursor)
		return
	var id:=_piece_at(cursor)
	if button==MOUSE_BUTTON_RIGHT:
		if _near: _distance(false,cursor)
		elif picked!="" and BOARD.has_point(cursor): _begin_turn(button)
		elif id!="" and picked=="" and BOARD.has_point(cursor): _lift(id)
		else: _back()
		return
	if button!=MOUSE_BUTTON_LEFT: return
	if _near:
		if not _photo and _detail_rect().has_point(cursor): _begin_turn(button)
		else: _distance(false,cursor)
		return
	if not DESK.has_point(cursor):
		_outside=true
		return
	if _offer() and NEXT.has_point(cursor):
		_proceed()
		return
	if not _active(): return
	if picked=="" and _on_handle(cursor):
		_start_zip(true)
	elif BOARD.has_point(cursor):
		_held_cell=picked=="" and id!=""
		if _held_cell:
			_pick(id,_cell(cursor))
			if picked!="" and (_corner(id,cursor) or _edge(id,cursor)):
				_corner_turn=_corner(id,cursor)
				_edge_turn=not _corner_turn
				_begin_turn(button)
				return
		_contact=cursor
		dragging=picked!=""
	elif id!="":
		if picked==id and choices.size()>1:
			_change_stock()
			return
		_pick(id)
		_held_cell=false
		_contact=cursor
		dragging=picked!=""
	elif picked!="": _cancel()

func _keyboard(key:Key) -> void:
	if key==KEY_ESCAPE: _back()
	elif _turning or _pulling or dragging or (_photo and _photo._moving()): return
	elif _armed:
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _proceed()
		else: _cancel()
	elif key in [KEY_Z,KEY_PLUS,KEY_EQUAL,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT]:
		_distance(not _near if key==KEY_Z else key in [KEY_PLUS,KEY_EQUAL,KEY_KP_ADD],cursor)
	elif _near:
		if key in [KEY_R,KEY_F,KEY_LEFT,KEY_RIGHT]: _twist(key==KEY_F,-1 if key==KEY_LEFT else 1)
		elif key in [KEY_T,KEY_TAB]: _probe(cursor,true)
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _distance(false,cursor)
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _proceed()
	elif not _active(): return
	elif key>=KEY_1 and key<KEY_1+job.order.size(): _pick(job.order[key-KEY_1])
	elif key==KEY_T: _probe(cursor,true)
	elif picked!="":
		var dirs:={KEY_LEFT:Vector2i.LEFT,KEY_RIGHT:Vector2i.RIGHT,KEY_DOWN:Vector2i.DOWN,KEY_UP:Vector2i.UP}
		match key:
			KEY_R: _rotate()
			KEY_F: _rotate(true)
			KEY_TAB: _change_stock()
			KEY_DELETE,KEY_BACKSPACE: _lift(picked)
			_:
				if key in dirs:
					message=""
					anchor=(anchor+dirs[key]).clamp(Vector2i.ZERO,Q.SIZE-Grid.bounds(Q.GOODS[picked][1],rot))

func handle_cursor(at:Vector2) -> int:
	if dragging or _turning or _pulling or (_photo and _photo.held): return Input.CURSOR_DRAG
	if _near: return Input.CURSOR_MOVE if (_photo._on_sheet(at) if _photo else _detail_rect().has_point(at)) else Input.CURSOR_ARROW
	if _offer() and NEXT.has_point(at): return Input.CURSOR_POINTING_HAND
	if not _active() or _armed: return Input.CURSOR_ARROW
	if picked=="" and _on_handle(at): return Input.CURSOR_MOVE
	var id:=_piece_at(at)
	if id!="" and picked=="":
		if BOARD.has_point(at) and (_corner(id,at) or _edge(id,at)): return Input.CURSOR_HSIZE
		return Input.CURSOR_MOVE
	if picked!="" and BOARD.has_point(at): return Input.CURSOR_DRAG
	if id!="" and id==picked and choices.size()>1: return Input.CURSOR_POINTING_HAND
	return Input.CURSOR_ARROW

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not is_inside_tree() or not can_process() or is_queued_for_deletion() or p.page!="parcel": return
	if event is InputEventMouseMotion:
		if _photo and _photo.held: _photo._input(event)
		else: _motion(get_global_transform().affine_inverse()*event.position)
	elif event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		_mouse(event)
	elif event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		if not event.echo or event.keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]: _keyboard(event.keycode)
	if is_inside_tree(): queue_redraw()

func _geometry(id:String)->Dictionary:
	if id=="" or not _active(): return {}
	if _near and _peek==id:
		var rect:=_detail_rect()
		return {"at":rect.position,"rot":_angle,"unit":rect.size.x/Grid.bounds(Q.GOODS[id][1],_angle).x}
	if picked==id: return {"at":ORIGIN+Vector2(anchor)*100.,"rot":rot,"unit":100.}
	if order.layout.has(id):
		var pose:Dictionary=order.layout[id]
		return {"at":ORIGIN+Vector2(pose.x,pose.y)*100.,"rot":pose.rot,"unit":100.}
	var r:=_bed(job.order.find(id))
	return {"at":r.position,"rot":0,"unit":r.size.x/Grid.bounds(Q.GOODS[id][1]).x}

func _probe(at:Vector2,keyboard:=false)->void:
	_gloss.clear()
	if not _active() or dragging or _turning or _pulling or _armed or _photo: return
	var id:=_peek if _near else (picked if picked!="" else _piece_at(at))
	if id not in Art.WORDS: return
	var part:=_geometry(id)
	var ink:=Art.imprint(id,part.at,part.rot,part.unit)
	if keyboard: _gloss.cycle(ink,1)
	else: _gloss.probe(ink,at)

func _mark_cell(id:String,pose:Dictionary,tone:Color)->void:
	var cells:Array=order.cells(id,pose)
	# 只留物件外沿的粉笔痕，凹口与夹缝要看得清。
	for cell in cells:
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if cell+d in cells: continue
			var center:=ORIGIN+Vector2(cell)*100.+Vector2(50,50)+Vector2(d)*49.
			var edge:=Vector2(d).orthogonal()*48.
			draw_dashed_line(center-edge,center+edge,Color(tone,.84),2.4,9.)

func _tray() -> void:
	var taut:=_pulling or _armed or picked=="" and _on_handle(cursor)
	_bag.material.set_shader_parameter("pull",1. if order.due else _travel)
	_bag.material.set_shader_parameter("tension",1. if taut and _active() else 0.)
	_bag.material.set_shader_parameter("ready",1. if _can_seal() else 0.)
	if not _active(): return
	if picked!="": Art.seams(self,BOARD.get_center(),job.dir)
	for i in job.order.size():
		var id:String=job.order[i]
		if id==picked or _near and id==_peek: continue
		var obj:=_geometry(id)
		if not order.layout.has(id):
			if Q.GOODS[id][2]!="" and order.stock(s,id).is_empty():
				Note.missing(self,_row(i),id)
				continue
			var diff:=_bed(i).get_center()
			if _home(cursor)==id and not _near and picked=="":
				T.shade(self,_bed(i).grow(21.),Vector2(.51,.55),.63)
			if p.show_keys: T.text(self,str(i+1),_row(i).position.x-8,diff.y+8,T.px(T.CAPTION),T.SOFT)
		elif picked=="" and (id==_problem.get("id","") or id==_problem.get("other","")):
			_mark_cell(id,order.layout[id],T.RUST)
		Art.prop(self,id,obj.at,obj.rot,obj.unit)
	if picked!="":
		var pos:=ORIGIN+Vector2(anchor)*100.
		if dragging and not BOARD.has_point(cursor):
			pos=cursor-(Vector2(grip)+Vector2(.5,.5))*100.
		else:
			var error:String=order.check(picked,anchor,rot)
			_mark_cell(picked,{"x":anchor.x,"y":anchor.y,"rot":rot},T.MINT if error=="" else T.RUST)
		Art.prop(self,picked,pos,rot,100)
	if _near:
		T.shade(self,Rect2(-105,-65,1050,989),Vector2(.5,.5),.98)
		if not _photo:
			var part:=_geometry(_peek)
			Art.prop(self,_peek,part.at,part.rot,part.unit)

func _draw() -> void:
	if not p: return
	_tray()
	Note.draw(self)
