extends RefCounted
## 夜探出发时装一次滤罐。跨区换巡逻、开包和读档都不重新装填。
const Filter=preload("res://shop/return_filter.gd")
const BASE:=360.
const BONUS:=float(Filter.EXTRA_SECONDS)

static func active(s) -> bool:
	return s.away() and s.flow.modern and s.flow.stage=="trading" and s.harbor.roaming

static func capacity(s) -> float:
	if active(s): return s.run.air_capacity
	return BASE+BONUS if Filter.available(s)!="" else BASE

static func start(s) -> void:
	if not active(s) or s.run.air_capacity>0.: return
	var id:=Filter.available(s)
	s.run.air_capacity=BASE+BONUS if id!="" and Filter.spend(s,id) else BASE
	s.run.remaining=s.run.air_capacity

static func valid(s) -> bool:
	var run=s.run
	if not active(s): return run.air_capacity==0. and not s.harbor.roaming
	if run.air_capacity!=BASE and run.air_capacity!=BASE+BONUS: return false
	# 开包时巡逻和吊篮继续计时，不能用 elapsed_trip 反推余量。
	return run.remaining>0. and run.remaining<=run.air_capacity
