extends RefCounted
## 旧栈桥下的滑轮和木篮。和人物、街道交互同一空间，不跟随前景平移。
const Icons=preload("res://ui/icons.gd")
const T=preload("res://ui/theme.gd")
const TAR:=Color("151617")
const BRASS:=Color("a48049")
const TWINE:=Color("948063")

static func draw(c:Node2D,m) -> void:
	var s=m.s
	var lines=s.harbor.lines
	for site:String in lines.bells:
		var x:float=lines.SITES[site].x+lines.REACH
		var used:bool=lines.collected.has(site)
		var drop:float=lines.progress(s,site)
		var sway:float=0. if T.reduced else sin(m.phase*2.8+x)*(.9+m.weather.intensity*1.5)
		var glow:Color=Color("ffc078").lerp(Color("aff2d4"),drop)
		var p:=Vector2(x,477)
		c.draw_texture_rect_region(Icons.ATLAS,Rect2(p-Vector2(41,6),Vector2(82,12)),Rect2(746,774,236,23),Color("aaa192"))
		c.draw_line(p-Vector2(38,3),p+Vector2(38,-3),Color("785d3d"),.7,true)
		for offset in [-33,33]:
			c.draw_circle(p+Vector2(offset,0),1.6,BRASS)
		c.draw_texture_rect_region(Icons.ATLAS,Rect2(p-Vector2(10,4),Vector2(20,24)),Rect2(465,772,50,60))
		c.draw_arc(p+Vector2.DOWN*9,6,0,TAU,24,Color("6c5641"),1.1,true)
		if not used:
			m.street._glow(c,p+Vector2(0,26),125,147,Color(glow,.21))
			m.street._glow(c,p+Vector2(0,9),40,35,Color(glow,.68))
			m.street._glow(c,Vector2(x,613),104,14,Color(glow,.12))
		c.draw_circle(p+Vector2.DOWN*9,2.9,TAR if used else glow,true,-1,true)
		# 瓶底与铁罐留在两侧。捎完货也仍能认出自己的响片。
		for i in 2:
			var hook:=p+Vector2(-24 if i==0 else 24,4)
			var age:float=s.run.elapsed_trip-lines.struck_at-.22*i
			var pulse:=0.
			if lines.struck_site==site and age>=0. and age<.42: pulse=exp(-age*7.)
			var kick:=0. if T.reduced else (6. if i==0 else -6.)*pulse*sin(age*25.)
			var center:=hook+Vector2(sway+kick,19+i*3)
			if pulse>0.: m.street._glow(c,center,48,49,Color("ffe2a0",.87*pulse))
			c.draw_line(hook,center,TWINE,1.,true)
			var kind:String=lines.SITES[site].anchor if i==0 else lines.bells[site].kind
			Icons.draw_item(c,kind,Rect2(center-Vector2(12,13),Vector2(24,26)),Color("746350") if used else Color("e4c790"))
		var bottom:=Vector2(x+sway*(1.-drop),550+drop*38)
		for side in [-1,1]:
			var a:=p+Vector2(7*side,8)
			var b:=bottom+Vector2(23*side,-16)
			c.draw_line(a,b,TAR,3,true)
			c.draw_line(a,b,TWINE,1.,true)
		c.draw_set_transform(bottom,0.,Vector2(1,.17))
		c.draw_circle(Vector2(0,4),32,Color("0b0d11",.22+.57*drop),true,-1,true)
		c.draw_set_transform(Vector2.ZERO,0.)
		c.draw_rect(Rect2(bottom-Vector2(27,20),Vector2(54,20)),TAR)
		var item:Dictionary=lines.cargo(s,site)
		if not item.is_empty():
			Icons.draw_item(c,item.kind,Rect2(bottom-Vector2(22,38),Vector2(44,31)))
		var tint:=Color("665f59") if used else Color("c6ae8b")
		c.draw_texture_rect_region(Icons.ATLAS,Rect2(bottom-Vector2(27,16),Vector2(54,17)),Rect2(779,950,104,64),tint)
		for dx in [-23,22]:
			c.draw_arc(bottom+Vector2(dx,-16),2.3,0,TAU,14,TWINE,1.1,true)
