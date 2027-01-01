extends RefCounted
## 箱底的封条随当地补货。锁开后仍要翻找原件，工具完好留在包中。
const Grade=preload("res://raid/find_grade.gd")
const ORIGIN:=" · 铅封夹层"
const DAILY:=["pump","silo","relay","annex","underlight"]
const HIDDEN:=["villa_secret","mill_secret","salon_secret","tower_secret"]
# 每组只有一处押货。人从到达街段起就在岗，开箱不会凭空刷人。
const POSTS:=[["sluice","crane"],["tunnel","plaza"],["beacon","roofbar"]]
# 双封下的普通货从当班用料和私存物里出。锁眼尚在时就已决定，
# 搬走表层的货、把同名物塞回去都不能改变它。
const RESERVE:={
	"sluice":["fitting","pipe","seal","coil"],
	"crane":["fitting","seal","electronic","insulation"],
	"tunnel":["test_cell","coil","coffee","bulb"],
	"plaza":["watch","flask","coffee","oilskin"],
	"beacon":["test_cell","coil","seal","bulb"],
	"roofbar":["flask","coffee","watch","oilskin"],
	"villa_secret":["watch","clock","bulb","test_cell"],
	"mill_secret":["fitting","seal","coil","insulation"],
	"salon_secret":["watch","coffee","clock","oilskin"],
	"tower_secret":["electronic","fitting","cell","seal"]
}

static func eligible(loc:String) -> bool:
	if not loc.begins_with("trail_box_"): return false
	var at:=loc.trim_prefix("trail_box_")
	if at in DAILY or at in HIDDEN: return true
	for pair in POSTS:
		if at in pair: return true
	return false

static func posted(seed_value:int,day:int,at:String) -> bool:
	for pair in POSTS:
		if at in pair:
			return pair[posmod(hash("押货/%d/%s"%[seed_value,pair[0]])+day,2)]==at
	return false

static func guarded(s,loc:String) -> bool:
	return loc.begins_with("trail_box_") and posted(s.draw_seed,s.day.day,loc.trim_prefix("trail_box_"))

static func double_lock(s,loc:String) -> bool:
	return guarded(s,loc) or loc.trim_prefix("trail_box_") in HIDDEN

static func stock(s,loc:String) -> String:
	if not eligible(loc): return ""
	var at:=loc.trim_prefix("trail_box_")
	var seal:="sealed" if at in DAILY or at in HIDDEN or guarded(s,loc) else ""
	for item in s.inv.list_at(loc):
		# 上次落下的原件仍在，不能再从它底下抽出第二件。
		if item.origin.ends_with(ORIGIN):
			seal="open"
			break
	return seal

static func valid(seals:Dictionary,dates:Dictionary) -> bool:
	for loc in dates:
		if eligible(loc) and not seals.has(loc): return false
	for loc in seals:
		if not dates.has(loc) or not eligible(loc) or seals[loc] not in ["","sealed","open"]: return false
	return true

static func consistent(s) -> bool:
	var t=s.harbor.trail
	for loc in t.seals:
		var at:String=loc.trim_prefix("trail_box_")
		var expected:bool=at in DAILY or at in HIDDEN or posted(s.draw_seed,t.stamps[loc],at)
		if t.seals[loc]!="open" and (t.seals[loc]=="sealed")!=expected: return false
	# 原件还在箱里、包里或被击落，不能把封条改回完好来重开。
	for item in s.inv.items.values():
		if not item.origin.ends_with(ORIGIN): continue
		var home:String=item.home if item.home!="" else item.loc
		if eligible(home) and t.seals.get(home)!="open": return false
	return true

static func state(s,loc:String) -> String:
	if not s or not s.harbor.roaming or s.harbor.area!="street" or s.flow.stage!="trading": return ""
	var t=s.harbor.trail
	if t.road or t.current().bin!=loc or t.stamps.get(loc)!=s.day.day: return ""
	return t.seals.get(loc,"")

static func chance(at:String) -> int:
	if at in HIDDEN: return 16
	if at=="pump": return 4
	if at in DAILY: return 8
	return 12

static func draw(seed_value:int,date:int,at:String,zone:String) -> Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("铅封/%d/%d/%s"%[seed_value,date,at])
	var roll:=rng.randi_range(0,99)
	var pool:Array
	if roll<chance(at):
		match zone:
			"lanes": pool=["harbor_compass"]
			"works": pool=["tide_chronometer"]
			"signal": pool=["pilot_lantern"]
			"harbor": pool=["pilot_lantern","harbor_compass"]
			_: pool=["tide_chronometer","harbor_compass"]
	elif roll<chance(at)+10:
		pool=["industrial_part","musicbox","glass_ship"] if at!="pump" else ["clock","watch","coil"]
	elif roll<54:
		pool=["electronic","filter","seal","spring","coil"]
	else:
		pool=RESERVE.get(at,["wire","screw","tin","lens"])
	var kind:String=pool[rng.randi_range(0,pool.size()-1)]
	return {"kind":kind,"q":rng.randi_range(75 if Grade.is_red(kind) else 45,98)}

static func available(s,loc:String) -> bool:
	if state(s,loc)!="sealed" or not s.run.active(s) or s.run.carrying() or s.run.shaken>0.: return false
	var t=s.harbor.trail
	if s.inv.field.departed!=s.day.day or not s.harbor._close(s,t.current().box,s.harbor.TrailRun.Layout.sections[t.at].box): return false
	for item in s.inv.list_at(loc):
		if not s.inv.field.sources.has(item.id) and not s.inv.field.protected.has(item.id) and s.inv.field.examined.get(item.id,0.)<1.: return false
	return true

static func pry(s,loc:String) -> String:
	if not s.can_pick() or not available(s,loc): return "夹层仍锁着。"
	var row:Dictionary=s.harbor.trail.current()
	var find:=draw(s.draw_seed,s.day.day,row.id,row.zone)
	var uid:String=s.inv.add(find.kind,loc,find.q,row.name+ORIGIN)
	if uid=="": return "箱里太挤，挪出一块空位再撬。"
	s.harbor.trail.seals[loc]="open"
	s.inv.field.examined[uid]=0.
	s.skills.practice("pick")
	s.run.noise(s.feet.x,s.level,1100.)
	s.day.record("%s · 夹层锁开了。"%row.name)
	return ""
