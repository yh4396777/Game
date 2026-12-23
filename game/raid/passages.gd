extends RefCounted
## 两侧坐标是门槛的脚点。带门闩的通道从 a 侧开启，之后双向永久通行。
## 图、指路、行走、转场和存档都读这张表。
# 旧街沿东西两头展开。高架去拆迁缺口，井盖只能从废线一端打开。
const Night = preload("res://raid/night_catalog.gd")
const SHOP_X := 780
static var FRONT: Dictionary = Night.INDEX.front
static var NAMES: Dictionary = Night.INDEX.names
static var CROSSINGS: Dictionary = Night.INDEX.crossings
static var ROUTES: Array = Night.INDEX.passages

static func entrance(s,site:String) -> Array:
	if s.flow.modern and FRONT.has(site): return FRONT[site]
	return [s.harbor.STREET_DOORS[site],s.harbor.street_level(site)]

static func street(s,site:String) -> bool:
	if not s.harbor.STREET_DOORS.has(site) or not s.harbor.open_site(s,site): return false
	if not s.flow.modern: return true
	if site=="subway": return s.harbor.unlatched.has("rail") and s.harbor.tide(s.day.day)!="west"
	return FRONT.has(site)

static func name_of(a:String,b:String) -> String:
	if a=="street": return NAMES.get(b,"")
	if b=="street": return NAMES.get(a,"")
	return CROSSINGS.get(a+"/"+b,CROSSINGS.get(b+"/"+a,""))

static func links(s) -> Array:
	var h=s.harbor
	var edges:=[]
	for id in h.STREET_DOORS:
		if street(s,id):
			edges.append({"a":"street","b":id,"open":true,"latch":false,
				"a_gate":entrance(s,id),"b_gate":[h.BACK_DOORS[id],1]})
	if s.flow.modern:
		if h.boat(s.day.day) and (s.weather_name()!="暴雨" or h.area=="pier"):
			edges.append({"a":"street","b":"pier","open":true,"latch":false,
				"a_gate":[h.LANDING,2],"b_gate":[h.BACK_DOORS.pier,1]})
			edges.append({"a":"pier","b":"depot","open":false,"latch":false,
				"a_gate":[h.BOW,1],"b_gate":[385,1]})
		for row in Night.INDEX.links:
			if not h.open_site(s,row.a) or not h.open_site(s,row.b): continue
			edges.append({"a":row.a,"b":row.b,"open":not row.has("latch") or h.unlatched.has(row.latch),
				"latch":row.has("latch"),"a_gate":row.a_gate,"b_gate":row.b_gate})
	return edges

static func path_to(s,start:String,dest:String) -> Array[String]:
	var result:Array[String]=[]
	if start=="" or dest=="" or not s.harbor.open_site(s,start) or not s.harbor.open_site(s,dest): return result
	var todo:Array[String]=[start]
	var via:={start:""}
	var paths:=links(s)
	if start=="pier" and not paths.any(func(e):return e.b=="pier"):
		paths.append({"a":"pier","b":"street","open":false})
		if s.harbor.boat(s.day.day): paths.append({"a":"pier","b":"depot","open":false})
	while not todo.is_empty() and not via.has(dest):
		var current:String=todo.pop_front()
		for row in paths:
			var next:=""
			if current==row.a: next=row.b
			elif current==row.b and row.open: next=row.a
			if next=="" or via.has(next): continue
			via[next]=current
			todo.append(next)
	if via.has(dest):
		while dest!="":
			result.push_front(dest)
			dest=via[dest]
	return result

static func gates(s) -> Dictionary:
	var events:={}
	var h=s.harbor
	if not s.flow.modern or s.flow.stage!="trading" or not s.away(): return events
	for row in Night.INDEX.links:
		if h.area not in [row.a,row.b]: continue
		var forward:bool=h.area==row.a
		var other:String=row.b if forward else row.a
		if not h.open_site(s,other): continue
		var key:String=row.get("latch","")
		var opened:bool=key=="" or h.unlatched.has(key)
		events["via_"+other]={
			"dest":other,"key":key,"pos":row.a_gate if forward else row.b_gate,
			"arrival":row.b_gate if forward else row.a_gate,"open":opened,"usable":opened or forward}
	return events

# A repaired private bridge ends the expedition immediately. Never tell a
# player heading elsewhere that it is a public street entrance.
static func journey(s,dest:String) -> Array[String]:
	var h=s.harbor
	if not s.away(): return path_to(s,"street",dest)
	if dest=="exit":
		if h.area!="street" and h.can_start(h.area): return [h.area,"exit"]
		return path_to(s,h.area,"street")
	return path_to(s,h.area,dest)

static func first_gate(route:Array)->String:
	if route.size()<2: return ""
	if route[1]=="exit": return "shortcut_home"
	if route[1]=="street": return "to_street"
	if route[1]=="pier": return "boat"
	if route[0]=="pier": return "sail"
	return ("to_" if route[0]=="street" else "via_")+route[1]

static func next_gate(s) -> String:
	var h=s.harbor
	if h.marked=="" or h.area==h.marked: return ""
	if h.marked=="exit" and h.area=="street": return "exit"
	return first_gate(journey(s,h.marked))

## Exit on foot only by continuing past the threshold. No auto-open for
## latches, side doors, shop return, ferries, or the apartment yard with a car.
static func through(m,axis:int) -> String:
	var s=m.s
	if not axis or not s.away() or not s.flow.modern or s.flow.stage!="trading": return ""
	if m.stair or s.run.shaken>0 or s.run.slip>0 or s.run.carrying(): return ""
	if s.harbor.roaming: return s.harbor.TrailRun.through(m,axis)
	var area:String=s.harbor.area
	if m.cross_guard!="" and m.places.has(m.cross_guard):
		var last:Array=m.places[m.cross_guard]
		if last[1]!=s.level or absf(s.feet.x-last[0])>53 and (s.feet.x-last[0])*signi(last[0]-800)<0:
			m.cross_guard=""
	if not m._moving: return ""
	if area=="street":
		if s.level!=1: return ""
		if m.cross_guard!="to_apartment" and axis<0 and s.feet.x<=326: return "to_apartment"
		if m.cross_guard!="to_ferry" and axis>0 and s.feet.x>=1436: return "to_ferry"
		return ""
	if area=="pier" or (s.level==1 and area=="apartment"): return ""
	for id in m.places:
		if m.cross_guard==id: continue
		if id!="to_street" and not id.begins_with("via_"): continue
		var point:Array=m.places[id]
		if point[1]!=s.level or signi(point[0]-800)!=axis: continue
		if id.begins_with("via_") and not gates(s)[id].open: continue
		if (s.feet.x-point[0])*axis>=32: return id
	return ""

static func heading(s,route:Array) -> String:
	if route.size()<2: return ""
	var a:String=route[0]
	var b:String=route[1]
	if b=="exit": return "1F　近路回店"
	for edge in links(s):
		var pos:Array
		if edge.a==a and edge.b==b: pos=edge.a_gate
		elif edge.a==b and edge.b==a and edge.open: pos=edge.b_gate
		else: continue
		var label:=name_of(a,b)
		if b=="pier" or a=="pier": label="渡口" if b!="depot" else "船头"
		var side:="西" if pos[0]<800 else "东"
		return ["B1","1F","2F","3F"][pos[1]]+"  "+(label if label.begins_with(side) else side+"侧 · "+label)
	return ""

static func restore(data:Variant) -> bool:
	if not data is Dictionary: return false
	for key in data:
		if not key is String or key=="" or data[key]!=true: return false
		if not Night.INDEX.links.any(func(row): return row.get("latch")==key): return false
	return true
