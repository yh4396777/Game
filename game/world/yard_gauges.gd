extends RefCounted
## 表盘和道岔都留在现场。读数还会随操作以短句反馈，不要求辨色。
const Puzzles=preload("res://raid/yard_puzzles.gd")
const Brass=preload("res://art/salvage.png")
const Hull=preload("res://art/below_deck.png")
const INK:=Color("111c21")
const GOLD:=Color("e8b269")
const IVORY:=Color("d6dece")

static func draw(c:Node2D,row:Dictionary) -> void:
	if not Puzzles.at(row) or not (row.ready or row.done): return
	var foot:=Vector2(row.x,765.-150.*row.level)
	# 两侧的机械分杆联向中央曲柄。读数在操作者肩旁，从任一杆都能看见。
	c.draw_set_transform(foot)
	for sign_x in [-1,1]:
		var x:float=sign_x*Puzzles.GAP
		c.draw_line(Vector2(x,-24),Vector2(0,-24),INK,6.)
		c.draw_line(Vector2(x,-26),Vector2(0,-26),Color("847966"),1.2)
		c.draw_line(Vector2(x,-81),Vector2(x,0),INK,10.)
		c.draw_line(Vector2(x+2,-81),Vector2(x+2,-4),Color("769094"),2.)
		c.draw_rect(Rect2(x-13,-5,26,6),Color("182126"))
		c.draw_texture_rect_region(Brass,Rect2(x-21,-88,42,40),Rect2(1010,450,396,306),Color("acb8b8"))
		c.draw_rect(Rect2(x-15,-81,30,29),INK)
		for k in (1 if sign_x<0 else 3):
			c.draw_rect(Rect2(x-2+(k-1)*6*int(sign_x>0),-46,3,6),GOLD)
	# 读数板挂在两根角钢上，交叉撑咬住机架。把面板让到指示灯左侧。
	for x in [-132,-43]:
		c.draw_rect(Rect2(x-3,-121,6,121),INK)
		c.draw_rect(Rect2(x-2,-121,1,116),Color("71716a"))
		c.draw_rect(Rect2(x-7,-5,14,5),Color("26303a"))
		for y in [-73,-12]:
			c.draw_rect(Rect2(x-4,y,8,3),Color("675c4b"))
	c.draw_line(Vector2(-132,-89),Vector2(-43,-59),Color("302d28"),3.,true)
	var n:int=row.dial
	c.draw_set_transform(foot+Vector2(-89,-113))
	c.draw_texture_rect_region(Hull,Rect2(-64,-26,128,52),Rect2(122,320,333,173),Color("b5bdbe"))
	c.draw_rect(Rect2(-60,-23,120,46),Color("0b151be0"))
	for x in [-61,61]:
		for y in [-24,24]: c.draw_circle(Vector2(x,y),1.3,GOLD)
	match row.key:
		"relay":
			for j in 3:
				var x:=float((j-1)*32)
				var y:=-10. if n&(4>>j) else 8.
				for k in [-9,0,9]:
					c.draw_line(Vector2(x+k,2),Vector2(x+k,15),Color("7e6542"),4.)
				c.draw_line(Vector2(x-15,y),Vector2(x+15,y),IVORY,3.)
				c.draw_line(Vector2(x-15,y+5),Vector2(x+15,y+5),IVORY,1.)
			for x in [-55,51]: c.draw_rect(Rect2(x,6,6,5),GOLD)
		"tank":
			for j in 2:
				var x:=float(j*57-27)
				var water:=n%6 if j else floori(n/6.)
				for k in (5 if j else 3):
					var p:=Vector2(x-12,12-k*7)
					c.draw_rect(Rect2(p,Vector2(24,5)),Color("87c9d3") if water>k else Color("303839"))
					c.draw_line(p-Vector2(6,0),p-Vector2(2,0),IVORY,1.)
				if j: c.draw_line(Vector2(x-18,-11),Vector2(x+19,-11),GOLD,2.5)
		"cinema":
			for j in 2:
				var x:=float(j*56-28)
				var frame:=n%4 if j else floori(n/4.)
				c.draw_circle(Vector2(x,0),18.,Color("445257"))
				c.draw_arc(Vector2(x,0),18.,0.,TAU,32,IVORY,1.)
				for i in 4:
					var p:=Vector2(x,0)+Vector2.from_angle(i*PI*.5-PI*.5)*12.
					c.draw_circle(p,4.,IVORY if frame==i else INK)
				c.draw_line(Vector2(x,-22),Vector2(x,-16),GOLD,3.)
	c.draw_set_transform(Vector2.ZERO)
