extends Control
## 查看时停表。手和门保持接触才计入现场，动作和手劲都不进存档。
const Access=preload("res://raid/trail_access.gd")
const Iron=preload("res://ui/gate_iron.gd")
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Dial=preload("res://ui/filter_dial.gd")
var dial:=Dial.new()
var panel
var route:Dictionary
var door:Dictionary
var selected:=""
var hover:=""
var action:=""
var amount:=0.
var _source:=""
var _start:Vector2
var _demand:=0.
var _reason:=""
var _tool:=""
var _tool_id:=""
var _started:=false
var _jam:=0.
var _origin:=""
var _session:int
var _run:int

func setup(p,access:Dictionary)->void:
	panel=p
	route=access
	_session=p.s.get_instance_id()
	_run=p.s.run.get_instance_id()
	_origin=p.s.harbor.trail.at
	door=Iron.DOORS[route.id]
	size=Vector2(1600,900)
	set_meta("own_surface",true)
	focus_mode=FOCUS_ALL
	set_process(false)
	focus_exited.connect(cancel)
	mouse_filter=MOUSE_FILTER_STOP
	visibility_changed.connect(cancel)
	get_window().mouse_exited.connect(_leave)
	add_child(dial)
	dial.position=Vector2(65,46)
	dial.sync(p.s.run,true)
	_find_tool()
	grab_focus()
	_describe()

func _find_tool()->void:
	_tool=""
	_tool_id=""
	if not route.front: return
	var wanted:=Access.tool(panel.s)
	if wanted=="": return
	for item in panel.s.inv.list_at("bag"):
		if panel.s.inv.info(item.kind).name==wanted:
			_tool=item.kind
			_tool_id=item.id
			return

func _exit_tree()->void:
	cancel()

func _describe()->void:
	var text:=""
	if route.front:
		text="按住%s撬闩。"%Keys.label(KEY_E)
		if _tool=="": text=Access.blocked(panel.s,route,"pry")
		text+="下方向选撞门，按住生效。"+cost()
	else: text="按住%s向左抽闩。"%Keys.label(KEY_E)
	accessibility_name=Access.DOORS[route.id].name+"　"+_name(selected)
	accessibility_description=text+"松手停下。Esc 退后。"

func _name(which:String)->String:
	match which:
		"smash": return {"plank":"撞断木板","shutter":"撞开卷闸","mesh":"撞断横档"}[route.kind]
		"bolt": return "抽闩"
		"pry": return "撬闩"
	return ""

func cost()->String:
	if panel.s.body.stamina<Access.FORCE: return "体力不足，至少要 %d"%Access.FORCE
	return "体力 −%d　会惊动巡逻的人"%Access.FORCE

func current(g)->bool:
	var s=g.s
	if not is_visible_in_tree() or panel.page!="barrier" or panel.card!=self or s.get_instance_id()!=_session or s.run.get_instance_id()!=_run: return false
	if g.focus_lost or g.paused or g.layout.visible or g.world.stair or not s.run.active(s) or s.run.carrying() or not s.harbor.roaming or s.harbor.trail.at!=_origin: return false
	if g.world.nearby()!=panel.arg or not s.harbor._close(s,route.x,route.level) or Access.ReturnLoad.overload(s): return false
	return Access.routes(s).get(panel.arg,{})==route

func _problem(method:String)->String:
	var reason:=Access.blocked(panel.s,route,method)
	if reason!="" or method!="pry": return reason
	var item:Dictionary=panel.s.inv.items.get(_tool_id,{})
	if item.get("loc")!="bag" or item.get("kind")!=_tool: return "手里的东西换了。"
	return ""

func _begin(method:String,source:String,at:=Vector2.ZERO)->void:
	if method=="" or action!="": return
	_find_tool()
	_reason=_problem(method)
	_describe()
	if _reason!="":
		if panel.sound: panel.sound.cue("muffled")
		if not panel.quiet_motion:
			_jam=1.
			set_process(true)
	else:
		action=method
		_source=source
		_start=at
		_demand=0. if source=="mouse" and method!="smash" else 1.
		_started=_demand>0.
		if panel.sound and method!="smash": panel.sound.cue("plate")
	queue_redraw()

func holding()->bool:
	return action!="" and _started

func _process(dt:float)->void:
	_jam=maxf(0.,_jam-dt*5.)
	if _jam==0.: set_process(false)
	queue_redraw()

func cancel()->void:
	_source=""
	_started=false
	_jam=0.
	set_process(false)
	_demand=0.
	action=""
	amount=0.
	_reason=""
	queue_redraw()

func _leave()->void:
	if _source=="mouse": cancel()
	hover=""
	queue_redraw()

func step_time(dt:float)->float:
	if not holding(): return 0.
	_reason=_problem(action)
	if _reason!="":
		var reason:=_reason
		cancel()
		_reason=reason
		_find_tool()
		_describe()
		return 0.
	if _demand<1.: return maxf(0.,dt)
	return clampf(dt,0.,(1.-amount)*float(Access.WORK[action][0]))

func advance(dt:float)->bool:
	if not holding(): return false
	amount=minf(_demand,amount+dt/float(Access.WORK[action][0]))
	dial.sync(panel.s.run,true)
	queue_redraw()
	return amount+.00001>=1.

func ready_for(g,id:String,method:String)->bool:
	return holding() and action==method and amount+.00001>=1. and panel.arg==id and current(g) and _problem(method)==""

func _inside(pos:Vector2)->bool:
	return Rect2(39,36,1522,828).has_point(pos)

func _hover(pos:Vector2)->void:
	var next:=Iron.hit(door,route.front,pos) if _inside(pos) else ""
	if hover==next: return
	selected=""
	hover=next
	_reason=""
	queue_redraw()

func harbor_pointer()->int:
	if _source=="mouse": return Input.CURSOR_DRAG
	if hover=="smash": return Input.CURSOR_POINTING_HAND
	if hover!="": return Input.CURSOR_MOVE
	return Input.CURSOR_ARROW

func _drag(pos:Vector2)->void:
	if not _inside(pos):
		cancel()
		return
	var shift:=pos-_start
	match action:
		"pry":
			if absf(shift.x)>205. or shift.y < -71. or shift.y>305.:
				cancel()
				return
			_demand=clampf(shift.y/Iron.PUSH,0.,1.)
		"bolt":
			if absf(shift.y)>115. or shift.x>69. or shift.x < -435.:
				cancel()
				return
			_demand=clampf(-shift.x/Iron.TRAVEL,0.,1.)
		"smash":
			if Iron.hit(door,true,pos)!="smash": cancel()
			return
	if _demand>=.06: _started=true
	if _started and _demand<.02: cancel()
	queue_redraw()

func _pointer(ev:InputEventMouse)->bool:
	var pos:=get_global_transform().affine_inverse()*ev.position
	if ev is InputEventMouseMotion:
		if _source=="mouse":
			if not ev.button_mask&MOUSE_BUTTON_MASK_LEFT: cancel()
			else: _drag(pos)
		elif action=="": _hover(pos)
		# 让视口更新悬停控件，供雾港指针和滤罐读数使用。
		return false
	if not ev is InputEventMouseButton: return false
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		_retire()
		return true
	if ev.button_index!=MOUSE_BUTTON_LEFT: return true
	if not ev.pressed:
		if _source=="mouse":
			cancel()
			_hover(pos)
		return true
	if action!="":
		if _source!="mouse": cancel()
		return true
	if not _inside(pos) or (panel.show_keys and Rect2(1360,28,240,89).has_point(pos)):
		_retire()
		return true
	selected=""
	_hover(pos)
	_begin(hover,"mouse",pos)
	return true

func _retire()->void:
	cancel()
	panel.command.emit("back")

func _choose(method:String)->void:
	if not route.front: method="bolt"
	selected=method
	hover=""
	_reason=""
	_describe()
	queue_redraw()

func handle(ev:InputEvent)->bool:
	if ev is InputEventMouse: return _pointer(ev)
	var button:=""
	var code:=0
	var down:=false
	if ev is InputEventKey:
		button="key/"+str(ev.keycode)
		code=ev.keycode
		down=ev.pressed
		if ev.echo: return true
		if down and (ev.alt_pressed or ev.ctrl_pressed or ev.meta_pressed):
			cancel()
			return false
	elif ev is InputEventJoypadButton:
		button="pad/%d/%d"%[ev.device,ev.button_index]
		down=ev.pressed
		code={JOY_BUTTON_A:KEY_SPACE,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT}.get(ev.button_index,0)
	else: return false
	if not down:
		if button==_source: cancel()
		return true
	if code==KEY_ESCAPE:
		_retire()
		return true
	if action!="":
		if _source!=button: cancel()
		return true
	if code in [KEY_ENTER,KEY_KP_ENTER] and selected=="":
		_retire()
		return true
	if code in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER] or (ev is InputEventKey and Keys.resolve(code)==KEY_E):
		if selected=="": _choose("pry" if route.front else "bolt")
		_begin(selected,button)
	elif code==KEY_TAB: _choose("smash" if selected=="pry" else "pry")
	elif code in [KEY_DOWN,KEY_RIGHT]: _choose("smash")
	elif code in [KEY_UP,KEY_LEFT]: _choose("pry")
	return true

func _line(body:String,at:Vector2,tone:Color,px:int)->void:
	if body=="": return
	var width:=T.FONT.get_string_size(body,0,-1,px).x
	var x:=clampf(at.x-width*.5,58.,1542.-width)
	var box:=Rect2(x-21,at.y-px*.94,width+42,px*1.88)
	T.shade(self,box.grow_individual(118,27,118,27),Vector2(.5,.5),.99)
	if T.deep: T.carbon(self,box,.94)
	T.text(self,body,x,at.y+px*.35,px,tone)

func _draw()->void:
	var focus:=action if action!="" else (hover if hover!="" else selected)
	var tool:=_tool if focus=="pry" else ""
	var recoil:=sin(_jam*PI*2.)*_jam*.034 if focus=="pry" else 0.
	Iron.paint(self,route.id,not route.front,action,focus,amount+recoil,tool,0.,_demand)
	var hints:bool=panel.show_keys
	var px:=T.px(T.BODY)
	if hints: _line("Esc  退后",Vector2(1450,71),T.SOFT,px)
	var note:=""
	if _reason!="" and focus!="smash": note=_reason
	elif focus=="pry" or focus=="bolt":
		if focus=="pry" and _tool=="": note=Access.blocked(panel.s,route,"pry")
		elif hints:
			var verb:="向下压" if route.front else "向左抽闩"
			var mouse:=_source=="mouse" or (action=="" and hover!="")
			if mouse: note="握住往下撬" if route.front else "往左拉"
			else: note="按住 "+Keys.label(KEY_E)+"  "+verb
			if route.front: note+="　不伤"+panel.s.inv.info(_tool).name
	elif focus=="" and hints:
		note="↑  撬闩" if route.front else "按住 "+Keys.label(KEY_E)+"  向左抽闩"
	_line(note,Vector2(door.seam-473,door.y-155),T.PAPER,px)
	if route.front and action!="pry":
		var impact:=_name("smash")
		if hints and focus=="smash" and panel.s.body.stamina>=Access.FORCE:
			impact=("按住" if hover=="smash" else "按住 "+Keys.label(KEY_E)+"  ")+impact
			if action=="smash": impact="松手停下"
		elif hints and focus=="": impact="↓  "+impact
		_line(impact+"　"+cost(),Vector2(door.split,836),T.FOCUS if focus=="smash" else T.GOLD,px)
