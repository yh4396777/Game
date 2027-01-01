extends Control
## 脚点是实物贴桌的位置。下列部件都取自同一张原画，用各自的轴和导轨运动。
const T=preload("res://ui/theme.gd")
const ART=preload("res://art/foley_instruments.png")
const TABLE=preload("res://art/sort_bench.png")
const METAL=preload("res://art/till.png")
const TRAVEL=Rect2(158,219,843,208)
const HUB=Vector2(0,-98)
const ROLL=110.
const SOLE:=[44.,37.,26.,38.,73.,17.,78.]
const CUT:=[
	Rect2(45,9,349,434),Rect2(521,25,285,409),Rect2(1026,7,168,434),Rect2(1384,61,377,357),
	Rect2(33,472,375,394),Rect2(448,445,427,428),Rect2(896,500,424,340),Rect2(1438,447,231,431)]
const ORIGIN:=[
	Vector2(223,433),Vector2(664,418),Vector2(1109,428),Vector2(1541,405),
	Vector2(222,854),Vector2(662,863),Vector2(1108,823),Vector2(1550,858)]
const SCALE:=[98./252.,.324,.361,.286,.422,.397,.404,.219]
const AXLE=Vector2(223,181)
var fan_phase:=0.
var slat_lift:=-1.
var settling:=0.
var _mask:Image

func point(x:float,y:float) -> Vector2:
	var pos:=TRAVEL.position+Vector2(x,y)*TRAVEL.size*.001
	pos.x=TRAVEL.get_center().x+(pos.x-TRAVEL.get_center().x)*(.88+y*.00012)
	return pos

func place(pos:Vector2) -> Array:
	var y:=clampf((pos.y-TRAVEL.position.y)/TRAVEL.size.y,0.,1.)
	var x:=.5+(pos.x-TRAVEL.get_center().x)/TRAVEL.size.x/(.88+y*.12)
	return [clampi(roundi(x*1000),0,1000),roundi(y*1000)]

func depth(y:float) -> float:
	return .76+y*.00035

# 唱机从右侧提手拿起，箱身向左展开，避开前排扇罩。
func _anchor(n:int) -> Vector2:
	return ORIGIN[n]+Vector2(153,14) if n==6 else ORIGIN[n]

func touches(n:int,offset:Vector2)->bool:
	if n==0 and offset.distance_to(HUB)<66.: return true
	if n==4 and offset.y> -22. and offset.y<=6. and absf(offset.x)<34.: return true
	var pixel:Vector2=_anchor(n)+offset/SCALE[n]
	if not CUT[n].has_point(pixel): return false
	if _mask==null: _mask=ART.get_image()
	if not _mask or _mask.is_empty(): return true
	# 给杯耳、伞柄和细铁丝留几像素的落指余地，不挡住前后交叠的物件。
	for delta in [Vector2.ZERO,Vector2(10,0),Vector2(-10,0),Vector2(0,10),Vector2(0,-10)]:
		var q:Vector2=pixel+delta
		if CUT[n].has_point(q) and _mask.get_pixelv(Vector2i(q)).a>.36: return true
	return false

func _contact(pos:Vector2,r:float)->void:
	for i in 6:
		var k:=1.-i*.15
		draw_set_transform(pos-Vector2(4.*k,0),0,Vector2(1.,.19))
		draw_circle(Vector2.ZERO,r*k,Color(0.,.012,.018,.24),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func board() -> void:
	var xy:=PackedVector2Array([Vector2(146,149),Vector2(1014,149),Vector2(1116,469),Vector2(40,469)])
	var uv:=PackedVector2Array([Vector2(.13,.11),Vector2(.68,.11),Vector2(.68,.76),Vector2(.13,.76)])
	draw_polygon(xy,PackedColorArray([Color("a2acb6"),Color("89919b"),Color("f3dab2"),Color("d6c8b2")]),uv,TABLE)
	var light:=PackedVector2Array([Vector2(.56,.22),Vector2(.15,.22),Vector2(.15,.62),Vector2(.56,.62)])
	draw_polygon(xy,PackedColorArray([Color("00000000"),Color("95786949"),Color("c4b19861"),Color("00000000")]),light,TABLE)
	draw_texture_rect_region(METAL,Rect2(40,469,1076,17),Rect2(32,310,1398,30),Color("8e8171"))
	draw_line(Vector2(40,469),Vector2(1116,469),Color("c1baa190"),1.6)
	for n in 5:
		var left:=point(0,n*250.)
		var right:=point(1000,n*250.)
		draw_line(left-Vector2(52,0),left-Vector2(31,0),Color("c1baa190"),1.4)
		draw_line(right+Vector2(31,0),right+Vector2(52,0),Color("c1baa190"),1.4)
	T.text(self,"远",141,197,T.px(T.CAPTION),T.PAPER)
	T.text(self,"近",71,448,T.px(T.CAPTION),T.PAPER)
	var wire:=Curve2D.new()
	wire.add_point(Vector2(349,484),Vector2.ZERO,Vector2(72,-9))
	wire.add_point(Vector2(475,450),Vector2(-41,-2),Vector2(33,2))
	wire.add_point(Vector2(566,457),Vector2(-35,10))
	draw_polyline(wire.get_baked_points(),Color("101518"),6.,true)
	draw_polyline(wire.get_baked_points(),Color("777568"),1.4,true)

func microphone()->void:
	var base:=Vector2(596,458)
	_contact(base,33.)
	draw_texture_rect_region(ART,Rect2(base+(CUT[7].position-ORIGIN[7])*SCALE[7],CUT[7].size*SCALE[7]),CUT[7])

func prop(n:int,base:Vector2,k:float,age:float,active:bool,hover:bool,force:int,progress:float)->void:
	var moving:=age>=0. and not T.reduced
	var gain:=.42+force*.0058
	var strength:=exp(-age*3.2)*gain if moving else 0.
	var tilt:=0.
	match n:
		1: tilt=sin(25.*age)*strength*.22
		2: tilt=sin(11.*age)*strength*.045
		3: tilt=sin(38.*age)*strength*.095
		5: tilt=sin(16.*age)*strength*.074
	var pivot:=_anchor(n)
	var seat:Vector2=base+(ORIGIN[n]-pivot)*SCALE[n]*k
	var shade:Rect2=CUT[n]
	var shadow_scale:Vector2=Vector2(1.,.20)*SCALE[n]*k
	var shadow_pos:Vector2=seat+Vector2(8,6)*k+(shade.position-ORIGIN[n])*shadow_scale
	draw_texture_rect_region(ART,Rect2(shadow_pos,shade.size*shadow_scale),shade,Color("00000080"))
	_contact(seat,SOLE[n]*k*1.32)
	if active or hover:
		var mark:=PackedVector2Array()
		for j in 23:
			var curve:=Vector2.from_angle(.2+j*(PI-.4)/22.)*Vector2(SOLE[n]+13.,11.)
			mark.append(seat+(curve+Vector2(0,3))*k)
		draw_polyline(mark,T.GOLD if active else T.SOFT,1.9,true)
	var scale_factor:float=SCALE[n]*k
	draw_set_transform(base-pivot.rotated(tilt)*scale_factor,tilt,Vector2.ONE*scale_factor)
	match n:
		0: _fan()
		1:
			_whole(n)
			if moving:
				for i in 3:
					var bean:=Vector2(618+40*i,135+6*(i%2))
					_disk(bean,Vector2(14,12),0.,Vector2(10*sin(age*18.),-17*absf(sin(age*28.+i)))*strength)
		4: _shutter(strength,age)
		5:
			_slice(Rect2(586,668,100,205))
			_slice(Rect2(449,445,425,226),Vector2(662,646),sin(age*23.)*strength*.052)
		6: _deck(progress if moving else -1.)
		_: _whole(n)
	draw_set_transform(Vector2.ZERO)

func _whole(n:int)->void:
	draw_texture_rect_region(ART,CUT[n],CUT[n])

# 部件坐标均采用原图像素。旋转只作用于所截取的部件，底架与支点不动。
func _piece(vertices:PackedVector2Array,pivot:=Vector2.ZERO,turn:=0.,shift:=Vector2.ZERO,tint:=Color.WHITE)->void:
	var dst:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var tex_size:=ART.get_size()
	for v in vertices:
		dst.append(pivot+(v-pivot).rotated(turn)+shift)
		uv.append(v/tex_size)
	draw_polygon(dst,PackedColorArray([tint]),uv,ART)

func _slice(rect:Rect2,pivot:=Vector2.ZERO,turn:=0.,shift:=Vector2.ZERO)->void:
	_piece(PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]),pivot,turn,shift)

func _disk(mid:Vector2,radii:Vector2,turn:=0.,shift:=Vector2.ZERO)->void:
	var xy:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in 40:
		var r:=i*TAU/40.
		xy.append(mid+shift+Vector2.from_angle(r+turn)*radii)
		uv.append((mid+Vector2.from_angle(r)*radii)/ART.get_size())
	draw_polygon(xy,PackedColorArray([Color.WHITE]),uv,ART)

func _fan()->void:
	_slice(Rect2(92,336,250,107))
	_slice(Rect2(206,211,34,128))
	_disk(AXLE,Vector2(63,63))
	# 原图铜叶、护网和底座分层。手握轴外的铜叶可以沿任意方向转动。
	var blade:=PackedVector2Array([Vector2(212,172),Vector2(157,148),Vector2(128,131),Vector2(111,109),
		Vector2(112,89),Vector2(125,70),Vector2(145,62),Vector2(166,65),Vector2(184,79),Vector2(202,111),Vector2(219,159)])
	for j in 4:
		_piece(blade,AXLE,fan_phase+j*PI*.5,Vector2.ZERO,Color.WHITE.darkened(.08*(j%3)))
		var rim:=PackedVector2Array()
		for i in 19: rim.append(AXLE+Vector2.from_angle((18*j+i)*TAU/72.)*176.)
		for i in range(18,-1,-1): rim.append(AXLE+Vector2.from_angle((18*j+i)*TAU/72.)*144.)
		_piece(rim)
	for i in 8: _slice(Rect2(76,177,130,7),AXLE,i*PI*.25)
	_disk(AXLE,Vector2(31,31))

func _shutter(strength:float,age:float)->void:
	var lift:=slat_lift if slat_lift>=0. else maxf(settling,absf(sin(age*5.))*strength*ROLL)
	var distance:float=lift/SCALE[4]
	var opening:=Rect2(78,536,286,314)
	draw_texture_rect_region(TABLE,opening,Rect2(1240,224,310,360),Color("434348"))
	# 一片片收进顶梁，叶片间距不因升降而改变。两根木轨和上轴留在原处。
	var source:=Rect2(78,536+distance,286,314-distance)
	_slice(source,Vector2.ZERO,0.,Vector2(0,-distance))
	_slice(Rect2(34,535,50,330))
	_slice(Rect2(359,535,49,330))
	_slice(Rect2(34,469,375,79))
	var rail:=Rect2(80,822-distance,283,30)
	draw_texture_rect_region(ART,rail,Rect2(80,822,283,30))
	var grip:=Rect2(179,808-distance,86,40)
	draw_texture_rect_region(ART,grip,Rect2(1070,706,59,46))

func _deck(progress:float)->void:
	_whole(6)
	if progress<0: return
	var turn:=progress*TAU
	_disk(Vector2(1085,606),Vector2(46,28),turn)
	# 唱头在臂端放下，贴槽向里走，松开后抬起。圆盘的轴心与木箱保持静止。
	var head:=PackedVector2Array([Vector2(1160,630),Vector2(1207,606),Vector2(1228,602),Vector2(1216,635),
		Vector2(1193,655),Vector2(1177,661),Vector2(1164,648)])
	var uv:=PackedVector2Array()
	for pt in head: uv.append(Vector2(2170.-pt.x,pt.y)/ART.get_size())
	draw_polygon(head,PackedColorArray([Color.WHITE]),uv,ART)
	var lever:=.28*maxf(0.,1.-progress*6.)+.13*sin(progress*PI)
	_piece(head,Vector2(1225,609),lever)
