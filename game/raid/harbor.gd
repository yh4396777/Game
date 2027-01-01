extends RefCounted
const Relative = preload("res://core/relative_time.gd")
## 每张图和每一班船各自留底。房间里的东西由库存系统持有，绝不另存一份副本。

const Night = preload("res://raid/night_catalog.gd")
static var ROUTES: Dictionary = Night.INDEX.routes
static var DISTRICTS: Dictionary = Night.INDEX.districts
const City = preload("res://raid/districts.gd")
const Vertical=preload("res://raid/vertical.gd")
const Passages = preload("res://raid/passages.gd")
const Field = preload("res://raid/field_stock.gd")
const BINS := preload("res://raid/loot_cycles.gd")
const DistrictStock = preload("res://raid/district_stock.gd")
var storm_day := -1
var city := City.new()
var lines := preload("res://raid/line_bells.gd").new()
# 由两侧的门共同定义连接，保持鼠标命中、键盘距离和存档落脚点一致。
static var STREET_DOORS: Dictionary = Night.INDEX.street
static var BACK_DOORS: Dictionary = Night.INDEX.back
static var BRIDGES: Dictionary = Night.INDEX.bridges
const LANDING := 285
const FORESHORE := 585
const BOW := 1246
# [必有货品，额外抽取次数，货品相对权重]。剧情独件和工程教学物资不进入随机池。
static var POOLS: Dictionary = Night.INDEX.pools
static var ROOMS: Dictionary = Night.INDEX.rooms
static var PARTS: Dictionary = Night.INDEX.parts
static var SUPPLIES: Dictionary = Night.INDEX.supplies
const SUPPLY_DAYS := 3
const TrailRun = preload("res://raid/trail_run.gd")
var trail = preload("res://raid/trail.gd").new()
var roaming := false
var area := "apartment"
var marked := ""
var visited := {}
var searched := {}
var patrols := {}
var ledger_read := false
var driver_found := false
var registered := false
var manifest_read := false
var shipment := 0
var last_return := {}
var _new_clue := false
var referral := false
var informed := false
var boarded := false
var rewards := []
var _last_draw := 0
var shortcuts := {}
var unlatched := {}
var boat_day := 0
var shore_day := 0
var _repair := ""
var _repair_stock:={}
var _confirm_until := 0.0

func title() -> String:
	if roaming and not trail.road.is_empty(): return trail.Roads.name_of(trail.road)
	if roaming and area=="street": return trail.current().name
	return ROUTES[area].name

static func street_level(id: String) -> int:
	return 2 if City.SITES.has(id) else 1

func shipping_text(day: int,s=null) -> String:
	var today:int=s.day.day if s!=null else day
	if s!=null and s.flow.modern:
		var due:int=s.inv.field.cycles.get("shipment",{}).get("due",0)
		if due>0:
			var eta:=Relative.when(due,today)
			if s.market.events(today).get("water",{}).get("end",0)>=due:
				return "南堤%s补口粮，这趟没水。"%eta
			return "南堤补给船预计%s靠岸。"%eta
		if shipment>0 or today>=3: return "南堤的补给船已经靠岸。"
	if today<3: return "南堤首班补给船预计%s靠岸。"%Relative.when(3,today)
	var arrival:=today-today%3
	return "南堤%s到港，3 份口粮、3 瓶水。\n下一班船预计%s到。"%[Relative.when(arrival,today),Relative.when(arrival+3,today)]

func can_start(target: String) -> bool:
	if target=="trail": return true
	if target.begins_with("walk_"): return target=="walk_pier" or STREET_DOORS.has(target.trim_prefix("walk_"))
	return target in ["","street"] or (STREET_DOORS.has(target) and shortcuts.get(target,false))

func open_site(s,target:String) -> bool:
	var site:=target.trim_prefix("walk_")
	if site in ["","street"]: return true
	if site=="pier": return (s.away() and area=="pier" and target=="pier") or (boat(s.day.day) and s.weather_name()!="暴雨")
	if not STREET_DOORS.has(site): return false
	if not s.flow.modern or visited.has(site) or can_start(site): return true
	match site:
		"scrapyard": return s.market.events(s.day.day).has("demolition")
		"fringe": return registered
		"club": return visited.has("office") or visited.has("fringe")
	return true

func links(s) -> Array:
	return Passages.links(s)

func path_to(s,from_id:String,to_id:String) -> Array[String]:
	return Passages.path_to(s,from_id,to_id)

func next_gate(s) -> String:
	if roaming: return ""
	return Passages.next_gate(s)

func tide(day: int) -> String:
	# 断供时东段淹水，仍保留全通的高架栈桥。
	if day in [16,17]: return "east"
	return ["east","low","west"][day%3]

func boat(day: int) -> bool:
	return (day%4==2 or day in [16,17]) and day!=boat_day and day!=storm_day

func flood(day: int) -> Vector2:
	match tide(day):
		"west": return Vector2(450,610)
		"east": return Vector2(950,1140)
	return Vector2.ZERO

func is_crossing(id: String) -> bool:
	if roaming and (id in ["road_board","road_east","road_west","road_stop",TrailRun.Passage.NAME] or id in TrailRun.Roads.SPURS): return true
	if roaming: return id in ["path_site","to_street","sail","bypass_pipe","bypass_drain"] or (id.begins_with("trail_") and trail.gates().has(id))
	if id in ["boat","sail","to_street","shortcut_home"]: return true
	if id.begins_with("via_"): return STREET_DOORS.has(id.trim_prefix("via_"))
	if id.begins_with("to_"): return STREET_DOORS.has(id.trim_prefix("to_"))
	return id.begins_with("fix_") and BRIDGES.has(id.trim_prefix("fix_"))

func _close(s, x: int, floor_id := 1) -> bool:
	return s.level==floor_id and absf(s.feet.x-x)<=47

func _mend(s) -> String:
	if can_start(area): return ""
	var materials := {}
	for item in s.inv.list_at("bag"):
		if item.kind not in ["wood","screw"] or item.get("order","")!="": continue
		if s.flow.modern and (item.get("personal",false) or item.get("marked",false) or not item.get("order_tags",[]).is_empty()): continue
		if not materials.has(item.kind) or materials[item.kind].q>item.q:
			materials[item.kind] = item
	if materials.size()<2:
		_repair=""
		return "背包需有木板 ×1、螺丝 ×1"
	var chosen:={"wood":materials.wood.id,"screw":materials.screw.id}
	if _repair!=area or s.run.elapsed_trip>_confirm_until or chosen!=_repair_stock:
		_repair_stock=chosen
		_repair = area
		_confirm_until = s.run.elapsed_trip+5
		return "再按一次修通近路　木板 ×1　螺丝 ×1"
	for item in materials.values(): s.inv.remove(item.id)
	shortcuts[area] = true
	_repair = ""
	s.changed()
	return _record(s,"修通了从店门直达"+title()+"的近路。")

func cross(s, id: String) -> String:
	if not s.run.active(s) or s.run.carrying(): return ""
	if s.flow.modern and s.flow.stage!="trading": return ""
	if roaming: return TrailRun.cross(s,id)
	var target := id.trim_prefix("to_")
	var landing:=[]
	if area=="street":
		if id=="boat":
			if not _close(s,LANDING,2) or not boat(s.day.day): return ""
			target = "pier"
		elif not id.begins_with("to_") or not STREET_DOORS.has(target) or not _close(s,Passages.entrance(s,target)[0],Passages.entrance(s,target)[1]):
			return ""
		elif not Passages.street(s,target):
			return "这里走不通。"
	elif area=="pier":
		if id=="sail" and _close(s,BOW) and boat(s.day.day):
			target = "depot"
			boat_day = s.day.day
		elif id!="to_street" or not _close(s,BACK_DOORS.pier):
			return ""
	elif id.begins_with("via_"):
		var passage:Dictionary=Passages.gates(s).get(id,{})
		if passage.is_empty() or not _close(s,passage.pos[0],passage.pos[1]): return ""
		if not passage.usable: return "门闩在另一侧。"
		target=passage.dest
		landing=passage.arrival
		if not passage.open:
			unlatched[passage.key]=true
			s.day.record("%s和%s之间的门闩已经拉开。"%[title(),ROUTES[target].name])
	elif id=="shortcut_home" and s.flow.modern and can_start(area) and _close(s,BRIDGES[area]):
		return s.finish(true)
	elif id=="fix_"+area and _close(s,BRIDGES[area]):
		return _mend(s)
	elif id!="to_street" or not Passages.street(s,area) or not _close(s,BACK_DOORS[area]):
		return ""
	var from := area
	if s.run.untimed: s.run.encounter.cancel()
	patrols[from] = s.run.patrols.duplicate(true)
	var remaining: float = s.run.remaining
	var cleared: int = s.run.cleared
	_arrive(s,target,true)
	s.run.remaining = remaining
	s.run.cleared = cleared
	if not landing.is_empty():
		s.level=landing[1]
		s.feet=Vector2(landing[0],765-s.level*150)
		s.run.grace=maxf(s.run.grace,1.75)
	elif target=="street":
		if from=="pier":
			s.level = 2
			s.feet = Vector2(LANDING,465)
		else:
			var gate:=Passages.entrance(s,from)
			s.level = gate[1]
			s.feet = Vector2(gate[0],765-s.level*150)
	elif from=="street" and s.flow.modern and target in BACK_DOORS and target!="pier":
		s.level=1
		s.feet=Vector2(BACK_DOORS[target],615)
	if s.run.untimed: s.run.land(s)
	elif s.run.nearby(s.feet.x,s.level): s.run.grace=maxf(s.run.grace,1.75)
	return unload_boat(s) if id=="sail" else ""

func unload_boat(s) -> String:
	var rng := _rng(s,"渡船-%d" % boat_day)
	var unloaded:=[]
	for kind in ["meal","water"]:
		if s.inv.add(kind,"shipment",quality(rng),"临时渡船 · 第 %d 日" % boat_day)!="":
			unloaded.append(s.inv.info(kind).name)
	if unloaded.is_empty(): return "南堤到站。甲板已满，本次没有卸下新货。"
	searched.erase("shipment")
	return "南堤到站　·　补给船留下"+"、".join(unloaded)

func enter(s, target: String) -> String:
	roaming = target=="trail" and s.flow.modern and s.flow.stage=="trading"
	if roaming:
		trail.begin()
		for key in patrols.keys():
			if key.begins_with("trail:") or key.begins_with("way:"): patrols.erase(key)
		target="street"
	if not open_site(s,target):
		match target.trim_prefix("walk_"):
			"pier": return "暴雨停航，改走栈桥。" if s.weather_name()=="暴雨" else "渡船不在，改走栈桥。"
			"scrapyard": return "拆机场外的围墙还没拆。"
			"fringe": return "先去南堤安置点核对名单。"
			"club": return "银厦商场和北岸中继站都能打听到会所的路。"
		return "这条路走不通。"
	if not can_start(target): return "要先沿街走到那里，修通近路"
	if s.flow.modern and s.flow.stage=="trading":
		s.inv.field.begin(s.inv,s.day.day)
		storm_day=s.day.day if s.weather_name()=="暴雨" else -1
		if s.body.injury>0: s.run.health=maxi(1,3-s.body.injury)
		if s.body.stamina<25.: s.run.health=1
	_new_clue = false
	marked = target.trim_prefix("walk_") if target.begins_with("walk_") else ""
	if marked!="": target = "street"
	_arrive(s,"street" if target.is_empty() else target)
	if roaming:
		s.feet=Vector2(trail.HOME_X,615)
		s.level=1
		TrailRun.populate(s)
	s.run.forewarn = s.gear.in_bag(s)
	return ""

func _arrive(s, target: String, crossing:=false) -> void:
	area = target
	if area==marked: marked=""
	_repair = ""
	city.cancel()
	var route: Dictionary = ROUTES[area]
	if area=="subway" and s.inv.field.state("shades") in ["well","finder"]:
		s.inv.field.originals.shades.state="market"
	if area=="street" and tide(s.day.day)=="low" and (shore_day==0 if s.flow.modern else s.day.day!=shore_day):
		shore_day = s.day.day
		var rng := _rng(s,"潮滩-%d" % shore_day)
		var cargo := ["water","wood","screw","lens","wax"]
		if shore_day>30:
			var turn := floori((shore_day-31)/3.0)%3
			cargo.append_array(["raw",["grain_seed","leaf_seed","grape_seed"][turn],["chem","relic","design"][turn]])
		_top_up(s,"shore",cargo,rng,"潮滩货箱 · 第 %d 日" % shore_day)
	# 寄存旧件成功放入箱子后才记号，装满时下次再试。
	var finds: Dictionary = Night.INDEX.bench
	if finds.has(area) and not searched.has("bench:"+area):
		var find: Array = finds[area]
		if s.inv.add(find[1],find[0],quality(_rng(s,"bench")),title()+" · 寄存旧件")!="":
			searched["bench:"+area] = true
	if not visited.has(area) and POOLS.has(area):
		for room: String in POOLS[area]:
			_stock(s,room)
	if area=="ferry": _document(s,"old_map","galley")
	if area=="depot":
		_document(s,"lab_record","manifest")
		if s.day.day>=8: _document(s,"star_tide","manifest")
	if PARTS.has(area) and not searched.has("parts:"+area):
		var rng := _rng(s,"材料")
		for room: String in PARTS[area]:
			for kind in PARTS[area][room]:
				s.inv.add(kind,room,quality(rng),title()+" · 旧物")
		searched["parts:"+area] = true
	if s.flow.modern and not visited.has(area): BINS.first_visit(s,area)
	visited[area] = int(visited.get(area,0))+1
	if area=="depot" and s.day.day>=3 and (not s.flow.modern or shipment==0):
		_ship(s)
	s.run.prepare(route.time,route.exit,route.levels,patrols.get(area,[]),crossing and s.flow.modern)
	s.run.link(s)
	if s.run.untimed and area=="ferry" and not patrols.has(area):
		var guard:Dictionary=s.run.patrols[0]
		guard.x=987.
		guard.dir=-1
	if s.run.untimed and area=="depot" and not patrols.has(area):
		# 报幕人从台灯外侧过来，给翻餐票的人留出站位。
		for visitor in s.run.patrols:
			if visitor.floor==2: visitor.x=742.
	s.run.exit_time = 0
	s.level = int(route.entry[1])
	s.feet = Vector2(route.entry[0],765-s.level*150)
	if s.flow.modern and s.flow.stage=="trading":
		if area=="street":
			s.run.exit_x=Passages.SHOP_X
			s.feet.x=Passages.SHOP_X
		elif not crossing and can_start(area) and BRIDGES.has(area):
			s.feet.x=BRIDGES[area]
	if s.run.untimed:
		if not crossing: s.run.land(s)
	elif s.run.nearby(s.feet.x,s.level):
		s.run.grace = maxf(1.75,s.run.grace)

	s.records.arrive(s)

func morning(s) -> void:
	if not s.ending.is_empty() or s.away(): return
	if s.flow.modern: s.market.flags.city_seed=posmod(s.draw_seed,65521)
	storm_day=s.day.day if s.weather_name()=="暴雨" else -1
	if s.market.events(s.day.day).has("demolition") and not shortcuts.has("scrapyard"):
		shortcuts.scrapyard=true
		s.day.record("旧城区围墙拆了。从店门就能走到拆机场。")
	if s.inv.field.state("shades")=="well": s.inv.field.originals.shades.state="finder"
	BINS.advance(s)

func issue_shades(s) -> void:
	if s.inv.field.state("shades")!="": return
	var uid:String=s.inv.add("shades","bag",77,"旧识 · 镜腿上的铜缝")
	if uid!="": s.inv.equip(uid)

func drop_shades(s) -> void:
	if s.inv.field.state("shades")!="world": return
	var uid:String=s.inv.field.originals.shades.id
	var item:Dictionary=s.inv.items.get(uid,{})
	if item.is_empty(): return
	if item.loc=="worn":
		s.inv.equipped.erase(s.inv.SLOTS[item.x])
		item.loc="well"
	s.inv.remove(uid)
	s.inv.field.mark("shades",uid,"well")

func buy_back(s) -> String:
	if area!="subway" or not _close(s,653) or not trail.People.can_talk(s): return "到旧货摊前再谈。"
	if s.inv.field.state("shades")!="market" or not s.flow.flags.has("lost"): return "这儿已经没有那副墨镜了。"
	if s.day.cash<3000: return "还差 %d G。"%(3000-s.day.cash)
	var reason:String=s.inv.room_for("shades","bag")
	if reason!="": return reason
	var uid:String=s.inv.field.originals.shades.id
	if s.inv.items.has(uid): return "那副墨镜已经有人拿走。"
	var at:Vector3i=s.inv._find_slot("shades","bag","",0)
	if at.x<0 or not s.day.post(-3000,"采购","地下旧货摊","shades",1): return "交易未完成。"
	var item:={"id":uid,"kind":"shades","loc":"bag","home":"","q":77,"origin":"废井 · 黑市赎回","cost":3000}
	s.inv._set_pose(item,at.x,at.y,at.z)
	s.inv.items[uid]=item
	s.inv.field.mark("shades",uid,"world")
	s.flow.flags.bought_glasses=true
	s.inv.equip(uid)
	s.day.record("铜缝还在。老雷拿回了那副墨镜。")
	s.changed()
	return ""

# 循声中途换图时，来处归旧街段保管。回来仍朝那只铃走。
static func _posted_here(actors:Variant,room:String)->bool:
	const Patrol=preload("res://raid/patrol_sense.gd")
	if not actors is Array: return false
	for actor in actors:
		if not actor is Dictionary: return false
		if not actor.has("sense"): continue
		if not Patrol.valid(actor.sense): return false
		if actor.sense.task!="answer": continue
		if not room.begins_with("trail:"): return false
		var place:=room.trim_prefix("trail:")
		if Patrol.RECEIVERS.get(place)!=actor.sense.point: return false
		if actor.get("floor")!=TrailRun.Layout.sections[place].box: return false
	return true

func reconcile(s) -> bool:
	if not s.flow.modern: return true
	if not trail.baker.valid(s): return false
	if s.run.lethal: return false
	if not trail.road.is_empty() and (not roaming or area!="street"): return false
	if roaming:
		if not s.away() or s.flow.stage!="trading" or trail.current().is_empty(): return false
		if area!="street" and trail.current().site!=area: return false
		if not _posted_here(s.run.patrols,trail.Roads.key(trail) if area=="street" else area): return false
		for actor in s.run.patrols:
			if actor.get("peaceful")!=trail.People.peaceful(s,actor.floor): return false
		if area=="street":
			var profile:Dictionary=TrailRun.Layout.sections[trail.at]
			if s.feet.x<trail.LEFT or s.feet.x>trail.RIGHT: return false
			if not trail.road.is_empty():
				if not TrailRun.Decks.valid(s): return false
				if s.feet.x<trail.Roads.BASE or s.feet.x>trail.Roads.BASE+trail.Roads.WIDTH: return false
			elif s.level<profile.base or s.level>profile.top: return false
			elif s.feet.x<trail.current().left or s.feet.x>trail.current().right: return false
	for date in trail.stamps.values():
		if date>s.day.day: return false
	var field=s.inv.field
	storm_day=s.day.day if s.weather_name()=="暴雨" else -1
	var traveling:bool=s.away() and s.flow.stage=="trading"
	if field.departed!=(s.day.day if traveling else 0): return false
	# 原件编号只在实际领取时生成，读档不发放物品或变更归属。
	if field.state("shades")=="" and (s.flow.stage in ["intro","walk"] or s.flow.flags.has("lost") or s.flow.flags.has("bought_glasses")): return false
	if s.flow.flags.has("sign") and field.state("open_plate")!="installed": return false
	if s.records.serial!="" and field.originals.get("disc_seat",{}).get("id")!=s.records.serial: return false
	if s.gear.serial!="" and field.originals.get("star_tide",{}).get("id")!=s.gear.serial: return false
	for kind in ["clue","ledger","brass","old_map","lab_record","star_tide"]:
		if field.state(kind)=="" and (searched.has("placed:"+kind) or s.market.holders.has(kind)): return false
	return true


func _top_up(s,room:String,cargo:Array,rng:RandomNumberGenerator,origin:String) -> void:
	# 留在箱内、退回原位或仍在途中占用来源格的货，都不能被下一班船冲掉。
	var missing:=cargo.duplicate()
	for old in s.inv.items.values():
		if old.loc==room or old.home==room: missing.erase(old.kind)
	for kind in missing:
		if s.inv.add(kind,room,quality(rng),origin)!="": searched.erase(room)

func _document(s, kind: String, room: String) -> void:
	var stamp := "placed:"+kind
	if searched.has(stamp): return
	if s.inv.add(kind,room,quality(_rng(s,kind)),title()+" · "+str(ROOMS[room]))!="":
		searched[stamp] = true

func _rng(s, source: String) -> RandomNumberGenerator:
	var result := RandomNumberGenerator.new()
	result.seed = hash("夜探/%s/%s/%s" % [s.draw_seed,area,source])
	return result

func quality(rng: RandomNumberGenerator, region:="") -> int:
	return quality_for_risk(rng,ROUTES.get(region if region!="" else area,{}).get("risk_id","low"))

func quality_for_risk(rng: RandomNumberGenerator, risk: String) -> int:
	match risk:
		"medium": return rng.randi_range(45,74) if rng.randf()<0.70 else rng.randi_range(75,89)
		"high": return rng.randi_range(65,84) if rng.randf()<0.60 else rng.randi_range(85,100)
	return rng.randi_range(20,49) if rng.randf()<0.80 else rng.randi_range(50,69)

func _stock(s, room: String, date:=0) -> void:
	var plan: Dictionary = Night.INDEX.bins[room]
	var region:String=plan.area
	var rng := RandomNumberGenerator.new()
	rng.seed=hash("夜探/%s/%s/%s/%s" % [s.draw_seed,region,room,date])
	if date==0: date=s.day.day
	var source := str(ROUTES[region].name)+" · "+str(ROOMS[room])
	var events:Dictionary=s.market.events(date)
	var reduced:bool=s.flow.modern and events.has(ROUTES[region].get("disruption",""))
	for kind: String in plan.stock:
		if reduced and kind in ["coil","metal","wire","grain_seed"]: continue
		BINS.put(s,kind,room,rng,source)
	# 车床和拆机台先给命中的航海钟留出连续的四格。先放寄存原件与固定用料，
	# 再放夹层和散件。预留的单格仍交给现场机器，后续补货按同一货位去重。
	var reserved:=0
	if Night.INDEX.outputs.has(room) and DistrictStock.Grade.is_red(DistrictStock.extra(s,room,date)):
		DistrictStock.stock(s,room,date,source)
		for fixed in Night.INDEX.fixed.get(room,[]):
			reserved+=s.inv.info(fixed).shape.count("1")
	for draw in (1 if reduced else int(plan.draws)):
		var choices := []
		var total := 0
		# The local machine feeds a real single-cell part back into its bin.
		var free:int=s.inv.capacity(room)-s.inv.occupied(room).size()
		for kind: String in plan.weights:
			var template: Dictionary = s.inv.info(kind)
			if template.is_empty() or int(template.get("earliest",1))>date: continue
			if Night.INDEX.outputs.has(room) and template.shape.count("1")+reserved>=free: continue
			if kind=="design" and date<8: continue
			if "无" in template.get("sources",[]) or s.inv.room_for(kind,room)!="": continue
			total += int(plan.weights[kind])
			choices.append([kind,total])
		if total<=0: break
		var roll := rng.randi_range(1,total)
		for choice: Array in choices:
			if roll<=choice[1]:
				BINS.put(s,choice[0],room,rng,source)
				break

func _ship(s) -> void:
	var arrival: int = s.day.day-s.day.day%3
	if arrival<=shipment: return
	shipment = arrival
	var rng := _rng(s,"ship-%d" % shipment)
	var spare := ["wire","spring","tin","umbrella","scrap_radio","clock"]
	var cargo:=["meal","water","meal","water","meal","water","cell","wax","cord",spare[(shipment/3-1)%spare.size()]]
	if not s.flow.modern:
		# 旧限时模式仍沿用整船轮换，只替换补给船自身的货。
		for old: Dictionary in s.inv.list_at("shipment"):
			if old.origin.begins_with("南堤 · 第 ") and old.origin.ends_with("日补给船"): s.inv.remove(old.id)
	_top_up(s,"shipment",cargo,rng,"南堤 · 第 %d 日补给船" % shipment)

func _record(s, text: String) -> String:
	_new_clue = true
	s.day.record(text)
	return text

# 已看过的字迹与原件归属分开。只有角色真正走到目标旁才由主场景调用。
func inspect(s, id: String) -> String:
	if not s.run.active(s): return ""
	if id=="district_event": return city.inspect(s)
	var empty:=TrailRun.Receptacles.empty_feedback(s,id)
	if empty!="": return empty
	if id=="trunk":
		if area!="apartment" or not s.market.flags.get("trunk",false): return ""
		if not searched.has(id):
			var rng := _rng(s,id)
			for kind in ["brass","cloth","raw","screw","grain_seed"]:
				s.inv.add(kind,"trunk",quality(rng),"雨巷公寓 · 旧车后备箱")
			_record(s,"旧车里还有没送完的谷种，麻袋印着轮渡餐厅的戳。")
	searched[id] = true
	match id:
		"radio":
			if not s.broadcast:
				s.broadcast = true
				s.tuning = 936
				return _record(s,s.copy["story.radio"])
			return s.copy["story.radio"]
		"referral":
			if boarded: return "诊所换了出诊时间，林岚在门口留下了新地址。"
			if referral: return "林岚　「赶紧去一楼栈桥。二楼还有部电话。」"
			referral = true
			return _record(s,"转诊簿里夹着家属的号码。电话在二楼，转诊船停在一楼栈桥。")
		"phone":
			if not referral: return "话筒下压了半张纸，上面写着「转诊簿在楼上」。"
			if boarded: return "听筒里只有回声。"
			if informed: return "家属已经在路上。"
			informed = true
			return _record(s,"「我这就去一楼栈桥。请告诉他，行李先别搬。」")
		"boarding":
			if boarded: return "船尾灯已经看不清了。"
			if not referral: return "末班船还有空位。三楼候船廊有人在等转诊。"
			boarded = true
			s.market.legend["林岚"] = true
			var scene := "家人替病人提起行李。" if informed else "林岚一路将病人送到船上。"
			return _record(s,scene+"林岚　「人到了，你再替我划掉。」")
		"manifest":
			if not manifest_read:
				manifest_read = true
				return _record(s,"六只空饭盒，出发簿却只记了一人。回条指向楼上安置点。")
		"shelter":
			if area=="depot" and s.flow.modern:
				var events:Dictionary=s.market.events(s.day.day)
				var stamp:="工人通报/%d"%s.day.day
				if events.has("strike") and not searched.has(stamp):
					searched[stamp]=true
					if events.has("water"): return _record(s,"码头工人　「停工了，货得晚到。管道也断了，饮用水省着点。」")
					return _record(s,"码头工人　「停工了，港口的货得等到%s。」"%Relative.when(events.strike.end+1,s.day.day))
				if events.has("water") and not searched.has(stamp):
					searched[stamp]=true
					return _record(s,"码头工人　「供水管又坏了。餐厅冷藏室或许还存着水。」")
			if registered: return "七个名字，一个不少。"
			if not driver_found:
				driver_found = true
				return _record(s,"老梁　「车上六个。算上我，七个。你帮我把名字也添上吧。」")
			registered = true
			s.run.reassess(s)
			s.market.legend["陈渡"] = true
			return _record(s,"陈渡念了两遍。七人到齐，名单已登记。")
	return ""

func read_ledger(s, id: String) -> void:
	if ledger_read or not s.inv.items.has(id): return
	var item: Dictionary = s.inv.items[id]
	if item.kind!="ledger": return
	if s.away() and item.loc not in ["bag","office"]: return
	if not s.away() and not s.inv.is_owned_location(item.loc): return
	ledger_read = true
	_record(s,"食堂值班簿 · 送饭那格改过。纸面上是「四」，纸背还摸得到一道横。")

func changed(s) -> void:
	lines.reconcile(s)
	if not s.away() or s.note: return
	for item in s.inv.list_at("bag"):
		if item.kind=="clue" and item.home=="locker":
			_new_clue = true
			break

func finish(s, success: bool) -> void:
	lines.finish(s,success)
	if s.flow.modern and s.flow.stage=="trading": s.flow.counter_book.landed(s,success)
	if success and roaming and s.flow.modern and s.flow.stage=="trading":
		const Landed=preload("res://shop/landed_goods.gd")
		var count:=Landed.land(s)
		if count:
			var state:="防潮内衬护住了 %d 件旧料，品相没变。" if Landed.lined(s.inv.bag_tier) else "%d 件旧料受潮，品相折去一成。"
			s.day.record(state%count+"明早到楼上分料。")
	if s.run.untimed: s.run.encounter.cancel()
	patrols[trail.Roads.key(trail) if roaming and area=="street" else area] = s.run.patrols.duplicate(true)
	if success: s.gear.remember(s)
	var haul := 0
	var select := 0
	var goods := {}
	if success:
		for item in s.inv.pending_loot():
			haul += 1
			if item.get("liquid","")!="water" and item.q>=80: select += 1
			goods[item.kind] = int(goods.get(item.kind,0))+1
	last_return = {"area":area,"success":success,"count":haul,"select":select,"goods":goods,
		"seconds":floori(s.run.remaining),"active":success and (haul>0 or _new_clue or s.run.cleared>0)}
	if success and haul:
		s.day.record("%s · 带回 %d 件，精选及以上 %d 件" % [title(),haul,select])
	if last_return.active and _last_draw<s.day.day:
		_last_draw = s.day.day
		# 港务处留存一张领物凭据。两个独立槽共用出发日，读档、换图、空手折返不能重抽。
		var rng := _rng(s,"夜航纪念-%d" % s.day.day)
		var lots := [["screw",10]] if s.day.day<8 else (
			[["relic",10],["design",5]] if s.day.day<15 else [["design",25],["custom",15]])
		for lot in lots:
			if rng.randi_range(1,100)>lot[1]: continue
			rewards.append({"kind":lot[0],"q":quality(rng),"day":s.day.day})
			s.day.record("港务处留了一份%s，夜航图旁领取。" % s.inv.info(lot[0]).name)

func claim(s) -> String:
	if s.away() or s.day.raid!="fresh" or s.day.hour<18 or s.day.hour>=22: return "请在出发前领取。"
	if rewards.is_empty(): return "没有待领的物品。"
	var ticket: Dictionary = rewards.front()
	var reason: String = s.inv.room_for(ticket.kind,"bag")
	if reason!="": return reason
	var origin := "第 %d 日 · 港务处" % ticket.day
	var id: String = s.inv.add(ticket.kind,"bag",int(ticket.q),origin)
	if id=="": return "未能领取，港务处会继续保管。"
	rewards.pop_front()
	var result := "已领%s，%d 分。" % [s.inv.info(ticket.kind).name,ticket.q]
	s.day.record(result)
	return result

func dump() -> Dictionary:
	return {"trail":trail.dump(),"roaming":roaming,"lines":lines.dump(),"area":area,"visited":visited.duplicate(true),"searched":searched.duplicate(true),
		"marked":marked,
		"shortcuts":shortcuts.duplicate(),"unlatched":unlatched.duplicate(),"boat_day":boat_day,"shore_day":shore_day,
		"patrols":patrols.duplicate(true),"shipment":shipment,"ledger_read":ledger_read,
		"driver_found":driver_found,"registered":registered,"manifest_read":manifest_read,
		"referral":referral,"informed":informed,"boarded":boarded,
		"rewards":rewards.duplicate(true),"last_draw":_last_draw,
		"last":last_return.duplicate(true),"new_clue":_new_clue}

func restore(data: Dictionary) -> bool:
	for key in ["visited","searched","shortcuts","unlatched","patrols","last","lines","trail"]:
		if not data.get(key) is Dictionary: return false
	for key in ["roaming","ledger_read","driver_found","registered","manifest_read","referral","informed","boarded","new_clue"]:
		if not data.get(key) is bool: return false
	for key in ["boat_day","shore_day","shipment","last_draw"]:
		if typeof(data.get(key)) not in [TYPE_INT,TYPE_FLOAT] or int(data[key])!=data[key]: return false
	if not ROUTES.has(data.get("area")) or not data.get("marked") is String or not data.get("rewards") is Array: return false
	if not Passages.restore(data.unlatched) or not Vertical.valid(data.searched): return false
	if not trail.restore(data.trail) or not lines.restore(data.lines,self): return false
	_repair = ""
	city.cancel()
	shortcuts.clear()
	unlatched=data.unlatched.duplicate()
	roaming=data.roaming
	for key in STREET_DOORS:
		if data.shortcuts.get(key)==true: shortcuts[key]=true
	boat_day = int(data.boat_day)
	shore_day = int(data.shore_day)
	area = data.area
	marked = data.marked if data.marked in STREET_DOORS or data.marked in ["street","exit","pier"] else ""
	visited = data.visited.duplicate(true)
	searched = data.searched.duplicate(true)
	for room in data.patrols:
		if not room is String or not _posted_here(data.patrols[room],room): return false
	patrols = data.patrols.duplicate(true)
	shipment = int(data.shipment)
	ledger_read = data.ledger_read
	driver_found = data.driver_found
	registered = data.registered
	manifest_read = data.manifest_read
	referral = data.referral
	informed = data.informed
	boarded = data.boarded
	_last_draw = int(data.last_draw)
	rewards.clear()
	for ticket in data.rewards:
		if not ticket is Dictionary or ticket.get("kind") not in ["screw","relic","design","custom"]: continue
		if not (ticket.get("q") is float or ticket.get("q") is int): continue
		if not (ticket.get("day") is float or ticket.get("day") is int): continue
		if ticket.day<1 or ticket.q<1 or ticket.q>100: continue
		rewards.append(ticket.duplicate(true))
	last_return = data.last.duplicate(true)
	_new_clue = data.new_clue
	return true
