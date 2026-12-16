extends RefCounted
## 真实遭遇、固定录像和手动试演共用的最小状态。只认已发生的动作，不依赖帧数。
const TITLE := {"night":"夜班末曲","boat":"慢船","seat":"空座"}
const A := {"night":"恰当回应得一拍","boat":"每两次有效行动得一拍","seat":"进场有空位得一拍"}
const B := {"night":"行动多消一痕，清空拍点","boat":"搬运后立即行动","seat":"第一次中断时保住动作，仍受伤"}
const SCRIPTS := [["hit","hit","hit","hit"],["reply","carry","hit","hit","interrupt","carry"]]
const LABEL := {"reply":"回应","hit":"行动","carry":"搬运","interrupt":"受击搬运","miss":"落空"}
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
	if not LABEL.has(action) or action=="miss" or marks<=0: return result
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

func line(action:String) -> String:
	var outcome:=apply(action)
	var label:String=LABEL[action]
	if outcome.protected: label+=" · 受伤，交接完成"
	elif outcome.hurt: label+=" · 受伤，中断"
	elif outcome.fast: label+=" · 立即回身"
	elif outcome.completed and action=="carry": label+=" · 回稳"
	elif outcome.removed>0: label+=" · 消去%d痕"%outcome.removed
	else: label+=" · 无变化"
	return label+"   %d 拍"%points

static func replay(pair:Array,room:bool,scene:int) -> Array:
	var test=load("res://raid/record_beats.gd").new()
	test.begin(pair,room,4 if scene==0 else 6)
	var rows:=[]
	for event:String in SCRIPTS[scene]:
		if test.marks<=0: break
		rows.append(test.line(event))
	return rows
