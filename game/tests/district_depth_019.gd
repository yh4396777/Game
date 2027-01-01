extends SceneTree
## Check the graph as the player sees it, then take each tidal bypass at 20 Hz.
const Session=preload("res://core/session.gd")
const Game=preload("res://main.gd")
const View=preload("res://ui/block_map.gd")
const Locations=preload("res://world/locations.gd")
const Street=preload("res://raid/street_walk.gd")
var count:=0
var failed:=0

func verify(pass_:bool,label:String)->void:
	count+=1
	if pass_: return
	failed+=1
	push_error(label)

func _initialize()->void:
	play.call_deferred()

func setup(s,date:int)->void:
	s.day.day=date
	s.day.hour=18
	s.day.shop="closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.harbor.morning(s)

func sample(site:String,date:=4):
	var s=Session.new()
	s.start(211)
	setup(s,date)
	if site!="street": s.harbor.shortcuts[site]=true
	verify(s.enter(site)=="","enter "+site)
	return s

func news()->void:
	var calendar=preload("res://raid/city_events.gd")
	var stock=preload("res://shop/supplies.gd")
	var seen:={}
	var different:=false
	var wet:=false
	for date in range(31,251):
		var a:Dictionary=calendar.outlook(date,211)
		var b:Dictionary=calendar.outlook(date,7981)
		different=different or a!=b
		if a.has("rain"):
			wet=true
			for day in range(a.rain.start,a.rain.end+1):
				verify(calendar.Climate.forecast(day,211) in ["雨天","暴雨"],"rain news never contradicts weather")
		for kind in a:
			var row:Dictionary=a[kind]
			verify(row.start<=date and row.end>=date and calendar.outlook(row.end,211)[kind]==row,"same event until last day")
			if seen.has(kind) or kind=="rain": continue
			seen[kind]=date
			var s=Session.new()
			s.new_game(211)
			s.day.day=date
			s.flow.rank=5
			s.flow.stage="trading"
			s.inv.opening_kit=false
			s.market.flags.shop_rank=5
			s.market.morning(s)
			s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
			verify(s.market.flags.city_events[kind]==row,"visitor flags share bulletin "+kind)
			match kind:
				"water": verify(s.day.scarce and s.trade.demand=="water","water demand")
				"festival": verify(s.trade.demand=="juice","festival demand")
				"shutdown": verify(stock.remaining(s,"coil")==3,"reduced stock")
				"strike": verify(stock.arrival(s,["water"])==row.end+1,"strike delays port")
			var loaded=Session.new()
			verify(loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))),"reload late city event")
			verify(loaded.market.events(date)==s.market.events(date) and loaded.trade.queue==s.trade.queue,"no event reroll")
	verify(different and wet and seen.size()==6,"sample all later events")

func graph()->void:
	for date in [3,4,5,8,10,16]:
		var s=sample("street",date)
		var h=s.harbor
		h.registered=true
		h.visited.office=1
		var locks:=["washline","rail","pipes","scrap","relay"]
		for bits in 32:
			h.unlatched.clear()
			for i in locks.size():
				if bits&(1<<i): h.unlatched[locks[i]]=true
			h.area="street"
			for dest in h.ROUTES:
				if not h.open_site(s,dest): continue
				h.area="street"
				var path:Array=h.path_to(s,"street",dest)
				verify(not path.is_empty(),"reachable "+dest)
				var possible:=true
				for n in range(0,path.size()-1):
					h.area=path[n]
					var local:Dictionary=Locations.get_map(s)
					if not local.has(h.Passages.first_gate(path.slice(n))):
						possible=false
						break
				verify(possible,"all steps have active gates "+str(path))
				h.area=dest
				h.marked="exit"
				var home:Array=h.Passages.journey(s,"exit")
				var chosen:String=h.next_gate(s)
				verify(not home.is_empty() and Locations.get_map(s).has(chosen),"return via "+chosen+" from "+dest)
				h.area="street"

func shot(label:String)->void:
	if DisplayServer.get_name()=="headless": return
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var file:=OS.get_environment("APPDATA").path_join(label+".png")
	verify(root.get_texture().get_image().save_png(file)==OK,"screenshot "+label)

func key(g,code:Key)->void:
	var ev:=InputEventKey.new()
	ev.pressed=true
	ev.keycode=code
	g._input(ev)

func ramp(g,up:bool)->void:
	key(g,KEY_W if up else KEY_S)
	for i in 220:
		g.step(.05)
		if not g.world.stair and g.s.level==(2 if up else 1): break
	verify(not g.world.stair and g.s.level==(2 if up else 1),"landed on correct tier")

func bypass(day:int,axis:int,target:String)->void:
	var g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	setup(s,day)
	var h=s.harbor
	verify(s.enter("walk_"+target)=="","departure")
	var before:int=s.records.trip
	g._sync(true)
	g.world.quiet=true
	for i in 11: g.step(.05)
	var route:Array=h.Passages.journey(s,target)
	verify(View._detour(s,route),"street notes tide")
	var steps:=Street.waypoints(h.flood(day),Vector2(s.feet.x,s.level),Vector2(h.Passages.FRONT[target][0],1))
	verify(steps.size()==6,"both bypass flights")
	for i in range(1,steps.size()):
		if steps[i].y==1 and steps[i-1].y==1:
			verify(not Street._blocked(h.flood(day),steps[i-1].x,steps[i].x),"dry walking route")
	key(g,KEY_M)
	verify(g.panel.arg==target,"map follows target")
	await shot("tide-"+target)
	key(g,KEY_ESCAPE)
	for i in 90: g.step(.05,axis)
	verify(h.area=="street" and is_equal_approx(s.feet.x,h.flood(day).x if axis>0 else h.flood(day).y),"blocked on ground")
	await ramp(g,true)
	verify(is_equal_approx(s.feet.x,steps[2].x),"upstairs matches map")
	for i in 210:
		g.step(.05,axis)
		if absf(s.feet.x-steps[3].x)<6.95: break
	await ramp(g,false)
	verify(is_equal_approx(s.feet.x,steps[4].x),"downstairs matches map")
	for i in 100:
		g.step(.05,axis)
		if h.area==target: break
	verify(h.area==target and s.records.trip==before and h.marked=="","same trip through door")
	key(g,KEY_E)
	verify(h.area=="street","deliberate return")
	key(g,KEY_M)
	key(g,KEY_E)
	key(g,KEY_M)
	verify(h.marked=="exit" and h.next_gate(s)=="exit","return to shop marked")
	await shot("return-"+target)
	key(g,KEY_ESCAPE)
	g.world.request("exit")
	for i in 480:
		g.step(.05)
		if not s.away(): break
	verify(not s.away() and s.day.raid=="returned" and s.enter("street")!="","tide-safe home route closes trip")
	g.queue_free()
	await process_frame

func catchup()->void:
	var s=sample("ferry",2)
	var first:String=s.inv.list_at("cold")[0].id
	verify(s.inv.move(first,"bag")=="","activate ice room")
	s.finish(true)
	s.day.day=9
	s.harbor.morning(s)
	var fish:Array=s.inv.list_at("cold").filter(func(it):return it.kind=="fish")
	verify(s.inv.field.cycles.cold.round==2 and fish.size()==1,"D5 and D8 batches")
	if fish.is_empty(): return
	var piece:Dictionary=fish.front()
	verify(piece.get("aged_day")==8 and s.inv.fresh_factor(piece)==0.,"one night since D8 for unrefrigerated fish")
	var loaded=Session.new()
	verify(loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))),"reload catchup")
	loaded.harbor.morning(loaded)
	verify(loaded.inv.items[piece.id].revision==piece.revision,"no repeated aging")

func combat()->void:
	var s=sample("depot")
	s.level=0
	s.feet=Vector2(901,765)
	s.run.patrols[1].x=686.
	s.run.grace=0.
	var id:String=s.inv.add("slug_pistol","bag",42,"测试")
	var pellet:String=s.inv.add("pellet","bag",50,"测试")
	verify(s.inv.equip(id)=="" and s.run.pulse(s.feet.x,s.level)=="","fire across floor")
	verify(s.run.pulse_dir==-1 and s.run.pulse_floor==0 and not s.inv.items.has(pellet),"round charged on input")
	var loaded=Session.new()
	verify(loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))),"reload before contact")
	verify(loaded.run.pulse_dir==-1 and loaded.run.pulse_floor==0,"left shot retains direction and level")
	loaded.run.tick(.16,loaded.feet.x,loaded.level,false)
	verify(loaded.run.committed and loaded.run.patrols[1].marks==2,"one shot")
	var again=Session.new()
	verify(again.restore(JSON.parse_string(JSON.stringify(loaded.dump()))),"save after contact")
	verify(again.run.flare>0 and again.run.flare_from.is_equal_approx(loaded.run.flare_from),"replay correct muzzle")
	again.run.tick(.43,again.feet.x,again.level,false)
	verify(not again.run.committed and again.run.patrols[1].marks==2 and not again.inv.items.has(pellet),"no repeat")
	var strength:float=again.body.stamina
	again.run.tick(525.,again.feet.x,-1,true)
	verify(again.body.stamina==strength and again.run.remaining>0,"idle costs no stamina and no timer")
	again.run.grace=0.
	again.run.health=1
	again.run._bump(again.run.patrols[1])
	verify(again.run.lethal and not again.ending.is_empty() and not again.run.active(again),"death")
	var money:int=again.day.cash
	again.harbor.area="subway"
	again.feet=Vector2(760,765)
	verify(again.records.counter.quotes(again).is_empty(),"no post-mortem deal")
	again.harbor.cross(again,"shortcut_home")
	verify(again.day.cash==money and again.day.raid!="returned","no post-mortem escape")

func bridge()->void:
	var s=sample("apartment")
	var h=s.harbor
	h.shortcuts.clear()
	s.feet.x=h.BRIDGES.apartment
	var a:String=s.inv.add("wood","bag",49,"测试")
	var b:String=s.inv.add("screw","bag",49,"测试")
	s.inv.items[a].personal=true
	verify("需有" in h.cross(s,"fix_apartment"),"never auto-supply reserved material")
	s.inv.items[a].personal=false
	verify("再按" in h.cross(s,"fix_apartment"),"preview bridge")
	s.inv.remove(b)
	var c:String=s.inv.add("screw","bag",40,"替代")
	verify("再按" in h.cross(s,"fix_apartment") and s.inv.items.has(c),"replacement needs new confirmation")
	h.cross(s,"fix_apartment")
	h.marked="exit"
	verify(h.next_gate(s)=="shortcut_home" and h.Passages.journey(s,"exit")==["apartment","exit"],"bridge route")
	verify(h.path_to(s,"apartment","street")==["apartment","street"],"public path independent of private shortcut")
	verify(not s.inv.items.has(c) and not s.inv.items.has(a),"repair paid once")
	h.cross(s,"shortcut_home")
	verify(not s.away() and s.day.raid=="returned","direct home gate")

func originals()->void:
	# 原件从对应场所生成，拿起再放回，跨两个三日周期后重新进入。
	var places:={"clue":"apartment","brass":"apartment","ledger":"ferry","old_map":"ferry","lab_record":"depot","star_tide":"depot","disc_seat":"depot"}
	for kind in places:
		var s=sample(places[kind],8)
		if kind=="brass":
			s.market.flags.trunk=true
			s.harbor.inspect(s,"trunk")
		if kind=="disc_seat":
			s.level=2
			s.feet=Vector2(562,465)
			s.records.wipe(s)
		var id:String=s.inv.field.originals.get(kind,{}).get("id","")
		verify(s.inv.items.has(id),"generated "+kind)
		if not s.inv.items.has(id): continue
		var box:String=s.inv.items[id].loc
		verify(s.inv.move(id,"bag")=="" and s.inv.move(id,box)=="","restash "+kind)
		verify(s.inv.field.cycles.get(box,{}).get("due")==11,"activate "+kind)
		s.finish(true)
		for day in [11,14]:
			s.day.day=day
			s.day.hour=18
			s.day.raid="fresh"
			s.flow.acknowledged=day
			s.harbor.morning(s)
			verify(s.inv.field.state(kind)=="lost" and s.inv.field.originals[kind].id==id and not s.inv.items.has(id),"permanent original register "+kind)
			var loaded=Session.new()
			if not loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))):
				verify(false,"lost original restore "+kind)
				break
			s=loaded
			verify(s.enter(places[kind])=="","revisit "+kind)
			if kind=="brass": s.harbor.inspect(s,"trunk")
			if kind=="disc_seat":
				s.level=2
				s.feet=Vector2(562,465)
				verify("七张票" in s.records.wipe(s) and s.records.flags.has("stubs"),"paper trail survives lost record")
				verify(not s.records.flags.has("date") and not s.records.flags.has("heard") and not s.records.heard.has("seatB"),"餐票不能代翻轮渡簿或听录音")
				verify(not s.records.can_invite(),"唱片已不在，不能凭纸票约试听")
				s.records.claim(s,"receipt")
				verify(s.records.route=="" and not s.records.flags.has("license"),"只有票根，不代签回条")
			verify(s.inv.add(kind,"bag",77,"测试")=="" and not s.inv.items.values().any(func(it): return it.kind==kind),"no replacement "+kind)
			s.finish(true)
	# 营业牌进入装配，序章木箱不用三日搜刮周期。
	var first=Session.new()
	first.new_game(89)
	first.flow.flags={"bag":true,"cabinet":true,"mobile":true,"read_tip":true}
	verify(first.enter("street")=="","intro")
	var plate:String=first.inv.field.originals.open_plate.id
	for it in first.inv.list_at("opening_box"): first.inv.move(it.id,"bag")
	first.flow.do_step(first,"well")
	first.flow.do_step(first,"stall")
	first.flow.return_home(first)
	for step in ["prints","till","shelf"]: first.flow.do_step(first,step)
	first.inv.move(first.carried("cup").id,"shelf")
	first.flow.do_step(first,"sign")
	verify(first.inv.field.state("open_plate")=="installed" and first.inv.field.originals.open_plate.id==plate and first.inv.add("open_plate","bag",50,"测试")=="","sign installed once")
	var reload=Session.new()
	verify(reload.restore(JSON.parse_string(JSON.stringify(first.dump()))) and reload.inv.field.originals.open_plate.id==plate and reload.inv.field.state("shades")=="well","sign and lost shades persist")

func doorways()->void:
	var s=sample("street",8)
	for site in s.harbor.ROUTES:
		var route:Dictionary=s.harbor.ROUTES[site]
		if route.levels.is_empty(): continue
		s.harbor.area=site
		var landings:=[route.entry]
		if site in s.harbor.BACK_DOORS: landings.append([s.harbor.BACK_DOORS[site],1])
		if site in s.harbor.BRIDGES: landings.append([s.harbor.BRIDGES[site],1])
		for link in s.harbor.Passages.ROUTES:
			if link[0]==site: landings.append(link[2])
			if link[1]==site: landings.append(link[3])
		for point in landings:
			if point[1] not in route.levels: continue
			s.level=point[1]
			s.feet=Vector2(point[0],765.-150.*s.level)
			var run=s.run
			run.prepare(480,route.exit,route.levels,[])
			var actor:Dictionary=run.patrols[route.levels.find(s.level)]
			actor.merge({"x":clampf(s.feet.x,418.,1192.),"marks":2,"state":"rush","delay":.13},true)
			run.grace=0.
			run.land(s)
			verify(actor.state=="walk" and actor.marks==2 and absf(actor.x-s.feet.x)>=run.SIGHT_LINE,site+" entry keeps marks and clearance "+str(point))
			verify(actor.x==clampf(actor.x,418.,1192.),"patrol on walkable floor")
			for i in 35: run.tick(.05,s.feet.x,s.level,false)
			verify(not run.danger(s) and run.health==3,site+" safe during arrival "+str(point))

func reactions()->void:
	for hz in [15,30,60,120]:
		for side in [-1,1]:
			for evade in [true,false]:
				var s=sample("depot")
				var run=s.run
				run.grace=0.
				s.feet.x=712.
				var guard:Dictionary=run.patrols[0]
				guard.x=s.feet.x+side*105.
				guard.dir=-side
				var dt:float=1./hz
				run.tick(dt,s.feet.x,1,false)
				verify(run.danger(s) and guard.state=="alert","threat is readable")
				for i in int(hz*.65): run.tick(dt,s.feet.x,1,false)
				verify(run.health==3 and run.danger(s),"reaction at "+str(hz)+"Hz")
				if evade: verify(run.evade(s.feet.x,1,-side),"dodge during windup")
				for i in int(hz*1.1): run.tick(dt,s.feet.x,1,false)
				verify(run.health==(3 if evade else 2) and s.body.injury==int(not evade),"threat causes only one injury if not evaded")
				verify(guard.state=="rest" and absf(guard.x-s.feet.x)>=run.CLEARANCE-.1,"withdraw after melee")

func restaurant()->bool:
	var g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	setup(s,4)
	verify(s.enter("walk_factory")=="","D4 walk from port")
	var run=s.run
	g._sync(true)
	for i in 141: g.step(1./60.,1)
	for i in 40: g.step(1./60.)
	verify(s.harbor.area=="ferry" and run.health==3 and s.body.injury==0,"141 right, 40 still, no door ambush")
	var guard:Dictionary=run.patrols[0]
	verify(absf(s.feet.x-guard.x)>=run.CLEARANCE and guard.x>610.+run.CLEARANCE,"galley actors separate")
	await shot("ferry-arrive")
	for i in 210:
		g.step(1./60.,int(s.feet.x<695.))
		if run.danger(s): break
	verify(run.danger(s) and guard.state=="alert" and run.health==3,"recognizable windup before first injury")
	verify(g.beat_hud.sound_caption()=="" and not g.notice.visible,"windup has no action prompt")
	verify(g.audio._last.has("warn"),"danger cue requested")
	var events:int=g.audio.ROUTE.get("warn",1)
	var level:float=g.audio.levels[events]
	for volume in [0.,.25,.5,.75,1.]:
		g.audio.volume(events,volume)
		var bus:=AudioServer.get_bus_index(g.audio.BUSES[events])
		verify(AudioServer.is_bus_mute(bus)==(volume==0.) and g.beat_hud.sound_caption()=="","volume changes never add combat prompts")
		if volume>0.: verify(is_equal_approx(AudioServer.get_bus_volume_linear(bus),volume*volume),"event volume")
	g.audio.volume(events,level)
	await shot("ferry-alert")
	var keys=preload("res://ui/keymap.gd")
	verify(keys.rebind(KEY_SPACE,KEY_V)=="","rebind dodge")
	g.panel.captions=true
	g.panel.large_type=true
	g.panel.deep_ink=true
	var markers:bool=g.world.markers
	key(g,KEY_H)
	verify(g.world.markers==markers and g.beat_hud.sound_caption()=="脚步声靠近","H, large type and rebind leave just sound captions")
	g.panel.show_keys=false
	verify(g.beat_hud.sound_caption()=="脚步声靠近","sound caption without key labels")
	g.panel.show_keys=true
	var stamina:float=s.body.stamina
	s.body.stamina=0.
	verify(g.beat_hud.sound_caption()=="脚步声靠近","sound independent of stamina")
	s.body.stamina=stamina
	g.toast("「七个人，都到了。」")
	var anchor:Vector2=g.world.stage.to_global(s.feet)
	var caption_at:Vector2=g.beat_hud.caption_position(anchor)
	verify(caption_at.y+48.<g.notice.position.y and caption_at.y<anchor.y-112*g.world.stage.scale.y,"sound caption clears dialogue and player")
	await shot("ferry-remap")
	key(g,KEY_SPACE)
	verify(run.slip<=0. and s.body.stamina==stamina,"old key unbound")
	key(g,KEY_V)
	verify(run.slip>0. and s.body.stamina<stamina and not run.danger(s),"early input immediately breaks pursuit")
	var cost:float=stamina-s.body.stamina
	var loaded=Session.new()
	verify(loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))),"save while sidestepping")
	for i in 84: g.step(1./60.)
	verify(run.health==3 and absf(guard.x-s.feet.x)>=run.CLEARANCE-.1,"first dodge prevents damage, no lingering overlap")
	verify(loaded.run.slip>0. and is_equal_approx(loaded.body.stamina,stamina-cost),"sidestep paid once")
	var now:float=s.feet.x
	guard.x=now+run.CONTACT-1.
	guard.dir=-1
	guard.state="rush"
	guard.delay=run.RUSH
	run.grace=0.
	g.world._fade=.30
	g.notice.hide()
	g.audio._last.erase("warn")
	for i in 12: g.step(1./60.)
	verify(run.health==3 and guard.state=="rush" and is_equal_approx(guard.delay,run.RUSH),"blackout freezes the threat")
	for i in 18:
		g.step(1./60.)
		if run.health<3: break
	verify(run.health==2 and s.body.injury==1 and run.last_hit,"one visible hit")
	verify(g.world.building.keeper.last_phase=="hurt" and g.audio._last.has("warn"),"hit pose and event cue together")
	if DisplayServer.get_name()!="headless": verify(g.audio._players.warn.stream!=null,"rendered cue stream")
	verify(run.health==2 and s.body.injury==1 and run.encounter.linger==0. and not g.notice.visible,"damage changes health without a message")
	await shot("ferry-wound")
	for i in 22: g.step(1./60.)
	verify(run.health==2 and absf(guard.x-s.feet.x)>=run.CLEARANCE-.1,"recovery spacing")
	keys.restore({})
	g.panel.large_type=false
	g.panel.deep_ink=false
	g.panel.captions=false
	g.queue_free()
	await process_frame
	return true

func supplies(s,recipe:Dictionary)->Array:
	var result:=[]
	for kind in recipe:
		for n in recipe[kind]:
			var id:String=s.inv.add(kind,"bag",61,"测试")
			verify(not id.is_empty(),"supply "+kind)
			result.append(id)
	return result

func weather_prices()->void:
	for day in [7,12,23,26]:
		var s=Session.new()
		s.new_game(211)
		s.flow.stage="trading"
		s.flow.rank=6
		s.inv.opening_kit=false
		s.market.flags.shop_rank=6
		s.day.day=day
		s.market.morning(s)
		s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
		var cold:bool=day==7
		if cold: verify(s.trade.in_demand("gloves") and s.trade.in_demand("water"),"water shortage and cold wave coexist")
		elif day==23: verify(s.trade.in_demand("raincoat"),"acid rain clothing")
		else:
			verify(s.trade.in_demand("water") and s.trade.in_demand("soda") and s.trade.in_demand("juice"),"drinks and clean water despite campaign")
			var beverage:String=s.inv.add("juice","bag",60,"果汁")
			var guest={"kind":"juice","id":"baker","budget":900,"min_q":1,"seller":false,"rate":100}
			s.trade.queue.push_front(guest)
			var price:float=s.trade.offer_amount(s.inv,beverage)
			s.trade.weather=""
			var usual:float=s.trade.offer_amount(s.inv,beverage)
			verify(usual>0 and is_equal_approx(price,usual*1.25),"heat increases drink price once")
			s.trade.weather="高温"
			s.trade.queue.pop_front()
		var other=Session.new()
		verify(other.restore(JSON.parse_string(JSON.stringify(s.dump()))) and other.trade.weather==s.weather_name() and other.trade.queue==s.trade.queue,"weather and fixed visit list reload")

func weather_batches()->bool:
	var g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var s=g.s
	setup(s,21)
	s.market.flags.shop_rank=7
	s.flow.rank=7
	s.day.cash=100000
	g.panel.quiet_motion=true
	var f=s.facilities
	var c=f.Catalog
	verify(f.buy(s,"yard",true)=="" and f.buy(s,"roof",true)=="","outdoor access")
	verify(f.buy(s,"grow")=="","growing plan")
	for x in [1427,1160]:
		verify(f.place(s,"grow",supplies(s,c.PLANS.grow[3]),x,1,1,false)=="","place grow "+str(x))
		var id:="unit_%d"%f.serial
		if not f.units.has(id): return false
		s.level=1
		s.feet=Vector2(f.approach(f.units[id]),615)
		verify(f.start(s,id,"grain",supplies(s,c.LINES.grain[0]))=="","real grain batch")
	var initial:Dictionary=f.dump()
	var outdoor:Dictionary=f.forecast(s,"unit_1")
	var indoor:Dictionary=f.forecast(s,"unit_2")
	verify(indoor.day==24 and outdoor.day==25 and initial==f.dump(),"previews include acid delay without changing stock")
	for date in [22,23]:
		s.day.day=date
		f.next_day(s,preload("res://world/climate.gd").forecast(date-1,s.draw_seed))
		s.flow.acknowledged=date
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	var tray:Dictionary=f.units.unit_1.batch
	verify(s.weather_name()=="酸雨" and f.state("unit_1",s)=="酸雨暂停" and f.state("unit_2",s)=="生产中","same crop protected indoors")
	verify(tray.left==1 and f.tonight(s)=={"running":1,"paused":1,"ready":1},"bed excludes paused outdoor line")
	var locked:Dictionary=f.dump()
	var expected:Array=s.market._scheduled(s).filter(func(row):return row.kind=="grain")
	verify(expected.size()==2 and expected[0].date==24 and expected[1].date==25 and expected[1].q==outdoor.spec.quality,"order stock dates and grades")
	s.feet=Vector2(f.approach(f.units.unit_1),615)
	g._sync(true)
	g.step(.4)
	g.panel.large_type=true
	g.show_page("facilities","use:unit_1")
	await shot("acid-plant")
	g.panel.clear()
	g.show_page("bulletin")
	await shot("acid-phone")
	g.panel.clear()
	g.show_page("sleep")
	await shot("acid-sleep")
	g.panel.clear()
	verify(locked==f.dump(),"opening pages and cancelling does not advance a batch")
	verify(s.close_day()=="" and s.day.day==24 and tray.paused and tray.left==1 and f.units.unit_2.batch.left==0,"actual bedtime confirms forecast")
	verify(f.state("unit_1",s)=="生产中","resumes on clear date")
	var loaded=Session.new()
	verify(loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))),"reload acid overnight")
	verify(loaded.facilities.forecast(loaded,"unit_1")==outdoor,"unchanged after reload")
	var before:Dictionary=loaded.facilities.dump()
	loaded.facilities.next_day(loaded,"晴天")
	verify(loaded.facilities.dump()==before,"same date never gives a second sun tick")
	loaded.day.day=25
	loaded.facilities.next_day(loaded,preload("res://world/climate.gd").forecast(24,s.draw_seed))
	verify(loaded.facilities.output("unit_1")==outdoor.spec and loaded.facilities.units.unit_1.batch.finished==25,"forecast equals actual harvest")
	for crop in ["grain","grape","leaf"]:
		var unit:={"plan":"grow","level":2,"x":802,"tier":1,"batch":{"line":crop,"lots":1,"left":1,"last":1,"paused":false}}
		f._advance_batch(unit,2,"晴天")
		verify(f._output(unit).quality==(55 if crop=="leaf" else 58),"selective sunlight "+crop)
	var roof:={"plan":"purifier","level":4,"x":1240,"tier":1,"batch":{"line":"clean","lots":1,"left":1,"last":1,"paused":false}}
	verify(not f._advance_batch(roof,2,"酸雨") and roof.batch.left==1 and f._advance_batch(roof,3,"晴天"),"roof water treatment pauses then resumes")
	for sky in ["雨天","暴雨"]:
		var gutter:Dictionary=f._gutter()
		verify(f._advance_batch(gutter,2,sky) and gutter.batch.ml==(1000 if sky=="雨天" else 2000),"automatic collection amount "+sky)
		f._advance_batch(gutter,3,"暴雨")
		verify(gutter.batch.ml==2000,"rain capacity")
	g.panel.large_type=false
	g.queue_free()
	await process_frame
	return true

func play()->void:
	news()
	weather_prices()
	verify(await weather_batches(),"weather scenarios completed")
	graph()
	bridge()
	catchup()
	combat()
	originals()
	doorways()
	reactions()
	verify(await restaurant(),"restaurant completed")
	await bypass(16,1,"ferry")
	await bypass(5,-1,"apartment")
	print("District depth 019 · %d checks, %d failed"%[count,failed])
	quit(int(failed>0))
