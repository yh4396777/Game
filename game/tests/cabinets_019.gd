extends SceneTree
const Session=preload("res://core/session.gd")
const Inventory=preload("res://pack/inventory.gd")
const Pack=preload("res://ui/pack_panel.gd")
const ThemeSheet=preload("res://ui/theme.gd")
const Goods=preload("res://pack/consumables.gd")
const Supply=preload("res://shop/supplies.gd")
const Sites=preload("res://world/locations.gd")
var checks:=0
var failed:=0

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool,note:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(note)

func _fixture():
	var s:=Session.new()
	s.new_game(92)
	s.flow.stage="trading"
	s.level=2
	s.feet=Vector2(412,400)
	s.facilities.units={
		"unit_1":{"plan":"cabinet","name":"一号柜","level":1,"x":460,"tier":1,"dir":1},
		"unit_2":{"plan":"cabinet","name":"二号柜","level":1,"x":650,"tier":2,"dir":1},
		"unit_3":{"plan":"cabinet","name":"二楼柜","level":2,"x":400,"tier":3,"dir":1},
		"unit_4":{"plan":"cabinet","name":"库房柜","level":-1,"x":0,"dir":1},
		"unit_5":{"plan":"cabinet","name":"后院柜","level":1,"x":820,"dir":1},
		"unit_6":{"plan":"chiller","name":"冷藏设备","level":2,"x":450,"dir":1},
	}
	check(s.inv.sync_cabinets(s.facilities.units),"sync")
	return s

func _address() -> bool:
	var s=_fixture()
	var inv:Inventory=s.inv
	check(inv.sale_locations()==["bag","shelf","kitchen","unit_1","unit_2"],"T11 exclude stored, unrelated and non-sales units")
	check(inv.capacity("unit_1")==24 and inv.capacity("unit_2")==28 and inv.capacity("unit_3")==32,"upgrades")
	check(not inv.is_bin("unit_4") and inv.add("soup","unit_4",62,"商贩")=="","no stowed inventory")
	var water:=inv.add("water","unit_3",62,"商贩")
	check(inv.count_kind("water")==1 and not inv.sellable(inv.items[water]),"inside and owned but not for sale")
	var view:=Pack.new()
	root.add_child(view)
	view.setup(inv,"unit_3","二楼柜",ThemeSheet.FONT)
	view.connect_actions(s,Callable())
	check(view._can_use(inv.items[water]) and view._can_restock("unit_3"),"opened own cabinet")
	view._show_menu(water)
	s.feet.x=580
	check(not view._can_use(inv.items[water]) and not view._can_restock("unit_3"),"no stale remote access")
	view._menu_action("move")
	view._take_all()
	check(inv.items[water].loc=="unit_3","cannot use stale pickup or take-all actions")
	view.free()
	check(inv.move(water,"bag")=="" and inv.items[water].home=="" and inv.move(water,"unit_2")=="","no extraction address created")
	check(Goods.drink(inv,s.body,inv.items[water].duplicate(true),100)=="" and inv.items[water].ml==400,"physical bottle in cabinet")
	inv.rename_bin("私人","unit_2")
	inv.shift_bin("unit_2",-1)
	check(inv.bin_name("unit_2")=="私人" and inv.sellable(inv.items[water]) and inv.sale_locations()[3]=="unit_2","label is not permission")
	inv.set_bin_enabled("unit_2",false)
	check(not inv.sellable(inv.items[water]) and "unit_2" in inv.sale_locations(true) and "unit_2" not in inv.restock_bins("water"),"disabled cabinet")
	var saved:=inv.dump()
	var trial:=Inventory.new()
	check(trial.restore(JSON.parse_string(JSON.stringify(saved))) and trial.sync_cabinets(s.facilities.units),"round trip")
	check(trial.bin_name("unit_2")=="私人" and trial.sale_locations(true)[3]=="unit_2" and not trial.bin_enabled("unit_2") and trial.items[water].ml==400,"persist order, item state, eligibility")
	var bad:=saved.duplicate(true)
	bad.bin_order[1]="kitchen"
	check(not trial.restore(bad) and trial.items[water].ml==400,"duplicate order rejected")
	for key in ["plan","tier","name"]:
		bad=saved.duplicate(true)
		bad.cabinets.unit_2.erase(key)
		check(not trial.restore(bad) and trial.items[water].ml==400,"missing cabinet field "+key)
	bad=saved.duplicate(true)
	bad.cabinets.unit_2.level=-1
	check(not trial.restore(bad),"stowed stock rejected")
	s.facilities.units.erase("unit_2")
	check(not trial.sync_cabinets(s.facilities.units) and trial.items[water].loc=="unit_2","cannot orphan goods")
	return true

func _priority() -> bool:
	var s=_fixture()
	var inv:Inventory=s.inv
	var a:=inv.add("beef","unit_2",55,"港口")
	var b:=inv.add("soup","unit_1",55,"港口")
	var held:=inv.add("beef","bag",55,"港口")
	inv.hold(held)
	check(inv.restock_bins("beef")==["unit_2","unit_1","kitchen"],"same kind then same main tag then empty")
	check(inv.transfer([held,held],"kitchen",true,s,"bag").moved==1 and inv.held=="" and inv.items[held].loc=="unit_2","single transfer, clear hand")
	check(inv.items[a].x==0 and inv.items[b].x==0,"old stock remains in place")
	var old:Dictionary=inv.items[a].duplicate(true)
	while inv.add("cup","unit_2",50,"港口")!="": pass
	var other:=inv.add("beef","unit_3",55,"港口")
	check(inv.transfer([other],"kitchen",true,s,"unit_3").moved==1 and inv.items[other].loc=="unit_1" and inv.items[a]==old,"full best bin, next available compatible")
	var card:=inv.add("card","unit_1",50,"街角")
	while inv.add("cup","unit_1",50,"港口")!="": pass
	var extra:=inv.add_restock("card",50,"配送")
	check(extra!="" and inv.stack(card).size()==2 and inv.items[extra].loc=="unit_1","stack before finding empty cells")
	var parcel:=inv.add_restock("card",51,"配送")
	check(parcel!="" and inv.items[parcel].loc=="kitchen","quality mismatch falls through")
	inv.set_bin_enabled("kitchen",false)
	var product:=inv.add("water_large","bag",52,"街角")
	var before:=inv.dump()
	check(inv.transfer([product],"kitchen",true,s,"bag").remaining==1 and inv.add_restock("water",50,"配送")=="" and inv.dump()==before,"full cabinets preserve original positions and UID counter")
	inv.set_bin_enabled("kitchen",true)
	inv.shift_bin("unit_1",-1)
	inv.shift_bin("unit_2",-1)
	check(inv.restock_bins("cup")==["unit_1","unit_2","kitchen"],"stable user order for ties")
	var copy:=Inventory.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(inv.dump()))) and copy.stack(card).size()==2,"cabinet stack persists")
	return true

func _last_space() -> bool:
	var s=_fixture()
	var inv:Inventory=s.inv
	inv.set_bin_enabled("kitchen",false)
	inv.set_bin_enabled("unit_1",false)
	while inv.add("cup","unit_2",55,"旧货")!="": pass
	var cells:=inv.occupied("unit_2")
	inv.remove(cells[Vector2i(6,1)])
	inv.remove(cells[Vector2i(6,2)])
	var kept:String=cells[Vector2i(5,1)]
	inv.set_mark([kept],"lock",true)
	var old:Dictionary=inv.items[kept].duplicate(true)
	var can:=inv.add("beef","bag",55,"供应商")
	inv.items[can].cost=55
	var other:=inv.add("water","bag",55,"供应商")
	inv.hold(other)
	var previous:Dictionary=inv.items[other].duplicate(true)
	var result:=inv.transfer([can,other],"kitchen",true,s,"bag")
	check(result.moved==1 and result.remaining==1 and result.reason.contains("空间"),"partial delivery with one compatible gap")
	check(inv.items[can].loc=="unit_2" and inv.items[can].rot%2==1 and inv.purchase_price(can)==55,"rotate into the last vertical gap without reissuing")
	check(inv.items[kept]==old and inv.items[other]==previous and inv.held==other,"failed part retains full pose, price and hand")
	var units:Dictionary=s.facilities.units.duplicate(true)
	units.unit_2.tier=1
	check(not inv.sync_cabinets(units) and inv.capacity("unit_2")==28,"cannot shrink past occupied cells")
	units.unit_2.tier=3
	check(inv.sync_cabinets(units) and inv.capacity("unit_2")==32 and inv.items[kept]==old,"growth leaves old stock in place")
	units.unit_2.level=2
	check(inv.sync_cabinets(units) and not inv.sellable(inv.items[can]) and inv.is_owned_location(inv.items[can].loc),"move full unit out of shop")
	check(inv.restock_bins("water").is_empty() and inv.transfer([other],"kitchen",true,s,"bag").moved==0,"no fallback to display shelves")
	return true

func _materials(s,recipe:Dictionary) -> Array:
	var result:=[]
	for kind in recipe:
		for i in recipe[kind]:
			var uid:String=s.inv.add(kind,"bag",65,"港口")
			check(uid!="","allocate "+kind)
			result.append(uid)
	return result

func _build() -> bool:
	var s:=Session.new()
	s.new_game(123)
	s.flow.stage="trading"
	s.flow.rank=3
	s.market.flags.shop_rank=3
	s.day.day=9
	s.day.cash=5000
	s.level=1
	s.feet=Vector2(732,615)
	var f=s.facilities
	var inv:Inventory=s.inv
	check(f.buy(s,"cabinet")=="" and f.buy(s,"cabinet")!="" and s.day.cash==5000-f.PLANS.cabinet[2],"permanent blueprint")
	var parts:=_materials(s,f.PLANS.cabinet[3])
	var before:=inv.dump()
	for x in [303,390,524,670,773]:
		check(f.place(s,"cabinet",parts,x,1,1,false)!="","keep existing interactions clear")
	check(f.place(s,"cabinet",parts.slice(1),720,1,1,false)!="" and inv.dump()==before,"failed installation consumes nothing")
	for x in [720,472,604]:
		check(f.place(s,"cabinet",parts,x,1,1,false)=="","build wall unit at "+str(x))
		if x!=604: parts=_materials(s,f.PLANS.cabinet[3])
	check(f.units.size()==3 and inv.sale_locations().size()==6,"three independent sale cabinets")
	for id in f.units:
		var area:Rect2=Sites.object_rect(s,id)
		check(area.size==Vector2(52,36) and not area.intersects(Sites.OBJECTS.clock) and not area.intersects(Sites.OBJECTS.shelf) and not area.intersects(Sites.object_rect(s,"till")),"drawer avoids registered hit areas")
	check(f.blocked(s,720,1,1,"rain")!="" and f.blocked(s,472,1,1,"stove")!="","do not double-book approaches")
	var uid:=inv.add("water","unit_1",80,"码头")
	before=inv.dump()
	check(f.stow(s,"unit_1")!="" and f.dismantle(s,"unit_1",true)!="" and inv.dump()==before,"stocked unit may not disappear")
	check(f.rename_unit(s,"unit_1","饮水")=="" and inv.bin_name("unit_1")=="饮水","facility title sync")
	inv.shift_bin("unit_1",-1)
	inv.rename_bin("瓶装水","unit_1")
	parts=_materials(s,f.Catalog.upgrade_cost("cabinet",1))
	check(f.upgrade(s,"unit_1",parts)=="" and inv.capacity("unit_1")==28 and inv.items[uid]==before.items[uid],"upgrade preserves contents")
	check(f.place(s,"unit_1",[],1162,1,1,true)=="" and not inv.sellable(inv.items[uid]) and inv.is_owned_location("unit_1"),"move across retail boundary")
	s.feet.x=1174
	check(f.place(s,"unit_1",[],720,1,1,false)=="" and inv.sale_locations()[2]=="unit_1","move back and preserve priority")
	s.flow.supply_serial=2
	s.flow.deliveries=[{"uid":1,"order":1,"kind":"water","eta":9,"cost":14,"x":0,"y":0,"rot":0},
		{"uid":2,"order":2,"kind":"milk","eta":8,"cost":18,"x":0,"y":0,"rot":0}]
	check(Supply.collect(s,1,true)!="","cannot receive from a distance")
	s.feet.x=preload("res://shop/supplies.gd").DELIVERY_X
	check(Supply.collect(s,1,true)=="" and Supply.collect(s,1,true)!="" and inv.list_at("unit_1").size()==2,"one delivery into prioritized cabinet")
	check(inv.list_at("unit_1").back().cost==14,"retains price")
	for id in inv.sale_locations().slice(2): inv.set_bin_enabled(id,false)
	before=inv.dump()
	check(Supply.collect(s,2,true)!="" and inv.dump()==before and s.flow.deliveries.size()==1,"out of space keeps paid parcel and stock")
	inv.set_bin_enabled("unit_2",true)
	check(Supply.collect(s,2,true)=="" and inv.list_at("unit_2").front().age>0 and s.flow.deliveries.is_empty(),"deferred receipt keeps food age")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var trial:=Session.new()
	check(trial.restore(saved) and trial.inv.bin_name("unit_1")=="瓶装水" and trial.inv.capacity("unit_1")==28 and not trial.inv.bin_enabled("unit_1"),"session round trip")
	var bad:=saved.duplicate(true)
	bad.facilities.units.erase("unit_1")
	check(not Session.new().restore(bad),"cannot load a stocked orphan")
	bad=saved.duplicate(true)
	bad.facilities.units.unit_2.x=720
	check(not Session.new().restore(bad),"overlap rejected on load")
	s.feet.x=732
	for item in inv.list_at("unit_1"): inv.remove(item.id)
	check(f.stow(s,"unit_1")=="" and not inv.is_bin("unit_1") and "unit_1" not in Sites.get_map(s),"empty storage removes address")
	check(f.place(s,"unit_1",[],720,1,1,false)=="" and not inv.bin_enabled("unit_1") and inv.bin_name("unit_1")=="瓶装水" and inv.sale_locations(true)[2]=="unit_1","reinstall restores alias and priority")
	check(f.dismantle(s,"unit_1",true)=="" and not inv.is_bin("unit_1") and not inv.window_layout.has("unit_1_name"),"reclaim materials and drop cabinet metadata")
	return true

func _parcels() -> bool:
	var s:=Session.new()
	s.new_game(214)
	s.flow.stage="trading"
	s.flow.rank=3
	s.market.flags.shop_rank=3
	s.day.day=9
	s.day.cash=5000
	s.level=1
	s.feet=Vector2(preload("res://shop/supplies.gd").DELIVERY_X,615)
	var inv:Inventory=s.inv
	var f=s.flow
	check(Supply.checkout(s,["metal","water","milk"],0)=="" and Supply.checkout(s,["cup"],3)=="","two transactions on one day")
	var rows:Array=f.deliveries
	check(rows[0].order==1 and rows[2].order==1 and rows[3].order==4 and rows[0].x==rows[3].x,"separate boxes share no cells")
	var old:Dictionary=rows[2].duplicate(true)
	var snapshot:=inv.dump()
	var preview:=Supply.preview(s,rows[1])
	check(preview.id=="parcel_2" and preview.ml==500 and preview.proof==0 and preview.cost==Supply.STOCK.water and inv.dump()==snapshot,"preview has bottle state without issue")
	var result:=Supply.collect_many(s,[1,3,1],true)
	check(result.moved==0 and result.remaining==2 and result.reason!="" and f.deliveries.size()==4 and inv.dump()==snapshot,"arrival checks and deduplication")
	s.day.day=11
	inv.set_bin_enabled("kitchen",false)
	result=Supply.collect_many(s,[2,2,3],true)
	check(result.moved==0 and result.remaining==2 and rows[2]==old,"disabled cabinet leaves parcel intact")
	inv.set_bin_enabled("kitchen",true)
	result=Supply.collect_many(s,[1,1,2],true)
	check(result=={"moved":2,"remaining":0,"reason":""} and rows.size()==2 and rows.front()==old,"committed subset keeps remaining positions")
	var milk:=Supply.preview(s,rows.front())
	check(milk.age>0 and milk.age<Goods.LIFE,"age follows arrival")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var restored:=Session.new()
	check(restored.restore(saved) and restored.flow.deliveries.front()==old,"partial box position persists")
	check(Supply.collect(restored,3)=="" and restored.inv.list_at("bag").back().age==milk.age and restored.inv.list_at("bag").back().cost==milk.cost,"preview equals actual age and cost")
	s.day.day=12
	check(Supply.collect(s,3,true).contains("变质") and f.deliveries.front()==old,"expired delivery cannot be stocked")
	check(Supply.collect_many(s,[3,4],false).moved==2 and f.deliveries.is_empty(),"empty boxes are removed")
	check(not inv.stockable(inv.list_at("bag").filter(func(i):return i.kind=="milk").front()),"expired item still cannot be stocked from bag")
	var cart:=[]
	for i in 12: cart.append_array(["metal","wood"])
	var error:=Supply.checkout(s,cart,4)
	check(error=="" and Supply.prepare(s) and f.deliveries.size()==24,"24 pieces fit one order "+error)
	if f.deliveries.size()!=24: return false
	saved=JSON.parse_string(JSON.stringify(s.dump()))
	var broken:=saved.duplicate(true)
	broken.flow.deliveries[1].x=0
	broken.flow.deliveries[1].y=0
	check(not Session.new().restore(broken),"overlap within one parcel rejected")
	broken=saved.duplicate(true)
	broken.flow.deliveries[1].erase("rot")
	check(not Session.new().restore(broken),"partial layout rejected")
	broken=saved.duplicate(true)
	broken.flow.deliveries[1].x=Supply.COLUMNS
	check(not Session.new().restore(broken),"outside box rejected")
	check(restored.restore(saved) and restored.flow.deliveries==f.deliveries,"preserve every slot in a full parcel")
	for missing in [["order"],["x","y","rot","mirror"],["x","y","rot","mirror","order"]]:
		broken=saved.duplicate(true)
		for row in broken.flow.deliveries:
			for key in missing: row.erase(key)
		check(not Session.new().restore(broken),"do not rebuild a partial manifest "+str(missing))
	s.day.day=17
	result=Supply.collect_many(s,[5,7,9,11,13,15,17,19,21,23,25,27,6],false)
	check(result.moved>0 and result.remaining>0 and result.moved+result.remaining==13 and result.reason!="" and f.deliveries.size()==24-result.moved,"partial bulk pickup retains unfitted goods")
	return true

func _run() -> void:
	for test in [_address,_priority,_last_space,_build,_parcels]:
		if not test.call(): check(false,"cabinet scenario aborted")
	print("Cabinets 019 ",checks," checks, ",failed," failed")
	quit(1 if failed or checks<101 else 0)
