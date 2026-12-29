extends RefCounted
## 人流、湿脚印与玻璃上的雨是同一帧里的几层。人数取自有效队列，开门与入店
## 改变实体的动作与光色。没有剧情计时器，也不改写任何经营状态。
const Weather = preload("res://world/weather.gd")
const Signs = preload("res://world/passage_signs.gd")
const Walker = preload("res://world/keeper_3d.gd")
const HATCH = preload("res://art/trunk.png")
const FLASK=preload("res://art/harbor_props.png")
const WALK_DEPTH:=21.5
var passer:Walker
var advert:Sprite3D
var estate:Sprite3D
var _reflections:Array[Sprite3D]=[]
var rain := 1.0
var drift := 0.
var film := 0.
var hour := 7.
var chill := 0.0
var _openness := 0.0
var _line := 0
var _step := 0.0
var _wet := 0.0
var _arrivals := 0
var _day := -1
var _open := false
var _light := 0.0

func quay(shop) -> void:
	# 杯子搁在秤的左边，货架顶层以上，不占售货格。旧壶的把手朝柜内。
	for row in [[Rect2(115,421,222,378),Rect2(687,193,43,73)],
			[Rect2(468,500,338,268),Rect2(724,234,42,33)]]:
		var box:Rect2=row[1]
		shop._plane(FLASK,Rect2(box.position+Vector2(3,2),box.size),13.89,4,row[0]).modulate=Color("06090bae")
		shop._plane(FLASK,box,13.81,4,row[0]).modulate=Color("b1afa6")
	# The ferry advert hangs under the eaves opposite the store. Its hooks,
	# hull and neon letters all belong to the same painted sign.
	var crop:Rect2=Signs.PLAQUES.ferry
	advert=shop._plane(Signs.SIGNS,Rect2(227,352,97,97*crop.size.y/crop.size.x),39.7,-3,crop)
	advert.name="QuayAdvert"
	var rear:=Node2D.new()
	var car:Texture2D=shop._surface(Vector2i(256,198),rear,_tailgate.bind(rear),false)
	estate=shop._plane(car,Rect2(219,444,99,76.57),34.,-2)
	estate.name="ParkedEstate"
	var light:=GradientTexture2D.new()
	light.fill=GradientTexture2D.FILL_RADIAL
	light.fill_from=Vector2(.5,.5)
	light.fill_to=Vector2(1.,.5)
	light.gradient=Gradient.new()
	light.gradient.colors=PackedColorArray([Color.WHITE,Color("f86f3955"),Color("b94a2300")])
	light.gradient.offsets=PackedFloat32Array([0.,.26,1.])
	for x in [224.,313.]:
		_reflections.append(shop._plane(light,Rect2(x-9,471,18,31),33.96,-1))
		_reflections.append(shop._plane(light,Rect2(x-8,513,16,55),33.5,-1))
	# This pedestrian crosses the quay. It never shares a slot with the
	# trade queue and cannot trigger a greeting, footstep or door sound.
	passer=Walker.new("patrol")
	passer.name="QuayPedestrian"
	passer.hide()
	shop.set3.add_child(passer)
	passer.set_stride(1.24,1.7)

func _tailgate(c:Node2D) -> void:
	# The trunk illustration ends at the rear bumper. Complete the two
	# tires below the crop and turn the wet pillars in towards the roof.
	c.draw_set_transform(Vector2(128,185),0.,Vector2(1.,.085))
	c.draw_circle(Vector2.ZERO,126,Color("04090799"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	for x in [22,201]:
		c.draw_texture_rect_region(HATCH,Rect2(x,138,33,54),Rect2(9,525,96,345),Color("322b31"))
	c.draw_texture_rect_region(HATCH,Rect2(1,92,254,67),Rect2(0,506,1672,435))
	for y in 92:
		var inset:=1.+23.*pow(1.-y/92.,1.8)+66.*pow(1.-y/92.,26.)
		var w:=256.-2.*inset
		var uv:=Rect2(57.,330.,460.,18.) if y<13 else Rect2(0.,(y-13)*506./79.,1672.,7.)
		c.draw_texture_rect_region(HATCH,Rect2(inset,y,w,1.),uv)

func _quay_tick(shop) -> void:
	var dusk:=smoothstep(15.,20.,hour)
	var reduced:bool=shop.T.reduced
	advert.modulate=Color("c0c7c9").lerp(Color("fae1c1"),dusk)
	estate.modulate=Color("b7c9d1").lerp(Color("626e84"),dusk)
	var lamp:=.61+dusk*.23+.16*film
	for i in _reflections.size():
		var glow:=lamp
		if i%2==1: glow*=film*(.5 if reduced else .51+.09*sin(shop.clock*2.9+i))
		_reflections[i].modulate=Color("ff7241",glow)
	var time:float=shop.clock
	var leg:=floori(time/15.)
	var along:=fposmod(time,15.)*1.29
	var facing:=1 if leg%2==0 else -1
	var unit:float=shop._unit(WALK_DEPTH)
	var x:=along/unit-145. if facing==1 else 695.-along/unit
	passer.visible=not reduced and x>-79. and x<647.
	if not passer.visible: return
	passer.position=shop._point(x,shop.MID.y+shop.FLOOR_OFFSET/WALK_DEPTH,WALK_DEPTH)
	passer.lighting(Color("374757"),Color("111c20"),-.7)
	for mat in [passer.surface,passer.finish,passer.complexion]:
		mat.set_shader_parameter("air",.41+.27*rain)
	passer.perform("walk",along/1.24,facing,0.,false,film>.3,time)

func tick(shop, delta: float, air: Weather) -> void:
	var s = shop._s
	var d = s.day
	var t = s.trade
	var opening: bool = d.shop=="open"
	if d.day!=_day:
		_wet = 0.0
		_day = d.day
		_line = 0
		_open = false
		_light = 0.0
	_open=opening
	_light = move_toward(_light,float(_open),delta*1.9)
	var waiting: int = maxi(t.queue.size()-1,0) if opening and not s.flow.modern else 0
	if waiting!=_line:
		_step=0.66
		_line=waiting
	_step=maxf(0,_step-delta)
	_arrivals=t.arrived if d.shop in ["open","closed"] else 0
	hour = air.hour
	drift = air.drift
	var cold := 1.-smoothstep(4,14,air.temperature)
	chill = maxf(cold,1.-smoothstep(6,11,d.temperature))
	rain = air.intensity
	film = maxf(rain,air.wetness*.75)
	_quay_tick(shop)
	_openness=shop.openness
	var transfer := minf(1.,.15+_arrivals*.12)*film
	_wet = maxf(0.,_wet-delta*(.021-.014*air.humidity))
	if opening and shop.openness>.02:
		_wet = minf(1.,maxf(_wet,transfer)+delta*rain*shop.openness*.51)
	var power := _light*(.94+.03*sin(shop.clock*5.27)+.03*sin(shop.clock*11.69))
	shop._lens.set_shader_parameter("trading",power)
	shop._lens.set_shader_parameter("entry",shop.openness)
	shop._lens.set_shader_parameter("draft",chill)
	shop._lens.set_shader_parameter("rain",rain)
	shop._lens.set_shader_parameter("wet",_wet)
	shop._lens.set_shader_parameter("seconds",shop.clock)
	# 雨天街上的车灯从左向右掠过。关门后只有固定窗透光。
	var pass_time:=fposmod(shop.clock+1.7,21.7)
	var arc:=pass_time/3.8
	var beam:=0. if shop.T.reduced or arc>=1. else sin(PI*arc)*film
	shop._lens.set_shader_parameter("headlights",Vector2(arc,beam))

func waiting_window(shop) -> void:
	var c: Node2D = shop.spray
	var t: float = shop.clock
	var glimmer := .65+.22*sin(t*1.95)+.09*sin(t*1.35)
	for x in [96.,269.,401.]:
		c.draw_circle(Vector2(x,237.+9.*sin(x)),1.48,Color("ffd59d",glimmer*.55))

func foreground(shop) -> void:
	var c: Node2D = shop._overlay
	var t: float = shop.clock
	var shade := 1.-smoothstep(18,22,hour)
	var lamp: Vector2 = shop.projected(shop._point(897,238,shop.GLASS))
	var z: float = tan(deg_to_rad(shop.V_ANGLE)*.5)/tan(deg_to_rad(shop.camera.fov)*.5)
	z*=shop.GLASS/(shop.GLASS+shop.camera.position.z)
	c.draw_set_transform(lamp,0,Vector2.ONE*z)
	# A gust displaces the dust inside the fluorescent cone.
	for j in 68:
		var age := fposmod(.821*j+t*(.047+.009*(j%5)),1.)
		var x := (j%29-14)*12.6 + sin(t*.62+j)*22 + _openness*31*age
		var y := 19.+age*242.
		var alpha := (.08+.105*sin(age*PI))*sin(PI*age)*shade
		c.draw_circle(Vector2(x,y),.67+.4*(j%2),Color("ffebbf",alpha))
	c.draw_set_transform(Vector2.ZERO,0)
	# Distinct heel and toe marks lead from the wet threshold to the desk.
	if _wet>0:
		for n in 7:
			if shop.visitor.visible and not shop._leaving and n>0 and shop._guest_position()<463+n*35.: break
			var x := 449.+n*34.
			var y := 630.+n*6.+(4.2 if n%2==0 else -4.2)
			var at: Vector2 = shop.projected(shop._point(x,y,shop.FLOOR_OFFSET/(y-shop.MID.y)))
			var wet := _wet*(1.-n*.085)
			c.draw_set_transform(at,.12+sin(n*1.7)*.13,Vector2(z,z*.23))
			c.draw_circle(Vector2.ZERO,13,Color("071017",wet*.66))
			c.draw_circle(Vector2(-20,0),8.5,Color("080c10",wet*.59))
			c.draw_arc(Vector2.ZERO,12,0,PI*.71,14,Color("c2d4df",wet*.36),2,true)
		c.draw_set_transform(Vector2.ZERO,0)
