extends "res://tests/yard_walk.gd"
## 同一批铺货，从街面排水、自我介绍、交谷物，到隔夜领货、吃一只，另一只带回铺子。
const Folk=preload("res://raid/road_folk.gd")
const Goods=preload("res://pack/consumables.gd")

func depart() -> void:
	var s=g.s
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="","从铺门出发")
	var t=s.harbor.trail
	t.arrive("pump")
	Roads.enter(s,0,true)
	t.road.index=Roads.JUNCTION
	s.level=Decks.street(s)
	s.feet=Vector2(Roads.PORTALS[1],765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle()
	key(KEY_E)
	settle()
	check(t.road.index==Roads.spur(0,true) and Roads.name_of(t.road)=="红砖渠","从卸盐路东门进红砖渠")

func face_baker() -> void:
	var s=g.s
	s.harbor.trail.road.index=Roads.spur(0,true)
	s.level=Decks.street(s)
	s.feet=Vector2(Folk.PEOPLE[0].x-Folk.GAP,765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle()

func protected_grain(uid:String) -> void:
	var s=g.s
	var b=s.harbor.trail.baker
	var it:Dictionary=s.inv.items[uid]
	for tag in ["personal","marked","lock","order","order_tags"]:
		it[tag]=["a"] if tag=="order_tags" else ("a" if tag=="order" else true)
		check(b.quote(s).is_empty(),"留货 "+tag)
		it.erase(tag)
	s.inv.held=uid
	check(b.quote(s).is_empty(),"手中物")
	s.inv.held=""
	s.market.orders.test={"name":"街坊","kind":"grain","min_q":1,"qty":1,"due":s.day.day+1}
	check(b.quote(s).is_empty(),"没盖戳的订单最后一份")
	s.market.orders.erase("test")
	var fresh:String=s.inv.add("grain","tools",30,"街面")
	check(fresh!="" and s.inv.move(fresh,"bag")=="","夜里刚找到的谷物")
	it.personal=true
	check(b.quote(s).is_empty(),"未带回铺里的粮食")
	key(KEY_E)
	check(g.panel.page=="baker" and not button("baker/give"),"只有自留和拾得的谷物时不能交割")
	await shot("baker-busy")
	key(KEY_ESCAPE)
	it.erase("personal")
	s.inv.remove(fresh)
	var stocked:Dictionary=s.inv.dump()
	s.inv.remove(uid)
	key(KEY_E)
	check(g.panel.page=="baker" and not button("baker/give") and not b.batch,"空手只听换法，不欠谷物")
	await shot("baker-empty")
	key(KEY_ESCAPE)
	check(s.inv.restore(stocked),"还原原件")

func saved_batch(uid:String) -> void:
	var s=g.s
	restore_probe("谷物已交")
	var data:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var t:Dictionary=data.harbor.trail
	var paid:Dictionary=t.baker.batch
	check(paid.id==uid,"记住交出原件")
	for bad in [{"day":s.day.day+1},{"day":0},{"q":101},{"q":1.5},{"cost":-1},{"id":"P99999"},{"id":s.inv.items.keys()[0]}]:
		t.baker.batch=paid.merged(bad,true)
		check(not Session.new().restore(data),"拒绝捏造的面包欠账 "+str(bad))
	t.baker.batch=paid
	t.baker.known=false
	check(not Session.new().restore(data),"没听过报价却有欠账")
	t.baker.known=true
	t.yards.sluice=1
	check(not Session.new().restore(data),"尚未排水却有欠账")
	t.yards.sluice=2
	t.erase("baker")
	check(not Session.new().restore(data),"缺失街坊记录不补发")

func offer(uid:String) -> void:
	var s=g.s
	var t=s.harbor.trail
	var b=t.baker
	face_baker()
	key(KEY_E)
	check("面粉" in g.notice.text and not g.panel.visible and not b.introduce(s),"排水前只听险情")
	await shot("baker-flood")
	var site:Dictionary=Yards.SITES.sluice
	for i in site.work.size():
		move_to(site,site.work[i],0)
		key(KEY_E)
		settle(55)
		check(t.yards.get("sluice",0)==i+1,"亲手排水")
	face_baker()
	key(KEY_E)
	settle()
	check(g.panel.page=="baker" and button("baker/ask") and not button("baker/give"),"先听面包师说话")
	await shot("baker-meeting")
	key(KEY_ESCAPE)
	g.command("baker/ask")
	check(not b.known and b.quote(s).is_empty(),"未自我介绍不做约定")
	check(not s.day.log.any(func(line):return "两只面包" in line),"未听到的买卖不进日志")
	g._apply_access({"large":true,"ink":false,"quiet_motion":true})
	s.trade.memories.baker={"last":"skipped","visits":1,"date":s.day.day}
	key(KEY_E)
	check(button("baker/ask") and "西巷" in button("baker/ask").accessibility_name,"没招呼过的客人不能认出老雷")
	key(KEY_ESCAPE)
	s.trade.memories.baker={"last":"sold","visits":1,"date":s.day.day}
	key(KEY_E)
	check(button("baker/ask") and "烤" in button("baker/ask").accessibility_name,"来铺里买过东西的街坊认得老雷")
	await shot("baker-familiar")
	key(KEY_ESCAPE)
	s.trade.memories.erase("baker")
	g._apply_access({"large":false,"ink":false,"quiet_motion":true})
	click(g.world.stage.to_global(g.world._objects.road_folk.get_center()))
	settle()
	press("baker/ask")
	check(b.known and button("baker/give") and button("back").has_focus(),"听完才有选项，默认不扣货")
	check("两只面包" in s.day.log.back(),"面包师说完才记下换法")
	await shot("baker-offer")
	key(KEY_ESCAPE)
	g.command("baker/give")
	check(not b.batch and s.inv.items.has(uid),"拒绝后旧按钮失效")
	await protected_grain(uid)
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	key(KEY_E)
	var line:String=g.panel._flow._body.text.replace("\n","")
	check(not g.panel._flow.reading and "一份谷物" in line and "明晚" in line and "两只" in line and "退不了" in line and button("baker/give").is_visible_in_tree(),"大字也在交割前同屏读全数量、领取日和不可退")
	await shot("baker-offer-large")
	var here:Vector2=s.feet
	s.feet.x-=90
	g.command("baker/give")
	check(not b.batch and s.inv.items.has(uid),"走开不能隔空交粮")
	s.feet=here
	g._background(true)
	g.command("baker/give")
	check(not b.batch and s.inv.items.has(uid),"失焦不扣货")
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	if not g.panel.visible: key(KEY_E)
	s.inv.items[uid].personal=true
	g.command("baker/give")
	check(not b.batch and s.inv.items.has(uid),"交割前重核原件")
	await shot("baker-stale")
	s.inv.items[uid].erase("personal")
	if g.panel.visible: key(KEY_ESCAPE)
	key(KEY_E)
	key(KEY_2)
	g.command("baker/give")
	check(b.batch.get("id")==uid and not s.inv.items.has(uid),"一次确认只交一份")
	await shot("baker-paid")
	key(KEY_E)
	check(g.panel.page=="baker" and not button("baker/take") and not button("baker/give"),"同晚不重复交货或取货")
	await shot("baker-wait")
	key(KEY_ESCAPE)

func collect() -> void:
	var s=g.s
	var b=s.harbor.trail.baker
	var next:String=s.inv.add("grain","bag",85,"铺货")
	var cups:=[]
	while s.inv.occupied("bag").size()<s.inv.capacity("bag")-2:
		var id:String=s.inv.add("cup","bag",50,"铺货")
		if id=="": break
		cups.append(id)
	depart()
	face_baker()
	key(KEY_E)
	settle()
	await shot("baker-ready")
	check(button("baker/take") and "两只" in button("baker/take").accessibility_name and "撤回" not in button("baker/take").accessibility_name,"当面答话不夹杂撤回规则")
	check(not button("baker/give"),"有余粮也须领完这批才能再交")
	var before:Dictionary=s.inv.dump()
	check(s.inv.room_for("bread","bag")=="","包里尚能放一只面包")
	press("baker/take")
	check("装不下" in g.notice.text and s.inv.dump()==before and b.batch,"第二只放不下时整批留在原处")
	await shot("baker-full")
	for id in cups: s.inv.remove(id)
	key(KEY_E)
	key(KEY_ESCAPE)
	g.command("baker/take")
	check(b.batch and not s.inv.list_at("bag").any(func(it):return it.kind=="bread"),"离开不代领")
	key(KEY_E)
	press("baker/take")
	g.command("baker/take")
	var bread:Array=s.inv.list_at("bag").filter(func(it):return it.kind=="bread")
	check(bread.size()==2 and not b.batch,"亲手取两只，重复输入不增发")
	await shot("baker-collected")
	if bread.size()!=2: return
	check(bread[0].cost+bread[1].cost==17 and bread.all(func(it): return it.q==71 and s.inv.field.protected.has(it.id)),"成本、品质与所有权随实物")
	check(s.inv.items.has(next) and b.quote(s).get("grain",{}).get("id")==next,"领完以后能另谈下一批，不自动续做")
	restore_probe("已经兑付")
	var old_food:float=s.body.food
	check(Goods.eat(s.inv,s.body,bread[0])=="" and s.body.food==old_food+35,"路上吃一只面包")
	s.finish(false)
	check(not s.inv.items.has(bread[0].id) and s.inv.items.has(bread[1].id),"撤回后只剩另一只")
	check(Session.new().restore(JSON.parse_string(JSON.stringify(s.dump()))),"回店后可续玩")
	check(s.close_day()=="" and s.inv.items[bread[1].id].age>0 and s.inv.sellable(s.inv.items[bread[1].id]),"次日按铺货计鲜度、可以卖")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	await process_frame
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.inv.opening_kit=false
	s.day.day=8
	var uid:String=s.inv.add("grain","bag",71,"铺货")
	s.inv.items[uid].cost=17
	depart()
	await offer(uid)
	var b=s.harbor.trail.baker
	if b.batch:
		saved_batch(uid)
		s.finish(false)
		check(not s.inv.items.has(uid) and b.batch,"撤回不退谷物")
		check(s.close_day()=="" and b.batch and s.day.day==9,"歇一晚保留欠账")
		check(s.restore(JSON.parse_string(JSON.stringify(s.dump()))),"隔天早晨读档后再去领货")
		await collect()
	g.queue_free()
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	print("Baker ",checks,", ",failed," failed")
	quit(int(failed>0 or checks<77))
