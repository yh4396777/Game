extends SceneTree
## The long run exercises the roster and actual dispatches. Food and order
## goods are supplied by the fixture so that this is not a balance simulation.
const Session=preload("res://core/session.gd")
const Main=preload("res://main.gd")
const Lines=preload("res://shop/order_lines.gd")
const Journal=preload("res://ui/journal.gd")
const Dialogue=preload("res://shop/visitor_dialogue.gd")
const Loot=preload("res://raid/loot_cycles.gd")
const Inventory=preload("res://pack/inventory.gd")
const WalkIns=preload("res://shop/walk_ins.gd")
const Cast=preload("res://core/cast.gd")
var checks:=0
var failed:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,msg:String) -> void:
	checks+=1
	if ok: return
	failed+=1
	push_error("Story 019 "+msg)

func run() -> void:
	for test in [long_run,callbacks,missed_visits,neighbour_visits,booking,profile,partners,identity,calendar,originals]:
		if test.call()!=true: check(false,"incomplete "+test.get_method())
	if await ui()!=true: check(false,"counter and journal")
	print("Story 019 · %d checks, %d failed"%[checks,failed])
	quit(int(failed>0 or checks<1000))

func state(date:int):
	var s=Session.new()
	s.new_game(731)
	s.day.day=date
	s.day.cash=2000
	s.flow.rank=7
	s.flow.stage="trading"
	s.inv.opening_kit=false
	s.market.flags.shop_rank=7
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	return s

func reload_state(s):
	var copy=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))),"load day "+str(s.day.day))
	check(copy.trade.memories==s.trade.memories and copy.trade.queue==s.trade.queue and copy.trade.callbacks==s.trade.callbacks,"remember people without reroll")
	return copy

func originals() -> bool:
	var rng:=RandomNumberGenerator.new()
	rng.seed=73
	for kind in Loot.Field.ORIGINALS:
		var s=state(14)
		var inv=s.inv
		var id:String=inv.field.originals.get(kind,{}).get("id","")
		if id=="":
			id=Loot.put(s,kind,"tools",rng,"旧箱")
		elif inv.items[id].loc=="worn":
			check(kind=="shades" and inv.unequip("饰品一")=="","only the glasses start worn")
		check(id!="" and inv.field.state(kind)=="world","first original "+kind)
		check(Loot.put(s,kind,"fridge",rng,"另一处")=="" and inv.add(kind,"kitchen",60,"委托")=="","shared gate "+kind)
		if kind=="star_tide":
			for name in ["star_legacy","star_night"]: check(inv.add(name,"bag",75,"别名")=="","same record "+name)
		var current:=Inventory.new()
		check(current.restore(JSON.parse_string(JSON.stringify(inv.dump()))) and current.field.originals[kind].id==id,"single instance on disk "+kind)
		inv.field.begin(inv,s.day.day)
		if kind=="shades": check(inv.move(id,"tools")=="","stash original")
		inv.field.touch(inv.items[id].loc)
		inv.field.finish()
		s.day.day+=Loot.Field.DAYS
		Loot.advance(s)
		check(inv.field.state(kind)=="lost" and inv.field.originals[kind].id==id and not inv.items.has(id),"loss recorded "+kind)
		var after:=Inventory.new()
		check(after.restore(JSON.parse_string(JSON.stringify(inv.dump()))) and after.field.state(kind)=="lost","loss persists "+kind)
		check(after.add(kind,"bag",75,"奖励")=="" and after.add_restock(kind,75,"订购")=="" and Loot.put(s,kind,"tools",rng,"补货")=="","no reissue "+kind)
	return true

func dispatch(s,o:Dictionary) -> bool:
	var draft:={}
	var rows:=Lines.rows(o)
	for i in rows.size():
		var line:Dictionary=rows[i]
		var left:=Lines.target(line)
		while left>0:
			var uid:String=s.inv.add(line.kind,"shelf",90,"回归样品")
			if uid=="": uid=s.inv.add(line.kind,"kitchen",90,"回归样品")
			if uid=="": uid=s.inv.add(line.kind,"bag",90,"回归样品")
			if uid=="": return false
			var item:Dictionary=s.inv.items[uid]
			if s.inv.liquid(item)=="water":
				item.proof=3
				item.quality=96.
			var units:=Lines.amount(s.inv,line,item)
			if units<=0 or Lines.choose(s.inv,o,draft,i,uid)!="": return false
			left-=units
	var cash:int=s.day.cash
	if s.market.submit(s,o.id,draft)!="": return false
	return s.day.cash==cash+o.total-o.deposit and s.market.submit(s,o.id,draft)!=""

func long_run() -> bool:
	var s=state(2)
	s.inv.add("cup","shelf",55,"旧街")
	s.trade.teach()
	var invites:={}
	var meetings:={}
	var orders_seen:={}
	var topics:={}
	var returning:={}
	for date in range(2,134):
		check(s.day.day==date and s.day.shop=="fresh","one day at a time")
		var t=s.trade
		check(t.total<=10 and t.total==t.queue.size(),"slots")
		if date==18: s.inv.add("distilled","bag",50,"蒸馏样品")
		var pending:Dictionary=s.market.offer(s)
		if date in [14,15,18,22] or (date>=25 and (date-25)%3==0):
			check(not pending.is_empty() and Lines.valid(s.inv,pending),"valid contract "+str(date))
			if date>=25:
				orders_seen[str(pending.lines)]=true
				check(pending.lines.size()==2,"two distinct supplies")
			check(s.market.execute(s,"accept:"+pending.id)=="" and s.market.execute(s,"accept:"+pending.id)!="","accept once")
		check(t.open(s.day,s.market.orders)=="","open")
		s.market.opened(s)
		for i in range(t.total):
			if t.start_service()!="": return false
			t.greet(s)
			var g:Dictionary=t.current()
			if g.has("intro_job"):
				check(not g.has("keepsake") and not g.has("purpose") and t.clues.get("met:"+g.intro_job,0)==0,"ordinary first visit "+g.intro_job)
				meetings[g.intro_job]=date
			if g.has("keepsake"):
				check(meetings.get(g.keepsake,date)<date and t.clues.get("met:"+g.keepsake)==meetings.get(g.keepsake),"personally met before request "+g.keepsake)
				check(not invites.has(g.keepsake),"a passed invitation stays in the book")
				invites[g.keepsake]=true
			if g.has("followup"): returning[g.followup]=int(returning.get(g.followup,0))+1
			if g.has("topic"): topics[g.topic]=true
			if g.get("important",false):
				if g.id=="rain": check(t.answer_rain(s.day,1)=="","answer")
				check(t.conclude(s.day)=="","conclude")
			elif g.has("pickup"):
				var o:Dictionary=s.market.orders[g.pickup]
				if date%2==0: check(t.serving and s.market.submit(s,o.id,{},true)=="","decline")
				elif not dispatch(s,o):
					check(false,"could not fill "+o.id)
					return false
			else:
				var cash:int=s.day.cash
				t.hear(s.day)
				var log_size:int=s.day.log.size()
				t.hear(s.day)
				check(s.day.cash==cash and s.day.log.size()==log_size and t.current().budget==g.budget,"repeat does not commit twice")
				check(t.dismiss(s.day)=="","dismiss")
		check(s.day.shop=="closed" and s.market.orders.values().all(func(o):return o.due>date),"all commitments resolved")
		s.flow.close(s)
		check(s.flow.ack(s) and not s.flow.ack(s),"one report")
		var cash:int=s.day.cash
		s.body.consume(100,1500)
		check(s.close_day()=="" and s.day.cash==cash and s.market.rent==0,"no trial rent")
		if date%5==0: s=reload_state(s)
	check(invites.size()==3,"all three optional requests")
	check(returning.size()==4 and returning.values().all(func(n):return n==1),"named contacts return only once")
	check(orders_seen.size()>=30,"varied late contracts")
	check(topics.has("water"),"water interruption dialogue")
	print("132 mornings, ",orders_seen.size()," different late order specifications, ",returning.size()," named follow-ups")
	return true

func callbacks() -> bool:
	for kept in [true,false]:
		var s=state(17)
		var t=s.trade
		t.order_result({"id":"coffee","total":360,"deposit":100},kept,17)
		s=reload_state(s)
		t=s.trade
		s.day.day=18
		t.generate(s.day,75,s.market.flags)
		var candidate:Dictionary=t.queue.filter(func(g):return g.has("followup")).front()
		check(("煮上了" in candidate.line)==kept and ("只喝了开水" in candidate.line)!=kept,"story follows actual delivery")
		t.queue=[candidate]
		t.open(s.day)
		var skipped=reload_state(s)
		check(skipped.trade.early_close(skipped.day)=="" and skipped.trade.callbacks.has("coffee"),"unserved callback survives early close")
		t.start_service()
		check(t.early_close(s.day)=="" and t.callbacks.is_empty(),"served callback consumed on early close")
	return true

func missed_visits() -> bool:
	var s=state(17)
	var t=s.trade
	t.queue=[t._vendor(17,s.draw_seed)]
	t.open(s.day)
	check(t.early_close(s.day)=="" and not t.memories.has("vendor") and t.served==0,"no vendor visit from closing the door")
	s=state(17)
	t=s.trade
	t.memories.tailor={"date":16,"visits":1,"last":"sold","kind":"cloth"}
	var previous:Dictionary=t.memories.duplicate(true)
	t.queue=[WalkIns._inquiry(s,WalkIns.INQUIRIES[0],false)]
	t.open(s.day)
	var clone=reload_state(s)
	var lines:int=s.day.log.size()
	check(t.dismiss(s.day)=="" and t.served==0 and t.requested.is_empty(),"unplayed inquiry is not a sale opportunity")
	check(s.day.log.size()==lines and t.memories==previous and not t.clues.has("last_inquiry"),"unplayed inquiry preserves last sale and journal")
	t=clone.trade
	t.start_service()
	t.greet(clone)
	t.dismiss(clone.day)
	check(t.memories.tailor.get("wanted")=="cloth" and not t.memories.tailor.asked,"greeting records the request without the hint")
	check("说好了" not in WalkIns._inquiry(clone,WalkIns.INQUIRIES[0],true).line,"no unspoken price agreement")
	return true

func neighbour_visits() -> bool:
	var s=state(11)
	var id:String=s.inv.add("cup","shelf",68,"柜台")
	var first:Dictionary=WalkIns._introduction(s,[s.inv.items[id]],{})
	check(first.intro_job=="foley" and "开张那天" not in first.line,"a late first visit does not invent opening-day contact")
	s.trade.clues["met:foley"]=8
	s.trade.clues["asked:foley"]=9
	var mother:Dictionary=WalkIns._introduction(s,[s.inv.items[id]],{})
	check(mother.intro_job=="parcel" and mother.id!="clerk" and Cast.face_for(mother)=="family","mother has her own identity and portrait")
	s.trade.queue=[mother]
	s.trade.open(s.day)
	s=reload_state(s)
	var t=s.trade
	check(t.current().id==mother.id and Cast.face_for(t.current())=="family","mother keeps her portrait after reload")
	t.start_service()
	t.greet(s)
	check(t.sell_group(s,[id])=="" and t.clues.get("bought:parcel")==11,"mother takes her own purchase home")
	check(s.flow.counter_book.familiar("clerk","cup")==0 and s.flow.counter_book.familiar("family","cup")==0,"no courier or other regular gets credit")
	check(s.neighbours._next_job(s)=="","first sale does not trigger a same-day favour")
	s.day.day+=1
	s.day.shop="fresh"
	s.day.hour=7
	s.inv.add("cup","shelf",68,"柜台")
	t.generate(s.day,75,s.market.flags)
	t.queue=[WalkIns._buyer(s,"tailor","cloth"),WalkIns._buyer(s,"clerk","screw")]
	s.neighbours._visits(s)
	var visits:Array=t.queue.filter(func(g):return g.get("keepsake")=="parcel")
	if visits.size()!=1: return false
	t.queue=visits
	t.open(s.day)
	s=reload_state(s)
	t=s.trade
	check(t.current().id==mother.id and Cast.face_for(t.current())=="family" and "上回在你这儿买的" in t.current().line,"parcel request follows actual purchase")
	t.start_service()
	t.greet(s)
	check(not s.neighbours.can_accept(s,"parcel"),"first line is not a complete parcel request")
	t.hear(s.day)
	check(s.neighbours.accept(s,"parcel") and not s.neighbours.accept(s,"parcel"),"hear the terms before accepting once")
	return true

func booking() -> bool:
	var s=state(12)
	var t=s.trade
	var guest:Dictionary=t._regular("engineer",RandomNumberGenerator.new(),false)
	check(s.market.offer_booking(s,guest).is_empty(),"first-time visitors don't book")
	t.memories.engineer={"date":11,"visits":1,"last":"sold","kind":"cell"}
	t.queue=[guest]
	t.open(s.day)
	t.start_service()
	var before:Dictionary=t.current()
	t.hear(s.day)
	check(s.market.accept_booking(s,before)!="","stale booking view")
	check(s.market.accept_booking(s,t.current())=="","new booking")
	t.dismiss(s.day)
	var order:Dictionary=s.market.orders.values().front()
	s.day.day=order.due
	s.day.shop="fresh"
	s.day.hour=7
	t.generate(s.day,75,s.market.flags,s.market.orders)
	t.queue=[t._pickup(order)]
	t.open(s.day)
	t.start_service()
	check(s.market.submit(s,order.id,{},true)=="","decline request")
	t._remember(guest,s.day.day)
	check(t.memories.engineer.get("order_result")=="broken","already scheduled visit cannot erase pickup result")
	s=reload_state(s)
	for d in range(15,24):
		s.day.day=d
		s.trade.generate(s.day,75,s.market.flags)
		for g in s.trade.queue:
			if g.id!="engineer": continue
			check("白跑" in g.line and s.market.offer_booking(s,g).is_empty(),"no new deposit immediately after breach")
			return true
	return false

func profile() -> bool:
	var s=state(16)
	var t=s.trade
	var g:Dictionary=t._ordinary(t._guests().buyers[0],RandomNumberGenerator.new(),16,false)
	var thirsty:=g.duplicate(true)
	thirsty.kind="water"
	thirsty.water_min=60
	Dialogue.prepare(thirsty,{},16,{},t._catalog())
	check(thirsty.get("topic","")!="water","no pipe failure without news")
	Dialogue.prepare(thirsty,{},16,{"water":1},t._catalog())
	check(thirsty.get("topic","")=="water","water request matches local news")
	g.kind="wood"
	Dialogue.prepare(g,{},16,s.market.flags.city_events,t._catalog())
	check(g.topic=="strike" and g.budget==350,"dockworker question")
	t.queue=[g]
	t.open(s.day)
	t.start_service()
	check(not t.clues.has("strike"),"not learned just by seeing the visitor")
	t.hear(s.day)
	check(t.clues.has("strike"),"heard the strike news")
	var apple:String=s.inv.add("apple","bag",80,"街坊")
	var expired:String=s.inv.add("bread","shelf",80,"街坊")
	s.inv.items[expired].age=t.Food.LIFE
	check(t.unit_offer(s.inv,apple)>0 and t.unit_offer(s.inv,expired)==0,"only edible food")
	t.dismiss(s.day)
	g=t._regular("broker",RandomNumberGenerator.new(),false)
	Dialogue.prepare(g,{"visits":1,"last":"sold"},16,{},t._catalog())
	check("卖" in g.offer_label and "卖" in g.line,"bargain is a dialogue choice")
	return true

func partners() -> bool:
	var s=state(42)
	# 酒吧的第四批另收两瓶烈酒，先备好可以当面交付的整瓶。
	for i in 2: check(s.inv.add("spirits","bag",72,"会所酒柜")!="","bar stock")
	for key in s.market.PARTNERS:
		s.market.introduce(s,key,"上次成交")
		s.market.partners[key].next=42
		s.market.partners[key].count=3
		var offer:Dictionary=s.market.partner_offer(s,key)
		check(offer.lines.size()==2 and Lines.valid(s.inv,offer) and offer.lines[0].kind!=offer.lines[1].kind,"expanded partner order "+key)
		check(s.market.execute(s,"accept:"+offer.id)=="","partner accepted")
	s=reload_state(s)
	check(s.market.orders.size()==7,"partner terms survive reload")
	return true

func identity() -> bool:
	var s=state(18)
	var t=s.trade
	var a:Dictionary=t._regular("engineer",RandomNumberGenerator.new(),false)
	var b:Dictionary=t._regular("john",RandomNumberGenerator.new(),false)
	s.flow.flags.bought_glasses=true
	var id:String=s.inv.field.originals.shades.id
	t.queue=[a,b,t._tao({}),t._vendor(18,63)]
	t.open(s.day)
	t.start_service()
	check(s.inv.unequip("饰品一")=="" and not s.wearing_glasses(),"remove original before the greeting")
	t.greet(s)
	check(not t.clues.has("recognized"),"owning the glasses is not wearing them")
	t.dismiss(s.day)
	s.inv.equip(id)
	t.start_service()
	t.greet(s)
	var line:String=t.current().line
	t.greet(s)
	check("眼镜" in line and t.current().line==line,"recognition once")
	t.dismiss(s.day)
	t.start_service()
	t.memories.tao={"visits":1,"last":"skipped","date":14}
	t.hear(s.day)
	check(not t.clues.has("lid"),"no lid story before reading")
	s.market.flags.lid=true
	t.hear(s.day,s.lid_read())
	check(t.current().get("lid_story",false),"can ask Tao about the lid after an earlier visit")
	check(t.reply_to_tao("night") and not t.reply_to_tao("open"),"one reply on the visit")
	s=reload_state(s)
	t=s.trade
	check(t.current().get("lid_story",false) and t.clues.get("lid")==18,"lid explanation retained on reload")
	check(t.current().answer=="night" and not t.reply_to_tao("open"),"reply still final after reload")
	t.dismiss(s.day)
	t.start_service()
	t.hear(s.day)
	check(t.clues.has("number") and not s.flow.flags.has("port") and "573-0914" in t.current().more,"number heard, no registration")
	var bad:Dictionary=s.dump()
	bad.trade.memories.tao.visits=-1
	check(not Session.new().restore(bad),"reject invalid visit history")
	return true

func calendar() -> bool:
	var s=state(16)
	var day_draw:Array=s.trade.queue.duplicate(true)
	check(s.market.execute(s,"accept:coffee")=="" and s.trade.queue==day_draw,"D16 signing cannot replace any guest")
	s=state(30)
	var t=s.trade
	var g:Dictionary=t._ordinary(t.Cast.person("dealer"),RandomNumberGenerator.new(),30,false)
	t.queue=[g]
	t._price_visits(62,30,7,{})
	t.open(s.day)
	t.start_service()
	var price:int=t.current().budget
	check(t.current().name=="？？？","anonymous buyer")
	t.hear(s.day)
	check(t.current().name=="旧货买家" and t.current().budget==price,"reveal preserves quote")
	t.dismiss(s.day)
	s.flow.close(s)
	check(s.market.execute(s,"accept:"+s.market.offer(s).id)!="","no order while the report is pending")
	s.flow.ack(s)
	s.market.debt=60
	s.market.refunds.coffee=60
	s.day.cash=40
	s.body.consume(100,1500)
	check(s.close_day()=="" and s.market.debt==20 and s.market.refunds.coffee==20 and s.day.cash==0,"partial refund, no additional rent")
	return true

func ui() -> bool:
	var game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	game.panel.instant=true
	var s=game.s
	s.flow.stage="trading"
	s.flow.rank=6
	s.market.flags.shop_rank=6
	s.day.day=25
	s.market.morning(s)
	s.trade.generate(s.day,111,s.market.flags)
	for large in [false,true]:
		game.panel.large_type=large
		game.show_page("market","offer")
		for item in game.panel.card.get_children():
			if item is Label or item is Button:
				check(item.get_rect().end.y<=game.panel.card.size.y+1 and item.get_rect().end.x<=game.panel.card.size.x+1,"contract bounds")
		game.show_page("journal")
		var book=game.panel.card.get_children().filter(func(node):return node is Journal).front()
		check(not book.records.any(func(row):return row.title in ["丢失的墨镜","黑雨衣","阿莫斯"]),"unknown clues hidden")
		s.flow.flags.lost=true
		s.flow.flags.reply=1
		s.trade.rain_reply=0
		s.trade.worker_heard=true
		var before:Dictionary=s.dump()
		game.show_page("journal")
		book=game.panel.card.get_children().filter(func(node):return node is Journal).front()
		var groups:={}
		for record in book.records: groups[record.group]=true
		check(groups.size()==4 and s.dump()==before,"grouped read-only journal")
		s.flow.flags.erase("lost")
		s.flow.flags.erase("reply")
		s.trade.rain_reply=-1
		s.trade.worker_heard=false
	game.queue_free()
	await process_frame
	return true
