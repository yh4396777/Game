extends SceneTree
## T18, T30, T54–59. Exercise the actual session, inventory, UI confirmation
## and JSON snapshot together. No save files or player settings are touched.
const Session=preload("res://core/session.gd")
const Pack=preload("res://ui/pack_panel.gd")
const ThemeInk=preload("res://ui/theme.gd")
const Goods=preload("res://pack/consumables.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if ok: return
	failures+=1
	push_error(label)

func make(area:="",date:=2):
	var s=Session.new()
	s.start(9357)
	s.day.day=date
	s.day.hour=18
	s.day.cash=5000
	s.day.shop="closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	for site in s.harbor.STREET_DOORS: s.harbor.shortcuts[site]=true
	if area!="": check(s.enter(area)=="","enter "+area)
	return s

func reload(s):
	var other=Session.new()
	if other.restore(JSON.parse_string(JSON.stringify(s.dump()))):
		check(true,"JSON snapshot")
		return other
	check(false,"rejected "+str(s.harbor.area)+" day "+str(s.day.day))
	return s

func next(s,day:int,area:="") -> void:
	if s.away(): s.finish(true)
	s.day.day=day
	s.day.hour=18
	s.flow.acknowledged=day
	s.day.raid="fresh"
	s.harbor.morning(s)
	if area!="": check(s.enter(area)=="","next night "+area)

func turn(s,target:String,x:int,level:=1) -> void:
	s.feet=Vector2(x,765-150*level)
	s.level=level
	s.harbor.cross(s,"to_"+target)
	check(s.harbor.area==target,"cross "+target)

func boxes() -> void:
	var s=make("apartment")
	var boxed:Dictionary=s.inv.list_at("fridge")[0]
	var spare:String=s.inv.list_at("tools")[0].id
	check(s.inv.move(spare,"tools")=="" and s.inv.field.cycles.is_empty(),"look and rearrange")
	check(s.inv.move(boxed.id,"bag",100,100)!="" and s.inv.field.cycles.is_empty(),"failed pickup")
	check(s.inv.move(boxed.id,"bag")=="" and s.inv.field.cycles.fridge.due==5,"D2 pick")
	var own:String=s.carried("flashlight").id
	check(s.inv.move(own,"fridge")=="" and s.inv.move(own,"bag")=="","put own item back and take again")
	check(s.inv.move(own,"shelf")!="","no remote shelf")
	turn(s,"street",1250)
	turn(s,"ferry",1400)
	for area in ["depot","factory","subway","apartment"]: turn_via(s,area)
	check(s.harbor.visited.has("subway") and s.harbor.unlatched.has_all(["rail","pipes"]),"return through the market pipes")
	s=reload(s)
	check(s.inv.items[boxed.id].loc=="bag" and s.inv.items[own].home=="","revisit kept ownership")
	s.finish(false)
	check(s.inv.items[boxed.id].loc=="fridge" and s.inv.items[own].loc=="bag","retreat only returned new loot")
	check(s.enter("apartment")!="","same day second trip refused")
	next(s,4,"apartment")
	check(s.inv.move(own,"fridge")=="","D4 deposit")
	s.inv.items[own].marked=true
	check(s.inv.field.cycles.fridge.due==5,"deposit did not reset due date")
	s=reload(s)
	next(s,5)
	check(not s.inv.items.has(own) and not s.inv.items.has(boxed.id),"D5 whole bin cleared")
	check(s.inv.items.has(spare) and not s.inv.field.cycles.has("tools"),"neighbour unaffected")
	var ids:Array=s.inv.list_at("fridge").map(func(it): return it.id)
	s=reload(s)
	s.harbor.morning(s)
	check(s.inv.field.cycles.fridge.due==8 and ids==s.inv.list_at("fridge").map(func(it):return it.id),"same batch after reload")
	next(s,12)
	check(s.inv.field.cycles.fridge.round==3 and s.inv.field.cycles.fridge.due==14,"missed D8 and D11 both ran")
	var bad:Dictionary=s.inv.dump()
	bad.field.cycles.fridge.due=13
	check(not s.inv.restore(bad),"invalid calendar rejected")

func glasses() -> void:
	var s=make()
	s.harbor.issue_shades(s)
	var id:String=s.inv.field.originals.shades.id
	check(s.wearing_glasses(),"original worn")
	s.harbor.drop_shades(s)
	s.flow.flags.lost=true
	s=reload(s)
	check(not s.wearing_glasses() and s.inv.field.state("shades")=="well","same original fell")
	s.harbor.morning(s)
	check(s.inv.field.state("shades")=="finder","finder")
	check(s.enter("subway")=="" and s.inv.field.state("shades")=="market","entered market")
	s.feet=Vector2(653,615)
	check(s.buy_back()=="" and s.wearing_glasses() and s.inv.items[id].cost==3000,"same id redeemed")
	check(s.buy_back()!="" and s.day.cash==2000 and s.inv.unequip("饰品一")=="","charge once")
	var panel:=Pack.new()
	root.add_child(panel)
	panel.setup(s.inv,"barter","搜寻",ThemeInk.FONT)
	panel._quick(id)
	check(not panel._stash.is_empty() and s.inv.items[id].loc=="bag","first original warning")
	panel._menu_action("cancel")
	check(s.inv.items[id].loc=="bag" and s.inv.field.cycles.is_empty(),"cancelling changes nothing")
	panel._quick(id)
	panel._menu_action("leave")
	check(s.inv.items[id].loc=="barter" and s.inv.field.cycles.barter.due==5,"deposit alone activates bin")
	panel.free()
	next(s,5,"subway")
	s=reload(s)
	s.feet=Vector2(653,615)
	check(not s.inv.items.has(id) and s.inv.field.state("shades")=="lost","permanent loss survives reload")
	check(s.buy_back()!="" and s.inv.add("shades","bag",80,"奖励")=="" and s.day.cash==2000,"no second original")
	check(s.flow.flags.glasses_lost and "作证" in s.records.counter.hint(s),"witness remains")
	check(s.records.counter.testify(s)=="","witness requires trader")
	s.feet=Vector2(760,765)
	s.level=0
	check(s.records.counter.testify(s)!="" and s.records.counter.testify(s)=="","one testimony")
	s=reload(s)
	check(s.market.flags.glasses_witness and not s.wearing_glasses(),"story without replacement original")

func access() -> void:
	var s=make()
	s.harbor.shortcuts.erase("scrapyard")
	check(s.enter("walk_scrapyard")!="" and s.day.raid=="fresh","closed route costs nothing")
	check(s.enter("street")=="","walk into old town")
	s.level=2
	s.feet=Vector2(1052,465)
	var map=preload("res://world/locations.gd")
	check(not map.get_map(s).has("to_scrapyard") and s.harbor.cross(s,"to_scrapyard")!="" and s.harbor.area=="street","hidden behind wall")
	next(s,8,"street")
	check(map.get_map(s).has("to_scrapyard") and s.harbor.can_start("scrapyard"),"wall opens with demolition")
	turn(s,"scrapyard",1052,2)
	next(s,16,"depot")
	check(s.weather_name()=="暴雨" and not s.harbor.boat(s.day.day),"storm closes ferry")
	check("停工" in s.harbor.inspect(s,"shelter"),"workers know about strike")
	s=reload(s)
	check(not s.harbor.boat(s.day.day) and "停工" not in s.harbor.inspect(s,"shelter"),"daily message and weather persist")

func unclaimed() -> void:
	var s=make("depot",5)
	var id:String=s.inv.add("test_cell","bag",66,"检修")
	check(s.inv.move(id,"manifest")=="","activate at D5")
	var original:String=s.inv.field.originals.lab_record.id
	next(s,12)
	check(not s.inv.items.has(original) and s.inv.field.state("lab_record")=="lost","unclaimed original cleared")
	check(s.inv.field.state("star_tide")=="lost" and s.inv.field.cycles.manifest.round==2,"D8 original recorded then lost at D11")
	check(s.inv.add("star_legacy","bag",40,"奖励")=="","unique variant cannot bypass register")
	var fresh:String=s.inv.add("test_cell","bag",66,"检修")
	check(fresh!="" and fresh!=id and not s.inv.items.has(id),"non-unique part may recur")
	s=reload(s)
	check(s.inv.field.state("star_tide")=="lost","lost even if never picked up")

func rare_supply() -> void:
	var s=make("scrapyard",8)
	var uid:String=s.inv.list_at("circuit")[0].id
	check(s.inv.move(uid,"bag")=="","activate salvage bin")
	s.finish(true)
	var found:=[]
	for date in range(11,200,3):
		next(s,date)
		for item in s.inv.list_at("circuit"):
			if item.kind=="tester_pro": found.append(item.id)
		if found.size()==2: break
	check(found.size()==2 and found[0]!=found[1] and not s.inv.items.has(found[0]),"a rare item can recur with fresh identity")
	var bad:Dictionary=s.dump()
	bad.inventory.field.last.circuit.ids.append(uid)
	check(not Session.new().restore(bad),"invalid clear receipt rejected")
	var old=make()
	var stashed:String=old.inv.add("screw","tools",88,"暂存")
	old.inv.items[stashed].personal=true
	var snapshot:Dictionary=old.dump()
	snapshot.flow.design="design-v0.18.0"
	snapshot.inventory.erase("field")
	check(not Session.new().restore(snapshot),"不从旧版库存推算暂存周期")
	snapshot.flow.design=old.flow.VERSION
	check(not Session.new().restore(snapshot),"没有实物登记的存档不能续玩")

func market() -> void:
	var s=make("subway")
	s.level=0
	s.feet=Vector2(760,765)
	var counter=s.records.counter
	var row:Dictionary=counter.quotes(s).filter(func(r):return r.kind=="test_cell")[0]
	counter.deal(s,row.id,row.amount)
	counter.deal(s,row.id,row.amount)
	var cell:String=s.carried("test_cell").id
	check(s.day.cash==5000+row.amount and s.inv.items[cell].cost==-row.amount,"black market double click")
	var water:String=s.inv.add("water","bag",80,"测试")
	s.inv.items[water].quality=0.
	var amount:int=counter._pay(s,s.inv.items[water])
	s.inv.items[water].quality=99.
	check(counter._pay(s,s.inv.items[water])==amount,"unknown quality hidden from payment")
	s.inv.items[water].proof=3
	amount=counter._pay(s,s.inv.items[water])
	check(amount>10,"known water accepted by evidence")
	counter.deal(s,water,amount)
	s=reload(s)
	check(s.records.counter.lots.has(water),"receipted water retained")
	s.finish(false)
	check(s.inv.items.has(cell) and s.day.cash==5000+row.amount+amount,"paid trade survives retreat")
	next(s,3,"subway")
	s.level=0
	s.feet=Vector2(760,765)
	check(s.records.counter.quotes(s).any(func(r):return r.kind=="test_cell" and r.id!=row.id),"daily stock")

func retreat() -> void:
	var s=make("apartment")
	var item:Dictionary=s.inv.list_at("tank").filter(func(it):return it.kind=="water_large")[0]
	check(s.inv.move(item.id,"bag")=="","take large bottle")
	s.inv.items[item.id].quality=92.
	check(Goods.drink(s.inv,s.body,s.inv.items[item.id].duplicate(),700)=="","drink from loot")
	while s.inv.add("screw","tank",50,"占位")!="": pass
	s=reload(s)
	s.finish(false)
	check(s.inv.items[item.id].loc=="ground_tank" and s.inv.items[item.id].ml==800,"full bin leaves same remainder on ground")
	s=reload(s)
	next(s,3,"apartment")
	check(s.inv.move(item.id,"bag")=="" and s.inv.items[item.id].ml==800,"ground reachable")
	s.run.health=1
	s.run.grace=0
	s.run._bump(s.run.patrols[0])
	s.finish(false)
	check(s.ending.is_empty() and s.body.injury==1 and s.body.stamina<100 and not s.away(),"nonfatal injury persists")

func cells() -> void:
	var s=make()
	var own_device:String=s.inv.add("tester","bag",77,"自备")
	var own_cell:String=s.inv.add("test_cell","bag",70,"自备")
	check(s.enter("apartment")=="","enter with test gear")
	var new_cell:String=s.inv.list_at("tools").filter(func(i):return i.kind=="test_cell")[0].id
	var new_device:String=s.inv.list_at("tools").filter(func(i):return i.kind=="tester_basic")[0].id
	check(s.inv.move(new_cell,"bag")=="" and s.inv.move(new_device,"bag")=="","take test gear")
	check(Goods.replace_cell(s.inv,s.inv.items[new_device],s.inv.items[own_cell])=="","old cell in new tester")
	check(Goods.replace_cell(s.inv,s.inv.items[own_device],s.inv.items[new_cell])=="","new cell in old tester")
	var water:String=s.inv.add("water","bag",80,"自备")
	check(Goods.test_portable(s.inv,s.inv.items[water],s.inv.items[own_device])=="","test with borrowed cell")
	s=reload(s)
	s.finish(false)
	check(s.inv.items[own_cell].loc=="bag" and s.inv.items[new_device].loc=="tools","recovered departure cell")
	check(s.inv.items[new_cell].loc=="tools" and s.inv.items[new_cell].charge==9,"return actual cell remainder")
	check(not s.inv.items[own_device].has("battery") and not s.inv.items[new_device].has("battery"),"no nested copies")
	s=reload(s)
	next(s,3,"apartment")
	Goods.replace_cell(s.inv,s.inv.items[own_device],s.inv.items[own_cell])
	check(s.inv.move(own_device,"tools")=="","leave full tester")
	next(s,5)
	check(own_cell in s.inv.field.last_clear.tools.ids and not s.inv.items.has(own_device),"nested cell also cleared")

func combat() -> void:
	var s=make("depot")
	var weapon:String=s.inv.add("slug_pistol","bag",60,"原有装备")
	check(s.inv.equip(weapon)=="" and s.inv.equipped["武器"]==weapon,"weapon slot")
	s.run.patrols[0].x=720.
	check(s.run.pulse(510.,1)!="","missing ammo")
	var pellet:String=s.inv.add("pellet","bag",60,"原有装备")
	check(s.run.pulse(510.,1)=="" and not s.inv.items.has(pellet),"one shot consumes one pellet")
	s.run.tick(.2,510.,1,false)
	check(s.run.patrols[0].marks==2,"ranged hit")
	s.run.health=1
	s.run.grace=0
	s.run._bump(s.run.patrols[1])
	s.finish(false)
	check(s.run.lethal and not s.ending.is_empty() and s.day.raid!="returned","fatal injury never retreats")

func _shot(name:String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for n in 5: await process_frame
	await RenderingServer.frame_post_draw
	var path:="user://city-"+name+".png"
	check(root.get_texture().get_image().save_png(path)==OK,"saved "+path)

func _key(g,keycode:Key) -> void:
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=keycode
	g._input(key)

func _walk(g,id:String) -> void:
	check(g.world.places.has(id),"door is visible "+id)
	if not g.world.places.has(id): return
	g.world.quiet=true
	g.world.request(id)
	# 静步穿过两层再绕到另一头的门，按每秒 82 像素留足过梯时间。
	for frame in 36*25:
		g.step(1./25.)
		if g.world.goal=="": break
	check(g.world.goal=="","reachable "+id)

func doors() -> void:
	var g=preload("res://main.gd").new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	s.day.day=3
	s.day.hour=18
	s.day.shop="closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	var h=s.harbor
	check(h.path_to(s,"street","factory")==["street","ferry","depot","factory"],"cold-store route to factory")
	check(h.path_to(s,"street","club").is_empty() and h.path_to(s,"street","fringe").is_empty(),"no locked destinations")
	check(s.enter("walk_apartment")=="","mark apartment")
	g._sync(true)
	check(not g.world.places.has("to_depot") and g.world.guide()=="to_apartment","no direct walk to deep space")
	_walk(g,"to_apartment")
	check(h.area=="apartment" and h.marked=="","target reached")
	var fridge:String=s.inv.list_at("fridge")[0].id
	check(s.inv.move(fridge,"bag")=="","cargo before loop")
	check(not g.world.places.has("via_subway") and h.path_to(s,"apartment","subway").size()>2,"reverse locked")
	var when:int=s.day.day
	var trip:int=s.records.trip
	_key(g,KEY_P)
	g.command("atlas")
	check(g.panel.page=="night" and g.panel.get_meta("map_phone",false),"phone map")
	_key(g,KEY_ESCAPE)
	check(g.panel.page=="mobile","return from map to phone")
	_key(g,KEY_ESCAPE)
	_key(g,KEY_M)
	check(g.panel.page=="night" and g.panel.arg=="apartment","M opens at current site")
	_key(g,KEY_4)
	check(g.panel.arg=="factory" and g.panel.shortcuts.get(KEY_E)=="mark/factory","select destination on current trip")
	await _shot("route")
	_key(g,KEY_E)
	check(h.marked=="factory" and not g.panel.visible and s.records.trip==trip,"mark route in place")
	check(g.world.guide()=="via_ferry" and g.world._focus_id=="" and not g.world._focus_rect.has_area(),"map selection gives no in-world prompts")
	var from:Vector2=s.feet
	check(h.cross(s,"via_ferry")=="" and s.feet==from and not h.unlatched.has("washline"),"must approach latch")
	g.world.quiet=true
	_key(g,KEY_W)
	for frame in 260:
		g.step(.04)
		if s.level==2 and not g.world.stair: break
	for frame in 90:
		g.step(.04,1)
		if g.world.nearby()=="via_ferry": break
	check(g.world.nearby()=="via_ferry","walk to latch using stairs")
	await _shot("passage")
	_key(g,KEY_E)
	check(h.area=="ferry" and s.level==2 and s.feet.x==1220 and h.unlatched.has("washline"),"E opens door and arrives opposite")
	check(g.world.guide()=="via_depot" and g.world.places.has("via_apartment"),"new reverse route")
	var saved=reload(s)
	check(saved.harbor.path_to(saved,"ferry","apartment")==["ferry","apartment"] and saved.harbor.next_gate(saved)=="via_depot","restored latch and marker")
	var bad:Dictionary=s.dump()
	bad.harbor.unlatched.unknown=true
	check(not Session.new().restore(bad),"unknown passage rejected")
	_walk(g,"via_depot")
	check(h.area=="depot" and g.world.guide()=="via_factory","cross cold dock")
	_walk(g,"shelter")
	_key(g,KEY_E)
	check(h.registered and g.world.places.has("via_fringe"),"registration opens relay")
	_walk(g,"via_factory")
	check(h.area=="factory" and h.marked=="","reach factory")
	_walk(g,"via_subway")
	check(h.unlatched.has("rail") and h.path_to(s,"street","factory")==["street","subway","factory"],"new shortcut shortens route")
	_walk(g,"via_apartment")
	check(h.unlatched.has("pipes") and g.world.places.has("via_subway"),"full circuit")
	check(s.inv.items[fridge].loc=="bag" and s.day.day==when and s.records.trip==trip,"one expedition and one item")
	_walk(g,"via_subway")
	_walk(g,"via_office")
	check(g.world.places.has("via_club"),"office opens club")
	_walk(g,"via_club")
	check(not g.world.places.has("via_fringe"),"relay latch must open from north")
	_walk(g,"via_office")
	_walk(g,"via_subway")
	_walk(g,"via_factory")
	_walk(g,"via_depot")
	_walk(g,"via_fringe")
	_walk(g,"via_club")
	check(h.unlatched.has("relay") and g.world.places.has("via_fringe"),"upper district loop")
	for kind in ["wood","screw"]: s.inv.add(kind,"bag",50,"施工")
	_walk(g,"fix_club")
	_key(g,KEY_E)
	check(h.can_start("club") and g.world.places.has("shortcut_home"),"repaired bridge")
	_key(g,KEY_E)
	check(not s.away() and s.day.raid=="returned" and s.inv.items[fridge].home=="","bridge goes home")
	saved=reload(s)
	next(saved,8,"club")
	check(saved.harbor.area=="club" and saved.feet.x==saved.harbor.BRIDGES.club,"bridge direct on next night")
	check(not saved.harbor.links(saved).any(func(e):return e.a=="street" and e.b=="club"),"private bridge is not a street exit")
	next(saved,9,"scrapyard")
	turn_via(saved,"factory")
	check(saved.harbor.unlatched.has("scrap"),"demolition route")
	g.queue_free()
	await process_frame

func turn_via(s,target:String) -> void:
	var point:Array=preload("res://world/locations.gd").get_map(s)["via_"+target]
	s.level=point[1]
	s.feet=Vector2(point[0],765-s.level*150)
	s.harbor.cross(s,"via_"+target)
	check(s.harbor.area==target,"passage "+target)

func live() -> void:
	var g=preload("res://main.gd").new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	s.day.day=2
	s.day.hour=18
	s.day.shop="closed"
	s.day.cash=5000
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.harbor.shortcuts.subway=true
	s.feet=Vector2(305,615)
	s.level=1
	g._sync(true)
	g.interact("door")
	check(g.panel.page=="night" and g.panel.shortcuts.has(KEY_E),"available map")
	check(not "routes/scrapyard" in g.panel.shortcuts.values(),"no locked map key")
	check(root.gui_get_focus_owner()!=null and g.panel.is_ancestor_of(root.gui_get_focus_owner()),"map starts with focus")
	await _shot("map")
	g.panel.clear()
	check(s.enter("subway")=="","UI enters night market")
	s.level=0
	s.feet=Vector2(760,765)
	var id:String=s.inv.add("water_large","bag",75,"黑市")
	g._sync(true)
	g.record_desk.open()
	var index:int=s.records.counter.quotes(s).map(func(row):return row.id).find(id)
	g.record_desk._act("quote:"+str(index))
	check(g.record_desk.selected.get("id","")==id,"UI selects actual bottle")
	await _shot("market")
	g.record_desk.close()
	s.level=1
	s.feet=Vector2(528,615)
	g._sync(true)
	g.interact("barter")
	check(g.panel.page=="pack" and g.panel.arg=="barter","opened on-site chest")
	var pack=g.panel.pack
	var uid:String=s.inv.add("old_map","bag",70,"旧地图")
	pack._quick(uid)
	await _shot("original")
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_ESCAPE
	pack._input(key)
	check(s.inv.items[uid].loc=="bag" and pack._menu.is_empty(),"Esc cancels loss warning")
	pack._quick(uid)
	key.keycode=KEY_DOWN
	pack._input(key)
	key.keycode=KEY_ENTER
	pack._input(key)
	check(s.inv.items[uid].loc=="barter" and s.inv.field.warned,"keyboard confirms stash")
	g.panel.clear()
	s.finish(true)
	g._sync(true)
	g.panel.large_type=true
	g.interact("door")
	check(g.panel.page=="night" and not g.panel.shortcuts.has(KEY_E),"map shows zero trips")
	check(g.panel._choices.all(func(b):return not str(b.get_meta("intent","")).begins_with("depart/")),"no departure command")
	await _shot("returned")
	g.queue_free()
	await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	boxes()
	glasses()
	access()
	unclaimed()
	rare_supply()
	market()
	retreat()
	cells()
	combat()
	await doors()
	await live()
	print("City 019: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
