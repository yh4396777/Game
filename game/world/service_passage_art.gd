extends RefCounted
## 门后的真实阴影与入口同向。门框沿用各线的旧用途，靠门一侧留出能容人穿过的光。
const Gate=preload("res://art/thresholds.png")
const Hull=preload("res://art/below_deck.png")
const Apron=preload("res://art/apron.png")
const Shore=preload("res://art/foreshore.png")
const Fabric=preload("res://art/wardrobe.png")
const Plant=preload("res://art/harbor_fittings.png")
const Salvage=preload("res://art/harbor_salvage.png")
const Hook=preload("res://art/pilot_hook.png")
const ShoreGear=preload("res://art/shore_fittings.png")
const Signs=preload("res://art/harbor_props.png")
const Walk=preload("res://art/gangway.png")
const COOL:=Color("92bdc2")
const WARM:=Color("e3bc84")

# 门洞退进墙脚。两侧接船舱肋板、轨架或挡风矮墙，岸边不竖一扇孤门。
static func _bay(c:Node2D,line:int,metal:Color) -> void:
	var iron:=metal*Color("999893")
	var stone:=metal*Color("b0bab3")
	match line:
		0:
			c.draw_texture_rect_region(Gate,Rect2(-89,-134,179,135),Rect2(129,565,361,445),metal)
			c.draw_texture_rect_region(Fabric,Rect2(-97,-134,194,22),Rect2(132,405,400,64),iron)
		1:
			# 舱棚宽于入口，阀管接在舱壁上。
			c.draw_texture_rect_region(Hull,Rect2(-110,-118,213,118),Rect2(2,4,857,240),metal)
			c.draw_texture_rect_region(Hull,Rect2(-65,-135,129,135),Rect2(429,3,425,249),stone)
			c.draw_texture_rect_region(Walk,Rect2(-115,-52,66,53),Rect2(31,108,376,248),metal)
		2:
			c.draw_texture_rect_region(Hull,Rect2(-91,-125,178,126),Rect2(395,267,581,243),iron)
			for x in [-103,85]:
				c.draw_texture_rect_region(Hull,Rect2(x,-128,15,129),Rect2(944,260,48,248),metal)
			c.draw_texture_rect_region(Hull,Rect2(-122,-134,236,17),Rect2(366,249,704,29),metal)
			c.draw_texture_rect_region(Apron,Rect2(37,-49,74,50),Rect2(21,581,487,393),metal)
		3:
			c.draw_texture_rect_region(Gate,Rect2(-82,-134,163,134),Rect2(1032,522,492,486),metal)
			c.draw_texture_rect_region(Fabric,Rect2(47,-96,41,96),Rect2(133,357,240,332),iron)
		4:
			for x in [-117,48]:
				c.draw_texture_rect_region(Hull,Rect2(x,-69,69,69),Rect2(364,270,203,225),stone)
				c.draw_texture_rect_region(Walk,Rect2(x,-113,69,53),Rect2(31,108,376,248),metal)
			c.draw_texture_rect_region(Gate,Rect2(-55,-130,110,130),Rect2(1034,110,280,384),metal)
			c.draw_texture_rect_region(Hull,Rect2(-65,-136,130,9),Rect2(399,246,601,26),metal)

# 两端都留同一套构件。旧工场用当地的卷轴、灯臂和吊钩，未解的操作仍在原地。
static func _trade(c:Node2D,row:Dictionary,metal:Color,foot:Vector2) -> void:
	var iron:=metal*Color("b6c0bd")
	match row.works:
		"print","cinema":
			var tint:=Color("84bac8") if row.works=="print" else Color("767277")
			c.draw_texture_rect_region(Fabric,Rect2(-89,-78,52,66),Rect2(141,351,329,303),tint*metal)
			c.draw_texture_rect_region(Salvage,Rect2(-105,-112,79,69),Rect2(11,30,350,291),metal)
		"sluice","tank":
			c.draw_texture_rect_region(Hull,Rect2(-101,-110,69,110),Rect2(6,8,252,251),iron)
			c.draw_texture_rect_region(ShoreGear,Rect2(-83,-92,41,55),Rect2(64,17,352,474),metal)
			c.draw_texture_rect_region(ShoreGear,Rect2(-69,-54,59,48),Rect2(514,37,486,385),metal)
		"keel":
			c.draw_texture_rect_region(Hull,Rect2(-116,-125,138,11),Rect2(389,249,711,30),iron)
			c.draw_texture_rect_region(Hook,Rect2(-106,-115,77,107),Rect2(151,0,711,1518),metal)
		"relay","platform":
			# 废信号臂上仍剩两段白漆，和岗亭后的转辙杆同一方向。
			var arm:=Vector2(-94,-80)
			var tip:=Vector2(-37,-112)
			c.draw_texture_rect_region(Hull,Rect2(-103,-92,19,92),Rect2(936,256,60,231),metal)
			c.draw_line(arm,tip,Color("1e2226"),15.,true)
			c.draw_line(arm,tip,Color("b4492b")*metal,11.,true)
			for u in [.21,.85]:
				var mid:=arm.lerp(tip,u)
				c.draw_line(mid-Vector2(3,5),mid+Vector2(3,5),Color("e4d8ba")*metal,7.,true)
			c.draw_texture_rect_region(ShoreGear,Rect2(-106,-92,24,27),Rect2(1082,501,417,490),metal)
		"flies":
			for i in 3:
				c.draw_texture_rect_region(Fabric,Rect2(-94+i*18,-132,32,131-i*5),Rect2(233+i*63,311,141,374),Color("b6515f")*metal)
			c.draw_texture_rect_region(Plant,Rect2(-109,-136,115,28),Rect2(556,213,483,116),metal)
		"aerial","horn":
			c.draw_texture_rect_region(Hull,Rect2(-83,-116,12,117),Rect2(945,256,50,232),iron)
			c.draw_texture_rect_region(ShoreGear,Rect2(-93,-97,36,44),Rect2(1073,515,423,477),metal)
			# 横放的铜喇叭接入同一根立管，出口向外。
			c.draw_set_transform(foot+Vector2(76*row.dir,-92),-1.22*row.dir,Vector2(-row.dir,1.))
			c.draw_texture_rect_region(ShoreGear,Rect2(-21,-8,42,59),Rect2(570,496,384,505),iron)
			c.draw_set_transform(foot,0.,Vector2(row.dir,1.))
		_:
			match row.pair:
				0: c.draw_texture_rect_region(Shore,Rect2(-109,-64,79,65),Rect2(5,7,426,413),metal)
				1: c.draw_texture_rect_region(Apron,Rect2(-95,-131,66,102),Rect2(1016,534,498,473),metal)
				2: c.draw_texture_rect_region(Apron,Rect2(-104,-72,79,74),Rect2(18,39,473,435),metal)
				3: c.draw_texture_rect_region(Hull,Rect2(48,-111,51,111),Rect2(37,523,234,232),metal)
				4: c.draw_texture_rect_region(Apron,Rect2(-112,-50,84,51),Rect2(508,157,524,326),metal)
				5: c.draw_texture_rect_region(Shore,Rect2(-92,-98,55,99),Rect2(658,461,361,550),metal)
				6: c.draw_texture_rect_region(Apron,Rect2(44,-63,70,64),Rect2(32,550,453,414),metal)

static func draw(c:Node2D,foot:Vector2,row:Dictionary,light,dim:bool) -> void:
	var line:int=row.variant
	var dir:int=row.dir
	var portal:=Color("8d8b80") if row.powered else Color("b7c5c9")
	var metal:Color=light.tint(Color.WHITE,"metal").darkened(.17 if dim else .04)
	var lamp:=COOL if line in [1,4] else WARM
	light.shade(c,foot,119,126,"metal")
	c.draw_set_transform(foot,0.,Vector2(dir,1.))
	_bay(c,line,metal)
	if row.active:
		if line!=4:
			var opening:=Rect2(-24,-93,57,94) if line==3 else Rect2(-34,-101,70,101)
			c.draw_texture_rect_region(Gate,opening,Rect2(1081,181,192,302),metal*portal)
		var seam:=23 if line in [1,2,3] else 29
		c.draw_line(Vector2(seam,-90),Vector2(seam,0),Color(lamp,.42),1.15)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-28,-1),Vector2(seam,-1),Vector2(69,4),Vector2(-10,4)]),Color(lamp,.17))
		for i in 5:
			var x:=12.+7.*i
			var y:=-12.+3.*i
			c.draw_line(Vector2(x-3,y),Vector2(x+3,y+1),Color(lamp,.29),1.5,true)
	if row.powered:
		# 卷门的底边和拉杆随同一个配电闸开闭。没有电时整道门落地。
		var h:=22. if row.active else 106.
		c.draw_texture_rect_region(Hull,Rect2(-42,-108,84,h),Rect2(1043,804,388,1.94*h),metal)
		c.draw_line(Vector2(-41,h-108),Vector2(41,h-108),Color("27262a"),4.)
		c.draw_line(Vector2(-40,h-106),Vector2(39,h-106),Color(lamp,.7),1.3)
		c.draw_texture_rect_region(Plant,Rect2(-63,-77,29,50),Rect2(491,451,288,215),metal)
		c.draw_circle(Vector2(-46,-51),2.25,lamp if row.active else Color("9d5835"))
		if row.barred:
			c.draw_texture_rect_region(Shore,Rect2(-49,-78,98,41),Rect2(337,129,869,234),metal)
	# 把工件放到落脚的另一边。两面门相反，出门时人不会正好挡住同一件东西。
	if row.works!="": c.draw_set_transform(foot,0.,Vector2(-dir,1.))
	_trade(c,row,metal,foot)
	if row.works!="": c.draw_set_transform(foot,0.,Vector2(dir,1.))
	if row.active:
		c.draw_texture_rect_region(Signs,Rect2(17,-121,32,34),Rect2(867,420,339,359),metal)
		c.draw_circle(Vector2(33,-100),2.,lamp)
	c.draw_set_transform(Vector2.ZERO)
