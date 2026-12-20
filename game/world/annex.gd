extends RefCounted
## 栈桥旧楼的非营业楼层与楼梯东侧。拼缝都落在承重立柱，脚点与可走楼板共用高度。
const HOME = preload("res://art/facade.png")
const BLOCK = preload("res://art/rain.png")
const MILL = preload("res://art/mill.png")
const SHOP = preload("res://art/shop.png")
const BREW = preload("res://art/brew.png")
const LOUNGE = preload("res://art/room.png")
const INK := Color("0c1116")
const ZONES := {
	"dry":[HOME, Rect2(257,718,727,199)],
	"stores":[HOME, Rect2(889,254,239,211)],
	"records":[HOME, Rect2(548,15,384,217)],
	"repair":[HOME, Rect2(372,252,526,211)],
	"galley":[HOME, Rect2(752,478,371,219)],
	"coats":[HOME, Rect2(939,15,230,216)],
	"bunks":[BLOCK, Rect2(13,45,777,184)],
	"linen":[BLOCK, Rect2(38,260,357,198)],
	"files":[BLOCK, Rect2(683,261,202,197)],
	"boiler":[BLOCK, Rect2(475,720,542,193)],
	"pipe":[BLOCK, Rect2(25,718,517,194)],
	"freight":[SHOP,Rect2(821,235,652,465)],
	"plaster":[SHOP,Rect2(846,345,257,353)],
	"harbor":[SHOP,Rect2(397,247,414,451)],
	"rack":[MILL,Rect2(0,196,248,502)],
	"lathe":[MILL,Rect2(241,150,457,552)],
	"wire":[MILL,Rect2(1340,98,332,604)],
	"tap":[BREW,Rect2(419,19,1246,643)],
	"wood":[BREW,Rect2(1427,103,236,557)],
	"cases":[BREW,Rect2(246,305,190,360)],
	"lounge":[LOUNGE,Rect2(533,153,786,535)]
}
const WINGS := {
	"factory":["boiler","rack","wire","stores"],
	"scrapyard":["pipe","wire","rack","coats"],
	"club":["wood","coats","cases","lounge"],
	"office":["stores","freight","coats","records"],
	"subway":["rack","linen","stores","wire"],
	"fringe":["pipe","files","linen","rack"],
	"ferry":["dry","door","files","linen"],
	"depot":["boiler","stores","rack","coats"]
}

static func panel(c: CanvasItem, id: String, left: float, right: float, y: int, grade: Color) -> void:
	var tile: Array = ZONES[id]
	var box:=Rect2(left,y-140,right-left,137)
	c.draw_texture_rect_region(tile[0],box,tile[1],grade)
	c.draw_rect(Rect2(left,y-4,right-left,4),Color("181d21"))
	c.draw_rect(Rect2(left,y-5,right-left,1),Color("736e607e"))
	c.draw_rect(Rect2(left,y-140,right-left,5),Color("03070b67"))
	c.draw_rect(Rect2(left-1,y-140,6,140),INK)
	c.draw_rect(Rect2(left,y-140,1,138),Color("43494b"))
	c.draw_rect(Rect2(left-3,y-13,10,11),INK)

static func east(c: CanvasItem,area: String) -> void:
	if area not in WINGS: return
	for floor_id in 4:
		var y:=765-floor_id*150
		var id: String = WINGS[area][floor_id]
		var grade := Color("787e84") if floor_id in [0,3] else Color("9a9c9c")
		if id=="door": continue
		# 临街东门和货梯前面留出一段磨平的门槛。
		var side := floor_id==1 and area not in ["depot","office","fringe"]
		panel(c,id,1093,1180 if side else 1309,y,grade)
		if side: panel(c,"dry",1180,1309,y,Color("96a4ad"))
		if floor_id==3:
			panel(c,"harbor",893,1093,y,Color("626f82"))

static func exit_door(c: CanvasItem,s,light: Texture2D) -> void:
	var foot:=Vector2(s.run.exit_x,765.-s.run.exit_level*150.)
	c.draw_texture_rect_region(preload("res://art/harbor_props.png"),
		Rect2(foot-Vector2(34,124),Vector2(68,124)),Rect2(932,818,230,426),Color("a5c4bf"))
	c.draw_texture_rect(light,Rect2(foot.x-27,foot.y-132,89,58),false,Color("7ce8ad3d"))
	c.draw_texture_rect(light,Rect2(foot.x-42,foot.y-9,84,16),false,Color("7fcea84b"))

# 排气管、废弃检修层、值守间和窖藏分开铺设。实际工作面继续由 district.gd 绘制。
static func west(c: CanvasItem,area: String,level: int,y: int,tint: Color) -> bool:
	var walls: Array=[]
	match area:
		"factory":
			match level:
				0: walls=[["pipe",481],["boiler",871]]
				1: walls=[["stores",381],["lathe",588],["rack",688],["wire",871]]
				3: walls=[["linen",412],["repair",730],["files",871]]
		"scrapyard":
			match level:
				0: walls=[["pipe",527],["rack",668],["stores",871]]
				2: walls=[["stores",404],["freight",710],["rack",871]]
				3: walls=[["wire",356],["repair",718],["coats",871]]
		"club":
			match level:
				0: walls=[["cases",343],["tap",773],["wood",871]]
				1: walls=[["coats",439],["wood",531],["lounge",776],["cases",871]]
				2: walls=[["wood",316],["records",598],["coats",773],["wood",871]]
		"office":
			match level:
				0: walls=[["dry",486],["stores",635],["freight",871]]
				2: walls=[["plaster",357],["harbor",520],["records",727],["files",871]]
				3: walls=[["freight",451],["coats",588],["records",871]]
		"fringe":
			match level:
				0: walls=[["dry",401],["boiler",724],["wire",871]]
				2: walls=[["rack",349],["repair",676],["linen",871]]
		"subway":
			match level:
				2: walls=[["files",374],["bunks",871]]
				3: walls=[["stores",384],["pipe",700],["wire",871]]
	if walls.is_empty(): return false
	var x:=221.
	for segment: Array in walls:
		panel(c,segment[0],x,segment[1],y,tint)
		x=segment[1]
	if area=="club" and level>0:
		c.draw_rect(Rect2(222,y-4,650,3),Color("4a201d"))
		c.draw_rect(Rect2(222,y-6,650,1),Color("826240"))
	return true

static func panes(area: String,list: Array[Rect2]) -> void:
	if area=="apartment": return
	if area in ["ferry","depot"]:
		if area=="ferry":
			list.append(Rect2(511,335,144,58))
			list.append(Rect2(670,335,43,40))
		else:
			list.append(Rect2(510,184,112,60))
			list.append(Rect2(646,184,105,48))
	elif area=="club":
		for x in [306,631]:
			for offset in [28,92,153]:
				list.append(Rect2(x+offset,190,54,78))
		list.append(Rect2(572,494,115,54))
		list.append(Rect2(326,336,96,56))
	elif area=="office":
		list.append(Rect2(420,490,147,86))
		list.append(Rect2(362,333,152,92))
		list.append(Rect2(601,185,98,59))
	elif area in ["factory","scrapyard"]:
		list.append(Rect2(408,329 if area=="factory" else 479,203,31))
	elif area=="fringe":
		list.append(Rect2(247,184,97,92))
		list.append(Rect2(247,490,91,61))
	list.append(Rect2(910,185,160,86))
