extends Control
## 《停火那晚》。字幕按实际念白落点，切镜另计。暂停、失焦、跳过都不推进世界。
signal finished
const T=preload("res://ui/theme.gd")
const PANELS=preload("res://art/last_shift.png")
const DRY=preload("res://art/west_lane/dry.png")
const MEMORY=preload("res://art/west_lane/memory.png")
const FAMILY=preload("res://art/west_lane/family.png")
const PHONE=preload("res://art/west_lane/phone.png")
const TRUCK=preload("res://art/west_lane/tanker.png")
const BRASS=preload("res://art/west_lane/brass.png")
const SHIFT=preload("res://art/west_lane/shift.png")
const Paper=preload("res://ui/water_papers.gd")
const RADIO=Paper.RED_THREAD
const DURATION:=49.25
# 先听命令，再从驾驶室看见队伍。旧照里端饭的手，回到押运单上按了印。
const CUTS:=[0.,3.25,5.55,8.,10.65,12.5,14.55,20.1,23.1,27.25,30.75,34.85,38.45,40.85,43.35,DURATION]
const SHOTS:=[17,5,18,0,19,2,3,4,6,7,9,10,12,15,16]
const CUES:=[
	[.24,3.04,"港务台　即刻停火。"],
	[3.28,7.73,"七号水车，西巷不许停车。"],
	[8.18,10.55,"一车水，一滴不剩，全送进了上城。"],
	[12.97,16.36,"我妈在楼下开了间杂货铺。"],
	[16.62,20.03,"她给下夜班的做早饭，我管收钱。"],
	[20.08,22.97,"阿莫斯还欠着一顿呢。"],
	[23.25,27.09,"后来他开水车，我给他押车。"],
	[27.46,30.69,"最后一趟的工钱，刚够换这只手。"],
	[31.11,36.19,"昨晚我托阿莫斯找个能坐着干的活。"],
	[36.43,39.78,"我跟他说，再找不着就得卖房了。"],
	[40.51,44.28,"我还在等，等我妈拿钥匙开门。"],
	[45.57,48.58,"说吧，阿莫斯。找着什么活了？"]
]
const UMBRA:=Color("071316")
const WARM:=Color("ffc170")
const DAWN:=Color("80c9ce")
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
var _camera:=Vector2.ZERO
var _zoom:=1.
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
	_hint_time=3.
	mouse_default_cursor_shape=CURSOR_ARROW
	show()
	set_process_input(not preview)
	if not preview:
		if doorway: doorway.start_film()
		_delay=AudioServer.get_output_latency()
		_sound.stream=load("res://art/west_lane/truce_foley.wav")
		_voice.stream=load("res://art/west_lane/truce_en.wav")
		for track in [_sound,_voice]:
			track.stream_paused=false
			track.play()
	seek_picture(0.)

func seek_picture(t:float)->void:
	elapsed=clampf(t,0.,DURATION)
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
		_hint_time=elapsed+2.4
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

func _stage(at:=Vector2.ZERO,angle:=0.,factor:=Vector2.ONE)->void:
	draw_set_transform(_camera+at*_zoom,angle,factor*_zoom)

func _plate(texture:Texture2D,frame:int,center:Vector2,scale_px:float)->void:
	var old:=texture==PANELS
	var width:=836 if old else texture.get_width()
	var height:=470 if old else texture.get_height()/2
	var base:=Vector2(width*(frame%2) if old else 0,471*(frame/2) if old else height*frame)
	_zoom=scale_px
	_camera=Vector2(800,430)-center*_zoom
	_stage()
	draw_texture_rect_region(texture,Rect2(0,0,width,height),Rect2(base,Vector2(width,height)))

func _box(x:float,y:float,w:float,h:float,color:Color)->void:
	draw_rect(Rect2(roundf(x),roundf(y),w,h),color)

func _glow(x:float,y:float,w:float,h:float,col:Color)->void:
	draw_texture_rect(_lamp,Rect2(x-w*.5,y-h*.5,w,h),false,col)

func _rain(n:int,speed:float,alpha:float,width:=836.,height:=470.)->void:
	if quiet: return
	var lines:=PackedVector2Array()
	for i in n:
		var y:=fposmod(i*71.37+(speed+(i%8)*29)*_t,height+40.)-20
		var x:=fposmod(127.223*i+.371*i*i-y*.21,width+40.)-20
		var p:=Vector2(x,y)
		lines.append(p)
		lines.append(p+Vector2(2,-8-i%6)*speed/365.)
	draw_multiline(lines,Color(.73,.85,.94,alpha),.79,true)

func _pools(y:float,width:=836.)->void:
	for n in 84:
		var p:=Vector2(fposmod(81.241*n,width),y+fposmod(n*11.01,42.))
		var f:=fposmod(_t*1.5+n*.361,1.)
		_stage(p,0,Vector2(1,.15))
		draw_arc(Vector2.ZERO,9.*f,0,TAU,12,Color(DAWN,.32*(1.-f)),1.4)
	_stage()

func _dust()->void:
	for i in 74:
		var x:=fposmod(173.1*i+_t*(3+i%7),1390.)+6.
		var y:=fposmod(39.6*i-_t*4.1,525.)
		draw_circle(Vector2(x,y),.82,Color("ffead2",.17+.15*sin(_t*2.+i)))

func _quay(u:float)->void:
	_plate(PANELS,0,Vector2(432.-u*39.,254.+u*12.),2.09+.12*u)
	_rain(216,306.,.16)
	_pools(350.)
	for j in 20:
		_glow(50+39*j,298+j%11,20,2,Color(WARM,.23+.12*sin(_t*2.+j)))
	# 轮心按原画测量。轮轴跟路走，车身被路面接缝顶起，水花在接地处散开。
	var x:=256.+(4.1-_t)*236.
	var y:=388.
	var scale_px:=.15
	var bounce:=-.52*sin(16.*_t)-1.15*exp(-pow((_t-3.82)/.13,2))
	_glow(x+162,y,441,24,Color(Color.BLACK,.98))
	_glow(x-73,y+1,205,10,Color(WARM,.84))
	_glow(x+316,y,42,7,Color("cb4929",.71))
	_stage(Vector2(x,y+bounce),0,Vector2.ONE*scale_px)
	draw_texture(TRUCK,Vector2(0,-724),Color("ccd6da"))
	for axle:Vector2 in [Vector2(406,589),Vector2(1497,589),Vector2(1827,589)]:
		var hub:=Vector2(x,y-20.3)+Vector2(axle.x*scale_px,0.)
		_stage(hub,-236.*_t/20.3,Vector2.ONE*scale_px)
		var pts:=PackedVector2Array()
		var uv:=PackedVector2Array()
		for j in 28:
			var p:=Vector2.from_angle(TAU*j/28.)*119.
			pts.append(p)
			uv.append((p+axle)/TRUCK.get_size())
		draw_polygon(pts,PackedColorArray([Color("ccd6da")]),uv,TRUCK)
		_stage(Vector2(hub.x,y))
		_glow(14,-3,63,12,Color(DAWN,.4))
		for j in 21:
			var f:=fposmod(j*.213+_t*4.2,1.)
			draw_circle(Vector2(4+46*f,-sin(f*PI)*(1+j%9)),.87,Color(DAWN,.6*(1.-f)))
	_stage()
	_glow(x+12,y-43+bounce,94,49,Color(WARM,.88))
	_glow(x-44,y-28,178,30,Color(WARM,.29))
	_glow(x+317,y-39,29,23,Color("fe4c20",.61))
	_rain(75,586.,.26)

func _armistice(u:float)->void:
	# 两格原画的接缝在第 525 行，近景保留号筒边缘的积水和对岸断掉的渡槽。
	_zoom=1.47-.18*u
	_camera=Vector2(800,430)-Vector2(803.-u*103.,230.+u*32.)*_zoom
	_stage()
	draw_texture_rect_region(RADIO,Rect2(0,0,1402,524),Rect2(0,0,1402,524))
	_glow(179,369,55,77,Color(WARM,.28+.13*sin(_t*6.)))
	_pools(450.,1402)
	for drip:Vector2 in [Vector2(960,336),Vector2(918,328),Vector2(886,319),Vector2(1065,358)]:
		var f:=fposmod(_t+drip.x*.31,.93)
		var at:=drip+Vector2(-2.*f,1190.*pow(maxf(f-.34,0.),2.))
		draw_line(at,at-Vector2(0,2+maxf(0.,f-.34)*30.),Color("dae4e2",.68),1.44,true)
	_rain(86,482.,.22,1402.,520.)

func _queue(close:bool,u:float)->void:
	_zoom=2.73+.4*u if close else 1.31+.11*u
	var pos:=Vector2(850.-u*18.,426.+u*24.) if close else Vector2(647.+85.*u,261.-u*19.)
	_camera=Vector2(800,430)-pos*_zoom
	_stage()
	draw_texture_rect_region(RADIO,Rect2(0,0,1402,596),Rect2(0,526,1402,596))
	Paper.circles(self)
	_glow(334,80,231,170,Color(WARM,.19+.06*sin(7.*_t)))
	_glow(470.+u*690.,244.,611,480,Color(WARM,.18*sin(PI*u)))
	_rain(78,536.,.17,1402,590)
	if not close:
		_glass(86.,38.,1176.,487.)

func _door(u:float)->void:
	_plate(DRY,1,Vector2(813.-u*113.,318.-u*38.),1.54-.32*u)
	_glow(903,103,260,168,Color(WARM,.23+.08*sin(_t*4.)))
	_pools(467,1402)
	for i in 11:
		var q:=fposmod(i*.277+_t*.8,1.)
		var x:=340.+i*74.
		var y:=119.-.103*(x-340.)
		draw_line(Vector2(x,y+q*q*470.),Vector2(x,y+q*q*470.+q*11.),Color(DAWN,.47),1.)
	_rain(218,453.,.21,1402,561)

func _cab()->void:
	var t:=_t
	# 窗框以外的路灯逐根掠过，玻璃上的雨珠缓慢积聚下滑。
	for n in 93:
		var x:=262+int(fposmod(81.93*n,129.))
		var y:=79+int(fposmod(34.27*n+t*(12.+n%7*2.),244.))
		_box(x,y,1,3+n%7,Color(DAWN,.31))
		_box(x,y-1,2,1,Color("c9e8eb",.42))
	for j in 3:
		var x:float=fposmod(t*197.+j*210.,630.)-180.
		if x>=265 and x<412:
			_box(x,88,4,253,Color(UMBRA,.66))
			_box(x-16,92,20,4,WARM)
			_glow(x-14,97,102,79,Color(WARM,.7))
		var light:=smoothstep(155.,336.,x)*(1.-smoothstep(340.,444.,x))
		if light>.01:
			_glow(475,183,471,420,Color(WARM,.18*light))
			_box(477+13*light,113,3,20,Color(WARM,.77*light))
			_box(466+13*light,123,2,16,Color(WARM,.48*light))
	# 一次往复，刮片以窗角为轴。
	var f:=clampf((t-1.5)/1.8,0.,1.)
	var pivot:=Vector2(191,340)
	var arm:=Vector2.from_angle(-.04-1.32*pow(sin(f*PI),1.2))
	draw_line(pivot,pivot+arm*144.,UMBRA,4.)
	draw_line(pivot+arm*109.,pivot+arm*209.,Color("101c22"),6.)
	draw_circle(pivot,7,UMBRA)
	_glow(100,435,241,202,Color("fd8535",.12+.03*sin(t*3.)))

func _glass(x:float,y:float,w:float,h:float)->void:
	for n in 63:
		var s:=_t*(.12+.045*(n%7))
		var q:=fposmod(n*.1865+s,1.)
		var at:=Vector2(x+fposmod(62.31*n,w)+.72*sin(q*27.),y+h*(.1*q+.9*q*q))
		draw_line(at,at-Vector2(0,5.+q*16.),Color("c9dfdf",.13),1.18,true)
		draw_circle(at,1.5,Color("203638",.65))
		draw_circle(at-Vector2(.3,1),.91,Color("eefcff",.6))

func _hand(close:bool,u:float)->void:
	if close: _plate(PANELS,2,Vector2(317+u*8,241.-u*34),2.76-.17*u)
	else: _plate(PANELS,2,Vector2(425.-u*18,189.-u*6.),2.25+.19*u)
	_dust()
	_glow(285.+52.*u,203,158,99,Color(DAWN,.28*sin(PI*u)))
	if close or _t<.88: return
	var fall:=clampf((_t-.88)/.47,0.,1.)
	var h:=231.*(1.-fall*fall)
	for hit:Vector3 in [Vector3(1.35,.23,16.),Vector3(1.58,.10,3.)]:
		if _t>=hit.x and _t<hit.x+hit.y:
			var f:=(_t-hit.x)/hit.y
			h=hit.z*4.*f*(1.-f)
	var x:=158.+117.*fall+18.*smoothstep(1.35,1.7,_t)
	var angle:=lerpf(-2.4,-.37,fall)+.16*smoothstep(1.35,1.69,_t)
	for shadow in [true,false]:
		var p:=Vector2(x+3.+h*.19,134.+.14*h) if shadow else Vector2(x,130.-h)
		_stage(p,angle,Vector2(1.,.61))
		var tint:=Color("030707",.74*(1.-h/262.)) if shadow else Color("c3ac91")
		draw_texture_rect(BRASS,Rect2(-59,-29.5,118,59),false,tint)
	_stage()
	_glow(x-28,128,102,38,Color(WARM,.16))

# 各帧用鞋底与胯部对齐。每半步约 0.59 秒，灯影和地面湿痕跟着站脚走。
const POSES:=[
	Rect2(0,89,306,558),Rect2(308,86,206,566),Rect2(565,75,206,577),Rect2(792,74,267,573),
	Rect2(0,806,326,575),Rect2(306,804,206,571),Rect2(564,795,198,576),Rect2(766,798,320,577)]
const PIVOTS:=[127.,95.,112.,120.,135.,98.,111.,127.]

func _passer(x:float,y:float,h:float,phase:float,tint:Color)->void:
	var pose:=floori(phase*8.)%8
	var r:Rect2=POSES[pose]
	var foot:=Vector2(x,y)
	var step:=h/564.
	var body:=Rect2(-PIVOTS[pose]*step,-h,r.size.x*step,h)
	var lit:=exp(-pow((x-515.)/83.,2.))
	_glow(x,y+2,h*.93,8,Color(Color.BLACK,.85))
	# 上排、下排宽步时，邻帧的鞋毗邻，把中间帧的下角裁在两只脚之间。
	var edge:=PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)])
	if pose==5: edge=PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(.22,1),Vector2(0,.72)])
	if pose==1: edge=PackedVector2Array([Vector2(.1,0),Vector2(1,0),Vector2(1,1),Vector2(.03,1),Vector2(.03,.84),Vector2(0,.67)])
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for v in edge:
		points.append(body.position+body.size*v)
		uv.append((r.position+r.size*v)/SHIFT.get_size())
	_stage(foot,0,Vector2(1,-.36))
	draw_polygon(points,PackedColorArray([Color("354956",.43)]),uv,SHIFT)
	_stage(foot)
	draw_polygon(points,PackedColorArray([tint.lerp(Color("ffdead"),lit*.59)]),uv,SHIFT)
	_stage()

func _lane(u:float)->void:
	_plate(PANELS,3,Vector2(395+u*49,266.-u*17),2.13-.12*u)
	_pools(391.)
	_glow(124,107,146,187,Color(WARM,.34))
	_glow(512,121,117,110,Color(WARM,.16))
	_passer(124.+_t*74.,400.,111.,_t*.81+.45,Color("a7b7b9"))
	_rain(137,322.,.13*(1.-u))

func _message(u:float)->void:
	var lit:=smoothstep(1.13,1.32,_t)
	var tremor:=0.
	for at in [1.15,1.62]:
		if _t>=at and _t<at+.29: tremor=sin((_t-at)*135.)*1.34
	_plate(PHONE,0,Vector2(655-83*u+tremor,281),1.31+.24*u)
	if lit<=0.: return
	var screen:=PackedVector2Array([Vector2(232,167),Vector2(764,175),Vector2(781,395),Vector2(196,392)])
	draw_colored_polygon(screen,Color("2e4e52",lit*.92))
	_glow(477,299,880,445,Color(DAWN,.24*lit))
	_glow(1003,356,481,170,Color(DAWN,.08*lit))
	# 屏亮只报署名，信的内容留到玩家在床边亲自取阅。
	_words("07:00",Rect2(245,186,480,61),31,Color("dce1d5",lit*.85),T.FONT)
	_words("阿莫斯",Rect2(245,245,480,90),50,Color("fbefce",lit),T.story())

func _scene(i:int,u:float)->void:
	match i:
		0:
			_t+=2.72
			_quay(u)
		17: _armistice(u)
		18,19: _queue(i==19,u)
		2: _door(u)
		3,4:
			if i==3: _plate(FAMILY,0,Vector2(691.-40.*u,279.-24.*u),1.24+.16*u)
			else: _plate(FAMILY,0,Vector2(886+34*u,266),1.82+.08*u)
			_dust()
			_glow(851,111,379,250,Color(WARM,.19+.1*u))
		5:
			_t+=.81
			var bump:=sin(12.*_t)*.8+.45*sin(24.*_t)
			_plate(PANELS,1,Vector2(449.+u*29,222+bump),2.15+.23*u)
			_cab()
		6:
			_plate(MEMORY,0,Vector2(671.-u*46.,249),1.43+.31*u)
			_glass(495,97,245,204)
			_glow(708,174,164,151,Color(WARM,.39-.25*u))
		7: _hand(true,u)
		9: _hand(false,u)
		10:
			_plate(PHONE,1,Vector2(759.-u*56.,276.),1.47-.23*u)
			_glass(55,29,381,471)
			_glow(696,202,164,111,Color(WARM,.16*u))
		12:
			_t+=2.21
			_lane(u)
		15:
			_plate(MEMORY,1,Vector2(695.+u*107.,280.-u*23.),1.234+.31*u)
			_glass(136,99,388,375)
			_glow(385.,232,633,602,Color("c6dddb",.11*u))
		16: _message(u)

func _words(body:String,r:Rect2,px:int,tint:Color,face:Font)->void:
	var center:=r.get_center().y+(face.get_ascent(px)-face.get_descent(px))*.5
	var origin:=Vector2(r.position.x,roundf(center))
	draw_string(face,origin+Vector2(2,3),body,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,Color("02070a",tint.a))
	draw_string(face,origin,body,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,tint)

func _draw()->void:
	if not visible: return
	var i:=0
	while i<CUTS.size()-2 and elapsed>=CUTS[i+1]: i+=1
	# 窗边留一个完整的停顿，念白从窗边延续到手机响前。
	var end:float=CUTS[i+1]
	var start:float=CUTS[i]
	_t=(end-start)*.66 if quiet else elapsed-start
	var u:=smoothstep(0.,end-start,_t)
	_scene(SHOTS[i],u)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,0,1600,100),Color("060c0f"))
	draw_rect(Rect2(0,760,1600,140),Color("060c0f"))
	# 标题下方的雨景仍是活的；无标题的独立影片从黑场入。
	var enter:=smoothstep(0.,.24,elapsed)
	self_modulate.a=1. if preview or quiet else enter
	var dark:=(1.-enter if preview else 0.)+smoothstep(DURATION-.71,DURATION,elapsed)
	if dark>0.: draw_rect(Rect2(0,0,1600,900),Color(Color.BLACK,dark))
	if i<2 or i==9 or i==10:
		var period:="海峡战争　停火当晚" if i<2 else "六年后　下城西巷"
		var from:float=0. if i<2 else CUTS[9]
		var until:float=CUTS[2] if i<2 else CUTS[11]
		var alpha:=1. if quiet else smoothstep(0.,.34,elapsed-from)*smoothstep(0.,.35,until-elapsed)
		draw_string(T.story(),Vector2(60,64),period,HORIZONTAL_ALIGNMENT_LEFT,-1,36 if large else 27,Color("deded2",alpha))
	if _caption>=0:
		var cue:Array=CUES[_caption]
		var opacity:=1. if quiet else minf(smoothstep(0.,.13,elapsed-cue[0]),smoothstep(0.,.17,cue[1]-elapsed))
		_words(cue[2],Rect2(76,777,1448,106),46 if large else 35,Color(Color.WHITE if deep else Color("eee9db"),opacity),T.story())
	if preview or (elapsed>_hint_time and not paused and _hover<0 and not deep): return
	for j in 2:
		var title:String=("继续" if paused else "暂停") if j==0 else "跳过"
		if keys: title=("空格  " if j==0 else "Esc  ")+title
		var r:Rect2=HOLD if j==0 else SKIP
		_words(title,r,31 if large else 24,Color.WHITE if j==_hover or deep else Color("b9c6c4"),T.FONT)
		if j==_hover: _box(r.position.x+32,83,r.size.x-64,2,Color.WHITE)
