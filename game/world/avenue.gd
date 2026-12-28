extends Node2D
## 长街只画地景。实际可操作物、车站与灯位由上层按当前区块另画。
const PORT = preload("res://art/port.png")
const FAR = preload("res://art/far.png")
const ROW = preload("res://art/street.png")
const PIER = preload("res://art/pier.png")
const MILL = preload("res://art/mill.png")
const HULL = preload("res://art/below_deck.png")
const ARCADE = preload("res://art/galleries.png")
const GREEN = preload("res://art/garden.png")
const HALL = preload("res://art/cutaways.png")
const PLANT = preload("res://art/harbor_furniture.png")
const APRON = preload("res://art/apron.png")
const ROPE = preload("res://art/foreshore.png")
const WALK = preload("res://art/gangway.png")
const FABRIC = preload("res://art/wardrobe.png")
const Roads = preload("res://raid/avenues.gd")
const Marks = preload("res://world/waymarks.gd")
const WIDTH := Roads.WIDTH
const LEFT := Roads.BASE
const WARD := Roads.SPAN
const DARK := Color("0e151c")
const TINT := [Color("c58a63"),Color("6bb3b8"),Color("d5754b"),Color("8abc84"),Color("b8a0c9"),Color("6298cb")]
# 每个字对应 Roads.STOPS 里一处站名。厂房、市场与海堤之间有船台、天线群、水塔和布棚。
const STRIPS := [
	"坊铺棚宅仓船堤廊湾铺帆厂仓湾廊桥",
	"棚宅船堤厂铺坊塔仓讯桥廊仓堤坊车",
	"厂塔仓讯车桥厂堤坊车棚铺坊铺棚车",
	"坊帆棚仓铺廊铺坊宅廊园廊讯廊园塔",
	"桥园堤廊厂讯宅桥湾堤帆讯堤船桥帆"
]
var _line := -1
var _index := -1
var _y := 0.
var _bay := Node2D.new()
var _town := Node2D.new()
var _blocks := Node2D.new()
var _near := Node2D.new()
var _rng := RandomNumberGenerator.new()
var _reflections := []
var windows:Array[Dictionary]=[]
var _lamp_scale:=1.
var _power:Dictionary
var _powered:=false


func _init() -> void:
	hide()
	for layer in [_bay,_town,_blocks,_near]: add_child(layer)
	_bay.draw.connect(_panorama)
	_town.draw.connect(_skyline)
	_blocks.draw.connect(_street)
	_near.draw.connect(_foreground)

func bind(s) -> void:
	var road: Dictionary = s.harbor.trail.road
	visible = not road.is_empty()
	if not visible: return
	var y: float = 765.-150.*s.harbor.TrailRun.Decks.street(s)
	_power=s.harbor.trail.power
	var restored:=_power.has("%d/%d"%[road.line,floori(road.index/float(WARD))])
	if _index==road.index and _line==road.line and _y==y and _powered==restored: return
	_powered=restored
	windows.clear()
	_lamp_scale=preload("res://world/scene_light.gd").pick(s).light
	var changed: bool = _line!=road.line
	_y = y
	_index = road.index
	_line = road.line
	_blocks.position.y = y
	_blocks.queue_redraw()
	for layer in [_bay,_town,_near]:
		layer.position.y = y
		if changed: layer.queue_redraw()
	frame(0.,0.)

# 将局部相机反推到整条街。换块时人物的局部 x 减少一个块宽，视差层也要平移相同距离。
func _scroll(pan: float, follow: float, period: int) -> float:
	return wrapf(pan*follow - _index*WIDTH*(1.-follow),-period*.5,period*.5)

func weather(air) -> void:
	var opacity:float=clampf(.88*(1.-air.visibility)+air.intensity*.31,0.,.85)
	_town.self_modulate=Color(1.,1.,1.,1.-opacity*.46)
	_blocks.self_modulate=Color.WHITE.lerp(Color("99b6cd"),opacity*.54)
	_near.self_modulate=Color.WHITE.lerp(Color("75879e"),opacity*.67)

func frame(pan: float, age: float) -> void:
	if not visible: return
	_bay.position.x = _scroll(pan,.73,4480)
	_town.position.x = _scroll(pan,.31,3160)
	_near.position.x = _scroll(pan,-.14,2960)
	_town.modulate.a = .94+.035*sin(age*.63)

func _panorama() -> void:
	var art: Texture2D = PORT if _line in [1,4] else FAR
	var tint := Color("648099").lerp(TINT[_line],.11)
	for i in range(-2,3):
		var x := -320+i*2240
		_bay.draw_texture_rect(art,Rect2(x,-841,-2240 if i%2 else 2240,1260),false,tint)
		_bay.draw_rect(Rect2(x,-841,2240,1260),Color("09203844"))

func _skyline() -> void:
	var c := _town
	# 轮廓层成对重复，烟囱、吊机和房屋占不同高度，留出远处水线。
	for i in range(-1,2):
		_rng.seed = 81+_line*1927
		c.draw_set_transform(Vector2(i*3160-780,0))
		for slot in 12:
			if _rng.randf() < .37: continue
			var x := 120+slot*252
			var h := _rng.randi_range(91,271)
			var wall := Color("1a2c39").lightened(_rng.randf_range(.01,.09))
			var w := _rng.randi_range(96,204)
			var y := 42-h
			c.draw_rect(Rect2(x,y,w,h),wall)
			c.draw_rect(Rect2(x-5,y-4,w+10,5),DARK)
			if _rng.randf()<.48:
				c.draw_rect(Rect2(x+18,y-58,16,59),wall)
				c.draw_rect(Rect2(x+16,y-60,20,6),DARK)
			for j in range(x+11,x+w-14,19):
				for k in range(y+10,8,26):
					if _rng.randf()>=.089: continue
					var glow := Color("e8b37d84")
					c.draw_rect(Rect2(j,k,10,15),glow)
			c.draw_texture_rect_region(ROW,Rect2(x,y,w,h),Rect2(7,10,507,603),Color("6c819657"))
			c.draw_rect(Rect2(x,y,w,h),Color("30465e4d"))
	c.draw_set_transform(Vector2.ZERO)

func _street() -> void:
	windows.clear()
	for n in range(_index-1,_index+2):
		_rng.seed = hash([_line,n,0x51a1])
		_blocks.draw_set_transform(Vector2(LEFT+(n-_index)*WIDTH,0))
		var last: int = STRIPS[_line].length()-1
		var district := clampi(floori(n/float(WARD)),0,last)
		var tint: Color = TINT[_line].lerp(TINT[_line+1],district/float(last))
		var main: String = STRIPS[_line][district]
		var side: String = STRIPS[_line][district+(-1 if district and (district==last or _rng.randf()<.5) else 1)]
		var count := _rng.randi_range(2,4)
		var left := 0
		var previous := ""
		_reflections.clear()
		for k in count:
			var end := WIDTH if k==count-1 else roundi((k+1)*float(WIDTH)/count)+_rng.randi_range(-51,51)
			var kind := main if k==0 or _rng.randf()<.49 else side
			if kind==previous or (k>0 and _rng.randf()<.27):
				var variation := "棚铺宅仓堤湾" if district%3 else "桥车廊厂园堤"
				kind = variation[_rng.randi_range(0,variation.length()-1)]
			if n%WARD==Roads.PLATFORM and left<=582 and end>582: kind="湾"
			_bay_front(kind,left,end-left,tint)
			previous = kind
			left = end
		var dim:=n>=0 and n<Roads.COUNT and n%WARD in range(30,38) and not _power.has("%d/%d"%[_line,floori(n/float(WARD))])
		if dim:
			_blocks.draw_rect(Rect2(0,-570,WIDTH,572),Color("06101bba"))
			_reflections.clear()
		_air_between(n)
		_ground(main)
		# 同一排窗和雨棚小灯既有地面倒影，也给走近的演员和物件提供侧光。
		for pool in _reflections:
			var x:float=LEFT+(n-_index)*WIDTH+pool[0]
			if x>=LEFT-178. and x<=LEFT+WIDTH+178.:
				windows.append({"x":x,"y":_y,"radius":154.,"tint":pool[1],"power":.43*_lamp_scale})
	_blocks.draw_set_transform(Vector2.ZERO)

func _bay_front(kind: String, x: int, w: int, tint: Color) -> void:
	var c := _blocks
	var tone := Color("a7b8c2").lerp(tint,.28).darkened(_rng.randf_range(.03,.29))
	var h := _rng.randi_range(246,412)
	var light := _rng.randi_range(0,6)
	var mid := x+w*.5
	match kind:
		"湾","堤","桥":
			_waterfront(kind,x,w,tone)
			return
		"船","塔","讯":
			_harbor(kind,x,w,tone)
			_waterfront("堤",x,w,tone)
			return
		"宅","仓":
			var src := Rect2(6,3,523,421) if kind=="宅" else Rect2(1194,23,475,717)
			_wall(ROW,src,x,w,h,tone)
			if kind=="宅":
				if light%2: _laundry(x,w)
				if light<3: _window(mid+w*.16,-h*.87,tint,98)
			else:
				_wall(HULL,Rect2(1033,775,472,246),x+23,w-46,131,tone.darkened(.23))
				_pipe(x+14,-h*.64,0.)
		"铺":
			# 闭店的玻璃橱窗在柜台上方收口，街面只保留实际能穿行的巷口。
			var sku:=_rng.randi_range(0,3)
			var bay:=Rect2(27,389,332,297) if sku%2 else Rect2(710,387,304,300)
			_wall(PIER,bay,x,w,mini(h,w+20),tone)
			if sku>=2:
				c.draw_texture_rect_region(Marks.Salvage,Rect2(x+13,-148,w-26,126),Rect2(1054,100,469,239),tone)
			if light<4: _awning(x,w,160+light*11,tint)
			elif sku>=2: _window(mid,-100.,Color("bde3ea"),w*.45)
		"厂","坊":
			var source_w := mini(1630,w*3)
			_wall(MILL,Rect2(_rng.randi_range(0,1660-source_w),12,source_w,679),x,w,272,tone)
			for j in range(x+42,x+w-47,133): _pipe(j,-277.,-189.)
			if kind=="坊":
				c.draw_texture_rect_region(APRON,Rect2(mid-104,-119,208,119),Rect2(1018,30,509,452),tone)
				_awning(x,w,174,tint)
			if light<3: _window(mid,-148.,Color("efa664"),123.)
		"廊":
			var stone := Rect2(66 if light%2 else 907,254,578,247)
			_wall(ARCADE,stone,x,w,179,tone)
			c.draw_texture_rect_region(ARCADE,Rect2(x,-325,w,148),Rect2(362,8,718,237),tone.darkened(.21))
			_window(mid,-99.,tint,171.)
		"车":
			_wall(HULL,Rect2(100,191,1120,512),x,w,253,tone)
			var max_windows := maxi(2,floori(w/97.))
			for n in max_windows:
				var dx := w/float(max_windows)
				var lit := n==light%max_windows
				var rect := Rect2(x+dx*n+9,-168,dx-18,92)
				c.draw_rect(rect.grow(4),DARK)
				c.draw_texture_rect_region(HALL,rect,Rect2(368,519,161,203),Color("d6b484") if lit else Color("283a4a"))
				if lit: _window(rect.get_center().x,-129.,Color("ebb058"),131.)
			c.draw_rect(Rect2(x,-60,w,6),Color(tint,.44))
		"园":
			_wall(GREEN,Rect2(_rng.randi_range(46,493),35,1110,662),x,w,236,tone)
			for edge in [x+11,x+w-17]: _pipe(edge,-29.,0.)
			c.draw_rect(Rect2(x,-30,w,8),DARK)
			c.draw_rect(Rect2(x,-30,w,1),Color("67746d"))
			for j in range(x+39,x+w-42,78):
				var plant := _rng.randi_range(43,89)
				c.draw_texture_rect_region(PLANT,Rect2(j-plant*.5,-27-plant,plant,plant),Rect2(1106,338,344,341),tone)
		"棚","帆":
			_wall(PIER,Rect2(30 if _rng.randf()<.5 else 701,385,314,304),x,w,186,tone)
			_stall(x,w,Color("488eae") if kind=="帆" else tint)
	if light%3==0:
		_cable(x,-202.,x+w,-216.,_rng.randf_range(13.,52.))
	c.draw_rect(Rect2(x,-mini(h,186),5,mini(h,186)),Color("080e16bb"))
	if _rng.randf()<.31:
		c.draw_texture_rect_region(APRON,Rect2(x+17,-65,83,66),Rect2(0,52,486,436),tone.darkened(.2))

func _wall(tex: Texture2D, source: Rect2, x: int, w: int, h: int, tone: Color) -> void:
	var c := _blocks
	c.draw_texture_rect_region(tex,Rect2(x,-h,w,h+1),source,tone)
	c.draw_rect(Rect2(x,-h,w,5),DARK)
	c.draw_rect(Rect2(x,-h+5,w,1),Color("74818a"))
	c.draw_rect(Rect2(x,-h,7,h),Color("060b1287"))

func _pipe(x: float, start: float, end: float) -> void:
	var c:=_blocks
	c.draw_rect(Rect2(x-5,start,12,end-start),Color("09101889"))
	c.draw_rect(Rect2(x-3,start,8,end-start),DARK)
	c.draw_rect(Rect2(x-2,start,5,end-start),Color("26313a"))
	c.draw_rect(Rect2(x-2,start,1,end-start),Color("46515a"))

	for y in range(roundi(start)+7,roundi(end),63):
		c.draw_rect(Rect2(x-5,y,11,5),Color("181f23"))
		c.draw_rect(Rect2(x-4,y,8,1),Color("6a6864"))
		c.draw_rect(Rect2(x-3,y+1,3,2),Color("3b4548"))

func _cable(x: float, y: float, to: float, end: float, sag: float) -> void:
	var wire := PackedVector2Array()
	for i in 27:
		var u := i/26.
		wire.append(Vector2(lerpf(x,to,u),lerpf(y,end,u)+sag*sin(PI*u)))
	_blocks.draw_polyline(wire,Color("0c1116"),1.9,true)

func _window(x: float, y: float, tint: Color, w: float) -> void:
	var flame := tint.lerp(Color("ffd8a0"),.52)
	Marks._glow(_blocks,Vector2(x,y),Vector2(w,w*.89),Color(flame,.29))
	_reflections.append([x,flame])
	_blocks.draw_polygon(PackedVector2Array([Vector2(x-10,y),Vector2(x+10,y),Vector2(x+w*.53,0),Vector2(x-w*.53,0)]),
		PackedColorArray([Color(flame,.14),Color(flame,.14),Color(flame,0),Color(flame,0)]))

func _harbor(kind: String, x: int, w: int, tone: Color) -> void:
	var c := _blocks
	var mid := x+w*.5
	match kind:
		"船":
			var edge := minf(160.,w*.4)
			var src := Rect2(1250,371,395,369)
			# 船身沿原透视轮廓裁出，保留水面外的驳船桅灯。
			var points := PackedVector2Array()
			var uv := PackedVector2Array()
			for v in [Vector2(.18,1.),Vector2(.04,.6),Vector2(.13,.55),Vector2(.13,.37),Vector2(.45,.26),
					Vector2(.46,.02),Vector2(.48,.02),Vector2(.5,.26),Vector2(.77,.26),Vector2(.91,.38),
					Vector2(.91,.6),Vector2(.99,.61),Vector2(.86,1.)]:
				points.append(Vector2(mid-edge,-193)+v*Vector2(edge*2.,210))
				uv.append((src.position+v*src.size)/PIER.get_size())
			c.draw_polygon(points,PackedColorArray([tone]),uv,PIER)
			_window(mid,-100,Color("d8884f"),58.)
		"塔":
			for side in [-1,1]:
				_pipe(mid+side*57,-161.,0.)
				c.draw_line(Vector2(mid+side*57,0),Vector2(mid-side*57,-139),DARK,4.,true)
			c.draw_texture_rect_region(HULL,Rect2(mid-78,-225,156,96),Rect2(513,257,501,247),tone)
			for y in [-225,-205,-138]: c.draw_rect(Rect2(mid-82,y,164,6),DARK)
		"讯":
			for i in 3:
				var pole := x+(i+1.)*w/4.
				var end := _rng.randf_range(-283.,-179.)
				_pipe(pole,end,0.)
				for j in 4: c.draw_rect(Rect2(pole-31,end+21+j*11,62,2),DARK)
				c.draw_line(Vector2(pole,end+24),Vector2(pole-w*.21,0),DARK,1.5,true)
				c.draw_circle(Vector2(pole,end),2.4,Color("fa664c"))
				Marks._glow(c,Vector2(pole,end),Vector2(42,42),Color("fa664c8a"))

func _waterfront(kind: String, x: int, w: int, tone: Color) -> void:
	var c := _blocks
	if kind=="湾":
		c.draw_texture_rect_region(ROPE,Rect2(x,-56,w,57),Rect2(0,0,1536,437),tone.darkened(.31))
		return
	c.draw_texture_rect_region(WALK,Rect2(x,-53,w,66),Rect2(12,106,1510,275),tone)
	if kind=="堤":
		# 救生圈右侧是另一盏港灯，宽框会在海面留下半截灯罩。
		c.draw_texture_rect_region(ROPE,Rect2(x+w*.17+2,-88,49,90),Rect2(691,444,311,578),tone)
		if _rng.randf()>.4:
			c.draw_texture_rect_region(APRON,Rect2(x+w*.56,-56,93,57),Rect2(502,51,507,430),tone.darkened(.1))
		_cable(x,-246.,x+w,-230.,61.)
		_pipe(x,-248.,0.)
	else:
		for j in [x+9,x+w-24]: _pipe(j,-264.,0.)
		for j in range(x+14,x+w-98,81):
			c.draw_polyline(PackedVector2Array([Vector2(j,-240),Vector2(j+39,-183),Vector2(j+81,-240)]),DARK,7.,true)
		for y in [-249,-186]: c.draw_rect(Rect2(x,y,w,12),DARK)
		c.draw_texture_rect_region(WALK,Rect2(x,-267,w,35),Rect2(12,106,1510,275),tone)

func _laundry(x: int, w: int) -> void:
	_cable(x,-201.,x+w,-201.,47.)
	for i in range(1,7):
		var u := i/7.
		var point := Vector2(x+w*u,-201.+47.*sin(u*PI))
		var ink := Color("73695f") if i%2 else Color("909db4")
		_blocks.draw_texture_rect_region(FABRIC,Rect2(point.x-13,point.y,26,_rng.randi_range(34,58)),Rect2(78,698,453,427),ink)

func _awning(x: int, w: int, h: int, tint: Color) -> void:
	var c := _blocks
	c.draw_rect(Rect2(x,-h,w,43),Color("08121976"))
	c.draw_rect(Rect2(x,-h-29,w,38),Color("121c22"))
	var width := w/14.
	for j in 14:
		var tone := tint if j%2 else Color("ddceb5")
		c.draw_texture_rect_region(FABRIC,Rect2(x+j*width,-h-26,width+.5,38),Rect2(89,672,399,427),tone.lightened(.19))
	c.draw_rect(Rect2(x,-h+4,w,2),Color("594b40"))

func _stall(x: int, w: int, tint: Color) -> void:
	_awning(x,w,181,tint)
	for post in [x+11,x+w-17]: _pipe(post,-192.,0.)
	var last := x+w-25
	var px := x+25
	while px<last:
		var hue := tint.lerp(Color("ffc489"),_rng.randf())
		_blocks.draw_circle(Vector2(px,-149),3.6,hue.lightened(.33))
		Marks._glow(_blocks,Vector2(px,-149),Vector2(45,50),Color(hue,.41))
		if (px-x-25)%108==0: _reflections.append([px,hue])
		px += 27

# 雾只落在立面与步道之间。接缝两端共用整街坐标，镜头平移时亮带不会跟着人走。
func _air_between(n:int) -> void:
	var air:Color=[Color("a4b9c0"),Color("80b2be"),Color("a9b5bd"),Color("a0bab9"),Color("92b3cf")][_line]
	var knots:=[-353.,-187.,-102.,-37.,-5.,0.]
	var layers:=[0.,.078,.175,.194,.112,0.]
	var left:=1.+.11*cos(float(n)*1.9)
	var right:=1.+.11*cos(float(n+1)*1.9)
	for k in knots.size()-1:
		var y:float=knots[k]
		var bottom:float=knots[k+1]
		var a:float=layers[k]
		var b:float=layers[k+1]
		_blocks.draw_polygon(PackedVector2Array([Vector2(0,y),Vector2(WIDTH,y),
			Vector2(WIDTH,bottom),Vector2(0,bottom)]),
			PackedColorArray([Color(air,a*left),Color(air,a*right),Color(air,b*right),Color(air,b*left)]))

func _ground(main: String) -> void:
	var c := _blocks
	c.draw_rect(Rect2(0,-2,WIDTH+1,810),DARK)
	var skin: Texture2D = ROW
	var source := Rect2(0,744,1672,192)
	match main:
		"桥","堤","湾","帆","船":
			skin = PIER
			source = Rect2(2,748,1668,188)
		"厂","坊","车","仓":
			skin = MILL
			source = Rect2(2,715,1668,198)
		"廊","园","铺":
			skin = GREEN
			source = Rect2(3,702,1662,199)
	c.draw_texture_rect_region(skin,Rect2(0,-3,WIDTH,143),source,Color("7b8fa8"))
	c.draw_rect(Rect2(0,-4,WIDTH,3),Color("59909a5e"))
	c.draw_rect(Rect2(0,76,WIDTH,9),DARK)
	c.draw_texture_rect_region(HULL,Rect2(0,84,WIDTH,238),Rect2(0,13,1536,241),Color("343b43"))
	for x in range(0,WIDTH,145):
		c.draw_line(Vector2(x,0),Vector2(x-49,76),Color("08141d69"),1.7,true)
	for pool in _reflections:
		var x: float = pool[0]
		var warm: Color = pool[1]
		Marks._glow(c,Vector2(x,11),Vector2(134,28),Color(warm,.28))
		for k in 16:
			var dx := _rng.randf_range(-21.,21.)
			var y := 3+k*3
			c.draw_line(Vector2(x+dx,y),Vector2(x+dx+_rng.randf_range(6,24),y-1),Color(warm,.21-k*.012),1.8,true)

func _foreground() -> void:
	var c := _near
	# 近处的缆绳只掠过脚下和檐口，人物与拾取物保持可见。
	for n in range(-1,2):
		var left := -680+2960*n
		for j in [0,2,3]:
			var x: int = left+j*740
			c.draw_texture_rect_region(ROPE,Rect2(x,42,744,182),Rect2(0,0,1536,436),Color("151d26f5"))
		for x in [left+160,left+1870]:
			c.draw_line(Vector2(x-530,-712),Vector2(x+311,-228),Color("0d161e"),7.,true)
			c.draw_line(Vector2(x+311,-228),Vector2(x+1440,-530),Color("0d161e"),5.,true)
