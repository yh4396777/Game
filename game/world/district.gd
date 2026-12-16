extends RefCounted
## 四层共用承重结构，改造临街大厅和设备所在房间。所有陈列从现场容器取样。
const City = preload("res://raid/districts.gd")
const Annex = preload("res://world/annex.gd")
const Art = preload("res://ui/icons.gd")
const T = preload("res://ui/theme.gd")
const MILL = preload("res://art/mill.png")
const CELLAR = preload("res://art/brew.png")
const GLASS = preload("res://art/shop.png")
const LOUNGE = preload("res://art/room.png")
const IRON = preload("res://art/inside.png")
const CARGO = preload("res://art/foreshore.png")
const INK := Color("0c1014")
const EDGE := Color("536068")

static func walls(c: CanvasItem, area: String) -> void:
	var site: Dictionary = City.SITES[area]
	for floor_id in 4:
		var foot := 765-150*floor_id
		var active := floor_id==1 or floor_id==int(site.event[1])
		var grade := Color("9cabb0") if active else Color("7e8a96")
		var wall := Rect2(221,foot-140,651,140)
		var surface := Rect2(221,foot-6,651,6)
		var fitted:=Annex.west(c,area,floor_id,foot,grade)
		match "" if fitted else area:
			"factory","scrapyard":
				var x := 42 if area=="factory" else 550
				var rect := Rect2(x,95,1026,617)
				c.draw_texture_rect_region(MILL,Rect2(363,foot-140,320,140),rect,grade)
				c.draw_texture_rect_region(MILL,Rect2(221,foot-140,142,140),Rect2(0,170,260,539),grade)
				c.draw_texture_rect_region(MILL,Rect2(683,foot-140,189,140),Rect2(1092,169,580,537),grade)
				c.draw_texture_rect_region(MILL,surface,Rect2(0,707,1672,18),grade)
			"subway":
				c.draw_texture_rect_region(IRON,wall,Rect2(662,95,804,532),Color("9aa6af"))
				for x in [306,465,624,783]:
					var base := Vector2(x,foot-53)
					c.draw_circle(base,66,Color("04070b"))
					c.draw_rect(Rect2(x-66,foot-53,132,53),Color("04070b"))
					for radius in [60,65,70]:
						c.draw_arc(base,radius,PI,TAU,49,Color("27343a") if radius!=65 else Color("435355"),1.9,true)
					for j in 16:
						var ray:=Vector2.LEFT.rotated(PI*j/15.)
						c.draw_line(base+ray*62,base+ray*70,Color("1f2529"),2,true)
						c.draw_circle(base+ray*66,1,Color("8f8370"))
					for y in [36,40,48]:
						c.draw_line(Vector2(x-66,foot-y),Vector2(x+66,foot-y),Color("232d30"),1)
					if (x==624 and floor_id==0) or x==465: continue
					if x==306 and floor_id==1: continue
					var shift: int = ((x+floor_id)%5)*11-26
					c.draw_texture_rect_region(CARGO,Rect2(x-32+shift,foot-45,55,42),Rect2(12,518,631,490),grade)
					if (x+floor_id)%2==0:
						c.draw_texture_rect_region(CARGO,Rect2(x-43,foot-35,45,34),Rect2(12,518,631,490),Color("9a7c65"))
				c.draw_texture_rect_region(MILL,surface,Rect2(0,707,1672,18),grade)
				for d in [0,4]:
					c.draw_line(Vector2(220,foot-130+d),Vector2(872,foot-130+d),Color("6b3525"),2)
				if floor_id==1:
					# 临时摊位拉上一片褪色防水布，B1 留给收货人和开着的拱洞。
					for x in [401,665]:
						c.draw_line(Vector2(x,foot-131),Vector2(x,foot-4),INK,3.)
						c.draw_line(Vector2(x-1,foot-131),Vector2(x-1,foot-5),EDGE,.84)
					c.draw_texture_rect_region(preload("res://art/thresholds.png"),Rect2(392,foot-121,282,33),
						Rect2(1352,75,181,65),Color("9db0b9"))
					c.draw_line(Vector2(390,foot-121),Vector2(677,foot-121),Color("665c54"),3.)
				else:
					Annex.panel(c,"cases",405,526,foot,Color("694e40"))
			"club":
				c.draw_texture_rect_region(LOUNGE,wall,Rect2(73,248,204,448),grade)
				for x in [306,631]:
					c.draw_texture_rect_region(LOUNGE,Rect2(x,foot-131,237,99),Rect2(539,168,825,365),grade)
					c.draw_texture_rect_region(LOUNGE,Rect2(x,foot-32,237,28),Rect2(73,527,206,134),Color("b08c6f"))
					for i in [0,3]: c.draw_rect(Rect2(x,foot-33+i,237,1.5),Color("91734f"))
				for x in [229,549]:
					var src := Rect2(1440,158,176,360) if x==229 else Rect2(249,317,168,339)
					c.draw_texture_rect_region(CELLAR,Rect2(x,foot-132,72,128),src,Color("ad8d67"))
					for pole in [x-5,x+72]:
						c.draw_rect(Rect2(pole,foot-136,6,132),INK)
						c.draw_rect(Rect2(pole+1,foot-134,1,129),Color("937551"))
				for y in [5,130,137]:
					c.draw_rect(Rect2(226,foot-y,641,1),Color("7a6443"))
				c.draw_texture_rect_region(LOUNGE,surface,Rect2(0,720,1672,14),grade)
				c.draw_rect(Rect2(242,foot-4,613,3),Color("562020"))
			"office","fringe":
				var exterior := Color("91b3cb") if area=="office" else Color("537891")
				c.draw_texture_rect_region(GLASS,wall,Rect2(0,217,1475,497),grade*exterior)
				if area=="fringe":
					for i in 7:
						var x := 368+i*45
						c.draw_texture_rect_region(IRON,Rect2(x,foot-119,43,115),Rect2(678,116,167,368),grade)
						for y in range(foot-107,foot-42,6):
							c.draw_line(Vector2(x+4,y),Vector2(x+37,y),INK,2.3)
					if floor_id==site.event[1]:
						# 灯座在发光层后方，避免控制台的贴图盖住已点亮的灯。
						c.draw_set_transform(Vector2(site.event[0],foot),0)
						c.draw_texture_rect_region(MILL,Rect2(-107,-54,155,51),Rect2(811,510,570,191),Color("88959c"))
						c.draw_texture_rect_region(IRON,Rect2(-147,-103,58,39),Rect2(316,241,338,221))
						c.draw_rect(Rect2(-88,-48,75,15),INK)
						c.draw_rect(Rect2(-88,-48,75,15),EDGE,false,1)
						for n in 7: c.draw_circle(Vector2(-80+10*n,-41),3,EDGE,true,-1,true)
						c.draw_set_transform(Vector2.ZERO,0)
				else:
					for x in [393,522,640,779]:
						c.draw_rect(Rect2(x-2,foot-136,6,132),Color("081319"))
						c.draw_rect(Rect2(x,foot-136,1,132),Color("859da1"))
				c.draw_texture_rect_region(GLASS,surface,Rect2(0,701,1668,18),grade)
		if area=="scrapyard":
			match floor_id:
				0: _screen(c,Vector2(769,foot-5),grade,false)
				1:
					_screen(c,Vector2(367,foot-5),grade,false)
					_screen(c,Vector2(420,foot-5),grade,true)
					_screen(c,Vector2(397,foot-42),grade,false)
				2:
					for i in 4: _screen(c,Vector2(282+i*55,foot-4),grade,false)
				3: _screen(c,Vector2(476,foot-47),grade,true)
		for x in [221,865]:
			c.draw_rect(Rect2(x,foot-144,8,144),INK)
			c.draw_rect(Rect2(x+1,foot-143,1,141),EDGE)
		if floor_id!=1: continue
		# Leave traces of the original use of the building, not its map label.
		var tile: Rect2={
			"factory":Rect2(40,22,448,103),"office":Rect2(564,22,421,121),
			"subway":Rect2(1054,30,128,106),"scrapyard":Rect2(9,603,137,106),
			"fringe":Rect2(722,714,93,83),"club":Rect2(1139,529,321,96)
		}[area]
		var height:=20. if tile.size.x>160 else 29.
		var width:=tile.size.x/tile.size.y*height
		c.draw_set_transform(Vector2(352,foot-135),-.046 if area=="scrapyard" else 0.)
		c.draw_rect(Rect2(1,2,width,height),INK)
		c.draw_texture_rect_region(preload("res://art/thresholds.png"),Rect2(0,0,width,height),tile,grade)
		c.draw_set_transform(Vector2.ZERO,0)

static func _screen(c: CanvasItem, p: Vector2, tint: Color, lit: bool) -> void:
	c.draw_texture_rect_region(preload("res://art/thresholds.png"),Rect2(p+Vector2(-25,-37),Vector2(49,37)),Rect2(16,868,91,77),tint)
	if lit:
		c.draw_rect(Rect2(p.x-20,p.y-30,32,24),Color("5689728b"))
		for y in [-24,-18,-16,-12]: c.draw_line(p+Vector2(-18,y),p+Vector2(7,y),Color("94ab976b"),.7)

static func fittings(c: CanvasItem,s,light: Texture2D) -> void:
	var h = s.harbor
	var site: Dictionary = City.SITES[h.area]
	var x: int = site.stock[0]
	var lamp: Color = site.lamp
	var things: Array = s.inv.list_at(site.room)
	c.draw_set_transform(Vector2(x,615),0)
	# 空柜留一道门缝，有货时只画前三件实物，不复制库存。
	if h.area in ["office","club"]:
		c.draw_texture_rect_region(IRON,Rect2(-64,-90,128,89),Rect2(667,21,1004,892),Color("c7c0b5"))
		c.draw_rect(Rect2(-59,-85,118,52),Color("243236"))
		c.draw_rect(Rect2(-57,-83,114,1.5),lamp)
		c.draw_rect(Rect2(-60,-33,120,3),Color("b09f77"))
		c.draw_rect(Rect2(-59,-84,118,50),Color(lamp,.07))
	else:
		c.draw_texture_rect_region(CARGO,Rect2(-50,-41,100,41),Rect2(24,555,606,444),Color("a6987f"))
		c.draw_texture_rect_region(LOUNGE,Rect2(-53,-46,106,6),Rect2(75,530,205,24),Color("c9a87d"))
		c.draw_rect(Rect2(-53,-46,106,1),Color("80664c"))
	c.draw_texture_rect(light,Rect2(-110,-118,220,140),false,Color(lamp,.24 if not things.is_empty() else .04))
	if things.is_empty(): c.draw_line(Vector2(-49,-49),Vector2(43,-60),EDGE,4,true)
	# 共用图标在世界坐标绘制，会重置 CanvasItem 局部变换。
	var shelf := 582 if h.area in ["office","club"] else 569
	for n in mini(3,things.size()):
		var kind: String = things[n].kind
		var height := 35 if kind in ["wine","flask","spirits"] else (17 if kind in ["beef","screw","wood"] else 26)
		c.draw_set_transform(Vector2.ZERO,0)
		c.draw_texture_rect(light,Rect2(x+n*32-50,shelf-3,36,6),false,Color("020205d6"))
		Art.draw_item(c,kind,Rect2(x+n*32-46,shelf-height,29,height),Color("d1c3a8"))
	var y: int = 765-150*site.event[1]
	c.draw_set_transform(Vector2(site.event[0],y),0)
	var lit := City.available(s)
	match h.area:
		"factory":
			c.draw_set_transform(Vector2(site.event[0]-39,y),0)
			c.draw_texture_rect_region(IRON,Rect2(-30,-92,60,88),Rect2(716,17,615,546))
			c.draw_rect(Rect2(-30,-92,60,88),INK,false,3)
			for x1 in [-27,27]:
				for y1 in [-87,-10]: c.draw_circle(Vector2(x1,y1),1.6,EDGE)
			var lever := Vector2(14,-77 if lit else -44)
			c.draw_circle(Vector2(-14,-60),10,INK)
			c.draw_circle(Vector2(-14,-60),8,EDGE)
			c.draw_circle(Vector2(-14,-60),5,INK)
			c.draw_line(Vector2(-14,-58),lever+Vector2(0,2),INK,6,true)
			c.draw_line(Vector2(-14,-60),lever,EDGE,5,true)
			c.draw_line(Vector2(-14,-62),lever-Vector2(0,2),Color("a8987e"),1,true)
			c.draw_circle(lever,6,Color("8e4229"),true,-1,true)
			c.draw_circle(lever+Vector2(1,-2),3,Color("bd6f3c"),true,-1,true)
		"scrapyard":
			c.draw_texture_rect_region(MILL,Rect2(-77,-59,154,59),Rect2(920,500,570,207),Color("97988e"))
			if lit: _screen(c,Vector2(-41,-54),Color.WHITE,true)
			else: Art.draw_item(c,"wire",Rect2(site.event[0]-60,y-78,35,23))
		"fringe":
			_screen(c,Vector2(-49,-52),Color.WHITE,h.searched.has("relay_call"))
		"office","club","subway":
			_counter(c,h.area,light,lamp)
			if lit:
				if h.area=="subway":
					c.draw_rect(Rect2(-50,-60,21,8),Color("5a4130"))
					Art.draw_item(c,"relic",Rect2(site.event[0]-52,y-81,25,29))
				else:
					c.draw_rect(Rect2(-46,-82,23,30),Color("856540"))
					c.draw_rect(Rect2(-45,-81,21,28),Color("e4d6af"))
					for n in 5:
						c.draw_rect(Rect2(-43,-77+n*3,16 if n<4 else 9,1),Color("80715a"))
					c.draw_circle(Vector2(-29,-60),2.6,Color("943a26"),true,-1,true)
					c.draw_rect(Rect2(-49,-54,29,2),Color("b7a386"))
	if lit:
		c.draw_set_transform(Vector2(site.event[0],y),0)
		c.draw_texture_rect(light,Rect2(-136,-136,208,151),false,Color(lamp,.26))
	c.draw_set_transform(Vector2.ZERO,0)

static func _counter(c: CanvasItem, area: String, light: Texture2D, lamp: Color) -> void:
	# 柜面压在手肘下方，桌腿留出地板。只取柜门木纹，不把源房间的背景带过来。
	var metal := area=="subway"
	var tint := Color("6d7470") if metal else Color("b59376")
	c.draw_texture_rect(light,Rect2(-134,-11,181,16),false,Color("020205d6"))
	c.draw_texture_rect_region(LOUNGE,Rect2(-90,-50,87,40),Rect2(75,530,205,155),tint)
	c.draw_rect(Rect2(-94,-52,95,5),INK)
	c.draw_line(Vector2(-94,-52),Vector2(0,-52),Color("947657"),1.4)
	for post in [-89,-8]:
		c.draw_rect(Rect2(post,-48,5,44),INK)
		c.draw_rect(Rect2(post+1,-47,1,43),Color("675542"))
	var p:=Vector2(-40,-128)
	c.draw_line(p,Vector2(-40,-110),INK,2)
	c.draw_line(p+Vector2(1,0),Vector2(-39,-110),EDGE,.7)
	c.draw_circle(Vector2(-40,-103),4,Color("ffebbb"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-55,-105),Vector2(-44,-114),Vector2(-36,-114),Vector2(-25,-105)]),INK)
	c.draw_line(Vector2(-54,-105),Vector2(-26,-105),Color("cca566"),1)
	c.draw_texture_rect(light,Rect2(-95,-150,110,95),false,Color(lamp,.42))
	c.draw_polygon(PackedVector2Array([Vector2(-48,-104),Vector2(-32,-104),Vector2(-5,-51),Vector2(-74,-51)]),
		PackedColorArray([Color(lamp,.09),Color(lamp,.09),Color(lamp,0),Color(lamp,0)]))
