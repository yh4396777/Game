extends Button
## 只试摆当前配方。拖动时预览，松手才改变投料草稿，开工仍要另行确认。
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const Bakery=preload("res://world/bakery_art.gd")
const Wood=preload("res://art/walnut_case.png")
const C=preload("res://shop/facility_catalog.gd")
const OVEN:=Rect2(0,0,263,373)
const BOARD:=Rect2(8,48,250,288)
signal trial(n:int)
signal accepted
var _panel
var _machine:String
var _recipe:String
var _oven:bool
var _product:String
var _each:int
var capacity:int
var filled:int
var _current:int
var preview:int
var proposed:=0
var _held:=false
var _grip_y:=0.

func setup(p,id:String,u:Dictionary,line:String,lots:int)->void:
	_panel=p
	_machine=id
	_recipe=line
	_oven=u.plan=="stove"
	_current=lots
	preview=lots
	capacity=C.lot_capacity(u,line)
	var out:Dictionary=C.machine_recipe(u,line).out
	_product=out.keys()[0]
	_each=out[_product]
	p.card.add_child(self)
	name="BatchRack"
	position=Vector2(51,103)
	size=Vector2(293,376)
	flat=true
	for state in ["normal","disabled","hover","pressed","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	filled=lots
	if capacity==1:
		disabled=true
		focus_mode=Control.FOCUS_NONE
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		return
	set_meta("intent","facility/rack:"+id)
	accessibility_name=("炉架" if _oven else "料架")+"，%d 批，最多 %d 批"%[lots,capacity]
	accessibility_description="左右键减量或加量，上下键离开。"
	mouse_default_cursor_shape=Control.CURSOR_VSIZE
	focus_entered.connect(p._focus_tick)
	mouse_entered.connect(p._hover.bind(self))
	pressed.connect(func():
		if not _held and is_visible_in_tree(): accepted.emit())
	focus_exited.connect(_cancel)
	p._choices.append(self)
	var count:Label=p._label("",51,482,263,47,T.px(20),T.PAPER)
	count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	trial.connect(func(n): count.text="%d / %d %s"%[n,capacity,"层" if _oven else "批"])
	trial.emit(lots)

# 炉口与场景使用同一幅原画，点击区域跟着画上的层板走。
func shelf(n:int)->Vector2:
	if not _oven: return Vector2(BOARD.get_center().x,BOARD.end.y-(n-.5)*BOARD.size.y/capacity)
	var crop:Rect2=Bakery.BODY[capacity-1]
	var k:=minf(OVEN.size.x/crop.size.x,OVEN.size.y/crop.size.y)
	return Vector2(OVEN.get_center().x,OVEN.end.y-(crop.end.y-Bakery.SHELVES[capacity-1][n-1]+32.)*k)

func _nearest(pt:Vector2)->int:
	for n in range(1,capacity):
		if pt.y>=(shelf(n).y+shelf(n+1).y)*.5: return n
	return capacity

func _try(n:int)->void:
	if n==preview: return
	preview=n
	trial.emit(n)
	queue_redraw()

func _grip(point:Vector2)->void:
	_grip_y=clampf(point.y,shelf(capacity).y,shelf(1).y)
	_try(_nearest(point) if Rect2(Vector2.ZERO,size).has_point(point) else _current)
	queue_redraw()

func _cancel()->void:
	if not _held: return
	_held=false
	_try(_current)
	queue_redraw()

func dragging()->bool:
	return _held

func _apply(n:int)->void:
	_held=false
	queue_redraw()
	n=clampi(n,1,capacity)
	if n==_current:
		_try(_current)
		return
	if _panel.page!="facilities" or _panel.arg.get_slice(":",2)!=_recipe: return
	proposed=n
	_panel.command.emit("facility/lots:%s:%d"%[_machine,n])
	proposed=0

func _gui_input(event:InputEvent)->void:
	if not event is InputEventMouseButton or not event.pressed or disabled: return
	if event.button_index==MOUSE_BUTTON_LEFT:
		accept_event()
		grab_focus()
		_held=true
		_grip(event.position)
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()
		grab_focus()
		_apply(_current+(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1))

func _input(event:InputEvent)->void:
	if not is_visible_in_tree() or disabled: return
	if _held:
		get_viewport().set_input_as_handled()
		if event is InputEventMouseMotion or event is InputEventMouseButton:
			var point:Vector2=get_global_transform().affine_inverse()*event.position
			var n:=_nearest(point) if Rect2(Vector2.ZERO,size).has_point(point) else _current
			if event is InputEventMouseMotion: _grip(point)
			elif event.button_index==MOUSE_BUTTON_LEFT and not event.pressed: _apply(n)
			elif event.button_index==MOUSE_BUTTON_RIGHT and event.pressed: _cancel()
		elif event is InputEventKey and event.keycode==KEY_ESCAPE: _cancel()
		return
	if not has_focus() or not event is InputEventKey or not event.pressed: return
	var n:=_current
	match event.keycode:
		KEY_LEFT,KEY_MINUS,KEY_KP_SUBTRACT: n-=1
		KEY_RIGHT,KEY_PLUS,KEY_EQUAL,KEY_KP_ADD: n+=1
		KEY_HOME: n=1
		KEY_END: n=capacity
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			get_viewport().set_input_as_handled()
			if not event.echo: accepted.emit()
			return
		_: return
	get_viewport().set_input_as_handled()
	_apply(n)

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: _cancel()

func _draw()->void:
	if _oven:
		Bakery.oven(self,{"tier":capacity,"dir":1,"mirror":false,
			"batch":{}},OVEN,Color.WHITE,0)
		var k:=minf(OVEN.size.x/Bakery.BODY[capacity-1].size.x,OVEN.size.y/Bakery.BODY[capacity-1].size.y)
		for n in preview:
			var center:=shelf(n+1)+Vector2(12*k if capacity==3 else 0.,0)
			for i in _each:
				var box:=Rect2(center+Vector2(-129+i*130,-30)*k,Vector2(125,67)*k)
				Icons.draw_item(self,_product,box,_tone(n+1),i==1,0,true)
	else:
		_board()
	if capacity==1: return
	var x:=271.
	var bottom:=shelf(1).y
	var top:=shelf(capacity).y
	# 用原画里烤盘的黄铜横杆和推车的木把手。手柄跟手，档位跟最近的层板。
	draw_set_transform(Vector2(x,top-12),PI*.5)
	draw_texture_rect_region(Bakery.Ovens,Rect2(0,-3,bottom-top+24,6),Rect2(202,948,244,12),Color(.68,.68,.7))
	draw_set_transform(Vector2.ZERO)
	for n in range(1,capacity+1):
		var y:=shelf(n).y
		draw_line(Vector2(x+6,y),Vector2(x+15,y),T.SOFT,1.6,true)
	var at:=Vector2(x,_grip_y if _held else shelf(preview).y)
	var hot:=has_focus() or is_hovered() or _held
	draw_set_transform(at,0.,Vector2(-1,1))
	draw_texture_rect_region(Bakery.Ovens,Rect2(-21,-7,43,18),Rect2(631,954,67,29),Color("090706bd"))
	draw_texture_rect_region(Bakery.Ovens,Rect2(-21,-10,43,18),Rect2(631,954,67,29),Color(1.38,1.36,1.28) if hot else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if has_focus(): T.pointer(self,at+Vector2(28,0),T.FOCUS,-4.)

func _tone(n:int)->Color:
	return Color.WHITE if n<=filled else Color(.88,.92,1.,.37)

func _board()->void:
	var h:=BOARD.size.y/capacity
	for j in capacity:
		var y:=BOARD.position.y+j*h
		var base:=Rect2(BOARD.position.x,y,BOARD.size.x,h+1)
		draw_texture_rect_region(Wood,base,Rect2(0,0,836,229) if not j else Rect2(0,229,836,193))
		if capacity-j>preview: continue
		var w:=minf(88.,213./_each)
		for k in _each:
			var x:=base.get_center().x+w*(k-_each*.5)
			Icons.stock(self,_product,Rect2(x,base.end.y-w-13,w,w),_tone(capacity-j))
