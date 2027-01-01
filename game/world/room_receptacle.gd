extends RefCounted
## 近景与场景共用同一扇门、同一处拉手。坐标按闭合时的正面归一化。
const WALNUT = preload("res://art/walnut_case.png")
const METAL = preload("res://art/locker.png")
const STOCK = preload("res://art/trunk.png")
const SCRAP = preload("res://art/salvage.png")
const BOARD := Rect2(42,804,337,105)
const PLATE := Rect2(516,0,830,268)
const WET := Rect2(184,308,536,496)
const INK := Color("0e171a")
const BRASS := Color("b8864a")
const GILT := Color("edcb8c")
const SILVER := Color("c4c9bc")
const FACE := Vector2(400,400)
const CABINETS := ["wardrobe","cupboard","greenhouse","drinks"]
const DURATION := {"fridge":.73,"cold":.81,"wardrobe":.72,"cupboard":.67,"greenhouse":.7,
	"drinks":.78,"hanging_net":.86,"catch_basket":.77}

static func _travel(phase:float) -> float:
	return smoothstep(.06,1.,phase)

static func _swing(phase:float) -> float:
	return cos(.5*PI*_travel(phase))

static func on_grip(style:String,p:Vector2,size:Vector2,f:float) -> bool:
	if f>.63: return false
	var v:=p/size
	var turn:=_swing(f)
	var rise:=1.-_travel(f)
	match style:
		"fridge": return absf(v.x-.865*turn)<.075 and absf(v.y-.54)<.18
		"cold": return absf(v.x-.5)<.22 and absf(v.y-.7*rise)<.072
		"hanging_net": return absf(v.x-.5)<.112 and absf(v.y-.78*rise)<.113
		"catch_basket": return absf(v.x-.5)<.206 and absf(v.y-(1.-.77*rise))<.082
	return absf(minf(v.x,1.-v.x)-.425*turn)<.075 and absf(v.y-.515)<.17

static func pull(style:String,start:Vector2,delta:Vector2) -> float:
	match style:
		"fridge": return -delta.x*1.24
		"cold","hanging_net": return -delta.y*1.38
		"catch_basket": return delta.y*1.42
	return delta.x*(2.4 if start.x>=.5 else -2.4)

static func draw(c:CanvasItem,style:String,r:Rect2,full:bool,tint:Color,searched:=false) -> void:
	# 空柜留下层板；空网收在挂钩上。实际物资和余量只由库存判定。
	var wooden:=style in CABINETS
	var hanging:=style=="hanging_net"
	if not hanging:
		c.draw_rect(r,INK)
		c.draw_texture_rect_region(WALNUT if wooden else METAL,r.grow(-2),Rect2(6,4,824,775) if wooden else PLATE,tint)
		if not wooden:
			for f in [.34,.61,.87]:
				var at:=r.position+Vector2(2,r.size.y*f)
				c.draw_line(at,at+Vector2(r.size.x-4,0),Color("778181")*tint,1.3)
	if full:
		cover(c,style,r,.42 if searched else 0.,tint,true)
	elif hanging:
		cover(c,style,r,.71,tint.darkened(.12),true,false)
	else:
		cover(c,style,r,.82,tint.darkened(.12),true)

static func cover(c:CanvasItem,style:String,r:Rect2,f:float,tint:Color,small:=false,stocked:=true) -> void:
	if f>=.997: return
	var rise:=1.-_travel(f)
	var scale:=r.size/FACE
	var swing:=_swing(f)
	if style in CABINETS or style=="fridge":
		var leaves:=2 if style in CABINETS else 1
		var forward:=sin(.5*PI*_travel(f))
		var reach:=minf(12.,r.size.y*.023)*forward
		for i in leaves:
			var sign_x:=1. if i==0 else -1.
			var corner:=r.position+Vector2(r.size.x*i,-reach)
			var dim:=tint.darkened(.23*forward)
			var size:=Vector2(r.size.x*swing*sign_x/leaves,r.size.y+2.*reach)
			c.draw_set_transform(corner,0,size/Vector2(400./leaves,400))
			if style=="fridge": _fridge(c,dim)
			else: _door(c,style,dim,i)
			c.draw_set_transform(Vector2.ZERO)
			if forward>0.:
				var edge:=corner+Vector2(size.x,0)
				var thick:=minf(9.*forward,r.size.x*.04)*clampf(swing*16.,0.,1.)
				c.draw_rect(Rect2(edge,Vector2(sign_x*thick,size.y)).abs(),Color("382e21")*tint)
				c.draw_line(edge,edge+Vector2(0,size.y),Color("91856a")*tint,1.)
		return
	var origin:=r.position+Vector2(0,r.size.y*(1.-rise) if style=="catch_basket" else 0.)
	c.draw_set_transform(origin,0,scale*Vector2(1,rise))
	match style:
		"hanging_net": _net(c,tint,small,stocked)
		"catch_basket": _basket(c,tint)
		"cold": _cold(c,tint)
	c.draw_set_transform(Vector2.ZERO)

static func _bolt(c:CanvasItem,p:Vector2,r:float,tint:Color) -> void:
	c.draw_circle(p+Vector2(0,2),r+1.,INK)
	c.draw_circle(p,r,tint)
	c.draw_arc(p,r-.6,PI,1.85*PI,12,tint.lightened(.38),1.4,true)
	c.draw_line(p-Vector2(.44,.31)*r,p+Vector2(.44,.31)*r,INK,1.4,true)

static func _pull(c:CanvasItem,mid:Vector2,d:Vector2,metal:Color) -> void:
	var offset:=Vector2(3,6)
	c.draw_line(mid-d+offset,mid+d+offset,Color("080d0f9d"),21.,true)
	for a in [mid-d,mid+d]:
		_bolt(c,a,14.,metal.darkened(.43))
		_bolt(c,a,10.,metal)
	c.draw_line(mid-d,mid+d,INK,17.,true)
	c.draw_line(mid-d,mid+d,metal.darkened(.32),14.,true)
	var e:=Vector2(-3,0) if d.y else Vector2(0,-3)
	c.draw_line(mid-d+e,mid+d+e,metal,7.,true)
	c.draw_line(mid-d+e,mid+d*.6+e,metal.lightened(.44),2.,true)

static func _door(c:CanvasItem,style:String,tint:Color,index:int) -> void:
	var wood:=Color(1.72,1.64,1.48)*tint
	var pane:=Rect2(0,0,200,400)
	var glass:=style in ["greenhouse","drinks"]
	c.draw_texture_rect_region(WALNUT,pane,BOARD,wood)
	c.draw_rect(pane.grow(-2),Color("130f0d"),false,4)
	c.draw_rect(pane.grow(-6),Color("d3a36d94")*tint,false,2)
	for y in [55,345]:
		c.draw_rect(Rect2(0,y-17,35,34),Color("382f20"))
		c.draw_rect(Rect2(2,y-15,30,30),Color("896d47")*tint)
		for dy in [-8,8]: _bolt(c,Vector2(21,y+dy),4.,BRASS*tint)
	for inset in [Rect2(23,24,122,253),Rect2(23,304,122,69)]:
		c.draw_rect(inset.grow(7),Color("38200f")*tint,false,6.)
		c.draw_rect(inset.grow(3),Color("ad8458")*tint,false,2.)
		c.draw_texture_rect_region(WALNUT,inset,BOARD,wood.darkened(.24))
		c.draw_rect(inset,Color("110c0aa0"),false,4.)
	if glass:
		var panel:=Rect2(24,25,120,251)
		c.draw_texture_rect_region(METAL,panel,PLATE,Color(.78,1.16,1.3)*tint)
		for x in [42,69,109]:
			c.draw_line(Vector2(x,32),Vector2(x-15,267),Color("92c0c829"),10.,true)
		if style=="drinks":
			# 菱形铜格，不在柜里画可能被误认成实物的瓶子。
			for y in [25,150]:
				var wire:=PackedVector2Array([Vector2(84,y),Vector2(143,y+62),Vector2(84,y+125),Vector2(25,y+62),Vector2(84,y)])
				c.draw_polyline(wire,INK,7.,true)
				c.draw_polyline(wire,BRASS*tint,3.,true)
				_bolt(c,Vector2(84,y+62),5.,GILT*tint)
		else:
			c.draw_rect(Rect2(81,25,6,251),Color("795633")*tint)
			for y in [92,182]: c.draw_rect(Rect2(24,y,120,7),Color("88623e")*tint)
			for j in 27:
				var x:=35.+posmod(71*j+index*51,96)
				var y:=35.+posmod(93*j+index*137,221)
				c.draw_line(Vector2(x,y),Vector2(x,y+2+(j%5)),Color("b6dcd87b"),2.,true)
	elif style=="cupboard":
		for j in 14:
			var y:=48.+j*15.
			c.draw_rect(Rect2(32,y,105,8),INK)
			c.draw_rect(Rect2(32,y-2,105,6),Color("92755a")*tint)
	else:
		# 宿舍衣柜保留黄铜名牌槽，插片在取空后随门转开。
		c.draw_rect(Rect2(44,67,80,40),Color("936939")*tint)
		c.draw_rect(Rect2(51,73,66,27),INK)
		c.draw_rect(Rect2(54,75,60,21),Color("d1c098")*tint)
		for j in 2: c.draw_line(Vector2(60,81+j*8),Vector2(94+j*12,81+j*8),Color("55422f")*tint,2.)
	_pull(c,Vector2(170,206),Vector2(0,49),Color("c29867")*tint.lerp(Color.WHITE,.65))

static func _fridge(c:CanvasItem,tint:Color) -> void:
	c.draw_rect(Rect2(0,0,400,400),INK)
	for panel in [Rect2(3,3,394,111),Rect2(3,123,394,273)]:
		c.draw_texture_rect_region(METAL,panel,PLATE,Color(2.2,2.7,2.94)*tint)
		c.draw_rect(panel,Color("b1c3ad40")*tint)
		c.draw_rect(panel.grow(-3),Color("394843")*tint,false,6.)
		c.draw_rect(panel.grow(-7),Color("d9d7b9a5")*tint,false,2.)
		c.draw_rect(Rect2(17,panel.position.y+12,6,panel.size.y-24),Color("e5ede436"))
	for y in [29,149,350]:
		c.draw_rect(Rect2(0,y,29,18),INK)
		c.draw_rect(Rect2(0,y+1,26,13),Color("9a9d90")*tint)
		_bolt(c,Vector2(20,y+7),4.,SILVER*tint)
	for x in range(71,327,16):
		c.draw_rect(Rect2(x,351,9,23),Color("c5ceba8c"))
		c.draw_rect(Rect2(x,350,8,22),Color("313c39")*tint)
	# 珐琅雪花铭牌。
	var p:=Vector2(200,59)
	c.draw_circle(p,29.,Color("3e605c")*tint)
	c.draw_arc(p,29.,0.,TAU,40,SILVER*tint,3.,true)
	for j in 6:
		var dir:=Vector2.UP.rotated(j*TAU/6.)
		c.draw_line(p,p+dir*22.,SILVER*tint,2.,true)
		for side in [-1.,1.]:
			c.draw_line(p+dir*11.,p+dir*11.+dir.rotated(.8*side)*9.,SILVER*tint,2.,true)
	_pull(c,Vector2(346,216),Vector2(0,53),SILVER*tint)

static func _cold(c:CanvasItem,tint:Color) -> void:
	c.draw_texture_rect_region(METAL,Rect2(0,0,400,400),PLATE,Color(1.41,1.85,2.16)*tint)
	for i in 10:
		var y:=i*40.
		c.draw_rect(Rect2(0,y,400,4),INK)
		c.draw_rect(Rect2(0,y+4,400,3),Color("aec7cc96")*tint)
		c.draw_rect(Rect2(0,y+33,400,7),Color("06171850"))
	for x in [0,379]:
		c.draw_rect(Rect2(x,0,21,400),INK)
		c.draw_texture_rect_region(METAL,Rect2(x+3,0,15,400),Rect2(690+x,17,46,238),Color(1.27,1.43,1.6)*tint)
		for y in [17,133,277,382]: _bolt(c,Vector2(x+10,y),4.,SILVER*tint)
	c.draw_rect(Rect2(0,392,400,8),INK)
	_pull(c,Vector2(200,280),Vector2(66,0),SILVER*tint)

# 挂网的网眼在两端收口，底部被潮湿的旧料坠出弧度。绳结在两束斜线交点上。
static func _knot(u:float,v:float) -> Vector2:
	var k:=u*2.-1.
	var belly:=1.-k*k
	return Vector2(200.+k*(177.-v*16.+sin(v*PI)*12.),20.+v*289.+belly*(23.+v*54.)+k*6.)

static func _rag(c:CanvasItem,points:PackedVector2Array,offset:Vector2,tint:Color) -> void:
	var uv:=PackedVector2Array()
	for point in points: uv.append((offset+point)/SCRAP.get_size())
	c.draw_polygon(points,PackedColorArray([tint]),uv,SCRAP)
	points.append(points[0])
	c.draw_polyline(points,Color("100e0da8"),3.,true)

static func _debris(c:CanvasItem,tint:Color) -> void:
	# 断木、缠在网底的旧缆和铁皮遮住细碎的东西，随网兜一同收起。
	for i in 3:
		var ring:=Vector2(137,222)+Vector2(9*i,-4*i)
		c.draw_arc(ring,64.,0.,TAU,47,INK,18.,true)
		c.draw_arc(ring,64.,0.,TAU,47,Color("714834")*tint,11.,true)
		c.draw_arc(ring,67.,PI,TAU,26,Color("b39568")*tint,2.,true)
	_rag(c,PackedVector2Array([Vector2(163,289),Vector2(306,115),Vector2(305,137),Vector2(333,117),
		Vector2(314,152),Vector2(344,143),Vector2(244,327)]),Vector2(90,19),Color("927456")*tint)
	_rag(c,PackedVector2Array([Vector2(52,225),Vector2(94,199),Vector2(134,211),Vector2(237,178),
		Vector2(288,319),Vector2(119,356)]),Vector2(912,338),Color("877565")*tint)
	_rag(c,PackedVector2Array([Vector2(67,289),Vector2(324,227),Vector2(342,294),
		Vector2(327,316),Vector2(144,364),Vector2(70,322)]),Vector2(271,-66),Color("b8966a")*tint)
	for i in 9:
		var x:=92.+i*25.
		var point:=Vector2(x,331.+(i%3)*3.-.0026*(x-200.)*(x-200.))
		c.draw_circle(point,18.,INK)
		c.draw_circle(point,14.,Color("614831")*tint,false,6.,true)

static func _net(c:CanvasItem,tint:Color,small:bool,full:bool) -> void:
	# 避免盖住可拿取物品的位置提示，透过网眼能看见翻找中的格子。
	c.draw_rect(Rect2(0,0,400,24),INK)
	c.draw_texture_rect_region(METAL,Rect2(1,1,398,19),PLATE,Color(1.64,1.8,1.96)*tint)
	for x in [15,88,204,312,381]:
		_bolt(c,Vector2(x,12),6.,BRASS*tint)
	if full: _debris(c,tint)
	for i in 7:
		var anchor:=_knot(i/6.,0.)
		var at:=Vector2(anchor.x,16)
		c.draw_line(at,anchor,INK,9.,true)
		c.draw_line(at,anchor,BRASS*tint,5.,true)
	var cols:=12 if small else 20
	var rows:=12 if small else 18
	for side in [-1,1]:
		for i in range(-rows if side==1 else 0,cols+1 if side==1 else cols+rows+1,2):
			var cord:=PackedVector2Array()
			for j in rows+1:
				var n:int=i+j*side
				if n>=0 and n<=cols:
					cord.append(_knot(n/float(cols),j/float(rows)))
			if cord.size()<2: continue
			c.draw_polyline(cord,Color("121919"),6. if small else 5.,true)
			c.draw_polyline(cord,(Color("b99065") if side==1 else Color("88795f"))*tint.lerp(Color.WHITE,.58),3.5 if small else 2.6,true)
	for j in [0,rows]:
		var line:=PackedVector2Array()
		for i in cols+1: line.append(_knot(i/float(cols),j/float(rows)))
		c.draw_polyline(line,INK,16.,true)
		c.draw_polyline(line,Color("a07c53")*tint,10.,true)
		c.draw_polyline(line,Color("dbc098")*tint,2.,true)
	for x in [0.,1.]:
		var cord:=PackedVector2Array()
		for j in rows+1: cord.append(_knot(x,j/float(rows)))
		c.draw_polyline(cord,INK,12.,true)
		c.draw_polyline(cord,Color("bc9467")*tint,7.,true)
	var grip:=Vector2(200,312)
	for x in [-1.,1.]:
		var point:=_knot(.5+.09*x,1.)
		c.draw_line(grip,point,INK,19.,true)
		c.draw_line(grip,point,Color("8e5636")*tint,13.,true)
		_bolt(c,point,7.,GILT*tint)
	c.draw_circle(grip,32.,INK)
	c.draw_circle(grip,27.,BRASS*tint,false,8.,true)
	c.draw_arc(grip,29.,PI,TAU,32,GILT*tint,3.,true)

static func _basket(c:CanvasItem,tint:Color) -> void:
	c.draw_texture_rect_region(STOCK,Rect2(Vector2.ZERO,FACE),WET,tint)
	c.draw_rect(Rect2(Vector2.ZERO,FACE),Color("0d191cc4"))
	for i in 14:
		var x:=18.+i*28.
		c.draw_line(Vector2(x,41),Vector2(x*.9+20,379),INK,16.,true)
		c.draw_line(Vector2(x,41),Vector2(x*.9+20,379),Color("506265")*tint,10.,true)
		c.draw_line(Vector2(x-3,41),Vector2(x*.9+17,379),Color("93a399")*tint,2.,true)
	for y in [0,133,241,352]:
		c.draw_texture_rect_region(METAL,Rect2(0,y,400,48),Rect2(534,y*.52,774,78),Color(1.38,1.28,1.18)*tint)
		c.draw_rect(Rect2(0,y+1,400,4),Color("b79c7e")*tint)
		c.draw_rect(Rect2(0,y+44,400,5),INK)
		for x in [24,376]: _bolt(c,Vector2(x,y+22),7.,BRASS*tint)
	c.draw_texture_rect_region(METAL,Rect2(97,54,206,72),PLATE,tint)
	c.draw_rect(Rect2(97,54,206,72),INK,false,5.)
	_pull(c,Vector2(200,92),Vector2(61,0),Color("c69b69")*tint.lerp(Color.WHITE,.7))
