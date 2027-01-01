extends RefCounted
## 天车的轨面、支座和吊索分开取样。检修班的红布只系在天车道这一只钩上。
const Steel=preload("res://art/west_lane/harbor_hoist.png")
const Fittings=preload("res://art/harbor_fittings.png")
const TRUSS:=Rect2(23,55,1491,162)
const RAIL:=Rect2(24,169,1488,46)
const POST:=Rect2(136,306,284,702)
const TROLLEY:=Rect2(604,286,308,711)
const DRUM:=Rect2(1043,342,378,665)
const WEATHER:=Color("84919a")
const QUAY=preload("res://art/foreshore.png")
const LINKS:=Rect2(378,164,773,247)
const CHAIN_DRUM:=731.
const CHAIN_PULLEY:=721.
const CHAIN_INLET:=527.
const CHAIN_CLEARANCE:=99.
const DRUM_HEIGHT:=99.

static func span(c:CanvasItem,left:float,right:float,head:float,floor_y:float)->void:
	var thickness:=(right-left)*.116
	var low:=head+thickness
	var w:=(floor_y-low+8.)*.39
	# 人走在前面的检查台上，支座在后。两根柱的斜撑要够得到梁的下翼缘。
	for x in [left,right]:
		c.draw_texture_rect_region(Steel,Rect2(x-w*.5,low-13,w,floor_y-low+14),POST,WEATHER.darkened(.12))
	c.draw_texture_rect_region(Steel,Rect2(left-w*.5,head,right-left+w,thickness),TRUSS,WEATHER)

static func rail(c:CanvasItem,left:float,right:float,y:float)->void:
	c.draw_texture_rect_region(Steel,Rect2(left,y-13,right-left,16),RAIL,Color("b1ada0"))

static func runway(c:CanvasItem,x:float,y:float,width:float,height:float)->void:
	var n:=maxi(1,roundi(width/(height*10.)))
	var pitch:=width/n
	for bay in n:
		c.draw_texture_rect_region(Steel,Rect2(x+pitch*bay-3,y-2,pitch+6,height+5),TRUSS,Color("75868a"))

static func tackle(c:CanvasItem,x:float,rail_y:float,h:float,flag:=false,tint:=Color("c9c2aa"))->void:
	var top:=rail_y-h*.071
	if flag:
		var w:=h*.433
		c.draw_texture_rect_region(Steel,Rect2(x-w*.5,top,w,h),TROLLEY,tint)
		return
	# 其余工位只有裸钩。绳从电机两侧下到滑轮，滑轮上方不再重画第二段横梁。
	var width:=h*.43
	c.draw_texture_rect_region(Steel,Rect2(x-width*.5,top,width,h*.295),Rect2(616,287,298,205),tint)
	for dir in [-1.,1.]:
		var dx:float=dir*h*.04
		c.draw_line(Vector2(x+dx,top+h*.27),Vector2(x+dx,top+h*.65),Color("141817"),2.1,true)
		c.draw_line(Vector2(x+dx-.6,top+h*.28),Vector2(x+dx-.6,top+h*.65),Color("9a9179"),.81,true)
	c.draw_texture_rect_region(Fittings,Rect2(x-h*.115,top+h*.58,h*.23,h*.42),Rect2(1226,477,117,207),tint)

static func winch(c:CanvasItem,x:float,y:float,h:float,tint:=Color("afae9e"))->void:
	var w:=h*.57
	c.draw_texture_rect_region(Steel,Rect2(x-w*.5,y-h,w,h),DRUM,tint)

static func windlass(c:CanvasItem,y:float)->void:
	# 左侧暗门有自己的手轮。锚链从门楣下交给右侧的导轮，绕开值班册的翻页范围。
	var x:=CHAIN_PULLEY
	var lug:=y-121.
	var seat:=Vector2(x,lug)
	rail(c,x-17.,x+16.,lug-1.)
	c.draw_texture_rect_region(QUAY,Rect2(CHAIN_INLET,lug,x-CHAIN_INLET,121.-CHAIN_CLEARANCE),LINKS,Color("b3b4a9"))
	c.draw_line(seat,seat+Vector2(0.,41.),Color("161919"),3.8,true)
	c.draw_line(seat+Vector2(-1.,0.),seat+Vector2(-1.,41.),Color("74604a"),1.,true)
	c.draw_texture_rect_region(Steel,Rect2(seat-Vector2(8,7),Vector2(16,15)),Rect2(636,292,84,83),Color("b5a68e"))
	winch(c,CHAIN_DRUM,y,DRUM_HEIGHT,Color("acb3a9"))

static func service(c:CanvasItem)->void:
	# 门宽最大 79。卷筒靠左固定在门柱前，吊索进楣上的导轮，门扇和把手不被挡住。
	var x:=-58.
	rail(c,-81.,59.,-116.)
	c.draw_texture_rect_region(Steel,Rect2(x-11,-126,33,23),Rect2(616,287,298,205),WEATHER)
	c.draw_line(Vector2(x+4.,-104),Vector2(x+4.,-55),Color("12191a"),3.,true)
	c.draw_line(Vector2(x+3.,-104),Vector2(x+3.,-55),Color("947352"),1.,true)
	winch(c,x,0.,62.,Color("d4bf96"))
