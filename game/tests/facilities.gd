extends SceneTree
## T14–T16 with the live inventory, room layout, day transition and JSON codec.
const Session = preload("res://core/session.gd")
const C = preload("res://shop/facility_catalog.gd")
const Sites = preload("res://world/locations.gd")
const Stock = preload("res://shop/supplies.gd")
var errors:=0
var checks:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,why:String) -> void:
	checks+=1
	if ok: return
	push_error(why)
	errors+=1

func goods(s,need:Dictionary) -> Array:
	var ids:=[]
	for kind in need:
		for n in need[kind]:
			var uid:String=s.inv.add(kind,"bag",60,"测试")
			check(uid!="","bag allocation "+kind)
			ids.append(uid)
	return ids

func walk(s,id:String) -> void:
	var place:Array=Sites.get_map(s)[id]
	s.level=place[1]
	s.feet=Vector2(place[0],765-150*s.level)
	check(s.facilities.near(s,id),"reachable "+id)

func session():
	var s:=Session.new()
	s.start(172)
	s.trade.level=3
	s.day.cash=1500
	s.day.day=16
	for item in s.inv.list_at("bag"): s.inv.remove(item.id)
	return s

func run() -> void:
	var s=session()
	var f=s.facilities
	var cost:Dictionary=C.PLANS.purifier[3]
	s.trade.level=2
	check(f.buy(s,"purifier")!="" and not f.known,"no early purchase")
	s.trade.level=3
	check(f.buy(s,"purifier")=="" and f.buy(s,"purifier")!="" and s.day.cash==700,"single permanent fee")
	f.tracked="purifier"
	check("2" in f.tracked_hint(s,"electronic"),"tracking shortage")
	var ids:=goods(s,cost)
	var snapshot:Dictionary=s.inv.dump()
	for x in [303,524,901,998,1033]:
		check(f.place(s,"purifier",ids,x,1,1,false)!="","reject staircase/counter/door")
	check(f.place(s,"purifier",ids+[ids[0]],1164,1,1,false)!="","reject duplicate UID")
	check(s.inv.dump()==snapshot,"cancel/invalid keeps all")
	check(f.place(s,"purifier",ids,1164,1,1,false)=="","first installation")
	var more:=goods(s,cost)
	check(f.place(s,"purifier",more,1164,1,1,false)!="","real overlap")
	check(f.place(s,"purifier",more,880,2,-1,true)=="","second installation")
	check(not s.inv.list_at("bag") and f.units.size()==2 and s.day.cash==700,"two construction costs")
	walk(s,"unit_2")
	check(f.stow(s,"unit_2")=="" and not Sites.get_map(s).has("unit_2"),"stow removes target")
	check(f.place(s,"unit_2",[],873,2,1,true)=="" and s.day.cash==700,"free reinstall")
	walk(s,"unit_2")
	var upgrade:=goods(s,{"metal":2,"electronic":1,"filter":1})
	snapshot=s.inv.dump()
	check(f.upgrade(s,"unit_2",upgrade)!="" and s.inv.dump()==snapshot,"incomplete draft")
	upgrade.append_array(goods(s,{"electronic":1}))
	snapshot=s.inv.dump()
	walk(s,"unit_1")
	check(f.upgrade(s,"unit_2",upgrade)!="" and s.inv.dump()==snapshot,"walking away")
	walk(s,"unit_2")
	check(f.upgrade(s,"unit_2",upgrade)=="" and f.upgrade(s,"unit_2",upgrade)!="","exactly one upgrade")
	check(f.units.unit_1.tier==1 and f.units.unit_2.tier==2 and not s.inv.list_at("bag"),"independent machines")
	check(C.recipe("distill",2).out.distilled==4,"upgraded yield")
	walk(s,"unit_1")
	var raw:=goods(s,{"raw":2,"energy":1})
	check(f.start(s,"unit_1","distill",[raw[0],raw[0],raw[2]])!="" and s.inv.list_at("bag").size()==3,"duplicate hand")
	check(f.start(s,"unit_1","distill",raw)=="" and f.start(s,"unit_1","distill",raw)!="","consume once")
	check(f.stow(s,"unit_1")!="" and f.claim(s,"unit_1")!="","tray locked")
	s.day.hour=22
	s.day.shop="closed"
	check(s.close_day()=="" and s.day.day==17,"sleep advances the batch")
	walk(s,"unit_1")
	var count:int=s.day.log.size()
	f.next_day(s,"暴雨")
	check(f.units.unit_1.batch.left==0 and s.day.log.size()==count and s.inv.count_kind("distilled")==0,"tray only and single completion event")
	while s.inv.add("seal","bag",46,"占格")!="": pass
	s.inv.remove(s.inv.list_at("bag").back().id)
	snapshot=s.inv.dump()
	check(f.claim(s,"unit_1")!="" and s.inv.dump()==snapshot and f.units.unit_1.batch,"one free space does not split a batch")
	var reloaded:=Session.new()
	check(reloaded.restore(JSON.parse_string(JSON.stringify(s.dump()))),"restore ready tray")
	if reloaded.facilities.units.has("unit_1"):
		walk(reloaded,"unit_1")
		for entry in reloaded.inv.list_at("bag"): reloaded.inv.remove(entry.id)
		check(reloaded.facilities.claim(reloaded,"unit_1")=="" and reloaded.inv.count_kind("distilled")==2,"claim both after reload")
		check(reloaded.restore(JSON.parse_string(JSON.stringify(reloaded.dump()))),"restore after pickup")
		check(reloaded.facilities.claim(reloaded,"unit_1")!="" and reloaded.inv.count_kind("distilled")==2,"no duplicate")
		check(reloaded.facilities.dismantle(reloaded,"unit_1",false)!="" and reloaded.facilities.dismantle(reloaded,"unit_1",true)=="","disassembly confirmation")
		check(reloaded.facilities.known.has("purifier") and reloaded.inv.count_kind("metal")==2,"partial refund, permanent plan")
	var forged:Dictionary=f.dump()
	forged.units.unit_1.batch.left=-1
	check(not f.restore(forged) and f.units.unit_1.batch.left==0,"invalid batch rejected atomically")
	_rain()
	_production()
	_supplies()
	print("FACILITIES checks=%d failures=%d"%[checks,errors])
	quit(1 if errors else 0)

func _rain() -> void:
	var s=session()
	var f=s.facilities
	s.day.cash=5000
	check(f.buy(s,"ground",true)=="","expansion")
	for a in [["rain",1164,1],["strain",1251,1],["purifier",884,2]]:
		check(f.buy(s,a[0])=="","buy "+a[0])
		check(f.place(s,a[0],goods(s,C.PLANS[a[0]][3]),a[1],a[2],1,false)=="","install "+a[0])
	walk(s,"unit_1")
	check(f.start(s,"unit_1","catch",[])=="","catch")
	for sky in ["晴天","酸雨","浓雾","高温","寒潮"]:
		s.day.day+=1
		f.next_day(s,sky)
		check(f.units.unit_1.batch.left==1 and f.units.unit_1.batch.paused,"bad weather "+sky)
	s.day.day+=1
	f.next_day(s,"雨天")
	check(f.claim(s,"unit_1")=="","take rainwater")
	for stage in [["unit_2","strain"],["unit_3","distill"]]:
		walk(s,stage[0])
		if stage[1]=="distill": goods(s,{"energy":1})
		check(f.start(s,stage[0],stage[1],f.available(s,C.LINES[stage[1]][0]))=="","start "+stage[1])
		s.day.day+=1
		f.next_day(s,"晴天")
		check(f.claim(s,stage[0])=="","end "+stage[1])
	check(s.inv.count_kind("distilled")==2 and not s.inv.count_kind("rainwater") and not s.inv.count_kind("raw"),"rain -> distilled")

func _production() -> void:
	for design in C.PLANS:
		var s=session()
		var f=s.facilities
		if design=="tailor":
			check(f.buy(s,design)!="" and not f.known.has(design),"retired sewing plan unavailable")
			continue
		check(f.buy(s,design)=="","buy "+design)
		check(f.place(s,design,goods(s,C.PLANS[design][3]),1160,1,1,false)=="","install "+design)
		walk(s,"unit_1")
		for line in C.PLANS[design][4]:
			var spec:=C.recipe(line,1)
			check(f.start(s,"unit_1",line,goods(s,spec.need))=="","start "+line)
			for sleep in spec.days:
				s.day.day+=1
				f.next_day(s,"暴雨")
				f.next_day(s,"暴雨")
				check(f.units.unit_1.batch.left==spec.days-sleep-1,"one tick "+line)
			check(f.claim(s,"unit_1")=="","claim "+line)
			for item in s.inv.list_at("bag"): s.inv.remove(item.id)

func _supplies() -> void:
	var s:=Session.new()
	s.new_game(832)
	s.flow.stage="trading"
	s.flow.rank=7
	s.day.cash=60000
	s.inv.upgrade_bag()
	s.inv.upgrade_bag()
	s.level=1
	s.feet=Vector2(preload("res://shop/supplies.gd").DELIVERY_X,615)
	var reachable:Dictionary=Stock.STOCK.duplicate()
	# The recycler takes real empty cans from food and drink consumption.
	if reachable.has("soda"): reachable.empty_can=true
	if reachable.has("beef"): reachable.empty_beef=true
	for pass_id in C.LINES.size():
		for recipe in C.LINES.values():
			if reachable.has_all(recipe[0].keys()): reachable.merge(recipe[1])
	for line in C.LINES:
		check(reachable.has_all(C.LINES[line][0].keys()),"available intermediate products "+line)
	for plan in C.PLANS:
		for tier in [1,2]:
			check(reachable.has_all(C.upgrade_cost(plan,tier).keys()),"upgrade stock "+plan)
		var need:Dictionary=C.PLANS[plan][3]
		for kind in need:
			for part in need[kind]:
				check(Stock.order(s,kind,s.flow.supply_serial)=="","purchase "+kind)
		s.day.day+=2
		for row in s.flow.deliveries.duplicate():
			check(Stock.collect(s,row.uid)=="","delivery "+row.kind)
		var picked:Array=s.facilities.available(s,need)
		check(s.facilities.check(s,need,picked,false)=="","all materials "+plan)
		for uid in picked: s.inv.remove(uid)
