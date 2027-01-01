extends RefCounted
## 看现场只暂收字和回答。对话节点、进行中的来客和交易锁都留在原处。
const Keys=preload("res://ui/keymap.gd")
var _source:=""
var _hidden:Array[CanvasItem]=[]
var _focus:Control

func active()->bool:
	return _source!=""

static func _hold(ev:InputEvent,right:bool)->String:
	if ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_MIDDLE: return "middle"
		if right and ev.button_index==MOUSE_BUTTON_RIGHT: return "right"
	elif ev is InputEventKey and ev.keycode==Keys.key(KEY_C):
		if ev.pressed and (ev.alt_pressed or ev.meta_pressed or ev.ctrl_pressed or ev.echo): return ""
		return "camera"
	elif ev is InputEventJoypadButton and ev.button_index==JOY_BUTTON_RIGHT_STICK:
		return "stick"
	return ""

func handle(owner:Control,ev:InputEvent,parts:Array,right:=false,drawn:=false)->bool:
	var which:=_hold(ev,right)
	if active():
		if (which==_source and not ev.is_pressed()) or (ev is InputEventKey and ev.pressed and ev.keycode==KEY_ESCAPE):
			finish(owner)
		return true
	if which=="" or not ev.is_pressed() or not owner.is_visible_in_tree(): return false
	if ev is InputEventMouseButton and ev.button_mask&MOUSE_BUTTON_MASK_LEFT: return false
	var original:=owner.get_viewport().gui_get_focus_owner()
	for part in parts:
		if not is_instance_valid(part) or not part is CanvasItem or not part.visible: continue
		if original and (original==part or part.is_ancestor_of(original)): _focus=original
		_hidden.append(part)
		part.hide()
	if _hidden.is_empty() and not drawn: return false
	_source=which
	owner.queue_redraw()
	return true

func finish(owner:Control,restore_focus:=true)->void:
	if not active(): return
	_source=""
	for part in _hidden:
		if is_instance_valid(part) and not part.is_queued_for_deletion(): part.show()
	_hidden.clear()
	if restore_focus and is_instance_valid(_focus) and _focus.is_inside_tree() and _focus.is_visible_in_tree() and _focus.focus_mode!=Control.FOCUS_NONE:
		_focus.grab_focus()
	_focus=null
	owner.queue_redraw()
