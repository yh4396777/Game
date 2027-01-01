extends RefCounted
const Layout = preload("res://raid/trail_layout.gd")
const Receptacles = preload("res://raid/receptacles.gd")
const Access = preload("res://raid/trail_access.gd")
const Roads = preload("res://raid/avenues.gd")
const Crates = preload("res://raid/return_crates.gd")
const District=preload("res://raid/district_stock.gd")
const Bottom=preload("res://raid/false_bottom.gd")
const Decks = preload("res://raid/road_decks.gd")
const Vertical = preload("res://raid/vertical_routes.gd")
const StreetLife=preload("res://raid/streetscape.gd")
const Passage=preload("res://raid/service_passages.gd")
const Yards=preload("res://raid/yards.gd")
const WAYS := {
	"lift":["乘货梯上行","乘货梯下行"], "escalator":["乘扶梯上行","乘扶梯下行"],
	"steps":["沿阶上楼","沿阶下楼"], "heap":["攀上废料堆","踩着废料下去"],
	"pipe":["攀上水管","沿水管滑下"], "spiral":["绕旋梯上楼","绕旋梯下楼"]
}
static func box_label(s,id:String) -> String:
	var label:=Receptacles.label(id)
	if Bottom.state(s,id)=="sealed": label+=(" · 双铅封" if Bottom.double_lock(s,id) else " · 铅封")
	if s.inv.list_at("ground_"+id): return label+" · 旁有散落物"
	return label+("" if Bottom.state(s,id)=="sealed" or s.inv.list_at(id) else " · 空")

## 一晚只开一次行程。走街、进楼和从后门回来共享背包、伤势和结算记录。
static func places(s) -> Dictionary:
	var h = s.harbor
	var trail = h.trail
	var row: Dictionary = trail.current()
	var points := {}
	if not trail.road.is_empty():
		var street:=Decks.street(s)
		if s.level==street: points=Roads.spots(trail.road,s.level)
		var spot:=Yards.station(s,trail.road.index)
		if spot and not spot.done and spot.level==s.level: points.merge(Yards.Puzzles.points(spot))
		var stair:=Decks.point(s)
		if stair: points.road_steps=stair
		var fixture:=StreetLife.point(s)
		if fixture: points.street_fixture=fixture
		if s.level!=street: return points
		var passage:=Passage.place(s)
		if passage: points[Passage.NAME]=passage
		var person:=preload("res://raid/road_folk.gd").point(s)
		if person: points.road_folk=person
		var device:=preload("res://world/watch_device.gd").point(s)
		if device and not Yards.asleep(trail): points.road_device=device
		var box:=Roads.bin_id(trail.road)
		if box!="": points[box][2]=box_label(s,box)
		return points
	if Crates.waiting(s) and s.level==Crates.FLOOR:
		points[Crates.PLACE]=[Crates.STOP,Crates.FLOOR,"敲敲车门"]
	if trail.at=="laundry" and not trail.platform.is_empty():
		points.road_board=[Roads.BOARD,1,"搭车去"+Roads.name_of(trail.platform)]
	if trail.at == trail.HOME:
		points.merge(preload("res://shop/street_contacts.gd").places(s))
		points.exit = [trail.HOME_X, 1, "回店 · 结束今夜探索"]
		for site in h.lines.bells: points["rope_"+site] = [h.lines.SITES[site].x, 1, "吊篮"]
		if h.tide(s.day.day) == "low": points.shore = [h.FORESHORE, 1, "潮滩货箱"]
	if row.site != "":
		var site_name: String = h.ROUTES[row.site].name
		points.path_site = [row.door, Layout.base(trail.at), site_name if h.open_site(s, row.site) else "门关着 · "+site_name]
	if row.bin != "":
		points[row.bin] = [row.box, Layout.sections[trail.at].box, box_label(s,row.bin)]
	var gates: Dictionary = trail.gates()
	for key in gates:
		var gate: Dictionary = gates[key]
		if gate.hidden: continue
		var label: String = gate.name
		if trail.Routes.available(s,gate) or (gate.latch=="sewer_inside" and not gate.usable): label = gate.name
		elif not gate.usable: label = "门闩在另一侧"
		elif not gate.open: label = "拉开门闩 · " + label
		points[key] = [gate.x, Layout.floor_at(trail.at, gate), label]
	points.merge(trail.stories.places(s))
	points.merge(trail.Cases.points(s))
	var resident:Dictionary=trail.People.resident(s)
	if resident and s.level==resident.level: points.wing_person=[resident.x-47,resident.level,""]
	var options:=Access.routes(s)
	for key in options:
		var door:Dictionary=options[key]
		points[key]=[door.x,door.level,door.label]
	var profile:Dictionary=Layout.sections[trail.at]
	if profile.top>profile.base:
		var up:bool=s.level==profile.base
		var regular:=Vertical.point(s,1 if up else -1,"normal")
		if regular:
			points["level_up" if up else "level_down"]=[regular.entry,s.level,WAYS[regular.kind][0 if up else 1]]
		if not up and profile.has("drop"):
			var jump:=Vertical.point(s,-1,"drop")
			if jump: points.level_drop=[jump.entry,s.level,"跳下 · 单向，会惊动附近巡逻"]
	return points

static func populate(s) -> void:
	var trail=s.harbor.trail
	_fill(s,trail.current().bin if trail.road.is_empty() else Roads.bin_id(trail.road))

static func haul(s,cable:Dictionary) -> bool:
	if not manifest(s,cable): return false
	_fill(s,cable.loc)
	return not s.inv.list_at(cable.loc).is_empty()

# 港务台与原货签共用补货清单。读单不落日戳，手摇完成时重验站号、楼层、供电和收音机。
static func manifest(s,cable:Dictionary) -> Array:
	if not cable or not cable.get("slot") is int or StreetLife.cable(s,cable.slot)!=cable: return []
	var loc:String=cable.loc
	var stock:Array=s.inv.list_at(loc)
	if not s.harbor.trail.due(loc,s.day.day): return stock.map(func(it):return it.kind)
	var expired:=_expired(s,loc)
	var result:=stock.filter(func(it):return it.id not in expired).map(func(it):return it.kind)
	var plan:=_shipment(s,loc,expired)
	result.append_array(plan.cargo.slice(0,maxi(0,plan.left)))
	if plan.left>0:
		var extra:=District.extra(s,loc,s.day.day,result)
		if extra!="": result.append(extra)
	return result

static func _expired(s,bin_id:String) -> Array:
	if not s.harbor.trail.stamps.has(bin_id): return []
	var origin: String = s.harbor.title() + " · " + Receptacles.label(bin_id)
	var expired:=[]
	for item in s.inv.list_at(bin_id):
		if item.origin != origin or item.home != "" or s.inv.fresh_factor(item) > 0: continue
		if item.get("marked",false) or item.get("personal",false) or item.get("lock",false): continue
		if item.get("order","") != "" or item.get("order_tags",[]) or item.has("cost"): continue
		if s.inv.field.protected.has(item.id) or s.inv.field.sources.has(item.id): continue
		expired.append(item.id)
	return expired

static func _shipment(s,bin_id:String,expired:=[]) -> Dictionary:
	var trail=s.harbor.trail
	var cargo:Array=trail.cargo(bin_id,s.day.day,s.draw_seed)
	var left:int=cargo.size()
	for item in s.inv.items.values():
		if (item.loc==bin_id or item.home==bin_id) and item.id not in expired:
			# 断封处的旧货仍占实格，只阻止重新封底，不抵扣另一层的补料。
			if item.origin.ends_with(Bottom.ORIGIN): continue
			cargo.erase(item.kind)
			left-=1
	return {"cargo":cargo,"left":left}

static func _fill(s,bin_id:String) -> void:
	var h=s.harbor
	var trail=h.trail
	var row:Dictionary=trail.current()
	if bin_id == "" or not trail.due(bin_id, s.day.day): return
	# 夜里只换掉这只箱里变质的原装鲜货。玩家留下的物件、在途货和装备继续占位。
	var origin: String = h.title() + " · " + Receptacles.label(bin_id)
	const Landed=preload("res://shop/landed_goods.gd")
	if bin_id==Landed.PRINT_BIN: origin=Landed.PRINT_SOURCE
	for id in _expired(s,bin_id): s.inv.remove(id)
	preload("res://raid/wing_gear.gd").seed(s, row, bin_id)
	var plan:=_shipment(s,bin_id)
	var left:int=plan.left
	var initial:=left
	var rng = h._rng(s, "%s/%d" % [bin_id, s.day.day])
	var risk: String = trail.stock_risk(bin_id)
	for kind in plan.cargo:
		if left <= 0: break
		if s.inv.add(kind,bin_id,h.quality_for_risk(rng,risk),Landed.SOURCE if kind=="dynamo" else origin) == "": continue
		left -= 1
	if left<initial or not trail.stamps.has(bin_id): District.stock(s,bin_id,s.day.day,origin)
	trail.stamp(bin_id,s.day.day,Bottom.stock(s,bin_id))

static func through(m, axis: int) -> String:
	var h = m.s.harbor
	if h.area != "street" or axis == 0 or m.stair: return ""
	var x: float = m.s.feet.x
	if h.trail.road.is_empty():
		var here:Dictionary=h.trail.current()
		if (axis<0 and x>here.left) or (axis>0 and x<here.right): return ""
	if not h.trail.road.is_empty():
		if m.s.level!=Decks.street(m.s): return ""
		if x<=Roads.BASE and axis<0 and Roads.end_at(h.trail.road,-1): return "road_west"
		if x>=Roads.BASE+Roads.WIDTH and axis>0 and Roads.end_at(h.trail.road,1): return "road_east"
		return ""
	var gates: Dictionary = h.trail.gates()
	for id in gates:
		if gates[id].axis == axis and gates[id].open and m.s.level==Layout.floor_at(h.trail.at,gates[id]):
			if Access.routes(m.s).get(id,{}).get("state","open")=="": return ""
			return id
	return ""

static func at_stop(s) -> bool:
	var h=s.harbor
	if not h.roaming or h.area!="street" or not s.run.active(s) or s.run.carrying(): return false
	var road:Dictionary=h.trail.road
	return not road.is_empty() and road.index%Roads.SPAN==Roads.PLATFORM and h._close(s,Roads.STOP_X,Decks.street(s))

static func cross(s, id: String, action := "") -> String:
	var h = s.harbor
	var trail = h.trail
	var row: Dictionary = trail.current()
	if h.area == "street":
		if not trail.road.is_empty():
			if s.level!=Decks.street(s): return ""
			if id==Passage.NAME:
				Passage.cross(s)
				return ""
			var spot:Array=Roads.spots(trail.road,s.level).get(id,[])
			if spot.is_empty() or not h._close(s,spot[0],spot[1]): return ""
			if id in Roads.SPURS:
				Roads.take_spur(s,id)
				return ""
			if id=="road_stop":
				if action!="board" or not at_stop(s): return ""
				trail.platform=trail.road.duplicate()
				return s.finish(true)
			if id in ["road_west","road_east"]: Roads.exit_to(s,1 if id=="road_east" else -1)
			return ""
		if id=="road_board" and trail.at=="laundry" and not trail.platform.is_empty() and h._close(s,Roads.BOARD):
			Roads.enter(s,trail.platform.line,true,true)
			return ""
		if id == "path_site":
			if row.site == "" or not h._close(s, row.door, Layout.base(trail.at)): return ""
			if not h.open_site(s, row.site):
				return {"pier":"今晚没有渡船。","scrapyard":"拆迁队还没移开围板。","fringe":"安置点登记后才放行。","club":"先去商场或北岸打听。"}.get(row.site, "门关着。")
			_change(s, row.site, h.BACK_DOORS[row.site])
			return ""
		var route:Dictionary=Access.routes(s).get(id,{})
		if not route.is_empty() and route.state=="":
			if not h._close(s,route.x,route.level): return ""
			var bypass:bool=route.kind in ["pipe","drain"]
			if bypass: action=route.kind
			elif not route.front: action="bolt"
			var reason:=Access.blocked(s,route,action)
			if reason!="": return reason
			if bypass:
				if action=="pipe" and s.inv.weight()>Access.ReturnLoad.bare_limit(s):
					Access.Equipment.spend(s.inv,"手套","gloves")
				h.patrols["trail:"+trail.at]=s.run.patrols.duplicate(true)
				trail.arrive(route.dest)
				s.level=route.floor
				s.feet=Vector2(route.landing,765-150*s.level)
				_land(s)
				return ""
			trail.doors[route.id]=action
			if action=="smash":
				s.body.stamina-=Access.FORCE
				s.run.noise(s.feet.x,s.level)
			s.day.record({"pry":"撬开了","bolt":"从内侧拉开了","smash":"撞破了"}[action]+Access.DOORS[route.id].name+"。")
		var gate: Dictionary = trail.gates().get(id, {})
		if gate.is_empty() or not h._close(s, gate.x, Layout.floor_at(trail.at, gate)): return ""
		if not gate.usable:
			if gate.latch=="anchor":
				if not trail.Routes.available(s,gate): return "湿链抓不住。得把系缆绳缝在手套掌心。"
				if not action.begins_with("grip/"): return ""
			elif not trail.Routes.available(s,gate):
				if gate.latch=="tram": return "电闩没电了。插座上刻着分洪闸的印记。"
				if gate.latch=="sewer_inside":
					return "东潮淹没了管口。" if h.tide(s.day.day)=="east" else "管里还有水，得穿好雨靴或蓝印长雨衣。"
				return "门闩在另一侧。"
		var prior: String = trail.at
		var line:=Roads.between(prior,gate.dest)
		if line>=0:
			Roads.enter(s,line,gate.axis>0)
			return ""
		var x: int = trail.cross(id,s,action)
		if x < 0: return ""
		s.run.encounter.cancel()
		h.patrols["trail:"+prior] = s.run.patrols.duplicate(true)
		s.level = Layout.floor_at(trail.at, trail.gates()["trail_"+prior])
		s.feet = Vector2(x, 765-150*s.level)
		_land(s)
		if not gate.usable: return ""
		if action=="smash":
			Access.alarm(s)
			return "门板碎了 · 响声传到了街里"
		if action=="pry" or action=="bolt": return "门闩已开 · 今后两侧可通行"
		if not gate.open:
			s.day.record("拉开了" + gate.name + "的门闩。")
			return "门闩已开 · 今后两侧可通行"
		return ""
	if id == "to_street" and h._close(s, h.BACK_DOORS[h.area]):
		_change(s, "street", row.door)
	elif id == "sail" and h.area == "pier" and h._close(s, h.BOW) and h.boat(s.day.day):
		h.boat_day = s.day.day
		trail.arrive(trail.site_segment("depot"))
		_change(s, "depot", 385)
		return h.unload_boat(s)
	return ""

static func _land(s) -> void:
	var h = s.harbor
	var id: String = h.trail.at
	var seconds: float = s.run.remaining
	var cleared: int = s.run.cleared
	var posts:Array=h.trail.People.patrol(s,Layout.sections[id].patrol)
	if Bottom.posted(s.draw_seed,s.day.day,id) and not Layout.sections[id].patrol:
		posts=[Layout.sections[id].box]
	s.run.prepare(480, [h.trail.HOME_X, 1], posts, h.patrols.get("trail:"+id, []), true)
	s.run.link(s)
	s.run.remaining = seconds
	s.run.cleared = cleared
	s.run.land(s)
	populate(s)

static func _change(s, target: String, x: int) -> void:
	var h = s.harbor
	s.run.encounter.cancel()
	h.patrols[("trail:"+h.trail.at) if h.area=="street" else h.area] = s.run.patrols.duplicate(true)
	var seconds: float = s.run.remaining
	var cleared: int = s.run.cleared
	h._arrive(s, target, true)
	s.run.remaining = seconds
	s.run.cleared = cleared
	s.level = Layout.base(h.trail.at) if target=="street" else 1
	s.feet = Vector2(x, 765-150*s.level)
	if target=="street":
		_land(s)
		return
	s.run.grace = maxf(s.run.grace, 1.75)
	s.run.land(s)
