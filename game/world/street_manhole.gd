extends RefCounted
## 避开高光描边，靠铁沿、抬起的拉环和井下的暗面区分状态。
static func draw(c:CanvasItem,foot:Vector2,full:bool,light) -> void:
	var metal:Color=light.tint(Color("88877a"),"metal")
	var edge:Color=light.tint(Color("c3b196"),"metal")
	var shadow:=Color("0a1014")
	light.shade(c,foot,94.,15.,"metal")
	var center:=foot-Vector2(0,7)
	c.draw_set_transform(center,0.,Vector2(1.,.16))
	c.draw_circle(Vector2.ZERO,48.,metal.darkened(.45))
	c.draw_circle(Vector2.ZERO,44.,shadow)
	c.draw_arc(Vector2.ZERO,46.,.2,PI-.2,32,edge,2.,true)
	c.draw_set_transform(center+Vector2(0,-2 if full else -6),0.,Vector2(1.,.17))
	c.draw_circle(Vector2.ZERO,43.,shadow)
	c.draw_circle(Vector2(0,-5),42.,metal)
	c.draw_circle(Vector2(0,-5),38.,metal.darkened(.42))
	for x in range(-30,31,6):
		var y:=sqrt(35.*35.-x*x)
		c.draw_line(Vector2(x,-5-y),Vector2(x,-5+y),metal,2.)
	c.draw_set_transform(Vector2.ZERO)
	var lug:=center+Vector2(-15,-5 if full else -9)
	c.draw_arc(lug,6.,PI,TAU,12,shadow,5.,true)
	c.draw_arc(lug,6.,PI,TAU,12,edge,2.,true)
	for x in [19,25,31]:
		c.draw_line(center+Vector2(x,1),center+Vector2(x+3,-1),edge.darkened(.15),2.,true)
