extends Control
## 在分料爪上试装实物。槽里还是活的，只有压过止点、松开摇臂才铆死。
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const Props=preload("res://ui/counter_props.gd")
const PARTS=preload("res://art/return_spring.png")
const TABLE=preload("res://art/sort_bench.png")
const BLOCK:=Rect2(10,184,1237,665)
const COIL:=Rect2(15,926,432,193)
const ARM:=Rect2(454,924,606,189)
const PIN:=Rect2(1068,926,177,188)
const BODY:=Rect2(104,74,1064,572)
const REST:=Rect2(265,652,534,202)
const SEAT:=Rect2(289,227,510,177)
const AXLE:=Vector2(1024,317)
const SHAFT:=Vector2(386,0)
const START:=-.345
const STOP:=.658
var host
var ticket:Dictionary
var placing:=false
var _mouse:=Vector2.INF
var _grab:=""
var _origin:=Vector2.ZERO
var _focus:=""
var _using_keys:=false
var _key:=0
var _grip:=0.
var _seated:=false
var _hover:=""
var _keep:=""
var _keys:={}
var _stamp:=""
var _warning:=""

static func entry(b:Button)->void:
	b.accessibility_name="分拣台的爪槽。手里有一根合适的发条。"
	b.draw.connect(_badge.bind(b))
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)

static func _badge(b:Button)->void:
	var r:=Rect2(12,0,135,56)
	var active:=b.has_focus() or b.is_hovered()
	b.draw_texture_rect_region(PARTS,Rect2(r.position+Vector2(-3,5),r.size),COIL,Color("05050ae3"))
	b.draw_texture_rect_region(PARTS,r,COIL,Color("fff3de") if active else Color("ded2bd"))
	b.draw_string(T.FONT,Vector2(168,28+T.px(T.TAB)*.36),"爪槽",HORIZONTAL_ALIGNMENT_LEFT,163,T.px(T.TAB),T.GOLD if active else T.PAPER)

func mount(p,quote:Dictionary)->void:
	host=p
	ticket=quote.duplicate(true)
	var piece:Dictionary=ticket.part
	_stamp="%s　%d 分"%[piece.origin,piece.q]
	if p.s.inv.list_at("bag").any(func(it):return it.id!=piece.id and it.kind=="spring" and it.q==piece.q and it.origin==piece.origin):
		_stamp+="　背包第 %d 行第 %d 列"%[piece.y+1,piece.x+1]
	_warning="铆紧就取不下来了。"
	if ticket.trained: _warning+="改好后，亲手做一批才能再自动补货。"
	name="SpringJaw"
	set_meta("own_surface",true)
	texture_filter=TEXTURE_FILTER_LINEAR
	mouse_filter=MOUSE_FILTER_STOP
	size=Vector2(1600,900)
	p.card=self
	p.add_child(self)
	accessibility_name="分拣台的爪槽。"+_stamp+"。"
	_choice("spring",REST,"放入爪槽　"+_stamp,"jaw_seat")
	_choice("handle",Rect2(handle()-Vector2(100,55),Vector2(200,110)),"压紧摇臂。每批修理包由两份变成三份，料不变。"+_warning,"facility/fit_spring:"+ticket.unit+":"+piece.id)
	_keys.handle.disabled=true
	_keys.spring.grab_focus()
	get_window().focus_exited.connect(interrupt)
	get_window().mouse_exited.connect(_leave)
	queue_redraw()

func _choice(id:String,r:Rect2,title:String,intent:String)->void:
	var b:=Button.new()
	b.position=r.position
	b.size=r.size
	b.mouse_filter=MOUSE_FILTER_IGNORE
	b.focus_mode=FOCUS_ALL
	b.flat=true
	b.accessibility_name=title
	b.set_meta("intent",intent)
	b.set_meta("custom_focus",true)
	for state in ["normal","pressed","focus","hover","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	add_child(b)
	_keys[id]=b
	host._choices.append(b)
	b.focus_entered.connect(_select.bind(id))
	b.pressed.connect(_access.bind(id))

func _live()->bool:
	return is_inside_tree() and is_visible_in_tree() and can_process() and not is_queued_for_deletion() and host.card==self and host.page=="facilities" and not placing

func _select(id:String)->void:
	_focus=id
	_hover=""
	_mouse=Vector2.INF
	queue_redraw()

func _access(id:String)->void:
	if not _live() or _key or _grab!="": return
	if id=="spring": _set_spring(not _seated)
	elif _seated: _rivet()

func _set_spring(inside:bool)->void:
	_seated=inside
	_keys.handle.disabled=not _seated
	_keys.spring.position=SEAT.position if inside else REST.position
	_keys.spring.size=SEAT.size if inside else REST.size
	_keys.spring.accessibility_name=("取下发条　" if inside else "放入爪槽　")+_stamp
	_keys.spring.grab_focus()
	_grip=0.
	if host.sound: host.sound.cue("insert" if inside else "latch")
	queue_redraw()

func _rivet()->void:
	if not _live() or not _seated: return
	placing=true
	host.command.emit(_keys.handle.get_meta("intent"))
	placing=false

func _leave()->void:
	if not _key: interrupt()

func interrupt()->void:
	_key=0
	_grab=""
	_hover=""
	_mouse=Vector2.INF
	_using_keys=false
	_grip=0.
	mouse_default_cursor_shape=CURSOR_ARROW
	queue_redraw()

func _notification(what:int)->void:
	if what in [NOTIFICATION_DISABLED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: interrupt()

func _back()->void:
	if _grab!="" or _key:
		interrupt()
		return
	host.command.emit("back")

func handle(amount:=0.)->Vector2:
	return AXLE+SHAFT.rotated(lerpf(START,STOP,amount))

func _part(at:Vector2)->String:
	if _keys.spring.get_rect().has_point(at): return "spring"
	var near:=(at-AXLE).rotated(-START)
	if Rect2(115,-59,373,118).has_point(near): return "handle"
	if SEAT.has_point(at): return "slot"
	return "body" if BODY.has_point(at) else "outside"

func _over()->bool:
	return SEAT.grow(28).has_point(_mouse)

func _point(ev:InputEventMouse)->void:
	if _key: return
	_using_keys=false
	_mouse=get_global_transform().affine_inverse()*ev.position
	_hover=_part(_mouse)
	if _grab=="handle" and _seated:
		var local:=_mouse-AXLE
		var angle:=wrapf(local.angle()-(_origin-AXLE).angle(),-PI,PI)
		_grip=clampf(angle/(STOP-START),0.,1.) if absf(local.length()-(_origin-AXLE).length())<144. and angle<1.40 else 0.
	mouse_default_cursor_shape=CURSOR_DRAG if _grab in ["spring","handle"] else (CURSOR_POINTING_HAND if _hover=="spring" or (_hover=="handle" and _seated) else CURSOR_ARROW)
	queue_redraw()
	if not ev is InputEventMouseButton: return
	if ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:
		_back()
		return
	if ev.button_index!=MOUSE_BUTTON_LEFT: return
	if ev.pressed:
		if _grab!="" or ev.double_click: return
		_grab=_hover
		_origin=_mouse
		return
	var prior:=_grab
	var amt:=_grip
	_grab=""
	_grip=0.
	if prior=="" or not Rect2(Vector2.ZERO,size).has_point(_mouse): return
	var click:=_origin.distance_to(_mouse)<11.
	if prior=="spring":
		if not _seated and (_over() or click): _set_spring(true)
		elif _seated and (REST.grow(30).has_point(_mouse) or click): _set_spring(false)
	elif prior=="handle" and amt>=.94 and _seated: _rivet()
	elif prior=="outside" and _hover==prior and click: _back()

func _press(k:int,down:bool)->void:
	if down and k==KEY_ESCAPE:
		_back()
		return
	if _grab!="": return
	if not down:
		if k==_key:
			_key=0
			_grip=0.
			if _keep==_focus: _access(_focus)
			queue_redraw()
		return
	if _key: return
	_using_keys=true
	if k in [KEY_LEFT,KEY_DOWN,KEY_RIGHT,KEY_UP,KEY_TAB,KEY_A,KEY_D]:
		var id:="handle" if _seated and _focus!="handle" else "spring"
		if _keys[id].has_focus(): _select(id)
		else: _keys[id].grab_focus()
		return
	if k in [KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		_mouse=Vector2.INF
		_hover=""
		_keep=_focus
		_key=k
		if _focus=="handle" and _seated: _grip=1.
		queue_redraw()

func _input(ev:InputEvent)->void:
	if not _live(): return
	if ev is InputEventMouse:
		get_viewport().set_input_as_handled()
		_point(ev)
	elif ev is InputEventKey:
		var k:=Keys.resolve(ev.keycode)
		if not ev.pressed and _key!=k: return
		if k not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB,KEY_A,KEY_D,KEY_ESCAPE,KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]: return
		get_viewport().set_input_as_handled()
		if not ev.echo and not ev.alt_pressed and not ev.ctrl_pressed and not ev.meta_pressed: _press(k,ev.pressed)
	elif ev is InputEventJoypadButton:
		var code:int={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}.get(ev.button_index,0)
		if code:
			get_viewport().set_input_as_handled()
			_press(code,ev.pressed)

func _paint(source:Rect2,r:Rect2,light:bool,color:=Color("dbd6ce"),height:=7.)->void:
	draw_texture_rect_region(PARTS,Rect2(r.position+Vector2(4.,height),r.size),source,Color("020309c0"))
	draw_texture_rect_region(PARTS,r,source,Color("fffbef") if light else color)

func _draw()->void:
	if not host: return
	draw_texture_rect(TABLE,Rect2(Vector2.ZERO,size),false)
	var lit:=_focus if _using_keys else _hover
	var lift:=_grab=="spring" and _mouse.distance_to(_origin)>8.
	_paint(BLOCK,BODY,false,Color("dad3bf"),19.)
	var course:=REST
	if lift:
		course.position=_mouse-REST.size*.5
		if _over(): course=SEAT
	elif _seated: course=SEAT
	if _seated and not lift:
		course.size.x-=36.*_grip
		course.position.x+=18.*_grip
	elif not lift:
		Props.shadow(self,REST.get_center()+Vector2(0,74),REST.size.x*.85)
		if lit=="spring": course.position.y-=5.
	_paint(COIL,course,lift or lit=="spring" or (_seated and _grip>0.),Color("e5e0d7"),21. if lift and not _over() else 5.)
	# 铜压脚在受力时压进爪槽，始终接触弹簧两端。
	if _grip>0.:
		for x in [178.,798.]:
			var src:=Rect2(Vector2(x,373.),Vector2(68.,202.))
			var dest:=Rect2(BODY.position+(src.position-BLOCK.position)*.86,src.size*.86)
			dest.position.x+=18.*_grip*(1. if x<500 else -1.)
			draw_texture_rect_region(PARTS,dest,src,Color("dad3bf"))
	draw_set_transform(AXLE,lerpf(START,STOP,_grip))
	_paint(ARM,Rect2(-75,-85,550,172),_seated and (lit=="handle" or _grab=="handle" or _grip>0.),Color("e7d7bf") if _seated else Color("999a91"))
	_paint(PIN,Rect2(-34,-35,68,72),false,Color("e6dbcb"),2.)
	draw_set_transform(Vector2.ZERO)
	if _seated:
		Props.caption(self,"修理包　每批 2 → 3",Vector2(800,693),470.,T.BODY,T.GOLD)
		Props.caption(self,_warning,Vector2(800,776),1138. if ticket.trained else 420.,T.TAB,T.PAPER)
		if host.show_keys and _focus=="handle" and _using_keys:
			Props.caption(self,Keys.hint(KEY_E,"压紧",true),Vector2(1332,621),305.,T.TAB,T.GOLD)
	elif lit=="spring" or lift:
		Props.caption(self,_stamp,Vector2(1157,760),703.,T.TAB,T.PAPER)
