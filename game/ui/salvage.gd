extends Control
## 按住才动手，松开只损失实际过去的时间。再次按下从头起手。
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Salvage=preload("res://raid/salvage.gd")
const R=preload("res://raid/receptacles.gd")
const Sheet=preload("res://art/harbor_salvage.png")
const Chalk=preload("res://ui/charcoal.gd")
const Parts=preload("res://art/loose_parts.gd")
const Grip=preload("res://ui/salvage_grip.gd")
var _rack:Grip
var _action:Label
var _marks:=PackedStringArray()
var panel
var loc:String
var uid:String
var receipt:String
var _source:Rect2
var _buttons:Array[Button]=[]
var _grip:Button
const Dial=preload("res://ui/filter_dial.gd")
var _dial:=Dial.new()
var _air:Label
var _loose:=false
var _released:=false
var _key:=0
var _elapsed:=0.
var _cable:Dictionary
var _lines:Array=[]
var _slots:Array[Button]=[]
const Rig=preload("res://ui/haul_rig.gd")
var _tags:={}
const KNOB:=Rect2(602,438,112,68)
const MECHANISM:=Rect2(225,151,510,524)
var _by_handle:=false
var _hover_knob:=false

func setup(p,id:String) -> void:
	panel=p
	add_child(_dial)
	loc=id
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(1600,900)
	get_window().mouse_exited.connect(_lost_pointer)
	if id=="street_fixture":
		_freight(p)
		return
	var item:=Salvage.available(p.s,id)
	if not item:
		p.clear()
		return
	uid=item.id
	var style:=R.style(id)
	var part:Dictionary=Salvage.PARTS[style]
	_source=part.src
	var product:=Salvage.title(p.s,item)
	_loose=not Salvage.loose(p.s,id).is_empty()
	receipt=product+"已装进背包。"
	_rack=Grip.new(style,_source,Parts.piece(item),_loose)
	p._area(0,0,1600,900)
	p.card.set_meta("own_surface",true)
	p.card.accessibility_name=part.name
	var quality:=preload("res://shop/landed_goods.gd").kept_quality(item,p.s.inv.bag_tier)
	var condition:="%d g　带回后 %d 分"%[p.s.inv.grams_of(item),quality]
	var why:String=p.s.inv.room_for(item.kind,"bag")
	var risk:String=preload("res://pack/return_load.gd").preview(p.s,item)
	var note:String=Salvage.use_for(p.s,item,style)
	# 窄口与装包先于销路。没有眼前的订单或行情时，不在机架边讲配方。
	var detail:String=why if why!="" else risk
	if detail=="" and note!=part.use: detail=note
	var y:=301 if detail!="" else 374
	p._label(product,934,y,592,75,T.px(T.TITLE)).add_theme_font_override("font",T.display())
	p._label(condition,934,y+83,592,55,T.px(T.BODY))
	if detail!="": p._paragraph(detail,934,y+174,592,202,T.px(T.BODY),T.SOFT if why=="" and risk=="" else T.RUST)
	_action=p._label("",126,755,830,69,T.px(T.BODY))
	_action.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_air=T.label(self,"",Rect2(80,139,680,65),T.px(T.BODY),T.RUST)
	_show_air()
	var origin:String="%s，%s，%s。"%[part.name,product,condition]
	if detail!="": origin+=detail+"\n"
	var verb:String="拿起"+product if _loose else str(part.verb)
	var direct:=_target(p,_rack.part,"salvage_take",Callable())
	direct.accessibility_name=verb
	direct.accessibility_description=origin
	_buttons.append(direct)
	_marks.append(verb if _loose else verb+"　·　有响声")
	if _loose:
		direct.accessibility_description+="已经拆下。松开%s拿起，右键取消。"%Keys.label(KEY_E)
	else:
		var slow:=_target(p,_rack.latch,"salvage_quiet",Callable())
		_buttons.append(slow)
		_marks.append(_rack.verb()+"　·　无声")
		var hold:="按住%s或回车，松手停下。"%Keys.label(KEY_E)
		direct.accessibility_description+="有响声，可能惊动巡逻。"+hold
		slow.accessibility_name=_rack.verb()
		slow.accessibility_description=origin+"慢拆无声，耗时更久。"+hold
	var close:=_close(p,"留在原处")
	for button in _buttons:
		button.disabled=why!=""
		button.focus_entered.connect(_mark.bind(button))
		button.focus_exited.connect(_unmark.bind(button))
	if why!="": close.grab_focus()
	else: direct.grab_focus()

func _mark(button:Button)->void:
	# 初始焦点只服务键盘和读屏，玩家主动选到握点才说响不响。
	if panel._building or button.disabled: return
	var i:=_buttons.find(button)
	if panel.show_keys: _action.text=Keys.hint(KEY_E,_marks[i],true)
	elif not _loose: _action.text="有响声" if i==0 else "慢拆无声"
	_action.add_theme_color_override("font_color",T.RUST if i==0 and not _loose else T.PAPER)

func _unmark(button:Button)->void:
	if _grip==button: cancel()
	_action.text=""

func _close(p,description:String)->Button:
	var close:=T.button(p.card,"×",Rect2(1486,41,66,64),p.command.emit.bind("back"),false,T.px(T.TITLE))
	close.set_meta("intent","back")
	close.accessibility_name=description
	close.focus_entered.connect(p._focus_tick)
	close.mouse_entered.connect(_hover.bind(close))
	p._choices.append(close)
	return close

func _hover(button:Button)->void:
	# Viewport 会在 _input 之前发 mouse_entered。键盘尚未松开时仍由它控制。
	if _grip: return
	panel._hover(button)
	if _rack and button in _buttons and button.has_focus(): _mark(button)

# 货签只记本站当天的托运物。看单不配货，拉近后才用原来的翻盖、解锁或拆包操作。
func _freight(p) -> void:
	var s=p.s
	_lines=s.harbor.TrailRun.StreetLife.lines_at_winch(s)
	for line in _lines:
		if line.direct: _cable=line
	if not _cable:
		p.clear()
		return
	loc=_cable.loc
	_source=Salvage.PARTS.winch.src
	var t=s.harbor.trail
	p._area(0,0,1600,900)
	p.card.accessibility_name=t.Roads.name_of(t.road)+"　货运绞盘"
	for line in _lines: _tags[line.slot]=_cargo(line)
	if _lines.size()>1:
		if p.sound:
			p.sound.tune(p.s.inv.items[_cable.radio].device.freq)
			tree_exiting.connect(p.sound.radio.bind(-1.))
		for line in _lines:
			var tag:Dictionary=_tags[line.slot]
			var b:=_target(p,Rig.reach(line.slot,false),"wire_%d"%line.slot,_select_line.bind(line.slot))
			(b as Rig.Pickup).empty=tag.text==""
			b.accessibility_name=_description(line)
			_slots.append(b)
	var crank:=_target(p,KNOB,"haul",Callable())
	crank.name="WinchGrip"
	_buttons.append(crank)
	var close:=_close(p,"离开绞盘")
	_air=T.label(self,"",Rect2(80,139,680,65),T.px(T.BODY),T.RUST)
	_show_air()
	_set_line(_cable)
	if crank.disabled and not _slots: close.grab_focus()

# 透明控件只承接读屏和键盘焦点。鼠标在实物范围内命中。
func _target(p,rect:Rect2,op:String,call:Callable)->Button:
	var b:Button
	var board:=op=="salvage_take" and _rack.kind=="wood"
	if board or op.begins_with("wire_"):
		b=Grip.Board.new() if board else Rig.Pickup.new()
		add_child(b)
		b.position=rect.position
		b.size=rect.size
		if call.is_valid(): b.pressed.connect(call)
		b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	else:
		b=T.button(self,"",rect,call)
	b.set_meta("intent",op)
	b.set_meta("custom_focus",true)
	b.focus_entered.connect(p._focus_tick)
	b.focus_entered.connect(queue_redraw)
	b.focus_exited.connect(queue_redraw)
	b.mouse_entered.connect(_hover.bind(b))
	for style in ["normal","hover","pressed","focus","disabled"]:
		b.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	p._choices.append(b)
	return b

# 只取货签明说的品类。夹层即便排在首件，也不透露名称、数量或缩略图。
func _cargo(line:Dictionary) -> Dictionary:
	var s=panel.s
	var names:=PackedStringArray()
	var goods:Array=s.harbor.TrailRun.manifest(s,line)
	var sample:=""
	const Landed=preload("res://shop/landed_goods.gd")
	# 清单先报原箱余货，再报尚未入箱的来货。自存的普通油布不能借箱号改成蓝印。
	var cloth:Array=s.inv.list_at(line.loc).filter(func(item): return item.kind in ["oilskin","raincoat"])
	for kind in goods:
		if preload("res://raid/find_grade.gd").is_red(kind): continue
		var study:=""
		if kind in ["oilskin","raincoat"]:
			if cloth:
				study=Chalk.Indigo.study(cloth.pop_front())
			elif line.loc==Landed.PRINT_BIN and kind=="oilskin":
				study=Chalk.Indigo.ROLL
		var product:String=s.inv.info(kind).name
		if study==Chalk.Indigo.ROLL: product=Landed.PRINT_CLOTH
		if study==Chalk.Indigo.COAT: product=Landed.PRINT_COAT
		if product not in names: names.append(product)
		if sample=="": sample=study if study!="" else kind
	if names.is_empty() and goods: names.append("封装件")
	return {"text":"、".join(names),"sample":sample}

func _description(line:Dictionary)->String:
	var tag:Dictionary=_tags[line.slot]
	return "%d 号索　%s　%s"%[line.slot+1,R.label(line.loc),tag.text if tag.text!="" else "已空"]

func _lost_pointer()->void:
	_hover_knob=false
	if _by_handle: cancel()
	else: queue_redraw()

func _select_line(slot:int) -> void:
	if not is_visible_in_tree() or not can_process() or panel.salvage!=self or slot<0 or slot>=_slots.size(): return
	cancel()
	var selected:Dictionary=_lines[slot]
	if selected!=panel.s.harbor.TrailRun.StreetLife.cable(panel.s,slot): return
	if panel.sound and selected!=_cable: panel.sound.cue("dial")
	_set_line(selected)

func _set_line(selected:Dictionary)->void:
	_cable=selected
	loc=selected.loc
	for i in _slots.size():
		_slots[i].accessibility_description="已挂索" if i==selected.slot else "换到这条货索"
	var action:=_buttons[0]
	action.disabled=_tags[selected.slot].text==""
	action.accessibility_name=_description(selected)
	action.accessibility_description="" if action.disabled else ("通电。" if selected.powered else "手摇。")+"按住"+Keys.label(KEY_E)+"或握把拉近，松手停下。"
	if not action.disabled: action.grab_focus()
	elif _slots: _slots[selected.slot].grab_focus()
	queue_redraw()

func holding() -> bool:
	return _grip!=null and not _loose

func _show_air() -> void:
	var run=panel.s.run
	_dial.sync(run,true)
	_dial.position=Vector2(70,49)
	_dial.accessibility_description="滤罐耗尽会撤回，带不走物资。"
	_check_dial()

func _process(_delta:float)->void:
	_check_dial()

func _check_dial()->void:
	if not _air: return
	var warn:bool=_dial.visible and _dial.low and _dial.inspecting()
	if warn!=_air.visible or not _air.text:
		_air.text=_dial.accessibility_description
		_air.visible=warn
		queue_redraw()

func quiet() -> bool:
	return _buttons.size()>1 and _grip==_buttons[1]

func hauling() -> bool:
	return not _cable.is_empty()

func cancel() -> void:
	_by_handle=false
	_grip=null
	_released=false
	_key=0
	_elapsed=0.
	queue_redraw()

func _release(inside:bool) -> void:
	if _loose and inside and _grip and _grip.has_focus() and not _grip.disabled:
		_released=true
		panel.command.emit("salvage_lift")
	cancel()

func lifting() -> bool:
	return _loose and _released and _grip!=null and panel.salvage==self

func handle_cursor(at:Vector2)->int:
	if _by_handle and _grip: return Input.CURSOR_DRAG
	return Input.CURSOR_POINTING_HAND if _at(at) else -1

func _at(at:Vector2)->Button:
	for button in _buttons:
		if button is Grip.Board and not button._has_point(at-button.global_position): continue
		if not button.disabled and button.get_global_rect().has_point(at): return button
	return null

func handle(ev:InputEvent) -> bool:
	if not is_visible_in_tree() or panel.page!="salvage" or panel.salvage!=self or not can_process(): return false
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT:
		if ev.pressed:
			if _grip: cancel()
			else: panel.command.emit("back")
		return true
	var target:Button
	var code:=0
	if hauling() and ev is InputEventMouseMotion:
		var on_knob:=handle_cursor(ev.position)==Input.CURSOR_POINTING_HAND
		if _hover_knob!=on_knob:
			_hover_knob=on_knob
			queue_redraw()
	elif _rack and not _grip and ev is InputEventMouseMotion:
		var over:=_at(ev.position)
		if over: _mark(over)
		else: _action.text=""
		queue_redraw()
	if ev is InputEventKey:
		code=ev.keycode
		if not ev.pressed:
			if _key!=code: return false
			_release(true)
			return true
		var use:=Keys.resolve(code)==KEY_E
		if not use and _grip and code in [KEY_UP,KEY_DOWN,KEY_TAB,KEY_LEFT,KEY_RIGHT]: cancel()
		var focus:=get_viewport().gui_get_focus_owner()
		if use:
			if hauling(): target=_buttons[0]
			elif focus in _buttons: target=focus
			else: return true
		elif _slots and code in [KEY_LEFT,KEY_RIGHT]:
			if not ev.echo: _select_line(posmod(_cable.slot+(1 if code==KEY_RIGHT else -1),_slots.size()))
			return true
		elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			if focus in _buttons: target=focus
		if not target: return false
		if ev.echo: return true
	elif ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		if not ev.pressed:
			if not _grip or _key!=0: return false
			_release(_at(ev.position)==_grip)
			return true
		target=_at(ev.position)
		if _grip:
			if _grip==target: return true
			cancel()
			if target: return true
		if target and ev.double_click and not hauling(): return true
	elif ev is InputEventMouseMotion and _grip:
		# 手按住零件时不把焦点让给经过的邻件。键盘动手不受鼠标漂移影响。
		if _by_handle:
			var inside:=MECHANISM.has_point(ev.position) if hauling() else _rack.on_grip(ev.position,quiet(),_elapsed/_duration())
			if not inside: cancel()
		return true
	if not target: return false
	if not _grip and not target.disabled:
		if hauling() and panel.s.harbor.TrailRun.StreetLife.cable(panel.s,_cable.slot)!=_cable:
			cancel()
			return true
		if not hauling() and Salvage.available(panel.s,loc).get("id","")!=uid: return true
		_grip=target
		_key=code
		_by_handle=ev is InputEventMouseButton
		_grip.grab_focus()
		if _rack: _mark(target)
		queue_redraw()
	return true

func _duration() -> float:
	if hauling(): return 1. if _cable.powered else 4.
	return Salvage.HOLD*(2. if quiet() else 1.)

func step_time(delta:float) -> float:
	return clampf(delta,0.,_duration()-_elapsed)

func advance(delta:float) -> bool:
	if not _grip: return false
	_elapsed+=delta
	_show_air()
	queue_redraw()
	return _elapsed+.00001>=_duration()

func take() -> String:
	if _loose:
		if not lifting() or panel.s.inv.field.loose.get(loc)!=uid: return "东西已经挪走了。"
		cancel()
		return Salvage.take(panel.s,loc,uid,true)
	if not _grip or _elapsed+.00001<_duration(): return "还没拆下来。"
	var silent:=quiet()
	cancel()
	if hauling():
		return "" if panel.s.harbor.TrailRun.haul(panel.s,_cable) else "绞盘没挂牢，货还在原处。"
	return Salvage.take(panel.s,loc,uid,silent)

# 轮齿与麻绳在滚筒正面经过，接近圆弧两端时投影变慢。两段原画交接处自然过渡。
func _spool(origin:Vector2,k:float,r:Rect2,turn:float,pitch:float)->void:
	var phase:=fposmod(turn,1.)
	for offset in [0.,-1.]:
		var tint:=Color(1.,1.,1.,1. if offset==0. else phase)
		var last:=0.
		for i in range(1,13):
			var y:=r.size.y*i/12.
			var next:float=y+sin(PI*i/12.)*(phase+offset)*pitch
			var src:=Rect2(r.position+Vector2(0,last),Vector2(r.size.x,next-last))
			var dest:=Rect2(origin+(r.position-_source.position+Vector2(0.,(i-1)*r.size.y/12.))*k,Vector2(r.size.x,r.size.y/12.)*k)
			draw_texture_rect_region(Sheet,dest,src,tint)
			last=next

func _turn(origin:Vector2,k:float,amount:float) -> void:
	# 机架固定。沿轴向投影曲柄，横把随销钉绕轴，越过上死点后反向受光。
	for part in [Rect2(735,25,271,304),Rect2(1006,25,74,84),Rect2(1006,248,74,81)]:
		draw_texture_rect_region(Sheet,Rect2(origin+(part.position-_source.position)*k,part.size*k),part)
	var turns:=amount*(2. if _cable.powered else 4.)
	_spool(origin,k,Rect2(824,72,113,126),turns*4.,14.)
	_spool(origin,k,Rect2(949,51,16,141),turns*6.,13.)
	var phase:=TAU*turns
	var hub:=origin+Vector2(287,69)*k
	var pin:=hub+Vector2(13*sin(phase),106*cos(phase))*k
	Grip.crank(self,hub,pin,k,Rect2(1027,187,50,25))

func _draw() -> void:
	if _source.size.x<=0.: return
	var progress:=minf(_elapsed/_duration(),1.)
	if not hauling():
		T.shade(self,Rect2(-135,-98,1870,1096),Vector2(.5,.5),.81 if panel.deep_ink else .65)
		T.shade(self,Rect2(665,93,1090,743),Vector2(.46,.49),.97 if panel.deep_ink else .9)
		if _action.text!="": T.shade(self,Rect2(38,686,997,206),Vector2(.5,.5),.98)
		_rack.paint(self,_buttons.find(get_viewport().gui_get_focus_owner()),_buttons.find(_grip),progress)
		if _air.visible: T.shade(self,_air.get_rect().grow(12.),Vector2(.5,.5),.93)
		return
	var focused:int=_slots.find(get_viewport().gui_get_focus_owner())
	Rig.paint(self,_lines,_tags,_cable.slot,focused,progress,_cable.powered)
	var art:=_source.size*(453./maxf(_source.size.x,_source.size.y))
	var centre:=Vector2(475,441)
	if not T.reduced and _grip:
		_turn(centre-art*.5,art.x/_source.size.x,progress)
	else: draw_texture_rect_region(Sheet,Rect2(centre-art*.5,art),_source)
	if (_hover_knob or _buttons[0].has_focus()) and not _grip and not _buttons[0].disabled:
		var pos:=centre-art*.5+Vector2(279,162)*(art.x/_source.size.x)
		draw_texture_rect_region(Sheet,Rect2(pos,Vector2(64,36)*(art.x/_source.size.x)),Rect2(1014,187,64,36),Color(1.56,1.48,1.34))
	if _air.visible: T.shade(self,_air.get_rect().grow(12.),Vector2(.5,.5),.93)
