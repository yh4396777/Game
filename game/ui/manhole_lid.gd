extends RefCounted
## 偏心拉环随铸铁盖一起移开，盖面只在本窗口内可见。
const CAST=preload("res://art/trunk.png")
const DARK=Color("101619")
const EDGE=Color("938572")

static func cover(c:CanvasItem,r:Rect2,f:float,_closing:bool,tint:Color) -> void:
	var travel:=smoothstep(.0,.98,f)
	var rim:=Rect2(r.position+Vector2(travel*r.size.x,0),Vector2((1.-travel)*r.size.x,r.size.y))
	if rim.size.x<1.: return
	c.draw_rect(rim,DARK)
	var plate:=Rect2(184,308,536*(1.-travel),496)
	c.draw_texture_rect_region(CAST,rim,plate,Color("867968")*tint)
	c.draw_rect(rim,Color(.07,.09,.10,.41))
	var center:=rim.position+r.size*.5
	var radius:=minf(r.size.x,r.size.y)*.455
	var reach:=rim.end.x-center.x
	# 在右缘截短圆弧，保持齿纹尺寸，避免滑到背包上。
	for n in [0.,5.,13.,21.,43.,48.]:
		var a:=acos(clampf(reach/(radius-n),-1.,1.))
		if a>=PI: continue
		c.draw_arc(center,radius-n,a,TAU-a,88,(EDGE if n in [0.,13.,43.] else DARK)*tint,3.,true)
	for i in 40:
		var v:=Vector2.UP.rotated(TAU*i/40.)
		var point:=center+v*(radius-32.)
		if point.x>rim.end.x-11: continue
		c.draw_line(point-7.*v,point+7.*v,DARK,5.,true)
		c.draw_line(point-6.*v,point+6.*v,EDGE,1.5,true)
	for i in range(-4,5):
		for j in range(-4,5):
			var d:=Vector2(i,j)*22.
			if d.length()>radius-58. or center.x+d.x>rim.end.x-10: continue
			var v:=Vector2(6,6 if (i+j)%2 else -6)
			c.draw_line(center+d-v,center+d+v,DARK,7.,true)
			c.draw_line(center+d-v-Vector2.UP*2,center+d+v-Vector2.UP*2,EDGE,2.,true)
	var lug:=rim.position+r.size*Vector2(.3,.5)
	if lug.x+38<rim.end.x:
		c.draw_circle(lug,38.,DARK)
		c.draw_circle(lug,32.,Color("4b4639"))
		c.draw_circle(lug,28.,DARK)
		c.draw_circle(lug,23.,Color("9b7148"),false,9.,true)
		c.draw_arc(lug,25.,PI,TAU,32,Color("deb578"),2.,true)
		c.draw_rect(Rect2(lug-Vector2(31,9),Vector2(18,18)),EDGE)
	c.draw_line(rim.position,rim.position+Vector2(0,r.size.y),EDGE,3.)
