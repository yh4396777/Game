extends Control
## 《等我来取》。表演按秒定位，换镜、控制权和台词各用各的落点。
signal finished
const T=preload("res://ui/theme.gd")
const PEACH=preload("res://art/pickup/peaches.png")
const Phone=preload("res://world/shed_handset.gd")
const ROOM=preload("res://art/pickup/receipt.png")
const LAMP=preload("res://art/pickup/lost.png")
const DURATION:=80.
const CUES=preload("res://story/pickup_cues.gd").CUES
const RINGS:=Phone.RINGS
const DIGITS:=Phone.DIGITS
const CUTS:=[0,4.23,4.68,6.42,8.46,10.16,11.71,13.93,16.4,18.76,21.39,22.97,25.17,27.32,27.61,28.36,28.91,30.1,32,35.51,39,42,44.39,46.58,48.01,50.34,52.61,53.39,55.96,56.71,58.1,59.21,60,61.9,62.24,65.1,66,68.3,73.1,76.15,77.9,DURATION]
var _truck:SubViewport
var _room:SubViewport
var _set:SubViewport
var _gate:=Sprite2D.new()
var _negative:=ShaderMaterial.new()
const SKIP:=Rect2(1404,18,176,73)
const HOLD:=Rect2(1163,18,238,73)
var elapsed:=0.
var paused:=false
var background:=false
var quiet:=false
var large:=false
var deep:=false
var keys:=true
var preview:=false
var _hover:=-1
var _press:=-1
var _caption:=-1
var _lamp:=GradientTexture2D.new()
var _sound:=AudioStreamPlayer.new()
var _voice:=AudioStreamPlayer.new()
var doorway:AudioStreamPlayer
var _delay:=0.
var _hint_time:=0.
var _t:=0.

func _ready()->void:
	size=Vector2(1600,900)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=MOUSE_FILTER_STOP
	_lamp.width=96
	_lamp.height=96
	_lamp.fill=GradientTexture2D.FILL_RADIAL
	_lamp.fill_from=Vector2(.5,.5)
	_lamp.fill_to=Vector2(1,.5)
	_lamp.gradient=Gradient.new()
	_lamp.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.32),Color.TRANSPARENT])
	_lamp.gradient.offsets=PackedFloat32Array([0.,.37,1.])
	_negative.shader=preload("res://art/pickup/negative.gdshader")
	_negative.set_shader_parameter("tin_plate",ROOM)
	_gate.material=_negative
	_gate.centered=false
	_gate.show_behind_parent=true
	_gate.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_gate)
	add_child(_sound)
	add_child(_voice)
	_voice.bus=&"HarborDialogue"
	_sound.bus=&"HarborAmbience"
	hide()
	set_process_input(false)

func begin(reduce:bool,big:bool,ink:bool,shortcuts:bool,review:=false)->void:
	elapsed=0.
	quiet=reduce
	large=big
	deep=ink
	keys=shortcuts
	paused=false
	background=false
	preview=review
	_press=-1
	_hover=-1
	_caption=-1
	accessibility_name=""
	_hint_time=-1.
	mouse_default_cursor_shape=CURSOR_ARROW
	show()
	set_process_input(not preview)
	if not _set:
		_set=preload("res://world/inspection_shed.gd").new()
		add_child(_set)
		_truck=preload("res://world/last_truck.gd").new()
		add_child(_truck)
		_room=preload("res://world/returned_room.gd").new()
		add_child(_room)
	var w:=clampi(roundi(get_viewport().get_texture().get_size().x),1600,3200) if DisplayServer.get_name()!="headless" else 1600
	for scene in [_set,_truck,_room]:
		scene.size=Vector2i(w,roundi(w*660./1600.))
	_room.typography(big,ink)
	_room.pose(69.)
	_set.pose(16.95)
	seek_picture(0.)
	if not preview:
		if doorway: doorway.start_film()
		_delay=AudioServer.get_output_latency()
		_sound.stream=load("res://art/pickup/foley.wav")
		_voice.stream=load("res://art/pickup/voices.wav")
		for track in [_sound,_voice]:
			track.stream_paused=false
			track.play()


func seek_picture(t:float)->void:
	elapsed=clampf(t,0.,DURATION)
	_expose()
	var line:=-1
	for i in CUES.size():
		if CUES[i][0]>elapsed: break
		if elapsed<CUES[i][1]:
			line=i
			break
	if _caption!=line:
		_caption=line
		accessibility_name=CUES[line][2] if line>=0 else ""
	queue_redraw()

func advance(delta:float)->void:
	if not visible or paused or background: return
	var next:=elapsed+delta
	# On slow machines the audio device can advance farther than a capped game delta.
	# Manual frame stepping in a sandbox and the silent film export use only the supplied clock.
	if not preview and get_tree().current_scene!=null and get_tree().current_scene.is_processing() and _voice.playing and delta<.5:
		var at:=_voice.get_playback_position()+AudioServer.get_time_since_last_mix()-_delay
		if absf(at-next)>.09 and at>0.: next=maxf(elapsed,at)
	seek_picture(next)
	if elapsed>=DURATION: finish()

func finish()->void:
	if not visible: return
	set_process_input(false)
	for track in [_sound,_voice]:
		track.stop()
		track.stream=null
	if doorway and not preview: doorway.handover()
	hide()
	finished.emit()

func suspend(lost:bool)->void:
	background=lost
	if doorway and not preview: doorway.stream_paused=lost or paused
	_press=-1
	for track in [_sound,_voice]: track.stream_paused=lost or paused
	queue_redraw()

func _action(id:int)->void:
	if id==1: finish()
	elif id==0:
		paused=not paused
		_hint_time=elapsed+1.8
		suspend(background)

func _input(event:InputEvent)->void:
	if not visible: return
	get_viewport().set_input_as_handled()
	if background: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: _action(1)
			KEY_SPACE: _action(0)
	if event is InputEventMouse:
		if (event is InputEventMouseMotion and event.relative.length()>1.) or event is InputEventMouseButton:
			_hint_time=elapsed+1.6
		# 视口的输入已经换算成逻辑坐标。
		var at:Vector2=get_global_transform().affine_inverse()*event.position
		_hover=1 if SKIP.has_point(at) else (0 if HOLD.has_point(at) else -1)
		mouse_default_cursor_shape=CURSOR_POINTING_HAND if _hover>=0 else CURSOR_ARROW
		queue_redraw()
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: _press=_hover
			else:
				var id:=_press
				_press=-1
				if id==_hover: _action(id)


func _plate(tex:Texture2D,frame:int,scale_factor:=1.,aim:=Vector2(.5,.5))->void:
	var cell:=tex.get_size()/Vector2(2,3)
	var src:=(cell-Vector2(12,12))/scale_factor
	src.y=src.x*660./1600.
	var offset:=(cell*aim-src*.5).clamp(Vector2.ONE*5.,cell-src-Vector2.ONE*5.)
	_gate.texture=tex
	_gate.region_enabled=true
	_gate.region_rect=Rect2(Vector2(frame%2,frame/2)*cell+offset,src)
	_gate.region_filter_clip_enabled=true
	_gate.scale=Vector2(1600,660)/src

func _stage(scene:SubViewport)->void:
	_gate.region_enabled=false
	_gate.texture=scene.get_texture()
	_gate.scale=Vector2(1600,660)/Vector2(scene.size)

func _expose()->void:
	var t:=elapsed
	var i:=0
	while i<CUTS.size()-2 and t>=CUTS[i+1]: i+=1
	_t=(CUTS[i]+CUTS[i+1])*.5 if quiet else t
	_gate.position=Vector2(0,100)
	var black:=0.
	var light:=1.05
	var flash:=0.
	if t<4.23 or (t>=60. and t<66.):
		_stage(_truck)
		_truck.pose(t,quiet)
		light=1.1
		if t>=65.08: black=.74*smoothstep(65.08,66.,t)
	elif t>=27.32 and t<28.91:
		# 小时候从柜台底下看见的楼梯，接灯罩的两声轻响。
		if t<27.61: _plate(PEACH,4)
		elif t<28.36: _plate(LAMP,1 if t<27.84 or (t>=28. and t<28.11) else 2,1.032)
		else: _plate(LAMP,0,1.03,Vector2(.5,.49))
		light=.95
	elif t>=76.15 and t<77.9:
		_plate(ROOM,4,1.18,Vector2(.5,.592))
	elif t>=66.:
		_stage(_room)
		_room.pose(t,quiet)
		black=.73*(1.-smoothstep(66.,66.76,t))
		light=1.04 if t<68.3 or t>=77.9 else 1.14
	else:
		_stage(_set)
		_set.pose(_t,quiet,t)
		light=1.09
		if t<4.68 and not quiet: flash=.41*exp(-pow((t-4.287)/.068,2))
		if t>=52.81: black=.31*smoothstep(52.81,52.96,t)*(1.-smoothstep(53.44,54.08,t))
	_negative.set_shader_parameter("impact",t-76.94 if t>=76.15 and t<77.9 and not quiet else -2.)
	_negative.set_shader_parameter("search",lerpf(-.51,1.58,smoothstep(53.34,54.89,t)) if t>=53.34 and t<=54.89 and not quiet else -3.)
	_negative.set_shader_parameter("black",black)
	_negative.set_shader_parameter("exposure",light)
	_negative.set_shader_parameter("flare",flash)
	_negative.set_shader_parameter("grain_frame",0. if quiet else floorf(t*8.))

func _overlay()->void:
	var t:=elapsed
	if t>=4.23 and t<4.68 and not quiet: _discharge(t)
	if t>=18.36 and t<29.31 and _set.handset.ring>0. and (t<27.32 or t>=28.91):
		var pixel:Vector2=_set.camera.unproject_position(_set.handset.to_global(Phone.SCREEN))
		draw_texture_rect(_lamp,Rect2(Vector2(0,100)+pixel*_gate.scale-Vector2(74,33),Vector2(148,66)),false,Color("79fef8",.35*_set.handset.ring))
	if t>=53.39 and t<55.96:
		var pixel:Vector2=_set.camera.unproject_position(_set.radio.to_global(Vector3(0,4.,6.1)))
		var glow:=1.-smoothstep(55.39,55.96,t)
		draw_texture_rect(_lamp,Rect2(Vector2(0,100)+pixel*_gate.scale-Vector2(78,78),Vector2(156,156)),false,Color("ff4014",.63*glow))
	if t>=77.9:
		var pixel:Vector2=_room.camera.unproject_position(_room.bulb)
		draw_texture_rect(_lamp,Rect2(Vector2(0,100)+pixel*_gate.scale-Vector2.ONE*214,Vector2.ONE*428),false,Color("ffba63",.33))

func _discharge(t:float)->void:
	var start:Vector2=Vector2(0,100)+_set.camera.unproject_position(_set.rail.to_global(Vector3(-.16,0.,.028)))*_gate.scale
	var tip:Vector2=Vector2(0,100)+_set.camera.unproject_position(_set.rail.to_global(Vector3(-.34,0.,.024)))*_gate.scale
	var spark:=exp(-pow((t-4.286)/.1,2))
	draw_texture_rect(_lamp,Rect2(start-Vector2(170,180),Vector2(340,360)),false,Color("53eae7",.17+.67*spark))
	draw_texture_rect(_lamp,Rect2(tip-Vector2(367,318),Vector2(734,636)),false,Color("ffbc62",.98*spark))
	var wire:=PackedVector2Array()
	for i in 27:
		var p:=start.lerp(tip,i/25.)
		p.y+=sin(i*6.8)*14.*spark+4.*cos(i*3.43+t*85.)
		wire.append(p)
	draw_polyline(wire,Color("58e8f4",.69*spark),12.,true)
	draw_polyline(wire,Color("ebfff5",.93*spark),4.,true)
	for i in 22:
		var length:float=34.+(i%8)*39.
		var v:=Vector2.from_angle(1.71+fposmod(i*1.578,2.74))
		var p:=tip+v*length*smoothstep(4.23,4.52,t)
		draw_line(p,p+v*(1.+length*.12),Color("ffdb92",.92*spark),3.,true)

func _weather()->void:
	if quiet: return
	var lines:=PackedVector2Array()
	var storm:=elapsed<66. and not (elapsed>=11.71 and elapsed<18.76) and not (elapsed>=21.39 and elapsed<22.97) and not (elapsed>=27.32 and elapsed<30.1) and not (elapsed>=52.61 and elapsed<53.39) and not (elapsed>=55.96 and elapsed<59.04)
	if storm:
		for i in 123:
			var speed:=727.+i%7*116.
			var y:=fposmod(i*74.13+_t*speed,720.)+68.
			var p:=Vector2(fposmod(37.59*i*i+98.41*i-y*.15,1600.),y)
			lines.append(p)
			lines.append(p+Vector2(2.4,-11.-speed*.009))
		draw_multiline(lines,Color("bbd7e0",.103 if elapsed<4.23 or elapsed>=60. else .058),1.13,true)

func _words(body:String,r:Rect2,px:int,tint:Color,face:Font)->void:
	var center:=r.get_center().y+(face.get_ascent(px)-face.get_descent(px))*.5
	var origin:=Vector2(r.position.x,roundf(center))
	draw_string(face,origin+Vector2(2,3),body,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,Color("02070a",tint.a))
	draw_string(face,origin,body,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,tint)

func _draw()->void:
	if not visible: return
	_weather()
	_overlay()
	draw_rect(Rect2(0,0,1600,100),Color("060c0f"))
	draw_rect(Rect2(0,760,1600,140),Color("060c0f"))
	var enter:=smoothstep(0.,.44,elapsed)
	var dark:=1.-enter+smoothstep(DURATION-.55,DURATION,elapsed)
	if dark>0.: draw_rect(Rect2(0,0,1600,900),Color(Color.BLACK,dark))
	if _caption>=0:
		var cue:Array=CUES[_caption]
		var opacity:=1. if quiet else minf(smoothstep(0.,.07,elapsed-cue[0]),smoothstep(0.,.09,cue[1]-elapsed))
		var rows:=str(cue[2]).split("\n")
		var line_height:=63 if rows.size()>1 else 110
		for n in rows.size():
			_words(rows[n],Rect2(50,830-line_height*rows.size()*.5+n*line_height,1500,line_height),43 if large else 34,Color(Color.WHITE if deep else Color("eee9db"),opacity),T.story())
	if preview or (elapsed>_hint_time and not paused): return
	for j in 2:
		var title:String=("继续" if paused else "暂停") if j==0 else "跳过"
		if keys: title=("空格  " if j==0 else "Esc  ")+title
		var r:Rect2=HOLD if j==0 else SKIP
		_words(title,r,31 if large else 24,Color.WHITE if j==_hover or deep else Color("b9c6c4"),T.FONT)
		if j==_hover: draw_rect(Rect2(r.position.x+32,83,r.size.x-64,2),Color.WHITE)
