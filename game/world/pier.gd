extends Node2D
## 临时渡船。左边候船室可原路返回，走过登船板后才会启航。
const BACKDROP := preload("res://art/pier.png")
const PORT := preload("res://art/far.png")
const SHORE := preload("res://art/foreshore.png")
const Art := preload("res://ui/icons.gd")
const ORIGIN := Vector2(196.0,105.24)
const FRAME := Rect2(ORIGIN,Vector2(1672,941)*0.72)
const LAMP := Vector2(574,416)
const BOW := Vector2(1246,464)
const SIGNAL := Vector2(1026,309)
const EDGE := Color("171c1f")
const Weather = preload("res://world/weather.gd")
var _air: Weather
var _time := 0.0
var _screen := Node2D.new()
var _pool := GradientTexture2D.new()
var _actor := Vector2.ZERO
var _focus := Vector2.ZERO
var _tide := 700.0
var _dark := 0.0
var _rescue := false
var _nearing := 0.0
var _exhaust := 0.0
var _rain := 0.0
var _paint := ShaderMaterial.new()
var _water_delivery := 0

func _init() -> void:
	var plate:=Sprite2D.new()
	plate.centered=false
	plate.position=ORIGIN
	plate.scale=FRAME.size/BACKDROP.get_size()
	plate.texture=BACKDROP
	_paint.shader=preload("res://world/pier_paint.gdshader")
	plate.material=_paint
	plate.show_behind_parent=true
	add_child(plate)
	add_child(_screen)
	_screen.z_index = 1
	_screen.draw.connect(_weather)
	_pool.width = 256
	_pool.height = 256
	_pool.fill = GradientTexture2D.FILL_RADIAL
	_pool.fill_from = Vector2(0.5,0.5)
	_pool.fill_to = Vector2(1,0.5)
	_pool.gradient = Gradient.new()
	_pool.gradient.colors = PackedColorArray([Color.WHITE,Color("ffffff67"),Color("ffffff18"),Color("ffffff00")])
	_pool.gradient.offsets = PackedFloat32Array([0,0.21,0.59,1])

func setup(s,air: Weather) -> void:
	_air=air
	_tide = {"low":724.0,"west":677.0,"east":657.0}[s.harbor.tide(s.day.day)]
	_rescue = s.day.scarce
	_water_delivery=clampi(s.market.given,0,2)
	queue_redraw()

func frame(m, delta: float) -> void:
	_time += delta
	_rain = _air.intensity
	_dark = smoothstep(18.0,21.0,_air.hour)
	_paint.set_shader_parameter("rain",_rain)
	_paint.set_shader_parameter("wetness",_air.wetness)
	_paint.set_shader_parameter("clarity",_air.visibility)
	_paint.set_shader_parameter("drift",_air.drift)
	_paint.set_shader_parameter("warmth",smoothstep(0.,18.,_air.temperature))
	_paint.set_shader_parameter("darkness",_dark)
	_actor = m.player.position
	_nearing = smoothstep(996,1149,_actor.x)
	_exhaust += delta*(.16+.02*_nearing)
	_paint.set_shader_parameter("seconds",_time)
	_paint.set_shader_parameter("board",_nearing)
	# 摄影机仍用正常跟随、滚轮和远近景切换，最远只退到候船室完整入镜。
	var zoom: float = maxf(m.stage.scale.x,1.36)
	var extents: Vector2 = m.CENTER/zoom
	var center: Vector2 = m.stage.to_local(m.CENTER)
	_focus = center.clamp(FRAME.position+extents+Vector2.ONE,FRAME.end-extents-Vector2.ONE)
	m.stage.scale = Vector2.ONE*zoom
	m.stage.position = m.CENTER-_focus*zoom
	_screen.queue_redraw()

func _glow(c: CanvasItem, p: Vector2, radius: Vector2, color: Color) -> void:
	c.draw_texture_rect(_pool,Rect2(p-radius,radius*2),false,color)

func _draw() -> void:
	# 恢复灯火颜色，保留原画里雨痕与灯罩投影。
	for item in [[LAMP,Vector2(114,199)],[BOW,Vector2(63,86)],[Vector2(410,319),Vector2(69,58)]]:
		var p: Vector2 = item[0]
		var box: Vector2 = item[1]
		_glow(self,p,box,Color("ffc37f24"))
	_glow(self,LAMP+Vector2(0,187),Vector2(159,69),Color("ffc68537"))
	_glow(self,BOW+Vector2(0,155),Vector2(57,78),Color("f4bd6732"))
	# 靠船侧加防滑登船板，板面、候船室门和角色鞋底共用 y=615。
	_glow(self,Vector2(1182,622),Vector2(143,11),Color("020607cc"))
	draw_rect(Rect2(1078,614,209,6),Color("0d1518"))
	for i in 14:
		var x := 1078+i*15
		var grain := Color("625f59") if i%3 else Color("625965")
		draw_texture_rect_region(BACKDROP,Rect2(x,612,14.5,7),Rect2(435+i*8,703,48,19),grain)
		draw_line(Vector2(x,612),Vector2(x+14,612),Color("917e67a3"),0.7,true)
		draw_circle(Vector2(x+7,616),0.7,EDGE)
	for x in [1081,1281]:
		draw_rect(Rect2(x-3,609,6,13),Color("20292e"))
		draw_rect(Rect2(x-2,610,4,2),Color("6a777d"))
	# The same relief bottles are staged on shore only after a donation.
	if _rescue:
		_glow(self,Vector2(816,613),Vector2(83,12),Color("000306e7"))
		draw_texture_rect_region(SHORE,Rect2(776,568,69,50),Rect2(12,518,631,490),Color("a39883"))
		for i in _water_delivery:
			Art.draw_item(self,"water",Rect2(815+i*11,542,12,30),Color("a5bbcb"))

func _swells(c: Node2D) -> void:
	# 水线压在近处码头木板下，随着潮水露出不同长度的木桩。
	var water := _tide+2*sin(_time*1.5)
	var crest := PackedVector2Array()
	for i in 124:
		var height := water+sin(i*0.3+_time*1.4)*1.15+cos(i*0.88-_time)*0.74
		crest.append(Vector2(185+i*10,height))
	var sea := crest.duplicate()
	sea.append(Vector2(1415,790))
	sea.append(Vector2(185,790))
	var uv := PackedVector2Array()
	for i in sea.size():
		var point := sea[i]
		var u := clampf((point.x-184)/1232,0.0,1.0)
		var v := 717.0+5.*sin(_time*1.17+i*.51) if i<crest.size() else 939.0
		uv.append(Vector2(u,v/PORT.get_height()))
	var water_color:=Color("485b6b").lerp(Color("283948"),_dark)
	c.draw_polygon(sea,PackedColorArray([water_color]),uv,PORT)
	c.draw_polyline(crest,Color("75888d2e"),.72,true)
	for i in 93:
		var span := 1.5+i%17
		var d := fposmod(i*77.719,125.0)
		var x := 190+fposmod(i*51.435+sin(_time*0.5+i*1.5)*7.8,1210)
		var y := water+d+sin(x*0.13+_time)*1.6+4
		c.draw_line(Vector2(x,y),Vector2(x+span,y+0.3),Color("a5c8ce",0.18*(1-d/126.0)),0.8,true)
	for light: Vector2 in [LAMP,BOW,SIGNAL]:
		var tint := Color("ffc377")
		if light==SIGNAL: tint = Color("e1694d").lerp(Color("8de1c5"),_nearing)
		for i in 36:
			var x := light.x+sin(_time*1.21+i*9.13)*(11+i*0.8)
			var y := water+7+i*3+sin(_time*1.37+i*9.6)*1.8
			var opacity := (0.55+sin(_time*2+i)*0.32)*(1.0-i/36.0)*0.33
			if light==SIGNAL: opacity*=0.35
			_glow(c,Vector2(x,y),Vector2(11+i%7,1.6),Color(tint,opacity))
			if i%3==0: _glow(c,Vector2(x,y),Vector2(23,17),Color(tint,opacity*0.30))

func _mooring(c: Node2D) -> void:
	# The foreground moves faster than the painted deck. Keep the wide stone
	# footing below the frame, leaving only the worn iron, rope and chain.
	var shift := -0.25*(_focus.x-800)
	var tone:=Color("727c86").lerp(Color("445363"),_dark)
	# 登船通道留空。缆桩只出现在系缆点，近侧渔具比桩移动得略快。
	for rect: Rect2 in [Rect2(49,651,535,149),Rect2(978,663,453,126)]:
		rect.position.x+=shift
		c.draw_texture_rect_region(SHORE,rect,Rect2(0,0,1536,427),tone)
	c.draw_texture_rect_region(SHORE,Rect2(484+shift*1.36,684,188,149),
		Rect2(0,529,634,495),tone.darkened(.29))
	if _rescue:
		c.draw_texture_rect_region(SHORE,Rect2(1321+shift*1.31,640,91,170),
			Rect2(691,444,311,578),tone.darkened(.22))

func _weather() -> void:
	var c := _screen
	_swells(c)
	_mooring(c)
	var beat := 0.53+0.39*sin(2.2*_time)
	var signal_color := Color("fb3e23").lerp(Color("7deac4"),_nearing)
	_glow(c,SIGNAL,Vector2(44,45),Color(signal_color,beat*0.49))
	c.draw_circle(SIGNAL,4,signal_color)
	c.draw_circle(SIGNAL,2.3,Color("fff3de",beat))
	# 引擎升温后烟气被风吹向屋顶，栈桥指示灯随登船改色。
	for i in 11:
		var u := fposmod(i*0.097+_exhaust,1.0)
		var center := Vector2(1251+(450.*_air.wind-22.)*u*u,383-69*u+sin(i+_time*0.44)*3)
		_glow(c,center,Vector2(14+63*u,13+29*u),Color("112028",(1-u)*0.46))
	var glow := smoothstep(0.1,0.8,_nearing)
	_glow(c,Vector2(1228,600),Vector2(156,76),Color("ebbb74",glow*0.23))
	_glow(c,LAMP,Vector2(68,48),Color("ffc27e3e"))
	c.draw_line(LAMP-Vector2(13,0),LAMP+Vector2(13,0),Color("ffe8bf"),2.1,true)
	_glow(c,BOW,Vector2(31,26),Color("fac37c47"))
	var drift := 107.*sin(_air.drift*.34)
	var haze := 1.-_air.visibility
	_glow(c,Vector2(1144+drift,384),Vector2(382,136),Color("d1d9de",.23*haze))
	_glow(c,Vector2(666+drift*.6,659),Vector2(730,42),Color("d3d3c5",.16*haze))
	# 水洼映照窗口，脚边小圈在屋檐外才出现。
	for i in 78:
		var lamp := LAMP if i%3 else BOW
		var x := lamp.x+sin(i*3.713+_time*0.62)*(12+i*0.45)
		var y := 601+fmod(i*17.3,32.0)
		var alpha := (0.5+0.5*sin(_time*(1.71+i%7*.126)+i*17.1))*0.27*_air.wetness
		c.draw_line(Vector2(x,y),Vector2(x+3+i%9,y),Color("ffdbac",alpha),0.7,true)
	var local := _air.rain_at(_actor)
	if local>.01:
		for i in 3:
			var progress := fmod(i*0.33+_time*(1.08+i*.17),1.0)
			var ripple := Vector2(_actor.x+(i-1)*23,618+i%2*4)
			c.draw_set_transform(ripple,0,Vector2(1,0.18))
			c.draw_circle(Vector2.ZERO,2+16*progress,Color("a2bcc4",(1-progress)*0.34*local),false,1.3,true)
		c.draw_set_transform(Vector2.ZERO,0)
	var view := get_global_transform().affine_inverse()*preload("res://world/night_frame.gd").rect(self)
	_air.showers(c,view,Rect2(FRAME.position,Vector2(FRAME.size.x,530)),434)
	# 候船室屋檐的滴水和落点同源，雨停后仍有短暂的余滴。
	var runoff := .7*_rain+.3*_air.wetness
	for n in roundi(17.*runoff):
		var drop := fposmod(_time*(.71+n%7*.073)+n*.463,1.)
		var x := 981.+n%4*6.+_air.wind*drop*114.
		var p := Vector2(x,397.+drop*drop*224.)
		if drop<.97: c.draw_line(p,p+Vector2(_air.wind,1)*drop*9.,Color("adccdd",.49*runoff),.76,true)
		else: _glow(c,Vector2(x,612),Vector2(8.,1.8),Color("d4e3ed",.46*runoff))
