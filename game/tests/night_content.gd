extends SceneTree
## 先在内存中扩一处地点，再沿真实库存、通道、存档走一遍。不会写玩家目录。
const Content = preload("res://core/content.gd")
const Night = preload("res://raid/night_catalog.gd")
const Schema = preload("res://raid/night_schema.gd")
const Session = preload("res://core/session.gd")
var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	push_error(label)

func _extension() -> void:
	var source := Content.table("night")
	var items := Content.table("items")
	check(Schema.validate(source, items) == "", "原始表通过校验")
	source.places["annex"] = source.places.office.duplicate(true)
	source.places.annex.name = "测试分馆"
	source.places.annex.site.room = "archives"
	source.bins["archives"] = source.bins.counterfeit.duplicate(true)
	source.bins.archives.area = "annex"
	var new_link := {"a":"office","b":"annex","a_gate":[510,2],"b_gate":[905,1],"name":"书廊","latch":"archive_key"}
	source.links.append(new_link)
	var error := Schema.validate(source, items)
	check(error == "", "可添加地点、委托、箱子及通道 " + error)
	var idx := Night.compile_index(source)
	check(idx.areas.archives == "annex" and idx.sites.annex.room == "archives", "新增箱子归属")
	check(idx.pools.annex.archives == idx.pools.office.counterfeit, "新地点货表")
	check(idx.contracts.annex.qty is int and idx.sites.annex.lamp is Color, "整数和灯色类型")
	check(idx.crossings["office/annex"] == "书廊" and idx.passages.back()[4] == "archive_key", "通道与门闩")
	check(not Night.INDEX.routes.has("annex") and not Content.table("night").bins.has("archives"), "模板不污染已加载的目录")
	check(idx.pools.annex.archives[2].is_read_only() and idx.pools.annex.archives[0].is_read_only(), "嵌套内容只读")
	for row in [
		[new_link, "a", "annex", "自环"], [new_link, "b", "ghost", "目的地"],
		[new_link, "a_gate", [510,1.5], "楼层"], [new_link, "latch", "rail", "重复门闩"],
		[source.places.annex, "time", 481, "存档时间越界"],
		[source.places.annex.site, "stock", [543,2], "箱子与柜体楼层不一致"],
		[source.places.apartment, "gate", [362,0], "港湾街地下入口"],
		[source.places.apartment, "gate", [362,3], "港湾街三楼入口"],
		[source.places.annex.site, "room", "vault", "跨区箱子"],
		[source.places.annex.site, "action", "run_script", "未知行为"],
		[source.places.annex.site.contract, "qty", 1.5, "非整数委托"],
		[source.bins.archives, "chance", ["nothing_here"], "未知货物"],
		[source.bins.archives, "weights", {"screw":0}, "无效权重"],
		[source.bins.archives, "supply", [], "空补货池"],
	]:
		var target: Dictionary = row[0]
		var old: Variant = target[row[1]]
		target[row[1]] = row[2]
		check(Schema.validate(source, items) != "", "拒绝" + row[3])
		target[row[1]] = old
	source.links.pop_back()
	check("annex" in Schema.validate(source, items), "拒绝无法从街道抵达的地点")

func _saved_references() -> void:
	var data := Content.table("night")
	var items := Content.table("items")
	for edge in data.links:
		if edge.get("latch") == "washline":
			edge.latch = "renamed"
			check("washline" in Schema.validate(data, items), "必要门闩不能直接改名")
			edge.latch = "washline"
	data.bins["renamed"] = data.bins.shore
	data.bins.erase("shore")
	check("shore" in Schema.validate(data, items), "换货轮次必须有箱子")
	data = Content.table("night")
	data.places.erase("club")
	check("club" in Schema.validate(data, items), "玩家地点必须存在")
	data = Content.table("night")
	for room in ["tools","cold","unload"]:
		var supply: Array = data.bins[room].supply
		data.bins[room].erase("supply")
		check(room in Schema.validate(data, items), "吊篮不能缺少货源 " + room)
		data.bins[room].supply = supply
	data.bins.fridge.erase("supply")
	check(Schema.validate(data, items) == "", "非吊篮箱子允许省略补货")
	var bells := Schema.LineBells.new()
	var harbor:={"SUPPLIES":{"ferry":[["cold","water"]]}}
	var lines:=bells.dump()
	lines.requested={"tools":"screw","cold":"water"}
	check(not bells.restore({"requested":lines.requested},harbor),"不接受缺失吊篮的记录")
	check(bells.restore(lines,harbor) and bells.requested=={"cold":"water"},"请求只保留有货源的物品")

func _night_trip() -> void:
	var s = Session.new()
	s.start(7721)
	s.day.hour = 18
	s.day.shop = "closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	var h = s.harbor
	check(h.STREET_DOORS.has_all(["apartment","ferry","depot","factory","office","subway","scrapyard","fringe","club"]), "既有近路 ID")
	check(h.Passages.restore({"washline":true,"rail":true,"pipes":true,"scrap":true,"relay":true}), "既有门闩 ID")
	check(not h.Passages.restore({"missing":true}), "拒绝过期门闩")
	for room in h.Field.ROOMS:
		check(s.inv.dimensions(room) == Vector2i(6,4), "库存格 " + room)
		check(s.inv.dimensions("ground_" + room) == Vector2i(9,8), "地面格 " + room)
	for area in h.City.SITES:
		var site: Dictionary = h.City.SITES[area]
		check(h.Field.ROOMS[site.room] == area and h.ROOMS.has(site.room), "地点箱名 " + area)
		check(h.City.bounds(area, site.room).has_area() and h.City.bounds(area, "district_event").has_area(), "交互范围 " + area)
	h.shortcuts.factory = true
	check(s.enter("factory") == "" and not s.inv.list_at("lathe").is_empty(), "机厂首次抵达有货")
	var event: Array = h.City.SITES.factory.event
	s.level = event[1]
	s.feet = Vector2(event[0],765-s.level*150)
	var before: int = s.inv.list_at("lathe").size()
	h.inspect(s, "district_event")
	check(s.inv.list_at("lathe").size() == before + 1 and h.searched.has("last:factory"), "拉闸回填一件")
	h.inspect(s, "district_event")
	check(s.inv.list_at("lathe").size() == before + 1, "重复触发不多发")
	var gate: Dictionary = h.Passages.gates(s).via_subway
	s.level = gate.pos[1]
	s.feet = Vector2(gate.pos[0],765-s.level*150)
	h.cross(s, "via_subway")
	check(h.area == "subway" and h.unlatched.has("rail"), "穿过废轨并开闩")
	var restored = Session.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(s.dump()))), "在另一端读档")
	check(restored.harbor.Passages.gates(restored).via_factory.usable, "可经同一门闩折返")
	check(restored.inv.dump() == s.inv.dump(), "商品、箱子与归属完整")
	var current:Dictionary=s.dump()
	for section in ["harbor","run","gear","records"]:
		for key in current[section]:
			var missing:Dictionary=current[section].duplicate(true)
			missing.erase(key)
			check(not Session.new().get(section).restore(missing),"拒绝缺失字段 "+section+"."+key)

func _initialize() -> void:
	_extension()
	_saved_references()
	_night_trip()
	for room in ["lathe","circuit"]:
		for refill in [false,true]: _machine_find(room,refill)
	print("Night content: %d checks, %d failed" % [checks, failed])
	quit(int(failed > 0 or checks < 70))

# 两个货位的 2×2 藏品不能被零散物料挤掉，机器拉闸仍有位置出一件。
func _machine_find(room:String,refill:bool)->void:
	const DistrictStock=preload("res://raid/district_stock.gd")
	var area:String=Night.INDEX.areas[room]
	var s:=Session.new()
	var roll:int=47 if room=="lathe" else 469
	check(DistrictStock.draw(roll,16,room)=="tide_chronometer","抽中航海钟 "+room)
	s.start(roll)
	s.day.day=13 if refill else 16
	s.day.hour=18
	s.day.shop="closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.harbor.shortcuts[area]=true
	check(s.enter(area)=="","首访 "+room)
	if refill:
		var first:Dictionary=s.inv.list_at(room).front()
		check(s.inv.move(first.id,"bag")=="","摸过货位才会换货")
		s.finish(true)
		s.day.day=16
		s.day.hour=18
		s.flow.acknowledged=16
		s.day.raid="fresh"
		s.harbor.morning(s)
		check(s.enter(area)=="" and s.inv.field.cycles[room].round==1,"第三晚回到同一货位")
	var stock:Array=s.inv.list_at(room)
	var finds:=stock.filter(func(it):return it.kind=="tide_chronometer")
	check(finds.size()==1,"实物只出现一次 "+room)
	if finds.size()!=1: return
	var item:Dictionary=finds.front()
	var kinds:=stock.map(func(it):return it.kind)
	if not refill: check(kinds.has(Night.INDEX.bins[room].bench),"原来的寄存旧件仍在")
	check(Night.INDEX.bins[room].stock.all(func(kind):return kinds.has(kind)),"固定用料仍在")
	check(item.origin==s.harbor.title()+" · "+s.harbor.ROOMS[room] and item.q>=20 and item.q<=89,"实际货源与地区品相")
	var copy:=Session.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))) and copy.inv.list_at(room)==stock,"续玩保留原货位 "+room)
	var site:Dictionary=Night.INDEX.sites[area]
	s.level=site.event[1]
	s.feet=Vector2(site.event[0],765-s.level*150)
	s.harbor.inspect(s,"district_event")
	s.harbor.inspect(s,"district_event")
	var after:Array=s.inv.list_at(room)
	check(after.size()==stock.size()+1 and after.back().kind==site.product and s.inv.items[item.id]==item,"机器只产一件，不挤走藏品")
