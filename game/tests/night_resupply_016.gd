extends SceneTree
## 夜探的补货、跨区和寄售。v0.19 每只箱子的三日轮次在早晨更新。
const Session=preload("res://core/session.gd")
var errors:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if ok: return
	push_error(label)
	errors+=1

func make(day:=1):
	var s=Session.new()
	s.start(7721)
	s.day.day=day
	s.day.hour=18
	s.day.shop="closed"
	s.day.cash=1350
	preload("res://tests/trading_fixture.gd").prepare(s)
	for place in s.harbor.STREET_DOORS: s.harbor.shortcuts[place]=true
	return s

func copy(s):
	var out=Session.new()
	check(out.restore(JSON.parse_string(JSON.stringify(s.dump()))),"save roundtrip "+s.harbor.area)
	return out

func advance(s,day:int,area:String) -> void:
	s.finish(true)
	s.day.day=day
	s.day.hour=18
	s.day.raid="fresh"
	s.flow.acknowledged=day
	s.harbor.morning(s)
	check(s.enter(area)=="","enter "+area)

func through(s,id:String,x:int,level:int) -> void:
	s.feet=Vector2(x,765-level*150)
	s.level=level
	s.harbor.cross(s,id)

func routes() -> void:
	var s=make()
	check(s.enter("street")=="","start")
	s.run.health=2
	s.run.elapsed_trip=2.7
	s.run.cleared=1
	s.run.rest=1.4
	s.run.shaken=.12
	s.run.forewarn=false
	through(s,"to_apartment",1100,1)
	check(s.harbor.area=="street" and s.day.hour==18,"failed crossing unchanged")
	through(s,"to_apartment",362,1)
	check(s.day.hour==18 and s.harbor.area=="apartment","crossing keeps current phase")
	s.run.patrols[0].merge({"started":true,"marks":2,"points":0,"safe":true,"tracks":["seat","night"]},true)
	var item=s.inv.list_at("fridge")[0]
	check(s.inv.move(item.id,"bag")=="","carried tray")
	var snap:Dictionary=s.inv.dump()
	through(s,"to_street",1250,1)
	check(s.day.hour==18 and s.run.shaken==.12 and s.run.rest==1.4,"return retains fatigue")
	s=copy(s)
	through(s,"to_apartment",362,1)
	check(s.day.hour==18 and s.inv.dump()==snap,"saved crossing preserves return addresses")
	check(s.run.health==2 and s.run.cleared==1 and s.run.elapsed_trip==2.7 and not s.run.forewarn,"trip state preserved")
	var patrol:Dictionary=s.run.patrols[0]
	check(patrol.marks==2 and patrol.safe and patrol.points==0,"same opponent already used opening")
	through(s,"to_street",1250,1)
	through(s,"to_apartment",362,1)
	check(s.day.hour==18 and s.inv.dump()==snap,"no clock or repeated loot")
	s.finish(false)
	check(s.inv.items[item.id]==item,"retreat returns same tray")

func pantry_supply() -> void:
	var s=make()
	advance(s,1,"apartment")
	var cups:Array=s.inv.list_at("pantry").filter(func(item):return item.kind=="cup")
	check(cups.size()==1,"公寓碗橱首访有一只杯子")
	if cups.size()!=1: return
	var uid:String=cups[0].id
	check(s.inv.move(uid,"bag")=="","从碗橱拿到原杯")
	advance(s,3,"apartment")
	check(not s.inv.list_at("pantry").any(func(item):return item.kind=="cup"),"未到补货日不补杯")
	var saved=copy(s)
	advance(s,4,"apartment")
	advance(saved,4,"apartment")
	cups=s.inv.list_at("pantry").filter(func(item):return item.kind=="cup")
	check(cups.size()==1 and cups[0].id!=uid and s.inv.items.has(uid),"碗橱补货不影响原件")
	check(s.inv.dump()==saved.inv.dump(),"同版续玩碗橱补货一致")

func district_supply() -> void:
	for area in make().harbor.SUPPLIES:
		var s=make()
		advance(s,1,area)
		var plan:Array=s.harbor.SUPPLIES[area]
		var changed:=[]
		for row in plan:
			var it:Dictionary=s.inv.list_at(row[0])[0]
			check(s.inv.move(it.id,"bag")=="","pick a real item from "+row[0])
			changed.append(row[0])
		s.finish(true)
		var old:Dictionary=s.inv.items.duplicate(true)
		advance(s,3,area)
		if area!="depot": check(s.inv.items==old,area+" no supply before date")
		var other=copy(s)
		advance(s,4,area)
		advance(other,4,area)
		check(s.inv.dump()==other.inv.dump(),area+" same seed and saved state")
		for id in old:
			if old[id].loc in changed: check(not s.inv.items.has(id),area+" cleared "+id)
			else: check(s.inv.items.get(id)==old[id],area+" retained "+id)
		for row in plan:
			var refill:Array=s.inv.list_at(row[0]).filter(func(it):return it.origin.ends_with("第 4 日补货"))
			check(refill.size()==1 and refill[0].kind in row,area+" ordinary refill in "+row[0])
		var before:Dictionary=s.inv.dump()
		s.harbor._arrive(s,area)
		check(before==s.inv.dump(),area+" cannot farm by re-entering")
	var full=make()
	advance(full,1,"apartment")
	while full.inv.add("screw","tools",53,"临时寄存")!="": pass
	var tools:Array=full.inv.list_at("tools")
	advance(full,4,"apartment")
	check(tools==full.inv.list_at("tools"),"unactivated bin unchanged")
	full.inv.remove(tools.back().id)
	full.harbor._arrive(full,"apartment")
	check(full.inv.list_at("tools").size()==tools.size()-1,"no reroll after a full container")

func tide() -> void:
	var s=make()
	advance(s,1,"street")
	var first=s.inv.list_at("shore")[0]
	var id:String=s.inv.add("screw","shore",50,"暂存")
	check(id!="" and s.inv.move(first.id,"bag")=="","store and carry")
	s.finish(false)
	s=copy(s)
	advance(s,4,"street")
	check(not s.inv.items.has(id) and not s.inv.items.has(first.id),"low tide bin clears both returns and deposits")
	advance(s,6,"depot")
	var crates:Array=s.inv.list_at("shipment")
	var unsealed:String=s.inv.add("coil","bag",70,"自带寄存件")
	check(unsealed!="" and s.inv.move(unsealed,"shipment")=="","room for stored item")
	advance(s,9,"depot")
	check(not s.inv.items.has(unsealed),"shipment clears stored item")
	for it in crates: check(not s.inv.items.has(it.id),"shipment clears "+it.id)

func coffee() -> void:
	var s=make(16)
	# 这笔码头单在开通批量订货后才能接。
	s.flow.rank=2
	s.market.flags.shop_rank=s.flow.rank
	advance(s,16,"subway")
	s.level=0
	s.feet=Vector2(760,765)
	check(s.records.counter.coffee_left(s)==0,"no emergency supply without contract")
	s.market.orders.coffee=s.market.offer(s)
	s.market.flags["signed:coffee"]=true
	var id:String=s.inv.add("coffee","bag",55,"提前留货")
	check(s.market.toggle_tag(s,"coffee",id)=="" and s.market.tagged(s.inv.items[id],"coffee"),"coffee contract fixture")
	s.inv.items[id].marked=true
	var sell:int=s.records.counter._pay(s,s.inv.items[id])
	s.records.counter.deal(s,id,sell)
	check(not s.inv.items.has(id) and s.market.orders.has("coffee"),"soft reservation can sell without cancelling contract")
	s=copy(s)
	var listing=s.records.counter.quotes(s).filter(func(row):return row.id==id)[0]
	s.records.counter.deal(s,id,listing.amount)
	check(s.inv.items[id].origin=="提前留货" and not s.inv.items[id].has("order") and not s.inv.items[id].has("order_tags") and not s.inv.items[id].has("marked"),"buyback same serial without stale flags")
	var balance:int=s.day.cash
	for i in 3:
		var row=s.records.counter.quotes(s)[0]
		check(row.kind=="coffee" and row.amount==-100 and s.records.counter.coffee_left(s)==3-i,"limited offer")
		s.records.counter.deal(s,row.id,row.amount)
		s.records.counter.deal(s,row.id,row.amount)
		check(s.day.cash==balance-(i+1)*100,"exactly one charge per issue")
		s=copy(s)
	check(s.records.counter.coffee_left(s)==0 and s.inv.count_kind("coffee")==4,"saved limit")
	s.finish(false)
	advance(s,19,"subway")
	s.market.orders.erase("coffee")
	s.market.flags.coffee_sold=true
	check(s.records.counter.coffee_left(s)==0 and s.inv.count_kind("coffee")==4,"no restock after new cycle or retreat")
	var other=make(16)
	advance(other,16,"subway")
	other.level=0
	other.feet=Vector2(760,765)
	other.market.flags.coffee_sold=true
	other.day.cash=98
	var offer=other.records.counter.quotes(other)[0]
	other.records.counter.deal(other,offer.id,offer.amount)
	check(other.records.counter.coffee_left(other)==3 and other.day.cash==98,"refused purchase costs nothing")
	other.day.cash=300
	while other.inv.add("screw","bag",42,"占位测试")!="": pass
	other.records.counter.deal(other,offer.id,offer.amount)
	check(other.records.counter.coffee_left(other)==3 and other.day.cash==300,"insufficient space costs nothing")

func _tap(code:Key) -> void:
	for down in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=code
		ev.pressed=down
		root.push_input(ev,true)

func _screen() -> void:
	var g=preload("res://main.gd").new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	s.day.day=16
	s.day.hour=18
	s.day.shop="closed"
	s.day.cash=300
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.market.flags.coffee_sold=true
	s.harbor.shortcuts.subway=true
	check(s.enter("subway")=="","enter market")
	s.level=0
	s.feet=Vector2(760,765)
	g._sync(true)
	for i in 5: g._process(1./60.)
	for frame in 4: await process_frame
	g.focus_lost=false
	_tap(KEY_E)
	var desk=g.record_desk
	check(desk.visible and desk.page=="broker","counter opens")
	for frame in 4: await process_frame
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=desk.focus_btn.get_global_rect().get_center()
		click.global_position=click.position
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		root.push_input(click,true)
	check(desk.selected.get("id")=="coffee-1","mouse selects first coffee")
	for frame in 4: await process_frame
	await RenderingServer.frame_post_draw
	var directory:=ProjectSettings.globalize_path("res://../build/outlook-check").simplify_path()
	DirAccess.make_dir_recursive_absolute(directory)
	check(root.get_texture().get_image().save_png(directory.path_join("coffee.png"))==OK,"coffee preview")
	_tap(KEY_ESCAPE)
	check(not desk.visible and s.day.cash==300 and s.records.counter.coffee_left(s)==3,"back cancels offer")
	for frame in 3: await process_frame
	g.focus_lost=false
	_tap(KEY_E)
	await process_frame
	desk._act("quote:0")
	await process_frame
	check(desk.visible and desk.selected.get("id")=="coffee-1" and desk.focus_btn.has_focus(),"resume same offer with confirm focused")
	_tap(KEY_ENTER)
	await process_frame
	check(s.day.cash==200 and s.records.counter.coffee_left(s)==2 and s.inv.count_kind("coffee")==1,"keyboard purchase")
	_tap(KEY_ESCAPE)
	check(not desk.visible and s.away(),"back resumes trip")
	g.queue_free()
	for frame in 4: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	routes()
	pantry_supply()
	district_supply()
	tide()
	coffee()
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--shots"): await _screen()
	print("Night resupply 016: %d checks, %d failed"%[checks,errors])
	quit(int(errors>0))
