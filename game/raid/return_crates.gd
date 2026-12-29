extends RefCounted
## 当日收货即有箱要还。不增第二本账，不占用或改写长街站点。
const STOP:=427
const DRIVER:=511
const FLOOR:=0
const PLACE:="return_crates"
const RIDE:="ride_crates"

static func waiting(s)->bool:
	if not s.flow.modern or s.flow.stage!="trading" or not s.away(): return false
	var h=s.harbor
	return h.roaming and h.area=="street" and h.trail.at=="drydock" and h.trail.road.is_empty() \
		and s.facilities.production.bakery.received_today(s)

static func beside(s)->bool:
	return waiting(s) and s.harbor._close(s,STOP,FLOOR) and s.run.active(s) and not s.run.carrying()

static func ticket(s)->Array:
	if not beside(s): return []
	var b=s.facilities.production.bakery
	return [s.day.day,b.trips,b.count,b.source]

static func board(s,seen:Array)->String:
	if seen.is_empty() or ticket(s)!=seen or not s.harbor.trail.People.can_talk(s): return ""
	s.day.record("干船坞的伙房车还箱子，捎了我一程。")
	return s.finish(true)
