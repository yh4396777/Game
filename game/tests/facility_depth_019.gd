extends "res://tests/facilities_ui.gd"
## Writes only to a sandboxed game. All cases end with a sentinel checked by run().
const Stock=preload("res://shop/supplies.gd")
const Session=preload("res://core/session.gd")
const Fluid=preload("res://shop/facility_fluid.gd")
const Guide=preload("res://shop/facility_guidance.gd")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.panel.quiet_motion=true
	for scenario in [_shop,_space,_fluid,_rain,_fixed,_display,_leave,_benches,_cold,_samples,_other_sources,_bed,_uses,_sourcing,_energy,_produce,_water_path,
			_batch_cost,_tray_risk,_fast_water,_site_preview,_process_chain]:
		_reset()
		check(await scenario.call()==true,"scenario did not finish")
	g.queue_free()
	await process_frame
	print("Facility depth 019 ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<70))

func _reset() -> void:
	g.command("new")
	g.panel.clear()
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=7
	s.market.flags.shop_rank=7
	s.day.day=7
	s.day.cash=100000
	for i in 3: s.inv.upgrade_bag()
	_at(1164)

func _at(x:int,level:=1) -> void:
	g.s.feet=Vector2(x,765-150*level)
	g.s.level=level
	g._sync(true)
	g.step(.55)

func _read():
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(g.s.dump()))),"save load")
	return copy

func _picture(label:String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for frame in 3: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+label+".png")==OK,"picture "+label)

func _shows(phrase:String) -> bool:
	return g.panel.card.find_children("*","Label",true,false).any(func(node):return phrase in node.text)

func _shop() -> bool:
	var s=g.s
	var f=s.facilities
	check(Stock.checkout(s,["relic"],0)!="" and not Stock.allowed(s,"relic"),"unlisted supplier")
	s.flow.flags.port=true
	check(Stock.allowed(s,"relic") and Stock.remaining(s,"relic")==1,"story contact")
	var cart:=[]
	for i in 5: cart.append_array(["bottle","packaging","electronic"])
	cart.append("synthetic")
	check(Stock.checkout(s,cart,0)=="" and s.day.cash==99490,"460 goods, 50 freight")
	check(Stock.checkout(s,cart,0)!="" and s.flow.deliveries.size()==16,"single transaction")
	check(Stock.remaining(s,"bottle")==7,"remaining daily quota")
	s.day.day=8
	check(Stock.collect(s,1)!="","no access from room B")
	_at(Stock.DELIVERY_X)
	check(g.world.nearby()=="delivery" and Stock.collect(s,1)=="","physical yard collection")
	check(_read().flow.deliveries.size()==15,"remaining order")
	s.day.day=15
	check(Stock.checkout(s,["water"],16)=="","before strike")
	check(Stock.checkout(s,["tester"],17)=="","electronics market")
	s.day.day+=1
	f.next_day(s,"晴天")
	f.next_day(s,"晴天")
	check(s.flow.deliveries.size()==17 and s.flow.deliveries[15].eta==18 and s.flow.deliveries[16].eta==17,"delay only port order once")
	check(s.flow.deliveries.front().eta==8,"old boxes unaffected")
	g.show_page("facilities","shop")
	hit("facility/go:furniture")
	await _picture("products")
	hit("facility/product:cabinet")
	check(_shows("预计明天送到"),"付款前显示相对送货日")
	await _picture("cabinet-delivery")
	var balance:int=s.day.cash
	s.day.cash=0
	g.show_page("facilities","product:cabinet")
	check(_shows("还差") and g.panel._choices.any(func(b):return b.get_meta("intent","")=="facility/order:cabinet:0" and b.disabled),"shortfall blocks payment with freight included")
	s.day.cash=balance
	g.show_page("facilities","product:cabinet")
	hit("facility/order:cabinet:0")
	check(f.units.has("unit_1") and f.known.is_empty(),"order finished cabinet without blueprint")
	check(f.place(s,"unit_1",[],720,1,1,false)!="","cannot place in transit")
	g.show_page("facilities","pending")
	check(_shows("预计明天送到"),"在途页也从今天算")
	var cash:int=s.day.cash
	check(f.order_product(s,"cabinet",0)!="" and s.day.cash==cash,"stale order cannot pay")
	s.day.day+=1
	g.show_page("supply_log")
	hit("shop/pending")
	hit("facility/place:unit_1")
	check(g.layout.visible,"ordered item enters placement")
	key(KEY_ENTER)
	check(s.inv.is_bin("unit_1") and s.day.cash==cash,"no second charge")
	_at(f.approach(f.units.unit_1))
	check(f.salvage("unit_1").is_empty() and _read().inv.is_bin("unit_1"),"finished item has no unspent refund")
	check(f.stow(s,"unit_1")=="" and f.place(s,"unit_1",[],1162,1,-1,true)=="","free reinstallation")
	_at(1150)
	check(f.dismantle(s,"unit_1",true)=="" and s.day.cash==cash,"no fabricated refund")
	return true

func _space() -> bool:
	var s=g.s
	var f=s.facilities
	check(f.buy(s,"third_plus",true)!="" and s.day.cash==100000,"must own adjacent space")
	for key in ["base","base_plus","third","third_plus","ground","up","yard","roof"]:
		check(f.buy(s,key,true)=="" and f.buy(s,key,true)!="","single purchase "+key)
	check(C.room(1,1251)=="b" and C.room(1,1430)=="yard","expansion id not room id")
	for key in ["rug","sconce","sofa","plant","poster","wallpaper","boards","table","pendant"]:
		check(f.order_product(s,key,f.serial)=="","order "+key)
	s.day.day+=1
	for n in [1,2,3,6,7]:
		check(f.place(s,"unit_%d"%n,[],808,2,1,false)=="","shared projections "+str(n))
	check(f.place(s,"unit_9",[],860,2,1,false)=="","pendant beside wall light")
	_at(747,2)
	await _picture("layers")
	check(f.place(s,"unit_4",[],808,2,-1,false)!="","floor solids cannot overlap")
	check(f.place(s,"unit_5",[],808,2,-1,false)!="","wall solids cannot overlap")
	check(f.place(s,"unit_8",[],1089,2,-1,false)!="","landing must be clear")
	check(f.place(s,"unit_8",[],1430,1,-1,true)=="","yard extension")
	var copy=_read()
	check(copy.facilities.units.size()==10,"decor and roof persist")
	check(f.buy(s,"purifier")=="","unlocked")
	check(f.place(s,"purifier",supply(C.PLANS.purifier[3]),1155,1,1,false)=="","mount")
	_at(1167)
	check(f.upgrade(s,"unit_10",supply(C.upgrade_cost("purifier",1)))=="","equal footprint")
	var parts:=supply(C.upgrade_cost("purifier",2))
	var before:Dictionary=s.inv.dump()
	check(f.upgrade(s,"unit_10",parts)!="" and before==s.inv.dump(),"larger upgrade cannot intrude into stairwell")
	return true

func _fluid() -> bool:
	var s=g.s
	var f=s.facilities
	check(f.buy(s,"distiller")=="" and f.place(s,"distiller",supply(C.PLANS.distiller[3]),1164,1,1,false)=="","distiller")
	var ids:=supply({"raw":3,"energy":1,"empty_bottle":1})
	var a:Dictionary=s.inv.items[ids[0]]
	var b:Dictionary=s.inv.items[ids[1]]
	a.ml=200
	b.ml=200
	var q:=Fluid.quote(s.inv,"distill",1,ids.slice(0,2))
	check(q.total==400 and "600" in q.error,"display mL shortfall")
	b.ml=500
	var before:Dictionary=s.inv.dump()
	var doses:={ids[0]:100,ids[1]:400}
	for n in ids.size(): s.inv.items[ids[n]].cost=[7,5,5,7,12][n]
	before=s.inv.dump()
	check(f.start(s,"unit_1","distill",ids.slice(0,4),doses)!="" and s.inv.dump()==before,"not enough empty vessels")
	s.inv.held=ids[0]
	g.show_page("facilities","use:unit_1")
	hit("facility/fill:unit_1:distill")
	check(g.panel.arg.contains(ids[0]),"partially filled hand")
	for uid in ids.slice(1): hit("facility/slot:"+uid)
	for uid in doses: g.command("facility/dose:%s:%d"%[uid,doses[uid]])
	await _picture("mixture")
	hit("facility/commit:unit_1")
	check(s.inv.items[ids[0]].ml==100 and s.inv.items[ids[1]].ml==100 and s.inv.held==ids[0],"partial source and hand preserved")
	check(f.units.unit_1.batch.vessels==[ids[4],ids[2]],"explicit empty and exhausted source used once")
	check(f.units.unit_1.batch.basis==31 and a.cost==4 and b.cost==1,"partial costs and remaining bottle costs total 36")
	s.day.day+=1
	f.next_day(s,"晴天")
	var copy=_read()
	check(copy.facilities.claim(copy,"unit_1")=="" and copy.inv.count_kind("distilled")==2,"one batch")
	check(copy.inv.items[ids[2]].proof==0 and copy.inv.items[ids[4]].kind=="distilled","output invalidates old proof")
	check(copy.inv.items[ids[2]].cost+copy.inv.items[ids[4]].cost==31,"water cost survives save and bottle reuse")
	check(f.claim(s,"unit_1")=="","collect before cooking")
	var stove:=_build_at("stove",1212)
	_at(1218)
	var meat:=supply({"meat":1})
	s.inv.held=ids[4]
	g.show_page("facilities","use:"+stove)
	hit("facility/fill:"+stove+":soup")
	check(g.panel.arg.contains(ids[4]),"distilled water can feed the next recipe")
	hit("facility/slot:"+meat.front())
	hit("facility/commit:"+stove)
	check(s.inv.held=="" and not s.inv.items.has(ids[4]) and s.inv.items.has(ids[2]),"one bottle used exactly once")
	_at(1164)
	var mix:=supply({"raw":2,"energy":1,"empty_bottle":1})
	for n in mix.size(): s.inv.items[mix[n]].cost=[11,13,3,5][n]
	check(Fluid.Goods.pour(s.inv,s.inv.items[mix[0]],s.inv.items[mix[3]],500)=="","manually rebottle before processing")
	check(f.start(s,"unit_1","distill",mix.slice(1))=="","start from a paid refill")
	check(f.units.unit_1.batch.basis==32 and not s.inv.items[mix[0]].has("cost"),"paid refill, empty vessel and energy count once")
	check(_read().facilities.units.unit_1.batch.basis==32,"refill basis survives reload")
	return true

func _rain() -> bool:
	var s=g.s
	var f=s.facilities
	check(f.buy(s,"rain")=="" and f.place(s,"rain",supply(C.PLANS.rain[3]),1164,1,1,false)=="","rain")
	check(f.start(s,"unit_1","catch",[])=="","start")
	s.day.day+=1
	f.next_day(s,"酸雨")
	check(f.units.unit_1.batch.paused,"paused")
	s.day.day+=1
	f.next_day(s,"雨天")
	var b:Dictionary=f.units.unit_1.batch
	s.power.energy=1
	g.show_page("facilities","use:unit_1")
	hit("facility/test_rain:unit_1:%d:1000"%b.last)
	check(s.power.energy==0 and b.proof==3 and f.test_rain(s,"unit_1",b.last,1000)=="","one charge for stored rain")
	await _picture("cistern")
	g.panel.clear()
	var first=_read()
	check(first.facilities.claim(first,"unit_1")=="" and first.inv.list_at("bag").all(func(item):return item.proof==3),"tested contents bottled before next storm")
	f.next_day(s,"暴雨")
	check(b.ml==1000 and b.proof==3,"reload cannot reroll")
	s.day.day+=1
	f.next_day(s,"暴雨")
	check(b.ml==2000 and b.proof==0 and is_equal_approx(b.quality,38.5),"weighted mixture")
	check(f.test_rain(s,"unit_1",b.last,2000)!="" and b.proof==0,"no free retest")
	check(first.inv.list_at("bag").all(func(item):return item.proof==3 and item.quality==42.),"previously bottled water unaffected")
	s.day.day+=1
	f.next_day(s,"雨天")
	check(b.ml==2000 and is_equal_approx(b.quality,38.5),"capacity stops rain")
	check(s.market._scheduled(s).any(func(row):return row.kind=="rainwater" and row.count==4),"rain forecast matches collection")
	var copy=_read()
	check(copy.facilities.claim(copy,"unit_1")=="" and copy.inv.count_kind("rainwater")==4,"storage claim")
	return true

func _fixed() -> bool:
	var s=g.s
	s.trade.clues.number=2
	var f=s.facilities
	_at(524)
	var counter=g.world.closeup
	check(counter.visible and counter._pins.has("counter_phone"),"desk phone projection")
	var dimensions:Vector2=counter.CASE_FACE.size*counter._unit(counter.CASE_Z)
	check(dimensions.x>=4 and dimensions.x<=5 and dimensions.y>=2.3 and dimensions.y<=2.6 and is_equal_approx(counter.GLASS-counter.CASE_Z,.3),"thin case physical dimensions")
	for x in [764,1087]:
		check(counter.target(counter.projected(counter._point(x,345,counter.CASE_Z)))=="shelf","case edges clickable")
	await _picture("phone")
	click(counter._pins.counter_phone)
	check(g.panel.page=="phone","same dial")
	g.panel.clear()
	for id in ["till","shelf"]:
		_at(524 if id=="till" else 773)
		var point:Vector2=counter._pins.till if id=="till" else g.world.stage.to_global(g.world.pin(id))
		click(point,MOUSE_BUTTON_RIGHT)
		check(g.panel.arg=="fixed:"+id,"near right click "+id)
		hit("facility/fill:"+id+":upgrade")
		var parts:=supply(C.upgrade_cost(id,1))
		g.show_page("facilities","fill:"+id+":upgrade")
		for uid in parts: hit("facility/slot:"+uid)
		hit("facility/commit:"+id)
		check(f.fixed_levels[id]==2 and f.upgrade_fixed(s,id,parts)!="","fixed single upgrade "+id)
		g.panel.clear()
	check(_read().facilities.fixed_levels==f.fixed_levels,"fixed save")
	return true

func _display() -> bool:
	var s=g.s
	var f=s.facilities
	check(s.inv.shelves==5 and f.sections(s.inv).size()==8,"four visible shelves")
	check(f.Display.density(1,4)==1 and f.Display.density(1,3)==2 and f.Display.density(2,3)==3,"ceil before threshold")
	var beef:String=s.inv.add("beef","shelf",70,"自有")
	var water:String=s.inv.add("water","shelf",70,"自有")
	var cup:String=s.inv.add("cup","shelf",70,"自有")
	_at(524)
	var bays:Array=g.world.closeup._bays
	check(bays[0].symbols==["食品","饮水"] and bays[0].density==3 and bays[1].symbols==["日用品"],"opening models follow real stock")
	await _picture("opening_goods")
	s.inv.remove(beef)
	_at(524)
	bays=g.world.closeup._bays
	check(bays[0].symbols==["饮水"] and bays[0].density==2 and bays[1].symbols==["日用品"],"sold item leaves display")
	await _picture("sold_goods")
	s.inv.remove(water)
	s.inv.remove(cup)
	var bottle:String=s.inv.add("water_small","shelf",70,"自有")
	var section:Dictionary=f.sections(s.inv).front()
	check(section.tag=="饮水" and section.density==2,"shelf identity")
	s.inv.items[bottle].ml=121
	check(f.sections(s.inv).front()==section,"less volume same area")
	var apple:String=s.inv.add("apple","shelf",70,"自有")
	check(f.sections(s.inv).front().tag=="饮水","equal area keeps previous")
	var clone=_read()
	check(clone.facilities.sections(clone.inv).front().tag=="饮水","tie survives reload")
	s.inv.remove(bottle)
	check(f.sections(s.inv).front().tag=="水果","sell one product")
	check(s.inv.move(apple,"shelf",0,4)=="" and f.sections(s.inv).all(func(b):return b.density==0),"closed storage not projected")
	_at(773)
	for tier in [1,2]:
		check(f.upgrade_fixed(s,"shelf",supply(C.upgrade_cost("shelf",tier)))=="","display upgrade")
		check(f.sections(s.inv).size()==8+tier*2,"more sections")
	check(_read().inv.shelves==7,"last storage row persists")
	return true

func _leave() -> bool:
	var s=g.s
	_at(524)
	var parts:=supply(C.upgrade_cost("till",1))
	g.show_page("facilities","fill:till:upgrade")
	hit("facility/slot:"+parts.front())
	_at(1100)
	await process_frame
	await process_frame
	check(not g.panel.visible and s.inv.items.has_all(parts),"walk away releases draft")
	return true

func _build_at(key:String,x:int,level:=1) -> String:
	var s=g.s
	var f=s.facilities
	if not f.known.has(key): check(f.buy(s,key)=="","blueprint "+key)
	var err:String=f.place(s,key,supply(C.PLANS[key][3]),x,level,1,false)
	check(err=="","build "+str(x)+" "+key+" "+err)
	return "unit_%d"%f.serial

func _benches() -> bool:
	var s=g.s
	var f=s.facilities
	for room in [["a",833,1],["b",1128,1],["c",475,2],["d",713,2]]:
		for n in 5:
			var x:int=room[1]+n*(49 if room[0]=="d" else 23)
			var id:=_build_at(["stove","bench","mill","test_station","power"][n],x,room[2])
			if not f.units.has(id): return false
			_at(f.approach(f.units[id]),room[2])
			check(C.room(room[2],x)==room[0] and f.near(s,id),"reachable bench "+str(room[0]))
			check(g.world.nearby()==id,"E target %s got %s"%[id,g.world.nearby()])
	_at(1000)
	await _picture("benches")
	check(_read().facilities.units.size()==20,"five standard stations in A B C D")
	return true

func _cold() -> bool:
	var s=g.s
	var f=s.facilities
	var cold:=_build_at("chiller",472)
	var display:=_build_at("cold_case",604)
	var metal:=_build_at("locker",722)
	check(s.inv.capacity(cold)==16 and s.inv.capacity(display)==16 and s.inv.capacity(metal)==48,"distinct dimensions")
	check(cold in s.inv.restock_bins("milk") and display not in s.inv.restock_bins("milk"),"display manual")
	check(cold not in s.inv.restock_bins("wood") and s.inv.add("wood",cold,22,"自有")=="","no wood in fridge")
	var dairy:String=s.inv.add("milk",display,65,"自有")
	var other:String=s.inv.add("milk",metal,65,"自有")
	var cold_milk:String=s.inv.add("milk",cold,65,"自有")
	check(dairy!="" and cold_milk!="" and other!="" and s.inv.sellable(s.inv.items[dairy]),"goods manually displayed")
	_at(484)
	await _picture("refrigerators")
	check(f.upgrade(s,cold,supply(C.upgrade_cost("chiller",1)))=="" and s.inv.capacity(cold)==20 and s.inv.items[cold_milk].loc==cold,"upgrade retains goods")
	check(s.inv.add("juice",cold,60,"自有")!="" and s.inv.add("beer",cold,60,"自有")!="","expanded compatibility")
	s.power.energy=2
	f.Goods.overnight(s.inv,9,f.cooling(s))
	check(s.power.energy==0 and s.inv.items[other].age==840 and s.inv.items[dairy].age==420 and s.inv.items[cold_milk].age==210,"unpowered ordinary, cold and advanced")
	check(f.cooling(s).is_empty(),"no energy no cooling")
	var copy=_read()
	check(copy.inv.capacity(cold)==20 and copy.inv.items[dairy].loc==display,"cold display persists")
	return true

func _samples() -> bool:
	var s=g.s
	var id:=_build_at("test_station",1164)
	_at(1170)
	var bottles:=supply({"water":6})
	s.power.energy=4
	s.inv.items[bottles[0]].proof=3
	g.show_page("facilities","use:"+id)
	check(g.panel.card.has_meta("water_table"),"open directly on the tray")
	g.command("facility/sample_page:"+id)
	var selected:Dictionary=g.panel.get_meta("test_selection",{})
	check(selected.size()==4 and not selected.has(bottles[0]) and selected.has(bottles[4]),"precise samples skip capacity")
	await _picture("tests")
	s.inv.items[bottles[2]].ml-=1
	hit("facility/verify:"+id)
	check(g.panel.get_meta("test_selection",{}).is_empty() and s.power.energy==4,"stale draft refunded")
	g.command("facility/sample_page:"+id)
	hit("facility/verify:"+id)
	check(s.power.energy==0 and s.inv.items[bottles[4]].proof==3 and s.inv.items[bottles[5]].proof==0,"one charge per actual reading")
	return true

func _other_sources() -> bool:
	var s=g.s
	var f=s.facilities
	var money:int=s.day.cash
	check(f.redeem(s,"test_station")!="" and f.redeem(s,"packer")!="","sources not yet open")
	s.flow.flags.merge({"reply":1,"port":true,"asked_port":true},true)
	var report:String=s.inv.add("lab_record","bag",50,"旧磅房")
	for key in ["test_station","packer"]:
		g.show_page("facilities","plan:"+key)
		hit("facility/redeem:"+key)
		check(f.known.has(key) and f.redeem(s,key)!="" and s.day.cash==money,"source unlock once "+key)
	check(s.inv.items.has(report) and _read().facilities.known.has_all(["test_station","packer"]),"original stays in bag")
	return true

func _sourcing() -> bool:
	var s=g.s
	g.panel.set_meta("cart",[])
	s.flow.rank=1
	check(Guide.source(s,{"metal":2},[]).is_empty(),"no supplier at rank one")
	s.flow.rank=7
	var id:=_build_at("distiller",1164)
	var inventory_item:String=s.inv.add("raw","shelf",50,"备货")
	check(inventory_item!="","raw water on display")
	_at(1164)
	g.show_page("facilities","use:"+id)
	hit("facility/fill:"+id+":distill")
	g.command("facility/next")
	check(g.world.goal=="" and _shows("主陈列柜") and s.inv.items[inventory_item].loc=="shelf","已有原料只提示柜名，不代拿、不代购")
	s.inv.remove(inventory_item)
	var ids:=supply({"raw":1})
	_at(1164)
	g.show_page("facilities","use:"+id)
	hit("facility/fill:"+id+":distill")
	hit("facility/slot:"+ids[0])
	var choice:String=g.panel.arg
	await _picture("equipment-missing")
	hit("facility/next")
	var cart:Array=g.panel.get_meta("cart",[])
	check(g.panel.page=="cart" and cart.count("raw")==1 and cart.count("energy")==1,"minimal order after partial selection")
	key(KEY_ESCAPE)
	check(g.panel.arg==choice and g.panel.arg.contains(ids[0]),"back from cart keeps selection")
	hit("facility/next")
	var cash:int=s.day.cash
	var total:=Stock.cost(cart)+Stock.FREIGHT
	hit("checkout/"+str(s.flow.supply_serial))
	check(s.day.cash==cash-total and not g.panel.has_meta("facility_cart_back"),"existing checkout charges once and clears return target")
	if s.flow.deliveries.is_empty(): return false
	var next:=Guide.source(s,{"raw":1,"energy":1},[])
	check(next.get("label","").contains("在途") and not next.has("cart"),"paid shipment covers this recipe")
	s.day.day=s.flow.deliveries[0].eta
	g._sync(true)
	g.show_page("facilities",choice)
	g.command("facility/next")
	check(g.world.goal=="" and _shows("一楼配送箱"),"到货只留下配送箱位置，待玩家自行前往")
	return true

func _energy() -> bool:
	var s=g.s
	var f=s.facilities
	var station:=_build_at("test_station",1164)
	var power:=_build_at("power",1187)
	var ids:=supply({"cell":2,"energy":1})
	var water:=supply({"water":1})
	s.inv.items[ids[0]].marked=true
	s.inv.items[ids[2]].marked=true
	s.power.energy=0
	_at(1187)
	g.show_page("facilities","use:"+power)
	hit("facility/fill:"+power+":power")
	hit("facility/select:"+power)
	check(g.panel.arg.contains(ids[1]) and not g.panel.arg.contains(ids[0]) and not f.units[power].batch,"safe selection with no auto-commit")
	hit("facility/commit:"+power)
	check(s.inv.items.has(ids[0]) and not s.inv.items.has(ids[1]),"reserved cell left alone")
	s.day.day+=1
	f.next_day(s,"晴天")
	_at(1187)
	g.show_page("facilities","owned")
	var installed:Array=g.panel.card.find_children("*","Label",true,false).filter(func(l):return l.has_meta("installed_unit"))
	var pickup:int=installed.find_custom(func(l):return l.get_meta("installed_unit")==power)
	var idle:int=installed.find_custom(func(l):return l.get_meta("installed_unit")==station)
	check(pickup>=0 and pickup<idle and g.panel._choices.all(func(b):return not str(b.get_meta("intent","")).begins_with("facility/locate:")),"先列待取，安装簿不提供代走")
	g.show_page("facilities","use:"+power)
	hit("facility/claim:"+power)
	await _picture("energy-coupon")
	check(s.power.energy==0 and s.inv.count_kind("energy")==2,"energy voucher not automatically spent")
	_at(1164)
	g.show_page("facilities","use:"+station)
	check(g.panel._choices.all(func(b):return b.get_meta("intent","")!="facility/verify:"+station),"no payment before a bottle is chosen")
	hit("facility/sample:"+station+":"+water[0])
	await _picture("energy-deficit")
	hit("facility/charge:"+station)
	check(s.power.energy==5 and s.inv.items.has(ids[2]) and s.inv.count_kind("energy")==1,"only unmarked energy charged")
	check(g.panel.get_meta("test_selection",{}).has(water[0]),"still inspecting selected bottle")
	hit("facility/verify:"+station)
	check(s.power.energy==4 and s.inv.items[water[0]].proof==3,"test consumes exactly one point")
	return true

func _produce() -> bool:
	var s=g.s
	var f=s.facilities
	var id:=_build_at("stove",1164)
	var stock:=supply({"grain":2})
	_at(1164)
	g.show_page("facilities","use:"+id)
	hit("facility/fill:"+id+":bread")
	key(KEY_ENTER)
	check(g.panel.arg.contains(stock[1]),"keyboard preselects a complete batch")
	key(KEY_ESCAPE)
	check(not f.units[id].batch and s.inv.items.has(stock[1]),"cancel leaves selected ingredients in bag")
	hit("facility/fill:"+id+":bread")
	hit("facility/select:"+id)
	hit("facility/commit:"+id)
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities","use:"+id)
	hit("facility/claim:"+id)
	await _picture("sell-bread")
	g.command("facility/next")
	check(g.world.goal=="" and _shows("主陈列柜") and s.inv.list_at("bag").filter(func(i):return i.kind=="bread" and s.inv.sellable(i)).size()==2,"direct sale or optional display after pickup")
	return true

func _walk_to_unit(target:String) -> void:
	var unit:Dictionary=g.s.facilities.units[target]
	var at:Vector2=g.s.feet
	var start:String=g.panel.arg
	check(_shows(unit.name+" · "+C.room_name(unit.level,unit.x)) and g.panel._choices.all(func(b):return b.get_meta("intent","")!="facility/next"),"列明下道工序的机器和房间，不提供代走")
	g.command("facility/next")
	check(g.world.goal=="" and g.s.feet==at and g.panel.arg==start,"旧命令不能离开机器")
	key(KEY_ESCAPE)
	check(not g.panel.visible and preload("res://tests/shop_gesture.gd").walk(g,target),"离开工位自己走到 "+unit.name)
	key(KEY_E)
	check(g.panel.page=="facilities" and g.panel.arg=="use:"+target,"靠近才操作 "+unit.name)

func _water_path() -> bool:
	var s=g.s
	var f=s.facilities
	var rain:=_build_at("rain",1164)
	var filter:=_build_at("strain",855)
	_at(1164)
	s.day.day+=1
	f.next_day(s,"雨天")
	g.show_page("facilities","use:"+rain)
	hit("facility/claim:"+rain)
	_walk_to_unit(filter)
	hit("facility/fill:"+filter+":strain")
	hit("facility/select:"+filter)
	hit("facility/commit:"+filter)
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities","use:"+filter)
	hit("facility/claim:"+filter)
	await _picture("water-raw")
	hit("facility/next")
	check(g.panel.arg=="plan:distiller" and s.inv.count_kind("raw")==2,"filter leads to treatment, without automatic blueprint purchase")
	return true

func _batch_cost() -> bool:
	var s=g.s
	var f=s.facilities
	var id:=_build_at("packer",1164)
	var ids:=supply(C.LINES.pack[0])
	for uid in ids: s.inv.items[uid].cost=Stock.STOCK[s.inv.items[uid].kind]
	_at(1164)
	g.show_page("facilities","use:"+id)
	hit("facility/fill:"+id+":pack")
	hit("facility/select:"+id)
	await _picture("packing-cost")
	hit("facility/commit:"+id)
	var tray:Dictionary=f.tray(s,id)
	check(tray.basis==43 and tray.out.paste==4 and tray.life==15,"one 43 G batch of four sealed servings")
	var incomplete:Dictionary=f.dump()
	incomplete.units[id].batch.erase("basis")
	check(not f.restore(incomplete) and f.tray(s,id)==tray,"reject a missing cost basis without changing the completed batch")
	for field in ["fixed_levels","shelf_labels","tracked"]:
		incomplete=f.dump()
		incomplete.erase(field)
		check(not f.restore(incomplete) and f.tray(s,id)==tray,"reject missing facility state "+field)
	for bad in [-1,0.5,3000000000,"1",true]:
		var broken:Dictionary=f.dump()
		broken.units[id].batch.basis=bad
		check(not f.restore(broken) and f.tray(s,id)==tray,"reject invalid batch basis atomically")
	var reload=_read()
	check(reload.facilities.tray(reload,id)==tray,"cost and ready food survive save")
	hit("facility/claim:"+id)
	var costs:=[]
	for item in s.inv.list_at("bag"):
		if item.kind=="paste":
			costs.append(item.cost)
			check(s.inv.purchase_price(item.id)==-1,"material basis is not an acquisition quote")
			s.inv.remove(item.id)
	costs.sort()
	check(costs==[10,11,11,11],"rounding remainder assigned once")
	var other:=_build_at("reclaim",1187)
	_at(1187)
	var part:String=supply({"scrap_radio":1})[0]
	s.inv.items[part].cost=1
	check(f.start(s,other,"radio",[part])=="","one input for mixed products")
	s.day.day+=1
	f.next_day(s,"晴天")
	check(f.claim(s,other)=="","mixed tray can be collected")
	var split:=[]
	for item in s.inv.list_at("bag"):
		if item.kind in ["wire","coil"]: split.append(item.cost)
	split.sort()
	check(split==[0,1],"zero shares are preserved across different outputs")
	return true

func _tray_risk() -> bool:
	var s=g.s
	var f=s.facilities
	var id:=_build_at("stove",1164)
	var cold:=_build_at("chiller",855)
	s.power.energy=1
	_at(1164)
	check(f.start(s,id,"soup",supply(C.LINES.soup[0]))=="","cook perishable tray")
	for n in 2:
		s.day.day+=1
		f.next_day(s,"晴天")
	check(f.tonight(s).get("expiring")==1 and f.tray(s,id).life==1,"warn about the last night")
	g.show_page("facilities","use:"+id)
	await _picture("soup-expiring")
	var copy=_read()
	check(copy.facilities.claim(copy,id)=="" and copy.inv.list_at("bag").all(func(i):return i.kind!="soup" or i.age==840),"preview agrees with actual freshness at release")
	check(Guide.after_claim(copy,"soup",true).get("target")==cold,"prioritize a powered cold cabinet for vulnerable food")
	copy.power.energy=0
	check(Guide.after_claim(copy,"soup",true).get("target")!=cold,"do not recommend an unpowered cabinet")
	check(s.inv.room_for("meal",cold).contains("二级") and s.inv.room_for("grain_seed",cold).contains("三级") and s.inv.room_for("metal",cold).contains("普通储物柜"),"cold cabinet gives a destination specific to the object")
	s.day.day+=1
	f.next_day(s,"晴天")
	check(f.tray(s,id).spoiled and f.tonight(s).get("spoiled")==1 and not f.forecast(s,id),"expired tray does not count as incoming")
	check(Guide.source(s,{"soup":1},[]).get("target","")!=id,"do not send players to spoiled food")
	g.show_page("facilities","use:"+id)
	await _picture("soup-spoiled")
	hit("facility/discard:"+id)
	key(KEY_ESCAPE)
	check(g.panel.arg=="use:"+id and f.units[id].batch,"cancel leaves tray alone")
	hit("facility/discard:"+id)
	hit("facility/empty:"+id+":"+str(int(f.units[id].batch.finished)))
	check(not f.units[id].batch and s.inv.count_kind("soup")==0,"confirmed discard frees the tray without a bag slot")
	return true

func _fast_water() -> bool:
	var s=g.s
	var f=s.facilities
	var id:=_build_at("distiller",1164)
	_at(1164)
	for tier in [1,2]: check(f.upgrade(s,id,supply(C.upgrade_cost("distiller",tier)))=="","tank upgrade")
	var input:=supply(C.recipe("distill",3).need)
	s.power.energy=1
	check(f.start(s,id,"distill",input)=="" and f.boost(s,id)!="" and s.power.energy==1 and f.units[id].batch.left==1,"insufficient energy leaves batch running")
	s.power.energy=3
	g.show_page("facilities","use:"+id)
	await _picture("distiller-boost")
	hit("facility/boost:"+id)
	check(f.tray(s,id).out.distilled==4 and s.power.energy==1 and f.boost(s,id)!="","boost spends two points once")
	var copy=_read()
	check(copy.facilities.claim(copy,id)=="" and copy.inv.count_kind("distilled")==4,"accelerated batch survives reload")
	for item in copy.inv.list_at("bag"):
		if item.kind=="distilled": check(item.proof==0 and item.id in input and item.cost==0,"original bottles, no free proof, zero basis")
	return true

func _site_preview() -> bool:
	var s=g.s
	var f=s.facilities
	var id:=_build_at("purifier",1155)
	_at(1167)
	check(f.upgrade(s,id,supply(C.upgrade_cost("purifier",1)))=="","tier two fits")
	g.show_page("facilities","manage:"+id)
	hit("facility/fill:"+id+":upgrade")
	check(g.panel._choices.any(func(b):return b.get_meta("intent","")=="facility/place:"+id),"discover space conflict before shopping")
	await _picture("upgrade-site")
	hit("facility/place:"+id)
	var at:Vector2i=g.layout.sites[g.layout.current]
	check(g.layout.visible and f.blocked(s,at.x,at.y,1,id,3)=="","preview fits the next upgrade")
	key(KEY_ESCAPE)
	check(f.units[id].x==1155 and g.panel.arg=="fill:"+id+":upgrade","return to upgrade without moving")
	for large in [false,true]:
		g.panel.large_type=large
		g.show_page("facilities","quote:yard")
		await _picture("yard-"+str(large))
		key(KEY_ESCAPE)
		check(not f.expansions.has("yard"),"inspect yard terms without buying")
	g.panel.large_type=false
	return true

func _process_chain() -> bool:
	var s=g.s
	var f=s.facilities
	var grow:=_build_at("grow",1164)
	var stove:=_build_at("stove",855)
	_at(1164)
	var input:=supply(C.LINES.grain[0])
	for uid in input: s.inv.items[uid].cost=Stock.STOCK[s.inv.items[uid].kind]
	check(f.start(s,grow,"grain",input)=="","sow grain")
	g.show_page("facilities","use:"+grow)
	check(_shows("预计 3 天后完成") and not _shows("日照后品质") and not _shows("品质 "), "播种后只显示工期，不报收成分数")
	await _picture("grain-time")
	for n in 3:
		s.day.day+=1
		f.next_day(s,"晴天")
		if n==1:
			g.show_page("facilities","use:"+grow)
			check(_shows("预计明天完成"),"剩余完工时间随日历变化")
	g.show_page("facilities","use:"+grow)
	hit("facility/claim:"+grow)
	await _picture("grain-route")
	_walk_to_unit(stove)
	key(KEY_ESCAPE)
	var grain:Array=f.available(s,{"grain":2})
	check(f.start(s,stove,"bread",grain)=="","use two shares in a second recipe")
	s.day.day+=1
	f.next_day(s,"晴天")
	check(f.claim(s,stove)=="","collect processed bread")
	var total:=0
	for item in s.inv.list_at("bag"):
		if item.kind in ["bread","grain"]: total+=int(item.cost)
	check(total==Stock.STOCK.grain_seed+Stock.STOCK.water,"no cost created or lost after two stages")
	return true

func _bed() -> bool:
	var s=g.s
	var f=s.facilities
	for key in ["cot","neon","statue"]:
		check(f.order_product(s,key,f.serial)=="","order "+key)
	s.day.day+=1
	for key in ["unit_1","unit_2","unit_3"]:
		check(f.place(s,key,[],798 if key!="unit_3" else 886,2,1,false)=="","install "+key)
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	_at(810,2)
	await _picture("cot")
	check(g.world.nearby()=="unit_1","bed in reach")
	key(KEY_E)
	check(g.panel.page=="sleep","cot opens sleep confirmation")
	key(KEY_ESCAPE)
	check(s.day.day==8,"cancel sleep")
	key(KEY_E)
	g.command("settle")
	check(s.day.day==9,"sleep once in movable bed")
	for frame in 240:
		if not g.overnight.visible: break
		g.step(1./60.)
	check(not g.overnight.visible and s.level==2 and s.feet==Vector2(284,465) and g.world.player.position==s.feet,"wake upstairs after sleeping on a cot")
	return true

func _uses() -> bool:
	var s=g.s
	var f=s.facilities
	var table:=_build_at("equipment",1164)
	_at(1170)
	for line in ["airgun","pellets"]:
		check(f.start(s,table,line,supply(C.LINES[line][0]))=="","start "+line)
		for step in C.LINES[line][2]:
			s.day.day+=1
			f.next_day(s,"晴天")
		check(f.claim(s,table)=="","claim "+line)
	var gun:String=s.inv.list_at("bag").filter(func(i):return i.kind=="slug_pistol").front().id
	check(s.inv.sellable(s.inv.items[gun]) and s.inv.equip(gun)=="" and not s.inv.sellable(s.inv.items[gun]) and s.inv.count_kind("pellet")==4,"equipped production item excluded from sale")
	var cooker:=_build_at("stove",1200)
	_at(1206)
	check(f.start(s,cooker,"soup",supply(C.LINES.soup[0]))=="","cook")
	s.day.day+=1
	f.next_day(s,"晴天")
	check(f.claim(s,cooker)=="","claim soup")
	var soup:Dictionary=s.inv.list_at("bag").filter(func(i):return i.kind=="soup").front()
	check(f.Goods.eat(s.inv,s.body,soup.duplicate(true))=="" and not s.inv.items.has(soup.id) and s.inv.count_kind("soup")==1,"eat one, keep the other")
	var greenhouse:=_build_at("grow",860,2)
	_at(872,2)
	var seeds:=supply(C.LINES.herbs[0])
	check(f.start(s,greenhouse,"herbs",seeds)!="" and s.inv.items.has_all(seeds),"variety locked")
	check(f.upgrade(s,greenhouse,supply(C.upgrade_cost("grow",1)))=="" and f.start(s,greenhouse,"herbs",seeds)=="","enhanced planter")
	for n in 3:
		s.day.day+=1
		f.next_day(s,"晴天")
	check(f.claim(s,greenhouse)=="" and s.inv.count_kind("vegetable")==4,"plant output available for food")
	return true
