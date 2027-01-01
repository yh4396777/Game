extends RefCounted
## 远岸的楼、岸边的桩、剖面里的墙厚分开绘制。门槛、行动面和手部触点仍在原世界坐标。
const Frame=preload("res://art/west_lane/harbor_structure.png")
const Coast=preload("res://art/west_lane/harbor_distance.png")
const Mark=preload("res://world/waymarks.gd")
const BRICK:=Rect2(78,8,341,499)
const JOIST:=Rect2(525,159,484,227)
const BENT:=Rect2(1052,12,454,492)
const FERRY:=Rect2(36,528,437,485)
const CABINET:=Rect2(515,724,505,210)
const TROUGH:=Rect2(1041,691,481,199)
const EXCHANGE:=Rect2(9,8,1518,318)
const MOORING:=Rect2(10,375,1516,255)
const FOUNDRY:=Rect2(10,674,1517,310)
const INK:=Color("080f15")

static func soften(layer:Node2D)->void:
	# 只处理天际线的纹理。绳、手、门、运动中的人物不进这层。
	var atmospheric:=ShaderMaterial.new()
	atmospheric.shader=preload("res://world/distant_hills.gdshader")
	layer.material=atmospheric

# 两段山脊以不同取景宽度交叠。镜像拼接会让同一对吊机在缝口形成对称的 V 字。
static func hills(c:Node2D,art:Texture2D,x:float,y:float,w:float,h:float,tint:Color,ridge:=false)->void:
	for i in range(-2,3):
		var inset:=0. if i%2==0 else art.get_width()*.232
		var frame:=Rect2(x+i*w,y,w*1.13,h)
		# 高处只取山城的上半幅。原画下部的大船应留在水面，不能叠在更近的屋脊上。
		var src:=Rect2(inset,0.,art.get_width()-inset,art.get_height()*(.65 if ridge else 1.))
		Mark.feather(c,art,frame,src,tint,.113,0.,0.)

static func wharf(c:Node2D,line:int,foot:float,tone:Color)->void:
	# 同一条岸线跨街延伸。较高的机位从屋脊上望出去，低处能看到桩脚与水线。
	var atlas:Rect2=[EXCHANGE,MOORING,FOUNDRY][line]
	var pitch:=1456.
	var height:=atlas.size.y*(pitch+8.)/atlas.size.x
	var offset:float=[-102.,-236.,24.][line]
	for n in range(-2,4):
		var x:=offset+pitch*n
		var rect:=Rect2(x,foot-height,pitch+8.,height)
		c.draw_texture_rect_region(Coast,rect,atlas,tone)
		# 水面下先打碎再淡出，避免下端像剪贴在海上的一条硬线。
		if foot<0. or line==1:
			for j in 5:
				var src:=Rect2(atlas.position.x,atlas.end.y-1.-j*5.,atlas.size.x,-4.)
				Mark.feather(c,Coast,Rect2(x+sin(j*3.6)*3.,foot+j*3.,pitch+8.,2.7),src,
					Color(tone,tone.a*.34*(1.-j*.2)),.007,.007,0.)

static func bank(c:Node2D,at:Vector2,width:float,height:float,tint:Color)->void:
	var p:=Vector2(at.x-width*.5,at.y)
	c.draw_texture_rect_region(Frame,Rect2(p,Vector2(width,height)),BENT,tint)

static func piles(c:Node2D,at:Vector2,width:float,height:float,tint:Color)->void:
	# 横撑留在水面上。只延长下方的木桩，靠近镜头的那排要比栈桥下的更深。
	var x:=at.x-width*.5
	var neck:=minf(width*.78,height*.64)
	var foot:=at.y+height
	c.draw_texture_rect_region(Frame,Rect2(x,at.y,width,neck+1.),Rect2(1052,12,454,334),tint)
	Mark.feather(c,Frame,Rect2(x,at.y+neck,width,height-neck),Rect2(1052,344,454,154),
		tint,0.,0.,0.,.28)
	for d in [-.285,.321]:
		var center:float=at.x+d*width
		Mark._glow(c,Vector2(center,foot-7.),Vector2(width*.67,23.),Color("09141cbd"))
		for i in 3:
			var u:=center+sin(i*4.+at.x)*4.
			var y:=foot-12.+i*5.
			c.draw_line(Vector2(u-width*.15,y),Vector2(u+width*.11,y-.85),Color("7f97a232"),1.,true)

static func joist(c:Node2D,x:float,y:float,w:float,h:float,tint:Color)->void:
	c.draw_texture_rect_region(Frame,Rect2(x,y,w,h),JOIST,tint)

static func trough(c:Node2D,x:float,y:float,w:float,h:float,tint:Color)->void:
	c.draw_texture_rect_region(Frame,Rect2(x-w*.5,y-h,w,h),TROUGH,tint)

# 在窄机位只会露出最上面几十个像素。先露出有缆绳缠绕的方桩，绳网放在下沿。
static func foreshore(c:Node2D,x:float,y:float,width:float,net:bool)->void:
	var tar:=Color("51606a")
	var rope:=Color("74808a")
	var depth:=minf(width*.17,115.)
	for post in [x,x+width]:
		piles(c,Vector2(post,y),depth,depth*2.43,tar)
	# 只取原画两座铁桩中间悬垂的链节。两端藏进木桩的绑绳里。
	c.draw_texture_rect_region(Mark.Quay,Rect2(x+depth*.29,y+9,width-depth*.58,55),
		Rect2(378,164,773,247),rope)
	if net:
		c.draw_texture_rect_region(Mark.Quay,Rect2(x-69,y+14,148,114),Rect2(17,472,622,539),Color("626e78"))

# 建筑外角的断砖向内，露出朝向巷子的落水管。柱脚落在桥面上，后面的老墙不悬空。
static func corner(c:Node2D,x:float,dir:float,top:float,y:float,w:float,tint:Color)->void:
	var rows:=maxi(1,roundi((y-top)/187.))
	var h:=(y-top)/rows
	for i in rows:
		var a:=top+h*i
		var left:=x+dir*w
		Mark._panel(c,Frame,BRICK,[left,a,x,a,x,a+h+1,left,a+h+1],tint.darkened(.08 if i==0 else 0.))

static func reveal(c:Node2D,r:Rect2,high:float,cool:bool,roof:bool,tower:=false)->void:
	var rim:=Color("56697b") if cool else Color("756457")
	# 站在剖面外能看见邻层的楼板底和接缝，室内背墙要退到外柱之后。
	for x in [r.position.x,r.end.x]:
		var d:=1. if x==r.position.x else -1.
		if not roof:
			var levels:=[r.position.y,high,r.end.y] if high<r.end.y else [r.position.y,r.end.y]
			for j in range(levels.size()-1):
				var a:float=levels[j]
				var b:float=levels[j+1]
				var foot:=b-1.
				var width:=minf((b-a)*.41,83.)
				var back:float=x+d*width
				Mark._panel(c,Frame,BRICK,[back,a+18.,x,a,x,foot,back,foot-11.],rim.darkened(.24))
				c.draw_polygon([Vector2(x,a),Vector2(back,a+18.),Vector2(back,foot-11.),Vector2(x,foot)],
					PackedColorArray([Color(INK,.76),Color(INK,.26),Color(INK,.09),Color(INK,.72)]))
				Mark._glow(c,Vector2(back,foot-3),Vector2(139,27),Color(INK,.7))
				c.draw_line(Vector2(back,a+18.),Vector2(back,foot-11.),Color(INK,.63),2.)
			if tower:
				var a:=r.position.y-187.
				var b:=r.end.y+426.
				var sheet:=preload("res://art/below_deck.png")
				Mark._panel(c,sheet,Rect2(911,263,95,239),[x,a,x-d*38.,a,x-d*66.,b,x,b],rim)
				for v in [r.position.y-8.,r.end.y+6.,r.end.y+109.]:
					joist(c,x-47.-28.*d,v,94,34,rim)
			else:
				corner(c,x+7.*d,-d,r.position.y-7,r.end.y+21,73.,rim)
		else:
			bank(c,Vector2(x,r.end.y+1.),107,143,rim.darkened(.31))
		if not tower:
			joist(c,x-57.-21.*d,r.end.y+2.,114,49,rim.darkened(.17))
			if not roof: joist(c,x-56.-12.*d,r.position.y-9.,112,45,rim.darkened(.18))

static func sill(c:Node2D,x:float,y:float,w:float,shade:Color)->void:
	c.draw_polygon([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+29),Vector2(x,y+29)],
		PackedColorArray([Color(shade,.61),Color(shade,.61),Color(shade,0),Color(shade,0)]))
