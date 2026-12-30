extends RefCounted
## 老雷收来的六张纸各有物主。笔触按纸页固定，只画当时留下的物证。
const INK:=Color("203739")
const TEAL:=Color("365c5c")
const SOOT:=Color("222d2b")
const TILE:=Color("944434")
const OCHRE:=Color("ac7e46")
const PAPER:=Color("ebd4aa")
const LIGHT:=Color("f8e5bd")
const SHADE:=Color("263e3e8a")
const FAINT:=Color("34524c50")
const RUST:=Color("963323")
const SHADOW:=Color("1e34339e")
var _canvas:CanvasItem
var _rng:=RandomNumberGenerator.new()

func draw(canvas:CanvasItem,motif:String)->void:
	_canvas=canvas
	_rng.seed=hash(motif)
	_imprint()
	match motif:
		"yard": _yard()
		"wharf": _wharf()
		"mill": _mill()
		"rail": _rail()
		"hill": _hill()
		"mast": _mast()
	for i in 3:
		_line([350+i,40,351+i,296,350+i,466,351+i,523],Color(1.,.94,.78,.15),1.1)
		_line([37,324+i,166,325+i,537,324+i,710,325+i],Color(1.,.94,.78,.18),1.1)
	_line([56,544,388,541,590,542,910,540,1043,543],Color("5c4832a1"),1.1)

func _imprint()->void:
	# 晒透的背面留一点等深线和铜版罗盘。它们不指示老雷的位置。
	for start in [Vector2(748,96),Vector2(897,453)]:
		var bend:=_rng.randf_range(1.,4.)
		for j in 8:
			var line:=PackedVector2Array()
			for k in range(37-j):
				var y:=sin(k*.18+bend)*14.+sin(k*.42)*5.+j*7.
				line.append(start+Vector2(6.*k,y+_rng.randf_range(-1.,1.)))
			_canvas.draw_polyline(line,Color(TEAL,.11),1.3,true)
	var center:=Vector2(975,117)
	for r in [41,46]:
		_canvas.draw_arc(center,r,-1.7,4.31,64,Color(RUST,.56),1.55,true)
	for i in 32:
		var dir:=Vector2.from_angle(i*PI/16.-.27)
		_canvas.draw_line(center+dir*40.,center+dir*46.,Color(RUST,.43),1.36)
	for i in 8:
		_canvas.draw_set_transform(center,PI*i/4.-.27)
		var h:=57 if i%2==0 else 29
		_fill([-7,-7,0,-h,0,0],Color(RUST,.76))
		_line([0,-h,7,-7],Color(RUST,.69),1.35)
	_canvas.draw_set_transform(Vector2.ZERO)

func _path(coords:Array)->PackedVector2Array:
	var points:=PackedVector2Array()
	for i in range(0,coords.size(),2): points.append(Vector2(coords[i],coords[i+1]))
	return points

func _line(coords:Array,ink:=INK,weight:=1.8)->void:
	var path:=_path(coords)
	var stroke:=PackedVector2Array([path[0]])
	for i in range(1,path.size()):
		var a:=path[i-1]
		var b:=path[i]
		var count:=ceili(a.distance_to(b)/9.)
		for j in range(1,count):
			var jitter:=Vector2(_rng.randf_range(-.84,.84),_rng.randf_range(-.72,.72))
			stroke.append(a.lerp(b,j/float(count))+jitter)
		stroke.append(b)
	_canvas.draw_polyline(stroke,ink,weight,true)
	if weight>=2.2:
		_canvas.draw_polyline(Transform2D(0.,Vector2(1.9,.7))*stroke,Color(ink,ink.a*.26),1.2,true)

func _fill(coords:Array,paint:Color,weight:=0.)->void:
	_canvas.draw_colored_polygon(_path(coords),paint)
	if weight>0.: _line(coords+coords.slice(0,2),INK,weight)

# 把斜线裁在轮廓内。屋面、窗格、弧形钟口和船舷不共享一张重复花纹。
func _hatch(coords:Array,gap:float,angle:float,ink:=SHADE)->void:
	var shape:=_path(coords)
	var axis:=Vector2.from_angle(angle)
	var up:=axis.orthogonal()
	var lo:=INF
	var hi:=-INF
	for i in shape.size():
		var v:=shape[i]
		shape[i]=Vector2(v.dot(axis),v.dot(up))
		lo=minf(lo,shape[i].y)
		hi=maxf(hi,shape[i].y)
	var h:=lo+gap*.41
	var lines:=PackedVector2Array()
	while h<hi:
		var cuts:=PackedFloat32Array()
		for i in shape.size():
			var a:=shape[i-1]
			var b:=shape[i]
			if (a.y>h)==(b.y>h): continue
			cuts.append(lerpf(a.x,b.x,(h-a.y)/(b.y-a.y)))
		cuts.sort()
		for i in range(1,cuts.size(),2):
			var a:=axis*cuts[i-1]+up*h
			var b:=axis*cuts[i]+up*h
			if a.distance_squared_to(b)<6: continue
			lines.append(a+axis*_rng.randf_range(-1.,2.))
			lines.append(b+up*_rng.randf_range(-1.,1.)-axis*_rng.randf_range(0.,1.))
		h+=gap*_rng.randf_range(.83,1.2)
	if lines: _canvas.draw_multiline(lines,ink,1.25,true)

func _rim(x:float,y:float,rx:float,ry:float,ink:Color,weight:=1.5)->void:
	var points:=PackedVector2Array()
	for j in range(43):
		points.append(Vector2(x,y)+Vector2.from_angle(j*TAU/42.)*Vector2(rx,ry))
	_canvas.draw_polyline(points,ink,weight,true)

func _ripple(x:int,y:int,w:int,h:int)->void:
	for i in h*2:
		var dy:=_rng.randf()
		var at:=x+_rng.randi_range(0,w-9)
		var top:=y+dy*h
		var width:=_rng.randi_range(8,41)
		_line([at,top,at+width*.57,top-.9,at+width,top+.5],Color(TEAL,(1.-dy*.76)*_rng.randf_range(.25,.78)),1.5)

func _roofscape(y:int)->void:
	# 隔街的烟囱与女儿墙只留淡墨，现场道路不随视角改变。
	var x:=68
	while x<661:
		var height:=_rng.randi_range(12,82)
		var w:=_rng.randi_range(27,62)
		var top:=y-height
		var rise:=_rng.randi_range(2,14)
		var roof:=[x,top,x+w*.47,top-rise,x+w,top+2,x+w,y,x,y]
		_fill(roof,Color(TEAL,.09))
		_hatch(roof,4.,-1.06,Color(TEAL,.19))
		_line(roof.slice(0,6),FAINT,1.3)
		if _rng.randf()>.45: _line([x+w*.3,top-rise,x+w*.34,top-rise-16],FAINT,5.)
		x+=w+_rng.randi_range(1,7)
	_line([64,y,221,y+2,417,y-3,574,y+2,701,y],FAINT,1.4)

func _window(x:float,y:float,w:float,h:float,tilt:float,light:=false)->void:
	var slant:=tilt*w
	var pane:=[x,y,x+w,y+slant,x+w,y+h+slant,x,y+h]
	_fill(pane,Color(OCHRE,.56) if light else Color(INK,_rng.randf_range(.5,.87)))
	_line([x,y+h,x,y,x+w,y+slant],SOOT,1.55)
	_line([x-1,y+h+2,x+w+1,y+h+slant+2],SHADE,1.6)
	_line([x+w*.43,y+slant*.43,x+w*.43,y+h+slant*.43],PAPER,1.15)
	_line([x,y+h*.4,x+w,y+h*.4+slant],PAPER,1.3)
	if w>15.:
		_line([x+2,y+2,x+w-1,y+2+slant],Color(SOOT,.74),2.)
		_line([x+w*.48,y+h*.76,x+w*.7,y+h*.52],LIGHT,1.55)

func _block(x:int,y:int,w:int,h:int,cols:int,rows:int,tilt:float,shadow:=0.)->void:
	var t:=w*tilt
	var roof:=[x-3,y,x+w,y+t,x+w+27,y+t+10,x+24,y+11]
	var front:=[x,y+5,x+w,y+t+4,x+w,y+t+h,x,y+h]
	var side:=[x+w,y+t+4,x+w+26,y+t+10,x+w+26,y+t+h-8,x+w,y+t+h]
	_fill(roof,PAPER,1.4)
	_fill(front,Color(PAPER,.88).lerp(TEAL,shadow),1.6)
	_fill(side,Color(TEAL,.45),1.7)
	_hatch(side,3.5,.9)
	_hatch([x,y+5,x+w,y+t+4,x+w,y+t+14,x,y+24],3.,-.97)
	_line([x-5,y+4,x+w,y+t+3,x+w+27,y+t+11],SOOT,3.)
	_line([x-1,y+h-6,x+w,y+h+t-5],SHADE,3.6)
	var grid:=float(w-12)/cols
	var floor_h:=float(h-19)/rows
	for j in rows:
		var base:=y+15.+j*floor_h
		for i in cols:
			var ax:=x+7+grid*(i+.15)
			var ay:=base+tilt*(ax-x)
			_window(ax,ay,grid*.62,floor_h*.6,tilt,_rng.randf()<.12)
		_line([x+3,base+floor_h*.8,x+w-2,base+t+floor_h*.8],FAINT,1.1)
	_line([x+w+3,y+t+8,x+w+5,y+t+h-5],INK,2.2)
	_line([x-9,y+h+2,x+w+2,y+t+h+2,x+w+29,y+t+h-6],SOOT,2.8)

func _yard()->void:
	_roofscape(420)
	_rim(394,245,46,45,Color(OCHRE,.27),2.)
	_canvas.draw_circle(Vector2(394,245),42.,Color(OCHRE,.22))
	_block(74,294,112,131,4,4,-.10)
	_block(455,337,173,113,6,3,-.07,.09)
	_line([88,294,89,261,102,260,103,292,125,289,130,278,181,278],INK,2.)
	_hatch([86,431,203,423,287,467,154,467],4.,.39)
	_hatch([485,453,656,441,709,477,564,475],4.,.52)
	# 存水塔立柱、杆件、铆带和检修梯。夕阳落在塔的背面。
	for x in [497,578,612]:
		_line([x,250,x+3,329],INK,4.6)
		_line([x+4,252,x+7,328],INK,1.35)
	_line([497,258,578,326,579,258,497,331,612,257],SHADE,2.3)
	var tank:=[474,174,510,166,569,162,615,167,632,180,627,248,589,260,532,263,488,252]
	_fill(tank,Color(PAPER,.92),2.4)
	_hatch([564,168,624,179,627,248,589,260,556,261,581,215],3.2,-1.07)
	for dx in range(4,145,6):
		var curve:=sin(PI*dx/145.)*11.
		_line([477+dx,177+curve,481+dx*.99,251+curve],SHADE,1.1)
	for y in [178,199,238,249]:
		_line([476,y,495,y+7,528,y+11,575,y+10,605,y+6,629,y-2],INK,2.7)
	_fill([469,176,546,133,582,145,636,176,594,181,538,183],Color(TEAL,.43),2.5)
	_hatch([544,134,582,145,636,176,582,182],3.,.49,SHADOW)
	for x in range(489,626,39): _line([546,135,x,178],SHADE,1.3)
	_line([488,211,487,325,503,323,504,214],INK,1.9)
	for y in range(215,320,9): _line([487,y,504,y-1],INK,1.65)
	# 风筝和衣绳分开受力，衣钉压住不同材质。
	var kite:=[292,145,345,160,314,221,271,171]
	_fill(kite,Color(TILE,.44),1.85)
	_hatch([292,145,345,160,314,221],4.5,-1.2,Color(TILE,.78))
	_line([293,146,315,220,303,227,287,226,283,236,299,245,298,252],INK,1.65)
	_line([272,171,345,161],INK,1.4)
	_line([315,221,354,251,379,285],SHADE,1.1)
	_line([300,224,308,228,315,220,313,232,301,224],RUST,2.6)
	_line([156,284,154,230,151,230,150,285,158,286],INK,2.8)
	_line([152,232,213,257,268,271,327,280,379,278,426,268,502,234],INK,2.)
	var shirt:=[195,250,216,256,225,266,235,263,247,267,262,296,247,308,238,291,230,348,196,341,194,285,182,305,168,291]
	_fill(shirt,Color("dbcfaf"),1.9)
	_hatch([196,257,206,265,203,301,207,343,197,341,194,284],3.,-1.2)
	_line([234,278,218,303,214,339,227,323],SHADE,1.35)
	_line([196,334,231,341],SHADE,1.5)
	var jeans:=[303,276,356,278,360,304,353,345,363,390,340,396,329,329,316,389,295,386,299,320]
	_fill(jeans,Color("a9684d"),2.1)
	_hatch([302,282,334,295,316,387,295,385,307,330],3.6,1.3)
	_hatch([353,293,354,343,362,389,344,393,338,328],3.5,-1.2)
	_line([302,284,356,286,355,304,340,302,333,290,329,328],SOOT,1.5)
	_line([298,378,317,381],INK,2.1)
	_line([340,388,361,382],INK,2.2)
	var cloth:=[398,277,444,260,454,318,437,326,421,325,405,332]
	_fill(cloth,Color("859487"),1.95)
	_hatch(cloth,5.,1.38,Color(INK,.45))
	_line([405,324,450,311],LIGHT,3.4)
	for pair in [[201,251],[244,265],[309,277],[351,279],[403,274],[440,262]]:
		var x:int=pair[0]
		var y:int=pair[1]
		_line([x,y-7,x-3,y+8],SOOT,3.3)
		_line([x+2,y-7,x-1,y+8],OCHRE,1.3)
	_line([70,444,178,436,267,448,323,445,491,466,590,463,692,476],SHADE,1.7)

func _wharf()->void:
	_roofscape(346)
	_ripple(84,434,568,68)
	_block(92,287,96,81,3,2,-.08,.15)
	_line([146,280,146,263,172,262,172,281],INK,2.6)
	# 起重机桁架，落下的吊索与船头在不同层。
	var crane:=[188,328,214,172,251,178,261,358,243,355,229,221,196,329]
	_fill(crane,Color(TEAL,.27),2.5)
	_line([201,290,247,251,213,218,244,198,215,175,238,156,427,238,430,253,173,188,176,165,420,221,429,236],SOOT,2.1)
	for x in range(182,416,26):
		var y:=168+(x-182)*.228
		_line([x,y,x+11,y+26,x+26,y+6],INK,1.8)
	_line([213,175,234,142,421,219,428,233,424,298],INK,1.7)
	_line([424,297,419,303,420,309,430,311,433,307],INK,2.5)
	_line([51,377,243,373,288,381,364,381],INK,2.8)
	_hatch([62,380,270,377,286,390,247,407,116,397],3.,.95)
	# 船腹搁在木墩上。下方搁浅的阴影没有水线，泥滩远处才有潮纹。
	_hatch([259,450,340,425,605,412,679,439,588,459,352,476],3.1,-.21)
	for x in [342,529]:
		_fill([x-2,386,x+9,386,x+5,448,x-8,450],Color(OCHRE,.36),2.)
		_line([x-20,448,x,416,x+24,446,x-23,450],SOOT,3.1)
	var hull:=[206,296,293,316,425,326,531,310,593,283,674,238,656,281,639,334,603,383,549,410,388,428,294,414,235,369]
	_fill(hull,Color("adab8c"),2.9)
	_hatch([234,346,337,367,461,372,589,333,639,323,607,377,549,410,388,428,294,414,236,366],3.1,1.12,SHADOW)
	_hatch([286,393,414,408,554,391,608,365,563,403,384,427],3.,-.43)
	_line([218,311,312,329,438,338,553,317,612,287,664,251],INK,2.7)
	_line([231,349,307,363,434,369,516,356,594,332,639,316],RUST,5.4)
	_line([264,383,331,395,455,399,551,381,620,344],SHADOW,2.)
	for x in range(283,492,26):
		var y:=343+sin((x-282)/209.*PI)*6.
		_canvas.draw_circle(Vector2(x,y),4.2,SOOT)
		_rim(x,y,5.4,5.4,LIGHT,1.2)
	_rim(593,307,8,10,INK,2.)
	_line([593,305,598,375,616,411,667,446],INK,2.8)
	for j in range(5): _rim(672,454-j*3,28-j*3,5,INK,1.5)
	_fill([311,315,309,271,443,264,488,278,485,316,435,324],Color("d1bea0"),2.2)
	_hatch([441,265,487,278,486,317,444,322],3.4,.91)
	for x in [324,349,374,399]: _window(x,281-(x-324)*.04,17,22,-.07)
	_line([297,271,440,260,497,277],SOOT,3.)
	_line([325,268,323,230,351,228,354,265],SOOT,2.7)
	_hatch([323,233,341,231,346,268,326,268],3.,1.35)
	_line([444,263,449,149,450,199,505,307],INK,2.25)
	_line([448,160,473,154,496,166,516,161,507,181,483,185,466,177,449,183],RUST,2.8)
	_line([254,303,257,253,270,249,273,307],INK,1.6)
	_line([503,313,503,291,552,276,641,235,643,256],INK,1.8)
	for n in range(1,6): _line([498+n*23,300-n*10,499+n*23,319-n*10],INK,1.5)
	_line([104,434,169,421,242,428,303,419],SHADE,1.65)
	_line([138,449,138,395,146,390,155,399,153,458],INK,3.7)
	for y in [401,406,411,416]: _rim(146,y,14,3,SOOT,1.55)
	_line([144,407,212,419,269,403,335,363],SOOT,2.5)

func _mill()->void:
	_roofscape(414)
	_block(92,273,274,137,8,3,-.042,.13)
	for x in [151,221]:
		var flue:=[x-4,258,x+4,139,x+31,139,x+37,250]
		_fill(flue,Color("b08166"),2.1)
		_hatch([x+19,140,x+31,140,x+37,248,x+14,249],3.7,-.99,SHADOW)
		for j in range(8,96,7):
			_line([x+4-j*.055,138+j,x+32+j*.052,140+j],SHADE,1.2)
		_line([x,140,x+35,141],SOOT,4.5)
		_line([x,147,x+35,149],SOOT,2.1)
	for i in 3:
		var x:=86+i*92
		var y:=272-i*4
		var roof:=[x,y,x+66,y-66,x+98,y-4]
		_fill(roof,Color("b6ad92"),2.4)
		if i==1:
			_fill([x+4,y-2,x+65,y-65,x+79,y-38,x+42,y-2],Color(TILE,.68))
		_hatch([x,y,x+66,y-66,x+67,y-6],5.6,-.7,SHADOW)
		_hatch([x+66,y-66,x+98,y-4,x+63,y],3.4,.86,SHADOW)
		_line([x+1,y-2,x+64,y-69,x+95,y-9],SOOT,3.25)
		if i==1:
			for j in range(0,5):
				_line([x+12+j*10,y-11-j*10,x+43+j*7,y-12-j*10],SHADE,1.4)
	_fill([112,354,177,351,179,408,111,410],Color(INK,.94),1.8)
	_line([144,357,144,405],PAPER,1.5)
	for j in range(4,52,6): _line([115,354+j,174,352+j],Color(PAPER,.35),1.3)
	_line([97,356,110,344,175,338,186,349,97,356],SOOT,2.1)
	_hatch([79,419,383,403,475,432,156,468,70,448],4.,.39)
	_line([72,447,143,435,390,410,522,433,686,419],INK,1.5)
	# 天车的吊索穿过滑轮。布条的结落在钩颈，末梢顺风翻开。
	var bridge:=[370,157,691,139,692,185,370,204]
	_fill(bridge,Color("b19c80"),2.5)
	_hatch(bridge,5.4,-.98)
	for x in range(380,664,40):
		var top:=161-(x-380)*.054
		_line([x,top,x+20,top+35,x+40,top-2],INK,3.45)
	_line([365,207,694,188],SOOT,3.6)
	_fill([482,155,612,149,623,182,613,213,482,222,469,195],Color("90866e"),2.5)
	_hatch([471,191,622,185,614,213,482,222],3.6,.93,SHADOW)
	_line([489,164,607,159,608,179,485,185,489,164],SOOT,2.2)
	for x in [494,536,585]:
		_rim(x,198,10,10,SOOT,3.1)
		_rim(x,198,4,4,PAPER)
	for x in [519,526,552,559]: _line([x,215,x-1,290],INK,2.5)
	_fill([504,280,525,264,555,264,576,282,567,318,543,337,514,317],Color("7e7c6b"),2.6)
	_hatch([505,281,540,279,542,333,514,317],3.2,.76,SHADOW)
	_rim(540,295,23,24,SOOT,2.8)
	_rim(540,295,11,11,SOOT,3.9)
	_line([527,321,526,343,546,346,556,322],SOOT,3.35)
	var hook:=[525,338,546,339,552,354,574,376,582,397,576,424,560,441,533,453,505,446,484,424,484,394,490,383,497,411,513,424,537,424,552,414,557,395,551,382,526,364]
	_fill(hook,Color("848271"),3.2)
	_hatch(hook,3.3,.84,SHADOW)
	_line([486,402,494,425,513,439,542,441,563,428],LIGHT,1.9)
	_fill([537,349,507,346,466,326,448,344,398,327,428,357,410,369,446,361,478,370,513,358,532,360],Color("a94c36"),1.45)
	_line([523,356,496,352,466,344,452,353,426,347],RUST,3.5)
	_line([521,335,549,335,547,349,525,353],RUST,7.8)
	_line([522,338,546,340],PAPER,1.6)

func _rail()->void:
	_roofscape(402)
	# 架空线有实际接触点，远景是检票廊的拱券。
	for x in [90,656]:
		_line([x,420,x+1,148,x-4,137,x+4,138,x+6,415],SOOT,2.7)
		_line([x-17,159,x+34,158,x+3,182],INK,2.2)
	_line([69,147,304,165,562,168,689,151],INK,2.1)
	for r in [147,132,122]:
		_canvas.draw_arc(Vector2(263,371),r,-PI,0,58,Color(INK,.56),2.5,true)
	for n in 21:
		var axis:=Vector2.from_angle(PI+n*PI/21.)
		_canvas.draw_line(Vector2(263,371)+axis*132,Vector2(263,371)+axis*147,TEAL,1.6,true)
	_fill([118,374,128,325,145,292,180,253,210,244,192,285,193,368],Color(TEAL,.23))
	_hatch([119,373,128,327,150,289,184,252,210,242,193,275,193,371],3.8,-1.17)
	_line([61,399,193,370,301,375,642,406,691,425],INK,2.45)
	_hatch([113,387,216,380,648,418,705,458,345,430],3.1,.58)
	_line([139,390,425,409,688,438],SOOT,3.6)
	_line([113,403,413,427,693,457],SOOT,2.4)
	for i in 22:
		var x:=165+i*23
		_line([x,396+i*2.1,x-30,415+i*2.6],SHADE,2.8)
	_line([326,235,384,197,307,164,354,164],SOOT,2.7)
	_line([377,238,414,201,342,168],SOOT,2.3)
	_line([384,197,414,201],INK,1.8)
	# 两副转向架，前窗朝码头。只有一盏车灯留着。
	_fill([224,348,596,366,598,405,391,396,235,378],SOOT)
	for x in [252,296,461,507]:
		var y:float=384+(x-250)*.086
		_canvas.draw_circle(Vector2(x,y),17.,SOOT)
		_rim(x,y,12,13,Color(PAPER,.62),1.6)
		_rim(x,y,4,5,Color(PAPER,.62),1.4)
	var side:=[205,243,518,243,524,387,205,359]
	var front:=[518,243,611,226,626,252,625,380,524,387]
	_fill(front,Color("cfb384"),2.8)
	_fill(side,Color("ccba93"),3.1)
	_hatch(front,3.7,-1.,SHADE)
	_hatch([207,321,516,336,521,384,209,358],3.6,.92,FAINT)
	var roof:=[201,242,222,217,534,218,597,222,621,237,626,251,515,260,200,253]
	_fill(roof,Color("818578"),2.7)
	_hatch(roof,4.1,-.53,SHADOW)
	_line([223,219,528,222,551,227],LIGHT,2.1)
	_fill([276,220,299,208,440,207,475,220],INK)
	for i in range(8):
		var x:=217+i*37
		_window(x,263+i*.77,29,51,.038,i==5)
		_line([x-4,258,x-4,357+i*3],SHADE,1.3)
	_line([205,329,518,347,624,337],RUST,5.1)
	_line([208,338,516,357,624,346],RUST,1.5)
	_line([518,257,522,385,623,378],SOOT,3.8)
	_window(537,273,34,55,-.08)
	_window(583,269,31,53,-.07)
	_line([408,267,408,278,397,298,420,297,408,278],LIGHT,2.4)
	_canvas.draw_circle(Vector2(408,296),12.,Color(LIGHT,.51))
	_rim(576,362,9,10,INK,3.3)
	_line([543,394,625,386],SOOT,6.)
	_line([582,389,581,405,612,407],SOOT,4.2)
	_line([86,457,239,448,429,466,576,479,646,477],FAINT,2.)

func _hill()->void:
	_roofscape(386)
	_block(68,219,105,174,4,6,-.054,.19)
	_block(168,163,101,242,4,8,-.12,.16)
	_block(286,235,72,164,3,5,-.06,.12)
	_line([179,163,177,135,234,130,248,132,246,152],INK,2.5)
	_line([187,156,185,142,235,138,236,151],TILE,2.25)
	for y in [194,252,310,367]:
		_line([67,y,147,y-5,170,y-7],SOOT,3.4)
		_line([169,y-7,270,y-20],INK,3.1)
		_line([177,y-4,238,y-11],LIGHT,1.7)
	_line([151,206,154,377],SOOT,1.7)
	_hatch([68,399,305,388,388,409,517,443,224,433],4.,.26)
	# 送货上楼从矮墙朝外看。桌布折边比远处整排窗更浓。
	var terrace:=[193,420,353,373,611,370,702,428,564,457]
	_fill(terrace,Color("d6c39e"),2.3)
	_hatch(terrace,6.,-.27)
	_fill([194,420,563,457,702,428,699,452,568,483,196,440],Color("8b8c79"),2.1)
	_hatch([196,421,564,458,702,428,699,452,568,483,196,439],3.5,1.08)
	_line([347,390,346,189,349,181,352,395],SOOT,3.1)
	_line([662,401,660,165,664,161,666,410],SOOT,3.25)
	_line([339,195,440,212,526,215,607,205,685,176],SOOT,2.25)
	_line([350,185,493,177,659,169],SHADE,1.6)
	var cloth:=[400,204,462,211,512,213,581,207,611,198,636,247,628,282,651,309,600,305,548,329,500,314,446,335,391,312,367,321,391,262]
	_fill(cloth,Color("b47157"),2.65)
	_hatch([398,213,432,213,411,261,409,316,386,315,369,320],3.,-1.1,Color(INK,.67))
	_hatch([456,216,497,217,474,262,448,333,435,324],3.,-1.16)
	_hatch([565,219,609,204,591,250,604,305,581,312],3.,1.43)
	_line([402,218,466,224,522,227,573,221,613,212],LIGHT,3.1)
	_line([375,308,392,302,444,322,501,303,547,317,602,294,640,299],LIGHT,3.2)
	for x in [410,455,561,605]:
		var y:=202 if x in [410,605] else 211
		_line([x,y-8,x+1,y+9],SOOT,4.75)
		_line([x+3,y-7,x+4,y+8],OCHRE,2.1)
	_line([353,363,555,370,666,357],INK,2.3)
	for x:int in [385,471,577]:
		var y:=384+(x-384)*.087
		var pot:=[x-31,y,x+31,y-2,x+26,y+31,x-21,y+29]
		_fill(pot,Color("b79870"),1.85)
		_hatch(pot,4.,1.1,SHADOW)
		_rim(x,y,33,6,SOOT,3.2)
		for j in 5:
			var tx:=x+_rng.randi_range(-32,30)
			var ty:=y-_rng.randi_range(24,61)
			var dy:=_rng.randi_range(6,11)
			_line([x,y,tx,ty],INK,1.5)
			_fill([tx,ty,tx-14,ty-dy,tx-3,ty+7],TEAL)
			_fill([tx,ty+3,tx+7,ty-dy,tx+17,ty-dy-3,tx+8,ty+2],INK)
	_line([186,470,270,475,441,474,541,495,652,470],FAINT,1.6)

func _mast()->void:
	_ripple(57,403,607,96)
	_ripple(77,355,343,51)
	# 海雾里的透光横过钟架，塔基和礁石仍留着湿线。
	_fill([236,184,630,135,709,229,237,196],Color(OCHRE,.19))
	_fill([73,396,117,352,151,347,189,315,305,326,351,368,436,394,328,425,169,419],Color("949681"),2.)
	_hatch([74,396,185,333,292,329,407,399,335,424,169,419],3.7,-.57)
	for j in 6:
		var x:=101+j*43
		var y:=383+_rng.randi_range(-12,28)
		_line([x,y,x+12,y-17,x+28,y-12,x+41,y-37],INK,2.3)
	var tower:=[168,352,206,207,260,203,294,350,263,365,208,364]
	_fill(tower,Color("dfc39a"),2.4)
	_fill([187,280,197,242,269,242,278,282,252,287,216,287],Color(TILE,.78),1.6)
	_hatch([206,208,237,210,220,366,168,352],2.85,-.87,SHADOW)
	_hatch([257,210,292,348,272,358],4.,.81)
	_line([239,357,241,326,250,320,258,324,259,360],SOOT,4.2)
	for y in [228,260,302]:
		_line([245,y-7,248,y+5],SOOT,5.2)
	_rim(231,207,44,8,INK,2.4)
	_rim(231,197,51,7,SOOT,2.8)
	_rim(231,182,51,6,INK,1.4)
	for x in range(185,284,10): _line([x,181,x,203],INK,1.35)
	_fill([205,190,206,155,259,155,260,190],Color(LIGHT,.9),2.4)
	_fill([195,155,227,132,240,132,270,155],Color("737466"),2.6)
	_hatch([197,154,230,133,261,155],3.,.8,SHADOW)
	_line([234,132,234,121],SOOT,2.5)
	for x in [213,226,244,255]: _line([x,158,x,188],INK,2.1)
	_canvas.draw_circle(Vector2(235,172),6.4,Color(OCHRE,.73))
	# 铁箍、轮轴、麻绳和铜舌须能看出从哪儿挂起、往哪边摆。
	_fill([418,460,411,203,431,198,448,466],Color("978166"),2.5)
	_hatch([412,203,423,207,439,461,419,466],3.5,-.74,SHADOW)
	_fill([431,314,527,226,566,222,435,334],Color("937f68"),2.25)
	_hatch([431,314,527,226,566,222,435,334],4.,.69)
	_fill([392,204,666,182,670,201,397,228],Color("b59d7b"),2.65)
	_hatch([392,204,666,182,670,201,397,228],3.35,-1.14)
	for y in [209,219,238,318,422,439]: _line([412,y,437,y-4],SOOT,3.45)
	_line([568,185,570,217,592,215,588,183],INK,3.8)
	_rim(582,233,16,17,SOOT,3.7)
	_rim(582,233,9,10,INK,2.2)
	_line([578,244,578,270],INK,5.8)
	for y in [249,254,259]: _rim(578,y,11,4,SOOT,2.3)
	var bell:=[560,267,580,264,596,268,609,283,617,329,629,350,655,369,654,379,514,389,507,378,530,356,542,327,547,287]
	_fill(bell,Color("bb804d"),2.4)
	_hatch([561,269,583,265,570,310,576,374,510,381,535,353,546,325,549,287],3.,-1.14,SHADOW)
	_hatch([599,273,613,287,619,331,646,368,632,376,608,346],3.1,1.1)
	_line([549,288,565,281,586,279,608,284],SOOT,2.8)
	_line([533,355,559,347,595,345,626,350],RUST,3.9)
	_line([536,348,557,341,598,339,621,343],LIGHT,2.1)
	_line([597,293,603,318,609,333],LIGHT,3.)
	_rim(581,382,72,13,INK,3.4)
	_hatch([512,382,546,374,609,370,648,376,603,393,560,394],2.35,.23,SOOT)
	_line([580,379,588,414],SOOT,5.4)
	_canvas.draw_circle(Vector2(589,417),10.5,INK)
	_rim(589,417,7,6,Color(OCHRE,.66),1.8)
	_line([589,426,597,444,612,449,622,440,628,449,639,447,650,470],INK,2.15)
	_hatch([402,456,444,449,531,467,511,478,382,474],3.7,.43)
