extends "res://tests/signal_post.gd"
## 一趟从天车的按钮开始，行动到取货、换层、进街、候车及结账。沿用原件到第二天的试车。
const Catalog=preload("res://shop/facility_catalog.gd")
const Shift=preload("res://raid/gantry_shift.gd")
const UNIT:="unit_1"
const STEP:=1./30.
var effort:Dictionary

func parts(needs:Dictionary)->Array:
	var pieces:=[]
	for kind in needs:
		for n in needs[kind]:
			var id:String=g.s.inv.add(kind,"bag",65,"西巷备料")
			check(id!="","已有备料 "+kind)
			g.s.inv.items[id].cost=5
			pieces.append(id)
	return pieces

func working_store()->void:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.flow.flags={"mobile":true,"bag":true,"read_tip":true,"sale_days":4,"last_sale":6,"till":true,"shelf":true}
	s.market.flags.shop_rank=3
	s.inv.opening_kit=false
	s.day.day=7
	s.day.cash=260
	s.day.shop="closed"
	s.flow.acknowledged=7
	s.level=1
	for seed_id in range(21,120):
		if Bottom.posted(seed_id,7,"crane"):
			s.draw_seed=seed_id
			break
	s.feet=Vector2(1164,615)
	var f=s.facilities
	check(f.buy(s,"reclaim")=="" and s.day.cash==50,"买下分拣台图纸")
	check(f.place(s,"reclaim",parts(Catalog.PLANS.reclaim[3]),1164,1,1,false)=="","摆下分拣台")
	if not f.units.has(UNIT): return
	s.day.hour=18
	s.feet=Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="" and not Shift.received(s),"夜班还没买过东西")
	g._sync(true)
	g.world.markers=false
	g.panel.show_keys=false
	for obj in ACTIONS.crane: investigate(obj)
	place("crane",665,1)
	check(s.harbor.trail.stories.interact(s,"story_shift_bell")!="","已试过警铃")
	g.world.refresh()
	g.notice.hide()

func first_find(id:String,ring:bool,wait_time:float,greedy:bool,dt:=STEP,think:=.32,slip_gap:=0.)->String:
	var slipped:=false
	var s=g.s
	var t=s.harbor.trail
	var ref:Dictionary=Post.CALLS[id]
	check(Post.ready(s,ref.key),"站在可操作处")
	if ring: key(KEY_E)
	var began:float=s.run.elapsed_trip
	var action:="wait"
	var first:=""
	var before:int=s.run.health
	var need:int=Sections.sections[id].box
	var alert:=false
	var second:=false
	var react:=0.
	var took:=false
	for frame in ceili(19./dt):
		if not s.away(): break
		if action=="wait" and s.run.elapsed_trip-began>=wait_time:
			if s.level!=need:
				g.world.request("level_up")
				action="stairs"
			else: action="approach"
		if action=="stairs" and s.level==need and not g.world.stair: action="approach"
		if action=="approach":
			g.world.request(t.current().bin)
			action="opening"
		if action=="opening" and slip_gap>0. and not slipped and s.level==need and not g.panel.visible:
			var actor:Dictionary=s.run.patrols.front()
			if actor.x-s.feet.x<slip_gap:
				slipped=true
				key(KEY_SPACE)
				check(s.run.slip>0.,"站台迎面侧闪")
				action="slipping"
		if action=="slipping" and s.run.slip<=0.: action="approach"
		if action=="opening" and s.level==need:
			if not g.world.quiet and absf(s.feet.x-t.current().box)<66.: key(KEY_CTRL)
		if g.panel.page=="pack":
			var p=g.panel.pack
			var search=p.search
			p._process(dt)
			if search and search.latest!="" and search.latest!=first:
				react+=dt
				if react<think:
					g.step(dt)
					if s.run.last_alert: alert=true
					if s.run.health!=before: break
					continue
				react=0.
				if first=="":
					first=search.latest
					check(s.inv.items[first].loc==t.current().bin,"看见仍留在原处")
					p._center_on(first)
					key(KEY_F)
					took=s.inv.items[first].loc=="bag"
					check(took,"玩家亲手抢先收一件")
					if not greedy: break
				elif first!=search.latest:
					second=true
					p._center_on(search.latest)
					var more:String=search.latest
					key(KEY_F)
					check(s.inv.items[more].loc=="bag","多拿的第二件也要亲手收到包里")
					break
		g.step(dt)
		if s.run.last_alert: alert=true
		if s.run.health!=before or first!="" and g.panel.page!="pack": break
	if g.panel.visible: key(KEY_ESCAPE)
	if g.world.quiet: key(KEY_CTRL)
	var summary:="%s ring=%s wait=%.1f greedy=%s took=%s second=%s alert=%s hit=%d elapsed=%.2f"%[id,ring,wait_time,greedy,took,second,alert,before-s.run.health,s.run.elapsed_trip-began]
	effort={"alert":alert,"second":second,"took":took,"hit":before-s.run.health,"elapsed":s.run.elapsed_trip-began}
	print("Shift ",summary,"  fps=",roundi(1./dt),"  reaction=",think)
	return first

func get_home(first:String)->bool:
	var s=g.s
	var t=s.harbor.trail
	var food:Dictionary=s.inv.items[first]
	if food.loc!="bag": return false
	var original:Dictionary=food.duplicate(true)
	var partial:=Session.new()
	check(partial.restore(JSON.parse_string(JSON.stringify(s.dump()))),"带着同一件续玩")
	partial.run.breathe(partial.run.remaining)
	partial.finish(false)
	check(partial.inv.items[first].loc==original.home and not partial.flow.counter_book.arrivals.has(first),"耗尽撤回没有带出或加价")
	approach("level_drop")
	for i in 160:
		if s.level==1 and not g.world.stair: break
		g.step(STEP)
	check(s.level==1,"沿东侧落口回到街面")
	for i in 540:
		if t.road and t.road.index%Roads.SPAN==Roads.PLATFORM: break
		g.step(STEP,1)
	if not t.road or t.road.index%Roads.SPAN!=Roads.PLATFORM:
		check(false,"步行进旧货线到候车处 "+str([s.away(),t.at,s.feet,t.road,g.panel.page]))
		return false
	approach("road_stop")
	if g.panel.arg!="station":
		check(false,"走到站台")
		return false
	press("board_home")
	check(not s.away() and s.harbor.last_return.success,"上车回西巷")
	check(s.inv.items.has(first) and s.inv.items[first].get("landed_from")==original.home,"原编号带出")
	print("Goods ",first," ",original.kind," ",original.q," -> ",s.inv.items[first].q," via ",t.platform)
	return true

func second_shift(first:String)->void:
	var s=g.s
	var f=s.facilities
	var unit:Dictionary=f.units[UNIT]
	s.level=1
	s.feet=Vector2(f.approach(unit),615)
	g.panel.clear()
	g._sync(true)
	key(KEY_TAB)
	if g.panel.page=="pack":
		g.panel.pack._center_on(first)
		var entry:Dictionary=g.panel.pack._detail_plan(s.inv.items[first],true)
		var lines:="".join(entry.lines)
		check("分拣台" in lines and not "多收" in lines,"拿到实物后只认用途，没见客人不能报溢价")
		await shot("spring")
		key(KEY_ESCAPE)
	else: check(false,"带回家能当场检查发条")
	var offered:Dictionary=f.spring_offer(s,UNIT)
	check(offered.get("part",{}).get("id")==first,"未拿另一根发条冒充")
	if not offered: return
	check(f.fit_spring(s,UNIT,offered)=="" and not s.inv.items.has(first) and f.fit_spring(s,UNIT,offered)!="","改装不可倒领原件")
	var ids:=parts(Catalog.LINES.kits[0])
	check(f.start(s,UNIT,"kits",ids)=="" and f.output(UNIT).out.kit==3,"当夜投料，增产一包")
	check(f.claim(s,UNIT)!="","不能提前取货")
	s.body.consume(100,1500)
	check(s.close_day()=="" and s.day.day==8,"真实过夜")
	s.level=1
	s.feet=Vector2(f.approach(unit),615)
	check(f.claim(s,UNIT)=="" and f.claim(s,UNIT)!="","只领整批一次")
	var made:=[]
	for item in s.inv.list_at("bag"):
		if item.kind=="kit" and s.inv.move(item.id,"shelf")=="": made.append(item.id)
	check(made.size()==3,"三包主柜现货")
	s.prepare_counter()
	var before:int=s.day.cash
	check(s.trade.open(s.day,s.market.orders)=="","次日营业")
	s.market.opened(s)
	for n in s.trade.total:
		s.trade.start_service()
		s.trade.greet(s)
		var guest:Dictionary=s.trade.current()
		if guest.get("shift_limit",0)>=2 and guest.kind=="kit":
			check(s.trade.sell_group(s,made.slice(0,2))=="","两包交给检修班")
		elif guest.get("important",false):
			if guest.id=="rain": s.trade.answer_rain(s.day,0)
			s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	s.flow.close(s)
	g.show_page("report")
	var slip:=""
	for note in g.panel.card.get_children():
		if note is Label: slip+=note.text
	check(slip.count("天车道试车")==1,"付款后，小票留当晚试车地点")
	await shot("work-slip")
	g.command("ack")
	check(not s.flow.report and Shift.received(s),"检修班实收才有晚上的试车")
	check(s.inv.count_kind("kit")==1 and s.day.cash>=before+12,"留一包自用，凑单只记一次")
	print("Counter ",before," -> ",s.day.cash," crew=",s.flow.counter_book.crew_kits)
	if not Shift.received(s): return
	var after:=Session.new()
	check(after.restore(JSON.parse_string(JSON.stringify(s.dump()))) and Shift.received(after),"含改装和夜班的账单同版续玩")
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="","第二晚再出门")
	place("crane",840,2)
	check(Shift.present(s) and not Bottom.guarded(s,"trail_box_crane"),"天车送电，押货人已换班")
	var now:float=s.run.elapsed_trip
	settle(80)
	check(is_equal_approx(s.run.elapsed_trip-now,80./60.) and Shift.at_case(s,"trail_box_crane")>.9,"工作灯确实转过货架")
	await shot("next-shift")

func site_visit(name_id:String,seed_start:int)->void:
	start(7)
	var s=g.s
	var t=s.harbor.trail
	for seed_id in range(seed_start,seed_start+100):
		if Bottom.posted(seed_id,7,name_id):
			s.draw_seed=seed_id
			break
	g.world.markers=false
	g.panel.show_keys=false
	var id:String=Post.CALLS[name_id].key.trim_prefix("story_")
	var device:Dictionary=t.stories._book.objects[id]
	for step_id in ACTIONS[name_id]: investigate(step_id)
	place(name_id,device.x,device.level)
	settle(20)
	g.notice.hide()
	key(KEY_E)
	if g.panel.visible: key(KEY_ESCAPE)
	check(Post.ready(s,"story_"+id),"能借声")

func _other_posts()->void:
	# 同一件货，同一班人。只换动作或迈步时机，不改巡逻或物品。
	for test in [[false,0.],[true,0.],[false,93.]]:
		site_visit("tunnel",21)
		first_find("tunnel",test[0],0.,false,1./60.,.32,test[1])
		check(effort.alert and effort.hit and not effort.took,"只靠响声或单独闪过仍有看守")
	for rate in [20,60,120]:
		site_visit("tunnel",21)
		first_find("tunnel",true,0.,false,1./rate,.45,93.)
		check(effort.took and not effort.hit and not effort.alert,"听到回音，趁人走来再错身 %s"%rate)
	for ring in [true,false]:
		site_visit("roofbar",21)
		first_find("roofbar",ring,0.,false,1./60.)
		check(effort.took and effort.alert!=ring and not effort.hit,"酒吧拿得快，拉铃可以不惊动人")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	working_store()
	var first:=first_find("crane",true,0.,false)
	check(first!="" and g.s.run.health==3,"从呼铃到装包未受伤")
	if first!="" and get_home(first): await second_shift(first)
	working_store()
	first_find("crane",false,0.,false)
	check(effort.alert and effort.hit==1 and not effort.took,"不看人直接扑过去会被拦下")
	working_store()
	first_find("crane",true,0.,true)
	check(effort.second and effort.took and effort.hit==0,"及时赶到有机会再拿一件")
	working_store()
	first_find("crane",true,3.5,true)
	check(effort.took and not effort.second and effort.hit==1,"晚一步还能取走首件，等第二件就冒险")
	for rate in [20,60,120]:
		working_store()
		first_find("crane",true,0.,false,1./rate,.45)
		check(effort.took and not effort.hit,"不同帧长都给认出货和反应留出余地 %d"%rate)
	_other_posts()
	print("Night shift · ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0))
