extends Control
## 旧楼消防剖面。原图、铅笔记号和鼠标命中区共用同一张随手展开的纸。

signal chosen(id: String)

const T = preload("res://ui/theme.gd")
const NOTES=preload("res://fonts/SurveyMarks.ttf")
const Pencil=preload("res://ui/charcoal.gd")
const SHEET := Vector2(1100,660)
const BLUE := T.PEN
const FAINT := Color("20364283")
const RED := Color("862421")
const BASE := 552.0

# 纸纤维、潮斑与折缝随纸移动，不在 CPU 上逐帧生成纹理。
const PAPER := """
shader_type canvas_item;
render_mode unshaded;
float seed(vec2 p) {
    vec3 k = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
    k += dot(k,k.yzx+33.33);
    return fract((k.x+k.y)*k.z);
}
float grain(vec2 p) {
    vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
    vec2 i = floor(p);
    return mix(mix(seed(i),seed(i+vec2(1.,0.)),f.x),
               mix(seed(i+vec2(0.,1.)),seed(i+1.),f.x),f.y);
}
float fold(float d) {
    return ((step(0.,d)-0.60)*0.105*exp(-abs(d)*0.11)
            +0.095*exp(-abs(d)*0.97)-0.026*exp(-abs(d)*0.024));
}
void fragment() {
    vec2 p = UV * vec2(1180.,740.) - 40.;
    vec2 dist = min(p,vec2(1100.,660.)-p);
    float cloud = grain(p/88.);
    float dust = grain(p/5.);
    float fiber = seed(floor(p*1.55));
    float edge = min(min(dist.x,dist.y),dist.x+dist.y-6.);
    edge = min(edge,p.y+1100.-p.x-36.)-3.8*grain(p/18.)-1.9*dust-0.9*fiber;
    float seam = 1.7*grain(p/19.) + 0.8*dust;
    float wash = fold(p.x-363.+seam) + fold(733.-p.x+seam) + fold(p.y-331.+seam);
    float ring = length((p-vec2(981.,546.))*vec2(1.,1.07))+5.*cloud+dust;
    float stain = (1.-smoothstep(0.,5.,abs(ring-79.)))*0.11*grain(p/17.);
    float fray = 1.-smoothstep(0.,27.,edge);
    float mottling = (cloud-0.5)*0.073+(dust-0.5)*0.041+(fiber-0.5)*0.060;
    vec3 paper = mix(vec3(0.57,0.615,0.62),vec3(0.845,0.852,0.819),
                     clamp(1.-length((p-vec2(448.,309.))/884.),0.,1.));
    paper += wash+mottling - vec3(0.78,1.,1.2)*(stain+fray*(0.07+0.07*dust));
    float shadow = 0.62*smoothstep(-33.,2.,edge+0.027*(p.y-330.));
    float inside = smoothstep(-0.65,0.65,edge);
    COLOR = vec4(mix(vec3(0.02,0.017,0.012),paper,inside),mix(shadow,1.,inside));
}
"""

var game
var _sheet := Node2D.new()
var _ink := Node2D.new()
var _pencil := Node2D.new()
var _labels := {}
var _selected := ""
var _elapsed := 0.0
var _stroke := 0.0

func setup(host) -> void:
	game = host
	size = Vector2(1600,900)
	hide()
	add_child(_sheet)
	var page := ColorRect.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.position = Vector2(-40,-40)
	page.size = SHEET + Vector2(80,80)
	var shader := Shader.new()
	shader.code = PAPER
	var paper := ShaderMaterial.new()
	paper.shader = shader
	page.material = paper
	_sheet.add_child(page)
	_sheet.add_child(_ink)
	_sheet.add_child(_pencil)
	_ink.draw.connect(_print_chart)
	_pencil.draw.connect(_mark)

const Landmarks=preload("res://world/shop_landmarks.gd")
const Keys=preload("res://ui/keymap.gd")
const LABEL_PAD:=24
const LABEL_GAP:=12
const LEFT:=138.
const WALL:=885.
const EDGE:=1040.
const FIXTURES:=["door","handbench","delivery","till","bed","kitchen","galley","to_street","shelf","closet_home","store","records","build","cold","sealed","tank","office"]

# 剖面按场景里的落脚点画。物品、客人、委托和状态都在实物旁看。
var _points:Dictionary={}
var _levels:Array[int]=[]
var _pitch:=101.
var _steps:=Vector2.ZERO
var _pen:=BLUE
var _soft:=FAINT
var _red:=RED
var _lid_up:=false

func open() -> void:
	_elapsed=0.
	_stroke=0.
	_pen=Color("101715") if T.deep else BLUE
	_soft=Color(_pen,.67 if T.deep else .42)
	_red=Color("611c17") if T.deep else RED
	_arrange()
	_selected=""
	mouse_default_cursor_shape=CURSOR_ARROW
	show()
	_process(0)
	_ink.queue_redraw()
	_pencil.queue_redraw()

func _process(delta:float)->void:
	if not visible: return
	_elapsed+=delta
	if _elapsed<=.26+delta:
		var lift:=0. if T.reduced else pow(1.-minf(1.,_elapsed/.20),3)
		_sheet.rotation=-.025+lift*.039
		_sheet.position=size*.5-(SHEET*.5).rotated(_sheet.rotation)+Vector2(7,28)*lift
		_sheet.modulate.a=1.-.62*lift
	if _stroke<1.:
		_stroke=1. if T.reduced else minf(1.,_stroke+delta*4.9)
		_pencil.queue_redraw()

func _x(world_x:float)->float:
	return 149.+(world_x-245.)*.695

func _floor(level:int)->float:
	return BASE-_pitch*_levels.find(level)

func _player()->Vector2:
	return Vector2(_x(game.s.feet.x),_floor(game.s.level)-11.)

func _pin(id:String)->Vector2:
	return Vector2(_x(_points[id][0]),_floor(_points[id][1])-15.)

func _caption(id:String)->String:
	return _points[id][2]

func _note(id:String,short_name:="")->void:
	var place:Array=game.world.places.get(id,[])
	if place.is_empty() or place[1] not in _levels: return
	_points[id]=[place[0],place[1],short_name if short_name!="" else place[2]]

func _shop()->void:
	var s=game.s
	_note("door")
	_note("till")
	_note("kitchen","副柜")
	_note("shelf","主柜" if s.flow.stage=="trading" else "")
	_note("handbench")
	if not _points.has("handbench"): _note("build")
	_note("bed","卧室")
	_note("records","唱机")
	_note("closet_home")
	_note("roof_access","外梯")
	_note("store")
	_note("waterworks")
	# 第一笔整箱订单后，铁箱和雨棚在场景里一直可认，领完货也不会消失。
	if Landmarks.has_box(s):
		_points.delivery=[Landmarks.DELIVERY_FOOT.x,1,"雨棚"]
		_lid_up=Landmarks.arrived(s)>0
	if not s.flow.modern: _note("yard","后院")
	# 扩建出来的空层只保留一个固定参照，整排设备的名字和工况不抄上纸。
	for level in _levels:
		if _points.values().any(func(point): return point[1]==level): continue
		var object:=""
		for id in s.facilities.units:
			var u:Dictionary=s.facilities.units[id]
			if u.level!=level or not game.world.places.has(id) or s.facilities.Catalog.layer(u.plan)!="floor": continue
			if object=="" or u.x<s.facilities.units[object].x: object=id
		if object!="":
			var u:Dictionary=s.facilities.units[object]
			var kind:="储物柜" if u.plan in s.facilities.Catalog.STORAGE else ("蒸烤炉" if u.plan=="stove" else "机台")
			_points[object]=[u.x,level,kind]

func _building()->void:
	var h=game.s.harbor
	# 当地剖面只有本楼的实物。邻楼名称、货箱内容、所缺零件和证人不写进来。
	for id in ["to_street","exit","shortcut_home","cold","office","galley","phone","unload","manifest","sealed","tank"]:
		var short_name:String={"to_street":"街门","exit":"出口","shortcut_home":"近路","phone":"电话","manifest":"旧磅房"}.get(id,"")
		_note(id,short_name)
	for id:String in game.world.places:
		if id.begins_with("vertical_") and h.Vertical.ROUTES.has(h.area):
			_note(id,h.Vertical.ROUTES[h.area].name)
	match h.area:
		"factory": _note("district_event","料闸")
		"subway": _note("broker","旧货摊")
		"office": _note("counterfeit","样品柜")
		"scrapyard": _note("circuit","拆机台")
		"club": _note("vault","酒柜")
		"fringe": _note("district_event","中继台")

func _column(id:String)->int:
	var x:=_pin(id).x
	if id in ["roof_access","delivery","yard"] or x>WALL: return 2
	return 0 if x<_steps.x else 1

# 字号固定，先在同一段楼板里排开文字。楼梯两边各自留边，空间不足时保留先记下的地标。
func _line_labels(ids:Array,level:int,first:float,last:float)->void:
	var left:=first
	var widths:={}
	for id in ids:
		var width:=ceilf(T.story().get_string_size(_caption(id),HORIZONTAL_ALIGNMENT_LEFT,-1,T.px(T.BODY)).x)+LABEL_PAD
		if left+width<=last:
			widths[id]=width
			left+=width+LABEL_GAP
	var row:=widths.keys()
	row.sort_custom(func(a,b):return _points[a][0]<_points[b][0])
	var right:=last
	left=first
	var mid:=_floor(level)-_pitch*.652
	for id in row:
		var width:float=widths[id]
		var x:=maxf(left,_pin(id).x-width*.5)
		_labels[id]=Rect2(x,mid-26,width,52)
		left=x+width+LABEL_GAP
	row.reverse()
	for id in row:
		var box:Rect2=_labels[id]
		box.position.x=minf(box.position.x,right-box.size.x)
		_labels[id]=box
		right=box.position.x-LABEL_GAP

func _arrange()->void:
	_labels.clear()
	_points.clear()
	_levels.clear()
	_lid_up=false
	var s=game.s
	for level in 4:
		if s.flow.floor_open(s,level): _levels.append(level)
	_pitch=404./_levels.size()
	var stairs:Vector2=game.world.building.FLAT if s.away() else game.world.building.SHOP
	_steps=Vector2(_x(stairs.x),_x(stairs.y))
	if s.away(): _building()
	else: _shop()
	for level in _levels:
		var columns:=[[],[],[]]
		for id:String in _points:
			if _points[id][1]==level: columns[_column(id)].append(id)
		_line_labels(columns[0],level,LEFT+12,_steps.x-12)
		_line_labels(columns[1],level,_steps.y+12,WALL-10)
		_line_labels(columns[2],level,WALL+8,EDGE)

func _nearest(level:int,x:float)->String:
	var result:=""
	var best:=INF
	for id:String in _labels:
		var rect:Rect2=_labels[id]
		var d:=absf(rect.get_center().x-x)+absf(_points[id][1]-level)*1500
		if d<best:
			result=id
			best=d
	return result

func _select(id:String)->void:
	if not _labels.has(id) or id==_selected: return
	_selected=id
	_stroke=0.
	_pencil.queue_redraw()

func key(code:int)->void:
	if not visible: return
	if code in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER] or Keys.resolve(code) in [KEY_M,KEY_E]:
		chosen.emit("")
		return
	if _labels.is_empty(): return
	var current:=_selected if _labels.has(_selected) else _nearest(game.s.level,_player().x)
	var here:int=_points[current][1]
	match code:
		KEY_W,KEY_UP,KEY_S,KEY_DOWN:
			var dir:=1 if code in [KEY_W,KEY_UP] else -1
			for i in range(1,_levels.size()+1):
				var row:=_levels[wrapi(_levels.find(here)+i*dir,0,_levels.size())]
				var next:=_nearest(row,_labels[current].get_center().x)
				if _points[next][1]==row:
					_select(next)
					return
		KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT:
			var dir:=1 if code in [KEY_D,KEY_RIGHT] else -1
			var ids:=_labels.keys().filter(func(id):return _points[id][1]==here)
			_select(ids[wrapi(ids.find(current)+dir,0,ids.size())])

func _gui_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton or ev is InputEventMouseMotion): return
	var p: Vector2 = _sheet.transform.affine_inverse()*ev.position
	var over := ""
	for id: String in _labels:
		if _labels[id].has_point(p) or p.distance_squared_to(_pin(id))<=19*19:
			over = id
			break
	if ev is InputEventMouseMotion:
		mouse_default_cursor_shape = CURSOR_ARROW if over.is_empty() else CURSOR_POINTING_HAND
		if ev.relative.length_squared()>0: _select(over)
	elif ev.pressed:
		accept_event()
		if ev.button_index==MOUSE_BUTTON_RIGHT:
			chosen.emit("")
		elif ev.button_index==MOUSE_BUTTON_LEFT and (over!="" or not Rect2(Vector2.ZERO,SHEET).has_point(p)):
			chosen.emit("")

func _draw() -> void:
	var frame:=preload("res://world/night_frame.gd").backdrop(self)
	draw_rect(frame,Color("0609115c"))
	for side in [0,1]:
		var start := frame.position.x if side==0 else frame.end.x
		var end: float = start + (1-2*side)*490
		var dark := Color("03070bc4")
		var clear := Color(dark,0)
		draw_polygon(PackedVector2Array([Vector2(start,frame.position.y),Vector2(end,frame.position.y),Vector2(end,frame.end.y),Vector2(start,frame.end.y)]),
			PackedColorArray([dark,clear,clear,dark]))

func _text(label:String,p:Vector2,px:int,tint:Color,written:=false)->void:
	var size_px:=T.px(px)
	var face:Font=NOTES if written else T.print_face()
	var extent:=face.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px)
	var baseline:=(face.get_ascent(size_px)-face.get_descent(size_px))*.5
	_ink.draw_string(face,p+Vector2(-extent.x*.5,baseline),label,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,tint)

func _line(x:float,y:float,u:float,v:float,w:=1.,color:=Color.TRANSPARENT)->void:
	_ink.draw_line(Vector2(x,y),Vector2(u,v),_pen if color==Color.TRANSPARENT else color,w,true)

func _print_chart()->void:
	var s=game.s
	_text(s.harbor.title() if s.away() else "雾港杂货铺",Vector2(217,61),T.TITLE,_pen,not s.away())
	_text("楼层图",Vector2(964,61),T.BODY,_red,true)
	Pencil.line(_ink,Vector2(908,87),Vector2(1016,83),_red,1.75)
	Pencil.line(_ink,Vector2(930,91),Vector2(1001,86),Color(_red,.5),1.)
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(1059,4),Vector2(1096,41),Vector2(1056,47)]),Color("3429144b"))
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(1060,4),Vector2(1096,40),Vector2(1059,42)]),Color("ded0ae"))
	_structure()
	for id:String in _labels:
		var box:Rect2=_labels[id]
		var p:=box.get_center()
		var foot:=_pin(id)
		_text(_caption(id),p,T.BODY,_pen)
		var icon:=id in FIXTURES
		var top:=foot.y-(24. if icon else 0.)
		if p.y+26.<top: _line(p.x,p.y+22,foot.x,top,1.4,_soft)
		if icon: _landmark(id,Vector2(foot.x,foot.y+11))
		else: _ink.draw_circle(foot,3.7,_pen)
	_margins()

func _structure()->void:
	var s=game.s
	var first:=_floor(_levels[0])
	var cap:=first-_pitch*_levels.size()
	# 只有扩建后才画新增楼层。楼梯两端与现场落脚点使用相同的横向比例。
	_roofline(cap-7,s.harbor.area if s.away() else "")
	_line(LEFT-18,cap-7,WALL+19,cap-7,2)
	_line(LEFT-9,cap,WALL+10,cap,5)
	_line(LEFT,cap,LEFT,first,6)
	_line(WALL,cap,WALL,first,6)
	for level in _levels:
		var y:=_floor(level)
		var here:bool=s.level==level
		var mark_y:=y-_pitch*.652
		_text(["B1","1F","2F","3F"][level],Vector2(88,mark_y),T.BODY,_red if here else _pen,true)
		if here: Pencil.line(_ink,Vector2(61,mark_y+24),Vector2(117,mark_y+20),_red,2.4)
		_line(LEFT-2,y,_steps.x if level!=_levels.front() else WALL+3,y,4)
		_line(_steps.y,y,WALL+3,y,4)
		_line(LEFT+1,y+5,WALL-1,y+5,1,_soft)
		if level!=_levels.back(): _staircase(y)
		if _labels.keys().any(func(id): return _points[id][1]==level and _column(id)==2):
			_line(WALL,y,EDGE,y,3)
			_line(WALL,y+4,EDGE-3,y+4,1,_soft)
			for x in range(int(WALL)+12,int(EDGE)-6,22): _line(x,y+4,x-6,y+10,1,_soft)
		if not s.away():
			_plant(level,y)
		if not _labels.keys().any(func(id): return _points[id][1]==level and _column(id)==1):
			_window(y)
	if not s.away() and _labels.has("roof_access"):
		var end_y:float=_labels.roof_access.position.y-7
		for x in [911,920]: _line(x,cap,x,end_y,2,_soft)
		for y in range(int(cap)+6,int(end_y),9): _line(911,y,920,y,1.5,_soft)
	_line(63,first+12,1037,first+12,1,_soft)
	for x in range(72,1035,10): _line(x,first+13,x-7,first+21,1,_soft)

# 对照楼外实景的屋脊、烟道和吊具。只画当前这栋楼，保留建筑的辨认特征。
func _roofline(y:float,area:String)->void:
	match area:
		"depot":
			for i in 4:
				var x:=LEFT+187*i
				_line(x,y,x+141,y-27,2.)
				_line(x+141,y-27,x+187,y,2.)
				for n in 4: _line(x+141+n*9,y-22+n*5,x+133+n*9,y-1,2.,_soft)
		"factory","ferry":
			var mill:=area=="factory"
			for i in 2:
				var x:float=_x((451 if mill else 297)+i*(68 if mill else 47))
				var top:=y-(37-i*9 if mill else 25)
				_ink.draw_rect(Rect2(x,top,18,y-top),_pen,false,2.,true)
				_line(x-3,top,x+21,top,2.4)
				for h in range(8,int(y-top),10): _line(x,top+h,x+18,top+h,1,_soft)
			var left:=460 if mill else 302
			var span:=38 if mill else 33
			var count:=9 if mill else 11
			var height:=13 if mill else 22
			_line(left-7,y-height,left+count*span+7,y-height,2)
			for i in count:
				var x:=left+i*span
				_line(x,y-height,x,y,2)
				if mill: _line(x,y-height,x+12,y-1,1.5,_soft)
				else:
					_line(x+span/2.,y-height,x+span/2.,y,1,_soft)
					_line(x,y-11,x+span,y-11,1,_soft)
			_line(left+count*span,y-height,left+count*span,y,2)
		"fringe","scrapyard":
			var crane:=area=="scrapyard"
			for x in [276,600]:
				for side in [-1,1]:
					_line(x+side*29,y,x,y-34,1.6)
					_line(x+side*48,y,x,y-28,1,_soft)
					if not crane:
						_line(x+side*14,y-17,x-side*23,y-7,1.3,_soft)
						_line(x,y-31,x,y-43,1.8)
			if crane:
				_line(198,y-34,730,y-34,4)
				_ink.draw_rect(Rect2(650,y-37,27,9),_pen)
				for x in [654,673]: _line(x,y-28,664,y-18,1.5)
				_ink.draw_arc(Vector2(664,y-13),5.,-.5*PI,PI,16,_pen,2.,true)
		"subway":
			var arc:=PackedVector2Array()
			for i in 41:
				var angle:=i*PI/40.
				var p:=Vector2(510-374*cos(angle),y-33*sin(angle))
				arc.append(p)
				if i%2==1: _line(p.x,p.y,p.x,y,1.6,_soft)
			_ink.draw_polyline(arc,_pen,2.3,true)
			_line(182,y-14,839,y-14,1.7)
		"office","apartment":
			if area=="office":
				for rect:Rect2 in [Rect2(518,y-20,220,20),Rect2(599,y-35,100,15),Rect2(225,y-10,142,10)]:
					_ink.draw_rect(rect,_pen,false,2.,true)
					for x in range(int(rect.position.x)+5,int(rect.end.x),9): _line(x,rect.position.y+2,x,rect.end.y-1,1.25,_soft)
			else:
				_ink.draw_rect(Rect2(162,y-20,130,20),_pen,false,2.,true)
				for i in 5: _line(171,y-16+3*i,210,y-16+3*i,1.2,_soft)
				_line(325,y-13,867,y-13,1.6)
				for x in range(325,868,36): _line(x,y-13,x,y,1.2)
		_:
			var height:=23 if area=="club" else 16
			_line(128,y,180,y-height,2.)
			_line(180,y-height,834,y-height,2.)
			_line(834,y-height,895,y,2.)
			for i in 31: _line(184+i*21,y-height,141+i*24.6,y,1,_soft)
			if area.is_empty():
				for x in [211,756]:
					_ink.draw_rect(Rect2(x,y-29,25,13),_pen,false,2.,true)
					_line(x-3,y-30,x+28,y-30,2)
					_line(x+11,y-31,x+11,y-36,4)

func _staircase(y:float)->void:
	var run:=(_steps.y-_steps.x)/14
	var rise:=_pitch/14
	for i in 14:
		var x:=_steps.y-i*run
		var top:=y-i*rise
		_line(x,top,x,top-rise,1.6)
		_line(x,top-rise,x-run,top-rise,1.6)
		if i%4==0: _line(x,top-rise,x,top-rise-15,1,_soft)
	_line(_steps.y+4,y+3,_steps.x-3,y-_pitch+6,1.2,_soft)
	_line(_steps.y,y-rise-15,_steps.x+run,y-_pitch-15,1.5,_soft)

func _window(y:float)->void:
	var a:=minf(_pitch*.5,76.)
	var x:=_steps.y+(WALL-_steps.y)*.5-36
	var lower:=y-22
	_ink.draw_rect(Rect2(x,lower-a,72,a),_soft,false,1.3,true)
	for i in [24,48]: _line(x+i,lower-a,x+i,lower,1.1,_soft)
	_line(x,lower-a*.63,x+72,lower-a*.63,1.2,_soft)
	for i in [0,48]: _line(x+4+i,lower-a+12,x+11+i,lower-a+5,1,_soft)
	_line(x-6,lower+3,x+79,lower+3,1.5,_soft)

# 工位只留一道侧影。小件排成一溜，供人回想摆放的位置，不抄设备名和生产状态。
func _plant(level:int,y:float)->void:
	for unit in game.s.facilities.units.values():
		if unit.level!=level or game.s.facilities.Catalog.layer(unit.plan)!="floor": continue
		var x:=_x(unit.x)
		var width:=minf(25.,game.s.facilities.Catalog.placed_width(unit.plan,unit.tier,unit.has("purchase"),level,unit.x)*.47)
		if _labels.keys().any(func(id):return _points[id][1]==level and absf(_pin(id).x-x)<36.): continue
		var tall:bool=unit.plan in game.s.facilities.Catalog.STORAGE
		var h:=23. if tall else 14.
		_ink.draw_rect(Rect2(x-width*.5,y-h,width,h-3),_soft,false,1.,true)
		_line(x-width*.5,y-h+4,x+width*.5,y-h+4,1,_soft)
		for i in range(3,int(width)-2,4): _line(x-width*.5+i,y-h+6,x-width*.5+i-2,y-5,.85,_soft)

func _landmark(id:String,p:Vector2)->void:
	_ink.draw_set_transform(p)
	match id:
		"shelf","store","sealed":
			_line(-19,1,-19,-27,2)
			_line(19,1,19,-27,2)
			for y in [-24,-13,-2]: _line(-22,y,22,y,1.65)
			for x in [-15,-7,7]:
				_line(x,-14,x,-21,4)
				_line(x,-21,x,-23,2)
			_ink.draw_rect(Rect2(-13,-10,12,7),_pen,false,1.4,true)
			_line(5,-6,13,-6,6,_soft)
		"closet_home","cold","tank":
			_ink.draw_rect(Rect2(-12,-29,24,28),_pen,false,1.8,true)
			_line(-15,-30,15,-30,2)
			_line(-9,-1,-9,2,2)
			_line(9,-1,9,2,2)
			if id=="closet_home":
				_line(0,-28,0,-2,1.4)
				for d in [-4,4]: _line(d,-17,d,-11,1.8)
			else:
				_line(-12,-20,12,-20,1.7)
				_line(-8,-17,-8,-7,2)
		"records","build","office":
			_line(-20,-14,20,-14,2.5)
			for x in [-16,16]: _line(x,-13,x,1,2)
			_line(-16,-7,16,-7)
			_ink.draw_rect(Rect2(-11,-20,22,6),_pen,false,1.6,true)
			if id=="records":
				_line(-10,-20,-14,-29,1.8)
				_line(-14,-29,6,-29,1.6)
				_line(6,-29,11,-20,1.6)
			else:
				_line(-5,-23,12,-23,2.2)
				_line(-7,-26,14,-26,1.5)
		"door","to_street":
			_line(-14,2,-14,-31,2)
			_line(14,2,14,-31,2)
			_line(-17,-32,17,-32,2.3)
			_line(-17,-28,17,-28,1)
			_ink.draw_rect(Rect2(-10,-25,20,24),_pen,false,1.3,true)
			_line(-9,-13,10,-13)
			_line(0,-25,0,-13)
			_line(-8,-17,-3,-22,.95,_soft)
			_ink.draw_circle(Vector2(6,-10),1.4,_pen)
			_line(-18,0,18,0,2)
		"delivery":
			# 雨棚的斜撑，铁箱的铰链和扣环。
			_line(-30,-31,21,-31,2)
			_line(-23,-25,28,-25,2)
			for x in range(-30,22,6): _line(x,-31,x+7,-25,1.3)
			_line(-23,-24,-23,1,1.6)
			_line(-23,-14,-13,-24,1.4)
			_ink.draw_rect(Rect2(-12,-14,26,13),_pen,false,1.7,true)
			_ink.draw_rect(Rect2(-12,-22 if _lid_up else -17,26,8 if _lid_up else 3),_pen,false,1.5,true)
			_line(-8,-13,-8,-3)
			_line(10,-13,10,-3)
			if _lid_up:
				_ink.draw_rect(Rect2(-7,-16,8,9),_red)
			else: _ink.draw_rect(Rect2(-1,-14,4,5),_pen)
		"handbench":
			# 灯臂朝着左侧的台钳，台面与右侧抽屉分开。
			_line(-25,-14,26,-14,2.4)
			for x in [-20,19]: _line(x,-13,x,1,2.2)
			_line(4,-13,4,-4)
			_line(4,-4,19,-4)
			_line(9,-9,14,-9,1.8)
			_line(17,-15,20,-30,1.7)
			_line(20,-30,7,-33,1.7)
			_ink.draw_circle(Vector2(20,-30),2,_pen)
			_ink.draw_colored_polygon(PackedVector2Array([Vector2(5,-33),Vector2(9,-31),Vector2(9,-25),Vector2(-1,-29)]),_pen)
			_line(1,-25,-3,-20,1,_soft)
			_line(5,-23,3,-19,1,_soft)
			_ink.draw_rect(Rect2(-20,-19,12,4),_pen)
			_line(-22,-20,-22,-10,1.4)
			_line(-24,-10,-20,-10,1.4)
		"bed":
			_line(-24,-22,-24,1,2)
			_line(-23,-12,23,-12,2)
			_line(-23,-6,23,-6,1.4)
			_line(23,-15,23,1,2)
			_line(-23,-17,-12,-17,3)
			for x in range(1,20,4): _line(x,-11,x-2,-7,1,_soft)
		"till","galley","kitchen":
			_ink.draw_rect(Rect2(-17,-17,34,16),_pen,false,1.5,true)
			_line(-20,-18,20,-18,2)
			_line(-16,-13,16,-13)
			_line(0,-13,0,0)
			_line(-3,-11,-3,-7)
			_line(3,-11,3,-7)
			if id=="till" and game.s.day.shop=="open":
				_line(6,-18,6,-26,2)
				_ink.draw_rect(Rect2(-3,-29,19,6),_pen)
			else:
				for x in [-13,-3,7]: _ink.draw_rect(Rect2(x,-25,8,6),_pen,false,1.3,true)
	_ink.draw_set_transform(Vector2.ZERO)

func _margins()->void:
	# 铅笔沿着折边留几处丈量痕，不在图上写人证、委托或广播答案。
	for i in 31:
		var x:=786.+i*8
		_line(x,609,x,599 if i%5 else 591,1,_soft)
	_line(786,609,1026,609,1.4,_soft)
	for x in [136,390,639]:
		_line(x,583,x,614,1,_soft)
		_line(x-4,604,x+5,594,1,_soft)
	_line(128,599,649,599,1,_soft)

func _mark()->void:
	var p:=_player()
	_pencil.draw_circle(p,12,Color("e1d8bf"))
	_pencil.draw_colored_polygon(PackedVector2Array([p+Vector2(-9,8),p+Vector2(0,-12),p+Vector2(9,8),p+Vector2(0,5)]),_red)
	if not _labels.has(_selected): return
	var box:Rect2=_labels[_selected]
	var foot:=_pin(_selected)
	var lead:=box.get_center()+Vector2(0,25 if T.large else 21)
	var end:=foot-Vector2(0,24 if _selected in FIXTURES else 0)
	if end.y>lead.y+3:
		Pencil.line(_pencil,lead,lead.lerp(end,_stroke),Color(_red,.85),1.8)
	var ring:=PackedVector2Array()
	for i in range(1+ceili(_stroke*64)):
		var angle:=1.29+i*.106
		var v:=Vector2((box.size.x*.5+1.7*sin(angle*3))*cos(angle),(27 if T.large else 22)*sin(angle)+sin(angle*4))
		ring.append(box.get_center()+v.rotated(-.06)+Vector2(i*.077-2,0))
	if ring.size()>1:
		_pencil.draw_polyline(ring,Color(_red,.95),2.65,true)
		_pencil.draw_polyline(Transform2D(0,Vector2(1.6,-1.55))*ring,Color(_red,.42),1.25,true)
