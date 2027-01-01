extends RefCounted
## 人手、吊链和水边攀点共享同一个世界坐标。人仍在原层，交接前不挪脚点。
const R=preload("res://raid/wing_routes.gd")
const IRON=preload("res://art/wing_hoist.png")
const PIPE:=Rect2(16,9,596,597)
const HEAD:=Rect2(653,1,579,612)
const LINKS:=Rect2(275,630,78,614)
const WATER:=Rect2(626,822,627,221)

static func grasp(id:String,offset:float,k:float)->Vector2:
	var dx:=clampf(offset+(22. if offset<=0. else -22.),-23.,23.)
	var side:=-1. if dx<0. else 1.
	if id==R.CHAIN: return Vector2(dx,lerpf(-89.,-60.,k))
	if id==R.CHUTE: return Vector2(dx,lerpf(-58.,-85.,k))
	# 排水管顶圈靠肩高，手沿螺栓外沿挪向下一颗。
	var x:=lerpf(dx,side*31.,k)
	return Vector2(x,-44.-sqrt(maxf(0.,38.*38.-x*x)))

static func _links(c:Node2D,from:Vector2,to:Vector2,travel:float,lit:bool)->void:
	var length:=from.distance_to(to)
	c.draw_set_transform(from,(to-from).angle()-PI*.5)
	var pos:=-fposmod(60.-travel,58.6)
	while pos<length:
		var top:=maxf(pos,0.)
		var bottom:=minf(pos+60.,length)
		if bottom>top:
			var src:=Rect2(LINKS.position.x,LINKS.position.y+(top-pos)*LINKS.size.y/60.,LINKS.size.x,(bottom-top)*LINKS.size.y/60.)
			c.draw_texture_rect_region(IRON,Rect2(-4.9,top,9.8,bottom-top),src,Color("ffefc6") if lit else Color("c2bab1"))
		pos+=58.6

static func crane(c:Node2D,s,foot:Vector2,pull:float,lit:bool)->void:
	var grip:=grasp(R.CHAIN,s.feet.x-foot.x,pull)
	var side:=-1. if grip.x<0. else 1.
	var bend:=smoothstep(.0,.22,pull)
	var held:=Vector2(13.*side,grip.y).lerp(grip,bend)
	for side_id in [-1.,1.]:
		var upper:=foot+Vector2(side_id*4.,-100.)
		var low:=foot+Vector2(side_id*14.,-10.)
		if side_id==side:
			_links(c,upper,foot+held,pull*29.,lit)
			_links(c,foot+held,low,pull*29.-upper.distance_to(foot+held),lit)
		else: _links(c,upper,low,-pull*29.,false)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect_region(IRON,Rect2(foot-Vector2(55,136),Vector2(110,140)),HEAD,Color("c4c8b7"))

static func pipe(c:Node2D,foot:Vector2,tide:String,pull:float,opened:bool)->void:
	c.draw_texture_rect_region(IRON,Rect2(foot-Vector2(49,94),Vector2(98,98)),PIPE,Color("aab2ad") if not opened else Color("d4d6c8"))
	var level:float={"low":6.,"west":26.,"east":64.}[tide]
	# 圆管中的水面止于内缘，外面只留鞋边湿痕。
	var deep:=Color("1b363ee8") if tide!="east" else Color("2d4850ed")
	var lip:=Color("98bac8")
	var wave:=sin(pull*TAU)*2.
	for i in range(ceili(level)):
		var y:=float(i)-level+wave
		var span:=sqrt(maxf(0.,36.*36.-pow(y+44.,2.)))
		if span>.05: c.draw_line(foot+Vector2(-span,y),foot+Vector2(span,y),lip if i==0 else deep,1.35)
	var crest:=sqrt(maxf(0.,36.*36.-pow(44.-level,2.)))
	if crest>0.:
		c.draw_texture_rect_region(IRON,Rect2(foot+Vector2(-crest,-level+wave-2.),Vector2(crest*2.,9.)),WATER,Color("bad0cacc"))
	var ripple:=Vector2(115.+pull*29.,12.+pull*10.)
	c.draw_texture_rect_region(IRON,Rect2(foot-ripple*.5,ripple),WATER,Color("86c1d9de") if pull>0. else Color("8eacbd9e"))
