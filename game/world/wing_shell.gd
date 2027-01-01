extends RefCounted
## 建筑剖面。按房间用途决定墙面分带、通高、窗外标高与挑台，最后才铺可行走的前沿。
const Hall = preload("res://art/galleries.png")
const Mark = preload("res://world/waymarks.gd")
const Depth=preload("res://world/harbor_depth.gd")
const Clinic=preload("res://art/west_lane/west_clinic.png")
const Services=preload("res://art/west_lane/port_services.png")
const Wall = preload("res://art/cutaways.png")
const Hull = preload("res://art/below_deck.png")
const Bed = preload("res://art/room.png")
const Mill = preload("res://art/mill.png")
const Garden = preload("res://art/garden.png")
const Kettle = preload("res://art/brew.png")
const Harbor = preload("res://art/port.png")
const Hills = preload("res://art/far.png")
const Inside = preload("res://art/inside.png")
const Grill = preload("res://art/gangway.png")
const DARK := Color("080f15")
const STEEL := Color("253338")
const BRASS := Color("a77a4a")
const SEA := Color("6691ad")

# 每条墙带的画幅按门高选取。宽房在两侧补柱间，保留中央窗格与人物的比例。
const WALLS := {
	"villa":[Wall,2,"a5a1aa"], "dorm":[Wall,1,"8094a4"], "mill":[Wall,0,"839693"],
	"sewer":[Hull,2,"658b86"], "tower":[Hull,1,"7397a6"], "salon":[Hall,3,"c19e8d"],
	"villa_link":[Hall,3,"888392"], "villa_watch":[Hall,3,"c6a497"], "villa_listen":[Wall,1,"8f798d"],
	"villa_gallery":[Hall,2,"978b83"], "villa_evidence":[Wall,0,"ab9c8a"], "villa_verdict":[Hall,3,"9e817b"],
	"dorm_cellar":[Hull,3,"897860"], "dorm_entry":[Wall,2,"a59c89"], "dorm_verdict":[Wall,3,"9d8974"],
	"dorm_listen":[Hull,2,"7a8580"], "dorm_link":[Hull,0,"6799a1"], "dorm_evidence":[Hull,1,"72939a"],
	"mill_store":[Wall,3,"a58b72"], "mill_cellar":[Hull,2,"727976"], "mill_listen":[Hull,0,"879386"],
	"mill_watch":[Hall,0,"8e999c"], "mill_quench":[Hull,1,"738d89"], "mill_evidence":[Wall,3,"967564"],
	"mill_link":[Hall,0,"5d8898"], "mill_entry":[Wall,1,"a49a80"], "mill_slag":[Wall,3,"9b8069"],
	"mill_secret":[Hull,3,"6c786e"], "sewer_watch":[Hull,0,"709789"], "sewer_cellar":[Hull,3,"536867"],
	"sewer_verdict":[Hull,1,"5f7f79"], "sewer_sump":[Hall,1,"456a71"], "sewer_gallery":[Hull,0,"65897c"],
	"sewer_link":[Hull,1,"5e8586"], "sewer_secret":[Hull,0,"4f7480"], "sewer_store":[Hall,2,"66978f"],
	"sewer_hall":[Hall,1,"678e91"], "salon_cellar":[Hull,1,"7896b2"], "salon_entry":[Wall,2,"bc9988"],
	"salon_verdict":[Wall,1,"a88369"], "salon_watch":[Wall,1,"bf9176"], "salon_evidence":[Wall,0,"a6a6a9"],
	"salon_link":[Hall,0,"9e8495"], "salon_listen":[Wall,2,"937783"], "salon_stage":[Hall,3,"835860"],
	"tower_link":[Hull,0,"617f95"], "tower_cellar":[Hull,2,"5d7f8d"], "tower_weights":[Hull,3,"597581"],
	"tower_store":[Hall,2,"6f8799"], "tower_listen":[Hull,1,"678493"], "tower_evidence":[Hull,0,"668494"]
}
const OPEN_AIR := ["dorm_roof","sewer_roof","tower_watch","tower_roof","tower_gallery","tower_secret","tower_verdict","mill_roof"]

static func bounds(row:Dictionary) -> Vector2:
	return Vector2(row.left-58,row.right+58)

static func ceiling(row:Dictionary,high:float) -> float:
	match row.id:
		"villa_hall","villa_store","salon_stage","mill_hall","sewer_hall": return high-246.
		"tower_weights","tower_gallery","tower_roof","salon_gallery","mill_press": return high-227.
		"dorm_store","dorm_secret","salon_cellar","sewer_link","tower_link": return high-158.
	return high-(203. if row.role in ["hall","entry","watch"] else 181.)

static func draw(t,span:Vector2,high:float,top:float) -> void:
	var row:Dictionary=t._row
	var y:float=t._floor
	var c:Node2D=t._scene
	var x0:=span.x
	var x1:=span.y
	var room:=Rect2(x0,top,x1-x0,y-top)
	var depth:=Color("5c727d") if row.wing in ["tower","sewer","mill"] else Color("70605a")
	var tower:bool=row.wing=="tower" and int(row.get("floor",1))>0
	if tower or row.id in OPEN_AIR:
		# 塔外与窗格内透出的海平面使用同一层。只让真正的楼筒延伸到脚下。
		c.draw_rect(Rect2(x0-6,y,x1-x0+12,810),DARK)
		if tower:
			c.draw_texture_rect_region(Hull,Rect2(x0,top-448,x1-x0,448),Rect2(88,269,1357,493),Color("394959"))
			Mark.feather(c,Hull,Rect2(x0,y+58,x1-x0,347),Rect2(48,51,1401,676),Color("3b4759"),0.,0.,.19,.49)
	else:
		c.draw_rect(Rect2(-700,-650,3450,2530),DARK)
	if row.id!="dorm_roof":
		# 居民楼上层是相邻房间，只有厂房与塔身才有梁架和管道。
		if row.wing in ["dorm","villa","salon"]:
			Mark.feather(c,Wall,Rect2(x0-67,top-168,x1-x0+134,168),Rect2(4,518,1524,240),Color("464959"),.08,.08,.79)
		else:
			Mark.feather(c,Mill,Rect2(x0-61,top-198,x1-x0+122,198),Rect2(1,0,1665,267),depth.darkened(.47),.13,.13,.76)
	Mark.feather(c,Bed if row.wing in ["villa","dorm","salon"] else Mill,
		Rect2(x0,y,x1-x0,165),Rect2(0,714,1670,214),depth,.08,.08,0.,.62)
	if row.id in OPEN_AIR:
		_sky(t,room)
	elif row.id=="dorm_clinic":
		# 窗下是处理间，楼上是留观病床。空墙对准楼梯门，床架、帘与药柜留在右侧。
		c.draw_texture_rect_region(Clinic,Rect2(x0,top,x1-x0,high-top),Rect2(2,1,2168,357),Color("c1ccd3"))
		c.draw_texture_rect_region(Clinic,Rect2(x0,high,x1-x0,y-high),Rect2(2,367,2168,355),Color("a6bac6"))
		Mark.shaft(c,Vector2(x0+121,top+47),Vector2(x0+315,high),66,117,Color("9cc7f126"))
		Mark._glow(c,Vector2(x0+room.size.x*.866,top+37),Vector2(127,128),Color("f7bb6851"))
		Mark._glow(c,Vector2(x0+room.size.x*.4,y-15),Vector2(235,37),Color("7fbde539"))
	elif row.id in ["dorm_evidence","salon_cellar"] and high<y:
		# 浴室上层是淋浴排间，冰库上层是冷藏室，下面保留供水和压缩设备。
		var bath:bool=row.id=="dorm_evidence"
		var panel:=Rect2(2,1,2168,355) if bath else Rect2(2,375,2168,346)
		c.draw_texture_rect_region(Services,Rect2(x0,top,x1-x0,high-top),panel,
			Color("a5bebe") if bath else Color("a3bcd3"))
		_wall(c,row,Rect2(x0,high,x1-x0,y-high))
		Mark._glow(c,Vector2(x0+room.size.x*(.86 if bath else .08),top+49),Vector2(151,128),Color("efb3764a"))
		if not bath: Mark._glow(c,Vector2(x1-117,high-12),Vector2(205,61),Color("b1dafa43"))
	elif high<y and row.id not in ["villa_hall","villa_store","salon_hall","mill_hall","mill_watch","sewer_hall","salon_gallery"]:
		var upper:=Rect2(x0,top,x1-x0,high-top)
		var material:Array=WALLS[row.wing]
		match row.id:
			"villa_cellar","salon_store","dorm_cellar": material=[Hull,3,"766d65"]
			"villa_gallery","salon_evidence": material=[Hall,2,"98a3ac"]
			"dorm_store","dorm_gallery": material=[Wall,2,"a7a1a4"]
			"tower_weights","tower_link","dorm_listen": material=[Hull,0,"768795"]
			"salon_stage","salon_listen": material=[Hall,3,"996558"]
		_band(c,upper,material[0],material[1],Color(material[2]).darkened(.18))
		_wall(c,row,Rect2(x0,high,x1-x0,y-high))
	else:
		_wall(c,row,room)
	match row.wing:
		"tower": _tower(c,room,row.id)
		"mill": _truss(c,room,row.id)
		"sewer": _waterway(c,room,row.id)
		"villa":
			if row.id in ["villa_hall","villa_store","villa_roof"]: _glass(c,room,row.id)
		"salon":
			if row.id in ["salon_stage","salon_roof","salon_gallery","salon_hall","salon_secret"]: _velvet(c,room,row.id)
	Depth.reveal(c,room,high,row.wing in ["sewer","mill","tower"],row.id=="dorm_roof",tower)
	if high<y: Depth.sill(c,x0,high+10,x1-x0,DARK)
	for side in [x0,x1]:
		var edge:float=side+(108. if side==x0 else -108.)
		if row.id!="dorm_roof":
			c.draw_polygon(PackedVector2Array([Vector2(side,y),Vector2(side,top),Vector2(edge,top),Vector2(edge,y)]),
				PackedColorArray([Color(DARK,.91),Color(DARK,.84),Color(DARK,0.),Color(DARK,0.)]))
		pillar(c,side,top,y+17)
	if row.id!="dorm_roof":
		c.draw_texture_rect_region(Mill,Rect2(x0-12,top-14,x1-x0+24,20),Rect2(25,4,1600,27),Color("859098"))
	if high<y: t._balcony(x0,x1,high)

static func pillar(c:Node2D,x:float,a:float,b:float) -> void:
	c.draw_texture_rect_region(Hull,Rect2(x-10,a,20,b-a),Rect2(952,262,40,244),Color("7d898a"))
	c.draw_line(Vector2(x-10,a),Vector2(x-10,b),DARK,3.)
	c.draw_line(Vector2(x+8,a),Vector2(x+8,b),Color("9eabaf55"),1.)

static func _wall(c:Node2D,row:Dictionary,r:Rect2) -> void:
	match row.id:
		"villa_store":
			c.draw_texture_rect_region(Garden,r,Rect2(14,1,1644,707),Color("a3b7b0"))
		"villa_hall":
			_band(c,r,Hall,3,Color("988675"))
			var x:=r.get_center().x-164.
			c.draw_texture_rect_region(Hills,Rect2(x,r.position.y,328,r.size.y),Rect2(127,18,757,901),Color("718ea1"))
			for i in range(1,6):
				c.draw_line(Vector2(x+55*i,r.position.y),Vector2(x+55*i,r.end.y),STEEL,4.)
			for i in [41.,77.,116.]:
				c.draw_line(Vector2(x,r.end.y-i),Vector2(x+328,r.end.y-i),STEEL,4.)
		"villa_cellar","salon_store","tower_hall":
			var start:=Vector2(41,23) if row.id=="villa_cellar" else Vector2(410,153)
			c.draw_texture_rect_region(Kettle,r,Rect2(start,Vector2(1654,708)-start),Color("968275") if row.wing!="tower" else Color("738d96"))
		"dorm_gallery","dorm_store","villa_roof","dorm_secret":
			c.draw_texture_rect_region(Bed,r,Rect2(32,130,1528,582),Color("98a8a6"))
		"mill_hall","mill_gallery","mill_press","mill_verdict":
			var start:=0. if row.id=="mill_hall" else (366. if row.id=="mill_gallery" else 169.)
			c.draw_texture_rect_region(Mill,r,Rect2(start,30,1670.-start,683),Color("879898"))
		"villa_secret","salon_secret":
			c.draw_texture_rect_region(Inside,r,Rect2(37,48,1596,562),Color("b6534c") if row.wing=="villa" else Color("9790b1"))
		_:
			var material:Array=WALLS.get(row.id,WALLS[row.wing])
			_band(c,r,material[0],material[1],Color(material[2]))

static func _band(c:Node2D,r:Rect2,art:Texture2D,index:int,tint:Color) -> void:
	var atlas:=Rect2(3,index*256+5,1528,242)
	var width:=minf(r.size.x,r.size.y*6.3)
	var inset:=(r.size.x-width)*.5
	var trim:=maxf(0.,(1528.-width/r.size.y*242.)*.5)
	c.draw_texture_rect_region(art,Rect2(r.position.x+inset,r.position.y,width,r.size.y),
		Rect2(3+trim,atlas.position.y,1528.-2.*trim,242),tint)
	if inset<.5: return
	for side in [0,1]:
		var x:=r.position.x if side==0 else r.end.x-inset
		var sample:=inset/width*1528.
		c.draw_texture_rect_region(art,Rect2(x,r.position.y,inset,r.size.y),
			Rect2(1528.-sample if side==0 else 3.,atlas.position.y,sample,242),tint.darkened(.19))
		pillar(c,x+inset if side==0 else x,r.position.y,r.end.y)

static func _sky(t,r:Rect2) -> void:
	var c:Node2D=t._scene
	var row:Dictionary=t._row
	var coast:bool=row.wing=="tower"
	if row.id=="dorm_roof":
		c.draw_texture_rect_region(Grill,Rect2(r.position.x,r.end.y-44,r.size.x,46),Rect2(12,106,1510,236),Color("9babb7"))
		return
	c.draw_rect(r,Color(SEA if coast else t.scheme.ambient,.115))
	var pitch:=96. if coast else 168.
	var n:=maxi(2,roundi(r.size.x/pitch))
	for i in range(1,n):
		var x:=r.position.x+r.size.x*i/n
		var p:=Vector2(x,r.position.y)
		c.draw_line(p,Vector2(x,r.end.y),DARK,7.)
		c.draw_line(p+Vector2.RIGHT*3.,Vector2(x+3.,r.end.y),Color("99b5c271"),1.1)
		Mark.shaft(c,p+Vector2(11.,0.),p+Vector2(28.,r.size.y),10.,31.,Color("d6ecff14"))
	for y in [r.position.y+39.,r.end.y-48.]:
		c.draw_line(Vector2(r.position.x,y),Vector2(r.end.x,y),DARK,5.)
		c.draw_line(Vector2(r.position.x,y-2.),Vector2(r.end.x,y-2.),Color("8d9c95"),1.)
	c.draw_texture_rect_region(Hull,Rect2(r.position.x,r.end.y-35,r.size.x,35),Rect2(25,398,1494,105),Color("5c7581"))

static func _tower(c:Node2D,r:Rect2,id:String) -> void:
	var mid:=r.get_center().x
	for end in [r.position.x,r.end.x]:
		var d:=1. if end<mid else -1.
		var lip:float=end+d*21.
		c.draw_texture_rect_region(Hull,Rect2(minf(end,lip),r.position.y-194,21,r.size.y+343),
			Rect2(943,271,49,223),Color("516578"))
		c.draw_line(Vector2(lip,r.position.y-193),Vector2(lip,r.end.y+119),DARK,4.)
		for j in 4:
			c.draw_rect(Rect2(minf(end,lip)-9,r.position.y-118+j*116,39,7),DARK)
			c.draw_rect(Rect2(minf(end,lip)-9,r.position.y-118+j*116,39,1),Color("52717c"))
	# 镜室的铜制圆箍沿两侧向后收，和窗格公用铆点。
	for band in [r.position.y+6.,r.end.y-21.]:
		var last:=Vector2(r.position.x,band)
		for i in range(1,29):
			var pct:=i/28.
			var at:=Vector2(r.position.x+r.size.x*pct,band+sin(pct*PI)*11.)
			c.draw_line(last,at,DARK,10.,true)
			c.draw_line(last-Vector2(0,3),at-Vector2(0,3),BRASS,1.1,true)
			if i%2: c.draw_circle(at,1.2,Color("b9a388"),true,-1.,true)
			last=at
	if id not in ["tower_link","tower_weights","tower_listen"]: return
	var n:=9 if id=="tower_link" else 4
	for i in n:
		var x:=mid-136.+i*19.
		c.draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),DARK,6.)
		c.draw_line(Vector2(x-2,r.position.y),Vector2(x-2,r.end.y),Color("778587"),1.)
		if id=="tower_weights":
			var y:=r.end.y-18.-i*29.
			c.draw_texture_rect_region(Hull,Rect2(x-8,y-72,16,72),Rect2(965,268,23,226),Color("9b7969"))
			for dy in [-68,-5]: c.draw_rect(Rect2(x-10,y+dy,20,5),STEEL)

static func _truss(c:Node2D,r:Rect2,id:String) -> void:
	if id in ["mill_entry","mill_cellar","mill_evidence","mill_verdict","mill_secret"]: return
	var a:=r.position+Vector2(0,4)
	var b:=r.end
	var depth:=32. if id=="mill_roof" else 23.
	Mark.Hoist.runway(c,a.x,a.y,r.size.x,depth)
	if id in ["mill_hall","mill_press","mill_watch","mill_quench","mill_slag"]:
		var z:=b.y-53.
		# 同层跨段使用相同机床中心线、托辊间距与工字梁高度。
		c.draw_rect(Rect2(a.x,z,r.size.x,21),DARK)
		for k in range(0,roundi(r.size.x)-20,26):
			var p:=Vector2(a.x+k+12,z+10)
			c.draw_circle(p,9.,Color("485253"),true,-1.,true)
			c.draw_arc(p,8.,-3.1,-.2,16,Color("9fa79b"),1.3,true)
			c.draw_circle(p,4.,STEEL,true,-1.,true)
			if k%4==0: c.draw_line(p+Vector2(0,10),Vector2(p.x,b.y),STEEL,7.)
		for offset in [0,20]:
			c.draw_line(Vector2(a.x,z+offset),Vector2(b.x,z+offset),STEEL,4.)
			c.draw_line(Vector2(a.x,z+offset-2),Vector2(b.x,z+offset-2),Color("928973"),1.2)

static func _waterway(c:Node2D,r:Rect2,id:String) -> void:
	if id=="sewer_roof": return
	var y:=r.end.y
	var x0:=r.position.x
	Mark.feather(c,Hills,Rect2(x0,y+8.,r.size.x,139),Rect2(17,718,1619,201),Color("437e7e"),.09,.09,0.,.72)
	c.draw_texture_rect_region(Grill,Rect2(x0,y-3,r.size.x,18),Rect2(14,299,1501,79),Color("89a8aa"))
	if id in ["sewer_verdict","sewer_evidence","sewer_store","sewer_listen"]: return
	var rail:=r.position.y+24.
	c.draw_line(Vector2(x0,rail),Vector2(r.end.x,rail),DARK,12.)
	c.draw_line(Vector2(x0,rail-3),Vector2(r.end.x,rail-3),Color("6d8480"),2.)
	var center:=Vector2(815 if id=="sewer_entry" else 792,y-48)
	var radius:=float({"sewer_hall":101,"sewer_sump":105,"sewer_entry":67,"sewer_cellar":72}.get(id,79))
	if id in ["sewer_gallery","sewer_link","sewer_secret"]: return
	var arch:=PackedVector2Array([Vector2(center.x-radius,y-2)])
	for i in 43:
		arch.append(center+Vector2.from_angle(PI+i*PI/42.)*radius)
	arch.append(Vector2(center.x+radius,y-2))
	c.draw_colored_polygon(arch,DARK)
	# 拱顶止于地坪，沿深处连续退进，潮面只留窄反光。
	for i in 4:
		var pivot:=center+Vector2(0,7.*i)
		var width:=radius*(1.-.13*i)
		var shade:=Color("34494a").darkened(.22*i)
		c.draw_arc(pivot,width,PI,TAU,42,shade,2.5,true)
		for side in [-1.,1.]:
			var x:float=pivot.x+side*width
			c.draw_line(Vector2(x,pivot.y),Vector2(x,y-12.),shade,2.)
	c.draw_texture_rect_region(Hills,Rect2(center.x-radius,y-18.,radius*2,17.),Rect2(333,779,794,124),Color("477c78"))
	for j in 14:
		var theta:=PI+j*PI/14.
		var stone:=Color("93aaa8").darkened(.10*(j%3))
		var u:=Vector2.from_angle(theta)
		var v:=Vector2.from_angle(theta+.212)
		var a:=center+u*(radius+14.)
		var b:=center+v*(radius+14.)
		var d:=center+v*radius
		var e:=center+u*radius
		Mark._panel(c,Hull,Rect2(948+27*(j%5),349+17*(j%4),91,51),[a.x,a.y,b.x,b.y,d.x,d.y,e.x,e.y],stone)
		c.draw_arc(center,radius+14.,theta,theta+.212,7,Color("72847ac5"),1.1,true)
	for side in [-1,1]:
		pillar(c,center.x+side*(radius+7.),center.y,y)
	if id in ["sewer_entry","sewer_watch","sewer_cellar"]:
		var gap:=radius/5.
		for i in range(-4,5):
			var x:=center.x+i*gap
			var start:=center.y-sqrt(radius*radius-i*i*gap*gap)
			var bottom:=y-25. if id=="sewer_watch" else y
			c.draw_line(Vector2(x,start),Vector2(x,bottom),STEEL,6.)
			c.draw_line(Vector2(x-2,start),Vector2(x-2,bottom),Color("687978"),1.)
		if id=="sewer_watch": c.draw_rect(Rect2(center.x-radius,y-32,radius*2,9),BRASS)

static func _glass(c:Node2D,r:Rect2,id:String) -> void:
	var mid:=r.get_center().x
	var deep:=124. if id=="villa_hall" else 58.
	for x in [mid-165.,mid+165.]:
		pillar(c,x,r.position.y+deep,r.end.y)
		for offset in [-13.,-7.]:
			c.draw_rect(Rect2(x+offset,r.position.y+deep,absf(offset)*2,11),BRASS.darkened(.25))
		var corner:=Vector2(x,r.position.y+deep)
		for p in [Vector2(x,r.position.y),Vector2(mid,r.position.y)]:
			c.draw_line(p,corner,DARK,8.,true)
			c.draw_line(p+Vector2(0,2),corner+Vector2(0,2),Color("92968a"),1.,true)
		for i in 4:
			var a:=Vector2(mid,r.position.y).lerp(corner,.2*i)
			c.draw_line(a,Vector2(a.x,corner.y),STEEL,3.)
	c.draw_line(Vector2(mid-165,r.position.y+deep),Vector2(mid+165,r.position.y+deep),STEEL,7.)

static func _velvet(c:Node2D,r:Rect2,id:String) -> void:
	var mid:=r.get_center().x
	var gap:=161. if id=="salon_stage" else 193.
	var y:=r.position.y
	var cloth:=Color("802c28") if id!="salon_secret" else Color("57334a")
	for side in [-1.,1.]:
		var x:float=mid+side*gap
		for i in 34:
			var fold:=.12+.72*pow(sin(i*.66),2.)
			var tone:=cloth.darkened(fold)
			var a:=Vector2(x+side*2*i,y)
			var b:=Vector2(x+side*(i+37),y+r.size.y*.67)
			var foot:=Vector2(x+side*(i*2+11),r.end.y-3.*sin(i*.2))
			c.draw_line(a,b,tone,2.7,true)
			c.draw_line(b,foot,tone,2.7,true)
		for i in 3:
			c.draw_line(Vector2(x+side*34.,y+r.size.y*.67+i*2.),Vector2(x+side*73.,y+r.size.y*.65+i*2.),BRASS,1.,true)
		for j in 3:
			var a:=Vector2(mid,y+4.)
			var prev:=a
			for k in range(1,27):
				var u:=k/26.
				var here:=a+Vector2(side*(gap+65.)*u,(15.+j*7.)*sin(u*PI))
				c.draw_line(prev,here,BRASS if j==2 else cloth,1.8 if j==2 else 15.,true)
				prev=here

static func ambient(t,time:float) -> void:
	var c:Node2D=t._spill
	var row:Dictionary=t._row
	var y:float=t._floor
	if row.wing=="sewer" and row.id!="sewer_roof":
		var span:=bounds(row)
		for i in 52:
			var wave:=sin(i*8.03+time*1.15)
			var p:=Vector2(span.x+13.+fposmod(i*359.,span.y-span.x-45.)+wave*6.,y+17.+fposmod(i*11.,61.))
			c.draw_line(p,p+Vector2(13.+wave*8.,0),Color("8dcdc3",.105+.09*wave),1.,true)
	if row.id=="mill_quench" and not t.blackout:
		t._vapor(Vector2(777,y-39),.7,.54)
	if row.id=="tower_roof" and not t.blackout:
		var a:=fposmod(time*.13+.29,1.)
		var focus:=Vector2(843.+sin(TAU*a)*24.,y-78.)
		t._street._glow(c,focus,86.,167.,Color("addff9",.08+.14*sin(a*PI)))
