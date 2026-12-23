extends RefCounted
## Use the same foot positions and state as the interaction layer.
const Vertical = preload("res://raid/vertical.gd")
const Plates = preload("res://art/thresholds.png")
const Rack = preload("res://art/fixtures.png")
const Iron = preload("res://art/harbor_fittings.png")
const GLINT_TIME:=1.65

# 梯闩受力，随后衣柜的两只铜把手反光。和机关一样都在人物背后。
static func glint(c:CanvasItem,light:Texture2D,remaining:float) -> void:
	var t:=GLINT_TIME-remaining
	var catch:=1.-smoothstep(.09,.55,t)
	var handles:=smoothstep(.12,.44,t)*smoothstep(0.,.85,remaining)
	for side in [-1,1]:
		var bolt:=Vector2(Vertical.ROUTES.apartment.x+side*15,456)
		c.draw_texture_rect(light,Rect2(bolt-Vector2(17,11),Vector2(34,22)),false,Color("ffbb67",.82*catch))
		c.draw_line(bolt-Vector2(4,0),bolt+Vector2(4,0),Color("ffe7ac",catch),1.4,true)
		var pull:=Vector2(407+side*5,403)
		c.draw_texture_rect(light,Rect2(pull-Vector2(24,30),Vector2(48,60)),false,Color("ffd08c",.36*handles))
		c.draw_texture_rect(light,Rect2(pull-Vector2(3,11),Vector2(6,16)),false,Color("fff2c2",handles))

static func paint(c:CanvasItem,s,light:Texture2D) -> void:
	if not Vertical.here(s): return
	var area:String=s.harbor.area
	var x:float=Vertical.ROUTES[area].x
	var on:=Vertical.opened(s,area)
	match area:
		"apartment": _ladder(c,light,x,on,s.harbor.searched.has("closet"))
		"ferry": _lift(c,light,x,on)
		"factory": _hoist(c,light,x,on,s.harbor.searched.has("last:factory"))

static func _lamp(c:CanvasItem,light:Texture2D,p:Vector2,lit:bool) -> void:
	var color:=Color("7ee6bf") if lit else Color("f68a43")
	c.draw_texture_rect(light,Rect2(p-Vector2(17,14),Vector2(34,28)),false,Color(color,.47))
	c.draw_texture_rect_region(Plates,Rect2(p.x-4,p.y-1.5,8,3),Rect2(704,141,99,13),color)

static func _ladder(c:CanvasItem,light:Texture2D,x:float,lowered:bool,released:bool) -> void:
	# Correct the perspective of the store ladder, leaving both rails plumb.
	var uv:=PackedVector2Array()
	for tip in [Vector2(988,771),Vector2(1061,771),Vector2(1080,1054),Vector2(1010,1054)]:
		uv.append(tip/Rack.get_size())
	var foot:=615. if lowered else 466.
	var span:=150. if lowered else 83.
	for offset:int in [3,0]:
		var shape:=PackedVector2Array([Vector2(x-19+offset,foot-span),Vector2(x+19+offset,foot-span),
			Vector2(x+19+offset,foot),Vector2(x-19+offset,foot)])
		var tint:=Color("070e16bd") if offset else Color("e4c592")
		c.draw_polygon(shape,PackedColorArray([tint]),uv,Rack)
	# A short bolted bracket stays on the upstairs ledge when the ladder drops.
	for rail in [-1,1]:
		c.draw_texture_rect_region(Rack,Rect2(x+rail*14-3,416,7,54),Rect2(991,783,14,103),Color("d4bd9a"))
		c.draw_texture_rect_region(Iron,Rect2(x+rail*14-5,453,10,17),Rect2(1137,411,30,53),Color("c3b5a2"))
	c.draw_texture_rect_region(Iron,Rect2(x-20,454,40,5),Rect2(1048,418,225,50),Color("998a77"))
	if released or lowered:
		c.draw_texture_rect(light,Rect2(x-43,420,86,69),false,Color("ffc07452"))
		if lowered: c.draw_texture_rect(light,Rect2(x-40,603,80,18),false,Color("e4b27745"))

static func _lift(c:CanvasItem,light:Texture2D,x:float,on:bool) -> void:
	# The shaft passes behind the red booth. Only the two stops have doors.
	for floor_id:int in [0,2]:
		var y:=765.-150.*floor_id
		var door:=Rect2(x-40,y-122,80,122)
		c.draw_texture_rect_region(Plates,door,Rect2(609,165,317,310),Color("809996"))
		var slats:=Rect2(137,150,289,116)
		for row in (1 if on else 3):
			var height:=15. if on else 35.
			c.draw_texture_rect_region(Plates,Rect2(x-35,y-112+row*35,70,height),
				Rect2(slats.position,Vector2(slats.size.x,slats.size.y*height/35.)),Color("acb2ae"))
		for side:int in [-1,1]:
			c.draw_texture_rect_region(Plates,Rect2(x+side*37-3,y-121,6,119),Rect2(560,170,29,306),Color("a5b8b9"))
		c.draw_texture_rect_region(Iron,Rect2(x-42,y-124,84,10),Rect2(1046,418,481,53),Color("bac2bf"))
		c.draw_texture_rect_region(Plates,Rect2(x+34,y-68,15,19),Rect2(914,651,91,115),Color("bab5a3"))
		if on or floor_id==0: _lamp(c,light,Vector2(x+40,y-62),on)
		if on:
			c.draw_texture_rect_region(Plates,Rect2(x-22,y-114,44,3),Rect2(688,140,159,16),Color("80e1e8"))
			c.draw_texture_rect(light,Rect2(x-62,y-133,124,98),false,Color("73ccd345"))
			c.draw_texture_rect(light,Rect2(x-56,y-13,112,19),false,Color("84d8d74d"))

static func _hoist(c:CanvasItem,light:Texture2D,x:float,on:bool,coupled:bool) -> void:
	# One continuous pair of chains and a catch at each floor.
	for floor_id:int in [0,1,2]:
		var y:=765.-150.*floor_id
		c.draw_texture_rect_region(Plates,Rect2(x-33,y-135,66,131),Rect2(1133,185,149,240),Color("846e56"))
		for side:int in [-1,1]:
			for index in 5:
				c.draw_texture_rect_region(Iron,Rect2(x+side*26-3,y-137+index*27,6,27),
					Rect2(1243,390,22,103),Color("d6b588"))
		c.draw_texture_rect_region(Iron,Rect2(x-37,y-8,74,8),Rect2(1048,418,475,53),Color("d3b492"))
		if on or floor_id==1:
			c.draw_texture_rect_region(Plates,Rect2(x+26,y-70,17,22),Rect2(914,651,91,115),Color("cab08e"))
			if on or coupled: _lamp(c,light,Vector2(x+34,y-64),on)
		if on: c.draw_texture_rect(light,Rect2(x-61,y-20,122,32),false,Color("ffbd6554"))
	c.draw_texture_rect_region(Iron,Rect2(x-24,323,48,33),Rect2(1043,350,486,339),Color("d8b88e"))
