extends Node2D
const NightFrame=preload("res://world/night_frame.gd")
## 旧港街。背景随相机缓慢漂移，栈桥、阶梯和地面实景与角色共用脚点。
const Weather = preload("res://world/weather.gd")
const Signs = preload("res://world/passage_signs.gd")
const Marks=preload("res://world/waymarks.gd")
const City = preload("res://raid/districts.gd")
const T = preload("res://ui/theme.gd")
const PORT = preload("res://art/port.png")
const RAIN = preload("res://art/rain.png")
const FRONT = preload("res://art/fixtures.png")
const STREET = preload("res://art/street.png")
const CATWALK = preload("res://art/gangway.png")
const QUAY = preload("res://art/foreshore.png")
const CARGO := Rect2(12,518,631,490)
const CHAIN := Rect2(0,0,1536,427)
const DECK := 465.0
const ROAD := 615.0
const STEPS := [291,775,1150]
const DOORS := [362,780,1400]
const HUES := [Color("efc288"),Color("e98063"),Color("f4c977")]
const INK := Color("0b1014")
const METAL := Color("28333b")
const RIM := Color("697982")
const SIGNAL := Color("8edac7")
var _walls := ShaderMaterial.new()
var _age := 0.0
var _reflection_time := 0.0
var _storm := 0.62
var _air: Weather
var _tide := ""
var _session
var _repairs := {}
var _freight := false
var _supplies := false
var _night := -1.0
var _boat := false
var _empty := false
var _ready_to_draw := false
var _building := Node2D.new()
var _ship := Node2D.new()
var _haze := Node2D.new()
var _road := Node2D.new()
var _surface := ShaderMaterial.new()
var _pier := Node2D.new()
var _rail := Node2D.new()
var _rain := Node2D.new()
var _front := Node2D.new()
var _light: GradientTexture2D
var _wet := Rect2()
var receiver:=preload("res://world/signal_receiver.gd").new()
var test_lamp:=preload("res://world/gantry_test.gd").new()
var trail_stage := preload("res://world/trail_stage.gd").new()

func _init() -> void:
	for node in [_ship,_haze,_building,_road,_pier,_rail,_front,trail_stage,receiver,test_lamp,_rain]: add_child(node)

func setup(s,air: Weather) -> void:
	_air=air
	if not _ready_to_draw:
		_ready_to_draw = true
		_light = GradientTexture2D.new()
		_light.width = 192
		_light.height = 192
		_light.fill = GradientTexture2D.FILL_RADIAL
		_light.fill_from = Vector2(0.5,0.5)
		_light.fill_to = Vector2(1,0.5)
		_light.gradient = Gradient.new()
		_light.gradient.colors = PackedColorArray([Color.WHITE,Color("ffffff61"),Color("ffffff15"),Color("ffffff00")])
		_light.gradient.offsets = PackedFloat32Array([0,.24,.63,1])
		_walls.shader=preload("res://world/facade.gdshader")
		_building.material=_walls
		_building.draw.connect(_buildings)
		_ship.draw.connect(_boat_draw)
		_haze.draw.connect(_sea_fog)
		_surface.shader = preload("res://world/road.gdshader")
		_road.material = _surface
		_road.draw.connect(_pavement)
		_road.queue_redraw()
		_pier.draw.connect(_deck)
		_rail.draw.connect(_guard)
		_front.draw.connect(_foreground)
		_rain.draw.connect(_weather)
		_rail.z_index = 1
		_front.z_index = 1
		_rain.z_index = 1
	_session = s
	_repairs = s.harbor.shortcuts.duplicate()
	_freight = not s.inv.list_at("freight").is_empty() or s.day.day%3==0
	_supplies = s.harbor.registered and not s.day.scarce
	_tide = s.harbor.tide(s.day.day)
	_storm = air.intensity
	_grade()
	_boat = s.harbor.boat(s.day.day)
	_empty = s.inv.list_at("shore").is_empty()
	_ship.visible = _boat and not s.harbor.roaming
	for part in [_haze,_building,_road,_pier,_rail,_front]: part.visible=not s.harbor.roaming
	trail_stage.visible = s.harbor.roaming
	if trail_stage.visible: trail_stage.bind(self,s)
	receiver.bind(s)
	test_lamp.follow(trail_stage)
	_wet = Rect2()
	if _tide=="west": _wet = Rect2(450,598,160,28)
	if _tide=="east": _wet = Rect2(950,598,190,28)
	_pier.queue_redraw()
	_rail.queue_redraw()
	_front.queue_redraw()
	_building.queue_redraw()

# Use the actual expedition clock. Packing and pausing freeze the change in light.
func door_light(i:int) -> float:
	if _session and _session.flow.modern and (_session.flow.stage=="walk"): return 0.
	if _session.flow.modern: return 1. if i==1 else 1.-.6*_night
	if _repairs.get(["apartment","ferry","depot"][i],false): return 1.
	return 1.-smoothstep(.28+i*.08,.76+i*.09,_night)

func _grade() -> void:
	_night = smoothstep(18.,22.,_air.hour)
	_storm = _air.intensity
	var cool := 1.-smoothstep(1.,16.,_air.temperature)
	_building.modulate = Color("fff4e2").lerp(Color("94afc5"),.30*_storm+.48*_night+.22*cool)
	_pier.modulate = Color.WHITE.lerp(Color("a9bec9"),_night).darkened(.085*_air.wetness)
	_rail.modulate = Color.WHITE.lerp(Color("aebbc9"),_night+.08*cool).darkened(.07*_air.wetness)
	_haze.modulate.a = .08+.82*(1.-_air.visibility)
	_front.modulate = Color.WHITE.lerp(Color("9eaab4"),_night).darkened(.13*_air.wetness)
	_walls.set_shader_parameter("rain",_storm)
	_walls.set_shader_parameter("night",_night)
	_walls.set_shader_parameter("lit",Vector3(door_light(0),door_light(1),door_light(2)))
	_surface.set_shader_parameter("night",_night)
	_surface.set_shader_parameter("rain",_storm)
	_surface.set_shader_parameter("wetness",_air.wetness)
	_surface.set_shader_parameter("drift",_air.drift)
	_surface.set_shader_parameter("seconds",_age)

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _ready_to_draw: return
	_age += delta
	_grade()
	_reflection_time += delta*_storm
	var frame := get_global_transform().affine_inverse()*NightFrame.rect(self)
	var pan := frame.get_center().x-800.0
	if trail_stage.visible: trail_stage.frame(pan,_age)
	receiver.frame()
	test_lamp.follow(trail_stage)
	_building.position.x = 0.
	_ship.position = Vector2(557+pan*0.064,425+sin(_age*1.7)*1.35)
	_haze.position.x = 155.*sin(_air.drift*.22)+pan*.056
	_front.position.x = -pan*0.28
	_rain.queue_redraw()

func _glow(c: Node2D, at: Vector2, width: float, height: float, tint: Color) -> void:
	var span := Vector2(width,height)
	c.draw_texture_rect(_light,Rect2(at-span*0.5,span),false,tint)

func _line(c: Node2D, x: float, y: float, x2: float, y2: float, color: Color, w:=1.0) -> void:
	c.draw_line(Vector2(x,y),Vector2(x2,y2),color,w,true)

func _sea_fog() -> void:
	var c := _haze
	for i in 17:
		var x := -285.0+i*134
		var y := 359.0+cos(2.0*i)*62
		_glow(c,Vector2(x,y),776,371,Color("81a3ad36"))
		_glow(c,Vector2(x+25,y+73),586,64,Color("8ba4af1e"))
		_glow(c,Vector2(x+15,572),615,206,Color("9aadb437"))

func _boat_draw() -> void:
	var c := _ship
	# A painted pilot boat on its own swell, moored in the western gap.
	var contour := PackedVector2Array([Vector2(603,654),Vector2(664,654),Vector2(665,602),Vector2(690,602),
		Vector2(690,578),Vector2(713,578),Vector2(739,522),Vector2(768,577),Vector2(787,578),
		Vector2(789,619),Vector2(812,619),Vector2(812,645),Vector2(920,646),Vector2(883,688),Vector2(629,686)])
	var uv := PackedVector2Array()
	var points := PackedVector2Array()
	for p in contour:
		uv.append(p/PORT.get_size())
		points.append((p-Vector2(759,687))*0.75)
	c.draw_polygon(points,PackedColorArray([Color("617c8e")]),uv,PORT)
	for x in [-85,69]:
		_line(c,x,-31,x,-3,INK,1.2)
		_line(c,x-3,-28,x+9,-28,INK)
	_line(c,-84,-28,-15,-109,Color("0e1a26cc"),.9)
	_line(c,-15,-109,69,-28,Color("0e1a26cc"),.9)
	_line(c,-15,-122,-15,-72,INK,1.2)
	_line(c,-30,-110,0,-110,INK)
	for x in [-45,-36,-14,-5,5]:
		c.draw_rect(Rect2(x,-39,6,9),Color("d39057"))
		_glow(c,Vector2(x+3,-35),36,28,Color("ffc77d28"))
	c.draw_circle(Vector2(-15,-121),2,Color("ff785d"))
	_glow(c,Vector2(-15,-121),33,33,Color("ff6a4d69"))
	_glow(c,Vector2(0,-9),361,64,Color("aac0c932"))

func _buildings() -> void:
	var c := _building
	# Layered waterfront. Open intervals between the facades expose the
	# existing distant port and the changing ferry route.
	var areas := [
		[Vector2(277,743),.53,PackedVector2Array([Vector2(0,0),Vector2(532,0),Vector2(532,746),Vector2(0,746)])],
		[Vector2(862,743),.61,PackedVector2Array([Vector2(540,344),Vector2(862,239),Vector2(1186,344),
			Vector2(1161,387),Vector2(1161,746),Vector2(562,746),Vector2(562,388)])],
		[Vector2(1484,743),.59,PackedVector2Array([Vector2(1189,106),Vector2(1457,0),Vector2(1672,0),
			Vector2(1672,746),Vector2(1189,746)])]]
	for n in 3:
		var uv := PackedVector2Array()
		var corners := PackedVector2Array()
		for p in areas[n][2]:
			uv.append(p/STREET.get_size())
			corners.append((p-areas[n][0])*areas[n][1]+Vector2(DOORS[n],ROAD))
		c.draw_polygon(corners,PackedColorArray([Color("b3bdc5")]),uv,STREET)
		_glow(c,Vector2(DOORS[n],557),207,195,Color(HUES[n],0.13))
	for n in 4:
		c.draw_texture_rect_region(STREET,Rect2(215,111-n*111,282,111),Rect2(0,24,532,210),Color("929ead"))
	c.draw_rect(Rect2(1494,175,309,439),Color("161f24"))
	c.draw_texture_rect_region(STREET,Rect2(1494,175,309,439),Rect2(1191,0,481,746),Color("636e78"))
	for x in [1524,1643,1742]:
		_line(c,x,171,x,615,INK,14)
		_line(c,x-7,171,x-7,615,Color("424c54"),1.5)
	_line(c,1405,174,1804,174,INK,10)
	for x in [215,495,597,963,1227,1495]:
		_line(c,x,454,x,612,Color("0a1115db"),5.0)
		_line(c,x-2,454,x-2,606,Color("65727a7b"),.9)
	for n in 3:
		_glow(c,Vector2(DOORS[n],423),423,315,Color("9da6a517"))
	for i in 3:
		if _session.flow.modern or not _repairs.get(["apartment","ferry","depot"][i],false): continue
		# Repaired routes have a second timber sill and a warm return light.
		var x: float = DOORS[i]
		c.draw_texture_rect_region(FRONT,Rect2(x-38,607,76,9),Rect2(9,520,343,70),Color("ba9e78"))
		_glow(c,Vector2(x-31,522),121,147,Color("f7c78477"))
		c.draw_circle(Vector2(x-31,522),2.2,Color("eac98e"),true,-1,true)
	_waypost(c)
	_lights(c)

func _waypost(c:Node2D) -> void:
	if not _session.flow.modern or _session.flow.stage=="walk": return
	# The central facade is the player's own shop. The steps leave a clear
	# opening over the west alley and quay. Deep districts are never here.
	_glow(c,Vector2(421,507),113,83,Color(HUES[0],.16))
	Signs.fixture(c,"apartment",Vector2(429,504),76.,door_light(0)*.75)
	_glow(c,Vector2(1392,512),174,90,Color("c14a373a"))
	Signs.fixture(c,"ferry",Vector2(1392,511),111.,door_light(2)*.82)
	if _session.harbor.Passages.street(_session,"subway"):
		c.draw_texture_rect_region(preload("res://art/opening_objects.png"),Rect2(440,551,89,70),Rect2(36,120,560,449),Color("879592"))
		_glow(c,Vector2(486,606),82,35,Color("75a69877"))

func _lights(c: Node2D) -> void:
	# The quay lights hang from wires. All three runs pivot on the same insulators.
	var poles := [-349,150,492,963,1524,2070]
	for n in range(1,poles.size()):
		var x: int = poles[n]
		var start: int = poles[n-1]
		_line(c,x,228,x,615,INK,8.8)
		_line(c,x-3,229,x-3,615,Color("3d4b53"),1.5)
		for y in [235,268,421,573]:
			c.draw_rect(Rect2(x-6,y,12,5),Color("1a2429"))
			_line(c,x-5,y,x+3,y,METAL)
		for j in 3:
			var line := PackedVector2Array()
			var height: float = [237,241,269][j]
			var sag: float = [53,63,68][j]
			for k in 49:
				var t := k/48.0
				line.append(Vector2(lerpf(start,x,t),height+4*sag*t*(1-t)))
			c.draw_polyline(line,Color("0c151cec"),1.35 if j==2 else .88,true)
		if n!=3 and n!=4: continue
		var at := lerpf(start,x,.215 if n==3 else .31)
		var top := 269.0+272*(at-start)*(x-at)/pow(x-start,2)
		_line(c,at,top,at,337,INK,2)
		c.draw_rect(Rect2(at-2,335,4,9),Color("171d21"))
		c.draw_colored_polygon(PackedVector2Array([Vector2(at-11,349),Vector2(at-4,341),Vector2(at+4,341),Vector2(at+11,349)]),INK)
		_line(c,at-9,349,at+9,349,Color("3d4343"),1.2)
		_line(c,at-6,350,at+6,350,Color("fee7bc"),2.4)
		for j in 7:
			var radius := 48.0+j*6.0
			var tint := Color("fcddab07")
			c.draw_polygon(PackedVector2Array([Vector2(at-7,350),Vector2(at+7,350),Vector2(at+radius,488),Vector2(at-radius,488)]),
				PackedColorArray([tint,tint,Color(tint,0),Color(tint,0)]))
		_glow(c,Vector2(at,350),151,108,Color("fed69c55"))
		_glow(c,Vector2(at,350),67,38,Color("fff9d3a8"))

func _stairs(c: Node2D, x: int) -> void:
	# Top and bottom tread centres align with the navigation endpoints.
	var at := Rect2(x-12,426,154,202)
	c.draw_texture_rect_region(CATWALK,Rect2(at.position+Vector2(3,5),at.size),Rect2(433,403,693,609),Color("00040580"))
	c.draw_texture_rect_region(CATWALK,at,Rect2(433,403,693,609),Color("a2b1b5"))

func _lamp(c: Node2D, pos: Vector2, tint: Color, on: bool) -> void:
	var x := pos.x
	var y := pos.y
	# The glow sits in a corroded shade with a visible mounting post.
	c.draw_texture_rect_region(QUAY,Rect2(x-11,y-19,37,80),Rect2(1091,430,284,590),Color("7b7974" if on else "151a1c"))
	if on:
		_glow(c,pos,62,61,Color(tint,.55))
		_glow(c,Vector2(x,y+56),121,21,Color(tint,.36))

func _pavement() -> void:
	for i in 3:
		var x := 139+(i-1)*1392
		_road.draw_texture_rect_region(STREET,Rect2(x,614,1392,154),Rect2(0,742,1672,199),Color("8694a1"))

func _deck() -> void:
	var c := _pier
	c.draw_rect(Rect2(-1300,768,4300,1400),Color("0e171e"))
	c.draw_polygon(PackedVector2Array([Vector2(-1400,654),Vector2(3020,654),Vector2(3020,771),Vector2(-1400,771)]),
			PackedColorArray([Color("080d1100"),Color("080d1100"),Color("080d11"),Color("080d11")]))
	for i in range(1,8):
		var x := 23+i*204
		_line(c,x,469,x,615,Color("10171b"),9)
		_line(c,x-3,476,x-3,611,Color("41494a"),1)
		_line(c,x,508,x+46,470,Color("14191b"),5.5)
		for y in [480,493,586,602]: c.draw_circle(Vector2(x,y),1.3,METAL)
	# The mezzanine spans existing bays. Let the old roof lines rise behind the
	# additions, with a side return over the quay and a second pier under the shed.
	c.draw_texture_rect_region(STREET,Rect2(591,245,175,222),Rect2(1194,184,300,483),Color("626973"))
	# 檐口向右微斜，落水管从墙面一路接到栈桥。
	for x in [606.,617.,719.,745.]:
		var top := 214.+sin(x)*9.
		_line(c,x,248,x,top,INK,4.)
		_line(c,x-2,248,x-2,top,RIM,.73)
		_line(c,x-4,top,x+4,top,INK,3.)
	_line(c,587,242,772,248,INK,10.)
	_line(c,587,237,772,243,RIM,1.3)
	_line(c,587,245,772,251,METAL,2.)
	_line(c,762,248,762,458,INK,6.)
	_line(c,760,249,760,456,Color("36444e"),1.3)
	for y in [254,286,379,431]:
		_line(c,758,y,766,y,INK,3.)
		_line(c,758,y,766,y,METAL,.96)
	c.draw_texture_rect_region(STREET,Rect2(962,281,172,190),Rect2(0,125,325,430),Color("676f76"))
	for column in [980,1108]:
		_line(c,column,460,column,631,INK,11.)
		_line(c,column-3,468,column-3,620,METAL,2.)
	_line(c,980,604,1108,477,INK,6.)
	_line(c,974,282,1139,276,INK,6.)
	_line(c,974,279,1139,273,RIM,1.7)
	for area: String in City.SITES:
		if _session.flow.modern and (_session.flow.stage=="walk" or area!="scrapyard" or not _session.harbor.Passages.street(_session,area)): continue
		_upper_gate(c,area)
	for n in 4:
		c.draw_texture_rect_region(CATWALK,Rect2(197+n*337,418,338,62),Rect2(45,95,1449,276),Color("9aabb4"))
	# Freight is kept beside the depot, well clear of stairs and doorways.
	if _freight:
		c.draw_texture_rect_region(QUAY,Rect2(1444,539,101,77),CARGO,Color("819099"))
		c.draw_texture_rect_region(QUAY,Rect2(1519,562,71,55),CARGO,Color("64717d"))
	if _supplies: c.draw_texture_rect_region(QUAY,Rect2(843,565,67,52),CARGO,Color("979794"))
	if _boat: c.draw_texture_rect_region(QUAY,Rect2(195,428,49,38),CARGO,Color("778595"))
	for x in STEPS: _stairs(c,x)
	if _session.flow.stage=="walk":
		# 水摊搭在两段码头之间，后排的人和前排路过的鞋底各有一条踏面。
		Marks.pails(c,Vector2(366,614),.25,Color("a4a7a2"))
		for y in [602,609]:
			c.draw_texture_rect_region(STREET,Rect2(523,y,225,7),Rect2(92,753,342,14),Color("808589"))
			_line(c,523,y,748,y,INK,1.)
			_line(c,524,y+1,747,y+1,Color("b1b5ad84"),.8)
			for x in [531,570,659,740]:
				c.draw_circle(Vector2(x,y+3),1.,INK)
		_glow(c,Vector2(668,614),130,12,Color("050b12d8"))
	for n in 3:
		var x: int = DOORS[n]
		if not _session.flow.modern and _session.harbor.next_gate(_session)=="to_"+["apartment","ferry","depot"][n]:
			c.draw_texture_rect_region(FRONT,Rect2(x-42,557,7,21),Rect2(46,501,29,87),Color("db6346"))
	_lamp(c,Vector2(231,554),SIGNAL,true)
	_lamp(c,Vector2(234,405),SIGNAL,_boat)
	# 开场的水摊客人站在潮滩货位，能打开的只有废井后的清仓箱。
	if _tide=="low" and _session.flow.stage!="walk":
		var source:=Rect2(353,588,832,610) if _empty else Rect2(353,117,832,411)
		var size:=source.size*80./source.size.x
		var foot:=Vector2(_session.harbor.FORESHORE,615)
		var box:=Rect2(foot-Vector2(size.x*.5,size.y-1.),size)
		_glow(c,foot,123,12,Color("03090fe4"))
		c.draw_texture_rect_region(preload("res://art/wet_goods.png"),box,source,Color("a8a39a"))
	elif _wet.has_area():
		for side in [_wet.position.x,_wet.end.x]:
			_lamp(c,Vector2(side,555),Color("e58c56"),true)
			for n in 4:
				_line(c,side+15,576+n*8,side+19,573+n*8,Color("b278488e"),2.4)

# A local nickname is a navigation aid. Only the original owners' emblems and
# lettering live on the buildings. Position the actual opening on its hit area.
const FRONTAGES = preload("res://art/thresholds.png")
const GATES := {
	"factory":[0,0,167.,151.,-54.,.03],
	"office":[1,0,148.,143.,0.,.29],
	"subway":[2,0,154.,137.,26.,.37],
	"scrapyard":[0,1,137.,115.,-9.,.18],
	"fringe":[1,1,121.,133.,-6.,.33],
	"club":[2,1,164.,153.,0.,.22]
}

# The bulb and the corresponding light on a passer-by share the same origin.
func gate_source(area: String) -> Vector2:
	if _session.flow.modern and (area!="scrapyard" or not _session.harbor.Passages.street(_session,area)):
		return Vector2.ZERO
	var g: Array=GATES[area]
	var bulb: float={"subway":.39,"fringe":-.34,"club":-.35}.get(area,0.)*g[2]
	return Vector2(_session.harbor.STREET_DOORS[area]+g[4]+bulb,g[5]*1.7)

func _upper_gate(c: Node2D, area: String) -> void:
	var h = _session.harbor
	var lamp: Color = City.SITES[area].lamp
	var x: int = h.STREET_DOORS[area]
	var g: Array=GATES[area]
	var width: float=g[2]
	var height: float=g[3]
	var side: float=g[4]
	var power: float=g[5]
	c.draw_set_transform(Vector2(x+side,DECK),0)
	var facade:=Rect2(-width*.5,-height,width,height+1.)
	# Door jamb, reveal, sill. The deck rail, people and rain pass in front.
	c.draw_rect(facade.grow(3),Color("0b1219"))
	var edge:=width*.5
	var inset:=14. if area in ["scrapyard","office","fringe"] else 7.
	var side_wall:=PackedVector2Array([Vector2(edge,-height),Vector2(edge+inset,-height-5),Vector2(edge+inset,-6),Vector2(edge,1)])
	c.draw_polygon(side_wall,PackedColorArray([Color("484f57")]),PackedVector2Array([Vector2(.77,.31),Vector2(.82,.31),Vector2(.82,.78),Vector2(.77,.78)]),STREET)
	c.draw_texture_rect_region(FRONTAGES,facade,Rect2(g[0]*512+3,g[1]*512+3,506,493),Color("b4bdbe").darkened(.10*_night))
	_line(c,facade.position.x-4.,-height,facade.end.x+3.,-height,Color("303e47"),2.1)
	_line(c,-width*.5,-1.,width*.5,-1.,Color("151e24"),3.5)
	# Shade from the overhang falls down the wall.
	c.draw_polygon(PackedVector2Array([Vector2(-edge,-height),Vector2(edge,-height),Vector2(edge,-height+16),Vector2(-edge,-height+9)]),
		PackedColorArray([Color("080e168b"),Color("080d1397"),Color.TRANSPARENT,Color.TRANSPARENT]))
	if area=="scrapyard":
		c.draw_texture_rect_region(FRONT,Rect2(-edge-6,-height-6,width+9,10),Rect2(10,517,335,39),Color("747577"))
		_line(c,edge-13,-height+2,edge-2,-height+19,INK,2.5)
	if area=="factory":
		# Only a side wicket still opens beside the boarded shutter.
		c.draw_texture_rect_region(preload("res://art/room.png"),Rect2(39,-92,38,92),Rect2(1438,249,234,462),Color("51616d"))
		_line(c,39,-92,39,0,INK,4.)
	if power>.05:
		var bulb:=gate_source(area).x-x-side
		_glow(c,Vector2(bulb,-height*.62),92,86,Color(lamp,power*.44))
		_glow(c,Vector2(bulb*.78,1),width*.63,11,Color(lamp,power*(.35+.45*_storm)))
	if _repairs.get(area,false):
		c.draw_texture_rect_region(FRONT,Rect2(-30,-4,67,7),Rect2(9,520,343,70),Color("ba9e78"))
	if h.next_gate(_session)=="to_"+area:
		# A knotted strip on the jamb, instead of a floating highlight ring.
		c.draw_texture_rect_region(FRONT,Rect2(-width*.5,-51,7,21),Rect2(46,501,29,87),Color("db6346"))
	c.draw_set_transform(Vector2.ZERO,0)

func _guard() -> void:
	var c := _rail
	for section in [[125,300],[428,535],[625,718],[834,935],[1162,1324],[1462,1583]]:
		var left: int = section[0]
		if _session.flow.stage=="walk" and left in [428,834]: continue
		var right: int = section[1]
		var width := (right-left)*4.5
		c.draw_texture_rect_region(CATWALK,Rect2(left,578,right-left,55),Rect2(16,96,width,266),Color("6f808a"))
	for x in [168,1217]:
		c.draw_texture_rect_region(QUAY,Rect2(x-22,548,44,81),Rect2(691,444,311,578),Color("808385"))
	if _wet.has_area():
		# Nets move off the flooded section. They never block the upper route.
		var edge := _wet.end.x+10 if _tide=="east" else _wet.position.x-71
		c.draw_texture_rect_region(QUAY,Rect2(edge,588,54,42),CARGO,Color("687681"))

func _foreground() -> void:
	var c := _front
	c.draw_rect(Rect2(-1200,736,4240,560),Color("05090b"))
	for i in range(-1,4):
		var x := i*756-41
		_glow(c,Vector2(x,695),840,164,Color("51647238"))
		c.draw_texture_rect_region(QUAY,Rect2(x,638,349,98),CHAIN,Color("424e56"))
	for n in [163,1056,1715]:
		c.draw_texture_rect_region(QUAY,Rect2(n,686,212,167),CARGO,Color("26303a"))
	if _session.day.scarce:
		c.draw_texture_rect_region(QUAY,Rect2(653,650,146,113),CARGO,Color("313b41"))
		c.draw_texture_rect_region(QUAY,Rect2(747,702,108,84),CARGO,Color("1d262e"))

func _flood(c: Node2D) -> void:
	var crest := PackedVector2Array()
	var shore := PackedVector2Array()
	for k in 53:
		var t := k/52.
		var x := _wet.position.x+t*_wet.size.x
		var swell := sin(_age*1.52+x*.096)+sin(_age*3.71-x*.16)*.61+sin(x*.43-_age*1.91)*.28
		# Water retreats against the edge of the path and spills out over
		# the dry reflections. The tapered ends meet the two signal posts.
		var edge := minf(1.,sin(PI*t)*8.7)
		var level := lerpf(605.,_wet.position.y+1.35*swell,edge)
		crest.append(Vector2(x,level))
		shore.append(Vector2(x,621.+edge*(10.+swell*3.)))
	var shade := Color("5b7889b6")
	var fade := Color("4d657c05")
	for i in 52:
		var corners := PackedVector2Array([crest[i],crest[i+1],shore[i+1],shore[i]])
		var uv := PackedVector2Array()
		for p in corners:
			uv.append(Vector2(972.+p.x-_wet.position.x+8*sin(_age*.44+p.y*.19),705.+p.y-580.)/PORT.get_size())
		c.draw_polygon(corners,PackedColorArray([shade,shade,fade,fade]),uv,PORT)
	c.draw_polyline(crest,Color("aec3d137"),.85,true)
	for j in 51:
		var t := fposmod(_age*(.42+.09*(j%6))+j*.829,1.)
		var u := fposmod(88.13*j+j*j*.412+_age*1.7,_wet.size.x-16.)+_wet.position.x+8
		var y := _wet.position.y+fposmod(j*8.78,24)
		_line(c,u-9*t,y,u+9*t,y,Color("b3d5e8",.24*(1.-t)),.78)
	for x in [_wet.position.x,_wet.end.x]:
		_glow(c,Vector2(x,630),51,118,Color("e58b4c42"))
		for j in 20:
			var px: float = x+sin(_age*3.94+j*14.6)*(2.+j*.14)
			var y := 617.+j*1.6
			_line(c,px-j*.3,y,px+j*.3,y,Color("ef9159",.49-j*.023))

func _weather() -> void:
	var c := _rain
	var area := get_global_transform().affine_inverse()*NightFrame.rect(self)
	if trail_stage.visible:
		if not trail_stage.inside:
			_air.showers(c,area,Rect2(-360,-300,2348,1320),1180)
		return
	if _session.flow.stage=="walk":
		Marks.runoff(c,Vector2(416,478),618.,_air,_age)
		Marks.runoff(c,Vector2(566,478),617.,_air,_age+1.7)
		var flame:=.84 if T.reduced else .82+.13*sin(_age*4.3)+.05*cos(_age*7.1)
		_glow(c,Vector2(697,540),76.,72.,Color("ffae59",.33*flame))
		_glow(c,Vector2(696,613),110.,16.,Color("f8a645",.28*flame*_air.wetness))
	# Reflections break up with swell. The house lights go out, while repaired
	# return lights and beacons remain visible even at the end of a trip.
	for i in 3:
		var x: float = DOORS[i]
		var strength := door_light(i)
		if strength<0.02: continue
		_glow(c,Vector2(x,614),161,22,Color(HUES[i],strength*(.10+.18*_air.wetness)))
		_glow(c,Vector2(x,483),131,81,Color(HUES[i],strength*.15))
		_glow(c,Vector2(x,563),136,204,Color(HUES[i],strength*(.09+.065*_air.humidity)))
		for k in 28:
			var y := 618.+k*2.25
			var dx := sin(k*19.67+_age*(.66+i*.17)+_reflection_time)*(k*.58+1.)+cos(k*4.3)*13.
			var w := (5.5+5.*sin(k*4.12))*(1.0+_air.wetness)
			_line(c,x+dx-w,y,x+dx+w,y,Color(HUES[i],strength*_air.wetness*.22*(1.-k/29.)),1.13)
	# 雨停后铁栏上的水先干，石缝和灯下的积水保留得久一些。
	for i in 4:
		for j in 13:
			var x := 203.+i*337.+j*25.
			var shine := _air.wetness*(.48+.24*sin(j*1.3+x*.05+_air.drift*.38))
			_line(c,x,429,x+14.,429,Color("c6dae4",shine*.23),.72)
	if _wet.has_area():
		_flood(c)
	for i in 4:
		var mist := Vector2(fposmod(i*549.+_air.drift*(61.+i*6.),2196.)-330.,598+13*cos(i*2.0))
		_glow(c,mist,765,163,Color("8db1c4",.018+(1.-_air.visibility)*.193))
	for i in roundi(128.*_storm):
		var x := fposmod(i*339.16,1816.)-106.
		var y := 618.+fposmod(i*35.49,88.)
		if not area.has_point(Vector2(x,y)): continue
		var local := _air.rain_at(Vector2(x,y))
		var t := fposmod(_age*(.87+i%9*.063)+i*.241,1.)
		c.draw_set_transform(Vector2(x,y),0,Vector2(1,.23))
		c.draw_arc(Vector2.ZERO,3.0+12.*t,0,TAU,17,Color("aecbdc",.26*local*(1.-t)),.85,true)
	c.draw_set_transform(Vector2.ZERO,0)
	_air.showers(c,area,Rect2(-360,0,2348,720),1180)
