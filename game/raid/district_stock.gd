extends RefCounted
## 补货时才抽一次夹藏物。保留本地日用品、定量餐水和剧情货原来的投放顺序。
const Field=preload("res://raid/field_stock.gd")
const Lids=preload("res://raid/receptacles.gd")
const Grade=preload("res://raid/find_grade.gd")
const Trail=Field.Trail
const AREAS:={"apartment":"lanes","street":"harbor","ferry":"harbor","depot":"harbor","factory":"works",
	"office":"heights","subway":"market","scrapyard":"works","fringe":"signal","club":"heights"}
# 每万次补货的红货基础次数；柜型和用途取整数比例。第二项是夹层发现普通地方货的次数。
const LOCAL:={
	"lanes":[20,540,["clock","umbrella","watch"],["harbor_compass"]],
	"harbor":[52,810,["flask","gloves","lantern"],["pilot_lantern","harbor_compass"]],
	"works":[44,930,["coil","electronic","industrial_part"],["tide_chronometer"]],
	"market":[62,1080,["pocket_radio","watch","musicbox"],["harbor_compass","tide_chronometer"]],
	"heights":[100,1370,["watch","musicbox","glass_ship"],["tide_chronometer","harbor_compass"]],
	"signal":[86,840,["compass","lens","lantern"],["pilot_lantern"]]
}
const USE:={"parcel":45,"bin":12,"crate":80,"locker":115,"safe":220}
const PURPOSE:={
	"closet":65,"tools":30,"locker":95,"galley":30,"vault":280,"office":210,"sealed":245,
	"trail_box_villa_secret":500,"trail_box_salon_secret":260,"trail_box_tower_secret":230,
	"trail_box_sewer_store":16,"trail_box_sewer_secret":80,"trail_box_dorm_secret":110,
	"trail_box_mill_secret":175
}
const EXCLUDED:=["fridge","cold","relief","tank","shipment","manifest","trunk","shore","trail_box_laundry","waybox_0_46","trail_box_berth"]
const DRAIN:=["spring","wire","coil","fitting"]
const CONTENTS:={
	"galley":["cup","flask","coffee"],"closet":["cloth","gloves","umbrella"],"tools":["spring","coil","fitting"],
	"trail_box_salon_store":["wine","coffee","cup"],"trail_box_villa_store":["gloves","lens","cord"],
	"trail_box_dorm_store":["gloves","cap","boots"],"trail_box_rooftank":["pipe","seal","fitting"]
}

static func district(loc:String) -> String:
	if Field.ROOMS.has(loc): return AREAS[Field.ROOMS[loc]]
	if Trail.Roads.BINS.has(loc):
		var line:int=Trail.Roads.BINS[loc]
		var side:=int(loc.get_slice("_",2).to_int()>=Trail.Roads.COUNT/2)
		return Trail.SEGMENTS[Trail.Roads.LINKS[line][side]].zone
	if Trail.BINS.has(loc): return Trail.SEGMENTS[Trail.BINS[loc]].zone
	return ""

static func rate(loc:String) -> int:
	var zone:=district(loc)
	if zone=="" or loc in EXCLUDED or CONTENTS.has(loc): return 0
	var factor:int=PURPOSE.get(loc,USE.get(Lids.kind(loc),0))
	if Lids.style(loc)=="manhole": factor=23
	return roundi(float(LOCAL[zone][0])*factor*.01)

static func draw(seed_value:int,date:int,loc:String) -> String:
	var red:=rate(loc)
	if red==0 and not CONTENTS.has(loc): return ""
	var data:Array=LOCAL[district(loc)]
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("夹层/%d/%d/%s"%[seed_value,date,loc])
	var roll:=rng.randi_range(0,9999)
	var below:=Lids.style(loc)=="manhole" or loc.begins_with("trail_box_sewer_")
	var pool:Array=["harbor_compass"] if below else data[3]
	if CONTENTS.has(loc):
		if roll>=data[1]: return ""
		pool=CONTENTS[loc]
	elif roll>=red:
		var factor:float=clampf(float(red)/data[0],.25,1.6)
		if roll>=red+roundi(data[1]*factor): return ""
		pool=DRAIN if below else data[2]
	return pool[rng.randi_range(0,pool.size()-1)]

static func extra(s,loc:String,date:int,planned:Array=[]) -> String:
	if not s.flow.modern or s.flow.stage!="trading": return ""
	var kind:=draw(s.draw_seed,date,loc)
	if kind=="" or kind in planned: return ""
	for item in s.inv.items.values():
		if item.loc!=loc and item.home!=loc: continue
		if item.kind==kind or Grade.is_red(item.kind): return ""
	return kind

static func stock(s,loc:String,date:int,source:String) -> void:
	var kind:=extra(s,loc,date)
	if kind=="" or s.inv.list_at(loc).is_empty(): return
	if Field.Night.INDEX.outputs.has(loc) and s.inv.info(kind).shape.count("1")>=s.inv.capacity(loc)-s.inv.occupied(loc).size(): return
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("封存/%d/%d/%s"%[s.draw_seed,date,loc])
	var q:int=s.harbor.quality(rng,Field.ROOMS[loc]) if Field.ROOMS.has(loc) else s.harbor.quality_for_risk(rng,Trail.stock_risk(loc))
	s.inv.add(kind,loc,q,source)
