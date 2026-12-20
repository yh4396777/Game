extends RefCounted
## 剖面图中前景是横向通道，后排是工位。只在临时副本中检测占地。
const C=preload("res://shop/facility_catalog.gd")
const STEP:=10
const HALF_BODY:=16
const FRONT:=2

static func fits(expansions:Dictionary,u:Dictionary,rect:Rect2) -> bool:
	if u.level not in range(4): return false
	if u.level==1 and u.x<820 and u.plan in C.STORAGE: return C.drawer_index(u.x)>=0
	if u.level==2 and expansions.has("roof") and rect.intersects(C.LADDER): return false
	for zone in C.spans(expansions,u.plan):
		if u.level==zone[0] and rect.position.x>=zone[1] and rect.end.x<=zone[2]:
			return true
	return false

static func _cell(x:float,row:int) -> Vector2i:
	return Vector2i(roundi(x/STEP),row)

static func connected(units:Dictionary,expansions:Dictionary,level:int,player_level:=-1,player_x:=0.) -> bool:
	# 楼梯口分别对应 world/building.SHOP 的上、下行端点。
	var required:=[_cell(959,FRONT),_cell(1089,FRONT)]
	var blocked:={}
	var end:=150 if level==1 else 129
	if level==1:
		for x in [305,413,524,716,773,821,1308,1351]: required.append(_cell(x,FRONT))
	if level==2 and expansions.has("roof"): required.append(_cell(1284,FRONT))
	if level==player_level: required.append(_cell(clampf(player_x,245.,end*STEP),FRONT))
	for u in units.values():
		if u.level!=level: continue
		var reach:=mini(12,C.placed_width(u.plan,u.tier,u.has("purchase"),u.level,u.x)/3)
		var front:=_cell(u.x+u.dir*reach,FRONT)
		required.append(front)
		if C.layer(u.plan)!="floor": continue
		if level==1 and u.x<820 and u.plan in C.STORAGE: continue
		var width:=C.placed_width(u.plan,u.tier,u.has("purchase"),u.level,u.x)
		var margin:=ceili((width*.5+HALF_BODY)/STEP)
		var x0:=_cell(u.x,0).x
		var depth:=2 if width>=64 else 1
		for x in range(x0-margin+1,x0+margin):
			for row in depth: blocked[Vector2i(x,row)]=true
		# Landing doors and the yard gate swing through the rear aisle.
		if absi(u.x-959)<width*.5+HALF_BODY or absi(u.x-1089)<width*.5+HALF_BODY: return false
		if level==1 and absi(u.x-1310)<width*.5+HALF_BODY: return false
		required.append(_cell(u.x+u.dir*reach,depth))
	var queue:=[required.front()]
	var seen:={required.front():true}
	var pos:=0
	while pos<queue.size():
		var at:Vector2i=queue[pos]
		pos+=1
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next:Vector2i=at+d
			if next.x<24 or next.x>end or next.y<0 or next.y>FRONT: continue
			if not seen.has(next) and not blocked.has(next):
				seen[next]=true
				queue.append(next)
	return seen.has_all(required)
