extends RefCounted
## 楼内捷径。背面插销可常开，正面靠现场条件借道，不替玩家开闩。
const Gear=preload("res://pack/field_gear.gd")
const Landed=preload("res://shop/landed_goods.gd")
const LIGHT_LIMIT:=6000
const CART:="mill_inside"
const BROKEN:="cut"
const DRAIN:="trail_sewer_link"
const CHAIN:="trail_chain"
const CHUTE:="trail_dorm_clinic"
const WORN_PATHS:=[CHAIN,DRAIN,CHUTE]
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

# 西潮时优先穿靴蹚水。长雨衣能扎住裤脚，包里的衣物和普通雨衣都不能替代。
static func _worn_for_water(s) -> Dictionary:
	if Gear.ready(s.inv,"脚部","boots"): return Gear.worn(s.inv,"脚部")
	var coat:=Gear.worn(s.inv,"躯干")
	return coat if coat.get("printed",false) and Gear.ready(s.inv,"躯干","raincoat") else {}

static func wade_offer(s) -> Dictionary:
	var h=s.harbor
	if h.tide(s.day.day)!="west" or not s.run.active(s) or s.run.carrying() or s.run.shaken>0. or s.run.slip>0.: return {}
	var gate:Dictionary=h.trail.gates().get(DRAIN,{})
	if gate.get("latch")!="sewer_inside" or not available(s,gate): return {}
	if not h._close(s,gate.x,h.TrailRun.Layout.floor_at(h.trail.at,gate)): return {}
	var piece:=_worn_for_water(s)
	var n:=Gear.left(piece)
	return {"action":"wade/%d/%s/%d"%[s.day.day,piece.id,n],"left":n,"kind":piece.kind,
		"slot":"脚部" if piece.kind=="boots" else "躯干","name":Landed.title(piece,s.inv.info(piece.kind).name)}

# 短按看手上这件的磨损。换了同款也要松开重抓，不能沿用旧手势。
static func wear_offer(s,id:String)->Dictionary:
	if id not in WORN_PATHS: return {}
	if id==DRAIN: return wade_offer(s)
	var h=s.harbor
	if not s.run.active(s) or s.run.carrying() or s.run.shaken>0. or s.run.slip>0.: return {}
	var gate:Dictionary=h.trail.gates().get(id,{})
	if gate.get("latch","")!=("anchor" if id==CHAIN else "dorm_inside") or not available(s,gate): return {}
	if not h._close(s,gate.x,h.TrailRun.Layout.floor_at(h.trail.at,gate)): return {}
	var glove:=Gear.worn(s.inv,"手套")
	var n:=Gear.left(glove)
	return {"action":"grip/%s/%d/%s/%d"%[gate.latch,s.day.day,glove.id,n],"left":n,"kind":glove.kind,
		"slot":"手套","name":Landed.title(glove,s.inv.info(glove.kind).name)}

static func available(s,gate:Dictionary) -> bool:
	if gate.hidden or gate.usable: return false
	var h=s.harbor
	var t=h.trail
	if gate.latch=="tram":
		return t.at=="pump" and gate.dest=="booth" and h.area=="street" and h.roaming and not t.road and not s.run.carrying() and preload("res://raid/dynamo.gd").carried(s)!=""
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
			return tide=="low" or (tide=="west" and not _worn_for_water(s).is_empty())
		"salon_inside": return t.People._contract(s)
		"tower_inside": return h.searched.has("relay_lit")
	return false

static func pass_once(s,gate:Dictionary,action:="") -> bool:
	if not available(s,gate): return false
	var h=s.harbor
	if not h._close(s,gate.x,h.TrailRun.Layout.floor_at(h.trail.at,gate)): return false
	match gate.latch:
		"tram": return action!="" and action==preload("res://raid/dynamo.gd").action(s)
		"dorm_inside","anchor":
			var use:=wear_offer(s,"trail_"+gate.dest)
			return not use.is_empty() and action==use.action and Gear.spend(s.inv,use.slot,use.kind)
		"sewer_inside":
			if h.tide(s.day.day)=="low": return action==""
			var offer:=wade_offer(s)
			return not offer.is_empty() and action==offer.action and Gear.spend(s.inv,offer.slot,offer.kind)
	return true
