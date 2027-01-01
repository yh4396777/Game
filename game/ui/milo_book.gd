extends Control
## 柜台上先扣住手册，翻过来仍有一张压住红漂的领货票。只有松手才算揭开。
signal revealed
signal reframed
const Ink=preload("res://ui/field_ink.gd")
const PHONE:=Vector2(381,340)
const COVER:=Rect2(87,246,458,164)
var _enlarged:=""
var _weigh:Ink
const Leaf=preload("res://ui/paper_leaf.gd")
const Art=preload("res://ui/milo_sketch.gd")
const SHEET:=Vector2(632,416)
const SLIP:=Rect2(-229,-82,458,164)
const TILT:=-.036
const LEDGE:=Vector2(1257,631)
const BENCH:=Vector2(1036,660)
var _tail:=BENCH
var _raised:=0.
var _page:Leaf
var _slip:Node2D
var _frame:=""
var _action:=""
var _compare:=false
var _still:=false
var _held:=false
var _touch:=Vector2.ZERO
var _rest:=Vector2.ZERO
var _travel:=0.
var _move:Tween
var _reverse:Node2D

func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1600,900)
	get_window().focus_exited.connect(cancel)

func _page_art(surface:Node2D,back:bool)->void:
	Art.manual(surface,Rect2(Vector2.ZERO,SHEET),back)
	if back:
		_reverse=surface
		# 翻到一半也不能从纸下偷看到鱼漂。
		if _frame=="book": Art.slip(surface,COVER)

func _ticket()->void:
	Art.slip(_slip,SLIP)

func present(beat:Dictionary,still:bool)->void:
	cancel()
	_still=still
	if _frame!=beat.row[0]: _enlarged=""
	_frame=beat.row[0]
	_weigh=Art.weigh_ink(_enlarged=="weigh") if _frame=="weigh" else null
	_action=""
	if beat.stage=="lamps" and beat.i==1: _action="flip"
	if beat.stage=="wood": _action="slide"
	if beat.stage=="drawing" and beat.i==1: _action="tin"
	if beat.stage=="metal": _action="board"
	_tail=LEDGE if _action=="board" else BENCH
	_raised=0.
	_compare=beat.pictured
	var show_book:=_frame in ["book","drawn","brass","wood","float"]
	var open:=_frame!="book"
	if _page and (not show_book or open!=_page.back):
		_page.hide()
		_page.queue_free()
		_page=null
		_reverse=null
		_slip.hide()
		_slip.queue_free()
	if show_book:
		if not _page:
			_page=Leaf.new()
			add_child(_page)
			_page.setup(Vector2(1201,343),SHEET,_page_art,still,TILT,open)
			_page.set_process_input(false)
			_page.tap_to_turn=true
			_page.settled.connect(_turned)
			_page.magnified.connect(_magnify)
			_slip=Node2D.new()
			add_child(_slip)
			_slip.draw.connect(_ticket)
		if _reverse and open:
			_reverse.queue_redraw()
			_reverse.get_viewport().render_target_update_mode=SubViewport.UPDATE_ONCE
			_page._pose(_page.angle)
		_slip.visible=open and _frame!="float"
		_align()
	queue_redraw()

func _sheet()->Transform2D:
	return _page.get_transform()*_page.sheet_frame()

func _align()->void:
	var plane:=_sheet()
	_rest=plane*COVER.get_center()
	_slip.scale=plane.get_scale()
	_place(Vector2.ZERO)

func _magnify(near:bool)->void:
	_page.position=Vector2(-42,-25) if near else Vector2.ZERO
	_align()
	reframed.emit()

func _phone()->bool:
	return _compare and _page and _page.back

func _ratio()->float:
	return .85 if _enlarged=="phone" else .75

func _phone_area()->Rect2:
	var span:=Vector2(882,636)*_ratio()
	return Rect2(PHONE-span*.5,span)

func _covered(point:Vector2)->bool:
	return _page and _slip.visible and SLIP.has_point(_slip.get_transform().affine_inverse()*point)

# 只把露出来的本页与已拍照片交给读屏。领货票在纸面上方，不能穿票取字。
func lettering()->Ink:
	var visible_ink:=Ink.new()
	if _weigh: return _weigh
	if not _page: return visible_ink
	var plane:=_sheet()
	for mark in Art.lettering(Rect2(Vector2.ZERO,SHEET),_page.back).lines:
		var placed:Dictionary=mark.duplicate()
		placed.place=plane*mark.place
		if _slip.visible and SLIP.intersects(_slip.get_transform().affine_inverse()*placed.place*mark.rect): continue
		visible_ink.lines.append(placed)
	if _phone(): visible_ink.lines.append_array(Art.phone_ink(PHONE,_ratio(),false).lines)
	return visible_ink

func _object(point:Vector2)->String:
	if _weigh and Art.SCALE_RECT.has_point(_weigh.frame.affine_inverse()*point): return "weigh"
	if _phone() and _phone_area().has_point(point): return "phone"
	if _covered(point): return "ticket"
	if _page and _page._on_sheet(point-_page.position): return "book"
	return ""

func over(point:Vector2)->bool:
	return _object(point)!=""

func zoom(mode:int,point:=Vector2.INF)->bool:
	if busy(): return true
	var item:=_object(point) if point.is_finite() else ""
	if item=="": item="weigh" if _weigh else ("phone" if _enlarged=="phone" else "book")
	if item in ["ticket","book"]:
		if not _page: return false
		if mode==0 or _page.near!=(mode>0):
			_enlarged=""
			_page.zoom()
			queue_redraw()
	else:
		var increase:=_enlarged!=item if mode==0 else mode>0
		if increase and _page and _page.near: _page.zoom()
		_enlarged=item if increase else ""
		if _weigh: _weigh=Art.weigh_ink(increase)
		reframed.emit()
		queue_redraw()
	return true

func margin(gloss)->void:
	if not gloss.visible: return
	if _weigh: gloss.beside(_weigh.frame*Art.SCALE_RECT)
	elif _page and not _phone(): gloss.beside(_sheet()*Rect2(Vector2.ZERO,SHEET))

func _draw()->void:
	if _frame=="weigh": Art.weigh(self,_weigh)
	elif _phone(): Art.phone(self,PHONE,_ratio())
	if _action in ["tin","board","slide"]:
		Art.pencil(self,_tail,.12+_raised*.28,_raised)

func _turned(back:bool)->void:
	if back and _action=="flip": revealed.emit()

func _place(offset:Vector2)->void:
	_slip.position=_rest+offset
	_slip.rotation=_sheet().get_rotation()+offset.x*.00026

func _point()->Vector2:
	return LEDGE if _action=="tin" else BENCH

func _arc(t:float,start:Vector2)->void:
	_raised=sin(t*PI)
	_tail=start.lerp(_point(),smoothstep(0.,.95,t))+Vector2(0,-53.*_raised)
	queue_redraw()

func _tap()->void:
	if _still:
		_done()
		return
	_move=create_tween()
	_move.tween_method(_arc.bind(_tail),0.,1.,.22)
	_move.tween_callback(_done)

func _release()->void:
	_held=false
	_tail=LEDGE if _action=="board" else BENCH
	_raised=0.
	_place(Vector2.ZERO)
	queue_redraw()

func _done()->void:
	_move=null
	revealed.emit()

func _remove()->void:
	if _still:
		_done()
		return
	_move=create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var offset:=_slip.position-_rest
	var end:=offset.normalized()*365. if offset.length()>14. else Vector2(110,245)
	_move.tween_method(_place,offset,end,.18)
	_move.tween_callback(_done)

func busy()->bool:
	return _held or (_page and _page._moving()) or (_move!=null and _move.is_running())

func cancel()->void:
	if _page: _page.cancel()
	if _held or _move:
		if _move: _move.kill()
		_move=null
		_release()

func direct()->bool:
	return _action in ["flip","slide"]

func cursor(point:Vector2)->int:
	if _held or (_page and _page.held): return Input.CURSOR_DRAG
	if _action in ["tin","board"] and _pen(point): return Input.CURSOR_MOVE
	var piece:=_object(point)
	if (_action=="slide" and piece=="ticket") or (_action=="flip" and piece=="book"): return Input.CURSOR_MOVE
	return Input.CURSOR_ARROW if piece!="" else -1

func _pen(point:Vector2)->bool:
	return Rect2(-222,-18,241,36).has_point((point-_tail).rotated(-.12))

func operate()->bool:
	if busy(): return true
	match _action:
		"flip": _page.flip()
		"slide": _remove()
		"tin","board": _tap()
		_: return false
	return true

func handle(ev:InputEvent)->bool:
	if not ev is InputEventMouse: return false
	var at:Vector2=get_global_transform().affine_inverse()*ev.position
	var left:bool=ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT
	if _page and _page.held:
		_page._input(ev)
		return true
	if busy() and not _held: return true
	if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and over(at):
		if ev.pressed and not _held: zoom(1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -1,at)
		return true
	if not _held:
		if not left or not ev.pressed: return false
		var item:=_object(at)
		if _action=="flip" and item=="book":
			_page._input(ev)
			return true
		if item!="" and (_action!="slide" or item!="ticket"): return true
		if _action not in ["slide","tin","board"]: return false
	if _action in ["tin","board"]:
		if _held:
			var offset:=at-_touch
			_travel=maxf(_travel,offset.length())
			var origin:=BENCH if _action=="tin" else LEDGE
			_tail=(origin+offset).clamp(Vector2(345,590),Vector2(1320,678))
			_raised=minf(1.,offset.length()*.024)
			queue_redraw()
			if left and not ev.pressed:
				_held=false
				if _travel<7. or (absf(_tail.x-_point().x)<85. and absf(at.y-_point().y)<86.): _tap()
				else: _release()
			return true
		if not left or not ev.pressed or busy(): return false
		if not _pen(at): return false
		_touch=at
		_held=true
		_travel=0.
		return true
	if _held:
		var delta:=at-_touch
		_travel=maxf(_travel,delta.length())
		_place(delta)
		if left and not ev.pressed:
			_held=false
			if Rect2(28,20,1544,747).has_point(at) and (_travel<7. or absf(delta.x)>222. or absf(delta.y)>98.):
				_remove()
			else:
				_place(Vector2.ZERO)
		return true
	if left and ev.pressed and not busy() and _covered(at):
		_held=true
		_touch=at
		_travel=0.
		return true
	return false
