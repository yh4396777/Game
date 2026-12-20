extends RefCounted
## 这里负责临街大厅和设备所在房间。柱网与楼梯由 3D 建筑层绘制。
const City = preload("res://raid/districts.gd")
const Decor = preload("res://world/district_decor.gd")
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
						Rect2(1352,75,181,65),Color("bb84ab"))
					c.draw_line(Vector2(390,foot-121),Vector2(677,foot-121),Color("665c54"),3.)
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
					# 避开原图中的半扇街门，左侧由真实返程入口占用。
					c.draw_texture_rect_region(GLASS,Rect2(323,foot-140,75,140),Rect2(60,217,170,497),grade*exterior)
					for x in [393,522,640,779]:
						c.draw_rect(Rect2(x-2,foot-136,6,132),Color("081319"))
						c.draw_rect(Rect2(x,foot-136,1,132),Color("859da1"))
				c.draw_texture_rect_region(GLASS,surface,Rect2(0,701,1668,18),grade)
		if area=="scrapyard":
			match floor_id:
				0: _screen(c,Vector2(769,foot-5),grade,false)
				1:
					_screen(c,Vector2(408,foot-4),grade,false)
					_screen(c,Vector2(410,foot-41),grade,true)
				2:
					for i in 3: _screen(c,Vector2(416+i*54,foot-4),grade,false)
				3: _screen(c,Vector2(476,foot-47),grade,true)
		for x in [221,865]:
			c.draw_rect(Rect2(x,foot-144,8,144),INK)
			c.draw_rect(Rect2(x+1,foot-143,1,141),EDGE)
		if floor_id!=1 or area not in ["fringe","club"]: continue
		# Leave traces of the original use of the building, not its map label.
		var tile: Rect2={
			"fringe":Rect2(722,714,93,83),"club":Rect2(1139,529,321,96)
		}[area]
		var height:=20. if tile.size.x>160 else 29.
		var width:=tile.size.x/tile.size.y*height
		c.draw_set_transform(Vector2(352,foot-135),0.)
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
	var lamp: Color = Decor.tone(h.area,site.lamp)
	var things: Array = s.inv.list_at(site.room)
	if h.area=="office":
		Decor.showcase(c,light,x,things)
	else:
		Decor.storage(c,light,h.area,x,things.is_empty())
		if not things.is_empty():
			c.draw_texture_rect(light,Rect2(x-90,502,180,130),false,Color(lamp,.18))
	var y: int = 765-150*site.event[1]
	c.draw_set_transform(Vector2(site.event[0],y),0)
	var lit := City.available(s)
	match h.area:
		"factory":
			c.draw_set_transform(Vector2.ZERO,0)
			Decor.lever(c,Vector2(site.event[0]-39,y),lit)
		"scrapyard":
			c.draw_texture_rect_region(MILL,Rect2(-77,-59,154,59),Rect2(920,500,570,207),Color("97988e"))
			if lit: _screen(c,Vector2(-41,-54),Color.WHITE,true)
			else: c.draw_texture_rect_region(Art.ATLAS,Rect2(-61,-77,28,22),Art.CROPS.metal)
		"fringe":
			_screen(c,Vector2(-49,-52),Color.WHITE,h.searched.has("relay_call"))
		"office","club","subway":
			Decor.desk(c,light,h.area,lit)
	if lit:
		c.draw_set_transform(Vector2(site.event[0],y),0)
		c.draw_texture_rect(light,Rect2(-136,-136,208,151),false,Color(lamp,.16))
	c.draw_set_transform(Vector2.ZERO,0)
