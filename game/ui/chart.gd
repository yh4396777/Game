extends Control
## 旧楼消防剖面。原图、铅笔记号和鼠标命中区共用同一张随手展开的纸。

signal chosen(id: String)

const T = preload("res://ui/theme.gd")
const SHEET := Vector2(1100,660)
const BLUE := T.PEN
const FAINT := Color("20364283")
const RED := Color("862421")
const BASE := 552.0
const RISE := 101.0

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

func open() -> void:
	_elapsed = 0.0
	_stroke = 0.0
	_arrange()
	_selected = game.world.goal
	if not _labels.has(_selected): _selected = game.world.guide()
	if not _labels.has(_selected): _selected = _nearest(game.s.level,_player().x)
	mouse_default_cursor_shape = CURSOR_ARROW
	show()
	_process(0)
	_ink.queue_redraw()

func _process(delta: float) -> void:
	if not visible: return
	_elapsed += delta
	if _elapsed <= 0.26 + delta:
		var lift := 0. if T.reduced else pow(1.0-minf(1.0,_elapsed/0.20),3)
		_sheet.rotation = -0.025 + lift*0.039
		_sheet.position = size*0.5 - (SHEET*0.5).rotated(_sheet.rotation) + Vector2(7,28)*lift
		_sheet.modulate.a = 1.0-0.62*lift
	if _stroke<1.:
		_stroke = 1. if T.reduced else minf(1.0,_stroke+delta*4.9)
		_pencil.queue_redraw()

func _x(world_x: float) -> float:
	return 149.0+(world_x-245.0)*0.695

func _floor(level: int) -> float:
	return BASE-RISE*level

func _player() -> Vector2:
	var at: Vector2 = game.world.player.position
	return Vector2(_x(at.x),BASE-RISE*(765.0-at.y)/150.0-15.0)

func _caption(id: String) -> String:
	if id.begins_with("via_"): return game.s.harbor.ROUTES[id.trim_prefix("via_")].name
	if id.begins_with("fix_"): return "近路"
	if id=="to_street": return "港湾街"
	if id=="exit": return "撤离"
	if id=="clock": return "墙钟"
	if id=="till": return "收银台"
	if id=="shelter": return "安置点"
	var title: String = game.world.places[id][2]
	# 供水台也可移入地下室，只有与后院共用落脚点时才使用这个简称。
	return "供水台" if id=="yard" and "供水台" in title else title

func _pin(id: String) -> Vector2:
	var place: Array = game.world.places[id]
	return Vector2(_x(place[0]),_floor(place[1])-14)

func _arrange() -> void:
	_labels.clear()
	var places: Dictionary = game.world.places
	var ids := places.keys()
	ids.sort_custom(func(a,b): return places[a][0]<places[b][0])
	var ends := [151.0,151.0,151.0,151.0]
	for id: String in ids:
		var place: Array = places[id]
		var level: int = place[1]
		var width := maxf(76,T.story().get_string_size(_caption(id),0,-1,T.px(21)).x+22)
		var x := maxf(ends[level],_x(place[0])-width/2)
		ends[level] = x+width+4
		_labels[id] = Rect2(x,_floor(level)-83,width,53)
	# A packed row also has a right margin. Move the colliding run left,
	# not the pins, so the printed leader still points at the actual object.
	ends=[1052.,1052.,1052.,1052.]
	ids.reverse()
	for id: String in ids:
		var level:int=places[id][1]
		var r:Rect2=_labels[id]
		r.position.x=minf(ends[level]-r.size.x,r.position.x)
		ends[level]=r.position.x-5.
		_labels[id]=r

func _nearest(level: int, x: float) -> String:
	var result := ""
	var best := INF
	for id: String in _labels:
		var rect: Rect2 = _labels[id]
		var d := absf(rect.get_center().x-x)+absf(game.world.places[id][1]-level)*1500
		if d<best:
			result = id
			best = d
	return result

func _select(id: String) -> void:
	if id.is_empty() or id==_selected: return
	_selected = id
	_stroke = 0.0
	_pencil.queue_redraw()

func key(code: int) -> void:
	if not visible: return
	match code:
		KEY_ESCAPE,KEY_M: chosen.emit("")
		KEY_ENTER,KEY_KP_ENTER,KEY_E: chosen.emit(_selected)
		KEY_W,KEY_UP,KEY_S,KEY_DOWN:
			var dir := 1 if code in [KEY_W,KEY_UP] else -1
			var here: int = game.world.places[_selected][1]
			for i in range(1,4):
				var row := wrapi(here+i*dir,0,4)
				var next := _nearest(row,_labels[_selected].get_center().x)
				if game.world.places[next][1]==row:
					_select(next)
					return
		KEY_A,KEY_LEFT,KEY_D,KEY_RIGHT:
			var dir := 1 if code in [KEY_D,KEY_RIGHT] else -1
			var ids := _labels.keys().filter(func(id):
				return game.world.places[id][1]==game.world.places[_selected][1])
			_select(ids[wrapi(ids.find(_selected)+dir,0,ids.size())])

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
			chosen.emit(over)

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

func _text(label: String, p: Vector2, px: int, tint := BLUE) -> void:
	var size_px:=T.px(px)
	_ink.draw_string(T.story(),p+Vector2(-276,size_px*0.33),label,HORIZONTAL_ALIGNMENT_CENTER,552,size_px,tint)

func _line(x: float,y: float,u: float,v: float,w := 1.0,c := BLUE) -> void:
	_ink.draw_line(Vector2(x,y),Vector2(u,v),c,w,true)

func _print_chart() -> void:
	var s = game.s
	var away: bool = s.away()
	var nameplate: String = s.harbor.title() if away else "雾 港 杂 货 铺"
	_text(nameplate,Vector2(219,76),26)
	_line(64,111,1037,111,2)
	_line(64,116,1037,116,1,FAINT)
	_text("消 防 疏 散 图",Vector2(885,80),20)
	# 右上角卷折，下方透出一小片图纸背面。
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(1059,4),Vector2(1096,41),Vector2(1056,47)]),Color("3429144b"))
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(1060,4),Vector2(1096,40),Vector2(1059,42)]),Color("ded0ae"))
	_structure(away)
	for id: String in _labels:
		var rect: Rect2 = _labels[id]
		var p := rect.get_center()
		var locked: bool = (id=="trunk" and not s.market.flags.get("trunk",false)) or (id=="locker" and not s.unlocked)
		var empty: bool = not locked and s.inv.dimensions(id)!=Vector2i.ZERO and s.inv.list_at(id).is_empty()
		var tint := Color(BLUE,0.63) if empty else BLUE
		_text(_caption(id),p,21,tint)
		var foot := _pin(id)
		_ink.draw_line(p+Vector2(0,18),foot-Vector2(0,7 if empty else 0),tint,1.15,true)
		if empty:
			_ink.draw_arc(foot,6,0,TAU,24,tint,1.5,true)
			_ink.draw_line(foot-Vector2(3,0),foot+Vector2(3,0),tint,1.5,true)
			if away: _line(rect.position.x+10,p.y+5,rect.end.x-8,p.y-3,1.75,tint)
		else:
			_ink.draw_circle(foot,3.5,tint)
		if locked:
			var lock := p+Vector2(0,-32)
			_ink.draw_arc(lock-Vector2(0,2),5,PI,TAU,20,BLUE,1.6,true)
			_ink.draw_rect(Rect2(lock-Vector2(7,2),Vector2(14,11)),BLUE)
	_margins()

func _structure(away: bool) -> void:
	var track: Vector2 = game.world.building.FLAT if away else game.world.building.SHOP
	var left := _x(track.x)
	var right := _x(track.y)
	# 承重墙、楼板、楼梯井、夹窗和首层的疏散口。
	_line(130,146,901,146,5)
	_line(118,139,911,139,2)
	_line(138,146,138,368,7)
	_line(138,451,138,555,7)
	var east_door: bool = not away or game.s.harbor.area!="depot"
	_line(890,146,890,368 if east_door else 555,7)
	if east_door:
		_line(890,451,890,555,7)
		_line(890,451,1044,451,2.5)
		_line(890,371,1050,371,1.0,FAINT)
		_line(1037,449,1037,397,3)
		_line(1030,400,1043,400,2)
	else:
		# 公寓外墙的消防立管与各层接口。
		for x in [961,968]:
			_line(x,543,x,170,1.3,FAINT)
			_line(x,170,945,170,1.3,FAINT)
		_line(943,166,943,174,2.2,FAINT)
	for level in 4:
		var y := _floor(level)
		var here: bool = game.s.level==level
		_text(["B1","1F","2F","3F"][level],Vector2(91,y-54),20,RED if here else BLUE)
		if here: _line(68,y-32,111,y-37,2.4,RED)
		_line(136,y,left if level>0 else 893.0,y,4)
		_line(right,y,893,y,4)
		_line(140,y+5,890,y+5,0.9,FAINT)
		if level<3:
			var run := (right-left)/12
			for i in 12:
				var xx := right-run*i
				var yy := y-RISE*i/12
				_line(xx,yy,xx,yy-RISE/12,1.4)
				_line(xx,yy-RISE/12,xx-run,yy-RISE/12,1.4)
			_line(right+7,y,left,y-RISE+9,1.0,FAINT)
		if away:
			_line(894,y-40,961,y-40,1.5,FAINT)
			_ink.draw_circle(Vector2(925,y-40),8,FAINT,false,1.5,true)
			_line(925,y-48,925,y-32,1.5,FAINT)
			_line(957,y-23,972,y-23,3,FAINT)
		if level>0:
			for x in [784,812,840]:
				_ink.draw_rect(Rect2(x,y-80,27,46),FAINT,false,1.0)
				_line(x,y-62,x+27,y-62,1,FAINT)
				_line(x+4,y-67,x+11,y-75,1,FAINT)
			_line(778,y-31,872,y-31,1.3,FAINT)
		else:
			for x in range(801,867,6):
				_line(x,y-79,x,y-61,1.3,FAINT)
			_ink.draw_rect(Rect2(796,y-82,74,24),FAINT,false,1.0)
	_line(64,561,1037,561,1,FAINT)
	for x in range(72,1035,10):
		_line(x,562,x-7,570,0.8,FAINT)
	var exit_y := _floor(game.s.run.exit_level if away else 1)-27
	var east: bool = away and game.s.run.exit_x>800
	var exit_x := 921 if east else 109
	var step_x := -1 if east else 1
	_line(exit_x,exit_y,exit_x+step_x*51,exit_y,3,RED)
	_line(exit_x,exit_y,exit_x+step_x*11,exit_y-7,3,RED)
	_line(exit_x,exit_y,exit_x+step_x*11,exit_y+7,3,RED)

func _margins() -> void:
	var s = game.s
	_ink.draw_set_transform(Vector2(162,613),-0.025)
	if s.harbor.registered:
		_text("车上六个，算上老梁，七个。",Vector2(132,0),21,RED)
	elif s.harbor.ledger_read:
		_text("周五底下，压着一个周四。",Vector2(132,0),21,RED)
	elif s.lid_read():
		_text("「靠窗那一份先别收。」",Vector2(132,0),22,RED)
	elif s.tao:
		_text("第二份饭，留给老梁。",Vector2(132,0),21,RED)
	if s.broadcast:
		_text("港务台　93.6",Vector2(509,13),21,RED)
	_ink.draw_set_transform(Vector2.ZERO,0.0)

func _mark() -> void:
	var p := _player()
	_pencil.draw_circle(p,12,Color("e1d8bf"))
	_pencil.draw_colored_polygon(PackedVector2Array([p+Vector2(-9,8),p+Vector2(0,-12),
		p+Vector2(9,8),p+Vector2(0,5)]),RED)
	if _selected.is_empty(): return
	var r: Rect2 = _labels[_selected]
	var ring := PackedVector2Array()
	for i in range(1+ceili(_stroke*64)):
		var angle := 1.29+i*0.106
		var v := Vector2((r.size.x*0.5+1.7*sin(angle*3))*cos(angle),(27 if T.large else 22)*sin(angle)+sin(angle*4))
		ring.append(r.get_center()+v.rotated(-0.086)+Vector2(i*0.077-2,0))
	if ring.size()>1:
		_pencil.draw_polyline(ring,Color(RED,0.95),2.65,true)
		_pencil.draw_polyline(Transform2D(0,Vector2(1.6,-1.55))*ring,Color(RED,0.42),1.25,true)
