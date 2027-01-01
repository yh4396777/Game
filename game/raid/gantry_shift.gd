extends RefCounted
## 检修班一趟带齐两只接触器的用料，收工后才给天车送试车电。沿用整趟夜探的时钟。
const SPANS:=["turntable","forge","crane","gantry","spool","mill_link","mill_hall","mill_watch","mill_roof","mill_gallery"]
const PERIOD:=6.4
const RISE:=.65
const COAST:=3.5
const STOP:=4.2
const RADIUS:=.38
const LIGHT_GAIN:=.32

static func received(s)->bool:
	var book=s.flow.counter_book
	return s.flow.modern and s.flow.stage=="trading" and book.credited_day==s.day.day and book.crew_kits>=2

static func present(s)->bool:
	if not received(s) or not s.away() or not s.harbor.roaming or s.harbor.area!="street": return false
	var trail=s.harbor.trail
	return trail.road.is_empty() and trail.at in SPANS and s.run.active(s)

static func phase(s)->float:
	return fposmod(s.run.elapsed_trip,PERIOD)

static func power(t:float)->float:
	return smoothstep(.08,RISE,t)*(1.-smoothstep(COAST,STOP,t))

static func at_case(s,box:String)->float:
	if not present(s) or box!="trail_box_"+s.harbor.trail.at: return 0.
	return power(phase(s))

static func spill(s)->float:
	# 起重机在桥架上往复。与柜门相隔一段的墙面也会接到余光。
	return 1. if s.harbor.trail.at in ["crane","gantry","mill_link","mill_hall","mill_roof"] else .74
