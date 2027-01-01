extends RefCounted
## 门框、活动页、闩杆、压在杆上的铁鼻分开。落手位置和绘制都用同一组门缝与裂口。
const STOCK=preload("res://art/gates/latch.png")
const BAR:=Rect2(35,76,1468,116)
const GUIDE:=Rect2(204,276,174,492)
const KNOB:=Rect2(637,282,190,468)
const KEEPER:=Rect2(1035,257,309,511)
const TIMBER:=Rect2(39,822,651,155)
const IRON:=Rect2(751,837,734,141)
const TRAVEL:=153.
const PUSH:=119.
const PULL:=Vector2(-TRAVEL,0.)
const GUIDE_CENTRES:=[-742.,-99.]
const STRAP:=Rect2(-46,-126,92,252)
const SOCKET:=Rect2(17,-123,135,246)
# 1600 × 900 视口。seam 是门边，y 是闩芯，beam 的上下界是横档的实际边缘。
const DOORS:={
	"laundry":{"face":preload("res://art/gates/laundry.png"),"seam":1339.,"y":328.,"beam":Rect2(0,601,1335,179),"split":649.},
	"turntable":{"face":preload("res://art/gates/turntable.png"),"seam":1400.,"y":377.,"beam":Rect2(0,682,1359,77),"split":729.},
	"loom":{"face":preload("res://art/gates/loom.png"),"seam":1359.,"y":381.,"beam":Rect2(0,581,1356,159),"split":714.},
	"trestle":{"face":preload("res://art/gates/trestle.png"),"seam":1327.,"y":315.,"beam":Rect2(0,664,1322,116),"split":712.}
}

static func ball(door:Dictionary)->Vector2:
	return Vector2(door.seam-326.,door.y+138.)

static func tip(door:Dictionary)->Vector2:
	return Vector2(door.seam-204.,door.y+20.)

static func lever(at:Vector2,force:float)->Vector2:
	return at+Vector2(-295,0).rotated(-.10-force*.52)

static func hit(door:Dictionary,front:bool,pos:Vector2)->String:
	var base:=Vector2(door.seam,door.y)
	var grip:="pry" if front else "bolt"
	if Rect2(base-Vector2(852,51),Vector2(913,102)).has_point(pos) or SOCKET.has_point(pos-base): return grip
	for x in GUIDE_CENTRES:
		if STRAP.has_point(pos-base-Vector2(x,0)): return grip
	if not front:
		var knob:=ball(door)
		if Rect2(knob-Vector2(65,155),Vector2(130,226)).has_point(pos): return "bolt"
		return ""
	var pivot:=tip(door)
	if Geometry2D.get_closest_point_to_segment(pos,pivot,lever(pivot,0.)+Vector2(-74,9)).distance_to(pos)<63.: return "pry"
	if door.beam.grow(19.).has_point(pos): return "smash"
	return ""

static func _part(c:CanvasItem,r:Rect2,source:Rect2,tint:Color,drop:=10.)->void:
	c.draw_texture_rect_region(STOCK,Rect2(r.position+Vector2(drop*.48,drop),r.size),source,Color(0,0,0,.72))
	c.draw_texture_rect_region(STOCK,r,source,tint)

static func _hardware(c:CanvasItem,origin:Vector2,back:bool,force:float,light:bool,tool:String,torn:float,pressure:float)->void:
	var slide:=PULL*force
	var brass:=Color(1.21,1.19,1.13) if light else Color(.99,.96,.90)
	var cold:=Color(.83,.93,1.) if light else Color(.65,.75,.84)
	# 闩舌和弯把同动。左侧两道闩鼻固定在门扇上，右侧闩座固定在门框上。
	var rod:=origin+slide
	c.draw_set_transform(origin,0.)
	for n in 13:
		var x:=-836.-fmod(38.*n,142.)
		var y:=sin(n*2.7)*24.
		c.draw_line(Vector2(x,y),Vector2(x+36.+cos(n)*22.,y+sin(n)),Color("bba58430"),1.1,true)
	c.draw_set_transform(rod,torn*.034)
	_part(c,Rect2(-832,-36,981,72),BAR,cold.lightened(.14),13.)
	if back:
		_part(c,Rect2(-364,-7,76,185),KNOB,brass,18.)
	else:
		# 外侧没有把手，只能顶住轴肩。短木板和金属片的窄端在同一个吃力点。
		_part(c,Rect2(-256,-58,54,116),KEEPER,brass,6.)
	c.draw_set_transform(origin)
	for x in GUIDE_CENTRES:
		var rect:=Rect2(STRAP.position+Vector2(x,0),STRAP.size)
		_part(c,rect,GUIDE,cold,6.)
	if not back and tool!="":
		# 手把先随压力转动，再带动沉重的闩杆。握点移到行程尽头时仍能看见闩舌推进。
		c.draw_set_transform(origin+Vector2(-204,20)+slide,-.10-force*.24-pressure*.28)
		var wood:=tool=="plank"
		var box:=Rect2(-386,-55,408,91) if wood else Rect2(-386,-36,408,79)
		_part(c,box,TIMBER if wood else IRON,brass,18.)
	if not back:
		c.draw_set_transform(rod)
		_part(c,Rect2(-219,-49,42,108),GUIDE,brass,4.)
	c.draw_set_transform(Vector2.ZERO)

# 闭合时使用完整底画。压弯横档时两端仍钉在框上，接缝处分开。
static func _bend(c:CanvasItem,d:Dictionary,amount:float,slide:Vector2)->void:
	var r:Rect2=d.beam
	var at:=Vector2(d.split,r.get_center().y)
	var size:=Vector2(1600,900)
	var tone:=Color(1.15,1.12,1.06)
	var weight:=smoothstep(0.,1.,amount)
	var broken:=smoothstep(1.,1.29,amount)
	if weight>0.:
		var ratio:Vector2=d.face.get_size()/size
		var back:=Rect2(r.position*ratio-Vector2(0,r.size.y*ratio.y+6.),r.size*ratio)
		c.draw_texture_rect_region(d.face,Rect2(r.position+slide,r.size),back,Color("7a8288"))
	for side in [-1.,1.]:
		var edge:=Vector2(0. if side<0. else r.end.x,at.y)
		var pts:=PackedVector2Array([Vector2(edge.x,r.position.y)])
		for i in 9:
			var mark:=float(i)/8.
			pts.append(Vector2(d.split+(1.-mark*2.)*29.+sin(i*5.)*11.,r.position.y+r.size.y*mark))
		pts.append(Vector2(edge.x,r.end.y))
		var uv:=PackedVector2Array()
		for p in pts: uv.append(p/size)
		c.draw_set_transform(edge+slide,-side*(weight*.021+broken*.23),Vector2(1.-broken*.085,1.))
		for i in pts.size(): pts[i]-=edge
		c.draw_polygon(pts,PackedColorArray([tone]),uv,d.face)
		if broken>0.: c.draw_polyline(pts.slice(1,10),Color(Color("d6b88a"),broken*.74),2.,true)
	c.draw_set_transform(Vector2.ZERO)

static func paint(c:CanvasItem,id:String,back:bool,active:String,focus:String,amount:float,tool:String,opened:=0.,pressure:=0.)->void:
	var d:Dictionary=DOORS[id]
	var broken:=active=="smash"
	var open:=smoothstep(.04,1.,opened)
	var split:=smoothstep(.02,.53,opened) if broken else 0.
	var x:float=d.seam
	var size:=Vector2(1600,900)
	var ratio:Vector2=d.face.get_size()/size
	var slide:=Vector2(0,-open*922.) if id=="loom" else Vector2(-open*(x+130.),0.)
	c.draw_texture_rect_region(d.face,Rect2(x,0,1600-x,900),Rect2(Vector2(x,0)*ratio,Vector2(1600-x,900)*ratio))
	c.draw_texture_rect_region(d.face,Rect2(slide,Vector2(x,900)),Rect2(Vector2.ZERO,Vector2(x,900)*ratio))
	if (focus=="smash" or broken) and not back:
		_bend(c,d,amount+split*.32 if broken else 0.,slide)
	# 旋转木板时以门页为基准。控件本身保持静止，不能挪动命中面。
	var origin:=Vector2(x,d.y)
	_hardware(c,origin+slide,back,0. if broken else amount,focus in ["bolt","pry"],tool,split,pressure)
	if split>0.:
		# 撞裂横档时，闩舌仍咬着扯下的闩座。门框只留下四处破损的螺孔。
		for dx in [42,125]:
			for dy in [-93,94]:
				var p:=origin+Vector2(dx,dy)
				c.draw_circle(p,9.,Color("27190d"),true,-1.,true)
				c.draw_arc(p,10.,.2,2.4,13,Color("b58159"),2.,true)
		c.draw_set_transform(origin+slide,split*.14)
		_part(c,SOCKET,KEEPER,Color("c8ced0"),8.)
		c.draw_set_transform(Vector2.ZERO)
	else: _part(c,Rect2(origin+SOCKET.position,SOCKET.size),KEEPER,Color("c8ced0"),8.)
