extends RefCounted
## 门前只给能从这一侧实施的办法。取消、查看和鼠标掠过都不改变门的状态。
const Iron=preload("res://ui/ironwork.gd")
const Access=preload("res://raid/trail_access.gd")
const T=preload("res://ui/theme.gd")
const Wood=preload("res://art/salvage.png")

const Hand=preload("res://ui/gate_hand.gd")
const Gear=preload("res://ui/gate_iron.gd")

static func open(p,id:String) -> void:
	var door:Dictionary=Access.routes(p.s).get(id,{})
	if not door or door.state!="" or not id.begins_with("trail_") or not Gear.DOORS.has(door.id):
		p.clear()
		return
	p.card=Hand.new()
	p.add_child(p.card)
	p.card.setup(p,door)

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
		var id:=mode.get_slice("/",1)
		if Gear.DOORS.has(id):
			# 接着最后一帧的同一根门闩开门。门框固定，视野从门缝里透出。
			var action:=mode.get_slice("/",0)
			modulate.a=1.-smoothstep(.63,1.,t)
			Gear.paint(self,id,action=="bolt",action,"",1.,"",smoothstep(.04,.84,t))
			return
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
