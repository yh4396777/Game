extends RefCounted
## 距离以当前场景的脚点坐标计。一个周期从左脚着地到下次左脚着地。
const WALK := 0
const RUN := 1
const SPRINT := 2
const PERIOD := 1.5
const CYCLE := 76.5
const RUN_CYCLE := 154.
const RUN_SPEED := 332.
const QUIET_CYCLE := 74.
const QUIET_SPEED := 82.
const FIELD_WALK:=118.
const FIELD_CYCLE:=96.

# 铺子里是踱步，带罐后提步。静步优先于任何速度键，动作仍按脚的实际位移推进。
static func brisk(s,mode:int,sneak:bool)->bool:
	return mode==WALK and not sneak and s.harbor.roaming and s.flow.stage=="trading"

static func travel_speed(s,mode:int,sneak:bool,walk_cycle:=CYCLE,run_speed:=RUN_SPEED)->float:
	if brisk(s,mode,sneak): return FIELD_WALK*walk_cycle/CYCLE
	return speed(mode,sneak,walk_cycle,run_speed)

static func cycle(mode:int,sneak:bool,walk_cycle:=CYCLE,run_cycle:=RUN_CYCLE) -> float:
	if sneak: return walk_cycle*QUIET_CYCLE/CYCLE
	if mode==WALK: return walk_cycle
	return run_cycle*(1.12 if mode==SPRINT else 1.)

static func speed(mode:int,sneak:bool,walk_cycle:=CYCLE,run_speed:=RUN_SPEED) -> float:
	if sneak: return walk_cycle*QUIET_SPEED/CYCLE
	if mode==WALK: return walk_cycle/PERIOD
	return run_speed*(1.25 if mode==SPRINT else 1.)

static func start(facing:int) -> float:
	# 站姿前脚承重，另一只脚从身后迈出。
	return .25 if facing>0 else .75
