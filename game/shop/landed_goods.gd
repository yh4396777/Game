extends RefCounted
## 拆取与普通箱柜共用。耗损由本趟成功过门的原件承担，接手、放回、撤回都不结算。
const CORE:=["cloth","cord","wood","plank","metal","fitting","screw","spring","wire","lens","tin",
	"cell","bulb","coil","filter","soap","seal","insulation","wax","oilskin","electronic","industrial_part","pipe"]
const BERTH:="trail_box_berth"
const BRAID:="系缆手套"

static func kept_quality(item:Dictionary) -> int:
	var q:=int(item.get("q",0))
	if item.get("kind") not in CORE or item.has("landed_from"): return q
	return maxi(1,floori(q*.90))

static func land(s) -> int:
	var count:=0
	for raw in s.inv.pending_loot():
		if raw.kind not in CORE or raw.has("landed_from") or not s.inv.Field.is_box(raw.home): continue
		var item:Dictionary=s.inv.items[raw.id]
		item.q=kept_quality(raw)
		item.landed_from=raw.home
		count+=1
	return count

static func special_cord(item:Dictionary) -> bool:
	return item.get("kind")=="cord" and item.get("landed_from")==BERTH

static func hawser(s) -> String:
	for item in stock(s):
		if special_cord(item): return item.id
	return ""

static func stock(s) -> Array:
	if not s.flow.modern or s.flow.stage!="trading" or s.away(): return []
	var items:=[]
	for item in s.inv.items.values():
		if item.has("landed_from") and item.home=="" and s.inv.is_owned_location(item.loc): items.append(item)
	return items

static func valid(item:Dictionary,field) -> bool:
	if item.has("landed_from"):
		var source=item.landed_from
		if item.kind not in CORE or not source is String or not field.is_box(source): return false
		if source==BERTH and item.kind!="cord": return false
	if item.has("braided") and (not item.braided is bool or not item.braided or item.kind!="gloves" or item.origin!=BRAID): return false
	return item.origin!=BRAID or item.has("braided")
