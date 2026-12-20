extends RefCounted
## The opening month uses the authored calendar. Later weeks alternate a
## supplier disruption and a neighbourhood event. The day, seed and the
## forecast determine the result even when an unloaded bin catches up.
const Climate=preload("res://world/climate.gd")
const FIRST:=31
const BLOCK:=7
const SUPPLY:=["water","strike","shutdown"]
const NEIGHBOURS:=["festival","layoffs","protest"]
const TEXT:={
	"water":"港口水管又漏了，几条街排队接水。",
	"strike":"码头装卸班停工，港口的货要晚到。",
	"shutdown":"南厂检修停产，工业件限供。",
	"festival":"沿街摆起夜摊，果汁和冷饮走俏。",
	"layoffs":"企业又在裁员，工人收紧了开支。",
	"protest":"日用品涨价，旧街居民堵在路口抗议。",
}

static func outlook(date:int,city_seed:int)->Dictionary:
	if date<FIRST: return {}
	var block:=floori((date-FIRST)/float(BLOCK))
	var week:=FIRST+BLOCK*block
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("港区/%d/%d"%[city_seed,block])
	var start:=week+rng.randi_range(0,3)
	var end:=start+rng.randi_range(1,2)
	var reports:={}
	# A weather bulletin is only issued when all three days in the forecast
	# are wet. Never force rain to agree with an unrelated event roll.
	for first in range(maxi(FIRST,date-2),date+1):
		if not _wet(first,city_seed) or _wet(first-1,city_seed): continue
		if _wet(first+1,city_seed) and _wet(first+2,city_seed):
			reports.rain={"start":first,"end":first+2,"text":"雨带滞留，港湾街接连三天有雨。"}
			break
	if date>=start and date<=end:
		var pool:Array=SUPPLY if block%2==0 else NEIGHBOURS
		var kind:String=pool[rng.randi_range(0,pool.size()-1)]
		reports[kind]={"start":start,"end":end,"text":TEXT[kind]}
	return reports

static func _wet(date:int,city_seed:int)->bool:
	return Climate.forecast(date,city_seed) in ["雨天","暴雨"]
