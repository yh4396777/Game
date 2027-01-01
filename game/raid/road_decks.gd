extends RefCounted
## 同一街段允许沿地面直行，也能从梯口避开巡逻再回到原街。护栏尽头不会把人换到地面。
const Roads = preload("res://raid/avenues.gd")
const Yards = preload("res://raid/yards.gd")
const Vertical = preload("res://raid/vertical_routes.gd")
const Chain=preload("res://raid/chain_ladder.gd")
const Walk = preload("res://art/gangway.png")
const Details=preload("res://world/deck_details.gd")
const TINT := [Color("aba58c"),Color("859b9c"),Color("af8e77"),Color("90a297"),Color("819eb8")]
const CLIMBS := [
	["steps","heap","pipe","steps"], ["lift","steps","pipe","heap"],
	["heap","lift","steps","escalator"], ["escalator","spiral","steps","lift"],
	["pipe","spiral","steps","spiral"]
]

static func street(s) -> int:
	var road:Dictionary=s.harbor.trail.road
	return s.harbor.TrailRun.Layout.sections[Roads.LINKS[road.line][0]].east

static func profile(road:Dictionary,index:int) -> Dictionary:
	if index<0 or index>=Roads.COUNT: return {}
	var n:=index%Roads.SPAN
	var zone:=floori(index/float(Roads.SPAN))
	var seed_value:int=hash("%s/%s/%s"%[road.line,zone,n>30])&0xffff
	# 交班道经过路口，错开车站。每段有两个活梯，中间的巡逻留在主街。
	var start:int=(38 if n>30 else 9)+seed_value%6
	var end:int=(51 if n>30 else 20)+floori(seed_value/19.)%5
	if n<start or n>end: return {}
	var offset:=1 if (zone+int(road.line)+int(n>30))%3 else -1
	var x:=475+seed_value%590
	var climb:String=CLIMBS[road.line][(zone+2*int(n>30)+int(n==end))%4]
	return {"offset":offset,"x":x,"head":n==start,"tail":n==end,"stairs":n==start or n==end,"climb":climb}

# 维修班留出的短梯离原梯头至少两块。绕行中途也能从桥下折进街边的货位，
# 但两侧值守、配电货梯和需要手动修好的货场井口始终保留原条件。
static func _service(road:Dictionary,index:int,row:Dictionary) -> bool:
	var n:=index%Roads.SPAN
	if n not in [13,20,42,47,52]: return false
	if n==47:
		if Yards.find_site(road.line,index)!="": return false
	elif not profile(road,index+(-2 if n in [13,42] else 2)): return false
	var zone:=floori(index/float(Roads.SPAN))
	row.stairs=true
	row.service=true
	row.climb=["pipe","steps","heap","spiral","pipe"][road.line]
	row.x=635+posmod(127*zone+91*road.line+37*n,383)
	return true

# 保存只记机关档位。梯口和承重面由夹层布置决定。
static func live(s,index:int) -> Dictionary:
	var t=s.harbor.trail
	var row:=profile(t.road,index)
	if row.is_empty() or row.stairs: return row
	var side:=Chain.side(t,index)
	if side:
		row.stairs=true
		row.chain=true
		row.climb="pipe"
		row.x=Chain.WEST if side<0 else Chain.EAST
		return row
	if index%Roads.SPAN in [19,45] and t.power.has("%d/%d"%[t.road.line,floori(index/float(Roads.SPAN))]):
		row.stairs=true
		row.climb="lift"
		row.x=740 if index%Roads.SPAN==19 else 1050
		return row
	if _service(t.road,index,row) or t.yards.is_empty(): return row
	var spot:=Yards.station(s,index)
	if spot.get("open",false):
		var site:Dictionary=Yards.SITES[spot.key]
		row.x=site.shaft
		row.climb=site.via
		row.stairs=true
	return row

static func change(s) -> int:
	var r:Dictionary=s.harbor.trail.road
	var deck:=live(s,r.index)
	if not deck.get("stairs",false): return 0
	return deck.offset if s.level==street(s) else -deck.offset

static func valid(s) -> bool:
	var r:Dictionary=s.harbor.trail.road
	if s.level==street(s): return true
	var row:=profile(r,r.index)
	return not row.is_empty() and s.level==street(s)+row.offset

static func point(s) -> Array:
	var dir:=change(s)
	if not dir: return []
	var route:=Vertical.point(s,dir)
	if route.is_empty(): return []
	var t=s.harbor.trail
	if Chain.side(t,t.road.index): return [route.entry,s.level,"爬上检修梯" if dir>0 else "爬下检修梯"]
	return [route.entry,s.level,s.harbor.TrailRun.WAYS[route.kind][0 if dir==1 else 1]]

static func flight(m,dt:float,quiet:bool) -> void:
	Vertical.flight(m,dt,quiet)

# 不同街的下层沿用街面工种，砖渠与底舱仍见管路，放映层和候车廊保留旧座。
# 用全街段编号固定取景，换块后邻段仍是刚才看到的那一段。
static func _wall(c:Node2D,lane:int,index:int,box:Rect2,tone:Color) -> void:
	var zone:=floori(index/float(Roads.SPAN))
	var seed_value:=hash([lane,zone,index])&0xffff
	var lining:=Details.lining(lane,index,seed_value)
	var art:Texture2D=lining[0]
	var source:Rect2=lining[1]
	var crop:=maxf(0.,source.size.x-box.size.x*1.12)
	source.position.x+=crop*(seed_value%99)/99.
	source.size.x-=crop
	c.draw_texture_rect_region(art,box,source,tone.darkened(.40))
	c.draw_rect(box,Color("405c701f"))
	c.draw_rect(Rect2(box.position.x,box.position.y,box.size.x,14),Color("10131788"))

static func draw(c:Node2D,road:Dictionary,y:float) -> void:
	var tone:Color=TINT[road.line]
	for shift in [-1,0,1]:
		var index:int=road.index+shift
		var row:=profile(road,index)
		if row.is_empty(): continue
		var x:float=shift*Roads.WIDTH
		var foot:float=y-row.offset*150
		var left:float=x+(row.x-116 if row.head else Roads.BASE)
		var right:float=x+(row.x+116 if row.tail else Roads.BASE+Roads.WIDTH)
		var width:=right-left
		var lower:=maxf(y,foot)
		if row.offset<0:
			_wall(c,road.line,road.index+shift,Rect2(left,y,width,170),tone)
			c.draw_texture_rect_region(Walk,Rect2(left,y-6,width,21),Rect2(8,307,1493,57),tone)
			c.draw_rect(Rect2(left,foot,width,225),Color("0b141b"))
		Details.bay(c,road.line,index,left,right,foot,row.offset<0,row.stairs,tone)
		for part in 3:
			var origin:=left+part*width/3.
			c.draw_texture_rect_region(Walk,Rect2(origin,foot-54,width/3.+.5,68),Rect2(12,106,1510,275),tone)
			c.draw_line(Vector2(origin,foot),Vector2(origin+width/3.,foot),Color("a9bbba"),1.6)
			c.draw_line(Vector2(origin+15,foot+12),Vector2(origin+15,lower+11),Color("171c20"),6)
		for dir:int in [-1,1]:
			for distance in 3:
				var near:=profile(road,index+dir*distance)
				if not near.get("head" if dir<0 else "tail",false): continue
				var knot:float=left+68. if dir<0 else right-68.
				if distance==0: knot=x+row.x-dir*167.
				Details.ties(c,Vector2(knot,foot),dir,distance)
				break
