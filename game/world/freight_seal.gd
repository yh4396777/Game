extends RefCounted
## 铅封跨过夹板缝。货柜门开着也能看清，外观只认封口和锁的道数。
const Box=preload("res://raid/receptacles.gd")
const Light=preload("res://world/prop_light.gd")
const Iron=preload("res://art/locker.png")
const INK:=Color("10171c")

static func draw(c:CanvasItem,loc:String,foot:Vector2,light:Light.Light,upper:bool,opened:bool,double_lock:bool) -> void:
	var style:=Box.style(loc)
	var width:=Box.bounds(loc,foot).size.x
	_tracks(c,foot-Vector2(width*.5,0),light,upper)
	# 保险箱的夹层嵌在钢墙底座，双联柜共用一条下槛。
	var at:=foot-Vector2(0,13 if style=="recess" else 11)
	if style=="pair": at.x-=1.
	var end:=width*.5-7.
	var rim:=light.tint(Color("b1bebe"),"metal")
	var glint:=rim.lerp(light.key,light.strength*.45)
	c.draw_set_transform(at)
	c.draw_rect(Rect2(-end-1,-4,end*2+2,11),INK)
	var left:=Vector2(-end,0)
	var right:=Vector2(end,-1)
	var lip:=3. if opened else 0.
	c.draw_texture_rect_region(Iron,Rect2(-end,lip,end*2,6),Rect2(522,52,556,128),rim*1.6)
	c.draw_line(left+Vector2(0,lip),right+Vector2(0,lip),rim.darkened(.31),1.,true)
	for edge in [left,right]:
		var rivet:Vector2=edge*.87+Vector2(0,lip+3.6)
		c.draw_circle(rivet,1.25,INK,true,-1,true)
		c.draw_circle(rivet-Vector2(.3,.4),.8,rim,true,-1,true)
	if opened:
		# 变形的钢片卷边和撬开的黑口。已破的纸签不再连成一整条。
		c.draw_colored_polygon([left,left*.7+Vector2(0,-3),Vector2(-4,-2),Vector2(1,1),left*.6],rim.darkened(.46))
		c.draw_polyline([left,left*.7+Vector2(0,-3),Vector2(-4,-2)],rim,1.,true)
	else:
		var side:=1. if light.direction.x>=0. else -1.
		c.draw_line(Vector2(end*.49*side,-1),Vector2(end*.95*side,-2),glint,1.35,true)
		for n in 3:
			var p:=Vector2((end-3-n*2)*side,-4)
			c.draw_line(p,p+Vector2(-side*(3.-n*.6),-3.+n*.5),Color(rim,.72-n*.15),.8,true)
	var paper:=light.tint(Color("fff4dc"),"paper")
	if double_lock:
		_strip(c,at-Vector2(7.5,0),.13,paper,opened)
		_strip(c,at+Vector2(7.5,0),-.16,paper,opened)
	else:
		_strip(c,at,.14,paper,opened)
	c.draw_set_transform(Vector2.ZERO)

static func _strip(c:CanvasItem,at:Vector2,angle:float,paper:Color,opened:bool) -> void:
	c.draw_set_transform(at,angle)
	var top:=-14.
	var bottom:=-6. if opened else 7.
	c.draw_rect(Rect2(-3.6,top+.8,10,bottom-top+1),Color("0e1418bd"))
	c.draw_rect(Rect2(-5,top,10,bottom-top),paper)
	c.draw_line(Vector2(-4,top+1),Vector2(-4,bottom),paper.darkened(.43),.7)
	c.draw_line(Vector2(4,top),Vector2(4,bottom),paper.darkened(.33),.7)
	for n in 2:
		c.draw_line(Vector2(-3,top+2+n*2),Vector2(2-n,top+1.5+n*2),Color("4c483ead"),.85,true)
	if opened:
		c.draw_colored_polygon([Vector2(-5,-6),Vector2(-5,-4),Vector2(-2,-5),Vector2(0,-3),Vector2(3,-6),Vector2(5,-5),Vector2(5,-7),Vector2(-5,-7)],paper.darkened(.2))
		return
	c.draw_line(Vector2(-5,1),Vector2(5,.2),paper.darkened(.27),1.,true)
	var seal:=Vector2(.5,-2.8)
	c.draw_arc(seal+Vector2(.8,2.1),5.1,-.6,3.5,16,Color("6d4f35"),1.,true)
	c.draw_circle(seal+Vector2(0,.9),4.2,INK,true,-1.,true)
	c.draw_circle(seal,3.8,paper*Color("8d9496"),true,-1.,true)
	c.draw_arc(seal,3.4,-2.9,-.45,10,paper,.88,true)
	c.draw_line(seal-Vector2(1,2),seal+Vector2(1,2),INK,.93,true)
	c.draw_line(seal-Vector2(1.8,-1),seal+Vector2(1.8,-1),INK,.84,true)
	c.draw_colored_polygon([Vector2(-5,7),Vector2(0,4),Vector2(5,4),Vector2(4,7)],paper.darkened(.37))

static func _tracks(c:CanvasItem,edge:Vector2,light:Light.Light,upper:bool) -> void:
	# 脚跟与前掌的盐渍只留在踏面上，楼上收窄到栈桥宽度。
	var salt:=light.ambient.lerp(light.key,light.strength*.52).lightened(.31)
	for n in 4:
		var side:=1. if n%2==0 else -1.
		var pos:=edge+Vector2(-113.+32.*n,(-3.3+side*1.3) if upper else (11.+side*4.))
		var wet:=.38+.16*n
		c.draw_set_transform(pos,side*.13,Vector2(1.,side*(.45 if upper else .76)))
		# 落脚时先压实后跟，内侧弓起，外侧一直沾到鞋头。
		c.draw_colored_polygon([Vector2(-11,-2),Vector2(-9,-3.7),Vector2(-4,-3),Vector2(-4,3),Vector2(-9,3.6),Vector2(-11,2)],Color(salt,wet*.48))
		c.draw_colored_polygon([Vector2(-3,3),Vector2(-3,1.5),Vector2(.5,-1),Vector2(1,-4),Vector2(5,-5),Vector2(10,-3),Vector2(11,.7),Vector2(9,3),Vector2(4,4.4)],Color(salt,wet*.46))
		c.draw_polyline([Vector2(-11,1),Vector2(-9,3),Vector2(-5,3)],Color(salt,.53*wet),1.15,true)
		for x in [-7,2,5,8]:
			c.draw_line(Vector2(x+1,-3),Vector2(x-1,2),Color(INK,.67*wet),1.2,true)
		c.draw_polyline([Vector2(8,-4),Vector2(10,-2),Vector2(10,1)],Color(salt,wet*.58),1.12,true)
		c.draw_circle(Vector2(-3,n-4),.8,Color(salt,.6*wet),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
