extends Control
## 港池里没有预选航线。靠妥后把甲板缆绳套到岸桩上，收紧才上岸。
const Run=preload("res://world/pilot_run.gd")
const EngineSound=preload("res://world/pilot_engine.gd")
const T=preload("res://ui/theme.gd")
const KeyMap=preload("res://ui/keymap.gd")
const SKY=preload("res://art/pilot_harbor.png")
const DOCKS:={
	"":preload("res://art/pilot_wharf.png"),
	"L":preload("res://art/pilot_reef.png"),
	"R":preload("res://art/pilot_reed.png"),
	"T":preload("res://art/pilot_theatre.png")}
const TITLES:={"":"雾港","L":"白塔礁","R":"苇湾","T":"潮声剧场"}
# 门楣上漆字的实际范围。鼠标在船灯、木板和天空上都不弹译文。
const BOARDS:={"":Rect2(.066,.356,.125,.043),"L":Rect2(.073,.403,.121,.044),
	"R":Rect2(.102,.388,.145,.052),"T":Rect2(.720,.278,.262,.053)}
const LAMPS:={"":Vector3(.3653,.6562,.3912),"L":Vector3(.3665,.6539,.3957),
	"R":Vector3(.367,.6375,.3923),"T":Vector3(.367,.65,.3901)}
const CAB=preload("res://art/pilot_bridge.png")
const PARTS=preload("res://art/pilot_deck.png")
const BOX=preload("res://art/pilot_launch.png")
const SEA=preload("res://world/inner_harbor.gdshader")
const FOCAL:=875.
const EYE:=1840.
const LANDING_WIDTH:=14.6
const BOLLARD:=.512
const WATERLINE:=.954
const WHEEL:=Vector2(738,850)
const KNOB:=Vector2(1289,726)
const HAUL:=Vector2(916,612)
const CHOCK:=Vector2(795,607)
const REACH:=52.
const SETTLE:=.54
const TAUT:=1.28
const AHEAD:=138.
const ASTERN:=108.
const DETENTS:=6
const RED:=Rect2(235,510,360,514)
const GREEN:=Rect2(969,510,351,514)
const HELM:=Rect2(166,1,490,503)
const SHAFT:=Rect2(1070,0,145,507)
const LOOP:=Rect2(582,638,83,143)
const INK:=Color("090e13")
enum Grip {NONE,HELM,POWER,SLING}
var course:=Run.new()
var origin:=""
var handing_off:=false
var lift:=0.
var _host
var _surface:=ShaderMaterial.new()
var _motor:=EngineSound.new()
var _stage:=Node2D.new()
var _gloss:=preload("res://ui/print_gloss.gd").new()
var _sea:=ColorRect.new()
var _keys:={}
var _stick:=Vector2.ZERO
var _horizon:=316.
var _latched:=0.
var _rudder:=0.
var _handle:=0.
var _grab:=Grip.NONE
var _pointer:=Vector2.INF
var _hover:=Grip.NONE
var _hold:=false
var _offset:=Vector2.ZERO
var _drag_at:=HAUL
var _fastening:=false
var _landed:=false
var _side:=1
var _quiet:=false
var _can_see:=false
var _recoil:=0.
var _note_time:=0.
var _speed_warning:=false
var _frozen:=false
var _moved:=false
var _fog:=0.
var _lights:=0.
var _shade:GradientTexture2D
var _hauling:=false
var _touchdown:=0.

func setup(p)->void:
	_host=p
	var s=p.s
	origin=s.coast.landing
	course.configure(origin,s.inv.list_at("bag").size())
	_quiet=p.quiet_motion
	_fog=.76 if "雾" in s.weather_name() else (.37 if "雨" in s.weather_name() else 0.)
	_lights=smoothstep(15.,22.,s.day.hour)
	p.card=self
	p.add_child(self)
	set_meta("own_surface",true)
	name="Launch"
	size=Vector2(1600,900)
	focus_mode=Control.FOCUS_ALL
	grab_focus()
	mouse_filter=Control.MOUSE_FILTER_STOP
	_surface.shader=SEA
	_surface.set_shader_parameter("city",SKY)
	for i in 3:
		_surface.set_shader_parameter(["west","wharf","east"][i],DOCKS[course.ports[i]])
	_surface.set_shader_parameter("rig",Vector3(LAMPS[course.ports[0]].y,LAMPS[course.ports[1]].y,LAMPS[course.ports[2]].y))
	_surface.set_shader_parameter("pier",Vector4(Run.PITCH,Run.BERTH,LANDING_WIDTH,BOLLARD))
	_surface.set_shader_parameter("waterline",WATERLINE)
	_surface.set_shader_parameter("weather",_fog)
	_surface.set_shader_parameter("night",_lights)
	_sea.size=size
	_sea.material=_surface
	_sea.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(_sea)
	add_child(_stage)
	add_child(_gloss)
	get_window().mouse_exited.connect(func(): _pointer=Vector2.INF)
	_stage.draw.connect(_view)
	add_child(_motor)
	_motor.start(p.sound)
	_shade=GradientTexture2D.new()
	_shade.width=144
	_shade.height=144
	_shade.fill=GradientTexture2D.FILL_RADIAL
	_shade.fill_from=Vector2(.5,.5)
	_shade.fill_to=Vector2(1.,.5)
	_shade.gradient=Gradient.new()
	_shade.gradient.offsets=PackedFloat32Array([0.,.17,.63,1.])
	_shade.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.63),Color(1,1,1,.14),Color(1,1,1,0)])
	accessibility_name="离开"+TITLES[origin]+"的舵台"
	accessibility_description="握住舵轮转向，滚轮或红柄调速。方向键或 %s、%s、%s、%s 驾驶，%s刹车。慢靠后将船头绳圈拖上岸桩，或按住 %s 系缆。系牢前可右键或 Esc 返回。"%[KeyMap.label(KEY_W),KeyMap.label(KEY_A),KeyMap.label(KEY_S),KeyMap.label(KEY_D),KeyMap.label(KEY_SPACE),KeyMap.label(KEY_E)]
	if p.sound: p.sound.cue("hawser")
	_render()

func _in_seat()->bool:
	return is_inside_tree() and not is_queued_for_deletion() and _host.page=="pilot" and _host.card==self

func _held(a:Key,b:Key)->int:
	return int(_keys.has(a) or _keys.has(b))

func _process(delta:float)->void:
	advance(minf(delta,.1))

func advance(dt:float)->void:
	if not _in_seat() or _frozen: return
	if _host.s.coast.landing!=origin or not _host.s.coast.launch_ready(_host.s):
		# 交接前岸点失效，交还给原地。不要消耗一次 land 机会后永远卡在船上。
		handing_off=false
		_host.command.emit("back")
		return
	if handing_off:
		lift+=dt
		if lift>=TAUT and not _landed:
			_fastening=true
			_landed=true
			_host.command.emit("pilot/land")
			_fastening=false
			return
	var driving:float=_held(KEY_W,KEY_UP)-_held(KEY_S,KEY_DOWN)
	var steering:float=_held(KEY_D,KEY_RIGHT)-_held(KEY_A,KEY_LEFT)
	if not driving: driving=-_stick.y
	if not steering: steering=_stick.x
	if course.berthed and not handing_off and _can_see and not _hold and _grab!=Grip.SLING and minf(driving,_latched)<-.1:
		course.astern()
		_touchdown=0.
		_can_see=false
		accessibility_name="离开"+TITLES[origin]+"的舵台"
	var impact:=course.bump
	var arrived:=course.berthed
	if _keys.has(KEY_SPACE): _latched=0.
	course.move(dt,_rudder if _grab==Grip.HELM else steering,_latched if _latched else driving,_keys.has(KEY_SPACE))
	# 手柄留在选定的挡位，转速随引擎追上。松舵时仍能用滚轮换挡。
	_handle=_latched if _latched or _grab==Grip.POWER else lerpf(_handle,course.throttle,1.-exp(-12.*dt))
	_motor.mix_engine(course.throttle,absf(course.speed)/Run.MAX_SPEED)
	if course.bump>impact:
		_latched=0.
		_release()
		_keys.clear()
		_stick=Vector2.ZERO
		_note_time=1.65
		_speed_warning=course.impact==Run.Impact.SPEED
		_recoil=1.
		if _host.sound: _host.sound.cue("impact")
	_recoil=maxf(0.,_recoil-dt*1.65)
	_note_time=maxf(0.,_note_time-dt)
	if course.berthed:
		if not arrived:
			_note_time=0.
			_keys.clear()
			_stick=Vector2.ZERO
			_release()
			_latched=0.
			if _host.sound: _host.sound.cue("rope")
			accessibility_name="靠妥"+TITLES[destination()]+"，系缆上岸"
		if absf(course.pos.x-course.arrival)<.12 and absf(course.yaw)<.02:
			_touchdown=minf(1.,_touchdown+dt)
		_can_see=_touchdown>=SETTLE
		if _can_see and not handing_off and course.taking_weight(dt,_hold):
			_hoist()
			if not _in_seat(): return
	_render()

func _render()->void:
	var bob:=0. if _quiet else sin(course.time*1.29)*2.6+sin(course.time*3.21)*.86
	# 进入护舷前抬眼。剧场高门楣和近侧缆桩须同时出现在风挡里，不能靠岸就截掉招牌。
	var trim:=74.*smoothstep(Run.BERTH-29.,Run.BERTH-Run.BOW,course.pos.y)
	_horizon=310.+trim+bob+absf(course.speed)*1.67+(_recoil*8. if not _quiet else 0.)
	_surface.set_shader_parameter("horizon",_horizon)
	_surface.set_shader_parameter("boat",course.pos)
	_surface.set_shader_parameter("clock",course.time)
	_surface.set_shader_parameter("speed",clampf(absf(course.speed)/Run.MAX_SPEED,0.,1.))
	_surface.set_shader_parameter("yaw",course.yaw)
	_set_cursor()

func _project(point:Vector2)->Vector3:
	var v:Vector2=(point-course.pos).rotated(course.yaw)
	var depth:=maxf(.01,v.y)
	return Vector3(800.+v.x*FOCAL/depth,_horizon+EYE/depth,v.y)

func lever()->Vector2:
	return KNOB-Vector2(0.,ASTERN if _handle<0. else AHEAD)*_handle

func _target(at:Vector2)->Grip:
	if handing_off: return Grip.NONE
	if course.berthed:
		if _can_see and at.distance_to(HAUL)<56.: return Grip.SLING
		if _can_see and absf(at.x-KNOB.x)<75 and at.y>660.: return Grip.POWER
		return Grip.NONE
	if at.distance_to(WHEEL)<=202: return Grip.HELM
	if absf(at.x-KNOB.x)<75 and at.y>minf(660.,lever().y-42.): return Grip.POWER
	return Grip.NONE

func _set_cursor()->void:
	_hover=_target(_pointer)
	_read_board()
	mouse_default_cursor_shape=CURSOR_DRAG if _grab!=Grip.NONE else (CURSOR_MOVE if _hover!=Grip.NONE else CURSOR_ARROW)
	# 松手、重新抓住和失焦都要让绳套归位或跟手，不依赖船的下一次位移。
	_stage.queue_redraw()

func _read_board()->void:
	if _frozen or handing_off or _grab!=Grip.NONE or not Rect2(67,21,1466,503).has_point(_pointer):
		_gloss.clear()
		return
	# 与水面着色器共用同一条反投影射线，转向时不在屏幕上遗留旧热点。
	var ray:=Vector2((_pointer.x-800.)/FOCAL,1.).rotated(-course.yaw)
	if ray.y>.01:
		var depth:=(Run.BERTH-course.pos.y)/ray.y
		var x:=course.pos.x+ray.x*depth
		var slot:=course.nearest(x)
		var port:=course.ports[slot]
		var span:=FOCAL*LANDING_WIDTH/depth
		var u:=(x-course.lane(port))/LANDING_WIDTH+BOLLARD
		var v:=WATERLINE+2.*(_pointer.y-_horizon-EYE/depth)/span
		if BOARDS[port].has_point(Vector2(u,v)):
			_gloss.show_line(TITLES[port],_pointer)
			return
	_gloss.clear()

func _release()->void:
	_grab=Grip.NONE
	_hold=false
	_rudder=0.
	_drag_at=HAUL
	_moved=false
	_set_cursor()

func suspend(value:bool)->void:
	_frozen=value
	_motor.pause_engine(value)
	if not value: return
	_release()
	_keys.clear()
	_stick=Vector2.ZERO
	_latched=0.
	_handle=0.
	course.cut_power()

func _notification(what:int)->void:
	# 窗口焦点由主场景的 _background 统一收放。只有舵台随面板恢复时才重新接收操纵。
	if what==NOTIFICATION_DISABLED: suspend(true)
	elif what==NOTIFICATION_ENABLED: suspend(false)

func _input(ev:InputEvent)->void:
	if not _in_seat() or _frozen: return
	if ev is InputEventJoypadButton:
		var action:int={JOY_BUTTON_A:KEY_E,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_SPACE,
			JOY_BUTTON_DPAD_LEFT:KEY_A,JOY_BUTTON_DPAD_RIGHT:KEY_D,
			JOY_BUTTON_DPAD_UP:KEY_W,JOY_BUTTON_DPAD_DOWN:KEY_S}.get(ev.button_index,0)
		if action:
			var pad:=InputEventKey.new()
			pad.keycode=KeyMap.key(action)
			pad.pressed=ev.pressed
			_input(pad)
		return
	if ev is InputEventJoypadMotion:
		if handing_off or ev.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]: return
		var v:float=signf(ev.axis_value)*clampf((absf(ev.axis_value)-.19)/.81,0.,1.)
		if ev.axis==JOY_AXIS_LEFT_X: _stick.x=v
		else:
			_stick.y=v
			if v: _latched=0.
		get_viewport().set_input_as_handled()
		return
	# 登船的 E 松开时仍须传回地图，解除那一次按住；舵台只截按下动作。
	if ev is InputEventMouse or ev is InputEventKey and ev.pressed: get_viewport().set_input_as_handled()
	elif not ev is InputEventKey: return
	if handing_off: return
	if ev is InputEventKey:
		if ev.echo: return
		var key:=KeyMap.resolve(ev.keycode)
		if key==KEY_ESCAPE and ev.pressed:
			if _grab!=Grip.NONE or _hold:
				_latched=0.
				_release()
			else: _host.command.emit("back")
			return
		if key in [KEY_E,KEY_ENTER,KEY_KP_ENTER]:
			if _can_see and _grab==Grip.NONE:
				_side=1
				_hold=ev.pressed
			return
		if key in [KEY_W,KEY_S,KEY_UP,KEY_DOWN,KEY_SPACE]: _latched=0.
		if ev.pressed: _keys[key]=true
		else: _keys.erase(key)
		_pointer=Vector2.INF
		return
	_pointer=ev.position
	if ev is InputEventMouseButton:
		if ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:
			if _grab==Grip.NONE: _host.command.emit("back")
			else:
				_latched=0.
				_release()
			return
		if ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and not course.berthed:
			if _grab==Grip.HELM or _target(_pointer) in [Grip.HELM,Grip.POWER]:
				var direction:=1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -1
				var notch:=roundi(_latched*DETENTS)+direction
				_latched=float(clampi(notch,-DETENTS,DETENTS))/DETENTS
				_handle=_latched
			return
		if ev.button_index!=MOUSE_BUTTON_LEFT: return
		if ev.pressed:
			if _grab!=Grip.NONE: return
			_grab=_target(_pointer)
			_offset=_pointer
			if _grab==Grip.HELM: _rudder=clampf((_pointer.x-WHEEL.x)/130.,-1.,1.)
			if _grab==Grip.SLING:
				_hold=false
				course.line=0.
				_drag_at=HAUL
			_set_cursor()
			return
		# 窗口边沿松手可能不再收到最后一次移动。以释键处的缆桩为准。
		var attach:=_grab==Grip.SLING and _moved and _capture_post(_pointer)
		if _grab==Grip.POWER and not _moved: _latched=0.
		_release()
		if attach: _hoist()
	elif ev is InputEventMouseMotion and _grab!=Grip.NONE:
		if not ev.button_mask&MOUSE_BUTTON_MASK_LEFT:
			_release()
			return
		if _pointer.distance_to(_offset)>3.: _moved=true
		if not _moved: return
		match _grab:
			Grip.HELM: _rudder=clampf((_pointer.x-WHEEL.x)/124.,-1.,1.)
			Grip.POWER:
				_latched=clampf((KNOB.y-_pointer.y)/(AHEAD if _pointer.y<KNOB.y else ASTERN),-1.,1.)
				if absf(_latched)<.10: _latched=0.
				_handle=_latched
			Grip.SLING:
				_drag_at=HAUL+(_pointer-HAUL).limit_length(560.)
				_drag_at.y=minf(_drag_at.y,HAUL.y)
	_set_cursor()

func destination()->String:
	# 未碰岸时不公布任何预选方向。空串也是合法的归港目的地。
	return course.ports[course.berth] if course.berth>=0 else origin

func _shore(port:String,u:float,v:float)->Vector2:
	var foot:=_project(Vector2(course.lane(port)+LANDING_WIDTH*(u-BOLLARD),Run.BERTH))
	return Vector2(foot.x,foot.y+(v-WATERLINE)*LANDING_WIDTH*FOCAL*.5/maxf(.01,foot.z))

func cleat(side:=1,outer:=false)->Vector2:
	if not course.berthed: return Vector2.INF
	# 四个深色蘑菇头都能套住，后排两只在路灯下，前排紧靠橡胶护舷。
	var u:=.371 if side<0 else (.633 if destination()=="R" else .652)
	if outer: u=.296 if side<0 else .710
	return _shore(destination(),u,.666 if outer else .594)

func _post(which:int)->Vector2:
	return cleat(signi(which),absi(which)>1)

func _capture_post(at:Vector2)->bool:
	var best:=REACH
	var match_id:=0
	for which in [-2,-1,1,2]:
		var dist:=_post(which).distance_to(at)
		if dist<best:
			best=dist
			match_id=which
	if match_id==0: return false
	_side=match_id
	return true

func _hoist()->void:
	if not _can_see or handing_off or _hauling: return
	_hauling=true
	_host.command.emit("pilot/hoist")
	_hauling=false

func can_hand_off()->bool:
	return _in_seat() and _hauling and not _frozen and not handing_off and _can_see and course.berthed and course.berth>=0 and _host.s.coast.landing==origin and _host.s.coast.launch_ready(_host.s)

func can_land()->bool:
	return _in_seat() and handing_off and _fastening and not _frozen and _host.s.coast.landing==origin

func transferred()->void:
	if not can_hand_off(): return
	handing_off=true
	_release()
	_keys.clear()
	if _host.sound: _host.sound.cue("ratchet")

func _halo(at:Vector2,span:Vector2,tint:Color)->void:
	_stage.draw_texture_rect(_shade,Rect2(at-span*.5,span),false,tint)

func _lamp(at:Vector2,tint:Color,reach:float)->void:
	_halo(at,Vector2.ONE*reach,Color(tint,.39))
	_halo(at,Vector2.ONE*reach*.27,Color(tint,.81))
	# 近靠时灯泡在原画中已清晰可见，避免光心和实物错开。
	if reach<114.: _stage.draw_circle(at,clampf(reach*.036,1.,5.),Color("ffe3bc",1.-smoothstep(83.,114.,reach)),true,-1.,true)

func _home_board(port:String)->void:
	# 铆在机房窗楣上的短牌，随窗楣一起产生透视和遮挡。
	var a:=_shore(port,BOARDS[port].position.x,.377)
	var b:=_shore(port,BOARDS[port].end.x,.377)
	if maxf(a.x,b.x)<4. or minf(a.x,b.x)>1596. or a.x>=b.x or a.y< -90.: return
	var scale_board:=a.distance_to(b)/244.
	var c:=_stage
	c.draw_set_transform((a+b)*.5,(b-a).angle(),Vector2.ONE*scale_board)
	# 和守灯人同一批旧搪瓷牌，取两侧铆钉和漆面，沿用本港字模。
	var hue:=Color.WHITE.lerp(Color("9ca9b6"),_lights*.65)
	c.draw_texture_rect_region(DOCKS.L,Rect2(-122,-22,21,44),Rect2(129,356,20,41),hue)
	c.draw_texture_rect_region(DOCKS.L,Rect2(-101,-22,202,44),Rect2(149,356,4,41),hue)
	c.draw_texture_rect_region(DOCKS.L,Rect2(101,-22,21,44),Rect2(324,356,20,41),hue)
	c.draw_string(T.display(),Vector2(-104,10),"FOG HARBOR",HORIZONTAL_ALIGNMENT_CENTER,208,27,Color("e9d5ae")*hue)
	c.draw_set_transform(Vector2.ZERO)

func _lanes()->void:
	var c:=_stage
	for port in course.ports:
		var base:=_project(Vector2(course.lane(port),Run.BERTH))
		if base.z<.1: continue
		var size_px:=LANDING_WIDTH*FOCAL/base.z
		if base.x< -size_px or base.x>1600.+size_px: continue
		if port=="": _home_board(port)
		if port=="L":
			var light:=_shore(port,.84,.147)
			var flash:=smoothstep(.61,.99,sin(course.time*1.72)) if not _quiet else .28
			_lamp(light,Color("ffd69c"),clampf(size_px*(.15+flash*.10),22.,236.))
		var lights:Vector3=LAMPS[port]
		for a in [lights.x,lights.y]:
			var light_at:=_shore(port,a,lights.z)
			if light_at.x< -210. or light_at.x>1810.: continue
			_lamp(light_at,Color("fdc369"),clampf(size_px*.126,25.,158.))
	# 岸上值夜的灯在雾里先于栈桥出现。红色锥顶与绿色方顶不只依赖颜色。
	for i in range(course.floats.size()-1,-1,-1):
		var v:=_project(course.floats[i])
		if v.z<2.6 or v.x< -450. or v.x>2050.: continue
		var h:=FOCAL*3.25/v.z
		var width:=h*.698
		var rect:=Rect2(v.x-width*.5,v.y-h+sin(course.time*1.7+i)*h*.017,width,h)
		var green:=bool(i%2)
		var tint:=Color("57ecb6") if green else Color("ff845b")
		var pulse:=smoothstep(.39,.81,sin(course.time*3.32-i*.02))
		var mark:=GREEN if green else RED
		var base:=Vector2(v.x,rect.end.y-2.)
		_halo(base,Vector2(width*1.55,h*.21),Color("09141cbb"))
		for stripe in 16:
			var f:float=stripe/16.
			var yoffset:float=2.+f*h*.68
			var wobble:=sin(course.time*2.+f*58.+i)*width*.056
			var src:=Rect2(mark.position.x,mark.end.y-mark.size.y*(f*.85+.037),mark.size.x,mark.size.y*.037)
			c.draw_texture_rect_region(PARTS,Rect2(rect.position.x+wobble,base.y+yoffset,width,h*.028),src,Color(.67,.75,.84,.45*(1.-f)))
		c.draw_texture_rect_region(PARTS,rect,mark,Color("a1acb2").lerp(Color("7693a5"),_lights*.52))
		var at:=rect.position+rect.size*Vector2(.5,.245 if green else .21)
		_lamp(at,tint,(.53+pulse)*clampf(h*.78,22.,100.))
		if pulse>.3: _halo(base+Vector2(0,h*.32),Vector2(9.+width*.15,h*.69),Color(tint,pulse*.35))

func _dial(at:Vector2,value:float,hot:bool)->void:
	var c:=_stage
	var start:=-3.84
	var range_angle:=4.53
	for i in 21:
		var ray:=Vector2.from_angle(start+range_angle*i/20.)
		c.draw_line(at+ray*(35 if i%5 else 31),at+ray*41,Color("dec09291") if not hot or i<17 else Color("c96844"),1.75,true)
	if hot:
		# 第一只表的铜弧对应慢靠上限。第二只表的白痕指船首回正。
		c.draw_arc(at,44.,start,start+range_angle*Run.MAX_IMPACT/Run.MAX_SPEED,21,Color("d6bc82"),3.,true)
	else:
		c.draw_line(at+Vector2(0,-47),at+Vector2(0,-36),Color("f6e4ba"),3.,true)
	c.draw_line(at,at+Vector2.from_angle(start+range_angle*clampf(value,0.,1.))*36,Color("ded2ab"),2.4,true)
	c.draw_circle(at,4.,Color("574834"),true,-1.,true)
	c.draw_circle(at-Vector2(1,1),1.5,Color("eaa960"),true,-1.,true)

func _deck()->void:
	var c:=_stage
	c.draw_texture_rect(CAB,Rect2(0,0,1600,900),false,Color.WHITE.lerp(Color("869cab"),_lights*.59))
	_halo(Vector2(252,795),Vector2(482,288),Color("f28f3321"))
	_dial(Vector2(173,778),absf(course.speed)/Run.MAX_SPEED,true)
	_dial(Vector2(322,777),.5+course.heading*.47,false)
	var gear:=lever()
	var level:=_hover==Grip.POWER or _grab==Grip.POWER
	# 车钟的槽口和刻度贴着仪表，红球的手感与表针同时变化。
	c.draw_line(Vector2(KNOB.x,696),Vector2(KNOB.x,879),Color("a09974"),16,true)
	c.draw_line(Vector2(KNOB.x,696),Vector2(KNOB.x,879),INK,12,true)
	for i in range(-2,DETENTS+1):
		var y:=KNOB.y+i*(AHEAD if i<0 else ASTERN)/DETENTS
		c.draw_line(Vector2(1324,y),Vector2(1350 if not i else 1338,y),Color("e9dabb") if not i else Color("9d8c73"),2.,true)
	var track:=Rect2(gear.x-35,gear.y-34,70,247)
	c.draw_texture_rect_region(PARTS,Rect2(track.position+Vector2(7,8),track.size),SHAFT,Color("050707b5"))
	c.draw_texture_rect_region(PARTS,track,SHAFT,Color(1.24,1.18,1.11) if level else Color("dbd5d2"))
	if level: _halo(gear,Vector2.ONE*89,Color("ffb26740"))
	var wheel:=Rect2(-191,-197,382,394)
	var steer:=course.rudder*1.71
	var head:=_hover==Grip.HELM or _grab==Grip.HELM
	_halo(WHEEL+Vector2(4,12),Vector2(502,482),Color("050606f5"))
	c.draw_set_transform(WHEEL+Vector2(7,9),steer)
	c.draw_texture_rect_region(PARTS,wheel,HELM,Color("040607cc"))
	c.draw_set_transform(WHEEL,steer)
	c.draw_texture_rect_region(PARTS,wheel,HELM,Color("fff5dc") if head else Color("c6cacf"))
	c.draw_set_transform(Vector2.ZERO)
	if head: _halo(WHEEL+Vector2(0,-168).rotated(steer),Vector2(81,68),Color("f2ad563d"))
	# 撞上护舷时表盘短暂泛红。低速弧、对正白线和两盏实灯始终在原位。
	if _note_time>0.:
		var at:=Vector2(173,778) if _speed_warning else Vector2(322,777)
		_halo(at,Vector2(148,136),Color("ed632c",.36*_note_time))


func _strand(top:Vector2,foot:Vector2,slack:float)->void:
	var c:=_stage
	var points:=PackedVector2Array()
	var lit:=PackedVector2Array()
	var steps:=maxi(4,ceili(top.distance_to(foot)/6.8))
	for i in steps+1:
		var t:=float(i)/steps
		var p:=top.lerp(foot,t)+Vector2(0,sin(PI*t)*slack)
		points.append(p)
		lit.append(p+Vector2(-.9,-1.4))
	c.draw_polyline(points,Color("251a11"),9.8,true)
	c.draw_polyline(points,Color("664732"),8.1,true)
	c.draw_polyline(lit,Color("997546"),5.5,true)
	c.draw_polyline(lit,Color("c8a16a"),2.2,true)
	for i in range(1,steps):
		var twist:=Vector2(3.65,-2.05).rotated((points[i+1]-points[i-1]).angle()-PI*.5)
		c.draw_line(points[i]-twist,points[i]+twist,Color("2c1b0db7"),1.47,true)
		c.draw_line(lit[i]-twist*.67,lit[i]+twist*.59,Color("f6c8819f"),.9,true)

func _mooring()->void:
	var c:=_stage
	var settle:=smoothstep(.0,SETTLE,_touchdown)
	var eye:=HAUL-Vector2(28.*(1.-settle),0. if _quiet else sin(PI*settle)*13.)
	var catch:=0
	if _grab==Grip.SLING:
		eye=_drag_at
		for i in [-2,-1,1,2]:
			if _post(i).distance_to(eye)<REACH:
				catch=i
				break
	elif handing_off:
		eye=_post(_side)
	elif course.berthed and course.line>0.:
		var phase:=smoothstep(0.,.97,course.line)
		eye=HAUL.lerp(cleat(),phase)-Vector2(0.,sin(phase*PI)*52.)
	var relaxed:=1.-smoothstep(.0,TAUT*.84,lift)
	var hue:=Color("ffe3b6") if _hover==Grip.SLING or catch!=0 else Color("cebeac")
	if _can_see and not handing_off:
		for i in [-2,-1,1,2]:
			var point:=_post(i)
			if catch==i:
				_halo(point,Vector2(115,72),Color("ffdfa153"))
			elif _grab==Grip.SLING:
				_halo(point,Vector2(56,41),Color("fae4a333"))
	if not handing_off or lift<.17:
		var angle:=clampf(wrapf((CHOCK-eye).angle()-PI*.5,-PI,PI),-1.61,1.61)
		var size_factor:=1.-.24*smoothstep(.0,355.,eye.distance_to(HAUL))
		# 没提起时绳眼平放在船首。绳索从缆桩根部引出，跟随抓取点收放。
		var knot:=eye+Vector2(0,31.*size_factor).rotated(angle)
		_halo(HAUL+Vector2(0,12),Vector2(143,36),Color(0.,.02,.04,.56*(1.-smoothstep(0.,84.,eye.distance_to(HAUL)))))
		_strand(knot,CHOCK,minf(26.,eye.distance_to(HAUL)*.17)+11.)
		c.draw_set_transform(eye,angle,Vector2.ONE*size_factor)
		c.draw_texture_rect_region(BOX,Rect2(-23,-34,46,77),LOOP,hue)
		c.draw_set_transform(Vector2.ZERO)
	else:
		var post:=_post(_side)
		var at:=post+Vector2(0,10)
		var slack:=(53.+(0. if _quiet else 8.*sin(lift*9.)))*relaxed
		_strand(at,CHOCK,slack)
		# 头顶的金属帽盖在索圈的后半段上，只露朝船头的那一面。
		_strand(at+Vector2(-14.,-3.),at+Vector2(14.,-3.),5.)
	# 打在船头铁桩上的一圈常结。靠近时让绳眼从暗色甲板上露出来。
	_strand(CHOCK+Vector2(-27,-11),CHOCK+Vector2(29,-13),5.)
	_strand(CHOCK+Vector2(-27,-4),CHOCK+Vector2(29,-5),5.)
	if _can_see and not handing_off and _grab==Grip.NONE and not _hold:
		_halo(HAUL,Vector2(111,64),Color("eca04c36"))

func _view()->void:
	_lanes()
	_deck()
	_mooring()
