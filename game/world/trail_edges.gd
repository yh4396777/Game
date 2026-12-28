extends RefCounted
## 同一街端各层分开收口。楼上有通路不意味着楼下能穿墙。
const Layout=preload("res://raid/trail_layout.gd")
const Roads=preload("res://raid/avenues.gd")
const Mark=preload("res://world/waymarks.gd")
const Wall=preload("res://art/below_deck.png")
const Harbor=preload("res://art/port.png")
const Walk=preload("res://art/gangway.png")
const Quay=preload("res://art/foreshore.png")
const Shop=preload("res://art/opening.png")
const Fittings=preload("res://art/harbor_fittings.png")
const Cloth=preload("res://art/wardrobe.png")
const DARK:=Color("091118")
const BRASS:=Color("b59663")
const JAMB:=Rect2(948,266,42,234)
enum Passage { END, BARRED, THROUGH }

var foot:Vector2
var side:int
var passage:=Passage.END
var lantern:Color
var west:=""

# 东西两侧沿用同一个实物。直街和它的两个街口也沿用同一组线路构件。
static func road_end(at:Vector2,axis:int,line:int):
	var edge=new()
	edge.foot=at
	edge.side=axis
	edge.passage=Passage.THROUGH
	edge.west=Roads.LINKS[line][0]
	edge.lantern=Color("b0e2d5")
	return edge

static func section(row:Dictionary, gates:Dictionary, routes:Dictionary) -> Array[RefCounted]:
	var edges:Array[RefCounted]=[]
	var p:Dictionary=Layout.sections[row.id]
	for axis in [-1,1]:
		var line:Dictionary={}
		for key in gates:
			var gate:Dictionary=gates[key]
			if gate.axis!=axis or gate.hidden: continue
			var level:=Layout.floor_at(row.id,gate)
			line[level]=key
		for level in range(p.base,p.top+1):
			var edge=new()
			edge.side=axis
			edge.foot=Vector2(row.left if axis<0 else row.right,765-150*level)
			if line.has(level):
				var key:String=line[level]
				var gate:Dictionary=gates[key]
				edge.foot.x=gate.x
				edge.west=row.id if axis>0 else gate.dest
				var clear:bool=gate.open and routes.get(key,{}).get("state","open")!=""
				edge.passage=Passage.THROUGH if clear else Passage.BARRED
				edge.lantern=Color("e77b46") if not clear else Color("b0e2d5")
				if row.id=="shop" or gate.dest=="shop": edge.lantern=Color("ffd290")
			edges.append(edge)
	return edges

func lamp_x() -> float:
	return foot.x+side*41.

func draw(c:Node2D) -> void:
	c.draw_set_transform(foot,0.,Vector2(side,1))
	if passage==Passage.END:
		# 只封到可走边界以外，不挡住下落口与人。
		c.draw_texture_rect_region(Wall,Rect2(6,-137,186,138),Rect2(1005,272,436,224),Color("4b595d"))
		c.draw_texture_rect_region(Wall,Rect2(1,-138,12,139),JAMB,Color("696d68"))
		Mark._bar(c,Vector2(8,-7),Vector2(133,-135),10.,Color("606457"))
		Mark._bar(c,Vector2(8,-135),Vector2(133,-7),10.,Color("606457"))
		c.draw_rect(Rect2(9,-8,188,8),DARK)
		for y in [-120,-105,-90]:
			c.draw_line(Vector2(1,y),Vector2(12,y+5),BRASS,4.,true)
		c.draw_set_transform(Vector2.ZERO)
		return
	# 敞开的楼洞露出远港，地面一直延伸到暗处。闭锁时由门扇挡住这里。
	c.draw_rect(Rect2(-43,-128,244,128),DARK)
	if passage==Passage.THROUGH:
		c.draw_texture_rect_region(Harbor,Rect2(-39,-118,204,116),Rect2(584,346,551,337),Color("86adb9"))
		c.draw_texture_rect_region(Walk,Rect2(-39,-49,207,49),Rect2(12,106,1194,236),Color("536467"))
		c.draw_polygon([Vector2(-39,-118),Vector2(67,-118),Vector2(67,0),Vector2(-39,0)],
			PackedColorArray([DARK,Color(DARK,0),Color(DARK,0),DARK]))
		c.draw_polygon([Vector2(-36,0),Vector2(69,0),Vector2(101,9),Vector2(-8,9)],
			PackedColorArray([Color(lantern,.37),Color(lantern,.28),Color(lantern,0),Color(lantern,0)]))
	c.draw_texture_rect_region(Wall,Rect2(108,-140,110,140),Rect2(1005,272,193,224),Color("39464b"))
	for x in [-44,38,96]:
		c.draw_texture_rect_region(Wall,Rect2(x,-127,10,127),JAMB,Color("717579"))
		c.draw_line(Vector2(x,-117),Vector2(x,-3),Color("999282"),.9)
	c.draw_texture_rect_region(Wall,Rect2(-51,-132,253,16),Rect2(359,269,625,54),Color("666f71"))
	c.draw_line(Vector2(-50,-116),Vector2(108,-116),Color("a6967d"),1.)
	c.draw_line(Vector2(105,-120),Vector2(73,-93),DARK,7.,true)
	c.draw_line(Vector2(45,-122),Vector2(45,-104),DARK,3.)
	var bulb:=Vector2(41,-108)
	c.draw_rect(Rect2(bulb-Vector2(7,9),Vector2(14,19)),DARK)
	c.draw_rect(Rect2(bulb-Vector2(5,6),Vector2(10,12)),lantern)
	for dx in [-3,3]: c.draw_line(bulb+Vector2(dx,-7),bulb+Vector2(dx,8),DARK,1.)
	Mark._glow(c,bulb,Vector2(76,77),Color(lantern,.49))
	_fitting(c)
	c.draw_set_transform(Vector2.ZERO)

func _fitting(c:CanvasItem) -> void:
	match west:
		"shop":
			# 同一段红雨沿和晾衣绳，反方向看能认出回店的巷口。
			c.draw_texture_rect_region(Shop,Rect2(-52,-143,173,23),Rect2(932,216,664,76),Color("c5b7a9"))
			c.draw_line(Vector2(-44,-105),Vector2(43,-105),BRASS,1.)
			for i in 3:
				var x:=-34+21*i
				c.draw_texture_rect_region(Cloth,Rect2(x,-104,16,20+i*7),Mark.FABRIC,[Color(1.4,.78,.62),Color(.74,1.13,1.57),Color(1.59,1.41,1.22)][i])
				c.draw_rect(Rect2(x+5,-108,2,8),BRASS)
		"laundry","sluice":
			Mark._bar(c,Vector2(-47,-138),Vector2(80,-138),15.,Color("638ba5"))
			Mark._bar(c,Vector2(78,-138),Vector2(78,0),21.,Color("638ba5"))
			c.draw_texture_rect_region(Wall,Rect2(70,-141,17,142),JAMB,Color("6091aa"))
			for y in [-119,-86,-83,-80,-21]:
				c.draw_rect(Rect2(66,y,24,3),DARK)
				c.draw_rect(Rect2(66,y,24,1),BRASS)
		"pump","drydock":
			c.draw_texture_rect_region(Quay,Rect2(71,-109,53,97),Rect2(691,444,311,578),Color("dcb684"))
			c.draw_texture_rect_region(Quay,Rect2(-42,-130,80,25),Rect2(0,0,1536,427),Color("adb4ae"))
		"berth","trestle":
			c.draw_texture_rect_region(Quay,Rect2(-48,-140,166,45),Rect2(0,0,1536,427),Color("c1b8a7"))
		"fish","spool":
			var source:=Rect2(701,387,314,82) if west=="fish" else Rect2(516,342,363,89)
			c.draw_texture_rect_region(Mark.Pier if west=="fish" else Wall,Rect2(-54,-147,190,39),source)
			c.draw_texture_rect_region(Fittings,Rect2(57,-119,72,60),Rect2(1231,387,108,91))
		"loom","booth":
			var tone:=Color(.75,1.23,1.91) if west=="loom" else Color(1.72,.78,.64)
			Mark._panel(c,Cloth,Mark.FABRIC,[-53,-141,128,-140,126,-109,-54,-119],tone)
			Mark._panel(c,Cloth,Mark.FABRIC,[66,-117,102,-115,98,-11,72,-22],tone)
		"turntable":
			c.draw_texture_rect_region(Fittings,Rect2(-52,-146,172,39),Rect2(1045,387,476,101))
			c.draw_texture_rect_region(Fittings,Rect2(63,-131,52,126),Rect2(1225,389,121,302))
		"silo","forge","ridge":
			c.draw_texture_rect_region(Fittings,Rect2(62,-121,79,60),Rect2(1051,345,479,346))
			for x in range(-43,42,15):
				c.draw_line(Vector2(x,-130),Vector2(x+9,-119),Color("bc853a"),5.,true)
		"crane","rail","tunnel":
			Mark._bar(c,Vector2(-51,-139),Vector2(132,-139),9.)
			for i in 3:
				var p:=Vector2(99,-106+i*22)
				c.draw_circle(p,12,DARK)
				c.draw_circle(p,8,lantern if i==2 else Color("3d3a37"))
		"vent","plaza","lobby","signboard","roofbar":
			c.draw_texture_rect_region(preload("res://art/thresholds.png"),Rect2(-59,-147,169,36),Rect2(514,9,505,155))
			c.draw_texture_rect_region(Mark.Furnish,Rect2(46,-76,76,76),Rect2(1104,337,338,333),Color("96a58d"))
		"annex","relay","turbine","cable":
			for y in [-118,-85,-52]:
				Mark._bar(c,Vector2(81,y),Vector2(117,y),5.)
				Mark._glow(c,Vector2(84,y-4),Vector2(33,39),Color(lantern,.55))
				c.draw_circle(Vector2(84,y-5),3.,lantern)
			c.draw_line(Vector2(-51,-141),Vector2(162,-141),BRASS,5.)
		"kite","photo":
			var p:=Vector2(88,-79)
			Mark._panel(c,Cloth,Mark.FABRIC,[88,-114,114,-82,88,-43,62,-82],Color(2.11,.86,.52))
			c.draw_line(p-Vector2(0,46),p+Vector2(0,36),DARK,2.)
			c.draw_line(p-Vector2(26,3),p+Vector2(26,-3),DARK,1.4)
