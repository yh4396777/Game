extends SceneTree
## 从实际会话触发夜探物件，保存仅在内存中往返。
const Session = preload("res://core/session.gd")
const Content = preload("res://core/content.gd")
const Layout = preload("res://raid/trail_layout.gd")
const Stories = preload("res://raid/trail_stories.gd")
var book := Content.table("trail_stories")
var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	push_error(label)

func _session():
	var s = Session.new()
	s.start(7721)
	s.day.day=2
	s.pickup.milo_on=2
	s.pickup.coffee="declined"
	s.day.hour = 18
	s.day.shop = "closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	check(s.enter("trail") == "" and s.harbor.roaming, "夜探入口")
	return s

func _stand(s, id: String) -> void:
	var obj: Dictionary = book.objects[id]
	s.harbor.trail.arrive(obj.segment)
	s.level = Layout.base(obj.segment)
	s.feet = Vector2(obj.x, 765-150*s.level)

func _use(s, id: String) -> String:
	_stand(s,id)
	return s.harbor.trail.stories.interact(s,"story_"+id)

func _geometry() -> void:
	var s = _session()
	var st = s.harbor.trail.stories
	var segments := {}
	for id in book.objects:
		var obj: Dictionary = book.objects[id]
		segments[obj.segment] = true
		_stand(s,id)
		var key: String = "story_" + id
		var prop: Dictionary = st.props(s)[key]
		check(prop.x == obj.x and prop.level == s.level and prop.kind == obj.kind, "物件脚点 " + id)
		check(st.bounds(s,key).has_point(s.feet-Vector2(0,50)), "鼠标触点 " + id)
		check(st.places(s)[key] == [int(obj.x),s.level,obj.label], "交互标签 " + id)
		var layout: Dictionary = Layout.sections[obj.segment]
		if layout.top > layout.base:
			check(absf(obj.x - (layout.stair+76))>94, "物件避开楼梯底部 " + id)
		s.feet.x += 48
		check(st.interact(s,key) == "", "不可隔空互动 " + id)
		s.feet.x -= 48
		s.level += 1
		check(st.interact(s,key) == "", "不可跨层互动 " + id)
	check(segments.size() >= 36 and st.dump().is_empty(), "街道全覆盖且查看不写进度")
	_stand(s,"coat")
	check(st.interact(s,"story_tap") == "", "跨段事件拒绝")
	s.harbor.area = "apartment"
	check(st.places(s).is_empty() and st.interact(s,"story_coat") == "", "入楼暂停街面触发")

func _chapters() -> void:
	var s = _session()
	var t = s.harbor.trail
	var st = t.stories
	var stock: Dictionary = s.inv.dump()
	check(st.entries(s).is_empty(), "未发现不剧透")
	for key in book.arcs:
		var arc: Dictionary = book.arcs[key]
		var ending: String = arc.stages.back()[0]
		check(_use(s, ending) == book.objects[ending].before and not st.read.has(ending), "提前抵达 " + key)
		for i in arc.stages.size():
			var stage: Array = arc.stages[i].duplicate()
			var choice:bool=arc.get("choose_last",false) and i+1==arc.stages.size()
			if choice: stage=[ending]
			stage.reverse()
			for id in stage:
				if choice:
					check(_use(s,id)==book.objects[id].preview and not st.read.has(id),"先看结局代价 "+id)
					check(st.confirm(s,"story_"+id)==book.objects[id].line,"选定一处 "+id)
				else: check(_use(s,id).ends_with(book.objects[id].line), "首次互动 " + id)
				var snapshot: Dictionary = t.dump()
				check(_use(s,id) == book.objects[id].after and t.dump() == snapshot, "只读重访 " + id)
				var rows: Array = st.entries(s).filter(func(row): return row.id == "trail_" + key)
				check(rows.size() == 1 and book.objects[id].line in rows[0].body, "一条日志逐步更新 " + id)
				if id != ending:
					check(book.objects[ending].line not in rows[0].body and rows[0].segment != "", "结局隐藏并指向下一处 " + id)
				else:
					check(rows[0].segment == "" and "还得去看看" not in rows[0].body, "结局完成 " + key)
				var clone = preload("res://raid/trail.gd").new()
				check(clone.restore(JSON.parse_string(JSON.stringify(snapshot))) and clone.stories.entries(s) == st.entries(s), "中断可恢复 " + id)
				if stage.size() == 2 and id == stage.front():
					var next: String = arc.stages[i+1][0]
					check(_use(s,next) == book.objects[next].before and not st.read.has(next), "不可漏查第二条线索")
	check(st.entries(s).size() == book.arcs.size() and book.arcs.size() >= 5, "独立支线全部完成")
	check(_use(s,"garden") == book.objects.garden.line, "双支线联动彩蛋")
	var examined:Dictionary=s.inv.dump()
	var w=s.water_book
	check(examined.items[w.reel].loc==w.ARCHIVE and not w.has_reel(s),"原带仍在声音馆")
	examined.items.erase(w.reel)
	examined.serial-=1
	check(examined == stock, "除放映台原带外，翻阅不发货")
	var restored = Session.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(s.dump()))), "全会话恢复")
	check(restored.harbor.trail.stories.entries(restored) == st.entries(s), "读档后日志相同")

func _secrets() -> void:
	var s = _session()
	var t = s.harbor.trail
	var st = t.stories
	check(_use(s,"garden") == book.objects.garden.before, "未完成支线不揭晓彩蛋")
	check(_use(s,"oar").ends_with(book.objects.oar.before), "暗门未开")
	check(_use(s,"cat") == book.objects.cat.before, "捷径未通")
	s.day.day = 2
	check(_use(s,"fleet") == book.objects.fleet.before, "涨潮隐藏小船")
	s.day.day = 4
	check(_use(s,"fleet") == book.objects.fleet.line, "退潮发现小船")
	s.day.day = 5
	check(_use(s,"fleet") == book.objects.fleet.after, "潮位变化不抹去发现")
	t.arrive("chain")
	check(t.cross("trail_pump") > 0 and _use(s,"oar") == book.objects.oar.line, "开闩后可读值班册")
	check(_use(s,"cat") == book.objects.cat.before, "一条捷径不会触发全通")
	for edge in t.EDGES:
		if edge.latch == "" or t.opened.has(edge.latch): continue
		t.arrive(edge.a)
		t.cross("trail_" + edge.b)
	check(_use(s,"cat") == book.objects.cat.line, "四闩齐开")
	for id in ["lost","buttons","toast","knot","rain"]:
		check(_use(s,id).ends_with(book.objects[id].line), "环境叙事 " + id)
	check(st.entries(s).size() == 2, "零散记忆合并为两条")
	var snapshot: Dictionary = t.dump()
	check(t.restore(JSON.parse_string(JSON.stringify(snapshot))) and t.dump() == snapshot, "跨潮位读档")
	for id in ["ghost","mirror","garden"]:
		var bad := snapshot.duplicate(true)
		bad.stories[id] = true
		check(not t.restore(bad) and t.dump() == snapshot, "拒绝无效线索 " + id)
	var missing := snapshot.duplicate(true)
	missing.opened.clear()
	check(not t.restore(missing) and t.dump() == snapshot, "彩蛋不能绕过门闩")
	missing=snapshot.duplicate(true)
	missing.erase("stories")
	check(not t.restore(missing) and t.dump()==snapshot, "缺少已读记录不覆盖线索")

func _papers() -> void:
	var s = _session()
	var t = s.harbor.trail
	var st = t.stories
	var inventory: Dictionary = s.inv.dump()
	var initial: Dictionary = t.dump()
	check(st.maps().is_empty() and st.map_for("lanes").is_empty(), "铺门出发没有地图")
	for obj in st.props(s).values(): check(not obj.paper, "铺门没有纸图可直接领取")
	var forged := initial.duplicate(true)
	forged.papers = ["lanes"]
	check(not t.restore(forged) and t.dump() == initial, "未到过的地段不能凭空多一张图")
	_stand(s,"coat")
	check(st.maps().is_empty() and st.props(s).story_coat.paper, "经过地点和查看提示不等于收集")
	s.feet.x += 60
	check(st.interact(s,"story_coat") == "" and st.maps().is_empty(), "不能远程收图")
	var order: Array[String] = []
	for zone in ["lanes","signal","harbor","market","works","heights"]:
		var page: Dictionary = book.papers[zone]
		var key: String = page.object
		var first := _use(s,key)
		order.append(zone)
		check(first.begins_with("收下《"+page.title+"》") and st.has_map(zone), "收集纸图 " + zone)
		check(st.maps().back() == st.map_for(zone) and st.maps().back().note == page.note, "图册展示手记 " + zone)
		check(st.map_ids() == order and not st.props(s)["story_"+key].paper, "按真实拾取顺序收藏 " + zone)
		check(not _use(s,key).begins_with("收下") and st.maps().size() == order.size(), "重复查看不赠图 " + zone)
		if zone == "harbor": check(not st.read.has("oar") and t.opened.is_empty(), "闸箱外的纸图不跳过彩蛋前置")
	check(s.inv.dump() == inventory, "图册不占背包或生成交易货物")
	var copy = Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and copy.harbor.trail.stories.map_ids() == order, "跨存档保留拾取顺序")
	t.begin()
	check(st.map_ids() == order, "次晚保留纸图")
	var snapshot: Dictionary = t.dump()
	for invalid in [["lanes","lanes"],["ghost"],[1],false]:
		var bad := snapshot.duplicate(true)
		bad.papers = invalid
		check(not t.restore(bad) and t.dump() == snapshot, "损坏图册不覆盖已有进度")
	snapshot.erase("papers")
	check(not t.restore(snapshot) and st.map_ids()==order and st.read.has("coat"), "缺少图册不覆盖阅读进度")
	check(not _use(s,"coat").begins_with("收下") and st.map_ids()==order, "拒绝读档后不重复领图")

func _validate() -> void:
	var trail := Content.table("trail")
	var items := Content.table("items")
	check(Stories.validate(book,trail,items) == "", "实表校验")
	for row in [
		[book.objects.coat,"x",630], [book.objects.coat,"kind","unknown"],
		[book.arcs.light,"stages",[["ghost"]]], [book.arcs.light,"stages",[["coat"]]],
		[book.objects.garden.when,"finished",["ghost"]], [book.objects.oar.when,"latches",["missing"]],
		[book.papers.lanes,"object","cat"], [book.papers.lanes,"object","missing"],
		[book.papers.signal,"object","punch"], [book.papers.works,"note",""]
	]:
		var old: Variant = row[0][row[1]]
		row[0][row[1]] = row[2]
		check(Stories.validate(book,trail,items) != "", "拒绝配置 " + row[1])
		row[0][row[1]] = old

func _initialize() -> void:
	_validate()
	_geometry()
	_chapters()
	_secrets()
	_papers()
	print("Trail stories: %d checks, %d failed" % [checks,failed])
	quit(int(failed > 0 or checks < 350))
