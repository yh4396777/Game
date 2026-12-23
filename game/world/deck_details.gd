extends RefCounted
## 夹层的旧用途按车站顺序编排。上下两条路共用工种，廊内有墙窗，廊外露出屋架。
const Roads=preload("res://raid/avenues.gd")
const Marks=preload("res://world/waymarks.gd")
const Hall=preload("res://art/galleries.png")
const Dock=preload("res://art/apron.png")
const Port=preload("res://art/port.png")
const Harbor=preload("res://art/far.png")
const Works=preload("res://art/mill.png")
const Stops:=[
	"布布仓布仓潮潮渠渠布潮炉仓潮廊讯",
	"仓廊吊潮炉炉炉塔仓讯吊轨吊仓炉轨",
	"炉塔仓讯轨吊炉仓炉轨吊轨廊讯仓轨",
	"布布仓仓布戏廊布廊廊布戏讯廊廊塔",
	"吊布讯讯炉讯廊吊潮潮布讯潮讯潮潮"
]
const STEEL:=Color("635f51")
const IRON:=Color("17212a")
const DYE:=Color(1.66,.63,.53)

static func trade(line:int,index:int) -> String:
	return Stops[line][floori(index/float(Roads.SPAN))]

static func lining(line:int,index:int,seed_value:int) -> Array:
	var alternate:=seed_value%3
	match trade(line,index):
		"戏","廊":
			return [Hall,Rect2(1,771,1533,246)] if alternate else [Marks.Windows,Rect2(1,260,1533,236)]
		"布":
			return [Marks.Windows,Rect2(2,515,1530,238)] if alternate else [Hall,Rect2(0,6,1534,230)]
		"轨","渠":
			return [Hall,Rect2(2,260,1531,238)] if alternate else [Marks.Deck,Rect2(2,768,1530,249)]
		"炉","吊","塔":
			return [Works,Rect2(4,244+alternate*44,1660,345)] if alternate else [Marks.Windows,Rect2(0,0,1536,247)]
		"讯","潮":
			return [Marks.Deck,Rect2(0,258 if alternate else 7,1536,242)]
	return [Marks.Deck,Rect2(3,770 if alternate else 516,1530,245)]

static func _frame(c:Node2D,w:float,h:float,shade:Color) -> void:
	for side:int in [-1,1]:
		var x:=side*w
		Marks._bar(c,Vector2(x,0),Vector2(x,-h),7.,STEEL)
		Marks._bar(c,Vector2(x,-h+25),Vector2(x-side*29,-h),4.,STEEL)
	Marks._bar(c,Vector2(-w-4,-h),Vector2(w+4,-h),9.,STEEL)
	c.draw_texture_rect_region(Marks.Walk,Rect2(-w-5,-h-5,w*2+10,10),Rect2(17,303,739,58),shade)

static func _opening(c:Node2D,kind:String,w:float,h:float,seed_value:int,tone:Color) -> void:
	# 外港水线、灯火和旧隧道在窗后。内层窗框留出真正透光的开口。
	var window:=Rect2(16-w,7-h,2*w-32,h-36)
	var sea:=kind in ["潮","渠","讯"]
	var atlas:Texture2D=Hall
	var src:=Rect2(55 if seed_value%2 else 911,258,564,247)
	if sea:
		atlas=Port if seed_value%3 else Harbor
		src=Rect2(41+seed_value%1002,373,572,358)
	elif kind in ["炉","吊","塔","仓"]:
		atlas=Works if seed_value%2 else Harbor
		src=Rect2(27+seed_value%837,94 if seed_value%2 else 235,749,408)
	elif kind=="布" or (kind=="廊" and seed_value%2):
		src=Rect2(73+seed_value%824,0,535,240)
	c.draw_rect(window.grow(4),IRON)
	c.draw_texture_rect_region(atlas,window,src,Color("7893a2") if sea else tone)
	for bar:int in [1,2,3]:
		var x:=window.position.x+window.size.x*bar*.25
		Marks._bar(c,Vector2(x,window.position.y),Vector2(x,-29),3.,STEEL)
	Marks._bar(c,Vector2(window.position.x-7,-28),Vector2(window.end.x+7,-28),6.,STEEL)

static func _cloth(c:Node2D,w:float,h:float,stage:bool,variant:int) -> void:
	if stage:
		# 捆在侧台的帷幕分开垂下，帷幕背后是旧席位，留出正中演员出场的空处。
		if variant%3:
			c.draw_texture_rect_region(Marks.Furnish,Rect2(-71,-60,142,60),Rect2(20,35,478,272),Color("916963"))
		else:
			c.draw_texture_rect_region(Dock,Rect2(-60,-58,120,58),Rect2(7,87,481,384),Color("b58769"))
		var gather:=43.+variant%29
		for d:int in [-1,1]:
			var x:float=d*(w-6.)
			var pin:float=x-17*d
			Marks._panel(c,Marks.Cloth,Marks.FABRIC,[x,-h,x-d*gather,-h,pin-9*d,-43,pin+7*d,-43],DYE)
			Marks._panel(c,Marks.Cloth,Marks.FABRIC,[pin+7*d,-43,pin-9*d,-43,x-42*d,-6,x,-4],DYE.darkened(.17))
			Marks._bar(c,Vector2(pin-10,-43),Vector2(pin+10,-43),4.,Color("c69a5a"))
		for i in 5:
			var at:=Vector2((i-2)*18,-h+10)
			c.draw_circle(at,2.,Color("e3b675"),true,-1,true)
			Marks._glow(c,at,Vector2(24,17),Color("efb67255"))
	else:
		for i in 5:
			var x:float=(i-2)*w*.35
			var end:float=-h+39+posmod(variant+i*13,46)
			var tint:Color=[Color(1.18,1.85,2.11),Color(1.92,1.61,1.03),DYE][(i+variant)%3]
			Marks._panel(c,Marks.Cloth,Marks.FABRIC,[x-12,-h+3,x+11,-h+3,x+16,end,x-10,end-3],tint)
			c.draw_line(Vector2(x-10,end-6),Vector2(x+16,end-3),Color("bead8a"),1.)
		c.draw_texture_rect_region(Dock,Rect2(-55,-46,92,46),Rect2(205,84,283,384),Color("b2a397"))

static func _rig(c:Node2D,kind:String,w:float,h:float,variant:int,tone:Color) -> void:
	match kind:
		"吊":
			var single:=variant%2==0
			var atlas:Texture2D=Marks.Salvage if single else Dock
			var cut:=Rect2(1048,343,484,343) if single else Rect2(1013,541,519,447)
			c.draw_texture_rect_region(atlas,Rect2(-w,-h-6,2*w,h*.83),cut,tone)
			c.draw_texture_rect_region(Dock,Rect2(-w+5,-43,87,43),Rect2(495,196,539,293),tone)
		"炉":
			var source:=Rect2(6,354,493,324) if variant%2 else Rect2(527,366,497,300)
			c.draw_texture_rect_region(Marks.Salvage,Rect2(-105,-92,181,92),source,tone)
			c.draw_texture_rect_region(Dock,Rect2(42,-48,84,48),Rect2(1027,98,501,383),tone.darkened(.16))
		"讯","塔","渠":
			if kind=="讯":
				for i in 3:
					var dx:=i*18-18
					c.draw_texture_rect_region(Marks.Deck,Rect2(dx-8,-91,16,91),Rect2(14,525,66,203),tone)
					c.draw_circle(Vector2(dx,-90),5.,IRON)
					c.draw_circle(Vector2(dx,-90),3.,Color("778d87"))
				for side:int in [-1,1]:
					c.draw_polyline([Vector2(side*w,-h),Vector2(side*w*.45,-83),Vector2(side*18,-90)],IRON,2.,true)
			else:
				for side:int in [-1,1]:
					var x:=side*50.
					Marks._bar(c,Vector2(x,0),Vector2(x,-82),9.,STEEL)
					Marks._bar(c,Vector2(x,-41),Vector2(-x,0),5.,STEEL)
				c.draw_texture_rect_region(Marks.Deck,Rect2(-66,-105,132,68),Rect2(445,243,604,252),tone)
				for v in [-105,-91,-43]: Marks._bar(c,Vector2(-68,v),Vector2(68,v),5.,STEEL)
		"潮":
			if variant%2:
				c.draw_texture_rect_region(Marks.Quay,Rect2(-w+9,-65,108,65),Rect2(13,523,608,462),tone)
				c.draw_texture_rect_region(Marks.Quay,Rect2(w-73,-105,56,105),Rect2(688,451,309,566),tone.lightened(.16))
			else:
				c.draw_texture_rect_region(Marks.Quay,Rect2(-w+4,-68,w*2-8,68),Rect2(9,13,1518,415),tone)
		"仓":
			c.draw_texture_rect_region(Dock,Rect2(-w+23,-94,133,94),Rect2(10,573,481,394),tone)
			c.draw_texture_rect_region(Marks.Quay,Rect2(12,-62,101,62),Rect2(13,523,608,462),tone.darkened(.13))
		"廊","轨":
			if kind=="廊":
				c.draw_texture_rect_region(Marks.Furnish,Rect2(-64,-h+8,115,57),Rect2(542,692,456,305),tone)
				c.draw_texture_rect_region(Marks.Furnish,Rect2(53,-74,64,74),Rect2(1093,343,350,337),tone)
			c.draw_texture_rect_region(Marks.Furnish,Rect2(-103,-54,137,54),Rect2(20,35,478,272),tone)

static func bay(c:Node2D,lane:int,index:int,left:float,right:float,y:float,under:bool,stairs:bool,tone:Color) -> void:
	var stop:=trade(lane,index)
	var variant:=hash([lane,index])&0xffff
	var clear:=index%Roads.SPAN in [15,16,17,18,47,48,49,50]
	# 工位、街坊和岗哨保留中部；梯口的两侧不加假门和可攀的立杆。
	if stairs or right-left<480.: return
	var margin:=143.+variant%39
	var w:=115.+variant%17
	var h:=124.+variant%8
	var shade:=tone.lightened(.15)
	for side in 2:
		var x:=left+margin if side==0 else right-margin
		if clear:
			w=86.
			x=left+105 if side==0 else right-105
			if side==variant%2: continue
		elif side==variant%2:
			x+=(-1. if side else 1.)*(122.+variant%238)
		c.draw_set_transform(Vector2(x,y))
		if not clear and (side==0 or stop in ["轨","渠"]):
			if under or stop in ["戏","廊","轨"] or (stop=="潮" and variant%3==0):
				_opening(c,stop,w,h,variant+side,tone)
			_frame(c,w,h,shade)
		if clear:
			if stop in ["潮","吊","渠","仓"]:
				c.draw_texture_rect_region(Marks.Quay,Rect2(-55,-64,110,64),Rect2(13,523,608,462),shade)
			else:
				c.draw_texture_rect_region(Dock,Rect2(-55,-65,110,65),Rect2(18,91,468,381),shade)
		elif side==0 and stop in ["布","戏"]: _cloth(c,w,h,stop=="戏",variant)
		elif side==0 or stop in ["潮","炉","塔"]:
			_rig(c,stop,w,h,variant+side,shade)
		elif stop in ["轨","戏","廊","布"]:
			c.draw_texture_rect_region(Dock,Rect2(-62,-63,126,63),Rect2(7,87,481,384),tone)
		else:
			c.draw_texture_rect_region(Marks.Quay,Rect2(-94,-54,188,54),Rect2(9,13,1518,415),tone)
		c.draw_set_transform(Vector2.ZERO)

## 回到梯口的那一侧逐段多绑一道布结。海蓝布朝西，赭红布朝东，布尾顺着去向。
static func ties(c:Node2D,at:Vector2,dir:int,distance:int) -> void:
	var tint:=DYE if dir>0 else Color(.92,2.11,2.58)
	c.draw_set_transform(at)
	Marks._bar(c,Vector2(0,3),Vector2(0,-73),5.,STEEL)
	for i in 3-distance:
		var y:=-62.+i*10.
		Marks._panel(c,Marks.Cloth,Marks.FABRIC,[-4,y-4,5,y-4,4,y+4,-4,y+4],tint.lightened(.16))
		Marks._panel(c,Marks.Cloth,Marks.FABRIC,[0,y-4,dir*22,y+3,dir*16,y+7,0,y+2],tint)
		c.draw_line(Vector2(0,y-3),Vector2(dir*22,y+2),Color("eed7a6b8"),1.,true)
	if distance==0:
		c.draw_texture_rect_region(Marks.Furnish,Rect2(-14,-82,28,22),Rect2(616,338,313,336),Color("c7b58d"))
		Marks._glow(c,Vector2(0,-65),Vector2(69,47),Color("ffc2765f"))
	c.draw_set_transform(Vector2.ZERO)
