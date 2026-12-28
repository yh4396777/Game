extends RefCounted
## 白天的履约和夜里的知情程度各自判定。街坊只进交谈列表，不能被战斗索敌。
static func can_talk(s) -> bool:
	# 人仍在原处。交接、交手或躲闪结束后，玩家可以重新开口。
	var run=s.run
	return run.active(s) and run.encounter.cycle=="" and run.shaken<=0. and run.slip<=0. and not run.danger(s)

static func _served(s,who:String) -> bool:
	var past:Dictionary=s.trade.memories.get(who,{})
	return past.get("last","")=="sold" or past.get("order_result","")=="kept"

static func _worker(s) -> bool:
	var past:Dictionary=s.trade.memories.get("dockworker",{})
	return s.trade.memories.has("dockreturn") or (_served(s,"dockworker") and past.get("kind")=="meal")

static func _contract(s) -> bool:
	for order in s.market.orders:
		if str(order).begins_with("city-club-"): return true
	return false

static func hostile(s) -> bool:
	var h=s.harbor
	var t=h.trail
	if not h.roaming or h.area!="street" or not t.road.is_empty(): return false
	match t.at:
		"mill_watch":
			# 拆机团盯的是烧蚀的工牌，正常进厂与拿到物证是两回事。
			return not _served(s,"engineer") and (int(t.cases.get("mill",0))&1)!=0
		"salon_watch":
			# 收债人只在失窃名单被揭开后堵人。持有管家的在办委托可由员工护送。
			return t.Cases.solved(t.cases.get("salon",0)) and not _contract(s)
	return false

static func patrol(s,base:Array) -> Array:
	var t=s.harbor.trail
	if t.current().has("wing"): return base if hostile(s) else []
	match t.at:
		"photo","signboard": return []
		"silo","drydock","chain":
			if s.harbor.registered or _worker(s): return []
		"relay","underlight","turbine","trestle":
			if s.harbor.searched.has("relay_lit") and t.doors.get("trestle")!="smash": return []
		"forge","crane","spool","gantry","turntable":
			if _served(s,"engineer") and t.doors.get("turntable")!="smash": return []
		"annex","roofbar":
			if _contract(s): return []
	return base

## 仍在岗的人也有不拦路的理由。守门、查声和照顾住户不等于战斗。
static func peaceful(s,level:int) -> bool:
	var h=s.harbor
	if not h.roaming: return false
	var t=h.trail
	if h.area!="street":
		match h.area:
			"apartment","office","subway": return true
			"ferry": return level==1
			"fringe": return h.registered
			"club": return _contract(s) or not t.Cases.solved(t.cases.get("salon",0))
			"factory": return _served(s,"engineer") or (int(t.cases.get("mill",0))&1)==0
			"depot": return level!=2 and (h.registered or _worker(s))
		return false
	if t.road:
		var key:String=h.TrailRun.Yards.find_site(t.road.line,t.road.index)
		if key!="": return not t.breaches.has(key) and key in ["keel","tank","flies","cinema","horn"]
		return t.Roads.name_of(t.road) in ["旧裁缝铺","西侧天桥","宾馆西门","清点棚"]
	match t.at:
		"pump": return t.doors.get("laundry")!="smash"
		"booth","rail","vent": return t.doors.get("loom")!="smash"
		"relay","trestle": return t.doors.get("trestle")!="smash"
		"turntable","forge": return t.doors.get("turntable")!="smash" and (int(t.cases.get("mill",0))&1)==0
		"annex": return not t.Cases.solved(t.cases.get("salon",0))
		"silo": return true
	return false

## 旧街只有明确的设施、货场和封锁口设岗。警铃可工作，但不能凭空喊来一个人。
const POSTS := [
	{"伞骨街":17,"盐仓":49,"海关旧址":17},
	{"清点棚":17,"车床厂":49,"煤栈":17,"西调车场":49},
	{"铸模厂":17,"试车线":17,"南机务段":49},
	{"旧裁缝铺":17,"地磅巷":49,"宾馆西门":49},
	{"西侧天桥":17,"机房北门":49,"海堤哨口":17}
]

static func road_watch(s,line:int,index:int) -> bool:
	var h=s.harbor
	var t=h.trail
	var marker:int=index%t.Roads.SPAN
	if marker not in [17,49]: return false
	var key:String=h.TrailRun.Yards.find_site(line,index)
	if key!="":
		var site:Dictionary=h.TrailRun.Yards.SITES[key]
		if marker!=site.watch: return false
		if t.breaches.has(key): return true
		if t.yards.get(key,0)==site.work.size(): return false
	elif POSTS[line].get(t.Roads.name_of({"line":line,"index":index}),-1)!=marker:
		return false
	match line:
		0: return not _served(s,"tailor")
		1: return not (_worker(s) or h.registered)
		2: return not _served(s,"engineer")
		3: return not _contract(s)
		4: return not h.searched.has("relay_lit")
	return false

static func resident(s) -> Dictionary:
	var h=s.harbor
	var t=h.trail
	if not h.roaming or h.area!="street" or not t.road.is_empty() or hostile(s): return {}
	# 用现有手势与手持物演出。钥匙、票据、无线电都跟来访者的差事走。
	var face:String
	var gesture:String
	var pose:int
	var label:String
	var trust:=false
	match t.at:
		"dorm_watch":
			trust=_worker(s)
			face="dockworker" if trust else "keeper"
			gesture="keel" if trust else "flies"
			label="港口工人" if trust else "宿管"
			pose=1 if trust else 3
		"mill_watch":
			if not _served(s,"engineer"): return {}
			trust=true
			face="engineer"
			gesture="relay"
			pose=2
			label="退休工程师"
		"salon_watch":
			trust=_contract(s)
			face="office"
			gesture="platform"
			pose=2
			label="值夜侍者"
		"tower_watch":
			if not h.searched.has("relay_call"): return {}
			trust=h.searched.has("relay_lit")
			face="notice"
			gesture="aerial"
			pose=4
			label="北岸报务员"
		_: return {}
	var level:int=h.TrailRun.Layout.base(t.at)
	return {"x":705 if t.at in ["mill_watch","tower_watch"] else 867,"level":level,"key":gesture,"line":pose,"face":face,"label":label,"done":trust}

static func talk(s) -> String:
	var p:=resident(s)
	if not p or not can_talk(s) or not s.harbor._close(s,p.x-47,p.level): return ""
	var t=s.harbor.trail
	var wing:String=t.current().wing
	if not p.done:
		match wing:
			"dorm": return "宿管　「夜班的还没领到工钱。床位我给他们留着，你轻点。」"
			"tower": return "北岸报务员　「我这儿只记了六个人。南堤接车的还没报平安。」"
			"salon": return "值夜侍者　「领班刚把客人的寄存簿拿走了。你问我？我还得在这儿干活呢。」"
	var clue:String={
		"dorm":"港口工人　「老雷，丫头还记得你那袋口粮。昨晚我十点进门，半夜点名，两点交班，三个孔一个没少。去领钱，人家说我早签过字了。」",
		"mill":"退休工程师　「老雷？我还去你铺子买过东西。拆机队那边我来讲。出事那晚我守着Ⅲ号泵，水没断。烧的是断水那台。」",
		"salon":"值夜侍者　「管家留了你那张玻璃船的单子，走员工门吧。我看见递名单的人喝了丁香酒。领班下楼以后，我才给Ⅰ号上的酒。」",
		"tower":"北岸报务员　「七人都到了，谢谢你回信。断电以后，只有调到五〇五的那台还能发报。Ⅱ 号机的电池一直在我这儿。」"
	}[wing]
	var state:int=t.cases.get(wing,0)
	if p.face==t.Cases.WITNESS.get(wing) and not (int(t.sources.get(wing,0))&t.Cases.SPOKEN):
		t.sources[wing]=int(t.sources.get(wing,0))|t.Cases.SPOKEN
		t.cases[wing]=state|2
		s.day.record(clue)
	return clue
