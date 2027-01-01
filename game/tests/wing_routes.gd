extends "res://tests/trail_access.gd"
const Routes=preload("res://raid/wing_routes.gd")
const Wear=preload("res://pack/field_gear.gd")
const Table=preload("res://core/content.gd")
const Goods=preload("res://shop/landed_goods.gd")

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
	if wing in ["sewer","dorm"]:
		check(not g.panel.visible and g.grip.focus_id==id and "耐久" in g.grip.accessibility_name and t.at==pair[1] and Wear.left(s.inv.items[item])==uses,"短按看磨损 "+wing)
		if wing=="sewer":
			var start_at:Vector2=g.world.stage.to_global(g.world.pin(id))
			var gesture=preload("res://tests/shop_gesture.gd")
			gesture.mouse(g,start_at,true)
			gesture.move(g,start_at+Vector2(85,5))
			check(g.grip.progress>=1. and t.at==pair[1],"拖动到水里，脚还没松开")
			gesture.mouse(g,start_at+Vector2(85,5),false)
		else: key(KEY_ENTER)
	check(t.at==pair[0] and not t.opened.has(slot),wing+" 借道到对侧不代开门闩")
	if item!="": check(Wear.left(s.inv.items[item])==uses-1,wing+" 只扣一次耐久")
	if t.at!=pair[0]: return
	if wing in ["villa","mill","dorm"]: restore_probe(wing+" 借道")
	s.harbor.cross(s,"trail_"+pair[1])
	check(t.at==pair[1] and t.opened.has(slot),wing+" 从背面开栓")
	s.harbor.cross(s,id)
	check(t.at==pair[0] and (item=="" or Wear.left(s.inv.items[item])==uses-1),wing+" 解锁后免费通行")

func _wading(name:String) -> bool:
	return not g.panel.visible and g.grip.focus_id==Routes.DRAIN and name in g.grip.accessibility_name and "耐久" in g.grip.accessibility_name

func _printed_coat(s) -> String:
	var id:String=s.inv.add("raincoat","bag",60,Goods.PRINT_COAT)
	if id!="":
		s.inv.items[id].printed=true
		s.inv.items[id].cost=0
		s.inv.items[id].material="蓝印油布、棉绳"
	return id

func wading() -> void:
	start(5)
	var s=g.s
	var t=s.harbor.trail
	var id:=position_at("sewer")
	var gate:Dictionary=t.gates()[id]
	var coat:=_printed_coat(s)
	var other:=_printed_coat(s)
	var plain:String=s.inv.add("raincoat","bag",70,"普通雨衣")
	check(coat!="" and other!="" and plain!="","备好两件蓝印长雨衣和一件普通雨衣")
	if not coat or not other or not plain: return
	check("泄水管" in Wear.detail(s.inv.items[coat]),"整备时能看出长雨衣用途")
	check(s.inv.equip(plain)=="" and not Routes.available(s,gate),"穿普通雨衣、长雨衣留包里，不能借道")
	key(KEY_E)
	check(not g.panel.visible and "雨靴" in g.notice.text and Goods.PRINT_COAT in g.notice.text,"管口说清西潮所需衣物")
	check(s.inv.equip(coat)=="","穿好蓝印长雨衣")
	s.inv.items[coat].uses_left=0
	check(not Routes.available(s,gate),"破损长雨衣不能过管")
	s.inv.items[coat].uses_left=Wear.LIMIT.raincoat
	s.day.day=6
	key(KEY_E)
	check(not g.panel.visible and "东潮" in g.notice.text and t.at=="sewer_store" and Wear.left(s.inv.items[coat])==Wear.LIMIT.raincoat,"东潮封管不磨损")
	s.day.day=5
	g._sync(true)
	settle(24)
	check(Routes.available(s,gate) and g.world.places[id][2]==gate.name,"穿好后认得管口")
	s.harbor.cross(s,id)
	check(t.cross(id,s)<0 and t.at=="sewer_store" and Wear.left(s.inv.items[coat])==Wear.LIMIT.raincoat,"不经复核不能扣衣服过管")
	for mode in ["normal","large","ink"]:
		g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":true})
		key(KEY_E)
		check(_wading(Goods.PRINT_COAT) and g.grip._ready_key,"先核对这件长雨衣的磨损 "+mode)
		if not _wading(Goods.PRINT_COAT): return
		await shot("sewer-west-"+mode)
		if mode=="large":
			gate_key(true)
			settle(24)
			await shot("pipe-step")
			key(KEY_ESCAPE)
			gate_key(false)
		else: key(KEY_ESCAPE)
		g.command("sewer_cross")
		check(not g.panel.visible and t.at=="sewer_store" and Wear.left(s.inv.items[coat])==Wear.LIMIT.raincoat,"取消、重复输入均不消耗 "+mode)
	s.inv.items[coat].uses_left=2
	key(KEY_E)
	g._background(true)
	g.command("sewer_cross")
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	check(not g.panel.visible and t.at=="sewer_store" and Wear.left(s.inv.items[coat])==2,"失焦不会替老雷确认")
	key(KEY_E)
	var old:=Routes.wade_offer(s)
	check(s.inv.equip(other)=="","更换同款长雨衣")
	s.inv.items[other].uses_left=2
	key(KEY_ENTER)
	check(t.cross(id,s,old.action)<0 and t.at=="sewer_store" and Wear.left(s.inv.items[other])==2,"旧复核不能磨损另一件同耐久的长雨衣")
	var boots:String=s.inv.add("boots","bag",60,"仓库")
	check(s.inv.equip(boots)=="","同时穿好雨靴")
	key(KEY_E)
	check(_wading("雨靴"),"两件齐全优先磨雨靴")
	await shot("sewer-boots")
	s.inv.items[boots].uses_left=0
	key(KEY_ENTER)
	check(t.at=="sewer_store" and Wear.left(s.inv.items[other])==2,"雨靴失效不自动改扣长雨衣")
	key(KEY_E)
	check(_wading(Goods.PRINT_COAT),"再次看管口能改用长雨衣")
	s.day.day=7
	key(KEY_ENTER)
	check(t.at=="sewer_store" and Wear.left(s.inv.items[other])==2,"潮位已变不执行旧确认")
	s.day.day=5
	key(KEY_E)
	key(KEY_ENTER)
	g.command("sewer_cross")
	check(t.at=="sewer_link" and Wear.left(s.inv.items[other])==1 and not t.opened.has("sewer_inside"),"键盘确认后只扣一件一次，门闩留在背面")
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and copy.harbor.trail.at=="sewer_link" and Wear.left(copy.inv.items[other])==1,"蹚水后续玩保留原衣耐久")
	if t.at!="sewer_link": return
	s.harbor.cross(s,"trail_sewer_store")
	check(t.at=="sewer_store" and t.opened.has("sewer_inside"),"从废线侧井开闩")
	s.harbor.cross(s,id)
	check(t.at=="sewer_link" and Wear.left(s.inv.items[other])==1,"开闩后过门不磨衣")
	start(4)
	s=g.s
	id=position_at("sewer")
	coat=_printed_coat(s)
	check(s.inv.equip(coat)=="","低潮穿长雨衣")
	key(KEY_E)
	check(s.harbor.trail.at=="sewer_link" and not g.panel.visible and Wear.left(s.inv.items[coat])==Wear.LIMIT.raincoat,"低潮直接走，不扣装备")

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
	await wading()
	print("Wing routes ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0))
