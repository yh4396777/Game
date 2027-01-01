extends "res://tests/trail_access.gd"
const Sort=preload("res://shop/sorting.gd")
const Goods=preload("res://shop/landed_goods.gd")
const Gear=preload("res://pack/field_gear.gd")

func _paper() -> void:
	for child in g.panel.card.get_children():
		if child is Label and child.has_meta("reading_area"):
			var area:Rect2=child.get_meta("reading_area")
			check(child.size.x<=area.size.x+1 and child.get_minimum_size().y<=area.size.y+1 and child.get_rect().end.x<1544,"分料文字范围 "+child.text)

func _matrix():
	check(Sort.WORK.size()==Goods.CORE.size() and Sort.WORK.has_all(Goods.CORE),"分料覆盖所有核心料")
	for kind in Goods.CORE:
		var s:=Session.new()
		s.new_game(73)
		s.flow.stage="trading"
		s.flow.rank=2
		s.inv.opening_kit=false
		s.day.temperature=8
		s.body.stamina=42.
		var id:String=s.inv.add(kind,"bag",72,"捡回的料")
		check(id!="","可持有 "+kind)
		if id=="": continue
		check(not Sort.quote(s,id,"sell"),"店货不冒充夜探料")
		s.inv.items[id].landed_from="trail_box_laundry"
		if kind=="dynamo":
			s.inv.items[id].landed_from=Goods.SLUICE
			s.inv.items[id].origin=Goods.SOURCE
		s.inv.items[id].marked=true
		for use in Sort.USES:
			var p:=Sort.quote(s,id,use)
			check(p and p.error!="" and Sort.commit(s,p)!="" and s.inv.items.has(id),"已留用 "+kind+use)
		s.inv.items[id].erase("marked")
		for part in Sort.WORK[kind][1]:
			check(s.inv.add(part,"bag",64,"余料")!="","配料 "+part)
		var before:Dictionary=s.inv.dump().duplicate(true)
		var cash:int=s.day.cash
		var quotes:=[]
		for use in Sort.USES: quotes.append(Sort.quote(s,id,use))
		for plan in quotes:
			check(plan and plan.error=="","报价 "+kind+" "+str(plan.get("error")))
			if not plan or plan.error!="": continue
			var why:=Sort.commit(s,plan)
			check(why=="" and not s.inv.items.has(id),kind+" "+plan.use+" "+why)
			for old in quotes: check(Sort.commit(s,old)!="","一物一用 "+kind)
			match plan.use:
				"pack":
					check(s.inv.count_kind(plan.product)==1 and plan.parts.all(func(it):return not s.inv.items.has(it.id)),"耗用实物 "+kind)
				"sell":
					check(s.day.cash==cash+plan.coins,"收款一次 "+kind)
				"upkeep":
					check(s.power.energy==1 if plan.power else (s.day.temperature==10 and s.body.stamina==50.),"维修一次 "+kind)
			check(s.inv.restore(before.duplicate(true)),"还原样本 "+kind)
		var stale:=Sort.quote(s,id,"sell")
		s.inv.items[id].q-=1
		check(Sort.commit(s,stale)!="" and s.inv.items.has(id),"复核过期 "+kind)

func _trip() -> void:
	start(8)
	var s=g.s
	place("berth",1160,Sections.sections.berth.box)
	var rope:Array=s.inv.list_at(Goods.BERTH)
	check(rope.size()==1 and rope[0].kind=="cord","引船桩有独立的原绳")
	if not rope: return
	var uid:String=rope[0].id
	s.inv.items[uid].q=80
	check(s.inv.move(uid,"bag")=="" and not Goods.stock(s),"在途不能分料")
	var abandoned:=Session.new()
	check(abandoned.restore(JSON.parse_string(JSON.stringify(s.dump()))),"途中续玩 "+abandoned.restore_issue)
	if abandoned.away():
		abandoned.finish(false)
		check(abandoned.inv.items[uid].q==80 and not abandoned.inv.items[uid].has("landed_from"),"失败不扣品相")
	s.finish(true)
	check(s.inv.items[uid].q==72 and Goods.special_cord(s.inv.items[uid]),"结算后保留来路，品相只折一次")
	check(not Sort.quote(s,uid,"sell") and Goods.land(s)==0,"当夜不能变卖或重复结算")
	check(s.close_day()=="","次日手作")
	var again:=Session.new()
	check(again.restore(JSON.parse_string(JSON.stringify(s.dump()))) and Goods.special_cord(again.inv.items[uid]),"原料续玩 "+again.restore_issue)
	check(Sort.quote(s,uid,"pack").get("error","")!="","没有布贴不能缝")
	var patch:String=s.inv.add("patch","bag",68,"余料")
	s.day.temperature=8
	s.body.stamina=75.
	g._sync(true)
	g.show_page("desk","rack")
	press("desk/sort")
	await shot("sorting")
	var addr:="sort:0:"+uid
	press("desk/"+addr+":pack")
	await shot("braid-review")
	check(button("desk/"+addr)!=null and button("desk/"+addr).has_focus(),"复核时默认回到原件")
	key(KEY_ENTER)
	check(g.panel.page=="desk" and g.panel.arg==addr and s.inv.items.has(uid),"返回仍是同一件料")
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	g.show_page("desk",addr)
	await shot("sorting-large")
	_paper()
	press("desk/"+addr+":pack")
	await shot("braid-large")
	_paper()
	var cmd:="desk_do/sort:"+uid+":pack"
	press(cmd)
	g.command(cmd)
	var made:Array=s.inv.owned().filter(func(it):return it.get("braided",false))
	check(made.size()==1 and not s.inv.items.has(uid) and not s.inv.items.has(patch),"连按只做一副手套")
	if made.size()!=1: return
	var id:String=made[0].id
	check(made[0].q==70 and "锚链" in Gear.detail(made[0]),"成品效果与复核一致")
	check(again.restore(JSON.parse_string(JSON.stringify(s.dump()))) and again.inv.items[id].braided,"手套续玩 "+again.restore_issue)
	var damaged:Dictionary=s.inv.dump().duplicate(true)
	damaged.items[id].erase("braided")
	check(not Sort.Inventory.new().restore(damaged),"系缆手套缺失标记拒读")
	g.panel.clear()
	g._apply_access({"large":false,"ink":false,"quiet_motion":true})
	s.day.shop="closed"
	s.day.hour=18
	s.flow.acknowledged=s.day.day
	s.level=1
	s.feet=Vector2(305,615)
	check(s.enter("trail")=="","再出发")
	var t=s.harbor.trail
	place("pump",1290,Sections.floor_at("pump",t.gates("pump").trail_chain))
	var gate:Dictionary=t.gates().trail_chain
	check(not t.Routes.available(s,gate) and t.cross("trail_chain",s)<0,"没戴手套，背包里的不算")
	var regular:String=s.inv.add("gloves","bag",70,"普通")
	check(s.inv.equip(regular)=="" and not t.Routes.available(s,gate),"普通手套抓不住")
	check(s.inv.equip(id)=="" and t.Routes.available(s,gate),"戴上专用手套")
	g._sync(true)
	settle()
	var n:=Gear.left(s.inv.items[id])
	check(s.harbor.cross(s,"trail_chain")=="" and t.at=="pump","不能越过复核")
	key(KEY_E)
	await shot("anchor")
	check(g.grip.focus_id=="trail_chain" and not g.panel.visible and "系缆手套" in g.grip.accessibility_name and "耐久" in g.grip.accessibility_name,"摸到锚链才见手套磨损 "+g.grip.accessibility_name)
	key(KEY_ESCAPE)
	check(t.at=="pump" and Gear.left(s.inv.items[id])==n,"取消不扣")
	gate_key(true)
	settle(26)
	check(g.grip.held=="trail_chain" and g.grip.progress>0. and t.at=="pump" and Gear.left(s.inv.items[id])==n,"握到半程不扣")
	await shot("anchor-grab")
	g._background(true)
	gate_key(false)
	g.command("chain_cross")
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	check(t.at=="pump" and Gear.left(s.inv.items[id])==n and not g.grip.held,"失焦撤手")
	gate_key(true)
	settle(43)
	gate_key(false)
	g.command("chain_cross")
	check(t.at=="chain" and Gear.left(s.inv.items[id])==n-1 and not t.opened.has("anchor"),"只磨一次，不代开门闩")
	await shot("anchor-arrive")
	check(again.restore(JSON.parse_string(JSON.stringify(s.dump()))) and Gear.left(again.inv.items[id])==n-1,"攀过后续玩 "+again.restore_issue)

func _full() -> void:
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.temperature=7
	s.body.stamina=62.
	var ids:=[]
	for material in ["lens","wire","cell","tin","filter","screw"]:
		var id:String=s.inv.add(material,"bag",70,"旧货栈")
		check(id!="","多料 "+material)
		if id=="": return
		ids.append(id)
		s.inv.items[id].landed_from="trail_box_laundry"
	g._apply_access({"large":true,"ink":true,"quiet_motion":true})
	g._sync(true)
	g.show_page("desk","sort")
	await shot("many-large")
	_paper()
	press("desk/sort:1")
	press("desk/sort:0")
	press("desk/sort:0:"+ids[0]+":pack")
	await shot("four-parts")
	_paper()
	key(KEY_ESCAPE)
	press("desk/sort:0:"+ids[1])
	press("desk/sort:0:"+ids[1]+":upkeep")
	var energy:int=s.power.energy
	var current:String="desk_do/sort:"+ids[1]+":upkeep"
	s.inv.items[ids[1]].marked=true
	g.command(current)
	check(s.power.energy==energy and s.inv.items.has(ids[1]),"点选后再留用，旧报价被拒")
	s.inv.items[ids[1]].erase("marked")
	g.show_page("desk","sort:0:"+ids[1])
	press("desk/sort:0:"+ids[1]+":upkeep")
	press(current)
	g.command(current)
	check(s.power.energy==energy+1 and not s.inv.items.has(ids[1]),"一次修复一次储能")
	var coins:int=s.day.cash
	press("desk/sort:0:"+ids[0]+":sell")
	var accept:String="desk_do/sort:"+ids[0]+":sell"
	var offer:=Sort.quote(s,ids[0],"sell")
	if button(accept):
		button(accept).grab_focus()
		key(KEY_ENTER)
	g.command(accept)
	check(not s.inv.items.has(ids[0]) and s.day.cash==coins+offer.coins,"键盘交货，防重复入账")
	g.panel.clear()

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	_matrix()
	await _trip()
	await _full()
	g.queue_free()
	await create_timer(.2).timeout
	print("Sorting ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<570))
