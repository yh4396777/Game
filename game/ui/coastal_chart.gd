extends Control
## 一张折过的旧水道图。等深线和泊位基于同一组海岸轮廓绘出。
const T=preload("res://ui/theme.gd")
const PORTS:={"L":Vector2(324,78),"R":Vector2(102,112),"T":Vector2(371,260)}
const PIER:=Vector2(146,301)
const OCHRE:=Color("e8bf7e")
const COAST:=Color("838779")
const SEA:=Color("233a3e")
var path:=""
var tide:=""
var pen:=RandomNumberGenerator.new()
var paid:=0
var seals:Dictionary={}
var active:=""
var local:=false
var large:=false

func attach(p,route:String,highlight:String,hand:bool)->void:
	var state=p.s.coast
	var frame:=Control.new()
	frame.position=Vector2(45,134)
	frame.size=Vector2(458,366)
	frame.clip_contents=true
	frame.mouse_filter=MOUSE_FILTER_IGNORE
	p.card.add_child(frame)
	size=Vector2(458,366)
	frame.scale=Vector2.ONE*(1.28 if p.large_type else 1.06)
	large=p.large_type
	path=route
	active=highlight
	paid=state.voyage.get("paid",0)
	seals=p.s.local_trade.progress if hand else state.stamps
	local=hand
	if not hand and path.is_empty() and p.arg.get_slice(":",0) not in ["flags","charter"]:
		tide=state.tide(p.s,p.s.day.day+p.get_meta("voyage_delay",0))
	mouse_filter=MOUSE_FILTER_IGNORE
	frame.add_child(self)

func caption(word:String,pos:Vector2,bright:bool)->void:
	var px:=22 if large else 19
	var at:=pos-Vector2(T.FONT.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,0)
	draw_string_outline(T.FONT,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color("122327"))
	draw_string(T.FONT,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,OCHRE if bright else T.PAPER)

const LEDGER=preload("res://art/ledger.png")
const DARK:=Color("303d34")
const PLATE:=Color("b9b794")
const SHEET:=Rect2(0,0,458,366)

# Each chart uses a private pen seed. Repainting a route never consumes the
# simulation's random stream and never moves a headland under a mooring.
func _edge(line:PackedVector2Array,a:Vector2,b:Vector2)->void:
	var d:=b-a
	if d.length()<6.:
		line.append(b)
		return
	var mid:=a+d*pen.randf_range(.40,.60)+d.orthogonal()*pen.randf_range(-.15,.15)
	_edge(line,a,mid)
	_edge(line,mid,b)

func _shore(points:Array)->void:
	var poly:=PackedVector2Array([points[0]])
	for i in range(1,points.size()): _edge(poly,points[i-1],points[i])
	for width in [5.,13.,24.]:
		for curve in Geometry2D.offset_polygon(poly,width,Geometry2D.JOIN_ROUND):
			draw_polyline(curve,Color("aac8ba34") if width<10 else Color("aac8ba23"),.84,true)
	draw_colored_polygon(poly,Color("777960"))
	for width in [-5.,-17.]:
		for curve in Geometry2D.offset_polygon(poly,width):
			if curve.size()>2: draw_colored_polygon(curve,Color("27392f44"))
	draw_polyline(poly,Color("172e31"),3.,true)
	draw_polyline(poly,Color("c2ba8f"),1.12,true)
	for i in range(0,poly.size()-1,2):
		# Engraved short hachures fall inland along the bank.
		var p:=poly[i]
		var d:=(poly[i+1]-p).normalized().orthogonal()
		if not Geometry2D.is_point_in_polygon(p+d*2.,poly): d=-d
		draw_line(p+d*1.3,p+d*pen.randf_range(3.,7.),Color("3239259f"),.76,true)
		if i%4==0:
			var q:=p-d*pen.randf_range(6.,15.)
			draw_line(q,q+Vector2(4.,.15),Color("a1afa04a"),.7,true)
			draw_circle(q+Vector2(-1.5,.4),.56,Color("c1ba939f"))

func _stroke(coords:Array,ink:Color,width:=1.)->void:
	var line:=PackedVector2Array()
	for i in range(0,coords.size(),2): line.append(Vector2(coords[i],coords[i+1]))
	draw_polyline(line,ink,width,true)

func _marks()->void:
	# A masonry light, reed beds, roof lines above the quay and a breakwater.
	_stroke([297,51,307,45,330,48,342,44],DARK,2.)
	_stroke([310,46,314,24,320,24,325,47],PLATE,2.)
	_stroke([313,46,316,25,318,25,319,46],DARK,2.)
	_stroke([311,23,323,23,320,22,320,17,313,17,313,22,311,23],DARK,1.6)
	_stroke([311,17,317,12,323,17],PLATE,1.5)
	draw_circle(Vector2(317,20),1.5,OCHRE)
	for j in 3: draw_line(Vector2(324,20),Vector2(350,12+j*8),Color("f4dc9a77"),1,true)
	for p in [Vector2(35,85),Vector2(53,63),Vector2(70,87)]:
		for i in 7:
			var q:Vector2=p+Vector2(i*2.-6.,sin(2.*i)*1.8)
			var tip:=q+Vector2(i*1.2-3.,pen.randf_range(-16.,-6.))
			draw_line(q,tip,DARK,1.,true)
			if i%2: draw_line(tip,tip.lerp(q,.28),PLATE,2.,true)
		draw_line(p+Vector2(-10,2),p+Vector2(12,2),DARK,1.,true)
	for p in [Vector2(56,271),Vector2(80,277),Vector2(96,288),Vector2(113,303),Vector2(130,310)]:
		draw_set_transform(p,pen.randf_range(.23,.52))
		_stroke([-8,9,-8,1,0,-4,8,1,8,9,-8,9],DARK,1.6)
		_stroke([-9,1,0,-4,9,1],PLATE,1.2)
		draw_rect(Rect2(-2,3,4,6),DARK)
		_stroke([7,-2,7,-17,10,-17,10,-2],PLATE,1.6)
	draw_set_transform(Vector2.ZERO)
	_stroke([392,294,394,277,411,266,431,277,432,294,392,294],DARK,2.)
	_stroke([390,277,411,264,434,277],PLATE,1.5)
	for x in [399,411,423]:
		draw_arc(Vector2(x,286),4.,PI,TAU,10,DARK,2.,true)
		_stroke([x-4,293,x-4,286,x+4,286,x+4,293],DARK,1.5)
	for i in 4:
		var p:=Vector2(406.+9*i,248.-5*i)
		draw_line(p,p+Vector2(-7,-13),PLATE,2.,true)

func _rose()->void:
	var center:=Vector2(404,53)
	for r in [21.,24.]: draw_arc(center,r,0,TAU,64,Color("d4c39a82"),.82,true)
	for i in 32:
		var d:=Vector2.UP.rotated(i*TAU/32.)
		draw_line(center+d*21,center+d*(25 if i%4==0 else 23),PLATE,.9,true)
		if i%4: continue
		var n:=d.orthogonal()*3.6
		var a:=center+d*(16 if i%8 else 30)
		draw_colored_polygon(PackedVector2Array([center,a,center+n]),OCHRE if i==0 else PLATE)
		draw_polyline(PackedVector2Array([center-n,a,center+n]),PLATE,.8,true)
	draw_circle(center,3.2,SEA)
	draw_circle(center,1.7,OCHRE)

func _course()->void:
	var prev:=PIER
	var line:=path if path else tide
	for i in line.length():
		var target:Vector2=PORTS[line[i]]
		var ink:Color=(Color("a7bfb3") if i<paid else OCHRE) if path else Color("c9c39d8e")
		var heading:=prev.direction_to(target)
		var mid:=prev.lerp(target,.53)
		var w:=2. if path else 1.1
		draw_dashed_line(prev+heading*8,target-heading*13,ink,w,6. if path else 4.,true,true)
		for angle in [-.44,.44]: draw_line(mid,mid-heading.rotated(angle)*10.,ink,w,true)
		prev=target
	for k in PORTS:
		var pos:Vector2=PORTS[k]
		var lit:bool=k in path or k==active or k in seals
		draw_circle(pos,13.,SEA)
		draw_arc(pos,11,0,TAU,36,OCHRE if lit else PLATE,1.8,true)
		if k in path:
			var num:=str(path.find(k)+1)
			var half:=T.FONT.get_string_size(num,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x*.5
			draw_string(T.FONT,pos+Vector2(-half,6),num,HORIZONTAL_ALIGNMENT_LEFT,-1,16,T.PAPER)
		else: draw_circle(pos,4 if lit else 2.4,OCHRE if lit else PLATE)
		var label:String=({"L":"广播室","R":"邮局","T":"旅店"} if local else {"L":"白塔礁","R":"苇湾","T":"剧场"})[k]
		var shift:Vector2={"L":Vector2(64,26),"R":Vector2(-49,24),"T":Vector2(-38,37)}[k]
		caption(label,pos+shift,lit)
	draw_circle(PIER,8,SEA)
	draw_circle(PIER,5,OCHRE)
	caption("老雷的店",Vector2(139,341),true)

func _draw()->void:
	pen.seed=34751
	draw_rect(SHEET,SEA)
	for i in 8:
		draw_line(Vector2(17+i*67,0),Vector2(11+i*67,366),Color("c3d7c318"),.8,true)
		draw_line(Vector2(0,14+i*67),Vector2(458,21+i*67),Color("c3d7c318"),.8,true)
	for i in 49:
		var p:=Vector2(pen.randf_range(5.,452.),pen.randf_range(5.,362.))
		draw_line(p,p+Vector2(pen.randf_range(3.,10.),.3),Color("aac6b447"),.8,true)
	_shore([Vector2(-13,-18),Vector2(147,-16),Vector2(129,17),Vector2(81,32),Vector2(74,59),Vector2(97,91),Vector2(84,103),Vector2(60,97),Vector2(52,137),Vector2(26,148),Vector2(14,184),Vector2(-22,207)])
	_shore([Vector2(-22,395),Vector2(-16,238),Vector2(51,251),Vector2(97,277),Vector2(134,305),Vector2(172,326),Vector2(190,350),Vector2(239,363),Vector2(249,399)])
	_shore([Vector2(267,-16),Vector2(292,34),Vector2(301,56),Vector2(335,63),Vector2(351,46),Vector2(345,26),Vector2(371,-15)])
	_shore([Vector2(477,382),Vector2(286,389),Vector2(322,345),Vector2(373,322),Vector2(367,286),Vector2(392,253),Vector2(422,232),Vector2(411,217),Vector2(434,189),Vector2(480,167)])
	_marks()
	_rose()
	var tex:=LEDGER.get_size()
	var paper:=Rect2(Vector2(.116,.483)*tex,Vector2(.084,.056)*tex)
	draw_texture_rect_region(LEDGER,SHEET,paper,Color(1,1,.95,.19))
	for x in [151,303]:
		draw_line(Vector2(x,0),Vector2(x-3,366),Color("02070825"),4.,true)
		draw_line(Vector2(x+2,0),Vector2(x-1,366),Color("f6f7d321"),1.,true)
	for p in [Vector2(34,22),Vector2(60,322),Vector2(406,330)]:
		for i in 10:
			var x:Vector2=p+Vector2(i*3,4.*sin(i*.41))
			draw_line(x,x+Vector2(-6.,pen.randf_range(6.,16.)),Color("403d2d59"),.87,true)
	for j in 2:
		draw_rect(SHEET.grow(-2.-4.*j),Color("e0ca9788"),false,1.5 if j==0 else .75)
	_course()
