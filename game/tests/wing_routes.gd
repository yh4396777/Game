extends "res://tests/trail_access.gd"
const Routes=preload("res://raid/wing_routes.gd")
const Wear=preload("res://pack/field_gear.gd")
const Table=preload("res://core/content.gd")

func limits() -> void:
	var t=g.s.harbor.trail
	var floors:={}
	var rooms:=0
	var spans:={}
	for id in t.SEGMENTS:
		var row:Dictionary=t.SEGMENTS[id]
		if not row.has("wing"): continue
		rooms+=1
		if not floors.has(row.wing): floors[row.wing]={}
		floors[row.wing][row.floor]=true
		check(row.left<=row.right and (row.wing!="tower" or row.right-row.left<=930),id+" 房宽")
		for gate in t.gates(id).values():
			var other:Dictionary=t.SEGMENTS[gate.dest]
			check(gate.arrival>=other.left and gate.arrival<=other.right,id+" 过门不会走出墙外")
	for line in Table.table("trail").walks:
		var room:Dictionary=t.SEGMENTS[line.front()]
		if not room.has("wing"): continue
		var width:=0
		for id in line: width+=t.SEGMENTS[id].right-t.SEGMENTS[id].left
		spans[room.wing]=maxi(spans.get(room.wing,0),width)
	check(rooms==79 and floors.tower.size()==9 and floors.mill.size()==2 and floors.dorm.size()==5,"建筑剖面")
	check(spans.mill>9000 and spans.tower<1400,"横车间和窄塔")
	print("Wing spans ",spans)
	var data:Dictionary=Table.table("sections")
	data.tower_link.stair=410
	check(Sections.validate(data)!="","拒绝墙外上下行")
	place("tower_hall",1000,Sections.base("tower_hall"))
	cross_edge(1,"tower_evidence")
	cross_edge(-1,"tower_hall")
	var snap:Dictionary=JSON.parse_string(JSON.stringify(g.s.dump()))
	g.s.feet.x=260
	check(not Session.new().restore(JSON.parse_string(JSON.stringify(g.s.dump()))),"拒绝墙外续玩")
	check(Session.new().restore(snap),"合法塔内续玩")
	g.s.feet.x=800

func position_at(wing:String) -> String:
	var pair:Array=Routes.PAIRS[wing+"_inside"]
	var id:String="trail_"+pair[0]
	var t=g.s.harbor.trail
	var gate:Dictionary=t.gates(pair[1])[id]
	place(pair[1],gate.x,Sections.floor_at(pair[1],gate))
	return id

func walk_profiles() -> void:
	var s=g.s
	var t=s.harbor.trail
	place("mill_entry",530,Sections.base("mill_entry"))
	for room in ["press","hall","watch","quench","slag","store","cellar","evidence"]:
		cross_edge(1,"mill_"+room)
	check(s.level==1 and not t.opened,"机厂主线全程平走，不预开捷径")
	restore_probe("机厂连续过门")
	place("tower_link",720,Sections.base("tower_link"))
	var height:=0
	for room in ["entry","watch","hall","store","weights","gallery","roof","verdict"]:
		var target:String="tower_"+room
		var door:String="trail_"+target
		var start_room:String=t.at
		var p:Dictionary=Sections.sections[start_room]
		var gate:Dictionary=t.gates()[door]
		check(s.level==p.base and Sections.floor_at(start_room,gate)==p.top and p.top==p.base+1,start_room+" 上行出口确在平台")
		s.harbor.cross(s,door)
		check(t.at==start_room,"未到平台不越层")
		key(KEY_W)
		for frame in 540:
			g.step(1./60.)
			if s.level==p.top and not g.world.stair: break
		check(s.level==p.top and not g.world.stair,start_room+" 走完 "+p.climb)
		approach(door)
		height+=1
		check(t.at==target and t.current().floor==height and s.level==Sections.base(target),target+" 落在下一段梯脚层")
		if height in [4,8]: restore_probe("灯塔实走 "+str(height)+" 层")
	check(not t.opened.has("tower_inside"),"攀到塔顶不替玩家开吊笼")

func test_route(wing:String) -> void:
	var s=g.s
	var t=s.harbor.trail
	var slot:=wing+"_inside"
	var pair:Array=Routes.PAIRS[slot]
	var id:=position_at(wing)
	var item:=""
	match wing:
		"villa":
			while s.inv.weight()<=Routes.LIGHT_LIMIT:
				if s.inv.add("plank","bag",44,"木场")=="": break
			check(s.inv.weight()>Routes.LIGHT_LIMIT,"超重样例")
		"sewer": s.day.day=6
	var before:Dictionary=t.dump()
	s.harbor.cross(s,id)
	check(t.dump()==before and t.at==pair[1],wing+" 先决条件不够时留在原处")
	match wing:
		"villa":
			for obj in s.inv.list_at("bag"):
				if obj.kind=="plank": s.inv.remove(obj.id)
		"dorm":
			item=s.inv.add("gloves","bag",40,"花房")
			check(item!="" and s.inv.equip(item)=="","穿戴手套")
		"mill":
			var plate:String=s.inv.add("metal","bag",48,"钢板")
			check(plate!="" and s.inv.hold(plate)=="","手持垫片")
		"sewer":
			item=s.inv.add("boots","bag",40,"工棚")
			check(item!="" and s.inv.equip(item)=="","穿戴雨靴")
			s.harbor.cross(s,id)
			check(t.at==pair[1] and Wear.left(s.inv.items[item])==40,"东潮淹没洞口，不扣雨靴")
			s.day.day=5
		"salon": s.market.orders["city-club-7"]={}
		"tower": s.harbor.searched.relay_lit=true
	var uses:int=Wear.left(s.inv.items[item]) if item!="" else 0
	var gate:Dictionary=t.gates()[id]
	check(Routes.available(s,gate),wing+" 路线可借道")
	s.feet.x-=90
	s.harbor.cross(s,id)
	check(t.at==pair[1] and (item=="" or Wear.left(s.inv.items[item])==uses),wing+" 隔空操作不扣耐久")
	s.feet.x=gate.x
	g._sync(true)
	settle(12)
	check(g.world.nearby()==id,wing+" 身旁入口可选")
	if wing in ["tower","mill","dorm"]: key(KEY_E)
	else:
		click(g.world.stage.to_global(g.world.pin(id)))
		settle(90)
	check(t.at==pair[0] and not t.opened.has(slot),wing+" 借道到对侧不代开门闩")
	if item!="": check(Wear.left(s.inv.items[item])==uses-1,wing+" 只扣一次耐久")
	if t.at!=pair[0]: return
	if wing in ["villa","mill","dorm"]: restore_probe(wing+" 借道")
	s.harbor.cross(s,"trail_"+pair[1])
	check(t.at==pair[1] and t.opened.has(slot),wing+" 从背面开栓")
	s.harbor.cross(s,id)
	check(t.at==pair[0] and (item=="" or Wear.left(s.inv.items[item])==uses-1),wing+" 解锁后免费通行")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(4)
	limits()
	start(4)
	walk_profiles()
	for label in Routes.PAIRS:
		start(4)
		test_route(label.get_slice("_",0))
	start(4)
	var id:=position_at("sewer")
	g.s.harbor.cross(g.s,id)
	check(g.s.harbor.trail.at=="sewer_link","低潮空手过泄水管")
	print("Wing routes ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0))
