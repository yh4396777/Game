extends RefCounted
## 机身、托盘和货车均取自原画。每层对应一批，出炉后烤架仍放着尚未取走的货。
const Ovens=preload("res://art/dock_bakery.png")
const Loads=preload("res://art/shop_trade.png")
const Goods=preload("res://ui/icons.gd")
const BODY:=[Rect2(104,106,416,482),Rect2(700,26,484,561),Rect2(84,625,456,621)]
const SHELVES:=[[390.],[398.,281.],[1054.,952.,851.]]
const CART:=Rect2(626,930,620,236)
const CASE:=Rect2(1028,691,500,319)
const TRUCK=preload("res://art/bakery_truck.png")
const NINE:=Rect2(681,45,420,348)
const PARKED:=Rect2(260,644,284,119)

static func parked(c:CanvasItem,light)->void:
	for x in [325.,484.]:
		light.shade(c,Vector2(x,PARKED.end.y),48.,32.,"metal")
	c.draw_texture_rect(TRUCK,PARKED,false,light.tint(Color("e6e8eb"),"metal"))
	for pt in [Rect2(38,430,71,110),Rect2(509,100,54,55),Rect2(1842,508,52,58)]:
		var scale:=PARKED.size/TRUCK.get_size()
		c.draw_texture_rect_region(TRUCK,Rect2(PARKED.position+pt.position*scale,pt.size*scale),pt)

static func oven(c:CanvasItem,u:Dictionary,r:Rect2,dim:Color,tick:int)->void:
	var tier:int=u.tier-1
	var sample:Rect2=BODY[tier]
	var scale:=minf(r.size.x/sample.size.x,r.size.y/sample.size.y)
	var size:=sample.size*scale
	var top:=Vector2(r.get_center().x-size.x*.5,r.end.y-size.y)
	var active:bool=u.batch and u.batch.left>0
	var facing:int=u.dir*(-1 if u.mirror else 1)
	var image:=Rect2(top,size)
	if facing<0: image.size.x=-size.x
	c.draw_texture_rect_region(Ovens,image,sample,dim)
	if not u.batch: return
	var kind:String=preload("res://shop/facility_catalog.gd").LINES[u.batch.line][1].keys()[0]
	var glow:=Color("f99035",.20+.04*sin(tick))
	for lot in mini(tier+1,u.batch.get("lots",1)):
		var y:float=top.y+(SHELVES[tier][lot]-sample.position.y)*scale
		var x:float=r.get_center().x+(12.*scale*facing if tier==2 else 0.)
		var tray:=Rect2(x-144.*scale,y-62.*scale,288.*scale,62.*scale)
		if active:
			for j in 8:
				var strip:=Rect2(tray.position+Vector2(0,j*tray.size.y/8.),Vector2(tray.size.x,tray.size.y/8.))
				c.draw_rect(strip,Color(glow,glow.a*(j+1)*.15))
		var tint:=Color("eeae61") if active else Color.WHITE
		for n in 2:
			var box:=Rect2(tray.position+Vector2((15+n*130)*scale,0),Vector2(125,67)*scale)
			Goods.draw_item(c,kind,box,tint*dim,n==1,0,true)
	if active:
		var chimney:float=[.173,.185,.152][tier]
		var start:=Vector2(top.x+(chimney if facing>0 else 1.-chimney)*size.x,top.y+size.y*.02)
		for j in 3:
			var whiff:=PackedVector2Array()
			for i in 7:
				var t:=i*.41
				whiff.append(start+Vector2((j-1)*21+sin(t+tick*.31+j)*t*9,-t*54)*scale)
			c.draw_polyline(whiff,Color("f4eddd",.19),8.*scale,true)

static func cargo(c:CanvasItem,units:int,closed:bool)->void:
	if not closed:
		# 两只一摞，每摞对应装车票上的一份。按原数展示，不用多只面包的图示代替。
		var x:=226.-(units/2)*42.
		for i in units:
			var at:=Vector2(x+floori(i*.5)*84,80-(i%2)*40)
			Goods.draw_item(c,"bread",Rect2(at+Vector2(0,6),Vector2(85,61)),Color("160d08db"),false,0,true)
			Goods.draw_item(c,"bread",Rect2(at,Vector2(85,61)),Color.WHITE,i%2==1,0,true)
		return
	for i in int(units/2):
		var x:=104.+(i%2)*120. if units>2 else 164.
		var y:=139.-i*.9-61.*floorf(i*.5)
		if i==2: x=164.
		var dest:=Rect2(x,y-79,122,79)
		c.draw_texture_rect_region(Loads,Rect2(dest.position+Vector2(0,4),dest.size),CASE,Color("130f0de0"))
		if i==int(units/2)-1:
			c.draw_texture_rect_region(TRUCK,Rect2(dest.position+Vector2(10,-5),Vector2(102,84)),NINE)
		else:
			c.draw_texture_rect_region(Loads,dest,CASE)

static func stores(c:CanvasItem,s,kitchen:Array,dim:Color)->void:
	var level:=0
	var loaded:=0
	for id in s.facilities.units:
		var u:Dictionary=s.facilities.units[id]
		if u.level<0 or u.plan!="stove": continue
		level=maxi(level,u.tier)
		if u.batch.get("line")=="bread" and u.batch.left>0: loaded+=u.batch.lots
	if s.facilities.production.bakery.crate_at_home(s):
		c.draw_texture_rect_region(TRUCK,Rect2(849,577,44,36),NINE,Color("100e0c9c"))
		c.draw_texture_rect_region(TRUCK,Rect2(846,575,44,36),NINE,dim)
	if level==0: return
	var grain:=0
	var bread:=0
	for it in kitchen:
		if it.kind=="grain": grain+=1
		if it.kind=="bread": bread+=1
	var span:float=[0.,33.,58.,96.][level]
	c.draw_texture_rect_region(Goods.ATLAS,Rect2(828,501,span,6),Rect2(45,539,258,52),dim)
	for n in mini(grain,3):
		Goods.draw_item(c,"grain",Rect2(829+n*2,481-n*2,25,23),dim,n%2==1,0,true)
	if level<2: return
	# 发酵箱使用烤炉的黄铜搁板。亮起的层数取自正在加工的面包批次。
	c.draw_texture_rect_region(Ovens,Rect2(859,475,24,27),Rect2(167,768,324,336),dim)
	for row in mini(3,loaded):
		c.draw_line(Vector2(863,498-8*row),Vector2(880,498-8*row),Color("e99d4b"),2.)
	if level<3: return
	c.draw_texture_rect_region(Goods.ATLAS,Rect2(885,475,40,29),Rect2(739,772,267,127),dim)
	for i in mini(6,bread):
		Goods.draw_item(c,"bread",Rect2(888+i%3*11,487-int(i/3)*9,12,11),Color("ffe7c7"),i%2==0,0,true)
