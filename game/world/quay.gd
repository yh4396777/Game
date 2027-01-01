extends Control
## 栈桥是一段能走回船头的横版场景。靠港不等于交货。
const Coast=preload("res://shop/coastal.gd")
const Keeper=preload("res://world/keeper_3d.gd")
const Keys=preload("res://ui/keymap.gd")
const Motion=preload("res://world/locomotion.gd")
const T=preload("res://ui/theme.gd")
const Counter=preload("res://ui/quay_counter.gd")
const SKY=preload("res://art/port_skies.png")
const LAUNCH=preload("res://art/pilot_launch.png")
const PLATE:={"L":preload("res://art/pilot_reef.png"),"R":preload("res://art/pilot_reed.png"),"T":preload("res://art/pilot_theatre.png")}
const Cast=preload("res://core/cast.gd")
const ZOOM:=2.48
const FEET:=662.
const BUYER:=1508.
const WORK:=Coast.WORK
const WALK:=Motion.CYCLE*207./108.
const RAMP:=Rect2(262,614,290,239)
const CUSTOMER:=Rect2(1328,352,300,323)
const GOODS:=Rect2(1178,436,148,237)
const PLANK:=Rect2(0,22,1912,956)
var host
var s
var c
var port:=""
var target:=-1.
var action:=""
var facing:=1
var phase:=0.
var clock:=0.
var motion:=0.
var keys:={}
var pad:=0.
var frozen:=false
var cursor:=Vector2.INF
var over:=""
var pan:=0.
var zoom:=1.
var cast:=[]
var surface:=[]
var trade
var shadow:GradientTexture2D
var _dusk:=0.
var _wet:=false
var _fog:=false
var _last_focus:=""

func setup(p)->void:
	host=p
	s=p.s
	c=s.coast
	port=c.landing
	p.card=self
	name="Quay"
	set_meta("own_surface",true)
	size=Vector2(1600,900)
	focus_mode=Control.FOCUS_ALL
	p.add_child(self)
	grab_focus()
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_dusk=smoothstep(15.,22.,s.day.hour)
	_wet="雨" in s.weather_name()
	_fog="雾" in s.weather_name()
	shadow=GradientTexture2D.new()
	shadow.width=224
	shadow.height=48
	shadow.fill=GradientTexture2D.FILL_RADIAL
	shadow.fill_from=Vector2(.5,.5)
	shadow.fill_to=Vector2(1.,.5)
	shadow.gradient=Gradient.new()
	shadow.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.44),Color(1,1,1,0)])
	shadow.gradient.offsets=PackedFloat32Array([0.,.46,1.])
	for i in 2:
		var v:=SubViewport.new()
		v.size=Vector2i(504,744)
		v.msaa_3d=Viewport.MSAA_4X
		v.own_world_3d=true
		v.transparent_bg=true
		v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		add_child(v)
		var camera:=Camera3D.new()
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=2.04
		camera.position=Vector3(0,.92,3.)
		v.add_child(camera)
		var body:=Keeper.new()
		v.add_child(body)
		if i: body.as_guest("buyer","coast_"+port,Cast.face_for({"id":"coast_"+port}))
		else: body.wear_glasses(false)
		cast.append(body)
		surface.append(v)
	trade=Counter.new()
	add_child(trade)
	trade.setup(self)
	pan=_camera()
	advance(0.)
	accessibility_name=Coast.PORTS[port].name+"栈桥"

func active()->bool:
	return not frozen and is_inside_tree() and not is_queued_for_deletion() and host.page=="quay" and host.card==self and port==c.landing

func at_boat()->bool:
	return active() and not trade.visible and absf(c.foot-Coast.BOARD)<=Coast.REACH and c.launch_ready(s)

func suspend(value:bool)->void:
	frozen=value
	if value:
		_stop()
		cursor=Vector2.INF
		if trade: trade.interrupt()

func _notification(what:int)->void:
	if what==NOTIFICATION_DISABLED: suspend(true)
	elif what==NOTIFICATION_ENABLED: suspend(false)

func _stop()->void:
	target=-1.
	action=""
	keys.clear()
	pad=0.

func back()->void:
	if not active(): return
	if trade.visible: trade.back()
	elif target>=0.: _stop()
	else: host.command.emit("pause")

func _camera()->float:
	return clampf((c.foot-565.)*.49,0.,312.)

func _scale()->Transform2D:
	var close:float=(zoom-1.)/(ZOOM-1.)
	var anchor:=(WORK+BUYER)*.5 if trade and trade.job else 1413.
	var x:=lerpf(anchor-pan,800.,close)-zoom*anchor
	var y:=lerpf(FEET,681.,close)-zoom*FEET
	return Transform2D(0.,Vector2(zoom,zoom),0.,Vector2(x,y))

func _sense(pt:Vector2)->String:
	if not pt.is_finite(): return ""
	var xy:=_scale().affine_inverse()*pt
	if RAMP.has_point(xy) or Rect2(-25,683,566,264).has_point(xy): return "boat"
	if CUSTOMER.has_point(xy): return "customer"
	if c.mode=="" and c.pennants and port in ["R","T"] and GOODS.has_point(xy): return "job"
	return ""

func near()->String:
	if absf(c.foot-Coast.BOARD)<=Coast.REACH: return "boat"
	if c.by_customer(s): return "customer"
	if absf(c.foot-WORK)<=Coast.REACH and c.mode=="" and c.pennants and port in ["R","T"]: return "job"
	return ""

func _use(what:String)->void:
	if what=="" or near()!=what or trade.visible: return
	_stop()
	if what=="boat":
		if at_boat(): host.command.emit("quay/board")
	else:
		facing=1
		trade.begin(what=="job")

func _walk(pt:Vector2)->void:
	_stop()
	action=_sense(pt)
	if action!="" and near()==action:
		_use(action)
		return
	match action:
		"customer": target=Coast.MEET
		"job": target=WORK
		"boat": target=Coast.BOARD
		_:
			var xy:=_scale().affine_inverse()*pt
			if xy.y>340. and xy.y<780.: target=clampf(xy.x,Coast.LEFT,Coast.RIGHT)

func _input(ev:InputEvent)->void:
	if not active(): return
	if trade.visible and trade.see_landing(ev):
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouse or ev is InputEventKey and ev.pressed or ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
	if ev is InputEventMouse:
		cursor=ev.position
		if trade.visible: trade.pointer(ev)
		elif ev is InputEventMouseButton and ev.pressed:
			if ev.button_index==MOUSE_BUTTON_LEFT: _walk(cursor)
			elif ev.button_index==MOUSE_BUTTON_RIGHT: _stop()
		return
	if ev is InputEventKey:
		if not ev.echo and not ev.alt_pressed and not ev.meta_pressed and not ev.ctrl_pressed: _key(Keys.resolve(ev.keycode),ev.pressed)
	elif ev is InputEventJoypadButton:
		var key:int={JOY_BUTTON_A:KEY_E,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_X:KEY_SHIFT,JOY_BUTTON_START:KEY_ESCAPE}.get(ev.button_index,0)
		if key!=0: _key(key,ev.pressed)
	elif ev is InputEventJoypadMotion and ev.axis==JOY_AXIS_LEFT_X:
		if not trade.visible: pad=ev.axis_value if absf(ev.axis_value)>.25 else 0.

func _key(key:int,pressed:bool)->void:
	if not pressed:
		keys.erase(key)
		return
	cursor=Vector2.INF
	if key==KEY_ESCAPE:
		back()
		return
	if trade.visible:
		trade.key(key)
		return
	if key in [KEY_A,KEY_D,KEY_LEFT,KEY_RIGHT,KEY_SHIFT,KEY_ALT]:
		if key not in [KEY_SHIFT,KEY_ALT]:
			target=-1.
			action=""
		keys[key]=true
	elif key in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _use(near())
	elif key==KEY_H:
		host.command.emit("markers")

func _process(delta:float)->void:
	advance(minf(.06,delta))

func advance(dt:float)->void:
	if not active(): return
	clock+=dt
	if not host.quiet_motion: motion+=dt
	var before:float=c.foot
	var axis:=int(KEY_D in keys or KEY_RIGHT in keys)-int(KEY_A in keys or KEY_LEFT in keys)
	if not axis and pad: axis=signi(roundi(pad*3))
	var run:bool=KEY_SHIFT in keys or KEY_ALT in keys
	var mode:=Motion.RUN if run else Motion.WALK
	var pace:float=s.body.pace()
	var cycle:float=cast[0].steps.walking_cycle(Motion.cycle(mode,false,WALK,255.),pace,s.body.thirsty())
	var distance:float=Motion.speed(mode,false,WALK,307.)*dt*pace
	if not trade.visible:
		if axis!=0: c.foot=clampf(before+axis*distance,Coast.LEFT,Coast.RIGHT)
		elif target>=0.:
			c.foot=move_toward(before,target,distance)
			if c.foot==target:
				var goal:=action
				_stop()
				if goal!="": _use(goal)
				if not active(): return
	var walk:=absf(c.foot-before)>.01
	if walk:
		facing=1 if c.foot>before else -1
		if cast[0].last_phase=="idle": phase=Motion.start(facing)
		var step:=floori(phase*2)
		phase+=absf(c.foot-before)/cycle
		if floori(phase*2)!=step and host.sound: host.sound.footfall(false,false)
	pan=lerpf(pan,_camera(),1.-exp(-dt*6.5))
	var close:=ZOOM if trade.visible else 1.
	zoom=close if host.quiet_motion else lerpf(zoom,close,1.-exp(-dt*9.))
	cast[0].steps.walking=not run
	cast[0].set_stride(cycle,207.)
	cast[0].condition(s,false,true)
	# 交割时两人分别望向货与钱；刚靠岸时买家面朝船。
	for i in 2:
		var actor=cast[i]
		var speaking:bool=i==1 and trade.visible and trade.talking>0.
		actor.speaking=speaking
		actor.examining=trade.visible and trade.quote and (i==1 or trade.held!="")
		actor.study_kind=trade.quote.row.kind if actor.examining else ""
		var offset:float=clampf((1360.-c.foot)/280.,-1.,1.) if not i else -.58
		actor.lighting(Color("b2c7cf").lerp(Color("748891"),_dusk),Color("ffe1ad")*(.88 if i or c.foot>1000. else .61),offset)
		var hand:float=trade.reach(i)
		actor.perform("walk" if walk and not i else ("reach" if hand>.01 else "idle"),phase if not i else 0.,-1 if i else facing,hand,false,_wet,clock)
	over=_sense(cursor) if not trade.visible else ""
	if trade.visible:
		trade.modulate.a=1. if host.quiet_motion else smoothstep(1.18,2.33,zoom)
		trade.advance(dt)
		mouse_default_cursor_shape=trade.cursor_shape()
	else: mouse_default_cursor_shape=CURSOR_POINTING_HAND if over!="" else CURSOR_ARROW
	var where:=near()
	if where!=_last_focus or trade.visible or accessibility_description=="":
		_last_focus=where
		accessibility_description=trade.description() if trade.visible else _hint(where)
	queue_redraw()

func _hint(here:String)->String:
	match here:
		"boat": return Keys.hint(KEY_E,"登船",host.show_keys)
		"customer": return Keys.hint(KEY_E,Coast.PORTS[port].buyer,host.show_keys)
		"job": return Keys.hint(KEY_E,"邮袋" if port=="R" else "片盒",host.show_keys)
	return ""

func _performer(i:int,x:float)->void:
	var factor:=.563 if i else .576
	var box:=Rect2(x-147.5*factor,FEET-414.*factor,295.*factor,435.*factor)
	draw_texture_rect(shadow,Rect2(x-111.,FEET-18.,211.,35.),false,Color("030506db"))
	for name_id in ["Boot1","Boot-1"]:
		var shoe:Node3D=cast[i].joints[name_id]
		var at:Vector2=surface[i].get_camera_3d().unproject_position(shoe.to_global(Vector3(-13,-20,0)))
		var contact:Vector2=box.position+box.size*at/Vector2(surface[i].size)
		draw_texture_rect(shadow,Rect2(contact.x-27.,FEET-8.,63.,17.),false,Color(.02,.02,.02,.94*(1.-smoothstep(1.,18.,FEET-contact.y))))
	draw_texture_rect(surface[i].get_texture(),box,false)

func _draw()->void:
	if not port or not trade: return
	var shade:=Color("eee5d3").lerp(Color("696d7b"),_dusk)
	var sky:=Rect2(0,0,1600,900)
	var which:float={"L":0.,"R":418.,"T":836.}[port]
	var width:=1600.*409./900.
	var sample:=Rect2(136.+pan*.17,which+4.,width,409.)
	draw_texture_rect_region(SKY,sky,sample,shade)
	if _fog: draw_rect(sky,Color("9fa6a95f"))
	if _wet: draw_rect(sky,Color("273b4642"))
	var lens:=_scale()
	draw_set_transform_matrix(lens)
	var wharf:Texture2D=PLATE[port]
	var tint:=Color("d1d4cb").lerp(Color("888a98"),_dusk)
	draw_texture_rect(wharf,PLANK,false,tint)
	for lamp in [704.,1230.]:
		var a:=.24+.08*sin(motion*1.8+lamp)
		draw_texture_rect(shadow,Rect2(lamp-113,261,226,223),false,Color(1.,.69,.27,a))
		draw_texture_rect(shadow,Rect2(lamp-144,578,285,98),false,Color(1.,.61,.26,a*.78))
	if port=="L":
		var sweep:=sin(motion*.67)
		draw_texture_rect(shadow,Rect2(1636.-454.+sweep*394.,-16.,908.,246.),false,Color(1.,.88,.61,.24))
	var mix:float=smoothstep(1.,ZOOM,zoom)
	if mix>0.: draw_rect(Rect2(-10.,-30.,1976.,1024.),Color("071016",mix*(.27 if not host.deep_ink else .46)))
	if mix<1. and c.pennants and port in ["R","T"]:
		var wood:=Rect2(1184,555,134,113)
		draw_texture_rect(shadow,Rect2(1174,640,158,47),false,Color(.03,.03,.03,.73*(1.-mix)))
		draw_texture_rect_region(Counter.PLATTER,wood,Rect2(877,21,635,504),Color(Color("ac9d8f"),1.-mix))
		if c.mode=="" and not (trade.visible and trade.job):
			draw_texture_rect(shadow,Rect2(1189,539,125,57),false,Color("08090abc"))
			Counter.prop(self,"mail" if port=="R" else "fair",Rect2(1196,474,110,95),over=="job")
	_performer(1,BUYER)
	_performer(0,c.foot)
	if mix<1.:
		draw_texture_rect(shadow,Rect2(1322.,643.,234.,46.),false,Color(.03,.03,.03,.83*(1.-mix)))
		Counter.stall(self,over=="customer",1.-mix)
	if not trade.visible and (over=="customer" or near()=="customer"):
		draw_texture_rect(shadow,Rect2(BUYER-122.,576,243,94),false,Color("edb2683b"))
	# 船停在坡板前。人在岸上仍能顺着同一根缆绳找回舱门。
	var heave:=sin(motion*1.62)*3.
	var keel:=Rect2(-201.-pan*.12,628.+heave,711.,344.)
	draw_texture_rect_region(LAUNCH,keel,Rect2(0,0,1254,630),Color.WHITE if over=="boat" else Color("b8c6c7"))
	var rope:=PackedVector2Array([Vector2(327.,669.),Vector2(322.,704.+heave*.4),Vector2(307.-pan*.12,741.+heave)])
	draw_polyline(rope,Color("332919"),6.,true)
	draw_polyline(rope,Color("aa8b59"),2.2,true)
	draw_set_transform(Vector2.ZERO)
	if _wet:
		for n in 98:
			var pt:=Vector2(fposmod(n*357.46-motion*144.,1792.),fposmod(n*219.4+motion*638.,988.)-35.)
			draw_line(pt,pt+Vector2(-4,19),Color("bac6d123"),1.1,true)
	var here:=near()
	if not trade.visible and here!="" and (host.show_keys or over==here):
		var at:=lens*Vector2({"boat":Coast.BOARD,"customer":BUYER,"job":1252.}[here],709.)
		at.x=clampf(at.x,196.,1404.)
		preload("res://ui/counter_props.gd").caption(self,_hint(here),at,254.,T.TAB)
