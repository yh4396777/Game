extends RefCounted
## 导航记的是刚经过的门。地图纸、任务与解锁记录仍只由实际拾取和调查改变。
const T=preload("res://ui/theme.gd")
const R=preload("res://raid/receptacles.gd")
const DISPLAY:=2.3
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
	if m.gate_work:
		target=m.gate_work.id
		return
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
		if gate.latch=="tram" and not gate.usable and t.at=="pump":
			return "接电 · 通过电车道" if t.Routes.available(m.s,gate) else "电车道 · 电闩没电"
		if gate.latch=="anchor" and not gate.usable and t.at=="pump":
			return "湿滑的锚链"
		var door:Dictionary=_access.get(id,{})
		if door and door.state=="": return m.s.harbor.TrailRun.Access.DOORS[door.id].name
		var line:int=t.Roads.between(t.at,gate.dest)
		if line>=0: return t.Roads.NAMES[line]
		if not gate.usable and not t.Routes.available(m.s,gate): return "门闩在另一侧"
		if t.seen.has(gate.dest): return t.SEGMENTS[gate.dest].name
		return gate.name if gate.axis==0 else ""
	if id in ["work_west","road_work","work_east"]:
		if id=="road_work" and m.nearby()==id:
			var risk:=preload("res://raid/yard_breach.gd").risk(m.s)
			if risk!="": return risk
		var machine:Dictionary=m.street.trail_stage.machine
		if not machine: return ""
		if not machine.ready: return "卡住了"
		if m.s.harbor.TrailRun.Yards.Puzzles.at(machine):
			var labels:Array={"relay":["西岔柄","中岔柄","东岔柄"],"tank":["进水","过水","排空"],"cinema":["左轮","联轴","右轮"]}[machine.key]
			return labels[m.s.harbor.TrailRun.Yards.Puzzles.LEVERS.find(id)]
		return str(machine.label).get_slice(" · ",0)
	if id.begins_with("trail_box_") or id.begins_with("waybox_"):
		if R.kind(id)=="salvage":
			var loose:=R.Salvage.loose(m.s,id)
			if loose: return "拿起"+R.Salvage.title(m.s,loose)
			if m.s.inv.list_at(id).is_empty(): return R.label(id)+" · 已拆"
		return m.s.harbor.TrailRun.box_label(m.s,id)
	if id.begins_with("story_"):
		const CallPost=preload("res://raid/signal_post.gd")
		if CallPost.ready(m.s,id): return CallPost.site(m.s).label
		return m.places[id][2]
	if id in ["level_up","level_down","road_steps","level_drop"]:
		var dir:int=m.s.harbor.TrailRun.Decks.change(m.s) if id=="road_steps" else (1 if id=="level_up" else -1)
		var route:Dictionary=m.s.harbor.TrailRun.Vertical.point(m.s,dir,"drop" if id=="level_drop" else "normal")
		return {"lift":"货梯","escalator":"扶梯","steps":"楼梯","heap":"废料坡","pipe":"攀梯","spiral":"旋梯","drop":"单向落差"}.get(route.get("kind",""),"")
	match id:
		"road_board": return "搭车去"+t.Roads.name_of(t.platform)
		"road_stop": return t.Roads.name_of(t.road)+"站 · 回店"
		"road_cut": return m.places[id][2]
		"return_crates": return "还箱的伙房车"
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

func arrival() -> String:
	var room:=current.get_slice(" · ",1)
	if room!="" and origin.begins_with(current.get_slice(" · ",0)+" · "): return room
	return current

func draw(m) -> void:
	if current=="" or m.transitioning(): return
	var c:Node2D=m.marks
	var view:=preload("res://world/night_frame.gd").rect(m)
	if m.gate_work and m.gate_work.action.begins_with("dynamo/") and _routes.has(m.gate_work.id):
		var foot:=Vector2(_routes[m.gate_work.id].x,765-150*m.s.level)
		preload("res://ui/dynamo_draw.gd").connect_lead(c,foot,m.gate_work.elapsed/m.gate_work.seconds)
		if not m.markers: return
	if age<DISPLAY:
		c.draw_set_transform(m.stage.to_local(view.position),0,Vector2.ONE/m.stage.scale.x)
		var a:=1. if T.reduced else 1.-smoothstep(DISPLAY-.55,DISPLAY,age)
		var size:=T.px(26)
		var label:=arrival()
		var w:=T.display().get_string_size(label,0,-1,size).x
		var rect:=Rect2(43,37,w+40,size+24)
		T.shade(c,rect.grow(31),Vector2(.5,.5),a*.89)
		if m.deep_ink: T.carbon(c,rect,a*.94)
		c.draw_line(Vector2(52,50),Vector2(52,rect.end.y-12),Color(T.GOLD,a),2.)
		c.draw_string(T.display(),Vector2(68,47+size),label,0,-1,size,Color(T.PAPER,a))
	if target!="" and m._objects.has(target) and m.grip_label!=target:
		c.draw_set_transform(m.stage.to_local(Vector2.ZERO),0,Vector2.ONE/m.stage.scale.x)
		_mark(m,c,view)
	c.draw_set_transform(Vector2.ZERO)

func _mark(m,c:Node2D,view:Rect2) -> void:
	var area:Rect2=m._objects[target]
	var foot:Vector2=m.stage.to_global(m.player.position)
	var side:=1. if area.get_center().x>=m.player.position.x else -1.
	var anchor:=area.get_center()+Vector2(.28*side,-.24)*area.size
	if target in ["path_site","road_stop","road_board"]:
		# 在门框或站柱旁认中文，不把字和圆点印到店招、车站牌上。
		anchor=Vector2(area.get_center().x+.43*side*area.size.x,area.end.y-62.)
	var spot:Vector2=m.stage.to_global(anchor)
	spot=spot.clamp(view.position+Vector2(14,14),view.end-Vector2(14,14))
	var label:String=m.gate_work.label if m.gate_work else name_for(m,target)
	var px:=T.px(T.BODY)
	var w:=T.FONT.get_string_size(label,0,-1,px).x
	if spot.x+side*(w+56.)>view.end.x-70. or spot.x+side*(w+56.)<view.position.x+70.: side=-side
	var font_at:=spot+Vector2(23.*side,-28.)
	if side<0.: font_at.x-=w
	var body:=Rect2(foot-Vector2(33,113)*m.stage.scale.x,Vector2(66,113)*m.stage.scale.x)
	var text_rect:=Rect2(font_at-Vector2(12,px),Vector2(w+24,px+15))
	if text_rect.intersects(body): text_rect.position.y=body.position.y-text_rect.size.y-13.
	text_rect.position=text_rect.position.clamp(view.position+Vector2(61,60),view.end-Vector2(61,159)-text_rect.size)
	if label!="" and (age>=DISPLAY or not text_rect.intersects(Rect2(view.position+Vector2(38,25),Vector2(508,148)))):
		T.shade(c,text_rect.grow(18),Vector2(.5,.5),.95)
		if m.deep_ink: T.carbon(c,text_rect,.97)
		T.text(c,label,text_rect.position.x+12,text_rect.position.y+px,px,T.PAPER)
	var near:bool=m.nearby()==target and m.destination<0
	if m.gate_work:
		var done:float=m.gate_work.elapsed/m.gate_work.seconds
		c.draw_circle(spot,17,Color("0b1011da"),true,-1,true)
		c.draw_arc(spot,13,0,TAU,46,Color(T.PAPER,.3),2.,true)
		c.draw_arc(spot,13,-PI*.5,TAU*done-PI*.5,46,T.FOCUS,2.6,true)
		return
	c.draw_circle(spot,9,Color("0b1011da"),true,-1,true)
	c.draw_arc(spot,7,-1.85,3.45,28,T.PAPER if near else T.SOFT,1.8,true)
	if near: c.draw_circle(spot,2.7,T.PAPER,true,-1,true)
