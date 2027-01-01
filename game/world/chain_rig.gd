extends RefCounted
## 汽阀替牵索接通气缸。配重经滑轮提起时，对面的检修梯落下。关阀、过梯自动卸力。
const Life=preload("res://raid/streetscape.gd")
const Metal=preload("res://art/below_deck.png")
const Gear=preload("res://art/shore_fittings.png")
const Hook=preload("res://art/pilot_hook.png")
const ThemeArt=preload("res://ui/theme.gd")
const INK:=Color("172125")
const COPPER:=Color("a48463")
const WORN:=Color("a5ac9f")
const PULL:=.68
var present:=false
var pressurized:=false
var side:=0
var amount:=Vector2.ZERO
var _x:=0
var _collar:=Vector2.ZERO
var _top:=0.
var _feed:=0
var _ring:=0.
var _toward:=0
var _hand:=0.

func clear() -> void:
	present=false
	pressurized=false
	side=0
	amount=Vector2.ZERO
	_ring=0.
	_toward=0
	_hand=0.

func bind(s,x:int,level:int,reset:bool) -> void:
	var t=s.harbor.trail
	var r:Dictionary=t.road
	if not Life.Chain.present(r.line,r.index):
		if present: clear()
		return
	present=true
	var site:Dictionary=Life.Yards.SITES[Life.Yards.find_site(r.line,r.index)]
	_feed=signi(Life.Chain.inlet(site)-int(site.watch))
	_x=x
	for row in Life.groups(s,r.index):
		if row.kind!="bell": continue
		var y:float=150.*(level-row.level)
		_collar=Vector2(row.x-x,y-116)
		_top=minf(0.,y)
		break
	pressurized=Life.steaming(t,r.index)
	var next:=Life.Chain.side(t,r.index)
	if reset or ThemeArt.reduced:
		_ring=0.
		amount=Vector2(float(next<0),float(next>0))
	elif next!=side and pressurized and s.level!=level and absf(s.feet.x-x)<=47.:
		# 走上踏棍后自动收梯，没有再响一次。
		_ring=PULL
		_toward=-next if next else -side
		var offset:float=s.feet.x-x
		_hand=clampf(offset-signf(offset)*12.-8.,-30.,25.)
	side=next

func advance(dt:float) -> void:
	if not present: return
	var target:=Vector2(float(side<0),float(side>0))
	if ThemeArt.reduced:
		amount=target
		_ring=0.
		return
	_ring=maxf(0.,_ring-dt)
	# 两侧共用一只换向阀。先收完旧侧，另一侧才会放下，换向时不出现两架半截梯。
	if amount.x>target.x or amount.y>target.y:
		var wind_up:float=maxf(amount.x,amount.y)/6.
		amount=amount.move_toward(Vector2.ZERO,dt*6.)
		dt=maxf(0.,dt-wind_up)
	amount=amount.move_toward(target,dt*3.8)

func swing(dir:int)->float:
	if ThemeArt.reduced or _ring<=0. or _toward!=dir: return 0.
	var t:=PULL-_ring
	return .32*dir*sin(t*34.)*exp(-3.7*t)*smoothstep(0.,.22,_ring)

# 手轮与铃架用同款铜表。指针方向和表圈上的旧漆都跟管道压力走。
static func gauge(c:Node2D,p:Vector2,on:bool) -> void:
	var frame:=Rect2(p-Vector2(16,17),Vector2(32,44))
	c.draw_texture_rect_region(Gear,Rect2(frame.position+Vector2(1,1),frame.size),Rect2(66,16,356,468),Color("08090be0"))
	c.draw_texture_rect_region(Gear,frame,Rect2(66,16,356,468),Color("c5c4ac"))
	var axis:=Vector2.from_angle(-.76 if on else -2.44)
	c.draw_arc(p,9.7,-1.,-.53,8,Color("667259"),1.55,true)
	c.draw_line(p-2.*axis,p+axis*9.,Color("61301b"),1.65,true)
	c.draw_circle(p,1.9,INK,true,-1.,true)
	c.draw_circle(p-.5*Vector2.ONE,.73,COPPER)

static func pipe(c:Node2D,p:Vector2,q:Vector2) -> void:
	var lit:=Vector2.UP if absf(q.x-p.x)>absf(q.y-p.y) else Vector2.LEFT
	c.draw_line(p,q,INK,5.2,true)
	c.draw_line(p,q,Color("795b42"),3.2,true)
	c.draw_line(p+lit,q+lit,Color("b7af8d"),.95,true)

static func socket(c:Node2D,center:Vector2,flat:=false) -> void:
	var half:=Vector2(4.6,3.) if not flat else Vector2(3.,4.6)
	c.draw_texture_rect_region(Metal,Rect2(center-half,half*2.),Rect2(224,145,80,57),Color("c1b696"))
	c.draw_line(center-half,center+Vector2(half.x,-half.y),Color("a89b81"),.75,true)

static func inlet(c:Node2D,dir:int,on:bool) -> void:
	var knee:=Vector2(dir*86.,-84)
	var heel:=Vector2(knee.x,-7)
	var sink:=Vector2(dir*170.,-7)
	pipe(c,Vector2(0,-84),knee)
	pipe(c,knee,heel)
	pipe(c,heel,sink)
	pipe(c,sink,sink+Vector2(0,9))
	for point in [heel,sink,knee+Vector2(0,24)]: socket(c,point)
	socket(c,Vector2(knee.x*.5,knee.y),true)
	gauge(c,knee+Vector2(0,-11),on)

static func bell(c:Node2D,foot:Vector2,bend:=0.,pull:=Vector2.ZERO)->void:
	var pivot:=foot+Vector2(8,-117)
	c.draw_set_transform(pivot,bend)
	c.draw_texture_rect_region(Gear,Rect2(-16,-2,32,44),Rect2(587,500,353,493),Color("ead4a9"))
	c.draw_set_transform(Vector2.ZERO)
	var tongue:=pivot+Vector2(0,39).rotated(bend)
	var ring:=foot+Vector2(8,-58)+pull
	c.draw_line(tongue,ring+Vector2(0,-5),Color("3c2f20"),2.4,true)
	c.draw_line(tongue+Vector2(-.45,0),ring+Vector2(-.45,-5),Color("bda989"),1.1,true)
	c.draw_arc(ring,6.,0.,TAU,24,INK,5.,true)
	c.draw_arc(ring,6.,0.,TAU,24,Color("bc5b39"),2.6,true)
	c.draw_arc(ring,6.,3.45,4.82,10,Color("e3dab8"),1.,true)

func draw(c:Node2D) -> void:
	if not present: return
	var p:=Vector2(_feed*96.,_collar.y+26.)
	var foot:=Vector2(p.x,_collar.y+108.)
	var sink:=foot+Vector2(_feed*92.,0.)
	pipe(c,p,Vector2(p.x,_collar.y))
	pipe(c,p,foot)
	pipe(c,foot,sink)
	pipe(c,sink,sink+Vector2(0,10.))
	for knot in [foot,sink,p+Vector2(0,30),p-Vector2(0,21)]: socket(c,knot)
	var body:=Vector2(p.x,_collar.y)
	c.draw_texture_rect_region(Metal,Rect2(body-Vector2(17,5),Vector2(34,10)),Rect2(165,141,220,81),WORN)
	gauge(c,p,pressurized)
	var phase:=PULL-_ring
	var drag:=smoothstep(0.,.12,phase)*(1.-smoothstep(.16,.34,phase))
	var sway:=swing(_toward)
	bell(c,_collar+Vector2(0,116),.52*sway,Vector2(_hand*drag-3.*sway,10.*drag))
	for dir:int in [-1,1]:
		var x:float=(Life.Chain.WEST if dir<0 else Life.Chain.EAST)-_x
		var reach:=amount.x if dir<0 else amount.y
		var peg:=Vector2(x,_top-9)
		var guide:=Vector2(x-dir*30.,_collar.y)
		# 上层导轮有立柱，下层导轮从梁下吊住，圆轴不会浮在半空。
		var joint:=Vector2(guide.x,_top)
		c.draw_line(joint,guide,INK,4.4,true)
		c.draw_line(joint-Vector2(1.2,0),guide-Vector2(1.2,0),Color("796b59"),1.15,true)
		c.draw_line(joint+Vector2(13*dir,0),joint.lerp(guide,.54),INK,2.6,true)
		socket(c,joint)
		var rising:=smoothstep(0.,1.,reach)
		var bow:=Vector2(0,2.1 if pressurized else 6.2)
		var cable:=PackedVector2Array([_collar,_collar.lerp(guide,.5)+bow*(1.-rising),guide,peg])
		c.draw_polyline(cable,INK,2.45,true)
		c.draw_polyline(cable,Color("baac91") if pressurized else Color("776853"),.84,true)
		_roller(c,guide,dir*rising*TAU)
		_weight(c,-x,-dir,rising)
		_ladder(c,peg,reach)

func _roller(c:Node2D,at:Vector2,turn:float)->void:
	c.draw_circle(at,6.4,INK,true,-1.,true)
	c.draw_arc(at,4.6,0.,TAU,24,COPPER,1.45,true)
	c.draw_circle(at,1.5,WORN,true,-1.,true)
	var spoke:=Vector2.from_angle(turn-.56)*4.3
	c.draw_line(at-spoke,at+spoke,Color("998870"),1.,true)

func _weight(c:Node2D,x:float,dir:int,rise:float)->void:
	var at:=Vector2(x+dir*34.,_top-5.)
	var height:=14.+36.5*(1.-rise)
	c.draw_line(Vector2(x,_top-5.),at,INK,5.,true)
	c.draw_line(Vector2(x,_top-7.),at-Vector2(0,2),Color("928b77"),1.,true)
	for dx in [-2.3,2.3]:
		c.draw_line(at+Vector2(dx,0),at+Vector2(dx,height+2.),INK,1.9,true)
		c.draw_line(at+Vector2(dx-.4,0),at+Vector2(dx-.4,height+2.),Color("b7ad94"),.86,true)
	socket(c,at)
	c.draw_texture_rect_region(Hook,Rect2(at+Vector2(-7,height),Vector2(14,26)),Rect2(166,0,680,1504),Color("b7ad94"))

func _ladder(c:Node2D,peg:Vector2,u:float) -> void:
	var height:=12.+146.*smoothstep(0.,1.,u)
	var tint:=Color("a4a698") if u>.01 else Color("74796b")
	for dir:int in [-1,1]:
		var p:=peg+Vector2(dir*18.,1.)
		c.draw_line(p,p+Vector2(0,height),INK,5.)
		c.draw_line(p,p+Vector2(0,height),COPPER,2.)
	for i in 10:
		var y:=peg.y+height-i*15.8
		if y<peg.y+4.: break
		var step:=Vector2(peg.x-20,y-4.)
		c.draw_texture_rect_region(Metal,Rect2(step,Vector2(40,6)),Rect2(381,247,304,33),tint)
		c.draw_line(step+Vector2(3,1),step+Vector2(36,1),WORN,1.25,true)
	c.draw_texture_rect_region(Metal,Rect2(peg-Vector2(26,5),Vector2(52,17)),Rect2(356,223,284,77),tint)
	for x in [-17.,17.]:
		c.draw_circle(peg+Vector2(x,2.),2.1,COPPER)
