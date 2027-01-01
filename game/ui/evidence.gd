extends Control
const Ink=preload("res://ui/field_ink.gd")
const Gloss=preload("res://ui/print_gloss.gd")
const ItemText=preload("res://ui/item_text.gd")
const ItemView=preload("res://ui/item_view.gd")
## Close-up controls use the same 1600 x 900 frame as the lens.
const T = preload("res://ui/theme.gd")
const RADIO = preload("res://art/radio.png")
const LOCK = preload("res://art/locker.png")
const KEY = preload("res://art/brass.png")
const TRUNK = preload("res://art/trunk.png")
const LUNCH = preload("res://art/lunch.png")
const KNOB := Vector2(1014,578)
const RADIO_STEP := 0.023
const LOCK_PLATE := Vector2(554,468)
const LEVER := Vector2(951,476)
const TAIL := Vector2(786,469)
const CLIP := Vector2(828,467)
const TURN := 1.35
const PRESS := 0.62
const TAIL_TURN := 0.52
const FOLD := 0.5
const KEY_SLOT := Rect2(1098,158,190,80)
const PICK_SLOT := Rect2(1294,158,206,80)
const EDGE:=Rect2(38,33,1524,834)
const PAPER_LINES := [
	["Friday     Xiaoman","星期五　小满"],
	["Thursday    Liang","星期四　梁"],
	["Save the plate by the window.","靠窗那一份先别收。"],
	["Once the bridge opens,","桥通了，"],
	["I'll be back. Even at midnight.","哪怕半夜，我也会回来。"]]
const LOG_LINES := [
	["FERRY MESS   /   DUTY LOG","轮渡食堂　值班簿"],
	["Fri     Delivery     Xiaoman","周五　送饭　小满"],
	["Thu    Relief        Liang","周四　代班　梁"],
	["Relief van    /    South Bank","代班车去了南堤。"]]
const GRIPS := [KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]
const DIRECTIONS := {KEY_LEFT:KEY_LEFT,KEY_A:KEY_LEFT,KEY_RIGHT:KEY_RIGHT,KEY_D:KEY_RIGHT,
	KEY_UP:KEY_UP,KEY_W:KEY_UP,KEY_DOWN:KEY_DOWN,KEY_S:KEY_DOWN}
var host
var kind := ""
var drag := false
var stage := 0
var _angle := 0.0
var _anchor := 0.0
var _angle_valid := false
var _target := 0.0
var _mouse := Vector2.ZERO
var _grip := 0
var _arrow := 0
var _repeat := 0.0
var _snap := false
var _flash := 0.0
var _finished := false
var _inner := false
var _tone := 0.0
var phase := 0.0
var held := false
var keyed := false
var turned := false
var _hot := false
var _miss := 0.0
var _reason := ""
var _return_arc := false
var _zoom := false
var _ink:=Ink.new()
var _gloss:=Gloss.new()
var _line:=-1
var _roll:=0.
var _turning:=false
var _start:=Vector2.ZERO
var _initial:=0.
var _suspended:=false
var _options := {}
var _show_keys := true
var _detail_offset:=0
var _detail_limit:=0
var _model_view:ItemView
var _figure:Node2D
const LockTension=preload("res://ui/lock_tension.gd")
var tension:LockTension
var _practice:=false
var _sealed:=false

func setup(p) -> void:
	host = p
	kind = p.page
	_show_keys = p.show_keys
	size = Vector2(1600,900)
	get_window().focus_exited.connect(suspend.bind(true))
	get_window().focus_entered.connect(suspend.bind(false))
	get_window().mouse_exited.connect(_off_surface)
	if kind=="radio":
		host.sound.tune(host.s.tuning)
		_ink.at(Vector2(312,288),-.16)
		_ink.write(Vector2(-78,-10),"PORT RADIO","港务台",24,Color("27170b"))
		_ink.write(Vector2(-53,42),"93.6 FM","调频九三点六",24,Color("27170b"))
		_tone = host.s.tuning
	if kind=="lock":
		_practice=p.arg=="practice"
		_sealed=p.s.harbor.TrailRun.Bottom.eligible(p.arg)
		_inner = _practice or _sealed or p.arg in host.s.CASES
		keyed = not _inner and host.s.key_in_bag()
		if p.s.flow.modern:
			var paired:bool=_sealed and p.s.harbor.TrailRun.Bottom.double_lock(p.s,p.arg)
			var lock_id:String=p.arg+str(p.s.day.day) if _sealed else p.arg
			tension=LockTension.new(p.s.draw_seed,lock_id,maxi(0,p.s.skills.rank("pick")),paired,_practice)
	if kind=="inspect":
		var item:Dictionary=host.s.inv.items[p.arg]
		kind = item.kind
		if kind not in ["clue","ledger"] and ItemView.supports(item):
			_model_view=ItemView.new()
			add_child(_model_view)
			_model_view.setup(item,Rect2(32,68,720 if host.large_type else 768,660),host.s.tuning)
		if _reading(): _print_note()
		elif _flat_item():
			# 图标自带阴影和画笔变换，拿起整件货时连同这些笔迹一起移动。
			_figure=Node2D.new()
			_figure.transform=_pose2d()
			_figure.draw.connect(_stock.bind(preload("res://ui/charcoal.gd").study(item)))
			add_child(_figure)
	add_child(_gloss)
	queue_redraw()

func _stock(figure:String) -> void:
	preload("res://ui/icons.gd").stock(_figure,figure,Rect2(Vector2.ZERO,_sheet().size))

func _off_surface() -> void:
	_clear_line()
	if drag or _turning or (_model_view and _model_view.dragging) or (tension and tension.mouse):
		_cancel()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_cancel()

func suspend(lost:bool) -> void:
	_suspended=lost
	if lost: _cancel()

func _cancel() -> void:
	_clear_line()
	if _turning:
		_roll=_initial
		_turning=false
	if _model_view and _model_view.dragging:
		_model_view.angle=_model_view._initial
		_model_view.dragging=false
		_model_view._pose()
	release_lock()

func _close() -> void:
	if _finished: return
	_cancel()
	_finished=true
	host.command.emit("back")

func release_lock() -> void:
	if tension:
		tension.reset()
		queue_redraw()
	_clear_grip()
	_snap = false
	_return_arc = false
	phase = 0.0

func _actionable() -> bool:
	return kind in ["lock","trunk","radio"] or (kind=="clue" and not turned)

func _allowed() -> bool:
	if _practice: return host.s.skills.can_rehearse(host.s)
	return kind!="lock" or (host.s.key_in_bag() if keyed else host.s.can_pick())

func _picking() -> bool:
	return kind=="lock" and not keyed and stage==0

func _interrupt(reason: String) -> void:
	_clear_grip()
	_return_arc = false
	_snap = false
	phase = 0
	_miss = 0.85
	_reason = reason
	host.sound.cue("dial")
	queue_redraw()

func _duration() -> float:
	if kind=="lock" and stage==0 and not keyed: return float(host.s.skills.pick_time())
	return 0.53 if kind=="lock" and stage==0 else (0.48 if kind=="trunk" and stage==1 else 0.34)

func _direction() -> int:
	if kind=="clue" or (kind=="trunk" and stage==1): return KEY_UP
	if kind=="lock" and stage==0: return KEY_LEFT if _return_arc else KEY_RIGHT
	return KEY_DOWN

func _process(delta: float) -> void:
	if _finished: return
	if _flash>0:
		_flash = maxf(0,_flash-6.0*delta)
		queue_redraw()
	if tension and _picking():
		if not _allowed() or not is_visible_in_tree(): return
		if tension.pressure or tension.direction or tension.turn>0.:
			if tension.advance(delta,host.sound):
				if not tension.next_pin(): stage=1
				tension.relax()
				_clear_grip()
				host.sound.cue("latch")
				_flash=1.
			queue_redraw()
		return
	if _miss>0:
		_miss = maxf(0,_miss-delta)
		queue_redraw()
	if kind=="radio":
		if held and not drag and _arrow in [KEY_LEFT,KEY_RIGHT]:
			_repeat -= delta
			while _repeat<=0:
				_step_radio()
				_repeat += 0.88 if _tone==936 else (0.046 if absf(_tone-936)>5 else 0.18)
		return
	if not _actionable() or (not held and not _snap and phase<=0): return
	if not _allowed():
		_interrupt("已中断")
		return
	if held and not drag:
		if _picking():
			if _arrow==_direction(): _target = 1.0 if _return_arc else FOLD
			else: _target = phase
		else:
			_target = 1.0 if _arrow==_direction() else 0.0
	var before := phase
	var rate := 1.0/_duration() if _snap or _target>=phase else 5.6
	phase = move_toward(phase,1.0 if _snap else _target,delta*rate)
	if floori(phase*5)>floori(before*5) and phase<1.0: host.sound.cue("dial")
	if phase!=before: queue_redraw()
	if _picking() and not _return_arc and phase>=FOLD:
		phase = FOLD
		_target = FOLD
		_return_arc = true
		_flash = 1.0
		host.sound.cue("latch")
		return
	if phase<1.0: return
	_flash = 1.0
	phase = 0.0
	_target = 0.0
	_snap = false
	if kind=="clue":
		_clear_grip()
		_use()
	elif stage==0:
		stage = 1
		_return_arc = false
		host.sound.cue("latch")
		if drag and kind=="lock": _clear_grip()
		if drag and kind=="trunk": _gesture(_mouse)
		_hot = _hit(_mouse)
	else:
		_finished = true
		_clear_grip()
		host.command.emit("lift" if kind=="trunk" else ("unbolt/key" if keyed else "unbolt/pick"))

func _clear_grip() -> void:
	held = false
	drag = false
	_arrow = 0
	_grip = 0
	_target = 0.0
	_angle_valid = false
	queue_redraw()

func _draw() -> void:
	_options.clear()
	match kind:
		"radio": _radio()
		"lock","trunk": _handle()
		"clue","ledger": _letter()
		_: _details()

func _text(body: String,x: float,y: float,w: float,px: int,color: Color,center := true) -> void:
	draw_string(T.story(),Vector2(x,y),body,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w,px,color)

func _subtitle(body: String) -> void:
	var px := T.px(24)
	var width := minf(1490,T.story().get_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+104)
	T.carbon(self,Rect2(800-width*0.5,780,width,77),0.9)
	_text(body,815-width*0.5,828,width-30,px,T.PAPER)

func _facet(tex: Texture2D, pts: PackedVector2Array, tint: Color, offset := Vector2.ZERO) -> void:
	var uv := PackedVector2Array()
	for p in pts: uv.append((p+offset)/Vector2(1600,900))
	draw_polygon(pts,PackedColorArray([tint]),uv,tex)

func _panel(tex: Texture2D, inside: Rect2, fade: float, offset: Vector2, tint: Color) -> void:
	# 把手移开后露出同一块钣金。外沿渐隐，保留两边原图的明暗与水迹。
	var outside := inside.grow(fade)
	_facet(tex,PackedVector2Array([inside.position,Vector2(inside.end.x,inside.position.y),
		inside.end,Vector2(inside.position.x,inside.end.y)]),tint,offset)
	for i in 4:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		for n in 4:
			var corner := (i+(1 if n in [1,2] else 0))%4
			var rect := outside if n>=2 else inside
			var p := rect.position+rect.size*Vector2(1 if corner in [1,2] else 0,1 if corner>=2 else 0)
			points.append(p)
			uv.append((p+offset)/Vector2(1600,900))
			colors.append(Color(tint,0 if n>=2 else 1))
		draw_polygon(points,colors,uv,tex)

func _wheel(p: Vector2, radius: float, a: float, b: float, fraction: float) -> void:
	var start := minf(a,b)
	var end := maxf(a,b)
	draw_arc(p,radius,start,end,56,Color("121719cf"),7,true)
	draw_arc(p,radius,start,end,56,Color(T.PAPER,0.72),1.8,true)
	var tip := p+Vector2.RIGHT.rotated(b)*radius
	var tang := Vector2.DOWN.rotated(b)*signf(b-a)
	for dir in [-1,1]: draw_line(tip,tip-tang.rotated(0.54*dir)*13,T.GOLD,2.9,true)
	if fraction>0.001:
		var current := lerpf(a,b,fraction)
		draw_arc(p,radius,minf(a,current),maxf(a,current),56,T.PAPER,3.6,true)
	draw_circle(p+Vector2.RIGHT.rotated(lerpf(a,b,fraction))*radius,4.1,T.PAPER)

func _hint(mouse: String, chord: String) -> void:
	if not _show_keys and mouse not in ["卡住了，先松手","撬锁中断","偏离刻印","已中断"]: return
	var at := KNOB+Vector2(0,215)
	if kind=="lock":
		at = LOCK_PLATE+Vector2(-108,300) if stage==0 else LEVER+Vector2(235,312)
		if not keyed and stage==0: at.x=LOCK_PLATE.x
	elif kind=="trunk": at=Vector2(1180,680)
	elif kind=="clue": at=CLIP+Vector2(0,227)
	var label := mouse
	if not drag and _show_keys and chord!="" and (not _hot or _grip): label += "    "+chord
	var px := T.px(T.BODY)
	var width := T.FONT.get_string_size(label,0,-1,px).x+66
	var b := Rect2(at-Vector2(width*0.5,30),Vector2(width,61))
	T.shade(self,b.grow_individual(48,22,48,22),Vector2(.5,.5),0.98)
	if host.deep_ink: T.carbon(self,b,0.96)
	T.text(self,label,b.position.x,at.y+px*.35,px,T.PAPER,width,HORIZONTAL_ALIGNMENT_CENTER)

func _option(rect: Rect2, id: String, label: String, selected := false, available := true) -> void:
	if available: _options[id]=rect
	var mark := selected or (available and rect.has_point(_mouse))
	var face := T.FOCUS if mark else (T.PAPER if available else T.DISABLED)
	var px := T.px(T.BODY)
	T.text(self,label,rect.position.x,rect.get_center().y+.34*px,px,face,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if mark:
		var start := Vector2(rect.get_center().x,rect.end.y-4)
		draw_line(start-Vector2(22,0),start+Vector2(22,0),face,1.8,true)

func _choose(id: String) -> void:
	match id:
		"key","pick":
			if stage>0 or not _either(): return
			if tension: tension.reset()
			keyed=id=="key"
			phase=0.0
			_return_arc=false
			_miss=0.0
			_clear_grip()
		"hold": host.command.emit("hold")
		"use": _use()
	host.sound.cue("dial")
	queue_redraw()

func _either() -> bool:
	return not _inner and kind=="lock" and host.s.key_in_bag() and host.s.can_pick()

func _reading() -> bool:
	return kind=="ledger" or (turned and kind=="clue")

func _radio() -> void:
	var f: int = host.s.tuning
	draw_texture_rect(RADIO,Rect2(0,0,1600,900),false,Color("b7bbbc"))
	var dark := Color("27170b")
	_ink.draw(self)
	for tick in range(880,1081,2):
		var x := 634+(tick-880)*3.88
		var mark := tick%20==0
		draw_line(Vector2(x,285),Vector2(x,325 if mark else 300),dark,2)
		if mark: _text(str(tick/10.0).trim_suffix(".0"),x-45,365,90,24,dark)
	var needle := 634+(f-880)*3.88
	var signal_level := 1.0-smoothstep(0,16,absf(936-f))
	draw_rect(Rect2(611,211,817,174),Color("f6ad47",0.076*signal_level))
	draw_line(Vector2(needle,206),Vector2(needle,382),Color("901d0b"),5,true)
	if _flash>0:
		for i in 5: draw_circle(Vector2(916,245),10+i*5,Color("ffcb64",_flash*0.08))
	draw_circle(Vector2(916,245),7,Color("521804").lerp(Color("fef4bc"),signal_level))
	_text("FM    %.1f" % (f/10.0),932,256,258,T.px(26),dark)
	# 白色刻线与旋钮整个金属盘共转，外圈的固定光斑留在原处。
	var angle := (f-980)*RADIO_STEP
	var circle := PackedVector2Array()
	for i in 80: circle.append(KNOB+Vector2.RIGHT.rotated(i*TAU/80)*113)
	draw_set_transform(KNOB-KNOB.rotated(angle),angle)
	_facet(RADIO,circle,Color("c3c5c7"))
	draw_set_transform(Vector2.ZERO)
	var u := Vector2.UP.rotated(angle)
	draw_line(KNOB+u*83,KNOB+u*115,T.PAPER,6,true)
	if _hot or held:
		draw_arc(KNOB,135,-3.87,0.73,96,Color(T.GOLD,0.54),1.4,true)
		draw_arc(KNOB,135,angle-1.64,angle-1.50,9,T.PAPER,4.1,true)
	if f==936: _subtitle("「雨巷送餐车，钥匙在后备箱。铁柜里有老梁的东西。」")
	else: _hint("调频","E + ← / →")

func _handle() -> void:
	if kind=="trunk": _trunk()
	else: _locker()
	if _flash>0:
		var p := TAIL if kind=="trunk" else LOCK_PLATE
		draw_arc(p,40.0+34*(1.0-_flash),0,TAU,48,Color(T.GOLD,_flash*0.77),2.2,true)

func _locker() -> void:
	draw_texture_rect(LOCK,Rect2(0,0,1600,900),false,{"office":Color("abc2bd"),"sealed":Color("c19e81"),"shore":Color("adc0da")}.get(host.arg,Color("d4d9dc")))
	accessibility_name="练习锁" if _practice else ("铅封夹层" if _sealed else ("内匣" if _inner else "铁柜"))
	if not _allowed():
		T.shade(self,Rect2(640,579,960,289),Vector2(.5,.5))
		var title:="夹层锁着。" if _sealed else ("内匣锁着。" if _inner else "铁柜锁着，没带铜钥匙。")
		var hint:="二楼手作台上有把一样的练习锁。"
		if host.s.skills.knows("pick"):
			hint="没带开锁针组。" if host.s.inv.count_kind("lockpick") else "没带针组。手作台上能再做一副。"
		if not host.s.flow.modern: hint="去工坊学撬锁。"
		accessibility_description=title+hint
		T.text(self,title,831,716,T.px(26),T.PAPER)
		T.text(self,hint,831,765,T.px(22),T.SOFT)
		return
	accessibility_description="左右调针，按住 E 试转。" if not keyed else "按住 E 和向右方向键转动钥匙。"
	if tension and tension.jam:
		accessibility_description="松手，往%s调针。"%("右" if tension.seat>tension.angle else "左")
	if tension and tension.paired and stage==0:
		accessibility_description=("第二道锁。" if tension.second else "第一道锁。")+accessibility_description
	if stage==1: accessibility_description="锁芯已转开，按住 E 和向下方向键压把手。"
	if _sealed and host.s.run.patrols.any(func(a):return not a.gone and a.floor==host.s.level):
		var risk:="锁舌一响，附近的人能听见。"
		accessibility_description+=risk
		T.shade(self,Rect2(755,65,709,155),Vector2(.5,.5))
		T.text(self,risk,903,151,T.px(21),T.PAPER)
	if _either() and stage==0:
		T.shade(self,Rect2(966,63,634,271),Vector2(.6,.5))
		_option(KEY_SLOT,"key",("1　" if _show_keys else "")+"铜钥匙",keyed)
		_option(PICK_SLOT,"pick",("2　" if _show_keys else "")+"撬锁",not keyed)
	var twist := phase if keyed else 1.0-absf(2.0*phase-1.0)
	if stage==1: twist=1.0 if keyed else 0.0
	if tension and not keyed: twist=tension.turn
	if keyed:
		draw_set_transform(LOCK_PLATE,twist*TURN-0.14,Vector2.ONE*0.88)
		draw_texture_rect(KEY,Rect2(-9,-53,388,194),false,Color("c2c8cb"))
		draw_set_transform(Vector2.ZERO)
	else:
		var disc := PackedVector2Array()
		for i in 64: disc.append(LOCK_PLATE+Vector2.RIGHT.rotated(i*TAU/64)*129)
		draw_set_transform(LOCK_PLATE-LOCK_PLATE.rotated(twist*TURN),twist*TURN)
		_facet(LOCK,disc,Color("d4d9dc"))
		draw_set_transform(Vector2.ZERO)
		if tension:
			if stage==0: tension.draw(self,LOCK_PLATE)
		elif stage==0: _seal(twist)
	if stage==0:
		if keyed:
			_wheel(LOCK_PLATE,194,-0.14,TURN-0.14,twist)
			_hint("转动","E + →")
		elif tension:
			if tension.jam: _hint("卡住了，先松手","")
			elif _hot or tension.mouse: _hint("长按试转","")
			else: _hint("← → 调针　按住 E 试转","")
		elif _miss>0:
			_hint(_reason,"")
		else:
			_hint("撬锁","E + ←" if _return_arc else "E + →")
		return
	var angle := PRESS*phase
	if phase>0:
		var lever := PackedVector2Array([Vector2(935,428),Vector2(1298,429),Vector2(1344,436),
			Vector2(1365,455),Vector2(1366,502),Vector2(1351,518),Vector2(1303,528),
			Vector2(939,526),Vector2(916,509),Vector2(916,452)])
		_panel(LOCK,Rect2(999,416,381,137),39,Vector2(0,-188),Color("91969a"))
		var boss := PackedVector2Array([LEVER])
		var colors := PackedColorArray([Color("a5aaac")])
		var uv := PackedVector2Array([LEVER/Vector2(1600,900)])
		for i in 49:
			var a := -PI/2.0+i*PI/48.0
			var p := LEVER+Vector2.LEFT.rotated(a)*118
			boss.append(p)
			uv.append(p/Vector2(1600,900))
			colors.append(Color(Color("a5aaac"),1.0-smoothstep(0.61,PI/2.0,absf(a))))
		draw_set_transform(Vector2(LEVER.x*2,0),0,Vector2(-1,1))
		draw_polygon(boss,colors,uv,LOCK)
		draw_set_transform(Vector2.ZERO)
		draw_circle(LEVER,62,Color("33291c"))
		draw_circle(LEVER,53,Color("15120f"))
		draw_set_transform(LEVER-LEVER.rotated(angle)+Vector2(4,8),angle)
		draw_colored_polygon(lever,Color("060505bd"))
		draw_set_transform(LEVER-LEVER.rotated(angle),angle)
		_facet(LOCK,lever,Color("dfe3e4"))
		draw_set_transform(Vector2.ZERO)
	_wheel(LEVER,445,0.0,PRESS,phase)
	_hint("下压","E + ↓")

func _seal(twist: float) -> void:
	# 抽象的双潮纹。两个方向都要完成，角色熟练度决定实际耗时。
	var paper := T.PAPER if _miss<=0 else T.RUST
	draw_circle(LOCK_PLATE,119,Color("151416d8"))
	draw_arc(LOCK_PLATE,102,0,TAU,80,Color("a89879"),1.6,true)
	for i in 12:
		var ray := Vector2.UP.rotated(i*TAU/12)
		draw_line(LOCK_PLATE+ray*87,LOCK_PLATE+ray*102,paper,1.7,true)
	draw_set_transform(LOCK_PLATE,twist*TURN)
	for sign_x in [-1,1]:
		var path := PackedVector2Array()
		for k in 44:
			var a := k*.116
			path.append(Vector2.RIGHT.rotated(a)*(8+k*1.55)*sign_x)
		draw_polyline(path,Color("76664f"),9,true)
		draw_polyline(path,paper if (sign_x==1)==_return_arc else T.GOLD,3.5,true)
	draw_circle(Vector2.ZERO,7,paper)
	draw_set_transform(Vector2.ZERO)
	var a := -PI/2-TURN/2
	var b := a+TURN
	_wheel(LOCK_PLATE,174,b if _return_arc else a,a if _return_arc else b,1.0-twist if _return_arc else twist)
	if _miss>0: draw_arc(LOCK_PLATE,137,0,TAU,64,Color(T.RUST,_miss),5,true)

func _trunk() -> void:
	var tint := Color("d4d9dc")
	draw_texture_rect(TRUNK,Rect2(0,0,1600,900),false,tint)
	var lift := smoothstep(0,1,phase) if stage==1 else 0.0
	var angle := TAIL_TURN*(phase if stage==0 else 1.0)
	var hinge := Vector2(800,286)
	var k := Vector2(1.0+lift*0.025,1.0-lift*0.48)
	var offset := hinge*(Vector2.ONE-k)
	if lift>0.0:
		var lid := PackedVector2Array([Vector2(199,286),Vector2(1397,286),Vector2(1427,326),
			Vector2(1440,739),Vector2(1416,778),Vector2(169,778),Vector2(143,745),Vector2(174,330)])
		draw_colored_polygon(lid,Color("090d10"))
		draw_polyline(lid,Color("1e2527"),8,true)
		draw_texture_rect_region(TRUNK,Rect2(154,493,1272,158),Rect2(210,344,413,305),Color("363939"))
		draw_texture_rect_region(TRUNK,Rect2(164,650,1252,119),Rect2(199,681,1268,88),Color("535051"))
		# Same five objects revealed when the tailgate latches. The contact
		# shadows stay on the bed of the car while the lid pivots above them.
		for i in 5:
			var item := Rect2(281+i*208,628 if i==2 else 608,196,135)
			draw_set_transform(item.get_center()+Vector2(4,39),-.03,Vector2(1,.24))
			draw_circle(Vector2.ZERO,85,Color("07090c81"),true,-1,true)
			draw_set_transform(Vector2.ZERO)
			preload("res://ui/icons.gd").draw_item(self,["cloth","raw","brass","screw","grain_seed"][i],item,Color("c1bbac"))
		draw_texture_rect_region(TRUNK,Rect2(165,746,1252,31),Rect2(199,794,1268,33),Color("787f83"))
		var shadow := 776*k.y+offset.y
		var edge := minf(777,shadow+80)
		draw_polygon(PackedVector2Array([Vector2(149,shadow),Vector2(1431,shadow),
			Vector2(1431,edge),Vector2(149,edge)]),
			PackedColorArray([Color("020407d7"),Color("020407d7"),Color("02040700"),Color("02040700")]))
		draw_set_transform(offset,0,k)
		_facet(TRUNK,lid,tint)
		draw_line(Vector2(159,776),Vector2(1426,776),Color("080c0e"),14,true)
	if angle>0:
		var metal := PackedVector2Array([Vector2(759,440),Vector2(789,430),Vector2(1018,448),
			Vector2(1058,457),Vector2(1065,472),Vector2(1057,488),Vector2(1002,496),
			Vector2(809,503),Vector2(763,498),Vector2(743,482),Vector2(743,456)])
		var cord := PackedVector2Array([Vector2(844,437),Vector2(874,432),Vector2(877,526),
			Vector2(891,594),Vector2(876,599),Vector2(863,553),Vector2(859,641),
			Vector2(838,638),Vector2(846,529)])
		_panel(TRUNK,Rect2(837,458,61,189),21,Vector2(253,0),Color("d3d4d5"))
		_panel(TRUNK,Rect2(810,431,259,104),32,Vector2(0,216),Color("f2f8fa"))
		draw_set_transform(offset+Vector2(2*TAIL.x,0)*k,0,Vector2(-1,1)*k)
		_facet(TRUNK,PackedVector2Array([Vector2(694,415),Vector2(787,405),
			Vector2(787,557),Vector2(694,542)]),Color("9ca3aa"))
		draw_set_transform(offset,0,k)
		draw_circle(TAIL,42,Color("191614"))
		draw_circle(TAIL,36,Color("615247"))
		var pivot := offset+k*TAIL
		var root := Transform2D(0,k,0,offset)
		var turn := Transform2D(angle,TAIL-TAIL.rotated(angle))
		draw_set_transform_matrix(root*turn)
		_facet(TRUNK,metal,tint)
		var knot := Vector2(861,466)
		var shift := turn*knot-knot
		draw_set_transform(offset+shift*k,0,k)
		_facet(TRUNK,cord,tint)
		draw_set_transform(Vector2.ZERO)
		draw_arc(pivot,20,0,TAU,32,Color("e8cba7",0.25+0.38*lift),1.3,true)
	if stage==0:
		_wheel(TAIL,305,0,TAIL_TURN,phase)
		_hint("下压","E + ↓")
	else:
		var tip := Vector2(1140,570-lift*164)
		draw_line(tip,tip+Vector2(0,-76),T.GOLD,2.1,true)
		for i in [-1,1]: draw_line(tip+Vector2(0,-76),tip+Vector2(i*9,-62),T.GOLD,2.7,true)
		if lift<.42: _hint("上提","E + ↑")

func _letter() -> void:
	T.shade(self,Rect2(-160,-158,1920,1216),Vector2(.5,.51),.94)
	if not _reading():
		draw_texture_rect_region(LUNCH,Rect2(460,245,680,389),Rect2(0,0,765,437),Color("d2d4d0"))
		var lift := Vector2(0,phase*74)
		var latch := Rect2(CLIP-Vector2(35,61),Vector2(70,122))
		if phase>0:
			draw_rect(latch,Color("17140fc2"))
			draw_texture_rect_region(LUNCH,Rect2(latch.position-lift,latch.size),Rect2(
				(latch.position-Vector2(460,245))*1.125,latch.size*1.125),Color("dbd1b7"))
		draw_arc(CLIP-lift,47,-PI/3,PI*1.333,58,Color(T.PAPER,0.8),1.65,true)
		_hint("翻面","E + ↑")
		return
	if kind=="clue":
		var box := Rect2(171,184,783,601) if not _zoom else Rect2(90,198,676,518)
		draw_texture_rect_region(LUNCH,box,Rect2(0,437,765,587),Color("9da1a1") if not _zoom else Color("545756"))
	var frame:=_pose2d()
	draw_set_transform_matrix(frame)
	var sheet:=_sheet()
	draw_texture_rect_region(LUNCH,Rect2(7,11,sheet.size.x,sheet.size.y),Rect2(797,42,665,942),Color("09070499"))
	draw_texture_rect_region(LUNCH,Rect2(Vector2.ZERO,sheet.size),Rect2(797,42,665,942),Color("dee0da"))
	if kind=="clue":
		draw_line(Vector2(56,191),Vector2(249,187),Color("695b4666"),1.45,true)
	_ink.draw(self,frame)

func _print_note() -> void:
	_ink.clear()
	var data:=PAPER_LINES if kind=="clue" else LOG_LINES
	var height:=[111.,176.,284.,351.,418.] if kind=="clue" else [105.,226.,298.,436.]
	for n in data.size():
		var pencil:=kind=="clue" and n==0 or kind=="ledger" and n==3
		var ink:=Color("475762") if pencil else Color("32261e")
		var x:=59. if n==1 and kind=="clue" else 39.
		_ink.at(Vector2(x,height[n]),(-.033 if pencil else .012) if kind=="clue" else 0.)
		_ink.write(Vector2.ZERO,data[n][0],data[n][1],24,ink)

func _sheet() -> Rect2:
	if _reading():
		return Rect2(824 if kind=="clue" else 558,122,484,656)
	return Rect2(84,94,616 if host.large_type else 662,574)

func _pose2d() -> Transform2D:
	var sheet:=_sheet()
	var center:=sheet.get_center()
	var scale:=1.
	if _reading():
		if _zoom or host.large_type: center=Vector2(850 if kind=="clue" else 800,450)
		scale=1.18 if _zoom else (1.08 if host.large_type else 1.)
	elif _zoom: scale=1.14
	var pose:=Transform2D(_roll,Vector2.ONE*scale,0.,center)
	return pose.translated_local(-sheet.size*.5)

func _flat_item() -> bool:
	return host.page=="inspect" and not _model_view and not _actionable()

func _in_sheet(point:Vector2) -> bool:
	return _flat_item() and Rect2(Vector2.ZERO,_sheet().size).has_point(_pose2d().affine_inverse()*point)

func _clear_line() -> void:
	_line=-1
	_gloss.clear()

func _focus(index:int) -> void:
	_line=index
	if index<0:
		_gloss.clear()
		return
	var point:=_ink.center(index)
	if _reading(): point=_pose2d()*point
	_gloss.show_line(_ink.lines[index].zh,point)
	if _reading():
		var sheet:=_sheet()
		var frame:=_pose2d()
		var right:=(frame*Vector2(sheet.size.x,_ink.center(index).y)).x+24.
		var left:=(frame*Vector2(0,_ink.center(index).y)).x-24.-_gloss.size.x
		var x:=right if right+_gloss.size.x<1562. else left
		if x>38.: _gloss.position=Vector2(x,point.y-_gloss.size.y*.5).round()

func _turn(delta:Vector2) -> void:
	var limit:=.13 if _reading() else .31
	_roll=clampf(_initial+delta.x*.0013,-limit,limit)
	queue_redraw()

func _point_flat(ev:InputEventMouse) -> bool:
	if _turning:
		if ev is InputEventMouseMotion: _turn(_mouse-_start)
		elif ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed:
			if not EDGE.has_point(_mouse): _roll=_initial
			_turning=false
		return true
	if ev is InputEventMouseMotion and not _ink.lines.is_empty():
		var point:=_pose2d().affine_inverse()*_mouse if _reading() else _mouse
		_focus(-1 if drag or held else _ink.hit(point))
	if not _in_sheet(_mouse): return false
	if ev is InputEventMouseButton and ev.pressed:
		_clear_line()
		if ev.button_index==MOUSE_BUTTON_LEFT:
			_turning=true
			_initial=_roll
			_start=_mouse
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom=ev.button_index==MOUSE_BUTTON_WHEEL_UP
	return true

func handle_cursor(point:Vector2) -> int:
	if _turning or drag or (_model_view and _model_view.dragging): return CURSOR_DRAG
	if not held:
		for rect:Rect2 in _options.values():
			if rect.has_point(point): return CURSOR_POINTING_HAND
	if _in_sheet(point) or (_model_view and _model_view.get_rect().has_point(point)): return CURSOR_MOVE
	if _hit(point) or not EDGE.has_point(point): return CURSOR_POINTING_HAND
	return CURSOR_ARROW

func _can_hold() -> bool:
	if host.page!="inspect" or host.s.away(): return false
	var item: Dictionary=host.s.inv.items.get(host.arg,{})
	if item.is_empty() or not host.s.inv.is_owned_location(item.loc) or item.home!="": return false
	var t=host.s.trade
	if t.held_for(host.arg)!="": return true
	return item.get("order","")=="" and t.regulars(host.s.flow.modern).keys().any(func(key): return t.can_hold(item,key))

func _carry_reason(item: Dictionary) -> String:
	if kind not in ["flashlight","lamp_oil","echo"]: return ""
	if item.get("order","")!="": return "已预留"
	return "" if item.get("loc")=="bag" else "先放入包"

func _view_actions() -> void:
	var view:=_model_view
	var span:=view.size.x-24.
	var x:=view.position.x+12
	var title:=view.selected
	var px:=T.px(18)
	if title!="":
		var note:String=view.notes.get(title,"")
		var lines:=ItemText.wrap_fields([title,note],T.FONT,px,span-32)
		T.shade(self,Rect2(x-36,669,span+72,146),Vector2(.5,.5),.94)
		for n in lines.size():
			T.text(self,lines[n],x,748+(n-(lines.size()-1)*.5)*(px+8),px,T.GOLD,span,HORIZONTAL_ALIGNMENT_CENTER)
		accessibility_description=title+"　"+note.trim_suffix("。")+"。"+accessibility_description

func _details() -> void:
	var item: Dictionary = host.s.inv.items[host.arg]
	var info: Dictionary = host.s.inv.info(item.kind)
	var px := T.px(T.BODY)
	var area := Rect2(816,220,728,470)
	if host.large_type: area=Rect2(770,164,774,576)
	var x:=area.position.x+44
	var width:=area.size.x-88
	var y:=area.position.y+76
	var leading:=T.px(36)
	T.shade(self,Rect2(-129,-80,1870,1060),Vector2(.46,.48),.93)
	# 拿近后仍看得到包内摊开的布，留出暗边读字。
	preload("res://ui/stock_grid.gd").lining(self,Rect2(0,0,1600,900),Color(1.,1.,1.,.88 if host.deep_ink else .73))
	if _model_view:
		# 轮廓来自同一帧，相机拉近、物件翻转或部件高亮都不另开视口。
		var pose:=_model_view.get_rect()
		var silhouette:=_model_view.scene.get_texture()
		for height in [25.,19.,14.,10.,6.]:
			draw_texture_rect(silhouette,Rect2(pose.position+Vector2(.63,1.)*height,pose.size),false,Color(.008,.015,.025,.26))
	elif _figure:
		_figure.transform=_pose2d()
	var inv=host.s.inv
	var facts:=ItemText.facts(inv,item)
	facts.push_front(ItemText.weight(inv.grams_of(item)))
	if kind=="echo": facts.append("余量 %d / 5" % item.get("loops",5))
	var prices:=ItemText.prices(inv,item)
	var notes:=ItemText.order_notes(host.s,item)
	var held_by:String=host.s.trade.held_for(item.id)
	if held_by!="": notes.append("留给"+held_by)
	if item.home!="": notes.append("待撤离")
	if item.get("personal",false): notes.append("自留")
	if host.s.trade.serving:
		var amount:float=host.s.trade.offer_amount(inv,item.id)
		if amount>0: prices.push_front("出价 "+ItemText.price(amount))
	var title:=preload("res://shop/landed_goods.gd").title(item,info.name)
	var source:=ItemText.source(item.get("origin",""))
	var context:=[]
	if source!="" and source!=title and source not in facts: context.append(source)
	var description:=ItemText.detail(info,item)
	if description=="水质以检测结果为准。": description=""
	if kind=="receiver": description="%.1f MHz"%(host.s.tuning*.1)
	elif item.has("device") and item.device.tests.is_empty(): description=info.description
	var rows:Array[String]=[]
	var tones:Array[Color]=[]
	for group in [[facts,T.PAPER],[notes,T.RUST],[prices,T.GOLD],[context,T.SOFT],[[description],T.PAPER]]:
		for line in ItemText.wrap_fields(group[0],T.FONT,px,width):
			rows.append(line)
			tones.append(group[1])
	accessibility_name=title
	accessibility_description="，".join(rows)
	if _model_view: _view_actions()
	var action:String={"receiver":"调频","echo":"检视"}.get(kind,"")
	if kind in ["flashlight","lamp_oil"]: action="关灯" if host.s.lit() and host.s.torch==host.arg else "开灯"
	var can_hold:=_can_hold()
	var room:=103. if action!="" or can_hold else 23.
	var inset:=maxf(0.,floorf((area.size.y-111-room-leading*rows.size())*.5))
	area=area.grow_individual(0,-inset,0,-inset)
	y=area.position.y+62
	T.carbon(self,area,.94 if host.deep_ink else .74)
	draw_string(T.story(),Vector2(x,y),title,0,width,T.px(ItemText.NAME_PX),T.PAPER)
	preload("res://ui/charcoal.gd").line(self,Vector2(x,y+16),Vector2(x+width,y+16),Color(T.SOFT,.34),1.3)
	y+=leading+12
	var footer:=area.end.y-room
	var count:=1+floori((footer-24-y)/leading)
	_detail_limit=maxi(0,rows.size()-count)
	_detail_offset=mini(_detail_limit,_detail_offset)
	if _detail_limit:
		var bar:=Rect2(area.end.x-22,y-px,3,leading*count)
		draw_rect(bar,T.RULE)
		var unit:=bar.size.y/rows.size()
		draw_rect(Rect2(bar.position+Vector2(0,unit*_detail_offset),Vector2(3,unit*count)),T.SOFT)
	for n in range(_detail_offset,mini(rows.size(),_detail_offset+count)):
		T.text(self,rows[n],x,y,px,tones[n],width)
		y+=leading
	if action!="":
		var reason:=_carry_reason(item)
		if reason.is_empty(): _option(Rect2(x,footer,187,68),"use",("E　" if _show_keys else "")+action)
		else: T.text(self,reason,x,footer+45,T.px(20),T.SOFT,194)
	if can_hold:
		var hold:="改留货" if host.s.trade.held_for(item.id)!="" else "留货"
		_option(Rect2(x+201 if action!="" else x,footer,196,68),"hold",("R　" if _show_keys else "")+hold)

func _tune(value: int) -> void:
	var f := clampi(value,880,1080)
	if f == host.s.tuning: return
	if f==936: _flash = 1.0
	host.command.emit("tune/"+str(f))
	queue_redraw()

func _step_radio() -> void:
	_tone = clampf(host.s.tuning+(-1 if _arrow==KEY_LEFT else 1),880,1080)
	_tune(roundi(_tone))

func _center() -> Vector2:
	if kind=="radio": return KNOB
	if kind=="trunk": return TAIL
	if kind=="clue": return CLIP
	return LOCK_PLATE if stage==0 else LEVER

func _hit(pos: Vector2) -> bool:
	if not _actionable() or not _allowed(): return false
	var local := pos-_center()
	if kind=="clue": return Rect2(-74,-82,148,164).has_point(local)
	if kind=="radio": return local.length()<=152
	if kind=="trunk":
		if stage==1: return Rect2(-128,-98,452,368).has_point(local)
		return Rect2(-77,-76,394,154).has_point(local)
	if stage==1: return Rect2(-80,-86,513,170).has_point(local)
	if tension and not keyed: return local.length()<=280.
	return local.length()<=219 or (keyed and Rect2(0,-94,341,233).has_point(local))

func _gesture(pos: Vector2) -> void:
	if kind=="clue" or (kind=="trunk" and stage==1):
		_target = clampf((_anchor-pos.y)/(107.0 if kind=="clue" else 185.0),0.0,1.0)
		return
	if kind=="trunk" and _target>=0.999:
		# 把手已压到底，保留同一次拖动中抢先上提的距离。
		_anchor = maxf(pos.y,_anchor)
		return
	var local := pos-_center()
	if local.length()<24.0:
		_angle_valid = false
		return
	var next := atan2(local.y,local.x)
	# 以相邻采样点求最短有向弧。越过 ±π 时，旋钮仍沿原方向连续前进。
	var delta := wrapf(next-_angle,-PI,PI) if _angle_valid else 0.0
	_angle = next
	_angle_valid = true
	if kind=="radio":
		_tone = clampf(_tone+delta/RADIO_STEP,880.0,1080.0)
		var f := roundi(_tone)
		if absf(_tone-936.0)<=1.25: f = 936
		_tune(f)
		return
	if _picking():
		var step := -delta if _return_arc else delta
		if step < -0.055:
			_interrupt("偏离刻印")
			return
		var end := 1.0 if _return_arc else FOLD
		_target = minf(end,_target+maxf(0,step)/(2.0*TURN))
		if _target>end-.002: _target=end
		return
	var sweep := TAIL_TURN if kind=="trunk" else (TURN if stage==0 else PRESS)
	_target = clampf(_target+delta/sweep,0.0,1.0)
	if kind=="trunk" and _target>=0.999:
		_target = 1.0
		_anchor = pos.y

func _release() -> void:
	if _picking() and (phase>0 or _target>0):
		_interrupt("撬锁中断")
		return
	if drag and _target>=0.999 and _duration()<=0.6: _snap = true
	if not _snap and phase>0: host.sound.cue("dial")
	_clear_grip()

func _use() -> void:
	if kind=="clue" and not turned:
		turned = true
		_print_note()
		host.sound.cue("unlock")
		host.command.emit("read/"+host.arg)
		queue_redraw()
	elif kind in ["flashlight","lamp_oil","echo"]:
		if _carry_reason(host.s.inv.items.get(host.arg,{})).is_empty():
			host.command.emit("echo" if kind=="echo" else "light/"+host.arg)
	elif kind=="receiver": host.command.emit("listen/"+host.arg)
	else: host.command.emit("back")

func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or _suspended or _finished: return
	if ev is InputEventJoypadButton:
		var mapped:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_R,
			JOY_BUTTON_Y:KEY_TAB,JOY_BUTTON_LEFT_SHOULDER:KEY_MINUS,JOY_BUTTON_RIGHT_SHOULDER:KEY_PLUS,
			JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
			JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(ev.button_index,0)
		if _model_view:
			mapped={KEY_LEFT:KEY_A,KEY_RIGHT:KEY_D,KEY_UP:KEY_W,KEY_DOWN:KEY_S}.get(mapped,mapped)
		elif _either() and mapped==KEY_R: mapped=KEY_2 if keyed else KEY_1
		if not mapped: return
		var synthetic:=InputEventKey.new()
		synthetic.keycode=mapped
		synthetic.pressed=ev.pressed
		ev=synthetic
	if not ev is InputEventKey: return
	if ev.pressed and not ev.echo and ev.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()
		return
	if _turning or (_model_view and _model_view.dragging):
		if ev.pressed: get_viewport().set_input_as_handled()
		return
	if ev.pressed and ev.keycode in [KEY_TAB,KEY_T] and not _ink.lines.is_empty():
		get_viewport().set_input_as_handled()
		if not ev.echo and not held and not drag: _focus(_ink.step(_line,-1 if ev.shift_pressed else 1))
		return
	if _flat_item() and ev.pressed:
		var handled:=true
		match ev.keycode:
			KEY_Z:
				if not ev.echo: _zoom=not _zoom
			KEY_PLUS,KEY_EQUAL,KEY_KP_ADD: _zoom=true
			KEY_MINUS,KEY_KP_SUBTRACT: _zoom=false
			KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT:
				_initial=_roll
				_turn(Vector2(-47 if ev.keycode in [KEY_LEFT,KEY_A] else 47,0))
			KEY_HOME:
				_roll=0.
				_zoom=false
			_: handled=false
		if handled:
			_clear_line()
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
	if _model_view and _model_view.key(ev):
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	var key: int = ev.keycode
	if _detail_limit and ev.pressed and key in [KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN]:
		_detail_offset=clampi(_detail_offset+(-1 if key in [KEY_UP,KEY_PAGEUP] else 1),0,_detail_limit)
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	if ev.pressed and not ev.echo:
		if key==KEY_R and _can_hold():
			get_viewport().set_input_as_handled()
			_choose("hold")
			return
		if kind=="lock" and stage==0 and key in [KEY_1,KEY_2] and not held and not _snap and _either():
			get_viewport().set_input_as_handled()
			_choose("key" if key==KEY_1 else "pick")
			return
	if not _actionable():
		if key not in GRIPS or not ev.pressed or ev.echo: return
		get_viewport().set_input_as_handled()
		_use()
		return
	if key not in GRIPS and not DIRECTIONS.has(key): return
	# The E release that followed opening the panel belongs to the world.
	# Swallowing it here leaves the interaction key latched after Escape.
	if key in GRIPS and not ev.pressed and _grip!=key: return
	get_viewport().set_input_as_handled()
	if ev.echo or drag or _snap or not _allowed(): return
	if tension and _picking():
		if tension.mouse: return
		if key in GRIPS:
			if ev.pressed and not tension.pressure:
				tension.pressure=true
				_grip=key
				tension.direction=0
			elif not ev.pressed and key==_grip:
				tension.relax()
				_grip=0
		elif not tension.pressure:
			var side:=1 if DIRECTIONS[key]==KEY_RIGHT else (-1 if DIRECTIONS[key]==KEY_LEFT else 0)
			if ev.pressed: tension.direction=side
			elif side==tension.direction: tension.direction=0
		queue_redraw()
		return
	if key in GRIPS:
		if ev.pressed and _grip==0:
			_miss=0.0
			_grip = key
			held = true
			host.sound.cue("insert" if keyed and stage==0 else "dial")
		elif key==_grip and not ev.pressed: _release()
	elif ev.pressed:
		_arrow = DIRECTIONS[key]
		if held and _picking() and _arrow!=_direction():
			_interrupt("偏离刻印")
			return
	elif _arrow==DIRECTIONS[key]:
		_arrow = 0
	if kind=="radio" and held and ev.pressed and _arrow in [KEY_LEFT,KEY_RIGHT]:
		_step_radio()
		_repeat = 0.88 if _tone==936 else 0.24
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if not ev is InputEventMouse or _finished or _suspended: return
	_mouse = ev.position
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index==MOUSE_BUTTON_RIGHT:
			accept_event()
			_close()
			return
		if ev.button_index==MOUSE_BUTTON_LEFT and not EDGE.has_point(_mouse) and not held and not _snap and not _turning and not (_model_view and _model_view.dragging):
			accept_event()
			_close()
			return
		if _model_view and _model_view.dragging:
			accept_event()
			return
	if _point_flat(ev):
		mouse_default_cursor_shape=handle_cursor(_mouse)
		queue_redraw()
		accept_event()
		return
	if _model_view and _model_view.pointer(ev):
		mouse_default_cursor_shape=CURSOR_DRAG if _model_view.dragging else CURSOR_MOVE
		accept_event()
		queue_redraw()
		return
	_hot = _hit(_mouse)
	var option := ""
	if not held and not _snap:
		for id: String in _options:
			if _options[id].has_point(_mouse):
				option=id
				_hot=true
				break
	mouse_default_cursor_shape=handle_cursor(_mouse)
	queue_redraw()
	if tension and _picking() and _allowed() and (option=="" or tension.mouse):
		if ev is InputEventMouseMotion and (_mouse-LOCK_PLATE).length()<=280.:
			tension.point(_mouse-LOCK_PLATE)
		if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
			if ev.pressed and not tension.pressure and (_mouse-LOCK_PLATE).length()<=280.:
				tension.point(_mouse-LOCK_PLATE)
				tension.pressure=true
				tension.mouse=true
				tension.direction=0
			elif not ev.pressed and tension.mouse: tension.relax()
			accept_event()
		if not ev is InputEventMouseButton or ev.button_index!=MOUSE_BUTTON_RIGHT: return
	if ev is InputEventMouseButton:
		if _detail_limit and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_detail_offset=clampi(_detail_offset+(-1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else 1),0,_detail_limit)
			accept_event()
			return
		if ev.button_index==MOUSE_BUTTON_LEFT and not _snap:
			if not ev.pressed:
				if drag: _release()
			elif option!="": _choose(option)
			elif _hot and not held:
				_clear_line()
				_miss=0.0
				drag = true
				held = true
				_anchor = _mouse.y
				_target = phase
				_gesture(_mouse)
				host.sound.cue("insert" if keyed and stage==0 else "dial")
	elif ev is InputEventMouseMotion and drag:
		_gesture(_mouse)
