extends Node
## 雾港的原生指针。只读当前操作，不改变焦点和输入事件。
const Art=preload("res://art/cursor.svg")
const Handset=preload("res://ui/handset.gd")
const Grid=preload("res://ui/sale_grid.gd")
const Display=preload("res://ui/window_display.gd")
const Pinned=preload("res://ui/pinned_pack.gd")
const SHAPES:=[Input.CURSOR_ARROW,Input.CURSOR_POINTING_HAND,Input.CURSOR_MOVE,
	Input.CURSOR_DRAG,Input.CURSOR_IBEAM,Input.CURSOR_VSIZE]
# 美术稿每格 64。开掌和握拳共用食指指节，拾起物件时不跳动。
const TIPS:=[Vector2(5,5),Vector2(14,4),Vector2(16,12),
	Vector2(16,12),Vector2(4,59),Vector2(32,32)]

var textures:={}
var tips:={}
var pixels:=0
var shape:int=Input.CURSOR_ARROW
var point:=Vector2.ZERO
var _game
var _native:=false
var _left:=false
var _inside:=true
var _pressed:Control

func _ready()->void:
	_game=get_parent()
	process_mode=Node.PROCESS_MODE_ALWAYS
	process_priority=95
	point=get_viewport().get_mouse_position()
	_native=DisplayServer.get_name()!="headless"
	_fit()

func _fit()->void:
	var size:=get_window().size
	var scale:=minf(float(size.x)/1280.,float(size.y)/720.)
	var side:=clampi(roundi(scale*30.),27,49)
	if _game.panel.large_type: side+=5
	if OS.has_feature("web"): side=mini(32,side)
	if pixels==side: return
	pixels=side
	for i in SHAPES.size(): tips[SHAPES[i]]=(TIPS[i]*side/64.).round()
	if not _native: return
	var atlas:=Art.get_image()
	var cell:=atlas.get_height()
	for i in SHAPES.size():
		var picture:=atlas.get_region(Rect2i(i*cell,0,cell,cell))
		picture.resize(side,side,Image.INTERPOLATE_LANCZOS)
		var slot:int=SHAPES[i]
		textures[slot]=ImageTexture.create_from_image(picture)
		Input.set_custom_mouse_cursor(textures[slot],slot,tips[slot])

func _exit_tree()->void:
	if _native:
		for slot in SHAPES: Input.set_custom_mouse_cursor(null,slot)
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_WM_MOUSE_EXIT]:
		_pressed=null
		_left=false
		_inside=false
		_shape(Input.CURSOR_ARROW)
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_WM_MOUSE_ENTER]:
		_inside=true

func _input(event:InputEvent)->void:
	if not event is InputEventMouse: return
	point=event.position
	_inside=true
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			_left=event.pressed
			_pressed=get_viewport().gui_get_hovered_control() if _left else null
		elif event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			_left=false
			_pressed=null

func _shape(value:int)->void:
	shape=value
	# 不设置全局默认形状。那一操作会补发一次移动事件，影响拖放及键盘焦点。
	if _native and int(Input.get_current_cursor_shape())!=value:
		DisplayServer.cursor_set_shape(value)

func _process(_delta:float)->void:
	_fit()
	if not _inside or _game.focus_lost or not _game.is_visible_in_tree():
		_left=false
		_pressed=null
		_shape(Input.CURSOR_ARROW)
		return
	if get_viewport().gui_is_dragging():
		_shape(Input.CURSOR_DRAG)
		return
	var surface:=_surface()
	if surface>=0:
		_shape(surface)
		return
	var over:=get_viewport().gui_get_hovered_control()
	if is_instance_valid(_pressed) and _pressed.is_visible_in_tree() and _left:
		over=_pressed
	if is_instance_valid(over) and over.is_visible_in_tree() and not over.is_queued_for_deletion():
		_shape(_control(over))
	else:
		_shape(_scene())

func _control(over:Control)->int:
	var node:Node=over
	while node is Control:
		if node is BaseButton:
			if node.disabled: return Input.CURSOR_ARROW
			var intent:String=node.get_meta("intent","")
			if intent.begins_with("cart_qty/"): return Input.CURSOR_IBEAM
			if intent.begins_with("facility/slot:"):
				return Input.CURSOR_POINTING_HAND if node.get_meta("material_chosen",false) else Input.CURSOR_MOVE
			if node.mouse_default_cursor_shape!=Control.CURSOR_ARROW: return _state(node.mouse_default_cursor_shape)
			return Input.CURSOR_POINTING_HAND
		if node is LineEdit or node is TextEdit:
			return Input.CURSOR_IBEAM if node.editable else Input.CURSOR_ARROW
		if node is Pinned and node._source!="": return Input.CURSOR_DRAG
		if node.has_method("harbor_pointer"): return node.harbor_pointer()
		if node is Grid: return _sale(node)
		if node is Handset:
			if node.moving: return Input.CURSOR_DRAG
			if Rect2(80,27,453,70).has_point(point-node.bezel.position): return Input.CURSOR_MOVE
			return Input.CURSOR_ARROW
		if node.mouse_default_cursor_shape!=Control.CURSOR_ARROW:
			return _state(node.mouse_default_cursor_shape)
		node=node.get_parent()
	return Input.CURSOR_ARROW

func _state(slot:int)->int:
	if slot==Input.CURSOR_DRAG and not _left: return Input.CURSOR_MOVE
	return slot

# 这些工作面在 _input 中先收走鼠标事件，视口上一次悬停的控件可能已经失效。
func _surface()->int:
	var desk=_game.record_desk
	if desk.visible and is_instance_valid(desk.surface): return desk.surface.handle_cursor(point)
	var panel=_game.panel
	if not panel.visible: return -1
	if panel.look.active(): return Input.CURSOR_ARROW
	if panel.page=="antique" and is_instance_valid(panel.antique):
		return panel.antique.tag.handle_cursor(point)
	if panel.page=="desk" and is_instance_valid(panel.card):
		var tag:Node=panel.card.find_child("PriceTag",true,false)
		if is_instance_valid(tag) and tag.has_method("handle_cursor"): return tag.handle_cursor(point)
	if panel.page=="night" and is_instance_valid(panel.card):
		if panel.card.name=="NightThreshold": return panel.card.mouse_default_cursor_shape
		for paper in panel.card.get_children():
			if paper.has_method("handle_cursor"): return paper.handle_cursor(point)
	if panel.page in ["quay","pilot"] and is_instance_valid(panel.card): return panel.card.mouse_default_cursor_shape
	if panel.page=="neighbours" and is_instance_valid(panel.card) and panel.card.has_meta("trace_desk"):
		return panel.card.get_meta("trace_desk").handle_cursor(point)
	if panel.page=="salvage" and is_instance_valid(panel.salvage): return panel.salvage.handle_cursor(point)
	if panel.page not in ["hands","parcel","vitrine","field_detail","family_print","pickup_visit","inspect","radio","lock","trunk"] or panel.get_child_count()==0: return -1
	var view:Node=panel.get_child(0)
	if view is Display:
		if view.dragging!="": return Input.CURSOR_DRAG
		for key in view.actions:
			if view.actions[key].has_point(point): return Input.CURSOR_POINTING_HAND
		if Display.LIGHT.has_point(point) or (Display.DEPTH.has_point(point) and view.display.placements.has(view.selected)):
			return Input.CURSOR_MOVE
		if Display.GLASS.has_point(point) and view.selected!="": return Input.CURSOR_MOVE
		if Display.PEEK.has_point(point): return Input.CURSOR_POINTING_HAND
	if view is Control and view.has_method("handle_cursor"):
		return view.handle_cursor(view.get_global_transform().affine_inverse()*point)
	return -1

func _sale(grid:Grid)->int:
	if grid._drag!="" and _left: return Input.CURSOR_DRAG
	if grid._pending or grid._writing() or grid._comparing: return Input.CURSOR_ARROW
	var local:Vector2=grid.get_global_transform_with_canvas().affine_inverse()*point
	if grid._shelf.active:
		if grid._shelf._chosen!="": return Input.CURSOR_DRAG
		if Grid.Shelf.AREA.has_point(local):
			if grid._shelf._item_at(local)>=0: return Input.CURSOR_MOVE
			if Grid.Shelf.TOGGLE.has_point(local) or Grid.Shelf.UP.has_point(local) or Grid.Shelf.DOWN.has_point(local):
				return Input.CURSOR_POINTING_HAND
			if Grid.Shelf.LAST.has_point(local) and grid._can_pack(): return Input.CURSOR_POINTING_HAND
			return Input.CURSOR_ARROW
	if not grid._read_only:
		if grid._guest.has("shift_limit") and Grid.UNITS.has_point(local): return Input.CURSOR_IBEAM
		if Grid.BACK.has_point(local) or grid._shelf_button().has_point(local): return Input.CURSOR_POINTING_HAND
		if grid._can_ring() and (Grid.CONFIRM.has_point(local) or (Grid.KEYS.has_point(local) and not grid._frame().has_point(local))):
			return Input.CURSOR_POINTING_HAND
	if grid._hover!="" and (grid._read_only or grid._eligible(grid._hover)): return Input.CURSOR_POINTING_HAND
	if grid._frame().has_point(local):
		if grid._clear_rect.has_point(local) or grid._filter_rect.has_point(local) or grid._all_rect.has_point(local):
			return Input.CURSOR_POINTING_HAND
		if local.y-grid._window.position.y<65: return Input.CURSOR_MOVE
	return Input.CURSOR_ARROW

func _scene()->int:
	if not _game._loaded or _game.panel.visible or _game.layout.visible or _game.record_desk.visible or _game.field_wheel.visible:
		return Input.CURSOR_ARROW
	if _game.opening.visible or _game.film.visible or _game.overnight.visible or _game.work_action.active or _game.halls.visible:
		return Input.CURSOR_ARROW
	if _game.grip.held!="" and _game.grip._mouse: return Input.CURSOR_DRAG
	var world=_game.world
	if not world.is_visible_in_tree() or not world.active or world.stair or world.gate_work or _game._closing:
		return Input.CURSOR_ARROW
	var id:String=world.at_pointer(world.stage.to_local(point))
	if id=="" or not world.places.has(id): return Input.CURSOR_ARROW
	var near:bool=world.nearby()==id
	if near and _game.grip.applies(_game,id): return Input.CURSOR_MOVE
	if near or world.closeup.visible: return Input.CURSOR_POINTING_HAND
	return Input.CURSOR_ARROW
