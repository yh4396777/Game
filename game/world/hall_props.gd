extends RefCounted
## 工作面小件跟着设备走。绘制时保留调用方的工作面变换。
const ATLAS=preload("res://art/fixtures.png")
const IRON=Rect2(465,471,163,114)
const CRATE=Rect2(778,931,106,84)

# A wall-mounted dispatch shelf. Both ends of the lift need a resting
# surface; keep the brackets in the room even when the order is gone.
static func shelf(c:Node2D,pt:Vector2,dir:int,pixel:float) -> void:
	c.draw_set_transform(pt+Vector2(0.,31.*pixel),0.,Vector2(dir*pixel,pixel))
	for x in [-67.,36.]:
		var brace:=PackedVector2Array([Vector2(x,6),Vector2(x,48),Vector2(x+22,6)])
		c.draw_polyline(brace,Color("161716"),6.,true)
		c.draw_polyline(brace,Color("47423a"),2.,true)
		c.draw_circle(Vector2(x,40),2.6,Color("8b785c"))
	c.draw_rect(Rect2(-89,0,161,10),Color("191a18"))
	c.draw_texture_rect_region(ATLAS,Rect2(-88,1,159,7),Rect2(73,541,172,18),Color("a3886c"))
	c.draw_line(Vector2(-89,.5),Vector2(72,.5),Color("84694e"),1.7)
	c.draw_set_transform(Vector2.ZERO,0.)

static func control(c: Node2D,at: Vector2,tool: String,pixel: float,lit: bool,pose=null) -> void:
	var moving: bool=pose!=null and pose.anchor==at and pose.action==tool
	var valve:=tool=="valve"
	var d:=18.*pixel if valve else 34.*pixel
	var angle: float=(-.46 if lit else -2.4) if valve else (-.87 if lit else -2.18)
	var handle: Vector2=pose.knob() if moving else at+Vector2.from_angle(angle)*d
	var r:=d if valve else 11.*pixel
	var ink:=Color("171918")
	var steel:=Color("594534") if valve else Color("38413f")
	var edge:=Color("ab916b") if valve else Color("847a65")
	c.draw_circle(at+Vector2.ONE*pixel*3.,r+pixel*3.,Color("06070994"),true,-1.,true)
	c.draw_circle(at,r,ink,true,-1.,true)
	c.draw_arc(at,r,-PI*.95,-.76,21,edge,maxf(1.,1.9*pixel),true)
	if valve:
		c.draw_arc(at,r,0,TAU,34,steel,maxf(1.,4.*pixel),true)
		for i in 4:
			var axis:=Vector2.from_angle((handle-at).angle()+i*PI*.5)*d
			c.draw_line(at,at+axis,edge,maxf(.9,2.5*pixel),true)
	else:
		c.draw_line(at,handle,ink,6.*pixel,true)
		c.draw_line(at,handle,edge,2.8*pixel,true)
	c.draw_circle(at,pixel*4.,steel,true,-1.,true)
	c.draw_circle(handle,7.*pixel,ink,true,-1.,true)
	c.draw_circle(handle,5.6*pixel,Color("693321"),true,-1.,true)
	c.draw_arc(handle,4.5*pixel,-2.75,-1.1,8,Color("cc915e"),1.7*pixel,true)

static func pilot(c: Node2D,p: Vector2,on: bool,t: float,glint: Texture2D) -> void:
	c.draw_circle(p,7,Color("161619"),true,-1.,true)
	c.draw_arc(p,6,-2.8,-.25,14,Color("958473"),1.3,true)
	c.draw_circle(p,4,Color("552a19"),true,-1.,true)
	if not on: return
	var glow:=.87+.1*cos(t*3.)
	c.draw_circle(p,3.8,Color("ffcb82",glow),true,-1.,true)
	c.draw_texture_rect(glint,Rect2(p-Vector2.ONE*26,Vector2.ONE*52),false,Color("ff9e46",.67*glow))

static func brew(c: Node2D,power: float,t: float,glint: Texture2D) -> void:
	for p in [Vector2(550,305),Vector2(941,284),Vector2(1331,308)]:
		var angle:=lerpf(2.43,4.83+sin(t*3.+p.x)*.08,power)
		c.draw_line(p,p+Vector2.from_angle(angle)*13.,Color("251817"),2.1,true)
		c.draw_circle(p,2.8,Color("462821"))
		pilot(c,p+Vector2(0,30),power>.45,t,glint)
	if power==0.: return
	for n in 25:
		var f:=fposmod(n*.178+t*.21,1.)
		var w:=25.+120.*f
		var p:=Vector2(1287.+(88.+sin(n*.22+t)*52.)*f,166.-f*210.)
		c.draw_texture_rect(glint,Rect2(p-Vector2.ONE*w*.5,Vector2.ONE*w),false,Color("c6d1d2",power*.18*(1.-f)))

static func crop(c: Node2D,x: float,f: Dictionary,i: int,tint: Color,t: float,glint: Texture2D) -> void:
	if f.is_empty(): return
	var full: bool=not f.ready.is_empty()
	var wet: bool=not f.water.is_empty()
	var height: float=116. if full else 23.+17.*f.scores.size()
	var grain: bool=f.kind=="grain"
	var vine: bool=f.kind=="grape"
	c.draw_texture_rect(glint,Rect2(x-91,488,181,34),false,Color("070906",.92 if wet else .66))
	if wet:
		# A short drip line rests on the rear rim of the raised bed.
		c.draw_line(Vector2(x-65,493),Vector2(x+67,493),Color("211f1a"),6.)
		c.draw_line(Vector2(x-65,491),Vector2(x+66,491),Color("77766b"),1.3)
		for j in 10:
			var y:=fposmod(t*39.+j*4.13,16.)
			var q:=Vector2(x-58+j*13,494.+y)
			c.draw_line(q-Vector2(0,3),q,Color("a6c4ceb9"),1.4,true)
			c.draw_line(Vector2(q.x-2,512),Vector2(q.x+3,511),Color("8ba4aa89"),1.,true)
	for stem in 11:
		var seed:=float(i*19+stem)*7.33
		var root:=Vector2(x+(stem-5)*11.,507.+sin(seed*4.9)*6.)
		var tip:=root+Vector2(17.*sin(9.*seed)+1.5*cos(t+seed),-height*(.82+.17*cos(seed)))
		var hue:=Color("78764a") if full or wet else Color("876946")
		if vine: hue=Color("636439") if full or wet else Color("78603c")
		var leaf:=hue*tint*(.84+.14*sin(seed*4.)+.12*cos(seed))
		leaf.a=1.
		var bend:=Vector2(cos(seed*3.7)*7.,0)
		c.draw_polyline(PackedVector2Array([root,root.lerp(tip,.47)+bend,tip]),leaf.darkened(.21),1.75,true)
		for n in 6:
			var a:=(n+1)*.137
			var p:=root.lerp(tip,a)+bend*(1.-absf(2.*a-1.))
			var d:=(1. if n%2 else -1.)*(.55+.45*minf(height/80.,1.))
			var end:=p+Vector2((16.+8.*cos(seed+n))*d,-6.-8.*sin(seed+n)+(-8. if grain else 0.))
			var mid:=p.lerp(end,.51)
			var normal:=(end-p).orthogonal().normalized()*(1.8 if grain else 5.7)
			c.draw_colored_polygon(PackedVector2Array([p,mid+normal,end,mid-normal*.75]),leaf.darkened(n*.034))
			c.draw_line(p,end,leaf.lightened(.08),.9,true)
		if full and grain:
			for j in 7:
				var p:=tip+Vector2(2.*(j%2)+j*.38,-j*1.86)
				c.draw_line(p,p+Vector2(-2.+4.*(j%2),-4),Color("b4975f")*tint,2.6,true)
		if full and vine and stem%2==1:
			for j in 12:
				var p:=tip+Vector2(4.*(j%3)-2.+sin(j),j*1.43)
				c.draw_circle(p,4.3,Color("4a3544")*tint,true,-1.,true)
				c.draw_arc(p,3.4,-2.8,-1.,7,Color("b49b9e8a")*tint,.85,true)

static func conveyor(c: Node2D,t: float,tint: Color,glint: Texture2D,running: bool) -> void:
	# 陈列画的辊道分两段，中间的压力机在前，箱件不能穿过机架。
	for run: Vector2 in [Vector2(919,1154),Vector2(1350,1495)]:
		var length:=run.y-run.x
		for j in 2:
			var x:=run.x+15.+j*31.
			var p:=Vector2(x,496)
			c.draw_circle(p,7.4,Color("161716"),true,-1.,true)
			var d:=Vector2.from_angle(t*5.+j)*5.
			c.draw_line(p-d,p+d,Color("757164")*tint,2.,true)
		var f:=fposmod(t*37./length+.38,1.)
		var x:=run.x+f*length
		var envelope:=smoothstep(0.,.13,minf(f,1.-f))
		c.draw_texture_rect(glint,Rect2(x-56,471,112,25),false,Color("040608",.88*envelope))
		c.draw_texture_rect_region(ATLAS,Rect2(x-26,445,52,42),CRATE,Color(tint,envelope))
	pilot(c,Vector2(1311,403),running,t,glint)

static func foreground(c: Node2D,pan: float,hall: String) -> void:
	# 视野两端压一小段近处的门框和门栓，露出转身空间。
	for side: int in [-1,1]:
		var x:=800.+side*827.+pan*1.68
		var edge:=x-side*23.
		c.draw_texture_rect_region(ATLAS,Rect2(x-24,-10,48,938),IRON,Color("171e23"))
		c.draw_line(Vector2(edge,0),Vector2(edge,902),Color("1d2222"),2.)
		for y in [97,601,742]:
			c.draw_texture_rect_region(ATLAS,Rect2(x-29,y,58,34),IRON,Color("2b2a26" if hall=="brew" else "232b2d"))
			for a in [-15,15]:
				c.draw_circle(Vector2(x+a,y+18),5.,Color("080b0b"))
				c.draw_arc(Vector2(x+a,y+18),4.,-2.9,-.7,7,Color("343631"),1.4,true)
