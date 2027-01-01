extends RefCounted
## 能断开的只有外露的卡扣。阀门、储罐和带压管路仍只能手动操作。
const Yards=preload("res://raid/yards.gd")
const Roads=preload("res://raid/avenues.gd")
const Run=preload("res://raid/run.gd")
const Routes=preload("res://raid/wing_routes.gd")
const PARTS:=["print","keel","relay","platform","flies","cinema"]
const AXE_POINTS:=["print","platform","flies",Routes.CART]
const RANGE_X:=43.
static func valid(data:Variant,yards:Dictionary) -> bool:
	if not data is Dictionary: return false
	for id in data:
		if not PARTS.has(id) or not data[id] is bool or not data[id]: return false
		var progress=yards.get(id)
		if typeof(progress) not in [TYPE_FLOAT,TYPE_INT] or progress!=Yards.SITES[id].work.size(): return false
	return true

static func _target(s) -> Dictionary:
	var run=s.run
	var h=s.harbor
	if not run.untimed or not run.active(s) or not h.roaming or h.area!="street": return {}
	if h.trail.road.is_empty() and h.trail.at!=Routes.PAIRS[Routes.CART][1]: return {}
	var encounter=run.encounter
	if run.slip>0. or run.shaken>0. or encounter.cycle!="" or not encounter.target.is_empty(): return {}
	# 不拦截遭遇、连招和射程内刚走进来的目标。
	if run.nearby(s.feet.x,s.level,encounter.firearm_reach(s)): return {}
	var row:Dictionary
	if h.trail.road.is_empty():
		row=Routes.catch_at(s)
		if not row: return {}
	else:
		row=Yards.station(s,h.trail.road.index)
		if row.is_empty() or not row.ready or not PARTS.has(row.key) or row.level!=s.level: return {}
	if absf(s.feet.x-row.x)>RANGE_X or absf(s.feet.y-(765.-150.*s.level))>2.: return {}
	return row

# 只在武器确实能碰到当前轴销时说明不可逆的本地后果。远端的原箱仍在原处。
static func risk(s)->String:
	var row:=_target(s)
	if not row or row.key not in PARTS: return ""
	var axe:bool=s.run.encounter.axe(s) and row.key in AXE_POINTS
	if not axe and (not s.run.encounter.armed(s) or s.carried("pellet").is_empty()): return ""
	var rope:="三号索" if Yards.SITES[row.key].watch==17 else "一号索"
	return "轴销一断，这头就拉不动%s了。"%rope

func press(game) -> bool:
	var s=game.s
	var row:=_target(s)
	if row.is_empty() or game.world.stair or game.world.goal!="": return false
	var axe:bool=s.run.encounter.axe(s) and row.key in AXE_POINTS
	var ammo:Dictionary=s.carried("pellet")
	# 现场按一下即执行。无可用工具时不扣费、不报解法，也不转给别的目标。
	if not axe and (not s.run.encounter.armed(s) or ammo.is_empty()): return true
	var t=s.harbor.trail
	if not axe: s.inv.remove(ammo.id)
	preload("res://pack/field_gear.gd").spend(s.inv,"武器","fire_axe" if axe else "slug_pistol")
	if row.key==Routes.CART:
		t.opened[Routes.CART]=Routes.BROKEN
		s.day.record("落料桥上，回空料车的卡扣断了。")
	else:
		t.settings.erase(row.key)
		t.yards[row.key]=Yards.SITES[row.key].work.size()
		t.breaches[row.key]=true
	s.changed()
	var run=s.run
	# 命中和耗弹在同一次提交。沿用原有开火与回稳姿势，读档不会再次调用对人命中。
	run.encounter.cycle="chop" if axe else "shot"
	run.encounter.time=run.encounter.CONTACT.chop if axe else 0.
	run.encounter.landed=true
	run.pulse_dir=1 if s.feet.x<=row.x else -1
	run.pulse_floor=s.level
	run.flare=run.FLASH
	run.flare_from=s.feet+Vector2(run.pulse_dir*31.,-68.)
	run.noise(row.x,row.level,780.)
	if row.key!=Routes.CART: _alert_watch(s,Yards.SITES[row.key])
	game.world.facing=run.pulse_dir
	game.world.refresh()
	game.checkpoint()
	return true

static func _alert_watch(s,site:Dictionary) -> void:
	# 机关紧挨岗哨，声响沿通廊传到相邻街段。复用该段原有巡逻记录，
	# 只让守卫调查声音传来的路口，不追踪玩家，也不把已离场的守卫叫回来。
	var h=s.harbor
	var index:int=site.stop*Roads.SPAN+site.watch
	var slot:=Roads.key({"road":{"line":site.line,"index":index}})
	var level:int=h.TrailRun.Decks.street(s)
	var adjacent:=Run.new()
	adjacent.prepare(480,[780,1],[level],h.patrols.get(slot,[]),true)
	var edge:=Roads.BASE if index>h.trail.road.index else Roads.BASE+Roads.WIDTH
	for guard in adjacent.patrols:
		Run.Patrol.hear(guard,edge,level,Roads.WIDTH)
	h.patrols[slot]=adjacent.patrols
