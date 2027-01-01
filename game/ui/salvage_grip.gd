extends RefCounted
## 两处着力点取自同一台机架。直接抓料头，或先慢慢松开夹住它的旧件。
const T=preload("res://ui/theme.gd")
const Sheet=preload("res://art/harbor_salvage.png")
const Parts=preload("res://art/loose_parts.gd")
const Rack=preload("res://world/rack_parts.gd")

# 机件的握点、可握宽高和轻拆动作，按原画坐标量取。料头复用街面的卡口。
const LATCHES:={
	"canvas":[Vector2(336,160),Vector2(51,39),"慢摇放布"],
	"camera":[Vector2(631,170),Vector2(40,42),"松开侧扣"],
	"winch":[Vector2(1049,200),Vector2(54,42),"慢摇放绳"],
	"saw":[Vector2(1391,106),Vector2(69,53),"先挪开锯"],
	"vise":[Vector2(334,492),Vector2(37,137),"拧松钳口"],
	"sewing":[Vector2(654,421),Vector2(51,84),"转轮退针"],
	"punch":[Vector2(977,389),Vector2(52,51),"压住扳杆"],
	"fan":[Vector2(1394,461),Vector2(73,40),"松开滤盖"],
	"cart":[Vector2(232,949),Vector2(51,44),"拨开搭扣"],
	"float":[Vector2(628,837),Vector2(45,69),"松开绳结"],
	"spool":[Vector2(1046,908),Vector2(60,39),"慢摇放线"],
	"cells":[Vector2(1335,849),Vector2(53,33),"拧松接头"]
}
# 原画上曲柄与机架的分界、轴心、木把。只转这一件，不挪整座架子。
const CRANKS:={
	"canvas":[310.,Vector2(314,120),Rect2(321,150,37,22)],
	"winch":[1007.,Vector2(1022,95),Rect2(1027,187,50,25)],
	"spool":[1006.,Vector2(1017,835),Rect2(1026,895,51,25)]
}
# 台面、转轴和可动上臂的交界。锯从木板一端抬起，打票机的压臂反向下落。
const ARMS:={
	"saw":[Vector2(1262,134),Vector2(1265,131),-.18],
	"punch":[Vector2(869,451),Vector2(880,456),.28]
}
const CENTRE:=Vector2(542,437)
const ASIDE:=Rect2(438,377,342,342)
var style:String
var kind:String
var loose:bool
var _src:Rect2
var _rack:Rect2
var _scale:float
var part:Rect2
var latch:Rect2

# 斜着伸出锯架的木板两侧是空的。控件和直接按取共用轮廓，留少许手指余量。
class Board extends Button:
	func _has_point(local:Vector2)->bool:
		if not Rect2(Vector2.ZERO,size).has_point(local): return false
		var uv:=local/size
		return uv.y>=.48-.64*uv.x and uv.y<=1.41-uv.x

func _init(frame:String,source:Rect2,piece:String,aside:bool)->void:
	style=frame
	kind=piece
	loose=aside
	_src=source
	_scale=(388. if loose else 546.)/maxf(source.size.x,source.size.y)
	var extent:=source.size*_scale
	_rack=Rect2(CENTRE-extent*.5,extent)
	var fit:Array=Rack.FITS[style]
	var middle:Vector2=_place(fit[0])
	var span:float=fit[1]*_scale
	if loose:
		_rack.position-=Vector2(113,70)
		middle=ASIDE.get_center()
		span=ASIDE.size.x
	else:
		var grip:Array=LATCHES[style]
		latch=_around(_place(grip[0]),grip[1]*_scale)
	var cut:Vector2=Parts.CUTS[kind].size
	part=_around(middle,cut*(span/maxf(cut.x,cut.y))+Vector2(12,12))
	# 端子和电池挨得很近，把上沿的容错像素让给铜螺帽。
	if not loose and style=="cells": part=part.grow_side(SIDE_TOP,minf(0.,part.position.y-latch.end.y-8.))

func _place(at:Vector2)->Vector2:
	return _rack.position+(at-_src.position)*_scale

func _around(at:Vector2,extent:Vector2)->Rect2:
	# 小窗下细螺帽与弹簧也要能握住。
	var size:=extent.max(Vector2(78,70))
	return Rect2(at-size*.5,size)

func verb()->String:
	return LATCHES[style][2]

func _pin(progress:float)->Vector2:
	var pivot:Vector2=CRANKS[style][1]
	var phase:=TAU*progress*2.
	return _place(pivot+Vector2(10.*sin(phase),(LATCHES[style][0].y-pivot.y)*cos(phase)))

func _angle(progress:float)->float:
	return ARMS[style][2]*smoothstep(0.,.55,progress)

func on_grip(at:Vector2,slow:bool,progress:float)->bool:
	# 可以把手留在起点，也可以跟着正在转的木把或抽出的原件走。
	if loose: return part.grow(12.).has_point(at)
	if slow:
		if part.has_point(at): return false
		if latch.grow(16.).has_point(at): return true
		if T.reduced: return false
		if style in CRANKS: return _around(_pin(progress)+Vector2(30.*_scale,0),latch.size).grow(27.).has_point(at)
		if style in ARMS:
			var pivot:=_place(ARMS[style][1])
			return latch.grow(16.).has_point(pivot+(at-pivot).rotated(-_angle(progress)))
		return false
	if latch.has_point(at): return false
	if part.grow(16.).has_point(at): return true
	if T.reduced: return false
	var travel:Vector2=Rack.FITS[style][2]*_scale*smoothstep(.04,.55,progress)
	var lift:=smoothstep(.49,.94,progress)
	var to:=Vector2(_rack.get_center().x+76,_rack.end.y-30)
	var current:Vector2=(part.get_center()+travel).lerp(to,lift)-Vector2(0,42.*sin(lift*PI))
	return _around(current,part.size).grow(16.+lift*37.).has_point(at)

func _crank(c:CanvasItem,progress:float,tone:Color)->void:
	var drive:Array=CRANKS[style]
	var left:=Rect2(_src.position,Vector2(drive[0]-_src.position.x,_src.size.y))
	c.draw_texture_rect_region(Sheet,Rect2(_rack.position,left.size*_scale),left,tone)
	if style!="canvas":
		var seam:=215. if style=="winch" else 924.
		var foot:=Rect2(left.end.x,seam,_src.end.x-left.end.x,_src.end.y-seam)
		c.draw_texture_rect_region(Sheet,Rect2(_place(foot.position),foot.size*_scale),foot,tone)
	crank(c,_place(drive[1]),_pin(progress),_scale,drive[2])

# 铁臂随垂直投影收短，轴套留在机上，木握把平移。都取自原画上各自的五金。
static func crank(c:CanvasItem,hub:Vector2,pin:Vector2,k:float,wood:Rect2)->void:
	var joint:=k*minf(1.,wood.size.x/50.)
	var tint:=Color(1.21,1.14,1.07)
	c.draw_set_transform(hub,(pin-hub).angle()-PI*.5)
	c.draw_texture_rect_region(Sheet,Rect2(-9.*joint,0,18.*joint,hub.distance_to(pin)),Rect2(1013,111,18,74),tint)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect_region(Sheet,Rect2(hub-Vector2(15,22)*joint,Vector2(39,39)*joint),Rect2(1007,73,39,39),tint)
	c.draw_texture_rect_region(Sheet,Rect2(pin-Vector2(10,10)*joint,Vector2(20,22)*joint),Rect2(1013,190,20,22),tint)
	var size:=wood.size*k
	c.draw_texture_rect_region(Sheet,Rect2(pin+Vector2(6.*joint,-size.y*.5),size),wood,tint)

func _arm(c:CanvasItem,progress:float,tone:Color)->void:
	var seam:Vector2=ARMS[style][0]
	var pivot:Vector2=ARMS[style][1]
	var top:=Rect2(_src.position,seam-_src.position)
	var base:=Rect2(_src.position.x,seam.y,_src.size.x,_src.end.y-seam.y)
	var arm:=Rect2(seam.x,_src.position.y,_src.end.x-seam.x,top.size.y)
	Rack.base(c,style,base,Rect2(_place(base.position),base.size*_scale),tone)
	c.draw_texture_rect_region(Sheet,Rect2(_rack.position,top.size*_scale),top,tone)
	c.draw_set_transform(_place(pivot),_angle(progress),Vector2.ONE*_scale)
	c.draw_texture_rect_region(Sheet,Rect2(arm.position-pivot,arm.size),arm,Color(1.26,1.19,1.12))
	c.draw_set_transform(Vector2.ZERO)

func _vise(c:CanvasItem,progress:float,tone:Color)->void:
	var body:=Rect2(_src.position,Vector2(313.,_src.size.y))
	Rack.base(c,style,body,Rect2(_rack.position,body.size*_scale),tone)
	var phase:=TAU*progress
	var shaft:=_place(Vector2(333,466))
	var axis:=Vector2(4.*sin(phase),78.*cos(phase))*_scale
	var top:=shaft-axis*.4
	var bottom:=shaft+axis
	c.draw_line(top,bottom,Color("291e18"),10.*_scale,true)
	c.draw_line(top,bottom,Color("97795e"),5.*_scale,true)
	var nut:=Rect2(313,450,43,32)
	c.draw_texture_rect_region(Sheet,Rect2(_place(nut.position),nut.size*_scale),nut,tone)
	var cap:=Rect2(322,536,24,23)
	for end in [top,bottom]:
		c.draw_texture_rect_region(Sheet,Rect2(end-cap.size*_scale*.5,cap.size*_scale),cap,Color(1.32,1.26,1.2))

# 从原画按同一纹理坐标补一层局部受光，保持周围木纹、漆皮与边缘透明度。
func _light(c:CanvasItem,focus:bool,working:bool,progress:float)->void:
	var at:Vector2=LATCHES[style][0]
	var size:Vector2=LATCHES[style][1]*.72
	var level:=1.72 if focus else 1.27
	if working:
		level+=.55*progress
		if not T.reduced: at.y+=sin(TAU*progress*2.)*size.y*.3
	var tint:=Color(level,level*.94,level*.83)
	var pts:=PackedVector2Array([_place(at)])
	var colors:=PackedColorArray([tint])
	var uv:=PackedVector2Array([at/Sheet.get_size()])
	var indices:=PackedInt32Array()
	for n in 21:
		var edge:=at+Vector2.from_angle(TAU*n/20.)*size
		edge=edge.clamp(_src.position+Vector2.ONE,_src.end-Vector2.ONE)
		pts.append(_place(edge))
		colors.append(Color(tint,0.))
		uv.append(edge/Sheet.get_size())
		if n>0: indices.append_array([0,n,n+1])
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),indices,pts,colors,uv,PackedInt32Array(),PackedFloat32Array(),Sheet.get_rid())

func paint(c:CanvasItem,focus:int,index:int,progress:float)->void:
	var slow:=index==1
	var lit:=focus==0 or index==0
	var back:=Color.WHITE.darkened(.1+.35*smoothstep(.48,.94,progress))
	var tint:=Color(1.12,1.09,1.04) if lit else Color.WHITE
	if T.reduced and index>=0: tint=Color.WHITE*lerpf(.84,1.14,progress)
	# 贴墙的阴影只取机座，转臂离开后不在起点留一道黑色的把手。
	var fixed:=_src
	if style in CRANKS: fixed.size.x=CRANKS[style][0]-fixed.position.x
	elif style=="vise": fixed.size.x=313.
	elif style in ARMS:
		fixed.position.y=ARMS[style][0].y
		fixed.size.y=_src.end.y-fixed.position.y
	var shadow:=Rect2(_place(fixed.position)+Vector2(-12,11),fixed.size*_scale)
	c.draw_texture_rect_region(Sheet,shadow,fixed,Color(.01,.01,.01,.43))
	T.shade(c,Rect2(_rack.position.x-33.,_rack.end.y-30.,_rack.size.x+66.,86.),Vector2(.5,.5),.98)
	if loose:
		Rack.base(c,style,_src,_rack,Color("686865"))
		var item:=ASIDE
		Parts.draw(c,kind,Rect2(item.position+Vector2(-13,12),item.size),Color(0,0,0,.71))
		if index==0 and not T.reduced: item.position+=Vector2(9,-14)
		Parts.draw(c,kind,item,tint)
		return
	var moving:=slow and not T.reduced
	if moving and style in CRANKS: _crank(c,progress,back)
	elif moving and style in ARMS: _arm(c,progress,back)
	elif moving and style=="vise": _vise(c,progress,back)
	else:
		Rack.base(c,style,_src,_rack,back)
		_light(c,focus==1,slow,progress)
	Rack.in_place(c,style,_src,_rack,kind,tint,progress,T.reduced)
