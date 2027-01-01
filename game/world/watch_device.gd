extends Node2D
## 老街设备只向本街段发出声响。巡逻员自己决定能否听见和是否前去查看。
const Roads = preload("res://raid/avenues.gd")
const Marks = preload("res://world/waymarks.gd")
const Icons = preload("res://ui/icons.gd")
const Plate = preload("res://art/below_deck.png")
const Hook = preload("res://art/harbor_fittings.png")
const FloatRing = preload("res://art/foreshore.png")
const Terminal = preload("res://art/terminal.png")
const Brass = preload("res://art/harbor_furniture.png")
const X := 816
const NAMES := ["潮位报警器","吊车警戒灯","旧检票机","橱窗防盗灯","海堤探照灯"]
const HUES := [Color("90decd"),Color("ffb457"),Color("afdb80"),Color("ecc1a2"),Color("9bd5ff")]
const SHADE := Color("111920")
const EDGE := Color("778185")
const LIGHT := Vector2(0,-119)
const REACH := 87.
const DELAY := .30
const CUT := 8.
const WEST := 500.
const EAST := 1120.
var disabled := 0.
var isolated := false
var warning := 0.
var alarm := 0.
var scan := float(X)
var _s
var _line := -1
var _index := -1
var _level := 0
var _time := 0.
var _previous := 0.
var _source := float(X)
var rig:=preload("res://world/chain_rig.gd").new()

static func point(s) -> Array:
	if not s.harbor.roaming or s.harbor.area!="street": return []
	var road: Dictionary = s.harbor.trail.road
	if road.is_empty() or int(road.index)%Roads.SPAN not in [17,49]: return []
	var origin: String = Roads.LINKS[road.line][0]
	var level: int = s.harbor.TrailRun.Layout.sections[origin].east
	return [X,level,NAMES[road.line]+" · 拉闸引铃"]

func bind(s) -> void:
	var spot := point(s)
	visible = not spot.is_empty()
	if not visible:
		if rig.present: rig.clear()
		_line=-1
		_s=null
		return
	var road: Dictionary = s.harbor.trail.road
	var off:=preload("res://raid/yards.gd").asleep(s.harbor.trail)
	var same:bool=_s==s and _line==road.line and _index==road.index and isolated==off
	rig.bind(s,X,spot[1],not same)
	if same:
		if rig.present: queue_redraw()
		return
	isolated=off
	_s=s
	_line=road.line
	_index=road.index
	_level=spot[1]
	position=Vector2(X,765-150*_level)
	_previous=s.feet.x
	_time=0.
	disabled=0.
	alarm=0.
	warning=0.
	_source=X
	scan=X
	queue_redraw()

func _present(s) -> bool:
	if not visible or _s==null or _s!=s or not s.harbor.roaming or s.harbor.area!="street": return false
	var road: Dictionary = s.harbor.trail.road
	return road.get("line",-1)==_line and road.get("index",-1)==_index and s.run.active(s)

func _ring(at: float) -> void:
	_source=at
	alarm=2.1
	warning=0.
	_s.run.noise(at,_level,500. if at==X else 740.)

func use(s) -> String:
	if isolated or not _present(s) or disabled>0. or s.run.carrying(): return ""
	if s.level!=_level or absf(s.feet.x-X)>47. or absf(s.feet.y-position.y)>24.: return ""
	disabled=CUT
	_ring(EAST if s.feet.x<=X else WEST)
	queue_redraw()
	return ("右边" if _source==EAST else "左边")+"的铃响了，探照灯暂时灭了。"

func frame(dt: float, feet: Vector2, quiet: bool) -> void:
	if dt<=0. or not _present(_s): return
	if rig.present:
		rig.advance(dt)
		if isolated: queue_redraw()
	if isolated: return
	_time+=dt
	alarm=maxf(0.,alarm-dt)
	disabled=maxf(0.,disabled-dt)
	# 灯头与判定公用同一束光。只在照亮的地面上检测持续的快步，停住可解除预警。
	scan=X+sin(_time*(.72+.05*_line))*(137. if _index%Roads.SPAN==17 else -137.)
	var pace:=absf(feet.x-_previous)/dt
	_previous=feet.x
	var exposed: bool=_s.level==_level and absf(feet.y-position.y)<24. and absf(feet.x-scan)<=REACH
	if not quiet and exposed and pace>100. and pace<560. and disabled<=0. and alarm<=0.:
		warning+=minf(dt,.1)
		if warning>=DELAY: _ring(X)
	else: warning=0.
	queue_redraw()

func _draw() -> void:
	if _line<0: return
	var tint: Color=HUES[_line]
	rig.draw(self)
	# 先铺扫光再画设备，让不透光的底座截断灯斑。
	if not isolated and disabled<=0.:
		Marks._glow(self,Vector2(scan-X,-1),Vector2(REACH*2.,16),Color(beam_tint(),.41))
	Marks._glow(self,Vector2(0,1),Vector2(67,10),Color("080e13c9"))
	for x in [WEST,EAST]:
		var peg:=Vector2(x-X,-98)
		_post(peg,4.)
		draw_set_transform(peg,rig.swing(signi(int(x)-X)) if rig.present else 0.)
		draw_texture_rect_region(Icons.COUNTER,Rect2(-12,-3,24,51),Icons.SUNDRIES.chime,Color("b59c77"))
		draw_set_transform(Vector2.ZERO)
		if alarm>0. and _source==x: _pulse(peg+Vector2(0,22))
	_post(LIGHT,9.)
	match _line:
		0:
			draw_texture_rect_region(FloatRing,Rect2(-16,-102,32,56),Rect2(691,444,311,578),Color("aca9a0"))
			for n in 8: draw_line(Vector2(-17,-47+n*5),Vector2(-8,-47+n*5),EDGE,1.6)
		1:
			draw_texture_rect_region(Hook,Rect2(-61,-116,124,89),Rect2(1050,344,478,349),Color("bbb4a0"))
			for x in [-43,43]: _post(Vector2(x,-99),5.)
		2:
			draw_texture_rect_region(Plate,Rect2(-26,-83,52,83),Rect2(1055,241,369,209))
			draw_texture_rect_region(Terminal,Rect2(-27,-94,54,67),Rect2(589,112,313,705))
			draw_rect(Rect2(-17,-99,22,11),Color("bcac85"))
			for j in 4: draw_circle(Vector2(-14+5*j,-94),1.2,SHADE)
		3:
			draw_texture_rect_region(Brass,Rect2(-36,-103,72,69),Rect2(592,327,338,325),Color("bfb098"))
			if not isolated and disabled<=0.: Marks._glow(self,Vector2(0,-46),Vector2(78,55),Color(tint,.31))
		4:
			for side in [-1,1]:
				draw_line(Vector2(side*4,-115),Vector2(side*33,0),SHADE,6.,true)
				draw_line(Vector2(side*4,-115),Vector2(-side*24,-29),EDGE,2.,true)
			for j in 4: draw_line(Vector2(-24,-109+j*6),Vector2(24,-109+j*6),EDGE,2.)
	# 闸柄、断电后的机械位置和重新通电前的白色闪点。
	var down:=isolated or disabled>0.
	draw_rect(Rect2(-17,-55,34,34),SHADE)
	draw_texture_rect_region(Plate,Rect2(-16,-54,32,31),Rect2(176,316,145,160),Color("7a7e75"))
	for x in [-13,13]:
		for y in [-51,-26]: draw_circle(Vector2(x,y),1.,Color("a59379"))
	draw_rect(Rect2(-16,-54,32,31),EDGE,false,1.4)
	var end:=Vector2(9,-29 if down else -48)
	var hinge:=Vector2(-6,-39)
	draw_circle(hinge,5.2,SHADE,true,-1.,true)
	draw_line(hinge,end,SHADE,6.,true)
	draw_line(hinge,end,Color("a69b84"),3.3,true)
	draw_line(hinge+Vector2.UP,end+Vector2.UP,Color("e2d2ae"),.9,true)
	draw_circle(hinge,2.7,EDGE,true,-1.,true)
	draw_line(hinge-Vector2(1,1),hinge+Vector2(1,1),SHADE,1.,true)
	draw_texture_rect_region(rig.Gear,Rect2(end-Vector2(6,6),Vector2(12,12)),Rect2(1114,610,182,182))
	if down and not isolated:
		draw_arc(Vector2(-6,-39),7.,-PI*.5,TAU*disabled/CUT-PI*.5,28,Color("d0c6a1"),1.8,true)
		if disabled<1. and sin(disabled*17.)>0.: draw_circle(Vector2(10,-49),2.,Color.WHITE)
	_lamp(down)

func _post(at: Vector2, width: float) -> void:
	draw_line(at,Vector2(at.x,0),SHADE,width,true)
	draw_line(at+Vector2(1,0),Vector2(at.x+1,0),EDGE,1.25,true)
	draw_rect(Rect2(at.x-width,-7,width*2,7),SHADE)
	draw_line(Vector2(at.x-width,-7),Vector2(at.x+width,-7),EDGE,1.5,true)

func beam_tint() -> Color:
	if alarm>0. and _source==X: return Color("ff6039")
	if warning>0.: return Color("ffb342")
	return HUES[_line] if _line>=0 else Color.TRANSPARENT

func illumination(foot:Vector2) -> float:
	if isolated or not visible or disabled>0. or _line<0: return 0.
	var dz:=absf(foot.y-position.y)
	var dx:=absf(foot.x-scan)
	var cover:=1.-smoothstep(REACH*.44,REACH,dx)
	return (.91 if warning>0. else .72)*cover*(1.-smoothstep(3.,65.,dz))

func _lamp(down: bool) -> void:
	var spot:=Vector2(scan-X,0.)
	var active_alarm:=alarm>0. and _source==X
	var tint:=beam_tint()
	if not down:
		var fade := Color(tint,.40 if warning>0. else .19)
		var edge := Color(tint,.13)
		draw_polygon(PackedVector2Array([LIGHT-Vector2(6,0),LIGHT+Vector2(6,0),spot+Vector2(REACH,0),spot-Vector2(REACH,0)]),
			PackedColorArray([fade,fade,edge,edge]))
		# 两端的反光刻度标明扫光可触发的范围。
		for side in [-1,1]:
			var point_x: float=spot.x+side*REACH
			draw_line(Vector2(point_x,-2),Vector2(point_x-side*11,-2),tint,2.,true)
		Marks._glow(self,LIGHT,Vector2(101,85),Color(tint,.31 if warning==0. else .68))
	draw_set_transform(LIGHT,0. if down else (spot-LIGHT).angle()-PI*.5)
	draw_circle(Vector2.ZERO,17.,SHADE)
	var edge:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in 24:
		var v:=Vector2.from_angle(i*TAU/24.)
		edge.append(v*16.)
		uv.append((Vector2(768,364)+v*57.)/Plate.get_size())
	draw_polygon(edge,PackedColorArray([Color("b6bcbf")]),uv,Plate)
	draw_rect(Rect2(-14,5,28,7),SHADE)
	if not down: draw_line(Vector2(-11,11),Vector2(11,11),tint.lightened(.5),4.,true)
	draw_set_transform(Vector2.ZERO)
	if warning>0.: draw_arc(LIGHT,23.,-PI*.5,TAU*warning/DELAY-PI*.5,32,tint,3.,true)
	if active_alarm: _pulse(LIGHT)

func _pulse(origin: Vector2) -> void:
	var progress:=fposmod(2.1-alarm,.7)/.7
	var ember:=Color("ff8749")
	Marks._glow(self,origin,Vector2(124,121),Color(ember,.74*(1.-progress)))
	draw_arc(origin,19.+29.*progress,0.,TAU,38,Color(ember,1.-progress),2.5,true)
