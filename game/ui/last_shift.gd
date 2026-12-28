extends Control
## 《没停的那一趟》。只用片头时钟，不从会话抽随机数，不碰经营或物品。
signal finished
const T=preload("res://ui/theme.gd")
const PANELS=preload("res://art/last_shift.png")
const DURATION:=24.
const FRAME:=Vector2(836,470)
const CUES:=[
	"下城断水那年，我跟阿莫斯接了趟活。",
	"他开车，我扛枪。押的是一车净水。",
	"车从我家门口开过去，没停。",
	"上城的厂子把水全包了。",
	"最后一趟的工钱，刚够换这只手。",
	"干了半辈子，就剩西巷这间老屋。",
	"我守着这把钥匙坐了一夜，没舍得卖。",
	"天快亮了。下夜班的又从窗下走过。"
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

func _ready()->void:
	size=Vector2(1600,900)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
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
	show()
	set_process_input(not preview)
	if not preview:
		_sound.stream=load("res://art/last_shift.wav")
		_sound.play()
	seek_picture(0.)

func seek_picture(t:float)->void:
	elapsed=clampf(t,0.,DURATION)
	var line:=mini(7,floori(elapsed/3.))
	if _caption!=line:
		_caption=line
		accessibility_name=CUES[line]
	queue_redraw()

func advance(delta:float)->void:
	if not visible or paused or background: return
	seek_picture(elapsed+delta)
	if elapsed>=DURATION: finish()

func finish()->void:
	if not visible: return
	set_process_input(false)
	_sound.stop()
	_sound.stream=null
	hide()
	finished.emit()

func suspend(lost:bool)->void:
	background=lost
	_press=-1
	_sound.stream_paused=lost or paused
	queue_redraw()

func _action(id:int)->void:
	if id==1: finish()
	elif id==0:
		paused=not paused
		_sound.stream_paused=paused
		queue_redraw()

func _input(event:InputEvent)->void:
	if not visible: return
	get_viewport().set_input_as_handled()
	if background: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: _action(1)
			KEY_SPACE: _action(0)
	if event is InputEventMouse:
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

var _camera:=Vector2.ZERO
const ZOOM:=2.

func _stage(at:=Vector2.ZERO,angle:=0.,factor:=Vector2.ONE)->void:
	draw_set_transform(_camera+at*ZOOM,angle,factor*ZOOM)

func _box(x:float,y:float,w:float,h:float,color:Color)->void:
	draw_rect(Rect2(roundf(x),roundf(y),w,h),color)

func _glow(x:float,y:float,w:float,h:float,col:Color)->void:
	draw_texture_rect(_lamp,Rect2(x-w*.5,y-h*.5,w,h),false,col)

func _drops(t:float,n:int,speed:float,alpha:float)->void:
	var lines:=PackedVector2Array()
	for i in n:
		var y:=fposmod(i*71.37+(speed+(i%8)*29)*t,510.)-20
		var x:=fposmod(127.223*i+.371*i*i-y*.21,876.)-20
		var p:=Vector2(roundf(x),roundf(y))
		lines.append(p)
		lines.append(p+Vector2(2,-9-i%6))
	draw_multiline(lines,Color(.7,.84,.91,alpha),1.)

func _pools(t:float,y:float)->void:
	for n in 90:
		var p:=Vector2(fposmod(81.241*n,836.),y+fposmod(n*11.01,40.))
		var f:=fposmod(t*1.5+n*.361,1.)
		draw_line(p-Vector2(7*f,0),p+Vector2(7*f,0),Color(DAWN,.28*(1.-f)))

# 有载车身走在两组轮轴上，路面的倒影和被前灯扫过的栏杆随轮胎接地点移动。
func _lorry(x:float,y:float,t:float)->void:
	var steel:=Color("294146")
	var rubber:=Color("071014")
	var red:=Color("71382a")
	var dim:=Color("17292e")
	var bounce:=roundf(sin(t*15.)*.74+sin(t*5.7)*.38)
	_stage(Vector2(roundf(x),y))
	_glow(105,-1,280,18,Color(Color.BLACK,.93))
	_glow(-58,1,179,9,Color(WARM,.85))
	draw_colored_polygon(PackedVector2Array([Vector2(2,-24),Vector2(-155,-18),Vector2(-178,3),Vector2(2,-12)]),Color(WARM,.13))
	for at in [26,75,160,193]:
		var center:=Vector2(at,-14)
		draw_circle(center,15,rubber)
		draw_circle(center,9,steel)
		draw_circle(center,7,dim)
		draw_circle(center,4,Color("506064"))
		for bolt in 5:
			var b:=center+Vector2(5,0).rotated(bolt*TAU/5.-t*14.)
			_box(b.x,b.y,2,2,Color("839392"))
		_glow(at+9,-2,47,11,Color(DAWN,.33))
		for j in 13:
			var f:=fposmod(j*.13+t*4.2,1.)
			_box(at+11+26*f,-2-sin(f*PI)*(1+j%8),2,1,Color(DAWN,.6*(1.-f)))
	_stage(Vector2(roundf(x),y+bounce))
	_box(4,-39,211,12,rubber)
	_box(62,-31,151,5,steel)
	_box(72,-76,136,35,Color("536669"))
	for cap in [72,208]:
		draw_circle(Vector2(cap,-58),17,Color("46595b"))
	_box(72,-74,136,33,Color("354d51"))
	_box(72,-73,136,3,Color("a1b0a8"))
	_box(72,-68,136,3,Color("667c7b"))
	_box(72,-56,136,14,dim)
	_box(72,-56,136,4,Color("537b85"))
	_box(72,-44,136,3,UMBRA)
	for col in [78,104,176,201]:
		_box(col,-76,4,36,UMBRA)
		_box(col,-75,1,23,Color("8d8f78"))
	_box(123,-80,22,5,steel)
	_box(120,-81,28,2,UMBRA)
	for rail in [0,6,12,18,24,30]: _box(191,-78+rail,12,1,rubber)
	for rail in [191,203]: _box(rail,-80,2,40,rubber)
	_box(13,-68,42,33,red)
	_box(9,-64,8,22,red)
	_box(3,-51,13,30,red)
	_box(7,-42,48,13,Color("492824"))
	_box(8,-65,48,2,Color("cf8c62"))
	_box(13,-62,19,15,Color("102327"))
	_box(14,-62,16,3,Color("4e6260"))
	_box(35,-62,13,15,dim)
	_box(36,-48,9,1,WARM)
	_box(15,-70,38,3,dim)
	_box(0,-28,10,9,steel)
	_box(0,-25,6,4,Color("ffecd1"))
	_box(58,-73,4,34,UMBRA)
	_box(212,-35,5,6,Color("f47b44"))
	_glow(0,-23,40,24,Color(WARM,.87))
	_glow(217,-33,20,14,Color("fd5a3999"))
	for n in 12:
		var f:=fposmod(t*1.15+n*.08333,1.)
		_glow(60+115*f,-74-21*f+6*sin(n*7.),16+62*f,9+27*f,Color("91afb6",.2*(1.-f)))

func _harbor(t:float)->void:
	_drops(t,225,311.,.17)
	_pools(t,356.)
	for j in 30:
		_box(90+17*j,296+j%11,2+j%5,1,Color(WARM,.22+.14*sin(t*3.+j)))
	_lorry(954.-t*209.,385.,t)
	_stage(Vector2.ZERO)
	# 飞掠镜头前的桥柱，遮挡只持续几帧。
	if not quiet:
		var post:=roundf(-72.+t*166.)
		_box(post,0,16,452,UMBRA)
		_box(post+14,0,2,439,Color("243b3f"))
		_box(post-6,303,27,149,UMBRA)
	_drops(t,89,538.,.34)

func _cab(t:float)->void:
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
	var f:=clampf((t-1.55)/1.68,0.,1.)
	var pivot:=Vector2(193,343)
	var arm:=Vector2.from_angle(-.04-1.32*pow(sin(f*PI),1.2))
	draw_line(pivot,pivot+arm*144.,UMBRA,4.)
	draw_line(pivot+arm*109.,pivot+arm*209.,Color("101c22"),6.)
	draw_circle(pivot,7,UMBRA)
	_glow(100,435,241,202,Color("fd8535",.12+.03*sin(t*3.)))

func _key(t:float)->void:
	# 固定落点，抛物线落下，两次反弹；钥匙只绕重心旋转。
	if t<1.73: return
	var fall:=clampf((t-1.73)/.52,0.,1.)
	var h:=277.*(1.-fall*fall)
	if t>=2.25 and t<2.48:
		var f:float=(t-2.25)/.23
		h=62.*f*(1.-f)
	elif t>=2.48 and t<2.59:
		var f:float=(t-2.48)/.11
		h=14.*f*(1.-f)
	var x:=111.+133.*fall+23.*clampf((t-2.25)/.39,0.,1.)
	var angle:=lerpf(-4.7,-.46,fall)+.5*clampf((t-2.25)/.37,0.,1.)
	var y:=141.-h
	for shadow in [true,false]:
		_stage(Vector2(x+6.,149.+.18*h) if shadow else Vector2(x,y),angle,Vector2(1.,.65))
		var brass:=Color(Color.BLACK,.58) if shadow else Color("b47a41")
		var rim:=brass if shadow else Color("f3c885")
		var edge:=brass if shadow else Color("442d25")
		_box(-12,-5,80,15,edge)
		_box(-8,-5,75,11,brass)
		_box(60,5,8,13,brass)
		_box(47,5,8,9,brass)
		_box(35,5,6,15,brass)
		_box(-12,-5,80,2,rim)
		_box(-9,1,74,2,edge)
		draw_arc(Vector2(-31,3),20,0,TAU,19,edge,10.)
		draw_arc(Vector2(-31,0),20,0,TAU,19,brass,8.)
		draw_arc(Vector2(-31,0),23,3.3,6.,13,rim,2.)
		_box(-9,-11,7,23,brass)
		_box(-7,-10,2,16,rim)
	_stage(Vector2.ZERO)

func _desk(t:float)->void:
	for n in 60:
		var x:=fposmod(173.1*n+t*(3+n%7),802.)+12
		var y:=fposmod(39.6*n-t*4.1,395.)
		_box(x,y,1+n%2,1,Color("ffead2",.27+.23*sin(t*2.+n)))
	_key(t)
	var beam:=exp(-pow((t-3.77)/.67,2.))
	_glow(700.-153.*t,206,477,357,Color(DAWN,.19*beam))
	for j in 4:
		var x:=fposmod(j*211.+t*49.,995.)-180.
		draw_line(Vector2(x,0),Vector2(x+251,470),Color("021016",.071),62.)

func _worker(x:float,y:float,scale_px:float,t:float,coat:Color)->void:
	# 前后腿交替承重，落地一侧的鞋尖以与身体等速的速度向后移动。
	var phase:=fposmod(t,1.)
	var rise:=-absf(sin(phase*TAU))*2.
	var hip:=Vector2(0,-40+rise)
	var shoulder:=Vector2(3,-67+rise)
	var hat:=Vector2(9,-80+rise)
	_stage(Vector2(roundf(x),y),0,Vector2.ONE*scale_px)
	_glow(0,3,71,7,Color(Color.BLACK,.96))
	for j in 2:
		var p:=fposmod(phase+.5*j,1.)
		var sole:=Vector2(15.-60.*p if p<.5 else -15.+30.*smoothstep(.5,1.,p),-3.-(sin((p-.5)*TAU)*8. if p>.5 else 0.))
		var span:=sole-hip
		var knee:Vector2=hip+span*.5+Vector2(span.y,-span.x).normalized()*sqrt(maxf(1.,20.*20.-.25*span.length_squared()))
		var leg:=UMBRA if j else Color("213237")
		draw_line(hip,knee,leg,11)
		draw_line(knee,sole,leg,8)
		draw_line(sole-Vector2(4,0),sole+Vector2(8,0),UMBRA,5)
		_box(sole.x-3,sole.y-6,6,1,Color("37494b"))
		draw_circle(knee,5,leg)
		draw_line(knee+Vector2(4,1),sole+Vector2(3,-4),Color("304144"),1)
	var trim:=Color("56676a")
	draw_line(hip+Vector2(0,5),shoulder,coat,23)
	draw_circle(shoulder,11,coat)
	draw_line(shoulder+Vector2(-9,-5),hip+Vector2(-12,4),trim,1.3)
	draw_line(hip+Vector2(-12,2),hip+Vector2(10,3),UMBRA,3.)
	draw_line(shoulder+Vector2(10,3),hip+Vector2(10,-3),Color("594336"),2.)
	draw_line(shoulder,hat,UMBRA,12)
	draw_circle(hat,8,UMBRA)
	_box(hat.x+3,hat.y-2,5,9,Color("443730"))
	_box(hat.x+8,hat.y,2,3,Color("896a46"))
	_box(hat.x-9,hat.y-5,21,4,UMBRA)
	_box(hat.x-6,hat.y-8,11,1,trim)
	_box(hat.x-6,hat.y-5,16,1,Color("7b6b4b"))
	_box(hat.x-15,hat.y+6,16,4,Color("433d34"))
	var elbow:=shoulder+Vector2(-4+4*cos(phase*TAU),16)
	var fist:=elbow+Vector2(4+6*cos(phase*TAU),13)
	draw_line(shoulder,elbow,UMBRA,9)
	draw_line(elbow,fist,UMBRA,8)
	draw_line(shoulder+Vector2(-4,-2),elbow+Vector2(-4,0),trim,1.5)
	draw_circle(elbow,4,UMBRA)
	_box(fist.x-3,fist.y-3,6,6,Color("4e4435"))
	draw_arc(fist+Vector2(0,5),5,PI,TAU,6,UMBRA,2.)
	_box(fist.x-10,fist.y+4,20,13,UMBRA)
	_box(fist.x-9,fist.y+5,18,10,Color("352e27"))
	_box(fist.x-8,fist.y+5,16,1,Color("816248"))
	_box(fist.x-6,fist.y+6,2,9,Color("554939"))
	_box(fist.x+5,fist.y+6,2,9,Color("554939"))
	_stage(Vector2.ZERO)

func _lane(t:float)->void:
	_drops(t,213,234.,.16)
	var flicker:=.8+.15*sin(t*2.) if t<4.1 else .78
	_glow(124,107,146,187,Color(WARM,.37*flicker))
	_glow(512,121,117,110,Color(WARM,.18*flicker))
	_pools(t,355.)
	_worker(245.+t*46.,383.,.86,t*.891,Color("213038"))
	_worker(98.+t*59.,388.,1.06,t*.928,Color("25312f"))
	_worker(52.+t*53.,391.,.99,t*.893+.62,Color("25262a"))
	for n in 10:
		var q:=fposmod(t*.81+n*.338,1.)
		var x:=359.+n*26
		var y:=242.+q*q*163.
		_box(x,y,1,5,Color(DAWN,.4))
	_drops(t,73,529.,.26)

func _words(body:String,r:Rect2,px:int,tint:Color,face:Font)->void:
	var center:=r.get_center().y+(face.get_ascent(px)-face.get_descent(px))*.5
	var origin:=Vector2(r.position.x,roundf(center))
	draw_string(face,origin+Vector2(2,3),body,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,Color("02070a",tint.a))
	draw_string(face,origin,body,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,tint)

func _draw()->void:
	if not visible: return
	var scene:=mini(3,int(elapsed/6.))
	var t:=fposmod(elapsed,6.)
	var stamp:float=t if not quiet else [2.85,0.,4.,3.3][scene]
	var offset:=Vector2.ZERO
	if not quiet:
		match scene:
			0: offset.x=10.-3.*t
			1: offset=Vector2(6.-t,roundf(sin(t*12.)+.42*sin(t*7.)))
			2: offset=Vector2(-11.+3.6*t,0.)
			3: offset.x=-9.+3.*t
	var base:=Vector2(836*(scene%2),471*(scene/2))
	_camera=(size-FRAME*ZOOM)*.5+offset*ZOOM
	_stage()
	draw_texture_rect_region(PANELS,Rect2(Vector2.ZERO,FRAME),Rect2(base,FRAME))
	match scene:
		0: _harbor(stamp)
		1: _cab(stamp)
		2: _desk(stamp)
		3: _lane(stamp)
	draw_set_transform(Vector2.ZERO)
	# 留给字幕和放映控制的两条画外黑边。
	draw_rect(Rect2(0,0,1600,83),Color("050b0df4"))
	draw_rect(Rect2(0,772,1600,128),Color("050b0d"))
	if elapsed<.5 or elapsed>23.35:
		draw_rect(Rect2(0,0,1600,900),Color(Color.BLACK,1.-smoothstep(0.,.5,elapsed)+smoothstep(23.35,24.,elapsed)))
	var age:=fposmod(elapsed,3.)
	var opacity:=1. if quiet else minf(smoothstep(0.,.2,age),smoothstep(0.,.22,3.-age))
	_words(CUES[_caption],Rect2(76,779,1448,104),46 if large else 35,Color(Color.WHITE if deep else Color("eee9db"),opacity),T.story())
	if not preview:
		for i in 2:
			var title:String=("继续" if paused else "暂停") if i==0 else "跳过"
			if keys: title=("空格  " if i==0 else "Esc  ")+title
			var r:Rect2=HOLD if i==0 else SKIP
			r.position.y-=12
			_words(title,r,31 if large else 24,Color.WHITE if i==_hover or deep else Color("b9c6c4"),T.FONT)
			if i==_hover: _box(r.position.x+32,71,r.size.x-64,2,Color.WHITE)
