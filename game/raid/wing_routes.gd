extends RefCounted
## 楼内捷径。背面插销可常开，正面靠现场条件借道，不替玩家开闩。
const Gear=preload("res://pack/field_gear.gd")
const LIGHT_LIMIT:=6000
const CART:="mill_inside"
const BROKEN:="cut"
const PAIRS:={
	"villa_inside":["villa_roof","villa_entry"],
	"dorm_inside":["dorm_clinic","dorm_watch"],
	"mill_inside":["mill_slag","mill_press"],
	"sewer_inside":["sewer_link","sewer_store"],
	"salon_inside":["salon_gallery","salon_cellar"],
	"tower_inside":["tower_roof","tower_entry"]
}

static func catch_at(s) -> Dictionary:
	var t=s.harbor.trail
	if t.at!=PAIRS[CART][1] or t.opened.has(CART) or s.run.carrying(): return {}
	var gate:Dictionary=t.gates()["trail_"+PAIRS[CART][0]]
	var floor_id:int=s.harbor.TrailRun.Layout.floor_at(t.at,gate)
	return {"key":CART,"x":gate.x,"level":floor_id} if s.level==floor_id else {}

static func available(s,gate:Dictionary) -> bool:
	if gate.hidden or gate.usable: return false
	var h=s.harbor
	var t=h.trail
	if gate.latch=="anchor":
		return t.at=="pump" and gate.dest=="chain" and h.area=="street" and h.roaming and not t.road and Gear.ready(s.inv,"手套","gloves") and Gear.worn(s.inv,"手套").get("braided",false)
	if not PAIRS.has(gate.latch): return false
	var ends:Array=PAIRS[gate.latch]
	if t.at!=ends[1] or gate.dest!=ends[0] or h.area!="street" or not h.roaming or t.road: return false
	match gate.latch:
		"villa_inside": return s.inv.weight()<=LIGHT_LIMIT
		"dorm_inside": return Gear.ready(s.inv,"手套","gloves")
		"mill_inside":
			var it:Dictionary=s.inv.items.get(s.inv.held,{})
			return it.get("loc")=="bag" and it.kind in ["fitting","metal","plank"]
		"sewer_inside":
			var tide:String=h.tide(s.day.day)
			return tide=="low" or (tide=="west" and Gear.ready(s.inv,"脚部","boots"))
		"salon_inside": return t.People._contract(s)
		"tower_inside": return h.searched.has("relay_lit")
	return false

static func pass_once(s,gate:Dictionary) -> bool:
	if not available(s,gate): return false
	var h=s.harbor
	if not h._close(s,gate.x,h.TrailRun.Layout.floor_at(h.trail.at,gate)): return false
	match gate.latch:
		"dorm_inside","anchor": return Gear.spend(s.inv,"手套","gloves")
		"sewer_inside":
			if h.tide(s.day.day)!="low": return Gear.spend(s.inv,"脚部","boots")
	return true
