extends RefCounted
## 夜探出发时装一次滤罐。跨区换巡逻、开包和读档都不重新装填。
const Filter=preload("res://shop/return_filter.gd")
const Locomotion=preload("res://world/locomotion.gd")
const BASE:=105.
const BONUS:=float(Filter.EXTRA_SECONDS)
const FEE:=28
const RUN_RATE:=1.35
const SPRINT_RATE:=1.65

# 第一次带罐出去后才会找摊主换芯，没能带回货也算用过。开店前那趟旧街不算。
static func offered(s)->bool:
	return s.flow.modern and s.flow.stage=="trading" and s.flow.can_leave(s)=="" and s.day.hour>=18 and s.day.hour<22 \
		and s.day.pressure<5 and s.flow.flags.get("sale_days",0)>0 and s.flow.counter_book.night>0 and Filter.available(s)==""

static func cost(s,delta:float,mode:int,moving:bool)->float:
	if not active(s) or delta<=0.: return 0.
	if not moving: return delta
	if mode==Locomotion.SPRINT: return delta*SPRINT_RATE
	if mode==Locomotion.RUN: return delta*RUN_RATE
	return delta

static func active(s) -> bool:
	return s.away() and s.flow.modern and s.flow.stage=="trading" and s.harbor.roaming

static func capacity(s) -> float:
	if active(s): return s.run.air_capacity
	return BASE+BONUS if Filter.available(s)!="" else BASE

static func start(s,paid:=false) -> void:
	if not active(s) or s.run.air_capacity>0.: return
	var extra:=false
	if paid:
		extra=s.day.post(-FEE,"采购","旧街摊换芯","spare_filter",1)
		if extra: s.day.record("旧街摊换了一只滤芯，付了 %d G。"%FEE)
	else:
		var id:=Filter.available(s)
		extra=id!="" and Filter.spend(s,id)
	s.run.air_capacity=BASE+BONUS if extra else BASE
	s.run.remaining=s.run.air_capacity

static func valid(s) -> bool:
	var run=s.run
	if not active(s): return run.air_capacity==0. and not s.harbor.roaming
	if run.air_capacity!=BASE and run.air_capacity!=BASE+BONUS: return false
	# 开包时巡逻和吊篮继续计时，不能用 elapsed_trip 反推余量。
	return run.remaining>0. and run.remaining<=run.air_capacity
