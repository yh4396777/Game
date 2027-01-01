extends RefCounted
## 由真实遭遇的动作推进。只认已发生的动作，不依赖帧数。
const TITLE := {"night":"夜班末曲","boat":"慢船","seat":"空座"}
var marks:=0
var points:=0
var ordinary:=0
var safe:=false
var main:=""
var sub:=""
var wounds:=0
var boxes:=0

static func valid(pair:Array) -> bool:
	return pair.size()==2 and TITLE.has(pair[0]) and TITLE.has(pair[1]) and pair[0]!=pair[1]

func begin(pair:Array,room:bool,amount:=4) -> void:
	main=pair[0] if valid(pair) else ""
	sub=pair[1] if valid(pair) else ""
	marks=maxi(0,amount)
	points=int(main=="seat" and room and marks>0)
	safe=false
	ordinary=0
	wounds=0
	boxes=0

func apply(action:String) -> Dictionary:
	var result:={"removed":0,"fast":false,"protected":false,"hurt":false,"completed":false,"earned":0,"spent":0}
	if action not in ["hit","reply","carry","interrupt"] or marks<=0: return result
	if action=="interrupt":
		result.hurt=true
		wounds+=1
		if points<=0 or sub!="seat" or safe: return result
		result.protected=true
		safe=true
		result.spent=1
	if action in ["carry","interrupt"]:
		boxes+=1
		if sub=="boat" and points>0:
			result.spent=1
			result.fast=true
	else:
		var extra:=points>0 and (sub=="night" or (sub=="" and action=="reply"))
		if extra: result.spent=points if sub=="night" else 1
		result.removed=mini(marks,2 if extra else 1)
		marks-=result.removed
		ordinary+=1
		var gain:bool=(main=="boat" and ordinary%2==0) or (main in ["","night"] and action=="reply")
		if gain and points-result.spent<2: result.earned=1
	result.completed=true
	points+=result.earned-result.spent
	return result
