extends SceneTree
## Isolated stock and clocks. No slots under user:// are opened or written.
const I = preload("res://shop/industry.gd")
const Inventory = preload("res://pack/inventory.gd")
const Panels = preload("res://ui/panels.gd")
const Skills = preload("res://shop/skills.gd")
const Pack = preload("res://ui/pack_panel.gd")
const T = preload("res://ui/theme.gd")
var passed := 0
var failed := 0

class Fixture:
	extends "res://core/session.gd"
	func _init() -> void:
		draw_seed = 461
	func night() -> void:
		inv.add("meal","kitchen",1,"测试晚餐")
		inv.add("water","kitchen",1,"测试晚餐")
		day.hour = 22
		close_day()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for method in [_farm,_production,_construction,_capacity,_exchange,_team,_skills,_stories,_accounts,_panels,_craft,_recover,_fit,_gear,_bag_layout]:
		if method.call() != true: _check(false, "Interrupted " + method.get_method())
	if OS.get_cmdline_user_args().has("--workshop-shots") and DisplayServer.get_name()!="headless":
		await _screens()
	await process_frame
	print("Results: %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))

func _screens() -> void:
	var pixels := DisplayServer.window_get_size()
	var folder := "workshop-shots" if pixels==Vector2i(1280,720) else "workshop-shots-%dx%d" % [pixels.x,pixels.y]
	var path := ProjectSettings.globalize_path("res://../build/"+folder+"/").simplify_path()
	DirAccess.make_dir_recursive_absolute(path)
	var game = load("res://main.gd").new()
	game.sandbox = true
	root.add_child(game)
	game.set_process(false)
	var s = game.s
	s.day.day = 8
	s.level = 2
	s.feet = Vector2(656,465)
	s.day.waterworks = true
	s.industry.levels.brewery = 2
	for part in ["metal","cloth","screw","screw","raw","raw","grain","grain","scrap_radio","kit","wire","wire","umbrella","lamp","cell","lens","echo"]:
		s.inv.add(part,"bag",78,"回收物资")
	s.skills.execute(s,"learn:assembly")
	s.skills.execute(s,"learn:pick")
	s.industry.execute(s,"auto:spirits:best")
	s.industry.execute(s,"auto:water:best")
	for kind in ["grape_seed","leaf_seed"]:
		var i := 0 if kind=="grape_seed" else 1
		var seed: String = s.inv.add(kind,"shelf",83,"种源")
		s.industry.execute(s,"plant:%d:%s" % [i,seed])
	s.industry.fields[1].scores.append(85)
	s.industry.execute(s,"water:1:"+s.industry.stock(s.inv,["raw"]).back().id)
	game._sync(true)
	game.step(1.0)
	var p = game.panel
	for n in 3: s.industry.execute(s,"check:"+str(n))
	s.industry.execute(s,"schedule:spirits:40:all")
	s.industry.execute(s,"schedule:water:1:need")
	s.industry.execute(s,"hire:"+s.industry.candidates(s)[0].id)
	for arg in ["queue","review","item:water","fields","hire","sites","line:brewery","automation","rota","assembly","pick","warm","lab","garden","accounts","staff","bench:shop:repair","bench:trip:flashlight","bench:trip:travel_set","bench:strip","bench:fit","pack","bag"]:
		p.view("skills" if arg in Skills.NAMES or arg.begins_with("bench") else ("pack" if arg in ["pack","bag"] else "industry"),"kitchen" if arg=="pack" else arg)
		if arg=="pack": _press(p.pack,KEY_RIGHT)
		await create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png(path.path_join(arg.replace(":","-")+".png"))==OK,"capture "+arg)
	p.large_type=true
	p.deep_ink=true
	for stage in ["max","conflict","placement","overweight","no-keys"]:
		if stage=="max": p.view("pack","bag")
		if stage=="conflict":
			p.view("pack","kitchen")
			var meal: String=s.inv.list_at("kitchen")[0].id
			p.pack._center_on(meal)
			p.pack._pick(meal)
			p.pack._pointer=p.pack._grids.bag.area.position+Vector2(5.5,1.5)*p.pack.CELL
		if stage=="placement":
			p.pack._pointer=p.pack._grids.bag.area.position+Vector2(4.5,5.5)*p.pack.CELL
		if stage=="overweight":
			# One-gram fixture lives in a standalone inventory.
			var loaded:=Inventory.new()
			for j in 8: loaded.add("metal","bag",40,"test")
			loaded.add("water","bag",24,"test")
			loaded._catalog.screw.grams=1
			var bolt:=loaded.add("screw","kitchen",25,"test")
			p.pack.setup(loaded,"kitchen","后厨",T.FONT)
			p.pack._center_on(bolt)
			p.pack._pick(bolt)
			p.pack._pointer=p.pack._grids.bag.area.position+Vector2(3.5,5.5)*p.pack.CELL
		if stage=="no-keys":
			p.show_keys=false
			p.view("pack","bag")
		p.pack.queue_redraw()
		await create_timer(0.19).timeout
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(path.path_join(stage+".png"))==OK,"focus "+stage)
	p.large_type=false
	p.deep_ink=false
	p.show_keys=true
	p.clear()
	s.level = 1
	s.feet = Vector2(1294,615)
	game._sync(true)
	game.step(1.0)
	for n in 5: await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(path.path_join("yard.png"))==OK,"yard state")
	for arg in ["offer","books","stock"]:
		p.view("market",arg)
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(path.path_join(arg+".png"))==OK,"market "+arg)
	s.market.execute(s,"accept:"+s.market.offer(s).id)
	s.trade.generate(s.day,s.draw_seed,s.market.flags)
	_check(s.trade.open(s.day)=="","open the counter")
	s.market.opened(s)
	s.trade.start_service()
	for arg in ["receipt","counter","gaps","totals","forecast","freight","freight:lumber"]:
		if arg=="receipt": game.show_page("bid",s.market.options(s,"water")[0].id)
		else: p.view("market",arg)
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(path.path_join(arg.replace(":","-")+".png"))==OK,"market "+arg)
	s.inv.add("metal","freight",35,"托运柜")
	p.view("pack","shipment")
	await create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(path.path_join("cargo.png"))==OK,"cargo")
	p.clear()
	game.hide()
	game.overlay.hide()
	var sheet := Node2D.new()
	root.add_child(sheet)
	sheet.draw.connect(_draw_sheet.bind(sheet,s.inv))
	for n in 3: await process_frame
	await RenderingServer.frame_post_draw
	var atlas := root.get_texture().get_image()
	_check(atlas.save_png(path.path_join("goods.png"))==OK,"catalogue illustration")
	sheet.queue_free()
	game.queue_free()

func _draw_sheet(sheet,inv) -> void:
	var n := 0
	for kind in inv._catalog:
		var x := 17+n%11*143
		var y := 17+floori(n/11.0)*148
		preload("res://ui/icons.gd").draw_item(sheet,kind,Rect2(x,y,117,94))
		T.text(sheet,inv.info(kind).name,x,y+122,20,T.PAPER,117,HORIZONTAL_ALIGNMENT_CENTER)
		n += 1

func _check(valid: bool,label: String) -> void:
	if valid: passed += 1
	else:
		failed += 1
		push_error("FAIL " + label)

func _copy(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))

func _farm() -> bool:
	var s := Fixture.new()
	var a = s.industry
	_check(I.grade([90,90,60])==80 and I.grade([90,90,57])==79,"round once")
	var seed: String = s.inv.add("grape_seed","shelf",84,"test")
	s.inv.items[seed].cost = 77
	_check(a.execute(s,"plant:0:"+seed)=="" and not s.inv.items.has(seed),"seed debit")
	s.night()
	_check(a.fields[0].scores.size()==1,"dry soil sleeps")
	var bottle: String = s.inv.add("water","kitchen",72,"test")
	_check(a.execute(s,"water:0:"+bottle)!="" and s.inv.items.has(bottle),"protect reserve")
	_check(a.execute(s,"give:0:"+bottle)=="" and s.inv.count_kind("water")==0,"divert water once")
	_check(a.restore(_copy(a.dump())) and a.execute(s,"water:0:return")=="" and s.inv.items.has(bottle),"refund original ID")
	_check(a.execute(s,"give:0:"+bottle)=="","confirm override")
	s.night()
	for score in [80,84]:
		var id: String = s.inv.add("raw","shelf",score,"test")
		_check(a.execute(s,"water:0:"+id)=="" and not s.inv.items.has(id),"irrigation uses raw")
		_check(a.restore(_copy(a.dump())),"crop save")
		s.night()
	var cost := 0
	for item in s.inv.owned():
		cost += item.cost
		_check(item.q==80,"grape grade")
	_check(s.inv.count_kind("grape")==3 and cost==77,"three grapes retain total cost")
	a.after_night(s)
	_check(s.inv.count_kind("grape")==3,"night cannot repeat")
	return true

func _production() -> bool:
	var s := Fixture.new()
	var a = s.industry
	s.day.day = 8
	s.day.waterworks = true
	a.levels.brewery = 2
	var first: String = s.inv.add("grain","shelf",92,"test")
	var second: String = s.inv.add("grain","shelf",48,"test")
	var raw: String = s.inv.add("raw","kitchen",88,"test")
	var before: Dictionary = s.inv.dump()
	_check(a.execute(s,"auto:spirits:best")=="" and a.execute(s,"pick:water:"+raw)=="","multi-station plan")
	_check(a.execute(s,"pick:beer:"+second)!="" and s.inv.dump()==before,"mixed batch refused without debit")
	s.inv.items[second].order = "C1"
	_check(a.execute(s,"submit")!="" and s.inv.items.has(raw) and s.inv.items.has(first) and s.day.hour==7,"reject entire stale plan")
	s.inv.items[second].erase("order")
	_check(a.execute(s,"submit")=="" and s.day.hour==8 and s.inv.count_kind("water")==1,"one batch hour")
	_check(a.busy(s,"brewery")=="2 天后完工","刚开工按剩余天数显示")
	_check(a.execute(s,"submit")!="" and s.inv.count_kind("grain")==0 and s.inv.count_kind("spirits")==0,"debited once")
	_check(a.restore(_copy(a.dump())),"active job reload")
	s.night()
	_check(s.inv.count_kind("spirits")==0 and a.busy(s,"brewery")!="","not early")
	_check(a.busy(s,"brewery")=="明天完工","跨天按当天重算")
	_check(a.restore(_copy(a.dump())),"reload second night")
	s.night()
	var batch: Array = a.stock(s.inv,["spirits"],true)
	_check(batch.size()==2 and batch[0].q==92 and batch[1].q==48,"individual grades")
	a.levels.clinic = 1
	var card: String = s.inv.add("chem","shelf",72,"test")
	for loc in ["shelf","kitchen"]:
		while s.inv.add("screw",loc,25,"")!="": pass
	_check(a.execute(s,"pick:medicine:"+card)=="" and a.execute(s,"submit")=="","submit even if output cannot fit")
	_check(a.jobs.has("clinic") and s.inv.count_kind("medicine")==0,"pending holds capacity")
	s.inv.built = true
	_check(a.execute(s,"collect")=="" and a.execute(s,"collect")!="" and s.inv.count_kind("medicine")==1,"collect once")
	_check(a.execute(s,"care:"+a.stock(s.inv,["medicine"])[0].id)=="" and a.recovery(s.inv,true,false)==1,"care preview")
	_check(a.recovery(s.inv,false)==0 and s.inv.count_kind("medicine")==1,"no relief if hungry")
	return true

func _construction() -> bool:
	var s := Fixture.new()
	s.inv.built = true
	var a = s.industry
	for part in I.COSTS.brewery:
		for i in I.COSTS.brewery[part]: s.inv.add(part,"store",50,"parts")
	var id: String = s.inv.list_at("store")[0].id
	s.inv.items[id].order = "C3"
	var before: Dictionary = s.inv.dump()
	_check(a.execute(s,"build:brewery")!="" and s.inv.dump()==before,"reserved construction material")
	s.inv.items[id].erase("order")
	_check(a.execute(s,"build:brewery")=="" and a.stations_count()==1 and s.inv.owned().is_empty(),"build exact cost")
	for part in I.COSTS.store:
		for i in I.COSTS.store[part]: s.inv.add(part,"store",50,"parts")
	_check(a.execute(s,"build:store")=="" and s.inv.capacity("store")==192 and s.day.hour==9,"page expansion")
	var bottle: String = s.inv.add("water_large","store",85,"test")
	_check(s.inv.move(bottle,"store",0,7)!="" and s.inv.move(bottle,"store",0,8)=="","page boundary")
	s.inv.shelves = 6
	var cup: String = s.inv.add("cup","shelf",60,"test")
	_check(s.inv.move(cup,"shelf",5,5)=="" and s.inv.restore(_copy(s.inv.dump())),"expanded stores survive JSON")
	return true

func _capacity() -> bool:
	var inv := Inventory.new()
	for i in 8: inv.add("metal","bag",50,"heavy")
	var drink:=inv.add("water_large","shelf",50,"drink")
	inv.items[drink].ml=950
	_check(inv.move(drink,"bag")=="","950 mL plus 50 g bottle")
	inv._catalog.screw.grams = 1
	_check(inv.weight()==65000 and inv.add("screw","bag",30,"one gram")=="" and inv.weight()==65000,"65001 g refused")
	inv = Inventory.new()
	inv.extra_slots = 2
	for i in 50: inv.add("screw","bag",25,"test")
	_check(inv.list_at("bag").size()==50 and inv.add("screw","bag",25,"test")=="","only two extra cells")
	_check(inv.restore(_copy(inv.dump())),"temp slot save")
	var bad := inv.dump()
	bad.extra_slots = 1
	_check(not inv.restore(bad),"block stale extra cell")
	for loc in ["kitchen","shelf"]:
		while inv.add("screw",loc,25,"")!="": pass
	inv.unload_extra()
	_check(inv.extra_slots==2 and inv.list_at("bag").size()==50,"cannot silently lose overflow")
	inv.built = true
	inv.unload_extra()
	_check(inv.extra_slots==0 and inv.list_at("store").size()==2 and inv.list_at("bag").size()==48,"automatic unloading")
	return true

func _exchange() -> bool:
	var inv := Inventory.new()
	var a := inv.add("water_large","shelf",30,"test")
	var b := inv.add("cup","bag",55,"test")
	var c := inv.add("screw","bag",40,"test")
	var before := inv.dump()
	_check(inv.swap(a,b,1)!="" and inv.dump()==before,"swap cannot collide with a third item")
	_check(inv.swap(a,b,0,false)=="" and inv.dump()==before,"preview never commits")
	_check(inv.swap(a,b,0)=="" and inv.items[a].loc=="bag" and inv.items[b].loc=="shelf","both items exchanged")
	var d := inv.add("grain","cold",40,"test")
	before = inv.dump()
	_check(inv.swap(c,d,0)!="" and inv.dump()==before,"cannot leave owned item in a loot container")
	return true

func _team() -> bool:
	var s := Fixture.new()
	var a = s.industry
	_check(a.candidates(s).is_empty(),"no early hiring")
	s.day.day = 5
	var first: Array = a.candidates(s)
	s.day.day = 7
	_check(first.size()==3 and a.candidates(s)==first,"three days same people")
	s.day.day = 8
	_check(first!=a.candidates(s),"rotate on day eight")
	s.market.legend["林岚"] = true
	var person: Dictionary = a.candidates(s).back()
	_check(person.name=="林岚" and person.rank==3,"invite after event")
	_check(a.execute(s,"hire:"+person.id)=="" and a.execute(s,"hire:"+person.id)!="","unique hire")
	_check(a.execute(s,"shift:"+person.id)!="","starts tomorrow")
	s.night()
	s.day.cash = 13
	_check(a.execute(s,"shift:"+person.id)!="" and s.day.cash==13,"no overdraft")
	s.day.cash = 14
	_check(a.execute(s,"shift:"+person.id)=="" and s.day.cash==0,"paid before work")
	_check(a.recovery(s.inv,true)==2 and a.recovery(s.inv,false)==0,"doctor requires full meal")
	_check(a.restore(_copy(a.dump())) and a.rescue(9) and not a.rescue(10) and a.rescue(15),"weekly rescue")
	return true

func _skills() -> bool:
	var s := Fixture.new()
	var a = s.skills
	_check(a.execute(s,"learn:pick")=="" and a.pick_time()==5 and s.day.hour==8,"study takes an hour")
	_check(a.execute(s,"learn:pick")!="" and a.execute(s,"train:pick")!="" and s.day.hour==8,"no repeat")
	a.practice("pick")
	s.night()
	_check(a.execute(s,"train:pick")=="" and a.pick_time()==3,"experience from field and shop")
	_check(a.restore(_copy(a.dump())) and a.pick_time()==3 and a.execute(s,"train:pick")!="","study persists")
	for n in 4: a.practice("pick")
	_check(a.pick_time()==2 and a.progress.pick==5,"mastery cap")
	_check(a.execute(s,"make:assembly")!="" and a.execute(s,"learn:assembly")=="","must learn first")
	for kind in ["cloth","screw","screw"]:
		s.inv.add(kind,"kitchen",90,"test")
	var metal: String = s.inv.add("metal","shelf",50,"test")
	s.inv.items[metal].order = "C4"
	var before: Dictionary = s.inv.dump()
	_check(a.execute(s,"make:assembly")!="" and before==s.inv.dump(),"contract protects ingredients")
	s.inv.items[metal].erase("order")
	_check(a.execute(s,"make:assembly")=="" and s.inv.count_kind("receiver")==1 and s.inv.owned()[0].q==80,"assembled radio")
	s.day.hour = 11
	_check(a.execute(s,"learn:warm")=="" and s.day.shop=="missed","noon cutoff")
	s.inv.add("wood","bag",34,"test")
	s.inv.add("cloth","bag",54,"test")
	var temp: int = s.day.temperature
	_check(a.execute(s,"make:warm")=="" and s.day.temperature==temp+2 and a.insulation()==2,"insulation")
	_check(a.restore(_copy(a.dump())) and a.insulation()==2 and a.execute(s,"make:warm")!="","insulation gated")
	s.day.hour = 18
	_check(a.execute(s,"train:assembly")!="","no evening work")
	return true

func _stories() -> bool:
	var s := Fixture.new()
	var a = s.industry
	s.day.day = 5
	s.day.cash = 155
	var record: String = s.inv.add("lab_record","shelf",50,"旧磅房")
	_check(a.execute(s,"story:records")!="" and s.inv.items.has(record),"keep the original if power cannot be restored")
	for part in ["screw","metal","old_map"]: s.inv.add(part,"bag",36,"test")
	_check(a.execute(s,"story:witness")=="" and a.execute(s,"story:records")!="" and s.day.hour==8,"one restoration")
	_check(a.execute(s,"story:garden")=="" and a.garden.found and s.inv.count_kind("old_map")==0,"find old plot")
	for n in 2:
		var raw: String = s.inv.add("raw","shelf",40,"test")
		_check(a.execute(s,"water:7:"+raw)=="","water one night")
		s.night()
		_check(a.garden.rounds==n+1 and s.market.legend.get("周禾",false)==(n==1),"two valid nights")
	_check(a.execute(s,"hire:legend_farmer")=="" and a.execute(s,"hire:legend_scientist")=="","invite both after helping")
	s.night()
	_check(a.execute(s,"shift:legend_farmer")=="" and a.fields.size()==3,"temporary field")
	_check(a.execute(s,"shift:legend_scientist")=="","hire science shift")
	a.levels.brewery = 1
	s.day.waterworks = true
	_check(a.execute(s,"loan:brewery")=="" and a.capacity(s,"brewery")==3,"borrow one additional slot")
	for n in 3: s.inv.add("grain","shelf",68+n,"test")
	_check(a.execute(s,"auto:beer:best")=="" and a.execute(s,"submit")=="" and a.jobs.brewery.size()==3,"expanded batch")
	_check(a.capacity(s,"waterworks")==0 and a.execute(s,"loan:brewery")!="","loan debits source and cannot repeat")
	var replay := Fixture.new()
	_check(replay.restore(_copy(s.dump())) and replay.industry.loan.used,"persist submitted loan")
	replay.night()
	_check(replay.inv.count_kind("beer")==3 and replay.industry.loan.is_empty(),"three products and no stale loan")
	return true

func _accounts() -> bool:
	var s := Fixture.new()
	s.day.day = 5
	s.day.cash = 300
	var a = s.industry
	for i in 2: a.execute(s,"check:"+str(i))
	_check(a.execute(s,"resolve:meeting")!="" and s.day.hour==7,"read the third entry")
	a.execute(s,"check:2")
	_check(a.execute(s,"resolve:copies")=="" and not s.market.legend.get("沈棠",false),"wait for copies")
	s.night()
	_check(a.execute(s,"hire:legend_clerk")=="" and a.execute(s,"resolve:meeting")!="","one introduction")
	s.night()
	_check(a.execute(s,"shift:legend_clerk")=="" and a.on_duty("clerk"),"clerk assigned")
	_check(a.execute(s,"delegate")=="" and s.market.authorised,"explicit authorisation")
	var guest := {"name":"方以宁","id":"fang","kind":"water","budget":64,"qty":1,"min_q":80,"seller":false,"story":false}
	a.shortage(s,guest)
	guest.kind = "medicine"
	a.shortage(s,guest)
	_check(a.bookings.size()==1 and a.bookings["8"].kind=="water" and s.market.orders.is_empty(),"single nonbinding booking")
	_check(a.execute(s,"book:accept")!="","cannot accept early")
	s.night()
	var saved := Fixture.new()
	_check(saved.restore(_copy(s.dump())),"restore pending guest")
	var before: int = saved.day.cash
	var preview: Dictionary = saved.market.offer_booking(saved,saved.industry.bookings["8"])
	_check(saved.industry.execute(saved,"book:accept")=="" and saved.market.orders.size()==1,"formal contract only on acceptance")
	_check(saved.industry.execute(saved,"book:accept")!="" and saved.day.cash==before+preview.deposit,"one deposit")
	return true

func _press(pack,key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	pack._input(event)

func _panels() -> bool:
	var s := Fixture.new()
	s.day.day = 8
	s.day.waterworks = true
	var raw: String = s.inv.add("raw","kitchen",87,"tank")
	s.industry.execute(s,"pick:water:"+raw)
	var p = Panels.new()
	root.add_child(p)
	p.setup(s,null)
	var pages := ["queue","fields","plot:0","item:water","review","hire","site:brewery","sites","staff","garden","lab","accounts"]
	for arg in pages:
		p.view("industry",arg)
		_check(p.card != null and p.card.get_child_count()>8 and p.card.get_rect().end.y < 900,"render "+arg)
	s.day.day=4
	p.view("industry","accounts")
	_check(p.card.find_children("*","Label",true,false).any(func(n):return "明天" in n.text),"封皮取件条提示明天")
	_check(p.card.find_children("*","Label",true,false).all(func(n):return "沈棠" not in n.text and "代领" not in n.text),"没有认领前不先读到答案")
	s.day.day=8
	for key in Skills.NAMES:
		for mode in 2:
			if mode==1: s.skills.execute(s,"learn:"+key)
			p.view("skills",key)
			_check(p.card != null and p.card.get_child_count()>8,"render manual "+key)
	p.free()
	var pack := Pack.new()
	root.add_child(pack)
	pack.setup(s.inv,"kitchen","卸货",T.FONT)
	_press(pack,KEY_RIGHT)
	_press(pack,KEY_ENTER)
	_check(pack._held==raw,"keyboard pick")
	for j in 6: _press(pack,KEY_RIGHT)
	_press(pack,KEY_ENTER)
	_check(s.inv.items[raw].loc=="bag" and pack._held=="","keyboard transfer")
	pack.free()
	return true


func _craft() -> bool:
	for key in Skills.RECIPES:
		var s := Fixture.new()
		var a = s.skills
		a.progress.assembly = 5
		var parts: Dictionary = a.inputs(key)
		var expected := 0
		for part in parts:
			for n in parts[part]:
				var id: String = s.inv.add(part,"shelf",74,"supply")
				s.inv.items[id].cost = 3
				expected += 3
		var before: Dictionary = s.inv.dump()
		var plan: Dictionary = a.preview(s,key)
		_check(before==s.inv.dump() and plan.error=="" and plan.cost==expected,"preview "+key)
		var cmd := "join:%s:low:%s" % [key,",".join(plan.ids)]
		_check(a.execute(s,cmd)=="" and s.day.hour==8,"assemble "+key)
		var item: Dictionary = s.inv.owned()[0]
		_check(item.kind==a.output(key) and item.q==74 and item.cost==expected and plan.ids[0] in item.origin,"trace "+key)
		_check(a.execute(s,cmd)!="" and s.day.hour==8,"stale preview "+key)
		_check(a.execute(s,"strip:"+item.id)=="" and s.day.hour==9,"dismantle "+key)
		_check(a.execute(s,"strip:"+item.id)!="" and a.execute(s,"join:"+key)!="","no cycle "+key)
		var cost := 0
		var uniform := true
		for output in s.inv.owned():
			cost+=int(output.cost)
			uniform = uniform and output.q==66
		_check(cost==expected and uniform,"conserve basis "+key)
	var s := Fixture.new()
	var a = s.skills
	var wire: String = s.inv.add("wire","shelf",90,"high")
	s.inv.items[wire].cost = 6
	s.inv.add("wire","shelf",60,"cheap")
	s.inv.add("wire","shelf",71,"cheap")
	_check(a.execute(s,"join:coil")!="" and s.day.hour==7,"training required")
	a.execute(s,"learn:assembly")
	_check(a.preview(s,"coil").quality==66 and a.preview(s,"coil",true).quality==81,"real quality modes")
	s.inv.items[wire].order = "A"
	_check(a.preview(s,"coil",true).quality==66,"reserved ignored")
	_check(a.execute(s,"join:coil:best:invalid")!="" and s.day.hour==8 and s.inv.owned().size()==3,"reject stale candidate")
	a.execute(s,"join:coil:best")
	_check(a.progress.assembly==1 and a.preview(s,"travel_set").error.begins_with("需要"),"skill progress and rank")
	s.inv.add("tin","shelf",84,"found")
	s.inv.add("spring","shelf",89,"found")
	_check(a.execute(s,"join:echo")=="" and a.preview(s,"echo").error=="已有回声匣","one recorder")
	_check(a.progress.assembly==2 and a.rank("assembly")==1,"promotion through work")
	s.day.hour = 18
	_check(a.execute(s,"strip:"+wire)!="" and s.day.hour==18,"evening closure")
	return true

func _recover() -> bool:
	var s := Fixture.new()
	var a = s.skills
	a.progress.assembly = 0
	var id: String = s.inv.add("clock","shelf",1,"office")
	s.inv.items[id].order = "locked"
	_check(a.returns(s,id).is_empty() and a.execute(s,"strip:"+id)!="","do not break a promise")
	s.inv.items[id].order = ""
	_check(a.execute(s,"strip:"+id)=="" and s.inv.owned()[0].q==1 and a.progress.assembly==1,"old clock recovered")
	var umbrella: String = s.inv.add("umbrella","shelf",89,"closet")
	for box in ["shelf","kitchen","bag"]:
		while s.inv.add("screw",box,88,"filler")!="": pass
	var before: Dictionary = s.inv.dump()
	_check(a.execute(s,"strip:"+umbrella)!="" and s.day.hour==8 and s.inv.dump()==before,"all-or-nothing output")
	s.inv.remove(s.inv.list_at("kitchen")[0].id)
	_check(a.execute(s,"strip:"+umbrella)=="" and s.inv.count_kind("oilskin")==1 and s.inv.count_kind("cord")==1,"reuse the object's footprint")
	return true

func _fit() -> bool:
	var s := Fixture.new()
	var a = s.skills
	a.progress.assembly = 0
	var lamp: String = s.inv.add("lamp","shelf",86,"lamp")
	var second: String = s.inv.add("lamp","shelf",71,"spare")
	_check(a.execute(s,"fit:"+lamp)=="" and a.execute(s,"fit:"+second)!="" and s.inv.items.has(second),"one desk light")
	var chime: String = s.inv.add("chime","shelf",64,"door")
	_check(a.execute(s,"fit:"+chime)=="","install chime")
	var copy := Fixture.new()
	_check(copy.restore(_copy(s.dump())) and copy.skills.installed.has("lamp"),"persist installations")
	_check(copy.skills.execute(copy,"train:assembly")=="" and copy.skills.progress.assembly==2,"lit desk")
	copy.trade.queue = [{"story":false,"seller":false,"kind":"meal","name":"秦姐"}]
	_check("口粮" in copy.industry.forecast(copy),"door chime")
	_check("秦姐" not in copy.industry.forecast(copy),"没进店前只给备货线索")
	var p = Panels.new()
	root.add_child(p)
	p.setup(s,null)
	for arg in ["bench","bench:shop","bench:trip","bench:case","bench:strip","bench:fit","bench:shop:lamp:best","bench:trip:travel_set"]:
		p.view("skills",arg)
		_check(p.card!=null and p.card.get_child_count()>8,"bench panel "+arg)
	p.free()
	return true


func _gear() -> bool:
	var s := Fixture.new()
	var torch: String = s.inv.add("flashlight","bag",60,"test")
	var unit: String = s.inv.add("echo","bag",52,"test")
	var pack := Pack.new()
	var calls := []
	root.add_child(pack)
	pack.setup(s.inv,"bag","随身包",T.FONT)
	pack.connect_actions(s,func(op):
		calls.append(op)
		if op=="light": s.switch_light())
	_check(pack._selected==torch,"first bag item selected")
	_press(pack,KEY_E)
	_check(calls==["light"] and s.lit(),"torch on")
	_press(pack,KEY_RIGHT)
	_press(pack,KEY_E)
	_check(pack._selected==unit and calls==["light","echo"] and s.echo_left()==5,"check uses no charge")
	_press(pack,KEY_L)
	_check(not s.lit(),"torch shortcut")
	s.inv.items[unit].order = "prepaid"
	pack._selected = unit
	_press(pack,KEY_E)
	_check(calls.size()==3,"reserved gear blocked")
	s.inv.items[unit].order = ""
	_check(s.use_echo() and s.echo_left()==4,"one charge")
	var copy := Fixture.new()
	_check(copy.restore(_copy(s.dump())) and copy.echo_left()==4,"charge persisted")
	copy.night()
	_check(copy.echo_left()==5,"charged next morning")
	pack.free()
	return true


func _bag_layout() -> bool:
	var s:=Fixture.new()
	s.start(25)
	var p:=Panels.new()
	root.add_child(p)
	p.setup(s,null)
	p.view("pack","bag")
	var area: Rect2=p.pack._grids.bag.area
	_check(area.size==Vector2(8,6)*Pack.CELL,"true bag grid")
	p.deep_ink=true
	p.large_type=true
	p.view("pack","kitchen")
	var b=p.pack
	_check(b._grids.bag.area==area and b._grids.kitchen.area.end.x<area.position.x,"container does not displace bag")
	_check(b._dark and b._large,"pack respects reading options")
	b._position_inspect("")
	_check(not b._inspect.has_area(),"no inspection without an item")
	var item: String=s.inv.list_at("kitchen")[0].id
	b._selected=item
	b._position_inspect(item)
	_check(b._primary(item)=="take","selected stock has a primary action")
	_check(b._use.end.x<=b._inspect.position.x and b._inspect.end.x<=b._close.position.x,"large actions do not overlap")
	for rect:Rect2 in [b._use,b._inspect,b._close]:
		_check(rect.size.x>=120 and rect.size.y>=50 and Rect2(Vector2.ZERO,b.size).encloses(rect) and not rect.intersects(area) and not rect.intersects(b._grids.kitchen.area),"large controls accessible outside both grids")
	b._windows.bag.open=false
	b._position_inspect(item)
	_check(b._inspect.size.x>=120 and b._inspect.end.x<=b._tabs.bag.position.x and b._tabs.bag.end.x<=b._close.position.x,"folded bag leaves room for inspect and close")
	b._windows.bag.open=true
	b._position_inspect(item)
	var inspected:=[]
	b.inspect_requested.connect(func(id):inspected.append(id))
	var inspect_click:=InputEventMouseButton.new()
	inspect_click.button_index=MOUSE_BUTTON_LEFT
	inspect_click.pressed=true
	inspect_click.position=b._inspect.get_center()
	b._gui_input(inspect_click)
	_check(inspected==[item] and s.inv.items[item].loc=="kitchen","clicking inspect does not move or close")
	var before: Dictionary=s.inv.dump()
	b._center_on(item)
	b._pick(item)
	_press(b,KEY_R)
	b._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(b._held=="" and s.inv.dump()==before,"focus loss preserves item")
	b._center_on(item)
	b._pick(item)
	b._pointer=area.position+Vector2.ONE*Pack.CELL*0.5
	b._drop()
	_check(s.inv.dump()==before and b._selected==item,"rejected placement returns to original")
	b._pick(item)
	b._pointer=area.position+Vector2(3.5,3.5)*Pack.CELL
	b._drop()
	_check(s.inv.items[item].loc=="bag" and b._selected==item,"accepted placement preserves selection")
	b._center_on(item)
	var tap:=InputEventMouseButton.new()
	tap.button_index=MOUSE_BUTTON_LEFT
	tap.position=b._pointer
	tap.pressed=true
	b._gui_input(tap)
	tap.pressed=false
	b._gui_input(tap)
	var cross:=InputEventMouseMotion.new()
	cross.position=area.position+Vector2.ONE*Pack.CELL*0.5
	b._gui_input(cross)
	_check(b._held=="" and b._focus_id()==item,"keep clicked item while crossing other objects")
	tap.pressed=true
	tap.position=area.position+Vector2(4.5,1.5)*Pack.CELL
	b._gui_input(tap)
	_check(s.inv.items[item].x==4 and s.inv.items[item].y==1,"click to place")
	tap.pressed=true
	b._gui_input(tap)
	tap.pressed=false
	tap.position=area.position+Vector2(2.5,3.5)*Pack.CELL
	b._gui_input(tap)
	_check(s.inv.items[item].x==2 and s.inv.items[item].y==3 and b._held=="","drag to place")
	s.day.wait_until(18)
	s.enter("street")
	p.view("pack","shore")
	var actions: Array=[]
	p.command.connect(func(cmd): actions.append(cmd))
	_press(p.pack,KEY_C)
	_check(actions==["case/shore"] and not s.skills.knows("pick"),"night case accessible before learning")
	p.free()
	var inv:=Inventory.new()
	for j in 8: inv.add("metal","bag",40,"test")
	var drink:=inv.add("water_large","shelf",24,"test")
	inv.items[drink].ml=950
	_check(inv.move(drink,"bag")=="","last kilogram of cargo")
	inv._catalog.screw.grams=1
	_check(inv.room_for("screw","bag")=="超出 1 克","one gram exact")
	var raw:=Inventory.new()
	var unit:=raw.add("raw","bag",50,"test")
	var key:=raw.add("brass","bag",10,"test")
	_check(raw.items[unit].x==0 and raw.items[key].x==1 and raw.items[key].y==0,"L leaves a key-sized notch")
	return true
