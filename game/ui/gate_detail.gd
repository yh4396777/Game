extends RefCounted
## 门前只给能从这一侧实施的办法。取消、查看和鼠标掠过都不改变门的状态。
const Iron=preload("res://ui/ironwork.gd")
const Access=preload("res://raid/trail_access.gd")
const T=preload("res://ui/theme.gd")
const Wood=preload("res://art/salvage.png")

static func open(p,id:String) -> void:
	var door:Dictionary=Access.routes(p.s).get(id,{})
	if door.is_empty(): return
	p._area(150,165,1300,570)
	p.card.draw.connect(_lock.bind(p.card,door.kind))
	var tool:=Access.tool(p.s)
	p._label(Access.DOORS[door.id].name,761,63,450,60,T.px(33))
	p._btn("慢慢撬开门闩","gate/pry",748,149,414,false,67).disabled=tool==""
	p._label("需金属板、金属零件或短木板" if tool=="" else "借力 · "+tool+"，用后保留",766,216,493,58,T.px(21))
	p._btn("撞破门板","gate/smash",748,287,414,false,67).disabled=p.s.body.stamina<Access.FORCE
	p._label("体力 −12 · 惊动附近的巡逻者",766,354,493,58,T.px(21),Color("f6bf93"))
	p._btn("退后","back",748,447,414,false,60).grab_focus()
	p.shortcuts[KEY_1]="gate/pry"
	p.shortcuts[KEY_2]="gate/smash"

static func _lock(c:Control,kind:String) -> void:
	T.shade(c,Rect2(-154,-115,1610,810),Vector2(.5,.5),.95)
	c.draw_texture_rect(Iron.PLATE,Rect2(0,56,702,399),false,Color("dbdbdf"))
	if kind=="plank":
		c.draw_texture_rect_region(Wood,Rect2(-3,382,704,110),Rect2(14,0,1521,349))
	elif kind=="mesh":
		for j in 9:
			var p:=Vector2(36+j*73,63)
			c.draw_line(p,p+Vector2(67,67),Color("666966"),4,true)
			c.draw_line(p+Vector2(67,0),p+Vector2(0,67),Color("666966"),4,true)
	T.carbon(c,Rect2(716,39,488,497),.74)

class Insert extends Node2D:
	var age:=0.
	var mode: String
	func advance(dt:float) -> void:
		age+=dt
		if age>=.56:
			hide()
			queue_free()
		else: queue_redraw()
	func _draw() -> void:
		var t:=age/.56
		var part:=smoothstep(.04,.70,t)
		modulate.a=smoothstep(.0,.12,t)*(1.-smoothstep(.64,1.,t))
		T.shade(self,Rect2(0,0,1600,900),Vector2(.5,.5),.90)
		if mode in ["pipe","drain"]:
			# 从管箍/井篦后切入下一层，保留一条可见的退路。
			var rise:float=sin(t*PI)*115.
			for i in 12:
				var x:float=i*159-165+t*176
				draw_texture_rect_region(Iron.PLATE,Rect2(x,rise-190,79,1220),Rect2(103,39,61,852),Color("536674"))
			draw_texture_rect_region(Wood,Rect2(0,423+rise*(1 if mode=="pipe" else -1),1600,89),Rect2(9,6,1490,312),Color("63727b"))
			return
		var center:=Vector2(800,435)
		var shift:=part*part*161.
		draw_texture_rect(Iron.PLATE,Rect2(306,162,988,556),false,Color("c2c5bb"))
		var p:=center-Vector2(121,0)
		draw_circle(p,124,Color("140e09"))
		draw_set_transform(p,part*1.48)
		Iron.disc(self,Vector2.ZERO,120,Color("efc38c"))
		draw_set_transform(center+Vector2(63,75),part*(.11 if mode=="smash" else 0.))
		draw_texture_rect_region(Wood,Rect2(-31+shift,-56,395,88),Rect2(34,60,1397,228),Color("ada49a"))
		draw_texture_rect_region(Wood,Rect2(209,-81,80,139),Rect2(946,490,432,484))
		draw_set_transform(Vector2.ZERO,0)
		if mode=="smash":
			for i in 10:
				var end:=center+Vector2.from_angle(.628*i)*shift*(1.25+.6*sin(i))
				draw_line(center,end,Color("0c0804"),5,true)
