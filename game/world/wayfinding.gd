extends RefCounted
## 导航记的是刚经过的门。地图纸、任务与解锁记录仍只由实际拾取和调查改变。
const T=preload("res://ui/theme.gd")
const R=preload("res://raid/receptacles.gd")
const DISPLAY:=3.1
var current:=""
var origin:=""
var _trip:=0
var _place:=""
var _routes:={}
var _access:={}
var age:=DISPLAY
var target:=""

func enter(m) -> void:
	var s=m.s
	var h=s.harbor
	if not h.roaming or not s.away():
		current=""
		_place=""
		target=""
		_routes.clear()
		_access.clear()
		return
	var t=h.trail
	var name:String=h.title()
	var place:String=h.area
	_routes.clear()
	_access.clear()
	if h.area=="street":
		if t.road:
			# 直街四块共用一个地名，侧巷另计。西巷和直街可能共用站号。
			var line:int=t.road.line
			var index:int=t.road.index
			if index>=t.Roads.hub(line,t.Roads.WEST) and index<=t.Roads.hub(line,t.Roads.EAST):
				place="main/%d"%line
				name=t.Roads.NAMES[line]
			else:
				place="road/%d/%d"%[line,floori(float(index)/t.Roads.SPAN)]
		else:
			place=t.at
			var row:Dictionary=t.current()
			if row.has("building"): name=row.building+" · "+name
			_routes=t.gates()
			_access=h.TrailRun.Access.routes(s)
	var trip:int=s.run.get_instance_id()
	if _trip==trip and _place==place: return
	origin=current if _trip==trip else ""
	current=name
	_trip=trip
	_place=place
	age=0.
	target=""

func tick(m,delta:float) -> void:
	target=""
	if current=="" or not m.active or m.transitioning(): return
	age=minf(age+delta,DISPLAY)
	if not m.markers or m.stair or m.s.run.shaken>0. or m.s.run.slip>0.: return
	target=m._hover_id if m._hover_id!="" else m.goal
	if target=="" and m.destination<0: target=m.nearby()
	if target!="" and (not m._objects.has(target) or not m._on_screen(m.pin(target))): target=""

# 先认实物。只有亲自去过的地方才把目的地写到门边，未知的街道不预告下一站。
func name_for(m,id:String) -> String:
	var t=m.s.harbor.trail
	if _routes.has(id):
		var gate:Dictionary=_routes[id]
		if gate.hidden: return ""
		if gate.latch=="anchor" and not gate.usable and t.at=="pump":
			return "攀锚链 · 手套耐久 −1" if t.Routes.available(m.s,gate) else "湿滑的锚链 · 需要系缆手套"
		var door:Dictionary=_access.get(id,{})
		if door and door.state=="": return m.s.harbor.TrailRun.Access.DOORS[door.id].name
		var line:int=t.Roads.between(t.at,gate.dest)
		if line>=0: return t.Roads.NAMES[line]
		if not gate.usable and not t.Routes.available(m.s,gate): return "门闩在另一侧"
		if t.seen.has(gate.dest): return t.SEGMENTS[gate.dest].name
		return gate.name if gate.axis==0 else ""
	if id.begins_with("trail_box_") or id.begins_with("waybox_"):
		var noun:=R.label(id)
		if m.s.inv.list_at(id).is_empty(): noun+=" · 已拆" if R.kind(id)=="salvage" else " · 空"
		return noun
	if id.begins_with("story_"):
		return m.places[id][2]
	if id in ["level_up","level_down","road_steps","level_drop"]:
		var dir:int=m.s.harbor.TrailRun.Decks.change(m.s) if id=="road_steps" else (1 if id=="level_up" else -1)
		var route:Dictionary=m.s.harbor.TrailRun.Vertical.point(m.s,dir,"drop" if id=="level_drop" else "normal")
		return {"lift":"货梯","escalator":"扶梯","steps":"楼梯","heap":"废料坡","pipe":"攀梯","spiral":"旋梯","drop":"单向落差"}.get(route.get("kind",""),"")
	match id:
		"road_board": return t.Roads.name_of(t.platform)+"站"
		"road_stop": return "回程车站"
		"road_spur_w","road_spur_e": return ("西巷 · " if id=="road_spur_w" else "东巷 · ")+m.places[id][2]
		"road_spur_back": return t.Roads.NAMES[t.road.line]
		"road_east","road_west":
			var dest:String=t.Roads.LINKS[t.road.line][int(id=="road_east")]
			return t.SEGMENTS[dest].name if t.seen.has(dest) else ("东口" if id=="road_east" else "西口")
		"bypass_drain": return "排水渠"
		"bypass_pipe": return "水管"
		"to_street": return t.current().name
		"exit": return "杂货铺"
		"street_fixture","path_site","road_folk","road_device","handover": return m.places[id][2]
	if id.begins_with("street_contact_") or id.begins_with("rope_"): return m.places[id][2]
	if R.ROOMS.has(id): return R.label(id)
	return ""

func draw(m) -> void:
	if current=="" or m.transitioning(): return
	var c:Node2D=m.marks
	c.draw_set_transform(m.stage.to_local(Vector2.ZERO),0,Vector2.ONE/m.stage.scale.x)
	if age<DISPLAY:
		var a:=1. if T.reduced else 1.-smoothstep(DISPLAY-.55,DISPLAY,age)
		var size:=T.px(30)
		var prior:=T.px(T.CAPTION)
		var prev:="从"+origin+"来" if origin!="" else ""
		var w:=maxf(T.display().get_string_size(current,0,-1,size).x,T.FONT.get_string_size(prev,0,-1,prior).x)
		var rect:=Rect2(60,45,w+48,size+30+(prior+8 if prev!="" else 0))
		T.shade(c,rect.grow(41),Vector2(.5,.5),a*.89)
		if m.deep_ink: T.carbon(c,rect,a*.94)
		c.draw_line(Vector2(69,60),Vector2(69,rect.end.y-14),Color(T.GOLD,a),2.)
		c.draw_string(T.display(),Vector2(87,57+size),current,0,-1,size,Color(T.PAPER,a))
		if prev!="": T.text(c,prev,87,rect.end.y-17,prior,Color(T.SOFT,a))
	if target!="" and m._objects.has(target):
		_mark(m,c)
	c.draw_set_transform(Vector2.ZERO)

func _mark(m,c:Node2D) -> void:
	var area:Rect2=m._objects[target]
	var foot:Vector2=m.stage.to_global(m.player.position)
	var side:=1. if area.get_center().x>=m.player.position.x else -1.
	var spot:Vector2=m.stage.to_global(area.get_center()+Vector2(.28*side,-.24)*area.size)
	var label:=name_for(m,target)
	var px:=T.px(T.BODY)
	var w:=T.FONT.get_string_size(label,0,-1,px).x
	if spot.x+side*(w+56.)>1530. or spot.x+side*(w+56.)<70.: side=-side
	var font_at:=spot+Vector2(23.*side,-28.)
	if side<0.: font_at.x-=w
	var body:=Rect2(foot-Vector2(33,113)*m.stage.scale.x,Vector2(66,113)*m.stage.scale.x)
	var text_rect:=Rect2(font_at-Vector2(12,px),Vector2(w+24,px+15))
	if text_rect.intersects(body): text_rect.position.y=body.position.y-text_rect.size.y-13.
	text_rect.position=text_rect.position.clamp(Vector2(61,60),Vector2(1539,741)-text_rect.size)
	if label!="" and (age>=DISPLAY or text_rect.position.y>173. or text_rect.position.x>546.):
		T.shade(c,text_rect.grow(18),Vector2(.5,.5),.95)
		if m.deep_ink: T.carbon(c,text_rect,.97)
		T.text(c,label,text_rect.position.x+12,text_rect.position.y+px,px,T.PAPER)
	var near:bool=m.nearby()==target and m.destination<0
	c.draw_circle(spot,9,Color("0b1011da"),true,-1,true)
	c.draw_arc(spot,7,-1.85,3.45,28,T.PAPER if near else T.SOFT,1.8,true)
	if near: c.draw_circle(spot,2.7,T.PAPER,true,-1,true)
