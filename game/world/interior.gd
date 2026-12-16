extends Node2D
## 楼板、地面和窗面在同一坐标系。角色、交互和柜台前缘由地图分层排序。

const SHOP := preload("res://art/facade.png")
const RAID := preload("res://art/rain.png")
const PORT := preload("res://art/port.png")
const PIER := preload("res://art/pier.png")
const SHORE := preload("res://art/foreshore.png")
const METAL := preload("res://art/inside.png")
const X := 220.0
const SCALE_X := 1090.0 / 1672.0
const SHOP_CUTS := [0,234,467,700,926]
const RAID_CUTS := [0,232,464,695,922]
const INK := Color("0c1116")
const Art = preload("res://ui/icons.gd")
const T = preload("res://ui/theme.gd")
const District = preload("res://world/district.gd")
const Annex = preload("res://world/annex.gd")
const Weather = preload("res://world/weather.gd")

# 在原画中选无遮挡的玻璃，避开门扇、木板、窗帘和窗前物件。
const SHOP_GLASS := [
	Rect2(490,26,195,101), Rect2(666,26,65,77), Rect2(788,26,123,88),
	Rect2(1336,29,201,112), Rect2(1564,65,105,75),
	Rect2(1337,263,195,104), Rect2(1564,294,105,73),
	Rect2(24,499,83,121), Rect2(176,499,184,125), Rect2(366,499,90,98),
	Rect2(1338,497,204,102), Rect2(1567,539,99,58),
	Rect2(140,756,109,16), Rect2(694,756,104,16), Rect2(1501,756,106,16)
]
const RAID_GLASS := [
	Rect2(840,60,47,24), Rect2(995,64,68,103), Rect2(1288,63,61,107),
	Rect2(1433,65,86,84), Rect2(1550,284,59,91),
	Rect2(65,499,42,113), Rect2(173,499,70,138), Rect2(263,499,80,109),
	Rect2(1551,510,58,109), Rect2(1555,740,57,104)
]

var _raid := false
var _night := false
var _age := 0.0
var _glass: Node2D
var _outlook := preload("res://world/outlook.gd").new()
var _panes: Array[Rect2] = []
var _tint := Color.WHITE
var _area := ""
var _late := false
var _lighting := GradientTexture2D.new()
var _harbor_lamps := false
var _low := false
var _scarce := false
var _radio := false
var _counter_set := false
var _fan_display := false
var _open := false
var _bare_counter := false
var _bare_wall := false
var _gate := Vector2.ZERO
var _rain := 0.0
var _air: Weather
var _dusk := 0.
var _irrigated := false
var _covers := false
var _relay_started := -1.0


func setup(is_raid: bool, night: bool, s, air: Weather) -> void:
	_air=air
	_raid = is_raid
	_night = night or is_raid
	_area = s.harbor.area if is_raid else ""
	if _area=="fringe" and s.harbor.searched.has("relay_lit"):
		if _relay_started<0: _relay_started=_age
	else: _relay_started=-1
	_late = not _raid and s.day.hour>=22
	_harbor_lamps = s.harbor.boat(s.day.day)
	_low = s.harbor.tide(s.day.day)=="low"
	_scarce = s.day.scarce
	_radio = s.broadcast
	_counter_set=s.bench.playing!=""
	var fan:Dictionary=s.bench.rack.get(s.bench.sample.get("id",""),{})
	_fan_display=not fan.is_empty() and s.bench.D.saleable(fan) and s.bench.D.state(fan).runs
	_open = s.day.shop=="open"
	var fitting_out:bool=not _raid and s.flow.modern and not s.flow.legacy and s.flow.stage in ["intro","setup"]
	_bare_counter=fitting_out and not s.flow.flags.has("till")
	_bare_wall=fitting_out and not s.flow.flags.has("shelf")
	_gate = Vector2(s.run.exit_x,765-150*s.run.exit_level-129)
	_rain = air.intensity
	_dusk=smoothstep(13.,19.,air.hour)
	_irrigated=s.day.waterworks or not s.industry.garden.water.is_empty()
	_covers=s.industry.garden.rounds>=2
	_tint = Color("76889e") if _late else (Color("bbbac8") if _night and not is_raid else Color.WHITE)
	if _area=="ferry": _tint = Color("b5d3d3")
	if _area=="depot": _tint = Color("c6bdbe")
	if not _glass:
		_lighting.width = 192
		_lighting.height = 192
		_lighting.fill = GradientTexture2D.FILL_RADIAL
		_lighting.fill_from = Vector2(0.5,0.5)
		_lighting.fill_to = Vector2(1,0.5)
		_lighting.gradient = Gradient.new()
		_lighting.gradient.colors = PackedColorArray([Color.WHITE,Color("ffffff6a"),Color("ffffff20"),Color("ffffff00")])
		_lighting.gradient.offsets = PackedFloat32Array([0,0.23,0.59,1])
		_outlook.install(self)
		_glass = Node2D.new()
		add_child(_glass)
		_glass.draw.connect(_rain_on_glass)
	_panes.clear()
	for pane: Rect2 in (RAID_GLASS if _raid else SHOP_GLASS):
		var row := 0
		var cuts := RAID_CUTS if _raid else SHOP_CUTS
		while row < 3 and pane.position.y > cuts[row+1]:
			row += 1
		if _raid and _area!="apartment":
			if _area not in ["ferry","depot"] or row!=2 or pane.position.x>360: continue
		_panes.append(_project(pane,row))
	if _raid: Annex.panes(_area,_panes)
	_outlook.change(_area,_panes)
	_glass.queue_redraw()
	queue_redraw()


func _project(source: Rect2, row: int) -> Rect2:
	var cuts := RAID_CUTS if _raid else SHOP_CUTS
	var sy: float = 150.0 / (cuts[row+1] - cuts[row])
	return Rect2(X + source.position.x * SCALE_X,
			165.0 + row * 150.0 + (source.position.y - cuts[row]) * sy,
			source.size.x * SCALE_X, source.size.y * sy)


func _draw() -> void:
	_quay()
	_roof()
	_yard()
	var art: Texture2D = RAID if _raid else SHOP
	var cuts := RAID_CUTS if _raid else SHOP_CUTS
	for row in range(4):
		var source := Rect2(0,cuts[row],1672,cuts[row+1]-cuts[row])
		draw_texture_rect_region(art,_project(source,row),source,_tint)
	if _bare_counter or _bare_wall: _unfinished_shop()
	if _area in ["ferry","depot"]: _rooms()
	if District.City.SITES.has(_area): District.walls(self,_area)
	if _raid: Annex.east(self,_area)
	if _raid: _outlook.backdrop(self)
	if _late:
		# 收工后隔壁人家的灯也已经熄了。
		draw_rect(Rect2(220,165,1090,303),Color("07142740"))
		draw_texture_rect_region(SHOP,Rect2(824,508,125,98),Rect2(927,533,192,152),Color("ffe0b3"))
	# 保留地基下缘，地上楼层之间完全沿用原画中的楼板。
	var base := Rect2(0,cuts[4],1672,941-cuts[4])
	draw_texture_rect_region(art,_project(base,3),base,_tint)
	draw_rect(Rect2(212,775,1106,8),INK)
	for x in [215,1315]:
		draw_rect(Rect2(x-5,160,10,619),INK)
		_line(x-2,166,x-2,613,Color("303940"),1.4)
		for y in [165,315,465,615,765]:
			draw_rect(Rect2(x-6,y,12,7),Color("161a1e"))
			_line(x-6,y,x+5,y,Color("363c40"))


func _unfinished_shop() -> void:
	# Continue the original window sill, plaster and floor past the missing
	# cabinet. Project art-space rectangles through the same cut as the facade.
	if _bare_counter:
		# The old pegboard is still here while the worktop is being fitted.
		var patch:=_project(Rect2(482,539,108,66),2)
		draw_rect(patch.grow_individual(1,1,4,0),Color("211d18"))
		draw_texture_rect_region(SHOP,patch,Rect2(446,263,112,71),Color("ffe8c5")*_tint)
		draw_rect(patch,Color("67533f")*_tint,false,1.2)
		draw_texture_rect_region(SHOP,_project(Rect2(367,603,94,83),2),Rect2(266,603,94,83),_tint)
		draw_texture_rect_region(SHOP,_project(Rect2(367,686,94,14),2),Rect2(1380,686,94,14),_tint)
		draw_texture_rect_region(SHOP,_project(Rect2(460,603,294,97),2),Rect2(1376,603,294,97),Color("d0ba99")*_tint)
		draw_rect(_project(Rect2(456,603,6,84),2),Color("2d2c26")*_tint)
		draw_texture_rect_region(SHOP,_project(Rect2(463,604,286,6),2),Rect2(383,605,286,6),_tint)
		# Spare worktop leaning against the wall. Only the fitted counter gets a front layer.
		draw_texture_rect_region(SHOP,_project(Rect2(511,665,169,23),2),Rect2(387,618,169,23),_tint)
		draw_line(Vector2(553,592),Vector2(664,592),Color("826d51")*_tint,1.4)
	if _bare_wall:
		draw_texture_rect_region(SHOP,_project(Rect2(750,531,167,169),2),Rect2(1377,613,167,87),Color("d2c5ad")*_tint)
		draw_rect(_project(Rect2(750,527,167,6),2),Color("26251f")*_tint)
		for x in [750,911]:
			draw_texture_rect_region(SHOP,_project(Rect2(x,532,6,157),2),Rect2(136,41,7,157),_tint)
		for at in [Vector2(724,526),Vector2(804,526),Vector2(724,585),Vector2(804,585)]:
			draw_circle(at,1.25,Color("161917"))
		draw_texture_rect_region(SHOP,_project(Rect2(781,617,66,70),2),Rect2(991,397,66,70),_tint)
		draw_texture_rect_region(SHOP,_project(Rect2(851,648,58,39),2),Rect2(1062,428,58,39),_tint)

func draw_counter_front(target: CanvasItem) -> void:
	if _raid or _bare_counter:
		return
	# 只复绘台沿和柜身，收银机、店主的双手和前方顾客保留独立遮挡关系。
	for source in [Rect2(373,605,371,8),Rect2(381,613,359,87)]:
		target.draw_texture_rect_region(SHOP,_project(source,2),source,_tint)
	if _counter_set:
		Art.draw_item(target,"receiver",Rect2(640,522,53,50),_tint)
		target.draw_circle(Vector2(680,547),1.5,Color("ffc579"))
	if _fan_display:
		Art.draw_item(target,"desk_fan",Rect2(591,505,48,54),_tint)


# 两栋港务旧楼用相同的跨度。重新铺设各层墙面、通道和房间，保留窗户外的港景。
func _rooms() -> void:
	var ferry := _area=="ferry"
	var iron := Color("8cabb6") if ferry else Color("ad9c87")
	var office := Rect2(220,323,660,142)
	var ground := Rect2(455,474,425,141)
	var top := Rect2(220,177,657,138)
	var base := Rect2(380,627,500,138)
	draw_texture_rect_region(SHOP,office,Rect2(110,9,1070,225) if ferry else Rect2(98,249,1030,218),iron)
	draw_texture_rect_region(SHOP,top,Rect2(40,250,1015,217) if ferry else Rect2(40,23,1015,211),iron)
	if ferry:
		draw_texture_rect_region(SHOP,ground,Rect2(393,477,655,223),iron)
		draw_texture_rect_region(RAID,Rect2(1133,472,166,143),Rect2(5,481,251,213),_tint)
		draw_texture_rect_region(RAID,base,Rect2(372,485,655,204),_tint)
		# 冷柜用同一个门框。金属栏、铰链和压缩机顶盖代替并排重复的家用冰箱。
		draw_texture_rect_region(RAID,Rect2(403,643,155,118),Rect2(477,490,333,192),Color("a7ced9"))
		for n in 2:
			var x:=408+n*72
			draw_texture_rect_region(METAL,Rect2(x,652,70,106),Rect2(719,90,605,477),Color("cae0e9"))
			draw_rect(Rect2(x,652,70,106),Color("718889"),false,1.5)
			draw_rect(Rect2(x+(61 if n==0 else 8),690,3,26),Color("8b9b9e"))
			for k in 5: _line(x+20,736+3*k,x+53,736+3*k,INK,1.5)
		_line(416,647,525,647,Color("b0ced8"),2.0)
		draw_texture_rect_region(RAID,Rect2(380,331,124,132),Rect2(199,266,181,194),iron)
		draw_texture_rect_region(SHOP,Rect2(223,326,158,138),Rect2(934,252,186,214),iron)
		_line(381,329,381,460,INK,5)
		_line(505,329,505,460,INK,5)
	else:
		draw_texture_rect_region(SHOP,ground,Rect2(398,715,647,209),iron)
		draw_texture_rect_region(SHOP,base,Rect2(324,714,769,210),iron)
		draw_texture_rect_region(SHOP,Rect2(384,527,161,86),Rect2(981,394,142,73),iron)
		draw_texture_rect_region(SHORE,Rect2(520,541,94,72),Rect2(12,518,631,490),iron)
		draw_texture_rect_region(RAID,Rect2(591,635,163,129),Rect2(187,278,201,185),iron)
		for i in [0,1]:
			_line(595,645+105*i,751,750-105*i,Color("b19b6eb2"),3)
	# 房门的铸铁立柱和落灰的地脚线。
	for pillar in [Vector2(397,615),Vector2(827,615),Vector2(762,465),Vector2(366,765)]:
		var x: float = pillar.x
		var y: float = pillar.y
		_line(x,y-135,x,y,Color("141b20"),7)
		_line(x-3,y-135,x-3,y-4,Color("596263"),0.85)
		draw_rect(Rect2(x-7,y-12,13,11),Color("111a20"))


func draw_fixtures(c: CanvasItem,s) -> void:
	if _raid:
		_evidence(c,s)
		return
	_wall_clock(c,Vector2(670,502),s.day.hour)
	if not s.flow.modern or s.flow.stage in ["ready","trading"]:
		var open: bool = s.day.shop=="open"
		var brass := Color("d1b289") if open else Color("90989a")
		c.draw_set_transform(Vector2(362 if s.flow.modern else 312,540),0.034 if open else -0.073)
		for side in [-1,1]:
			c.draw_line(Vector2(0,-23),Vector2(side*14,-8),INK,0.9,true)
		c.draw_rect(Rect2(-19,-10,38,20),INK)
		c.draw_rect(Rect2(-18,-9,36,18),brass,false,0.85)
		c.draw_texture_rect_region(preload("res://art/fixtures.png"),Rect2(-17,-8,34,16),Rect2(8,482,354,138),Color("726151") if open else Color("3a4142"))
		# The light in the painted lighthouse goes out when the board is turned.
		c.draw_colored_polygon(PackedVector2Array([Vector2(-3,6),Vector2(-1,-4),Vector2(1,-4),Vector2(3,6)]),brass)
		c.draw_line(Vector2(-3,-3),Vector2(3,-3),brass,1.5)
		if open:
			for side in [-1,1]:
				c.draw_line(Vector2(side*3,-4),Vector2(side*13,-6),brass,1.5,true)
				c.draw_line(Vector2(side*3,-4),Vector2(side*13,0),brass,1.,true)
		else: c.draw_line(Vector2(-9,6),Vector2(9,-6),Color("b77563"),1.7,true)
		c.draw_set_transform(Vector2.ZERO,0.0)
	# 一只托盘只画店内后厨的实物。卖掉一瓶会留下冷凝的水圈。
	c.draw_rect(Rect2(829,534,120,4),INK)
	c.draw_line(Vector2(829,534),Vector2(949,534),Color("917b61"),1.2)
	for leg in [833,941]: c.draw_line(Vector2(leg,538),Vector2(leg,546),INK,2)
	var kitchen: Array = s.inv.list_at("kitchen")
	for kind in ["water","meal"]:
		var count := 0
		for item in kitchen:
			if item.kind==kind: count+=1
		for i in 2:
			var bottle: bool = kind=="water"
			var rect := Rect2(895+17*i,507,15,27) if bottle else Rect2(833+28*i,516,27,18)
			if count>i:
				Art.draw_item(c,kind,rect,Color("ffe9c9") if _late else Color("f8edd5"))
			elif bottle:
				c.draw_set_transform(rect.get_center()+Vector2(0,11),0,Vector2(1,0.28))
				c.draw_arc(Vector2.ZERO,5.5,0,TAU,24,Color("d9d6c799"),1.15,true)
				c.draw_set_transform(Vector2.ZERO,0.0)
		if count>2:
			c.draw_texture_rect_region(SHOP,Rect2(889 if kind=="water" else 852,581,35,25),Rect2(985,432,68,34),_tint)
	for tag in range(0 if _bare_wall else 3):
		var x := 727+29*tag
		c.draw_rect(Rect2(x,561,12,6),Color("cbb689"))
		c.draw_line(Vector2(x+2,564),Vector2(x+8,564),INK,0.7)
	if s.note:
		c.draw_rect(Rect2(746,265,20,3),Color("d8c498"))
		c.draw_line(Vector2(750,265),Vector2(760,265),Color("704a3a"),0.6)
	if _late:
		c.draw_rect(Rect2(879,481,43,3),Color("efca88"))
		c.draw_circle(Vector2(1031,498),3.4,Color("f9cc87"))


func _wall_clock(c: CanvasItem, at: Vector2, hour: int) -> void:
	c.draw_circle(at+Vector2(1.5,2),18,Color("05080bab"))
	c.draw_circle(at,17,INK)
	c.draw_arc(at,16,0,TAU,48,Color("967f60"),1.2,true)
	c.draw_circle(at,13.6,Color("c7b99d")*_tint)
	for i in 12:
		var direction := Vector2.UP.rotated(i*TAU/12.0)
		c.draw_line(at+direction*(9.9 if i%3==0 else 11.8),at+direction*13,INK,1.05,true)
	c.draw_line(at,at+Vector2.UP.rotated(hour*TAU/12.0)*8.5,INK,2.1,true)
	c.draw_line(at,at+Vector2.UP*11.5,INK,1.3,true)
	c.draw_circle(at,1.5,INK)


func _evidence(c: CanvasItem,s) -> void:
	# 空柜、空水印和六只洗净的饭盒留在房间中，关掉交互标记也能看见。
	if District.City.SITES.has(_area): District.fittings(c,s,_lighting)
	Annex.exit_door(c,s,_lighting)
	_alley(c,s)
	match _area:
		"apartment":
			_car(c,s.market.flags.get("trunk",false))
			c.draw_rect(Rect2(553,405,49,5),INK)
			c.draw_rect(Rect2(560,386,34,19),Color("725848"))
			c.draw_rect(Rect2(562,388,17,14),Color("232420"))
			for n in 6: c.draw_line(Vector2(563,389+n*2),Vector2(577,389+n*2),Color("585348"))
			c.draw_circle(Vector2(586,396),4,INK)
			c.draw_circle(Vector2(586,389),1.5,Color("efc180") if s.broadcast else Color("944d45"))
			c.draw_line(Vector2(589,386),Vector2(598,373),Color("777471"),1,true)
			if not s.inv.list_at("locker").is_empty(): Art.draw_item(c,"clue",Rect2(711,365,26,13))
			if s.inv.list_at("tools").is_empty(): c.draw_rect(Rect2(439,723,55,8),Color("101318e6"))
			if not s.inv.list_at("fridge").is_empty(): c.draw_rect(Rect2(484,529,11,13),Color("c9c6ab"))
		"ferry":
			_waiting_room(c,s)
			if not s.inv.list_at("office").filter(func(it): return it.kind=="ledger").is_empty():
				c.draw_rect(Rect2(633,416,34,5),Color("6f402f"))
				c.draw_rect(Rect2(633,415,34,2),Color("f2d4a5"))
			c.draw_rect(Rect2(540,550,156,4),Color("372f26"))
			var manifests:Array=s.run.encounter.freight(s)
			for i in manifests.size():
				var parcel:Dictionary=manifests[i]
				if parcel.id==s.run.encounter.cargo: continue
				var x:=684.-i*20.-float(i%3)
				var h:=13+(int(parcel.q)%4)
				c.draw_rect(Rect2(x-10,548,19,3),Color("151719bf"))
				c.draw_rect(Rect2(x-9,550-h,18,h),Color("33291e"))
				for j in 3:
					var board:=Color("7a553b").darkened(.08*(i%3)+.064*j)
					c.draw_rect(Rect2(x-8,550-h+j*4,16,3.6),board)
				for band in [-6,5]: c.draw_rect(Rect2(x+band,550-h,1.5,h),Color("48423b"))
				c.draw_rect(Rect2(x-3,552-h,6,4),Color("ad9974"))
				c.draw_line(Vector2(x-2,554-h),Vector2(x+2,554-h),Color("654b3d"))
		"depot":
			# 司机守着登记表，交谈时给玩家留出桌前站位。
			c.draw_rect(Rect2(478,407,98,12),Color("322920"))
			for i in 6:
				var x:=481+15*i
				c.draw_rect(Rect2(x,399+i%3,13,14),Color("c4b389").darkened(i*.045))
				c.draw_line(Vector2(x+3,404+i%3),Vector2(x+9,404+i%3),Color("534d43"))
			c.draw_rect(Rect2(477,411,101,8),Color("634d3b"))
			c.draw_rect(Rect2(478,411,99,1),Color("a19376"))
			c.draw_rect(Rect2(423,414,54,5),INK)
			c.draw_rect(Rect2(425,414,51,1),Color("71685a"))
			c.draw_line(Vector2(441,417),Vector2(441,378),INK,4)
			c.draw_circle(Vector2(441,373),18,INK)
			c.draw_circle(Vector2(441,373),15,Color("aea78f"))
			for i in 11:
				var tick:=Vector2.LEFT.rotated(i*PI/10.)
				c.draw_line(Vector2(441,373)+tick*11,Vector2(441,373)+tick*14,INK)
			c.draw_line(Vector2(441,373),Vector2(448,364),Color("702e1c"),1.5)
			c.draw_circle(Vector2(441,373),2,INK)
			if s.harbor.manifest_read:
				c.draw_arc(Vector2(561,405),4,0,TAU*0.94,20,Color("a0422c"),1.25,true)
			if not s.inv.list_at("shipment").is_empty():
				c.draw_texture_rect_region(RAID,Rect2(724,558,106,56),Rect2(827,598,156,85),Color("d3c4b0"))
				Art.draw_item(c,"water",Rect2(774,535,12,25))
				Art.draw_item(c,"meal",Rect2(786,547,25,14))
			# 登记册立在司机与老雷之间。登记后七条签名与北岸七盏灯对应。
			c.draw_rect(Rect2(648,236,34,32),Color("654d38"))
			c.draw_rect(Rect2(650,238,30,29),Color("cbbca0"))
			for i in 7:
				c.draw_line(Vector2(653,242+i*3),Vector2(676,242+i*3),Color("817360"),.75)
				if s.harbor.registered:
					c.draw_line(Vector2(654,242+i*3),Vector2(665+i%3*4,240+i*3),INK,1.15)
			c.draw_rect(Rect2(643,268,45,3),Color("593e2b"))
	# 出口的瓷质指示灯嵌在门框上。
	var light := Vector2(s.run.exit_x,765-150*s.run.exit_level-129)
	c.draw_rect(Rect2(light-Vector2(17,6),Vector2(34,12)),INK)
	c.draw_rect(Rect2(light-Vector2(15,4),Vector2(30,8)),Color("3c7368"))
	var sign_x := 1 if s.run.exit_x>800 else -1
	c.draw_line(light-Vector2(8*sign_x,0),light+Vector2(8*sign_x,0),Color("ddf5d7"),1.4)
	for side in [-1,1]:
		c.draw_line(light+Vector2(4*sign_x,3*side),light+Vector2(8*sign_x,0),Color("ddf5d7"),1.4)

func _alley(c: CanvasItem,s) -> void:
	var door: int = s.harbor.BACK_DOORS[_area]
	var direction := 1 if door>800 else -1
	c.draw_set_transform(Vector2(door,535),0.0)
	c.draw_rect(Rect2(-28,-25,56,105),Color("0e1519b0"))
	c.draw_rect(Rect2(-28,-25,56,105),INK,false,3)
	c.draw_line(Vector2(17*direction,26),Vector2(17*direction,76),Color("7e908e"),1)
	c.draw_texture_rect_region(PIER,Rect2(-25,-23,50,101),Rect2(534,490,75,195),Color("647987"))
	var paint:=Color("c4b897b8")
	c.draw_line(Vector2(-8*direction,8),Vector2(8*direction,8),paint,1.6,true)
	for k in [-1,1]: c.draw_line(Vector2(3*direction,8+4*k),Vector2(8*direction,8),paint,1.6,true)
	c.draw_line(Vector2(-3.,6.),Vector2(-5.,9.),Color("17202370"),1.1,true)
	c.draw_set_transform(Vector2(s.harbor.BRIDGES[_area],615),0)
	var fixed: bool = s.harbor.can_start(_area)
	c.draw_rect(Rect2(-24,-83,48,83),Color("10161be1"))
	c.draw_rect(Rect2(-24,-83,48,83),Color("3a4140"),false,3)
	c.draw_rect(Rect2(-21,-70,42,1),Color("a29573"))
	for k in 4:
		c.draw_rect(Rect2(-21,-67+k*13,42,9),Color("1e292b"))
		c.draw_rect(Rect2(-21,-67+k*13,42,1),Color("333c3f"))
	c.draw_circle(Vector2(-15,-77),2.4,Color("83d9a9") if fixed else Color("da793f"))
	for i in 3: c.draw_rect(Rect2(6+i*3,-78,1,4),Color("5c5d526a"))
	if not fixed:
		for i in [-1,1]:
			c.draw_line(Vector2(-31,-37+19*i),Vector2(31,-37-19*i),INK,13,true)
			c.draw_line(Vector2(-31,-37+19*i),Vector2(31,-37-19*i),Color("825439"),10,true)
			c.draw_line(Vector2(-30,-39+19*i),Vector2(30,-39-19*i),Color("b58e65"),1.2,true)
			for k in [-1,1]: c.draw_circle(Vector2(24*k,-37-15*k*i),1.5,INK)
	else:
		c.draw_rect(Rect2(-19,-65,38,65),Color("0c1415"))
		for i in 5: c.draw_rect(Rect2(-19,-34+i*7,38,2),Color("3f5053"))
	c.draw_set_transform(Vector2.ZERO,0)

func _waiting_room(c: CanvasItem,s) -> void:
	# 挂式电话在值班室里。打过电话后，听筒旁多了一小截撕过的纸。
	c.draw_texture_rect_region(METAL,Rect2(308,370,27,41),Rect2(744,205,117,162),Color("aacdd4"))
	c.draw_rect(Rect2(308,370,27,41),INK,false,1.0)
	c.draw_circle(Vector2(322,396),9.0,Color("757061"))
	c.draw_circle(Vector2(322,396),4.5,INK)
	for i in 10:
		c.draw_circle(Vector2(322,396)+Vector2.UP.rotated(i*TAU/10)*7,1.4,INK)
	c.draw_arc(Vector2(321,380),16,PI+0.18,TAU-0.18,26,INK,4.0,true)
	for x in [305,337]:
		c.draw_rect(Rect2(x-4,376,8,6),INK)
		c.draw_rect(Rect2(x-5,375,10,2),Color("676158"))
	c.draw_arc(Vector2(312,410),10,0,PI,26,INK,1.5,true)
	c.draw_line(Vector2(302,410),Vector2(305,379),INK,1.5,true)
	if s.harbor.informed: c.draw_rect(Rect2(338,391,9,14),Color("c6bb99"))
	var paper := Color("d9cba8")
	c.draw_set_transform(Vector2(-44,1),0)
	if not s.harbor.boarded:
		c.draw_rect(Rect2(552,228,32,34),Color("794532"))
		c.draw_rect(Rect2(554,232,28,28),paper)
		for y in [240,244,248,252]: c.draw_line(Vector2(558,y),Vector2(576,y),Color("53493b"),0.8)
		c.draw_rect(Rect2(565,235,5,2),Color("8a4534"))
	else:
		c.draw_rect(Rect2(559,235,23,17),paper)
		c.draw_line(Vector2(564,243),Vector2(578,243),INK,1.4)
	c.draw_rect(Rect2(547,261,43,3),Color("584332"))
	c.draw_set_transform(Vector2.ZERO,0)
	# 门口留下的手提箱和渡口的绳桩。
	if not s.harbor.boarded:
		c.draw_texture_rect_region(SHOP,Rect2(1134,579,49,32),Rect2(1062,184,95,50),Color("b7b8ad"))
	for x in [1332,1452,1572]:
		c.draw_rect(Rect2(x,577,11,38),INK)
		c.draw_rect(Rect2(x-3,575,17,5),Color("262e33"))
		if x==1572: continue
		var rope := PackedVector2Array()
		for j in 22: rope.append(Vector2(x+8+5.6*j,582+10*sin(j*PI/21)))
		c.draw_polyline(rope,INK,2.4,true)

func draw_ferry(c: CanvasItem) -> void:
	# 船在独立的远景层，送行后移走，只留空栈桥。
	var metal := Color("1e3039")
	c.draw_colored_polygon(PackedVector2Array([Vector2(-53,-30),Vector2(299,-30),
		Vector2(264,4),Vector2(-19,4)]),INK)
	c.draw_texture_rect_region(METAL,Rect2(41,-79,172,51),Rect2(671,280,423,162),Color("849d9d"))
	for n in 9:
		c.draw_rect(Rect2(48+n*18,-72,15,19),INK)
		c.draw_rect(Rect2(49+n*18,-70,12,15),Color("b49b6a") if n in [1,2,5] else metal)
	c.draw_rect(Rect2(83,-117,77,37),metal)
	for i in 4: c.draw_rect(Rect2(87+i*18,-114,15,16),Color("635947"))
	for line in [[76,-117,171],[30,-80,222],[-40,-29,292]]:
		c.draw_line(Vector2(line[0],line[1]),Vector2(line[2],line[1]),INK,4)
		c.draw_line(Vector2(line[0],line[1]-2),Vector2(line[2],line[1]-2),Color("535f63"),1)
	c.draw_line(Vector2(132,-115),Vector2(132,-159),INK,2)
	c.draw_line(Vector2(46,-82),Vector2(132,-147),INK,1,true)
	c.draw_line(Vector2(132,-147),Vector2(221,-82),INK,1,true)
	c.draw_circle(Vector2(132,-159),2.0,Color("eb9e68"))
	c.draw_arc(Vector2(81,-41),8,0,TAU,32,Color("b98056"),3.6,true)
	for i in 8:
		var x := 26+i*25
		c.draw_line(Vector2(x,-29),Vector2(x,-45),metal,1.6,true)
	c.draw_line(Vector2(26,-45),Vector2(203,-45),metal,2,true)

# 退役的送餐车停在雨巷侧门。贴图采样同一批旧铁皮，车盖随锁的真实状态翻起。
func _car(c: CanvasItem, opened: bool) -> void:
	var sill := Color("5b717d")
	var rim := Color("8599a6")
	var glass := Color("0e1922")
	var rubber := Color("090e13")
	var rust := Color("343c40")
	c.draw_texture_rect_region(RAID,Rect2(1283,483,51,130),Rect2(86,493,75,187),Color("8e9aaa"))
	c.draw_set_transform(Vector2(1380,615),0.0)
	c.draw_rect(Rect2(-12,-4,273,7),Color("040709cd"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(5,-44),Vector2(70,-57),Vector2(106,-91),Vector2(178,-91),
		Vector2(224,-60),Vector2(263,-52),Vector2(271,-24),Vector2(247,-14),Vector2(21,-14),Vector2(4,-23)]),rubber)
	var shape := PackedVector2Array([Vector2(7,-45),Vector2(67,-55),Vector2(101,-92),Vector2(124,-95),
		Vector2(170,-94),Vector2(184,-92),Vector2(227,-60),Vector2(266,-54),Vector2(270,-24),
		Vector2(242,-19),Vector2(29,-18),Vector2(8,-23)])
	var uv := PackedVector2Array()
	for v in shape: uv.append((Vector2(722,551)+v*2.4)/METAL.get_size())
	c.draw_polygon(shape,PackedColorArray([Color(1.04,1.33,1.46)]),uv,METAL)
	c.draw_polyline(shape,rubber,1.0,true)
	c.draw_polyline(shape.slice(0,8),sill,1.2,true)
	var pane := PackedVector2Array([Vector2(75,-55),Vector2(106,-89),Vector2(177,-88),Vector2(218,-58),Vector2(75,-55)])
	c.draw_colored_polygon(pane,glass)
	c.draw_polyline(pane,Color("445966"),1.4,true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(106,-87),Vector2(162,-86),Vector2(154,-84),Vector2(85,-62)]),Color("465d6d54"))
	for x in [99,135,184]:
		c.draw_line(Vector2(x+7,-89),Vector2(x,-56),rubber,4.3,true)
		c.draw_line(Vector2(x+7,-89),Vector2(x,-56),sill,0.8,true)
	for x in [90,139,191]:
		c.draw_line(Vector2(x,-55),Vector2(x-4,-23),rubber,1.0,true)
		if x<190: c.draw_line(Vector2(x+4,-49),Vector2(x+16,-49),rim,1.6,true)
	c.draw_line(Vector2(19,-48),Vector2(241,-55),rim,0.7,true)
	c.draw_line(Vector2(19,-42),Vector2(248,-47),rubber,2.3,true)
	c.draw_line(Vector2(89,-21),Vector2(190,-21),sill,1.5,true)
	for x in [56,218]:
		var hub := Vector2(x,-20)
		c.draw_arc(hub,24,PI,TAU,28,rubber,5,true)
		c.draw_arc(hub,25.5,PI+0.1,TAU-0.2,28,sill,1.15,true)
		c.draw_circle(hub,20,rubber)
		c.draw_circle(hub,13,rust)
		c.draw_circle(hub,10,glass)
		c.draw_circle(hub,7,rust)
		c.draw_arc(hub,11,PI,TAU,28,sill,1.2,true)
		for i in 5: c.draw_circle(hub+Vector2.UP.rotated(i*TAU/5)*5,1.1,INK)
	c.draw_rect(Rect2(1,-26,28,6),rust)
	c.draw_line(Vector2(1,-26),Vector2(29,-26),rim,1.5,true)
	c.draw_rect(Rect2(6,-42,12,9),INK)
	c.draw_rect(Rect2(7,-41,10,6),Color("8a3127"))
	c.draw_line(Vector2(8,-40),Vector2(16,-40),Color("d18e62"),1.3,true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(32,-54),Vector2(33,-43),Vector2(25,-29),
		Vector2(31,-34),Vector2(32,-29),Vector2(39,-44),Vector2(37,-56)]),Color("692320"))
	c.draw_line(Vector2(34,-53),Vector2(36,-45),Color("a1503a"),1.85,true)
	c.draw_line(Vector2(36,-45),Vector2(29,-33),Color("80382d"),2.5,true)
	if opened:
		c.draw_colored_polygon(PackedVector2Array([Vector2(6,-44),Vector2(65,-54),Vector2(27,-65)]),rubber)
		c.draw_line(Vector2(23,-51),Vector2(54,-74),sill,1.35,true)
		c.draw_line(Vector2(63,-56),Vector2(7,-93),rubber,6.0,true)
		c.draw_line(Vector2(63,-59),Vector2(7,-96),rim,1.5,true)
	c.draw_set_transform(Vector2.ZERO,0)


func _process(delta: float) -> void:
	_age += delta
	if _glass and is_visible_in_tree():
		_rain = _air.intensity
		_dusk = smoothstep(13.,19.,_air.hour)
		if _raid: _outlook.track(to_local(Vector2(800,450))-Vector2(800,450),_air.visibility,_air.hour)
		_glass.queue_redraw()


func _rain_on_glass() -> void:
	_lanterns()
	if not _raid: _eaves()
	var wind := _air.wind
	var rain := PackedVector2Array()
	var trails := PackedVector2Array()
	for pane in _panes:
		var area := pane.size
		_window_light(pane)
		var exposed := clampf(.76+signf(pane.position.x-826.)*wind*.77,.48,1.)
		var count := roundi(area.x*area.y*_rain*exposed/155.)
		for i in range(count):
			var seed := i * 27.61 + pane.position.x * 0.443
			var rate := 212.+i%4*35.
			var h := fposmod(_age * rate + seed, area.y)
			var u := fposmod(seed * 1.63 + _air.drift * rate, area.x)
			var v := pane.position + Vector2(u,h)
			var length := minf(area.y - h, 5 + i % 6)
			if u>4.5 and u<area.x-4.5:
				rain.append(v)
				rain.append(v + Vector2(wind,1) * length)
		# 雨停后，玻璃上残留的水珠仍会缓缓往下滑。低温潮湿时蒸发慢。
		var film := maxf(_air.wetness*.87,_rain)*exposed
		for i in roundi(area.x*area.y*film/658.):
			var seed := i*117.31+pane.position.x*.443
			var drop := fposmod(_age*(1.8+i%6)+seed*1.7,area.y)
			var dx := 2.0 + fposmod(seed,area.x - 4.0)
			var bead := pane.position + Vector2(dx + 0.5 * sin(drop * 0.4),drop)
			trails.append(bead)
			trails.append(bead - Vector2(0.45,minf(12,drop)))
			_glass.draw_circle(bead,0.69,Color("e8f5ff",.53*film))
	if not rain.is_empty():
		_glass.draw_multiline(rain,Color("c0d8ef33") if _raid else Color("dbeaf025"),0.75)
	if not trails.is_empty():
		_glass.draw_multiline(trails,Color("d3e9ff4a"),0.65)

func _window_light(pane: Rect2) -> void:
	if pane.size.y<20: return
	var warm := smoothstep(1.,17.,_air.temperature)
	var cool_glass := Color("92b8d8").lerp(Color("f4d7ab"),warm)
	var condensation := _air.humidity*(1.-warm)*(1.-_air.visibility)
	_lamp(pane.get_center(),pane.size*.72,Color(cool_glass,condensation*.18))
	if _raid or _late: return
	var sun := smoothstep(6.,10.,_air.hour)*(1.-_dusk)*_air.visibility
	var direct := sun*(1.-_rain)*(.76+.17*sin(_air.drift*2.+pane.position.x*.003))
	if direct<.02: return
	var x := pane.get_center().x
	var width := pane.size.x*.36
	var y := pane.end.y
	var floor_y := 165.+ceilf((y-165.)/150.)*150.-3.
	var cast := clampf((13.-_air.hour)*.225,-1.2,1.2)*(floor_y-y)
	var edge := Color(cool_glass,.14*direct)
	var end := Color(cool_glass,.026*direct)
	_glass.draw_polygon(PackedVector2Array([Vector2(x-width,y),Vector2(x+width,y),
		Vector2(x+width+cast,floor_y),Vector2(x-width+cast,floor_y)]),PackedColorArray([edge,edge,end,end]))
	_lamp(Vector2(x+cast,floor_y-1.),Vector2(width*1.3,6.),Color(cool_glass,.24*direct))

func _lamp(at: Vector2, radius: Vector2, tint: Color) -> void:
	_glass.draw_texture_rect(_lighting,Rect2(at-radius,radius*2),false,tint)

func _lanterns() -> void:
	var breath := 0.66+sin(_age*1.73)*0.14+sin(_age*2.13)*0.10
	if _raid:
		_lamp(_gate,Vector2(66,43),Color("6be8cd",0.17*breath))
		if _area=="apartment":
			if _radio: _lamp(Vector2(586,390),Vector2(36,29),Color("e9aa5f",0.23*breath))
			else: _lamp(Vector2(586,390),Vector2(29,23),Color("e95c47",0.25*(1.0-breath)))
		elif _area=="depot" and not _scarce:
			_lamp(Vector2(696,255),Vector2(119,102),Color("e7ae6c",0.21*breath))
		elif District.City.SITES.has(_area):
			var site: Dictionary = District.City.SITES[_area]
			_lamp(Vector2(site.stock[0],530),Vector2(133,104),Color(site.lamp,.23*breath))
			if _relay_started>=0:
				for i in 7:
					if _age-_relay_started < i*.13: break
					var p:=Vector2(site.event[0]-80+10*i,274)
					_glass.draw_circle(p,3,Color("ffd99e"),true,-1,true)
					_lamp(p,Vector2(15,12),Color("eeb6816c"))
	elif _open:
		_lamp(Vector2(311,540),Vector2(52,81),Color("fbd599",0.14*breath))
	if not _night: return
	# 对岸信号灯穿过窗格，在渡船开行和退潮的夜晚位置不同。
	for pane: Rect2 in _panes:
		if pane.size.x<13 or pane.size.y<18: continue
		var u := fposmod(pane.position.x*0.238,0.72)+0.14
		var at := pane.position+pane.size*Vector2(u,0.74 if _low else 0.63)
		var brightness := smoothstep(-0.10,0.67,sin(_age*1.69+pane.position.x*0.006))
		var shade := Color("e5936b") if _scarce else Color("f7ce94")
		if _harbor_lamps and pane.position.y>420: shade = Color("8bdfda")
		_lamp(at,Vector2(14,8),Color(shade,0.13*brightness))
		_glass.draw_circle(at,0.83,Color(shade,0.74*brightness))
		if _harbor_lamps and pane.position.y>420:
			var t := fposmod(_age*0.083,1.0)
			var sweep := pane.position+Vector2(t*pane.size.x,pane.size.y*0.67)
			_lamp(sweep,Vector2(47,71),Color("bbdcd5",sin(PI*t)*0.085))

func _line(x: float,y: float,xx: float,yy: float,c: Color,w := 1.0) -> void:
	draw_line(Vector2(x,y),Vector2(xx,yy),c,w,true)


func _quay() -> void:
	# 地面随建筑平移，水面与远处码头在 weather 中有较慢的视差。
	var stone := Color("58697b") if _night else Color("a6b1ba")
	draw_rect(Rect2(-1500,615,4600,1220),Color("10171d"))
	for x in range(-1500,3100,255):
		draw_texture_rect_region(SHOP,Rect2(x,628,255,185),Rect2(681,780,287,119),
				Color("34424d") if _night else Color("53606a"))
	for x in range(-1560,3100,990):
		draw_texture_rect_region(PORT,Rect2(x,603,990,27),Rect2(0,896,1672,45),stone)
	draw_polygon(PackedVector2Array([Vector2(-1500,615),Vector2(3100,615),
			Vector2(3100,811),Vector2(-1500,811)]),PackedColorArray([
			Color("10171d19"),Color("10171d19"),Color("10171d"),Color("10171d")]))
	_line(-1500,629,3100,629,INK,4)
	for x in [-824,-581,-338,-95,1315,1558,1801,2044]:
		draw_texture_rect_region(SHORE,Rect2(x,549,244,68),Rect2(0,0,1536,427),stone.darkened(.27))


func _roof() -> void:
	var metal := Color("202b33") if _night else Color("303c43")
	var rim := Color("48545d") if _night else Color("68757a")
	# 只在住宅留电视天线，屋顶轮廓回应楼内的实际用途。
	if _raid:
		draw_rect(Rect2(207,133,1116,33),INK)
		draw_rect(Rect2(211,137,1108,17),metal)
		match _area:
			"ferry":
				draw_rect(Rect2(460,72,548,64),INK)
				for i in 11:
					var x := 478+i*47
					draw_rect(Rect2(x,84,44,34),Color("524d41") if i in [4,7,8] else metal)
					_line(x+23,84,x+23,119,INK,1.1)
					_line(x,97,x+44,97,INK,1.2)
				_line(439,72,1032,72,INK,7)
				_line(438,69,1035,69,rim,1.25)
				for x in [297,344]:
					draw_rect(Rect2(x,61,33,74),INK)
					draw_rect(Rect2(x+3,65,22,68),metal)
					_line(x-4,61,x+37,61,INK,6)
			"depot":
				for i in 4:
					var x := 210+276*i
					draw_colored_polygon(PackedVector2Array([Vector2(x,136),Vector2(x+208,54),Vector2(x+276,136)]),INK)
					draw_colored_polygon(PackedVector2Array([Vector2(x+21,133),Vector2(x+207,63),Vector2(x+263,133)]),metal)
					for j in 4: _line(x+201+j*13,75+j*15,x+185+j*13,121+j*3,Color("304357"),8)
					_line(x-3,133,x+210,51,rim,1.8)
			"factory":
				# 两道排烟管从车间的竖井升到屋顶。
				for pair:Vector2 in [Vector2(451,34),Vector2(519,63)]:
					var x:=pair.x
					var y:=pair.y
					draw_rect(Rect2(x,y,27,138-y),INK)
					draw_rect(Rect2(x+3,y,8,134-y),metal)
					for h in range(int(y)+15,131,29): _line(x-2,h,x+29,h,INK,4)
					_line(x-3,y,x+30,y,INK,8)
					_line(x-3,y-4,x+30,y-4,rim,1.2)
				draw_rect(Rect2(409,110,177,26),INK)
				_line(708,104,1213,104,INK,8)
				for x in range(721,1200,79):
					_line(x,105,x,134,INK,8)
					_line(x,105,x+23,134,INK,4)
			"scrapyard":
				# 空吊具收在轨道尽头，屋脊留下搬运通道。
				for x in [373,846]:
					_line(x,42,x,135,INK,10)
					for side:int in [-1,1]: _line(x,44,x+side*64,133,INK,5)
				draw_rect(Rect2(261,35,792,13),INK)
				_line(260,36,1054,36,rim,1.6)
				draw_rect(Rect2(927,29,54,26),INK)
				for x in [937,971]: _line(x,54,954,101,INK,2)
				_line(937,102,971,102,INK,8)
				draw_arc(Vector2(954,101),14.,.0,PI,14,INK,5.,true)
			"office":
				# 退台的电梯机房和风井。
				for r:Rect2 in [Rect2(781,72,346,62),Rect2(913,35,146,38),Rect2(365,108,217,25)]:
					draw_rect(r,INK)
					draw_rect(r.grow(-5),metal)
					_line(r.position.x-3,r.position.y,r.end.x+3,r.position.y,rim,1.3)
					for x in range(int(r.position.x)+17,int(r.end.x)-12,16): _line(x,r.position.y+6,x,r.end.y-6,INK,5)
			"club":
				# 会所缓坡金属屋面，檐口保留一道氧化铜色。
				var cap:=PackedVector2Array([Vector2(211,135),Vector2(332,61),Vector2(1202,61),Vector2(1319,135)])
				draw_colored_polygon(cap,Color("172227"))
				draw_polyline(cap,INK,6.,true)
				_line(327,57,1205,57,Color("5f5847"),1.4)
				for i in 25: _line(344+i*35,64,261+i*42,135,INK,1.5)
				for x in [406,731,1154]:
					draw_rect(Rect2(x-41,87,82,46),INK)
					draw_rect(Rect2(x-33,91,66,38),metal)
					_line(x,87,x,133,INK,4)
					_line(x-50,87,x,64,INK,8)
					_line(x,64,x+50,87,INK,8)
			"fringe":
				for x in [416,724]:
					for side:int in [-1,1]:
						_line(x+side*33,134,x,22,INK,5)
						_line(x+side*183,134,x,40,INK,1.4)
						for i in 5:
							_line(x+side*(5-i)*6.6,134-i*22.4,x-side*(4-i)*6.6,134-(i+1)*22.4,INK,2.)
					_line(x,9,x,65,INK,3)
					draw_circle(Vector2(x,10),2.2,Color("bd6140") if _relay_started>=0. else Color("65382f"))
				draw_rect(Rect2(919,97,186,40),INK)
				_line(913,97,1109,97,rim,1.9)
			"subway":
				# 旧站的长跨拱顶，拱脚落在两侧柱列。
				var vault:=PackedVector2Array()
				for j in 41:
					var angle:=PI*j/40.
					vault.append(Vector2(765.-544.*cos(angle),136.-85.*sin(angle)))
				draw_colored_polygon(vault,metal)
				draw_polyline(vault,INK,7.,true)
				for i in range(4,38,2): _line(vault[i].x,vault[i].y,vault[i].x,134.,INK,4.)
				_line(319,88,1211,88,INK,3.)
				_line(241,113,1289,113,INK,3.)
			_:
				draw_rect(Rect2(263,92,187,48),INK)
				draw_rect(Rect2(267,95,171,36),metal)
				_line(257,92,457,92,rim,2.3)
				for i in range(7): _line(279,102+i*4,334,102+i*4,INK,2)
				for i in range(16): _line(494+i*54,136,494+i*54,106,INK,2)
				_line(494,108,1304,108,INK,2)
	else:
		for x in [333,1122]:
			draw_rect(Rect2(x,82,37,69),INK)
			draw_rect(Rect2(x+2,83,25,59),metal)
			_line(x-4,83,x+41,83,INK,5)
			_line(x-4,80,x+41,80,rim)
			_line(x+12,80,x+12,66,INK,9)
		draw_polygon(PackedVector2Array([Vector2(265,110),Vector2(1251,110),
				Vector2(1341,158),Vector2(184,158)]),PackedColorArray([metal,metal,INK,INK]))
		for i in range(37):
			var a := 266+i*27
			var b := 187+i*31.5
			_line(a,111,b,157,Color("13191f"),2)
			_line(a+1,111,b+1,157,Color("65757e6b"))
		_line(263,110,1252,110,INK,4)
		_line(263,108,1252,108,rim)
		_line(185,157,264,110,INK,4)
		_line(1250,111,1341,157,INK,4)
	if not _raid or _area=="apartment":
		for x in [440,1022]:
			_line(x,136,x,63,INK,2)
			_line(x-16,75,x+37,75,INK,1.4)
			for i in range(4):
				_line(x-10+i*10,69,x-10+i*10,80,INK)
		var wire := PackedVector2Array()
		for j in range(33):
			wire.append(Vector2(440+j*582/32.0,90+26*sin(PI*j/32.0)))
		draw_polyline(wire,INK,1.3,true)
	draw_rect(Rect2(184,156,1158,9),INK)
	_line(184,157,1342,157,rim,1.3)
	for x in [206,1324]:
		_line(x,159,x,599,INK,7)
		_line(x-1,160,x-1,598,rim,1.1)
		for y in [168,302,454,562]:
			draw_rect(Rect2(x-5,y,11,6),INK)


func _yard() -> void:
	if _raid:
		return
	var edge := Color("534e44") if _night else Color("766b59")
	var plank := Color("242525") if _night else Color("3b3733")
	var timber := Color("aeb4bb").lerp(Color("53697f"),_dusk)
	# The roof slopes into the downspout. Reuse painted shingles, treated
	# timber and the glazed reflector from the old ferry house.
	var cap:=PackedVector2Array([Vector2(430,303),Vector2(1104,376),Vector2(1119,391),
		Vector2(1112,410),Vector2(430,410)])
	var uv:=PackedVector2Array()
	var shape:=PackedVector2Array()
	for vertex in cap:
		uv.append(vertex/PIER.get_size())
		shape.append(Vector2(1305,365)+(vertex-Vector2(430,303))*.385)
	draw_polygon(shape,PackedColorArray([timber]),uv,PIER)
	draw_texture_rect_region(PIER,Rect2(1541,406,14,210),Rect2(706,411,17,272),timber)
	for side in [-1,1]:
		var at:=1548 if side==-1 else 1314
		_line(at,445,at+33*side,406,INK,6)
		_line(at,445,at+33*side,406,Color("444842"),2.4)
	_line(1310,404,1560,404,INK,3)
	_line(1432,405,1432,419,INK,2.)
	var lamp_tint:=timber.lerp(Color("fff0d7"),.2+.77*_dusk)
	var shade:=PackedVector2Array([Vector2(519,387),Vector2(531,387),Vector2(532,413),
		Vector2(548,424),Vector2(552,433),Vector2(529,436),Vector2(497,434),Vector2(504,422),Vector2(517,413)])
	shape.clear()
	uv.clear()
	for vertex in shade:
		uv.append(vertex/PIER.get_size())
		shape.append(Vector2(1432,413)+(vertex-Vector2(525,387))*.56)
	draw_polygon(shape,PackedColorArray([lamp_tint]),uv,PIER)
	draw_texture_rect_region(PIER,Rect2(1313,611,288,39),Rect2(283,683,486,76),timber)
	for n in 3:
		draw_texture_rect_region(PIER,Rect2(1601+n*289,611,289,39),Rect2(780,683,413,76),timber)
	_line(1313,647,2468,647,INK,3.)
	if _irrigated:
		_line(1319,519,1545,519,INK,3.)
		_line(1319,518,1545,518,Color("887462"),.7)
		for tip in [1340,1516]:
			_line(tip,519,tip,534,Color("362e26"),3)
			_line(tip,533,tip+4,533,Color("866f57"),2.)
	if _covers:
		for x in [1322,1466]:
			draw_texture_rect_region(PIER,Rect2(x,422,70,50),Rect2(768,484,184,113),Color("c6d5d580"))
			_line(x,422,x,472,INK,2)
			_line(x+70,422,x+70,472,INK,2)
	for left in [1322,1466]:
		# 中间预留供水台的施工位置。
		draw_texture_rect(_lighting,Rect2(left-28,605,124,20),false,Color("000408cf"))
		draw_rect(Rect2(left,584,68,28),INK)
		draw_colored_polygon(PackedVector2Array([Vector2(left,584),Vector2(left+7,577),
				Vector2(left+75,577),Vector2(left+68,584)]),plank)
		for i in range(3):
			draw_texture_rect_region(Art.ATLAS,Rect2(left+1,585+i*9,66,8),Rect2(56+i*16,521+i*18,230,27),timber.darkened(.27))
			_line(left+2,585+i*9,left+67,585+i*9,edge)
			_line(left+6,587+i*9,left+40,588+i*9,Color("1415116e"))
		draw_rect(Rect2(left+4,584,4,28),INK)
		draw_rect(Rect2(left+59,584,4,28),INK)
		_line(left+1,584,left+68,584,edge,2)

func _eaves() -> void:
	var light:=.23+_dusk*.61+_rain*.12
	_lamp(Vector2(1432,440),Vector2(57,41),Color("ffc178",.43*light))
	_lamp(Vector2(1432,533),Vector2(108,139),Color("f2bb7d",.103*light))
	_lamp(Vector2(1432,619),Vector2(81,17),Color("ffc988",.21*light))
	for i in 21:
		var x:=1432+sin(i*7.612+_age*.45)*19.
		var y:=615+fposmod(i*13.17,25.)
		_lamp(Vector2(x,y),Vector2(6.+i%9,1.1),Color("f5d7b2",.16*light*_air.wetness))
	# Only the exposed lip of the canopy sheds a stream. The weak rain
	# outside the planters never counts as allocated irrigation water.
	for i in roundi(14*_rain+4*_air.wetness):
		var u:=fposmod(_age*(1.13+i*.017)+i*.383,1.)
		var x:=1562.+i%3+_air.wind*47.*u
		if u<.92:
			_glass.draw_line(Vector2(x,404+u*234),Vector2(x,408+u*235),Color("a6c9d787"),.58,true)
		else:
			_lamp(Vector2(x,620),Vector2(12*(u-.91)*10.,1.),Color("aacadd",1.-u))
