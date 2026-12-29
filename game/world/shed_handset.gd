extends Node3D
## 同一部电话贯穿放下、拨号和免提。数字出现的帧就是键触底的帧。
const P=preload("res://world/shed_props.gd")
const T=preload("res://ui/theme.gd")
const DIGITS:=[13.05,13.41,13.77,14.57,14.84,15.11,15.38]
const RINGS:=[18.38,20.44,22.50,24.56,26.62,28.68]
const NUMBER:="5730914"
const KEYBOARD:="123×4560789◎"
const REST:=Vector3(.253,1.039,-.061)
const SCREEN:=Vector3(-.030,.0215,.0009)
const RISE:=.026
const PRESS:=.003
var keys:Array[Node3D]=[]
var contact:=Label3D.new()
var digits:=Label3D.new()
var glass:=ShaderMaterial.new()
var finger:=Node3D.new()
var shade:Sprite3D
var pad_light:=StandardMaterial3D.new()
var pressed:=-1
var ring:=0.
var reach:=0.
var grip:=Vector3.ZERO

static func mark(where:Node,word:Label3D,at:Vector3,body:String,size_mm:float,tone:Color)->void:
	word.text=body
	word.font=T.FONT
	word.outline_size=0
	word.font_size=72
	word.pixel_size=size_mm/72000.
	word.modulate=tone
	word.position=at
	word.rotation.x=-PI*.5
	word.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	word.double_sided=false
	where.add_child(word)

static func falloff(parent:Node,at:Vector3,d:Vector2,tint:Color)->Sprite3D:
	var dot:=GradientTexture2D.new()
	dot.gradient=Gradient.new()
	dot.gradient.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color.TRANSPARENT])
	dot.gradient.offsets=PackedFloat32Array([0.,.34,1.])
	dot.width=96
	dot.height=96
	dot.fill=GradientTexture2D.FILL_RADIAL
	dot.fill_from=Vector2(.5,.5)
	dot.fill_to=Vector2(1.,.5)
	var sprite:=Sprite3D.new()
	sprite.texture=dot
	sprite.modulate=tint
	sprite.pixel_size=.001
	sprite.scale=Vector3(d.x/.096,d.y/.096,1.)
	sprite.rotation.x=-PI*.5
	sprite.position=at
	parent.add_child(sprite)
	return sprite

func _init()->void:
	var casing:=P.paint("261b18")
	var metal:=P.paint("6d6354")
	var grip_finish:=P.paint("101213")
	var paint:=P.ink(P.DIAL)
	# 摄影原稿有透视，键盖和护板先按近、远两条边分别量取。
	var pos:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for pt in [Vector2(119,104),Vector2(197,83),Vector2(597,87),Vector2(632,102),Vector2(670,213),Vector2(643,237),Vector2(313,241),Vector2(280,219),Vector2(156,216),Vector2(123,196),Vector2(79,211),Vector2(92,135)]:
		var p:=_surface(pt)
		pos.append(Vector2(p.x,-p.z))
		uv.append(pt/Vector2(1536,1024))
	P.pad(self,Vector3.ZERO,Vector3(.177,.011,.075),.009,.0015,grip_finish)
	var cover:=P.shell(self,pos,.013,.0015,casing,paint,uv)
	cover.rotation.x=-PI*.5
	cover.position.y=.008
	P.span(self,Vector3(-.083,.010,-.032),Vector3(-.107,.010,-.044),.006,.009,grip_finish)
	for i in 4:
		var p:=Vector3(-.093-.005*i,.01,-.037-.0025*i)
		P.span(self,p,p+Vector3(-.002,0,-.001),.009,.009,metal if i==0 else casing)
	P.pad(self,Vector3(.044,.0208,0.),Vector3(.075,.0006,.067),.004,.0002,grip_finish)
	glass.shader=preload("res://art/pickup/phosphor.gdshader")
	P.pad(self,SCREEN-Vector3(0,.001,0),Vector3(.053,.001,.036),.002,.0002,glass)
	mark(self,digits,SCREEN+Vector3(0,.0002,0),"",9.6,Color("102023"))
	mark(self,contact,SCREEN+Vector3(0,.0002,-.005),"MOM",13.6,Color("101f1e"))
	pad_light=P.paint("ffb05e",true)
	P.block(self,Vector3(-.072,.008,.0388),Vector3(.015,.013,.003),grip_finish)
	for i in 3:
		P.block(self,Vector3(-.076+.00395*i,.008,.0404),Vector3(.0016,.007,.001),pad_light)
		P.block(self,Vector3(-.048,.004+.0032*i,.0399),Vector3(.016,.0017,.002),grip_finish)
	P.pad(self,Vector3(.044,.001,.041),Vector3(.014,.014,.005),.001,.0006,metal)
	P.block(self,Vector3(.044,.008,.044),Vector3(.011,.01,.001),casing)
	# 三排四列。右侧竖列由上到下是挂断、零和免提。
	for i in 12:
		var u:=float(i%4)
		var v:=floorf(i/4.)
		var center:=Vector2(429.+u*51.+v*3.5+u*v*1.6,110.+v*39.)
		var tile:=PackedVector2Array()
		var profile:=P.octagon(.013,.015,.0016)
		for q in profile:
			tile.append((center+q*Vector2(2600,-1530))/Vector2(1536,1024))
		var key:=P.shell(self,profile,.004,.0008,metal,paint,tile)
		key.rotation.x=-PI*.5
		key.position=Vector3(.0175+.0173*u,RISE-.004,-.020+.020*v)
		keys.append(key)
		var typeface:=Label3D.new()
		var glyph:=KEYBOARD[i]
		mark(key,typeface,Vector3(0,0,.00418),glyph,8.6,Color("fce2aa") if i not in [3,11] else Color("ff7540" if i==3 else "64f5de"))
		typeface.rotation=Vector3.ZERO
	_index()
	shade=falloff(self,Vector3(0,RISE+.00035,0),Vector2(.055,.040),Color("090703c2"))

func _surface(pt:Vector2)->Vector3:
	var k:=(pt.y-82.)/156.
	return Vector3(((pt.x-104.+k*38.)/(534.+k*74.)-.5)*.184,.021,(k-.5)*.08)

func _index()->void:
	add_child(finger)
	var frame:=P.paint("273037")
	var blued:=P.paint("212727")
	var ivory:=P.paint("776c59")
	var worn:=P.paint("716555")
	var boot:=P.paint("28201d")
	# 指腹处是行程的零点，空心指套在它上面绕两枚销子折转。
	P.oval(finger,Vector3(0,.0048,0),Vector3(.014,.0098,.014),blued)
	var a:=Vector3(.001,.005,0)
	var b:=Vector3(.009,.019,0)
	var c:=Vector3(.033,.033,-.001)
	var d:=Vector3(.059,.037,-.003)
	P.span(finger,a,b,.007,.0085,worn)
	P.span(finger,a+Vector3(.0005,.001,0),b-Vector3(.002,.0035,0),.0077,.0082,frame)
	P.span(finger,b,c,.007,.009,blued)
	P.span(finger,c,d,.009,.011,boot)
	P.span(finger,b+Vector3(-.001,.002,-.001),c+Vector3(-.002,.003,0),.006,.007,ivory)
	for point:Vector3 in [b,c]:
		P.span(finger,point-Vector3(0,0,.009),point+Vector3(0,0,.009),.008,.008,frame)
		for sign_z in [-1.,1.]:
			var near:=point+Vector3(0,0,.0089*sign_z)
			P.span(finger,near,near+Vector3(0,0,.0012*sign_z),.005,.004,worn)
			P.span(finger,near,near+Vector3(0,0,.0015*sign_z),.0026,.0026,blued)
	for i in 4:
		var p:=a.lerp(b,.12+.103*i)
		P.span(finger,p,p+a.direction_to(b)*.0007,.00792,.00792,blued)
	P.oval(finger,d+Vector3(.018,.007,.009),Vector3(.067,.036,.052),boot)
	for k in 2:
		var origin:=d+Vector3(.006*k,.005+.005*k,.018+.016*k)
		var hinge:=origin+Vector3(-.018,-.009,0)
		P.span(finger,origin,hinge,.009,.008,frame)
		P.oval(finger,hinge,Vector3.ONE*.017,frame)
		P.span(finger,hinge-Vector3(0,0,.006),hinge+Vector3(0,0,.009),.004,.004,worn)
		P.span(finger,hinge,hinge+Vector3(.016,-.01,0),.0078,.007,blued)
		P.oval(finger,hinge+Vector3(.016,-.01,0),Vector3.ONE*.014,blued)

func _key(i:int)->Vector3:
	var k:=keys[i].position
	return Vector3(k.x,RISE,k.z)

func number_at(t:float)->String:
	var value:=""
	for i in DIGITS.size():
		if t>=DIGITS[i]: value+=NUMBER[i]
	return value if value.length()<=3 else value.insert(3,"-")

func _touch(t:float)->Vector3:
	var hover:=_key(4)+Vector3(.003,.012,.001)
	var outside:=Vector3(.078,.021+.018*smoothstep(10.67,11.52,t),-.023)
	var aim:=outside.lerp(hover,smoothstep(11.78,12.55,t))
	pressed=-1
	if t<12.55: return aim
	var last:=12.75
	aim=hover
	for i in DIGITS.size():
		var at:float=DIGITS[i]
		var k:=KEYBOARD.find(NUMBER[i])
		var next:=_key(k)
		if t>at+.062:
			aim=next
			last=at+.062
			continue
		if t>=at-.038:
			var amount:=smoothstep(at-.038,at,t)*(1.-smoothstep(at+.028,at+.062,t))
			keys[k].position.y-=PRESS*amount
			pressed=k
			return next-Vector3.UP*amount*PRESS
		var f:=smoothstep(last,at-.038,t)
		return aim.lerp(next,f)+Vector3.UP*.014*sin(f*PI)
	var away:=Vector3(.082,.047,-.035)
	if t<16.79: return aim.lerp(away,smoothstep(last,16.25,t))
	var speaker:=_key(11)
	var give:=smoothstep(18.08,18.16,t)*(1.-smoothstep(18.24,18.36,t))
	keys[11].position.y-=PRESS*give
	if give>0.: pressed=11
	if t<=18.36:
		return away.lerp(speaker,smoothstep(17.07,18.08,t))-Vector3.UP*PRESS*give
	var hold:=_key(3)+Vector3(.003,.004,-.002)
	aim=speaker.lerp(away,smoothstep(18.36,19.29,t))
	return aim.lerp(hold,smoothstep(21.67,22.89,t)*(1.-smoothstep(23.71,24.44,t)))

func pose(t:float,quiet:bool)->void:
	visible=t>=10.18
	if not visible:
		finger.visible=false
		reach=0.
		return
	var set_down:=smoothstep(10.18,11.55,t)
	position=REST+Vector3(.385,.118,-.114)*(1.-set_down)
	position.y+=.071*sin(PI*set_down)
	rotation=Vector3(.14*(1.-set_down),-.17-.43*(1.-set_down),-.11*(1.-set_down))
	var live:=1.-smoothstep(52.81,52.98,t)
	var name_up:=t>=16.4
	contact.visible=name_up and live>.5
	digits.visible=live>.5
	digits.position.z=.011 if name_up else .0009
	digits.pixel_size=(6.2 if name_up else 9.6)/72000.
	digits.text=number_at(t)
	ring=0.
	if t<29.31:
		for at in RINGS: ring+=smoothstep(at-.01,at+.07,t)*(1.-smoothstep(at+.29,at+.55,t))
	glass.set_shader_parameter("light",live*(.82+.18*ring))
	pad_light.albedo_color=Color("ffb05e")*live
	for k in keys: k.position.y=RISE-.004
	finger.position=_touch(t)+Vector3(.173,.067,-.062)*smoothstep(23.93,24.58,t)
	finger.rotation.y=.19+(.025-finger.position.z)*6.
	reach=smoothstep(9.6,10.21,t)*(1.-smoothstep(24.63,25.34,t))
	finger.visible=t<24.63 and not quiet
	shade.visible=finger.visible
	shade.position.x=finger.position.x+.002
	shade.position.z=finger.position.z
	shade.modulate.a=.74-.62*smoothstep(RISE,.054,finger.position.y)
	grip=finger.to_global(Vector3(.086,.04,.006))
