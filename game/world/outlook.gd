extends Node2D
## 街面、对岸与楼梯间的窗。场景切换时一次绘制，两层景物沿各自的轴移动，窗格固定在墙上。
const MIST = preload("res://art/far.png")
const FRAME = preload("res://world/architecture.gd")
const MID := Vector2(800,450)
const INK := Color("0e1720")
const SKY := Color("233341")
const LIGHT := Color("caa576")
const FOCUS := Rect2(892,181,198,104)
var district := ""
var far := Node2D.new()
var near := Node2D.new()
var glass := Node2D.new()
var _rim := Node2D.new()
var _lights: Array[Node2D]=[]
var _streets: Array[Node2D]=[]
var _offsets: Array[Vector2]=[]

func _init() -> void:
	show_behind_parent=true
	add_child(far)
	add_child(near)
	far.draw.connect(_scene.bind(far,true,-800,2400))
	near.draw.connect(_scene.bind(near,false,-800,2400))
	_rim.draw.connect(_frame)

func install(house:Node2D) -> void:
	house.add_child(self)
	house.add_child(glass)
	house.add_child(_rim)

func change(area:String,panes:Array[Rect2]) -> void:
	if area==district: return
	district=area
	for aperture in glass.get_children():
		aperture.visible=false
		aperture.queue_free()
	_lights.clear()
	_streets.clear()
	_offsets.clear()
	visible=FRAME.PLAN.has(area)
	glass.visible=visible
	_rim.visible=visible
	if not visible: return
	far.queue_redraw()
	near.queue_redraw()
	_rim.queue_redraw()
	for pane:Rect2 in panes:
		var landing:=pane.position.x==910.
		if not landing and (pane.size.x<45 or pane.size.y<30 or pane.position.x>840): continue
		if area=="apartment" and pane.position.y<470: continue
		var rect:=FOCUS if landing else pane
		var opening:=Control.new()
		opening.position=rect.position
		opening.size=rect.size
		opening.mouse_filter=Control.MOUSE_FILTER_IGNORE
		opening.clip_contents=true
		glass.add_child(opening)
		var base:=Vector2(rect.size.x*.5,rect.size.y*.94)
		# 同一组窗各格看见连续的对岸。低窗和被木板封掉的部分保留原画。
		if area=="club" and rect.position.y==190:
			base.x=(430 if rect.position.x<600 else 755)-rect.position.x
		_offsets.append(base)
		for distant:bool in [true,false]:
			var layer:=Node2D.new()
			opening.add_child(layer)
			var scale_factor:=clampf(rect.size.y/320.,.15,.34)
			layer.scale=Vector2.ONE*scale_factor
			layer.draw.connect(_scene.bind(layer,distant,-1100,1100))
			if distant: _lights.append(layer)
			else: _streets.append(layer)
		# 房间里只在手绘窗玻璃下压入轮廓，保留旧窗纱、灯、办公桌和人物。
		opening.modulate.a=1. if landing else (.48 if area in ["office","club","fringe"] else .32)

func track(pan:Vector2,visibility:float,hour:float) -> void:
	if not visible: return
	var dusk:=smoothstep(17.,23.,hour)
	var haze:=clampf(visibility,.2,1.)
	var tint:=Color("fff3db").lerp(Color("b1c8dc"),dusk)
	far.position=Vector2(0,505)+pan*Vector2(.54,.125)
	near.position=Vector2(0,572)+pan*Vector2(.24,.05)
	far.modulate=Color(tint,.43+.38*haze)
	near.modulate=Color(tint,.72+.23*haze)
	for n in _offsets.size():
		_lights[n].position=_offsets[n]+pan*Vector2(.216,.063)-Vector2(0,11)
		_streets[n].position=_offsets[n]+pan*Vector2(.085,.028)
		_lights[n].modulate=Color(tint,.49+.38*haze)
		_streets[n].modulate=Color(tint,.76+.21*haze)

func _frame() -> void:
	if district=="apartment" or district=="": return
	var edge:=FRAME.trim(district)
	var iron:=FRAME.metal(district).darkened(.33)
	var borders:=3 if district in ["factory","scrapyard","subway"] else 2
	_rim.draw_rect(FOCUS.grow(3),iron,false,7.)
	for i in range(1,borders+1):
		var x:=FOCUS.position.x+FOCUS.size.x*i/(borders+1)
		_rim.draw_rect(Rect2(x-2,181,4,104),iron)
		_rim.draw_rect(Rect2(x-2,181,1,104),edge.darkened(.3))
	for y:int in [181,202,285]:
		_rim.draw_rect(Rect2(890,y,202,4),iron)
		_rim.draw_rect(Rect2(890,y,202,1),edge.darkened(.26))
	_rim.draw_rect(Rect2(887,288,209,4),iron)

func backdrop(c:CanvasItem) -> void:
	if district in ["","apartment"] or not visible: return
	c.draw_rect(Rect2(873,170,221,144),Color("10171d"))
	c.draw_texture_rect_region(MIST,FOCUS,Rect2(396,5,797,414),Color("687e96"))
	# 窗外有雾，内部梁、玻璃压线和雨丝由靠前的独立层遮挡。
	c.draw_rect(FOCUS,Color("101e344f"))

static func _line(c:CanvasItem,x:float,y:float,xx:float,yy:float,tint:Color,w:=2.) -> void:
	c.draw_line(Vector2(x,y),Vector2(xx,yy),tint,w,true)

static func _light(c:CanvasItem,x:float,y:float,tint:Color) -> void:
	c.draw_circle(Vector2(x,y),6.,Color(tint,.16))
	c.draw_circle(Vector2(x,y),2.1,tint)

# 城市中景只沿天际线布置少量灯窗，窗内外沿用同一栋楼的剪影。
func _scene(c:Node2D,distant:bool,begin:int,end:int) -> void:
	if district=="": return
	var shade:=SKY if distant else INK
	var edge:=shade.lightened(.067)
	var lamp:=Color(LIGHT,.32 if distant else .59)
	var step:=355 if distant else 431
	var shift:=109 if distant else -109
	# 将剪影落到同侧堤岸。水面和候船轮廓之间保留空隙。
	if district!="ferry":
		c.draw_rect(Rect2(begin,0,end-begin,176),shade)
		c.draw_rect(Rect2(begin,0,end-begin,1.5),edge.darkened(.24))
	else:
		# 地平线向岸边延伸，船底压住水线，窗外只留一艘候渡船。
		var crop:=Rect2(0,MIST.get_height()*.79,MIST.get_width(),MIST.get_height()*.21)
		c.draw_texture_rect_region(MIST,Rect2(begin,-5,end-begin,188),crop,Color("42505a") if distant else Color("304355"))
		_line(c,begin,-4,end,-4,edge,2.)
	for i in range(floori(float(begin)/step),ceili(float(end)/step)+1):
		var x:=i*step+shift
		var h:=106+posmod(i*53,95)
		if distant: h+=43
		match district:
			"apartment","office","club":
				var tower:=district=="office"
				if tower: h+=83
				if district=="club" and not distant:
					# 隔河廊亭和灯柱。
					var left:=x-110
					c.draw_rect(Rect2(left,-48,step+1,63),shade)
					for n in 12:
						c.draw_rect(Rect2(left+n*36,-70,3,24),shade)
					_line(c,left,-70,left+step,-70,shade,4.)
					_line(c,x,-70,x,-152,shade,5.)
					c.draw_rect(Rect2(x-9,-160,18,19),shade)
					c.draw_rect(Rect2(x-6,-158,12,14),lamp)
					_light(c,x,-151,LIGHT)
					continue
				for n in 2:
					var a:=x+n*177
					var high:=h+posmod(i*31+n*57,94)-57
					var w:=119 if tower else 151
					c.draw_rect(Rect2(a,-high,w,high+18),shade)
					c.draw_rect(Rect2(a+9,-high-16,w-31,16),shade)
					c.draw_rect(Rect2(a,-high,w,3),edge)
					_line(c,a+19,-high,a+19,-high-56,shade,3.)
					if tower:
						for off in [13,35,75,96]:
							c.draw_rect(Rect2(a+off,-high+7,3,high-13),edge)
						_light(c,a+19,-high-56,Color("cc775a"))
					else:
						_line(c,a+8,-high-48,a+31,-high-48,shade,2.)
					for floor_y in range(22,high,31):
						for col in 5:
							var key:=posmod((a+floor_y)*73+col*51+floor_y*col,39)
							if key>14: continue
							if tower and key<4: _light(c,a+17+col*19,-floor_y+4,lamp)
							else: c.draw_rect(Rect2(a+12+col*19,-floor_y,11,8),lamp if key<4 else edge)
			"factory","depot":
				var shed:=h*.48
				c.draw_rect(Rect2(x,-shed,step+1,shed+52),shade)
				for n in 4:
					var xx:=x+n*step*.25
					c.draw_colored_polygon(PackedVector2Array([Vector2(xx,-shed),Vector2(xx+step*.25,-shed-32),Vector2(xx+step*.25,-shed)]),shade)
					# 个别工位亮灯，避免整排厂房等距发光。
					var lit:=posmod(i*19+n*7,11)<3
					for bay in 4:
						var light:=lit and posmod(bay+i+n,5)!=0
						c.draw_rect(Rect2(xx+15+bay*12,-shed+9,10,7),Color(lamp,lamp.a*.59) if light else edge)
				if district=="factory":
					for n in 2:
						var xx:=x+n*37
						var top:=-h-n*39
						c.draw_rect(Rect2(xx,top,22,-top-shed),shade)
						c.draw_rect(Rect2(xx-2,top,26,5),edge)
						_light(c,xx+11,top,Color("cb7a58"))
				else:
					var top:=-h-32
					for dx in [-12,12]: _line(c,x,-shed,x+dx,top,shade,7.)
					_line(c,x-32,top+8,x+145,top-74,shade,11.)
					_line(c,x,top-82,x+144,top-74,shade,2.)
					_line(c,x,top-82,x,top+22,shade,5.)
					_line(c,x+139,top-70,x+139,top+40,shade,2.)
					c.draw_rect(Rect2(x-36,top,57,29),shade)
					c.draw_rect(Rect2(x+3,top+4,13,8),lamp)
			"scrapyard","fringe":
				var radius:=34 if district=="scrapyard" else 22
				var high:=h+(0 if district=="scrapyard" else 85)
				for sign_dir in [-1,1]:
					_line(c,x+radius*sign_dir,6,x,-high,shade,5.)
					for n in 7:
						_line(c,x+sign_dir*radius*(7-n)/7.,-high*n/7.,x-sign_dir*radius*(6-n)/7.,-high*(n+1)/7.,shade,2.)
				if district=="scrapyard":
					for k in [32,57,79]: _line(c,x-45,-high+k,x+45,-high+k,shade,5.)
					for n in 7:
						var top:=posmod(n*29+23*i,73)+28
						c.draw_rect(Rect2(x+n*61,-top,60,top+6),shade)
						c.draw_rect(Rect2(x+n*61+4,-top+3,46,5),edge)
				else:
					_line(c,x,-high-32,x,-high+44,shade,3.)
					c.draw_arc(Vector2(x-17,-high+66),21,.3,PI+.26,17,shade,9.,true)
					_light(c,x,-high-32,Color("e27559"))
				var span:=PackedVector2Array()
				var next_height:=high+posmod((i+1)*53,95)-posmod(i*53,95)
				for k in 17:
					span.append(Vector2(x+step*k/16.,-lerpf(high,next_height,k/16.)+44.+sin(PI*k/16.)*43.))
				c.draw_polyline(span,shade,1.7,true)
			"subway":
				var top:=-185 if distant else -106
				c.draw_rect(Rect2(x,top,step+1,24),shade)
				c.draw_rect(Rect2(x,top,step+1,2),edge)
				c.draw_rect(Rect2(x,top,38,-top+42),shade)
				_line(c,x+19,top+88,x+87,top+7,shade,12.)
				_line(c,x+19,top+88,x-49,top+7,shade,12.)
				_line(c,x+19,top,x+19,top-98,shade,5.)
				_line(c,x,top-82,x+step,top-82,shade,1.8)
				_light(c,x+19,top-38,lamp)
			"ferry":
				if distant:
					c.draw_rect(Rect2(x,-h,32,h),shade)
					c.draw_rect(Rect2(x-8,-h,48,6),shade)
					c.draw_rect(Rect2(x+4,-h-23,23,21),shade)
					_light(c,x+15,-h-12,LIGHT)
				elif i==0 or (c==near and i==3):
					# 低矮客轮，甲板之上留出一线水天。
					c.draw_colored_polygon(PackedVector2Array([Vector2(x,-2),Vector2(x-35,-45),Vector2(x+289,-45),Vector2(x+269,-2)]),shade)
					c.draw_rect(Rect2(x+17,-81,209,46),shade)
					c.draw_rect(Rect2(x+129,-110,74,39),shade)
					c.draw_rect(Rect2(x+55,-141,26,72),shade)
					for k in 11: c.draw_rect(Rect2(x+24+k*18,-73,10,9),lamp if k%3 else edge)
					_line(c,x+155,-110,x+155,-162,shade,4.)
					_light(c,x+155,-162,LIGHT)
					for n in range(9):
						var dx:=x+36+posmod(n*17,92)
						_line(c,dx,n*4,dx+12+n%5,n*4,Color(LIGHT,.21-.02*n),2.)
