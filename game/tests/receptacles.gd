extends SceneTree
## 测试旧地址在新容器中的含义。带窗口加 -- --shots 可检查五类实物取空前后。
const Landed=preload("res://shop/landed_goods.gd")
const R = preload("res://raid/receptacles.gd")
const Bottom = preload("res://raid/false_bottom.gd")
const Props = preload("res://world/receptacle_props.gd")
const Night = preload("res://raid/night_catalog.gd")
const Trail = preload("res://raid/trail.gd")
const Layout = preload("res://raid/trail_layout.gd")
const Session = preload("res://core/session.gd")
const Locations = preload("res://world/locations.gd")
const STREET = preload("res://art/street.png")
const EXAMPLES := {"fish":"crate", "pump":"locker", "annex":"safe", "laundry":"parcel", "rooftank":"bin"}
var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failed += 1
	push_error(label)

func _catalog() -> void:
	var local := {"villa_store":"花房养护柜","salon_store":"饮品柜","dorm_store":"衣柜",
		"sewer_store":"污渠挂网","sewer_secret":"拦污筐","laundry":"旧料自取盒"}
	check(Trail.BINS.size() >= 25 and R.STREET.size() == Trail.BINS.size(), "各地段只配现有容器")
	for loc in Trail.BINS:
		var id: String = Trail.BINS[loc]
		var row: Dictionary = Trail.SEGMENTS[id]
		var kind := R.kind(loc)
		check(R.STREET.has(id) and R.STREET[id][0] == kind and kind in R.LABELS, "显式指定容器 " + id)
		check(kind != "safe" or Layout.sections[id].scene in ["works","loft","tunnel"], "仅室内保管箱 " + id)
		if kind=="salvage":
			check(R.label(loc)==R.Salvage.PARTS[R.style(loc)].name and row.items.size()==1, "旧物和实物对应 "+id)
		else: check(R.label(loc) == local.get(id,R.LABELS[kind]), "街边容器名称 " + id)
		var foot := Vector2(row.box,765-150*Layout.sections[id].box)
		var rect := R.bounds(loc,foot)
		check(rect.get_center().x == foot.x and rect.end.y == foot.y, "落在楼板上 " + id)
		check(rect.size.y < 150 and rect.size.x < 94 and rect.has_point(foot - Vector2(0,2)), "未跨层或抢相邻物件 " + id)
	for id in EXAMPLES:
		check(R.kind(Trail.SEGMENTS[id].bin) == EXAMPLES[id], "沿街示例 " + id)
	check(R.bounds("trail_box_pump",Vector2.ZERO).has_point(Vector2(0,-84)), "储物柜上半截可点")
	check(R.ROOMS.size() == Night.INDEX.bins.size(), "室内和潮滩均有类型")
	for loc in Night.INDEX.bins:
		check(R.ROOMS.has(loc) and R.kind(loc) in R.LABELS, "旧货位类型 " + loc)
		check(R.label(loc) != "" and R.label(loc) == Night.INDEX.rooms.get(loc,R.OLD_NAMES.get(loc)), "旧货位名称 " + loc)
	check(R.kind("relay") == "locker" and R.kind("trail_box_relay") == "crate", "中继站内外货位独立")
	check(R.label("locker") == "铁柜" and R.label("trunk") == "旧车后备箱", "专用解锁对象沿用原名")

func _roads() -> void:
	for loc in Trail.Roads.MANHOLES:
		check(R.kind(loc)=="bin" and R.style(loc)=="manhole" and R.label(loc)=="检修井盖","长街井盖 "+loc)
		check(R.bounds(loc,Vector2.ZERO).size==Vector2(96,23),"井盖贴地可点 "+loc)
	check(R.LINES.size() == Trail.Roads.LINKS.size(), "长街各有用途和配色")
	for line in Trail.Roads.LINKS.size():
		var variants := {}
		for index in Trail.Roads.COUNT:
			var loc := "waybox_%d_%d" % [line,index]
			var kind := R.kind(loc)
			check(kind in ["locker","bin","parcel","crate"] and R.style(loc) != "", "露天长街 " + loc)
			if not Trail.Roads.BINS.has(loc): continue
			if Trail.Roads._curbs.has(loc) and loc not in Trail.Roads.MANHOLES:
				var table:=Trail.Roads.curb(loc)
				check(not table.is_empty() and R.STREET.has(table[1]),"街边货位匹配旧用途 "+loc)
			var colors: Dictionary = variants.get_or_add(kind,{})
			colors[R.tint(loc)] = true
		check(variants.size() > 1,"长街包含多种容器 " + str(line))
		for shades in variants.values(): check(shades.size() > 1, "长街同类异色 " + str(line))

func _stock() -> void:
	var s = Session.new()
	s.start(7721)
	s.day.hour = 18
	s.day.shop = "closed"
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.skills.saw_lock=true
	s.skills.progress.pick=0
	s.skills.studied.pick=s.day.day
	var pick:String=s.inv.add("lockpick","bag",70,"手作台 · 练习锁")
	check(s.enter("trail") == "" and s.harbor.roaming,"从铺门出发")
	for loc in Trail.BINS:
		s.harbor.trail.arrive(Trail.BINS[loc])
		s.harbor.TrailRun.populate(s)
		var row: Dictionary = s.harbor.trail.current()
		var foot := Vector2(row.box,765-150*Layout.sections[row.id].box)
		s.level=Layout.sections[row.id].box
		s.feet=foot
		check(Locations.object_rect(s,loc) == R.bounds(loc,foot), "世界点击框 " + loc)
		var paired:bool=Bottom.guarded(s,loc) or row.id in Bottom.HIDDEN
		var has_seal:bool=paired or row.id in Bottom.DAILY
		var suffix:=" · 双铅封" if paired else (" · 铅封" if has_seal else "")
		check(Bottom.state(s,loc)==("sealed" if has_seal else ""), "现场封条 " + loc)
		check(s.harbor.TrailRun.places(s)[loc][2] == R.label(loc)+suffix, "有货提示 " + loc)
		check(R.shell(s.inv,loc,s.inv.list_at(loc))==R.Shell.SHUT and R.empty_feedback(s,loc)=="","完整实物可开 "+loc)
		for item in s.inv.list_at(loc):
			var source:String=row.name + " · " + R.label(loc)
			if loc==Landed.SLUICE and item.kind=="dynamo": source=Landed.SOURCE
			check(item.origin==source,"实物来源 " + loc)
			s.inv.remove(item.id)
		s.harbor.TrailRun.populate(s)
		var empty:=R.label(loc)+(suffix if has_seal else " · 空")
		check(s.inv.list_at(loc).is_empty() and s.harbor.TrailRun.places(s)[loc][2]==empty, "取空后仍能找到未拆的封条 " + loc)
		check(s.case_available(loc)==has_seal, "只给仍封着的空箱开锁 " + loc)
		var upper:Rect2=Locations.object_rect(s,loc)
		check(upper.get_center().x==foot.x and upper.end.y==foot.y and upper.encloses(R.bounds(loc,foot)),"掀盖不挪脚点 "+loc)
		if R.LIDS.has(R.kind(loc)) and not R.LOCAL_NAMES.has(R.style(loc)):
			check(upper.position.y<R.bounds(loc,foot).position.y and upper.size.y<150,"上沿可点但不跨层 "+loc)
		var pass_through:bool=has_seal or R.kind(loc)=="salvage" or R.LOCAL_NAMES.has(R.style(loc))
		check(R.empty_feedback(s,loc).is_empty()==pass_through,"专用操作与铅封不被空壳截断 "+loc)
		if loc==Trail.LAUNDRY_BOX:
			var dropped:String=s.inv.add("cord","ground_"+loc,59,"掉落物")
			check(dropped!="" and R.empty_feedback(s,loc)=="","盒旁掉件可捡")
			s.inv.remove(dropped)
			check(R.empty_feedback(s,loc)!="","没有掉件才略过空盒")
		if has_seal:
			check(s.open_case(loc)=="" and s.inv.items[pick].loc=="bag", "同一副针可重复开锁 " + loc)
			var found:Array=s.inv.list_at(loc)
			check(found.size()==1 and s.inv.field.concealed(found[0].id),"空箱的夹层仍须亲手翻找 " + loc)
			for item in found: s.inv.remove(item.id)
			s.harbor.TrailRun.populate(s)
			check(not s.case_available(loc) and Bottom.state(s,loc)=="open" and s.harbor.TrailRun.places(s)[loc][2]==R.label(loc)+" · 空", "拆后不再冒出夹层 " + loc)
	for id in ["fridge","tools","shipment","district_event","story_coat","road_device"]:
		check(R.empty_feedback(s,id)=="","寄存、线索与到港交货仍可进入 "+id)
	s.day.day += 1
	for loc in Trail.BINS:
		s.harbor.trail.arrive(Trail.BINS[loc])
		s.harbor.TrailRun.populate(s)
		check(s.inv.list_at(loc).is_empty()==(loc==Trail.LAUNDRY_BOX),"修架剩料仅一盒，其余次夜恢复 " + loc)
	for loc in Trail.Roads.BINS:
		var road := {"line":Trail.Roads.BINS[loc],"index":loc.get_slice("_",2).to_int()}
		s.harbor.trail.road = road
		s.level = s.harbor.TrailRun.Decks.street(s)
		s.harbor.TrailRun.populate(s)
		var places: Dictionary = s.harbor.TrailRun.places(s)
		check(places.has(loc),"长街主层可取 " + loc)
		if not places.has(loc): continue
		var point: Array = places[loc]
		var foot := Vector2(point[0],765-150*point[1])
		check(Locations.object_rect(s,loc) == R.bounds(loc,foot),"长街点击框 " + loc)
		var stock: Array = s.inv.list_at(loc)
		check(point[2] == R.label(loc) and not stock.is_empty(),"长街有货提示 " + loc)
		for item in stock:
			const Landed=preload("res://shop/landed_goods.gd")
			var source:String=Landed.PRINT_SOURCE if loc==Landed.PRINT_BIN else Trail.Roads.name_of(road) + " · " + R.label(loc)
			check(item.origin==source,"长街物品来源 " + loc)
			s.inv.remove(item.id)

func _preview(c: Node2D) -> void:
	for tier in 4:
		var y := 185 + tier*222
		c.draw_texture_rect_region(STREET,Rect2(0,y-184,1600,222),Rect2(0,558,1672,222),Color("85959d"))
		var bins:=R.STREET.keys().filter(func(key):return R.STREET[key][0]!="salvage")
		var ids: Array = bins.slice(0,13) if tier%2 == 0 else bins.slice(13,26)
		for i in ids.size():
			var loc: String = Trail.SEGMENTS[ids[i]].bin
			Props.draw(c,loc,Vector2(65+122*i,y),tier<2)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_catalog()
	_roads()
	_stock()
	var sample := Node2D.new()
	sample.draw.connect(_preview.bind(sample))
	root.add_child(sample)
	for n in 3: await process_frame
	if DisplayServer.get_name() != "headless" and "--shots" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
		if folder=="": folder=ProjectSettings.globalize_path("res://../build/trail-map").simplify_path()
		DirAccess.make_dir_recursive_absolute(folder)
		check(root.get_texture().get_image().save_png(folder.path_join("receptacles.png")) == OK,"保存取空前后对照")
	print("Receptacles: %d checks, %d failed" % [checks,failed])
	quit(int(failed > 0))
