extends Control
## Translate scene key presses into the original action keys. Menus, text input,
## placements and inventory gestures retain their own context-specific bindings.
const T=preload("res://ui/theme.gd")
const ACTIONS:={
	KEY_A:["left","向左"],KEY_D:["right","向右"],KEY_SHIFT:["run","按住跑步"],KEY_ALT:["sprint","按住加速跑"],
	KEY_W:["up","上楼"],KEY_S:["down","下楼"],
	KEY_E:["use","就近互动"],KEY_TAB:["bag","背包与装备"],KEY_P:["mobile","手机"],KEY_J:["bulletin","日志"],
	KEY_C:["camera","切换镜头"],KEY_H:["markers","交互提示"],KEY_T:["clock","目标、就寝与滤罐"],
	KEY_CTRL:["sneak","静步开关"],KEY_SPACE:["evade","侧闪"],KEY_K:["pulse","近身回应"],
	KEY_Q:["call","回声与喝止"],KEY_R:["echo","回声匣"],KEY_L:["light","手电筒"],KEY_F1:["help","操作说明"],
	KEY_B:["bag","背包备用键"],KEY_F:["light","照明备用键"],KEY_M:["atlas","翻看旧纸图"],KEY_1:["wheel","按住切换手持"]
}
const LABELS:={KEY_TAB:"Tab",KEY_SPACE:"空格",KEY_SHIFT:"Shift",KEY_ALT:"Alt",KEY_CTRL:"Ctrl",KEY_UP:"↑",KEY_DOWN:"↓",KEY_LEFT:"←",KEY_RIGHT:"→"}
static var _binding:Dictionary={}
static var _inverse:Dictionary={}
var _buttons:Dictionary={}
var _hint:Label
var _waiting:=0

static func key(default_key:int) -> int:
	return _binding.get(default_key,default_key)

static func resolve(actual:int) -> int:
	if _inverse.has(actual): return _inverse[actual]
	return 0 if _binding.has(actual) else actual

static func label(default_key:int) -> String:
	var actual:=key(default_key)
	return LABELS.get(actual,OS.get_keycode_string(actual))

static func hint(action:int,verb:String,enabled:bool)->String:
	return label(action)+"  "+verb if enabled and action!=0 else verb

static func dump() -> Dictionary:
	var result:={}
	for original in _binding: result[str(original)]=_binding[original]
	return result

static func _valid(code:int) -> bool:
	if code in [KEY_ESCAPE,KEY_NONE,KEY_UNKNOWN,KEY_ENTER,KEY_KP_ENTER,KEY_META,KEY_PRINT,KEY_CAPSLOCK]: return false
	return code>0 and code<=KEY_CODE_MASK and not OS.get_keycode_string(code).is_empty()

static func _install(next:Dictionary) -> void:
	_binding=next
	_inverse.clear()
	var cleared:={}
	for original in ACTIONS:
		var assigned:=key(original)
		_inverse[assigned]=original
		var action:String="harbor_"+ACTIONS[original][0]
		if not InputMap.has_action(action): InputMap.add_action(action)
		if not cleared.has(action):
			InputMap.action_erase_events(action)
			cleared[action]=true
		var ev:=InputEventKey.new()
		ev.keycode=assigned
		InputMap.action_add_event(action,ev)

static func restore(data:Variant) -> void:
	var next:={}
	var seen:={}
	if data is Dictionary:
		for original in ACTIONS:
			var code=data.get(str(original),original)
			if not (code is int or code is float) or not is_finite(code) or code!=int(code) or not _valid(int(code)) or seen.has(int(code)):
				next.clear()
				break
			seen[int(code)]=true
			if int(code)!=original: next[original]=int(code)
	_install(next)

static func rebind(original:int,actual:int) -> String:
	if not ACTIONS.has(original) or not _valid(actual): return "请换一个键，Esc 保留用于返回。"
	for other in ACTIONS:
		if original!=other and key(other)==actual:
			return "%s 已用于「%s」，请换一个键。"%[label(other),ACTIONS[other][1]]
	var next:=_binding.duplicate()
	if original==actual: next.erase(original)
	else: next[original]=actual
	_install(next)
	return ""

func setup(p) -> void:
	var width:=1220 if T.large else 1020
	p._card("场景键位",width,802)
	p.card.add_child(self)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var column:=floori((width-92.)*.5)
	var i:=0
	for original in ACTIONS:
		var x:=44+column*int(i>=12)
		var y:=97+46*(i%12)
		p._label(ACTIONS[original][1],x,y,column-205,45,T.px(20))
		var area:=Rect2(x+column-205,y,172,45)
		var b:=T.button(p.card,label(original),area,_arm.bind(original),false,T.px(19))
		b.accessibility_name=ACTIONS[original][1]+"　"+label(original)
		b.focus_entered.connect(p._focus_tick)
		p._choices.append(b)
		_buttons[original]=b
		i+=1
	p._line(660)
	_hint=p._label("选择一项后按下新键。",44,684,width-369,74,T.px(19),T.SOFT)
	var reset:=T.button(p.card,"恢复默认",Rect2(width-294,691,242,61),_reset,false,T.px(20))
	p._choices.append(reset)
	_buttons[KEY_A].grab_focus()

func _arm(original:int) -> void:
	if _waiting: _buttons[_waiting].text=label(_waiting)
	_waiting=original
	_buttons[original].text="…"
	_hint.text=ACTIONS[original][1]+"　按新键，Esc 取消。"

func _finish(note:String) -> void:
	_waiting=0
	for original in _buttons:
		_buttons[original].text=label(original)
		_buttons[original].accessibility_name=ACTIONS[original][1]+"　"+label(original)
	_hint.text=note

func _reset() -> void:
	restore({})
	_finish("已恢复默认键位。")

func _notification(what:int) -> void:
	if _waiting and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_finish("已取消。")

func _input(ev:InputEvent) -> void:
	if not _waiting or not is_visible_in_tree() or not ev is InputEventKey or not ev.pressed: return
	get_viewport().set_input_as_handled()
	if ev.echo: return
	if ev.keycode==KEY_ESCAPE:
		_finish("已取消。")
		return
	if ev.meta_pressed or (ev.alt_pressed and ev.keycode!=KEY_ALT) or (ev.ctrl_pressed and ev.keycode!=KEY_CTRL) or (ev.shift_pressed and ev.keycode!=KEY_SHIFT):
		_hint.text="请按单个按键。"
		return
	var error:=rebind(_waiting,ev.keycode)
	if error!="":
		_hint.text=error
		return
	_finish("%s　已改为 %s。"%[ACTIONS[_waiting][1],label(_waiting)])
