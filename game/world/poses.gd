extends RefCounted
## 共用帧表。鞋底轴是每个 384×512 单元内的局部坐标，翻转由视图执行。

const PEOPLE := 0
const WALK := 1
const TURN := 2
const CROWD := 3
const SHEETS := [
	preload("res://art/people.png"), preload("res://art/stride.png"),
	preload("res://art/return.png"), preload("res://art/residents.png")
]
const CELL := Vector2(384,512)
const FEET := [
	[Vector2(199,481),Vector2(171,482),Vector2(173,480),Vector2(212,481),
		Vector2(176,479),Vector2(166,476),Vector2(160,474),Vector2(125,479)],
	[Vector2(202,478),Vector2(199,479),Vector2(201,479),Vector2(195,480),
		Vector2(191,481),Vector2(189,484),Vector2(142,484),Vector2(164,485)],
	[Vector2(204,483),Vector2(199,480),Vector2(200,481),Vector2(194,481),
		Vector2(193,488),Vector2(189,488),Vector2(144,484),Vector2(160,481)],
	[Vector2(175,485),Vector2(174,482),Vector2(178,482),Vector2(119,485),
		Vector2(172,483),Vector2(164,483),Vector2(173,483),Vector2(105,483)]
]
# 着地、支撑、摆腿、过渡，两侧交替。每项指向一幅独立动作画。
const GAIT := [[WALK,0],[WALK,1],[TURN,0],[TURN,1],[WALK,2],[WALK,3],[TURN,3],[TURN,2]]
const GUEST_GAIT := [1,0,2,0]

static func sample(role: String, phase: String, stride: float, facing: int) -> Dictionary:
	var beat := floori(fposmod(stride,1.0)*8.0)
	var sheet := PEOPLE
	var index := 0
	var flip := facing>0
	var tint := Color.WHITE
	if role=="keeper":
		if phase=="idle":
			return {"tex":preload("res://art/keeper_study.png"),"crop":Rect2(0,0,384,512),"foot":Vector2(193,487),"flip":flip,"tint":Color.WHITE}
		match phase:
			"walk":
				sheet = GAIT[beat][0]
				index = GAIT[beat][1]
			"in","out":
				sheet = WALK if phase=="in" else TURN
				index = 4+((beat>>1)%2)
				flip = beat>=4
			"up","down":
				sheet = WALK if phase=="up" else TURN
				index = 6+((beat>>1)%2)
				flip = facing<0
			"reach": index = 3
		# 过渡图集的面部及衣料比主图亮，减轻交替帧的亮度跳变。
		if sheet==TURN: tint = Color(0.79,0.81,0.84)
		elif sheet==PEOPLE: tint = Color(1.14,1.16,1.17)
	else:
		sheet = PEOPLE if role=="tao" else CROWD
		index = 0 if role in ["vendor","patrol"] else 4
		if phase=="reach": index += 3
		elif phase=="walk": index += GUEST_GAIT[beat>>1]
		flip = facing<0
		if role=="patrol": tint = Color(0.77,0.91,1.03)
	var origin := Vector2(index%4,index>>2)*CELL
	return {"tex":SHEETS[sheet],"crop":Rect2(origin,CELL),"foot":FEET[sheet][index],"flip":flip,"tint":tint}
