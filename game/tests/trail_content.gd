extends SceneTree
## 独立验证步行图、门闩、读档与逐夜抽取。测试只在内存中构造数据。
const Trail = preload("res://raid/trail.gd")
const Content = preload("res://core/content.gd")
const Session = preload("res://core/session.gd")
const Sort = preload("res://shop/sorting.gd")
const Goods = preload("res://shop/landed_goods.gd")
var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	push_error(label)

func _walk(t, target: String) -> void:
	var route: Array = t.path_to(t.at, target)
	check(not route.is_empty() and route.front() == t.at and route.back() == target, "路线端点 " + target)
	for id in route.slice(1):
		var key: String = Trail.PREFIX + id
		var gate: Dictionary = t.gates()[key]
		check(gate.usable and t.cross(key) == gate.arrival and t.at == id, "沿路线实际过门 " + id)

func _graph() -> void:
	var t := Trail.new()
	check(t.SEGMENTS.size() >= 30 and t.ZONES.size() >= 6, "街区和地段规模")
	check(t.at == "shop" and t.seen.has("shop"), "铺门起点")
	check(t.gates().trail_laundry.axis == 1 and t.cross("trail_laundry") == t.LEFT + t.INSET, "走出东端")
	check(t.current().site == "apartment" and t.cross("trail_shop") == t.RIGHT - t.INSET, "西端折返")
	check(t.cross("trail_missing") == -1 and t.at == "shop", "无效出口不移动")
	check(t.path_to("shop","missing").is_empty() and t.path_to("missing","shop").is_empty(), "非法导航")
	var landmarks := {}
	for id in t.SEGMENTS:
		var row: Dictionary = t.SEGMENTS[id]
		landmarks[row.zone] = true
		check(row.id == id and t.ZONES[row.zone].color is Color, "区域标识 " + id)
		if row.site != "": check(t.site_segment(row.site) == id and row.door > 0, "建筑入口 " + row.site)
		var outing := Trail.new()
		if row.get("role")=="secret":
			check(outing.path_to("shop",id).is_empty(),"未查证的暗门不能通行 "+id)
			outing.cases[row.wing]=7
		_walk(outing, id)
		check(outing.opened.is_empty(), "不用预开捷径也可到达 " + id)
		_walk(outing, "shop")
		check(outing.at == "shop", "返回铺门 " + id)
	check(landmarks.size() == t.ZONES.size(), "无空街区")
	for site in ["apartment","ferry","depot","factory","office","subway","scrapyard","fringe","club","pier"]:
		check(t.site_segment(site) != "", "旧建筑仍可定位 " + site)

func _locks() -> void:
	var count := 0
	for edge in Trail.EDGES:
		if edge.latch == "": continue
		count += 1
		var t := Trail.new()
		var reverse: String = Trail.PREFIX + edge.a
		var forward: String = Trail.PREFIX + edge.b
		t.arrive(edge.b)
		var before := t.dump()
		check(not t.gates()[reverse].usable and t.cross(reverse) < 0 and t.dump() == before, "反侧打不开 " + edge.name)
		check(t.path_to(edge.b,edge.a).size() > 2 and t.dump() == before, "导航不解锁 " + edge.name)
		t.arrive(edge.a)
		check(not t.gates()[forward].open and t.gates()[forward].usable, "正侧可开闩 " + edge.name)
		check(t.cross(forward) == edge.bx and t.at == edge.b, "通过捷径 " + edge.name)
		check(t.opened.size() == 1 and t.opened.has(edge.latch), "只开一扇闩 " + edge.name)
		var restored := Trail.new()
		check(restored.restore(JSON.parse_string(JSON.stringify(t.dump()))), "捷径读档 " + edge.name)
		check(restored.path_to(edge.b,edge.a).size() == 2 and restored.cross(reverse) == edge.ax, "解锁后可反走 " + edge.name)
		restored.begin()
		check(restored.at == "shop" and restored.opened == t.opened and restored.seen.has(edge.a), "跨夜保留 " + edge.name)
	check(count >= 3, "分段解锁")

func _loot() -> void:
	var t := Trail.new()
	check(t.BINS.size() >= 12 and t.due_bins(1).is_empty(), "未开启的箱子无需全图补货")
	check(not t.stamp("unknown",2) and t.cargo("unknown",2,1).is_empty(), "未知箱子")
	for bin in t.BINS:
		var id: String = t.BINS[bin]
		if t.SEGMENTS[id].get("role")=="secret":
			var wing:String=t.SEGMENTS[id].wing
			for stage in ["evidence","listen","verdict"]: t.arrive(wing+"_"+stage)
			t.cases[wing]=7
			t.sources[wing]=t.Cases.EAR
			t.apparatus[wing]=t.Cases.SOLVED[wing]
		t.arrive(id)
		var row := t.current()
		var cargo := t.cargo(bin,2,42)
		check(row.box > 0 and row.bin == bin and not cargo.is_empty(), "箱子与脚点 " + id)
		check(t.cargo(bin,2,42) == cargo, "补货前重试 " + id)
		for kind in cargo:
			check(kind in row.items and kind not in Trail.ORIGINALS, "普通补货 " + id)
		check(t.stamp(bin,2) and not t.stamp(bin,2) and not t.stamp(bin,1), "日戳单调 " + id)
		check(t.cargo(bin,2,42).is_empty() and t.due(bin,3)==(bin!=Trail.LAUNDRY_BOX), "折返不刷新 " + id)
	t.begin()
	var saved := JSON.parse_string(JSON.stringify(t.dump())) as Dictionary
	var loaded := Trail.new()
	check(loaded.restore(saved,2) and loaded.dump() == t.dump(), "跨夜恢复探索与日期")
	check(loaded.due_bins(2).is_empty() and loaded.due_bins(3).size() == t.BINS.size()-1, "除晾衣架旧料外，翌夜才刷新")
	for bin in loaded.due_bins(3):
		check(not loaded.cargo(bin,3,42).is_empty() and loaded.cargo(bin,3,42) == t.cargo(bin,3,42), "读档补货种子 " + bin)
	var before := loaded.dump()
	for field in ["at","seen","opened","stamps"]:
		var bad := saved.duplicate(true)
		if field == "at": bad.at = "ghost"
		else: bad[field]["ghost"] = 2 if field == "stamps" else true
		check(not loaded.restore(bad,2) and loaded.dump() == before, "拒绝损坏字段 " + field)
	check(not loaded.restore(saved,1) and loaded.dump() == before, "拒绝未来日期")
	check(not loaded.restore({}) and loaded.dump() == before, "空记录不重置探索")
	for field in saved:
		var bad := saved.duplicate(true)
		bad.erase(field)
		check(not loaded.restore(bad) and loaded.dump() == before, "拒绝缺少探索字段 " + field)

func _schema() -> void:
	var data := Content.table("trail")
	var items := Content.table("items")
	var sites: Dictionary = Content.table("night").places
	check(Trail.validate(data,items,sites) == "", "原表")
	for test in [
		[data.segments.laundry,"items",["disc_seat"]], [data.segments.laundry,"items",["star_legacy"]],
		[data.segments.laundry,"items",["unknown"]], [data.segments.laundry,"door",1050],
		[data.segments.laundry,"site","office"], [data.segments.pump,"map",[0,1]],
		[data.connections[0],"a","missing"], [data.connections[0],"ax",400.5]
	]:
		var old: Variant = test[0][test[1]]
		test[0][test[1]] = test[2]
		check(Trail.validate(data,items,sites) != "", "拒绝错误字段 " + test[1])
		test[0][test[1]] = old
	data.connections = data.connections.filter(func(row): return row.has("latch"))
	check("不开闩" in Trail.validate(data,items,sites), "拒绝只有捷径才能进的支线")

func _visit(s: Session, date: int) -> void:
	s.day.day=date
	s.day.raid="fresh"
	s.day.shop="closed"
	s.day.hour=18
	s.flow.acknowledged=date
	s.harbor.morning(s)
	check(s.enter("trail")=="", "从铺门出发")
	s.feet.x=s.harbor.trail.gates().trail_laundry.x
	check(s.harbor.cross(s,"trail_laundry")=="" and s.harbor.trail.at=="laundry", "沿街到晾衣巷")

func _laundry() -> void:
	var box:=Trail.LAUNDRY_BOX
	var t:=Trail.new()
	var samples:={}
	for n in range(1,101):
		var cargo:Array=t.cargo(box,2,n)
		check(cargo.size() in [1,2] and cargo.all(func(kind):return kind in ["cord","cloth","screw"]), "只抽换下来的旧料")
		if cargo.size()==2: samples[cargo[0]]=n
	check(samples.size()==3, "三种剩料都有可能，没指定给谁留哪一件")
	for kind in samples:
		var s:=Session.new()
		s.new_game(samples[kind])
		s.flow.stage="trading"
		s.flow.rank=1
		s.inv.opening_kit=false
		_visit(s,2)
		var stock:Array=s.inv.list_at(box).duplicate(true)
		check(stock.size()==2 and not s.inv.pending_loot(), "走到晾衣架不会代拿")
		if stock.size()!=2: continue
		var first:Dictionary=stock[0]
		check(first.kind==kind and first.origin=="晾衣巷 · 旧料自取盒" and not Goods.special_cord(first), "来处和种类 "+kind)
		check(s.inv.move(first.id,"bag")=="" and s.inv.move(first.id,box,first.x,first.y)=="" and s.inv.items[first.id]==first, "拿起再归还原格 "+kind)
		check(s.inv.move(first.id,"bag")=="" and s.inv.pending_loot().size()==1, "只取一件 "+kind)
		var retry:=Session.new()
		check(retry.restore(JSON.parse_string(JSON.stringify(s.dump()))), "旧料在包中读档 "+retry.restore_issue)
		var before:=retry.inv.dump()
		retry.harbor.TrailRun.populate(retry)
		check(retry.inv.dump()==before, "同夜再来不补货")
		retry.finish(false)
		for it in stock:
			check(retry.inv.items[it.id]==it, "撤回保持原件及格位 "+it.kind)
		check(not retry.flow.counter_book.arrivals, "撤回不计货款")
		_visit(retry,3)
		check(retry.inv.list_at(box).size()==2 and retry.harbor.trail.stamps.get(box)==2, "撤回后再来仍是原来那一盒")
		s.finish(true)
		var kept:Dictionary=s.inv.items[first.id]
		check(s.flow.counter_book.arrivals=={first.id:kind} and kept.landed_from==box and kept.q==Goods.kept_quality(first), "只有带回的原件入账，受潮一次 "+kind)
		check(not Sort.quote(s,first.id,"upkeep") and s.close_day()=="", "深夜不能开工，等到次日")
		s.day.temperature=16
		var warm:=Sort.quote(s,first.id,"upkeep")
		check(warm.get("error","")!="" and Sort.commit(s,warm)!="" and s.inv.items.has(first.id), "室内够暖时不耗料")
		s.day.temperature=10
		s.body.stamina=80.
		var sale:=Sort.quote(s,first.id,"sell")
		var repair:=Sort.quote(s,first.id,"upkeep")
		check(repair.get("result")=={"cord":"捆紧风挡","cloth":"糊窗缝","screw":"紧固窗框"}[kind] and Sort.commit(s,repair)=="", "次日能用这件旧料修缮 "+kind)
		check(s.day.temperature==12 and s.body.stamina==88. and not s.inv.items.has(first.id) and sale and Sort.commit(s,sale)!="", "实际回暖，修缮用掉的料不能再卖")
		_visit(s,3)
		var again:=s.inv.list_at(box)
		check(again==[stock[1]], "次夜只有上次没带走的那件")
		check(s.inv.move(stock[1].id,"bag")=="", "拿走最后一件")
		s.finish(true)
		_visit(s,4)
		check(s.inv.list_at(box).is_empty() and not s.harbor.trail.due(box,100), "旧料取空后不再补")
		var empty:=Session.new()
		check(empty.restore(JSON.parse_string(JSON.stringify(s.dump()))) and not empty.harbor.trail.due(box,100), "取空后续玩不再补 "+empty.restore_issue)

func _quality() -> void:
	var s:=Session.new()
	s.new_game(73)
	var h=s.harbor
	for id in ["shop","berth","forge","booth","plaza","beacon","villa_store","villa_secret"]:
		h.trail.arrive(id)
		var row:Dictionary=h.trail.current()
		var risk:String="low" if id in ["shop","villa_store"] else ("medium" if id in ["berth","forge"] else "high")
		check(Trail.stock_risk(row.bin)==risk,"街区和藏室分档 "+id)
		if id=="villa_store": continue # 第一件是固定的手套。
		var rng=h._rng(s,"%s/%d"%[row.bin,s.day.day])
		h.TrailRun.populate(s)
		var batch:=s.inv.list_at(row.bin)
		check(batch and batch[0].q==h.quality_for_risk(rng,risk), "实物按所在街区取值 "+id)
	for bin in Trail.Roads.BINS:
		var line:int=Trail.Roads.BINS[bin]
		var station:=floori(bin.get_slice("_",2).to_int()/float(Trail.Roads.SPAN))
		var district:=line+int(station>=8)
		check(Trail.stock_risk(bin)==["low","medium","medium","high","high","high"][district], "长街按货位所在街区取档 "+bin)
	for risk in ["low","medium","high"]:
		var rng:=RandomNumberGenerator.new()
		rng.seed=82731
		var damp:=0
		var dry:=0
		for i in 10000:
			var part:={"kind":"cloth","q":h.quality_for_risk(rng,risk)}
			damp+=int(Goods.kept_quality(part,0)>=80)
			dry+=int(Goods.kept_quality(part,1)>=80)
		print("Street materials ",risk," >=80 /10000: base ",damp,", lined ",dry)
		check(absf(dry/10000.-{"low":0.,"medium":.2,"high":.55}[risk])<.02, "内衬保住原档精选 "+risk)
		check(absf(damp/10000.-{"low":0.,"medium":.02,"high":.3}[risk])<.02, "普通包受潮后的精选 "+risk)

func _initialize() -> void:
	_schema()
	_graph()
	_locks()
	_loot()
	_laundry()
	_quality()
	print("Trail content: %d checks, %d failed" % [checks,failed])
	quit(int(failed > 0 or checks < 400))
