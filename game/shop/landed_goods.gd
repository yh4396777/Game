extends RefCounted
## 拆取与普通箱柜共用。耗损由本趟成功过门的原件承担，接手、放回、撤回都不结算。
const CORE:=["cloth","cord","wood","plank","metal","fitting","screw","spring","wire","lens","tin",
	"cell","bulb","coil","filter","soap","seal","insulation","wax","oilskin","electronic","industrial_part","pipe","dynamo"]
const SLUICE:="trail_box_sluice"
const SOURCE:="分洪闸 · 值班柜"
const MOBILE:="分洪闸 · 改装机"
const BERTH:="trail_box_berth"
const BRAID:="系缆手套"
const PRINT_BIN:="waybox_0_46"
const PRINT_SOURCE:="印花作坊 · 三号索"
const PRINT_CLOTH:="蓝印油布"
const PRINT_COAT:="蓝印长雨衣"

static func lined(bag_tier:int) -> bool:
	return bag_tier>=1

static func kept_quality(item:Dictionary,bag_tier:=0) -> int:
	var q:=int(item.get("q",0))
	if lined(bag_tier) or item.get("kind") not in CORE or item.has("landed_from"): return q
	return maxi(1,floori(q*.90))

static func land(s) -> int:
	var count:=0
	for raw in s.inv.pending_loot():
		if raw.kind not in CORE or raw.has("landed_from") or not s.inv.Field.is_box(raw.home): continue
		var item:Dictionary=s.inv.items[raw.id]
		item.q=kept_quality(raw,s.inv.bag_tier)
		item.landed_from=raw.home
		count+=1
	return count

static func special_cord(item:Dictionary) -> bool:
	return item.get("kind")=="cord" and item.get("landed_from")==BERTH

static func special_oilskin(item:Dictionary) -> bool:
	return item.get("kind")=="oilskin" and item.get("landed_from")==PRINT_BIN

static func title(item:Dictionary,ordinary:String) -> String:
	if item.get("printed",false): return PRINT_COAT
	if special_oilskin(item) or item.get("origin")==PRINT_SOURCE and item.get("kind")=="oilskin": return PRINT_CLOTH
	if item.get("braided",false): return BRAID
	# 栓在桩上、拆下在途和带回是同一根绳。做手套仍须由 special_cord 核对收货来处。
	if special_cord(item) or item.get("kind")=="cord" and (item.get("loc")==BERTH or item.get("home")==BERTH): return "系缆绳"
	return ordinary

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
		if item.kind=="dynamo" and (source!=SLUICE or item.origin!=SOURCE): return false
		if source==BERTH and item.kind!="cord": return false
		if source==PRINT_BIN and (item.kind!="oilskin" or item.origin!=PRINT_SOURCE): return false
	if item.origin==SOURCE and item.kind!="dynamo": return false
	if item.kind=="field_dynamo" and item.origin!=MOBILE and item.has("material"): return false
	if item.origin==MOBILE and (item.kind!="field_dynamo" or not item.has("material")): return false
	if item.origin==PRINT_SOURCE:
		if item.kind!="oilskin" or (not special_oilskin(item) and item.get("home")!=PRINT_BIN and item.loc!=PRINT_BIN): return false
	if item.has("printed") and (not item.printed is bool or not item.printed or item.kind!="raincoat" or item.origin!=PRINT_COAT or item.has("sewn")): return false
	if item.origin==PRINT_COAT and not item.has("printed"): return false
	if item.has("braided") and (not item.braided is bool or not item.braided or item.kind!="gloves" or item.origin!=BRAID): return false
	return item.origin!=BRAID or item.has("braided")
