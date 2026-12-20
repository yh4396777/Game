extends RefCounted
## The apartment roof shares its horizon, clock, wind field and rain history
## with the street. The parapet, access hatch and pipes live in walking space.
const Rail=preload("res://art/gangway.png")
const Sheet=preload("res://art/inside.png")
const Art=preload("res://ui/icons.gd")
const Props=preload("res://world/hall_props.gd")
const Work=preload("res://world/station_action.gd")
const Catalog=preload("res://shop/facility_catalog.gd")
const METAL=Rect2(716,137,365,407)
const DECK=Rect2(192,595,1271,273)
const DARK=Color("151b1e")

static func targets(s) -> Array:
	var f=s.facilities
	var id:String=f.roof_device()
	var name:String="引水台 · 安装设备" if id=="" else f.units[id].name+" · "+f.state(id,s)
	return [[158,579,"沿外梯回店","hall/exit"],[Catalog.GUTTER_X,485,"集雨槽 · "+f.state("intake",s),"roof:intake"],[Catalog.PAD_X,515,name,"roof:"+id]]

static func use(h,tag:String) -> void:
	var f=h.s.facilities
	var id:=tag.get_slice(":",1)
	if id=="" and f.roof_station==2: h.get_parent().show_page("facilities","roof")
	elif f.near(h.s,id): h.get_parent().show_page("facilities","use:"+id)

static func _pipe(c:Node2D,points:PackedVector2Array,width:float,dim:Color) -> void:
	c.draw_polyline(points,Color("0e1316"),width+4,true)
	c.draw_polyline(points,Color("504941")*dim,width,true)
	var uv:=PackedVector2Array([Vector2(106,113),Vector2(279,113),Vector2(279,127),Vector2(106,127)])
	for i in uv.size(): uv[i]/=Rail.get_size()
	for i in range(1,points.size()):
		var a:=points[i-1]
		var b:=points[i]
		var normal:=(b-a).normalized().orthogonal()*width*.56
		if normal.y<0 or normal.x<0: normal= -normal
		var count:=maxi(1,ceili(a.distance_to(b)/(width*18)))
		for n in count:
			var start:=a.lerp(b,float(n)/count)
			var end:=a.lerp(b,float(n+1)/count)
			var corners:=PackedVector2Array([start-normal,end-normal,end+normal,start+normal])
			c.draw_colored_polygon(corners,Color("cec3b4")*dim,uv,Rail)
			if n>0: c.draw_line(start-normal*1.25,start+normal*1.25,DARK,width*.42,true)
		if i<points.size()-1:
			c.draw_circle(b,width*.72,DARK,true,-1.,true)
			c.draw_arc(b,width*.51,-2.8,-.57,9,Color("84796e")*dim,1.7,true)

static func _steel(c:Node2D,rect:Rect2,colour:Color) -> void:
	c.draw_texture_rect_region(Sheet,rect,METAL,colour)
	c.draw_rect(rect,DARK,false,2.5)
	c.draw_line(rect.position,Vector2(rect.end.x,rect.position.y),colour*Color("8b8881"),2.,true)
	for x in [rect.position.x+8,rect.end.x-9]:
		for y in [rect.position.y+8,rect.end.y-10]:
			c.draw_circle(Vector2(x,y),3,DARK)
			c.draw_circle(Vector2(x,y-1.),1.8,colour*Color("8b8981"))

static func _item(c:Node2D,kind:String,rect:Rect2,dim:Color,flip:=false) -> void:
	var src:Rect2=Art.CROPS[kind]
	var size:=src.size*minf(rect.size.x/src.size.x,rect.size.y/src.size.y)
	var at:=rect.get_center()-size*.5
	if flip:
		at.x+=size.x
		size.x*=-1.
	c.draw_texture_rect_region(Art.ATLAS,Rect2(at,size),src,dim)

static func _hatch(c:Node2D,dim:Color) -> void:
	c.draw_texture_rect_region(Sheet,Rect2(-75,331,288,347),Rect2(985,92,516,475),dim)
	c.draw_texture_rect_region(Rail,Rect2(-98,310,337,27),Rect2(35,295,530,53),dim)
	c.draw_rect(Rect2(48,376,139,302),Color("0e151a"))
	c.draw_rect(Rect2(47,374,140,305),Color("584d3e")*dim,false,5.)
	for y in range(402,674,51):
		c.draw_texture_rect_region(Rail,Rect2(67,y,106,9),Rect2(61,200,222,13),dim)
	for x in [66,171]:
		_pipe(c,PackedVector2Array([Vector2(x,387),Vector2(x,678)]),6.,dim)
	c.draw_rect(Rect2(48,373,142,30),Color("0d1217a9"))
	c.draw_texture_rect_region(Rail,Rect2(-25,673,245,19),Rect2(46,294,511,42),dim)

static func _catchment(c:Node2D,h,dim:Color,air) -> void:
	var b:Dictionary=h.s.facilities.units.intake.batch
	var active:bool=h.s.facilities.state("intake",h.s) in ["生产中","集雨中"]
	var ready:bool=not b.is_empty() and b.left==0
	var work=h.get_parent().work_action
	if work.active and work.bench=="intake" and work.clip.t<.65: active=false
	_pipe(c,PackedVector2Array([Vector2(175,341),Vector2(446,362),Vector2(458,370),Vector2(458,483)]),19.,dim)
	# An open flared trough feeds the round cistern below it.
	c.draw_colored_polygon(PackedVector2Array([Vector2(270,312),Vector2(491,331),Vector2(474,360),Vector2(268,343)]),Color("313032")*dim)
	c.draw_line(Vector2(270,312),Vector2(491,331),Color("948875")*dim,4,true)
	for i in [284,416,466]:
		var y:float=315+(i-270)*.085
		c.draw_line(Vector2(i,y),Vector2(i-3,y+32),DARK,8,true)
		c.draw_line(Vector2(i,y),Vector2(i-3,y+32),Color("847764")*dim,3,true)
	for x in [399,581]: _steel(c,Rect2(x,577,23,108),dim)
	c.draw_texture_rect_region(Sheet,Rect2(379,409,242,226),METAL,dim*Color("c6d5d3"))
	for i in 36:
		var k:=absf((i-17.5)/17.5)
		c.draw_rect(Rect2(379+i*6.72,409,7.,226),Color("030c10",.52*k*k))
	for y in [406,448,590,630]:
		c.draw_texture_rect_region(Rail,Rect2(374,y,252,14),Rect2(310,109,192,18),dim)
		c.draw_line(Vector2(375,y+14),Vector2(624,y+14),Color("1015169f"),4)
	var fill:=0.0
	if ready: fill=clampf(b.ml/float(Catalog.recipe("catch",h.s.facilities.units.intake.tier).out.rainwater*1000),0.,1.)
	elif active: fill=clampf(air.intensity*.65,.05,.78)
	c.draw_rect(Rect2(445,477,17,92),DARK)
	c.draw_rect(Rect2(450,482,7,82),Color("5b6566")*dim)
	c.draw_rect(Rect2(450,564-82*fill,7,82*fill),Color("acd5d7"))
	_pipe(c,PackedVector2Array([Vector2(500,619),Vector2(500,659),Vector2(1124,659),Vector2(1137,646),Vector2(1137,541)]),12.,dim)
	_pipe(c,PackedVector2Array([Vector2(551,522),Vector2(647,522),Vector2(647,554)]),14.,dim)
	Props.control(c,Work.ROOF_INLET,"valve",435./2.04*h.actor.UNIT,active,h.actor.station)
	Props.pilot(c,Vector2(490,441),ready,h.idle_motion,h.glint)
	if active and air.intensity>.1 and h.s.weather_name() in ["雨天","暴雨"]:
		var drop:=fposmod(h.idle_motion*92.,38.)
		c.draw_line(Vector2(647,554+drop),Vector2(647,563+drop),Color("cde5e5ac"),2,true)
	if ready:
		for n in mini(8,int(b.ml/500.)):
			_item(c,"raw",Rect2(620+n*32,646,35,41),dim)

static func _waterworks(c:Node2D,h,dim:Color) -> void:
	var f=h.s.facilities
	var id:String=f.roof_device()
	for x in [1122,1349]: _steel(c,Rect2(x,576,23,115),dim)
	c.draw_texture_rect_region(Rail,Rect2(1087,557,310,35),Rect2(154,281,522,72),dim)
	_pipe(c,PackedVector2Array([Vector2(1315,604),Vector2(1410,604),Vector2(1429,623),Vector2(1429,699)]),12.,dim)
	if id=="":
		# The hose is wound on the empty mounting clamp until a machine is fitted.
		for i in 4:
			c.draw_ellipse(Vector2(1266,554.-i*6.),66,6,DARK,true,-1.,true)
			c.draw_ellipse(Vector2(1266,554.-i*6.),65,5,Color("534e3d")*dim,false,2.,true)
		_pipe(c,PackedVector2Array([Vector2(1223,537),Vector2(1158,537),Vector2(1149,545),Vector2(1149,559)]),9.,dim)
		return
	var u:Dictionary=f.units[id]
	var b:Dictionary=u.batch
	var ready:bool=b and not b.left
	_item(c,"waterworks",Rect2(1127,348,231,220),dim,u.mirror)
	var work=h.get_parent().work_action
	var opened:bool=f.state(id,h.s) in ["生产中","集雨中"] and not (work.active and work.bench==id and work.clip.t<.65)
	_pipe(c,PackedVector2Array([Vector2(1340,605),Vector2(1340,513),Vector2(1310,513)]),9.,dim)
	Props.control(c,Work.ROOF_TAP,"valve",435./2.04*h.actor.UNIT,opened,h.actor.station)
	if u.plan=="rain":
		_pipe(c,PackedVector2Array([Vector2(1178,381),Vector2(1178,302),Vector2(1382,287)]),14.,dim)
	elif u.plan=="strain":
		for x in [1193,1221,1249]:
			c.draw_rect(Rect2(x,421,25,75),Color("aea083")*dim)
			c.draw_rect(Rect2(x,421,25,12),DARK)
	if u.tier>=2: _steel(c,Rect2(1200,514,88,36),dim)
	if u.tier>=3: c.draw_rect(Rect2(1209,522,48,20),Color("638284")*dim)
	Props.pilot(c,Vector2(1274,535),ready,h.idle_motion,h.glint)
	if ready:
		var bottles:=int(b.ml/500.) if b.has("ml") else (2 if u.tier==1 else 4)
		for i in bottles:
			_item(c,"water",Rect2(1153+i*minf(37.,236./bottles),613,32,72),dim)
	elif opened:
		c.draw_line(Vector2(1343,407),Vector2(1343,417+fposmod(h.idle_motion*68,21)),Color("bfdae5b5"),1.7,true)

static func back(c:Node2D,h,air) -> void:
	var dim:Color=h.tint
	var dark:=smoothstep(15.,20.,air.hour)
	var drift:float=h.idle_motion*air.wind
	# The service wires are on the next roof. Slack and wind vary per span.
	c.draw_set_transform(Vector2(h.pan*.58,0))
	for x in [318,1448]:
		_pipe(c,PackedVector2Array([Vector2(x,182),Vector2(x,664)]),9.,dim)
		c.draw_line(Vector2(x-40,208),Vector2(x+34,208),DARK,7,true)
	for j in 3:
		var points:=PackedVector2Array()
		for k in 49:
			var a:=k/48.
			points.append(Vector2(318+1130*a,190+j*16+sin(PI*a)*(77+j*19+3*sin(drift*.9+j))))
		c.draw_polyline(points,Color("171c1e"),1.7,true)
	c.draw_texture_rect_region(Rail,Rect2(-158,438,1924,319),Rect2(28,80,1478,282),dim*Color("979e9c"))
	c.draw_set_transform(Vector2(h.pan,0))
	var floor_tint:=dim*Color("847e76").lerp(Color("536475"),air.wetness)
	c.draw_texture_rect_region(Sheet,Rect2(-130,652,1860,239),DECK,floor_tint)
	c.draw_texture_rect_region(Rail,Rect2(-130,838,1860,68),Rect2(25,289,1482,71),dim)
	for x in [112,506,1249]:
		c.draw_texture_rect(h.glint,Rect2(x-260,654,512,78),false,Color("05080a",.85))
	for n in [-1,0,1,2,3]:
		var x:int=120+n*473
		c.draw_line(Vector2(x,652),Vector2(x+(x-810)*.17,839),Color("0e151997"),2,true)
	_hatch(c,dim)
	_catchment(c,h,dim,air)
	_waterworks(c,h,dim)
	for x in [210,1464]:
		var y:=269 if x<300 else 319
		if x>300: _pipe(c,PackedVector2Array([Vector2(1520,682),Vector2(1520,302),Vector2(1464,302),Vector2(1464,320)]),8.,dim)
		else: _pipe(c,PackedVector2Array([Vector2(166,317),Vector2(166,246),Vector2(210,246),Vector2(210,268)]),8.,dim)
		c.draw_circle(Vector2(x,y+6),10,Color("d1bc96").lerp(Color("fff1cd"),dark),true,-1.,true)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x-27,y+6),Vector2(x-11,y-7),
			Vector2(x+10,y-7),Vector2(x+27,y+6)]),DARK)
		c.draw_line(Vector2(x-26,y+6),Vector2(x+26,y+6),Color("655849")*dim,3.5,true)
		c.draw_line(Vector2(x-23,y+8),Vector2(x+23,y+8),Color("cfac79")*dim,1.6,true)
		c.draw_texture_rect(h.glint,Rect2(x-122,y-89,244,216),false,Color("ffc580",.15+.37*dark))
		c.draw_texture_rect(h.glint,Rect2(x-224,576,448,202),false,Color("eaa465",.12+.19*dark))
	if air.wetness>.04:
		c.draw_set_transform(Vector2(h.pan,724),0,Vector2(1.,-1.))
		c.draw_texture_rect_region(h.view.get_texture(),Rect2(h.place-147,-103,295,105),Rect2(0,855,808,277),Color("82a2ae",.25*air.wetness))
		c.draw_set_transform(Vector2(h.pan,0))
		for n in 64:
			var p:=Vector2(fposmod(371.17*n,1820.)-110,687+fposmod(n*37.64,139))
			c.draw_line(p,p+Vector2(17+n%31,-.4),Color("c3d5df",air.wetness*(.065+.061*sin(n*51.1))),.8,true)
	if h.s.lit() and h.actor.emitter().visible:
		var lamp:Vector2=h._project(h.actor.emitter_tip())
		c.draw_texture_rect(h.glint,Rect2(lamp+Vector2(h.facing*172-227,-102),Vector2(454,243)),false,Color("c9dcec",.31))

static func front(c:Node2D,h,air) -> void:
	# A short return rail at the access hatch crosses the near edge of the shot.
	c.draw_set_transform(Vector2(h.pan*1.24,0))
	c.draw_texture_rect_region(Rail,Rect2(-450,568,721,283),Rect2(827,88,694,269),Color("47525c"))
	c.draw_texture_rect_region(Rail,Rect2(1455,571,708,283),Rect2(26,88,684,269),Color("485359"))
	c.draw_set_transform(Vector2.ZERO)
	if air.intensity<.03: return
	var rain:=PackedVector2Array()
	for n in range(roundi(625*air.intensity)):
		var speed:=566+n%7*84
		var x:=fposmod(n*349.41+air.drift*speed+h.pan*.76,1740.)-70.
		var y:=fposmod(n*n*31.13+h.idle_motion*speed,852.)
		var at:=Vector2(x,y)
		rain.append(at)
		rain.append(at+Vector2(air.wind,1.)*(8+n%14))
	c.draw_multiline(rain,Color("cedae7",.11+.11*air.intensity),.85,true)
