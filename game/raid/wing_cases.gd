extends RefCounted
## 证物和人证各留一位，第三位留给现场机关。旋钮和水位跨夜保留。
const FILES := {
	"villa":[
		"修复单背面描着三枚印鉴。温家的帆船、报社的燕子、银行的塔。\n旁边有一行小字。「换片后重调右镜，两道影子要叠在一起。」",
		"「底片没进银行？」\n「报社那只燕子还在。两道影子叠上的时候，我看见底片了。」",
		"燕子合成一道黑影。印鉴下弹出一张底片。失事前，拖轮已经卸走了救生艇。"],
	"dorm":[
		"浴室门后钉着领薪表。早班已领，中班和夜班都没签字。\n夜班那一行画了三个钟面。十点进门，十二点点名，两点交班。孔打错了，卡片作废。",
		"「收工的汽笛响过两次他才来收钱。」\n「那是午夜换班。中班那会儿已经在船上了。」",
		"三个孔对上了。夜班工资袋里只剩包工头的私章。有人把整班的薪水冒领了。"],
	"mill":[
		"工牌下压着调度图。Ⅰ、Ⅲ 号炉通电，Ⅱ 拆了母排。两路断开，皮带才能换到检修轮。起吊靠没烧坏的那台。\n工单背后写着「运料轨留人。带工牌的，一个也别放出去。」",
		"「靠海的那台水冷泵整夜没停。」\n「那就是Ⅲ。起火的偏偏是没水的那台。」",
		"Ⅲ 号机拉开了检修盖。Ⅰ 号炉的冷却管被人塞了木楔。停炉通知比火灾早签了一天。"],
	"sewer":[
		"试管上还贴着取样图。Ⅰ 号井在闸外，Ⅱ 和 Ⅲ 都接着染坊。\n左罐接满潮，右罐通退水口，中间的铜闸让两边平水。双浮标同高时才露出那一层的样管。",
		"「蓝水顺着哪条走？」\n「Ⅲ 昨天就灌死了。通着的那根还在往外吐泡。」",
		"两只浮标挨上了Ⅱ号线。取样架背后还接着根细管。染坊借夜潮倒排废液。"],
	"salon":[
		"杯脚刻着寄存铜牌的号码。Ⅰ 和 Ⅲ 沾着丁香酒，Ⅱ 只盛过茶。\n侍者在托盘底下写着「递名单的坐最左，喝茶的坐最右」。两侧银柄各能对调相邻的两只杯。",
		"「谁把名单递给了领班？」\n「喝丁香酒的那个。Ⅰ 号客人举杯前，领班已经下楼了。」",
		"Ⅲ 号杯下露出名单的复写纸。收债人的回条还在。「我在侍者侧廊等，放送货的过，别让旁人带走名单。」"],
	"tower":[
		"断缆记录里夹着频率表。Ⅰ 台 505，Ⅱ 台 490，Ⅲ 台 460。Ⅲ 只能听见岸台的回音。\n木壳上刻着两支箭，左轮每格往上三十，右轮回退五。",
		"「假求救是在停电后发的。」\n「Ⅱ 的备用电池一直在我抽屉里。它可撑不到那时。」",
		"两道波纹合上了。Ⅰ 号机吐出一截定时纸带。那艘反复呼救的船早已拆完。"]
}
const COLD := {
	"villa":"「帆船、燕子、塔……这幅画原来是谁的？」",
	"dorm":"「满地都是打废的卡片。得弄清丢的是哪班的钱。」",
	"mill":"「哪一台烧了？这儿可不能随便送电。」",
	"sewer":"「这三排管子里，哪根接着那股蓝水？」",
	"salon":"「连杯脚都刻了号码。昨晚这儿坐的是谁？」",
	"tower":"「这几台机子，哪台能在断电以后发报？」"
}
const PREFIX := "case_mech_"
const HANDLES := {
	"villa":{"slide":603,"focus":1025},
	"dorm":{"midnight":548,"two":839,"ten":1022},
	"mill":{"furnace_i":558,"belt":805,"furnace_iii":1050},
	"sewer":{"tide":547,"equalize":810,"outlet":1061},
	"salon":{"first_pair":686,"last_pair":936},
	"tower":{"coarse":610,"fine":1004}
}
const START := {"villa":0,"dorm":0,"mill":0,"sewer":4,"salon":213,"tower":0}
const SOLVED := {"villa":7,"dorm":3,"mill":5,"sewer":18,"salon":312,"tower":10}
const NIGHT := ["ten","midnight","two"]
const WITNESS := {"dorm":"dockworker","tower":"notice","mill":"engineer","salon":"office"}
const EAR := 1
const SPOKEN := 2
const CLOSED := 4

static func solved(state:int) -> bool:
	return bool(state&CLOSED)

# 水闸本身可观察。其余地点凭手上的实物、听见的话、熟人担保或两份独立线索。
static func can_work(key:String,state:int,source:int) -> bool:
	match key:
		"sewer": return true
		"villa": return (state&3)!=0
		"dorm": return (state&3)==3 or (source&SPOKEN)!=0
		"mill": return (state&1)!=0
		"salon": return (state&3)==3
		"tower": return (state&1)!=0 or (source&SPOKEN)!=0
	return false

# 每个状态描述实物当前的位置，屏幕与存档共用同一套读数。
static func advance(wing:String,v:int,handle:String) -> int:
	if v==SOLVED[wing] or not HANDLES[wing].has(handle): return v
	match wing:
		"villa":
			# 每片玻璃焦距不同。每次换片只转片盘，不动镜筒。
			if handle=="slide": return v-v%3+(v+1)%3
			return (v+3)%12
		"dorm":
			if handle==NIGHT[v]: return v+1
			return 1 if handle=="ten" else 0
		"mill":
			# 低两位是断路器，第三位是皮带。带电时不能换轮。
			if handle=="belt": return v^4 if (v&3)==3 else v
			return v^(1 if handle=="furnace_i" else 2)
		"sewer":
			var left:=floori(v/5.)
			var right:=v%5
			if handle=="tide": return 20+right
			if handle=="outlet": return left*5
			var flow:=int((left-right)/2.)
			return (left-flow)*5+right+flow
		"salon":
			var cups:=str(v)
			if handle=="first_pair": return int(cups[1]+cups[0]+cups[2])
			return int(cups[0]+cups[2]+cups[1])
		"tower": return posmod(v+(6 if handle=="coarse" else -1),18)
	return v

# 正常游玩无法到达的水位组合，即使两个浮标都没越界也不接受。
static func reachable(wing:String) -> Dictionary:
	var states:={START[wing]:true}
	var queue:=[START[wing]]
	while queue:
		var v:int=queue.pop_back()
		for handle in HANDLES[wing]:
			var dest:=advance(wing,v,handle)
			if states.has(dest): continue
			states[dest]=true
			queue.append(dest)
	return states

static func valid(data, seen:Dictionary, sources, apparatus) -> bool:
	if not data is Dictionary or not sources is Dictionary or not apparatus is Dictionary: return false
	for key in sources:
		var source=sources[key]
		if not data.has(key) or not (source is float or source is int): return false
		if source!=int(source) or int(source) not in [EAR,SPOKEN,EAR|SPOKEN]: return false
		if int(source)&EAR and not seen.has(key+"_listen"): return false
		if int(source)&SPOKEN and (not WITNESS.has(key) or not seen.has(key+"_watch")): return false
	for key in data:
		if not FILES.has(key): return false
		var v= data[key]
		if not (v is float or v is int) or int(v)!=v or v<1 or v>7: return false
		if int(v)&1 and not seen.has(key+"_evidence"): return false
		if bool(int(v)&2)!=sources.has(key): return false
		if solved(int(v)) and not apparatus.has(key): return false
	for wing in apparatus:
		if not FILES.has(wing) or not seen.has(wing+"_verdict"): return false
		var state:=int(data.get(wing,0))
		if not can_work(wing,state,int(sources.get(wing,0))): return false
		var pos=apparatus[wing]
		if not (pos is float or pos is int) or int(pos)!=pos or not reachable(wing).has(int(pos)): return false
		if solved(state)!=(int(pos)==SOLVED[wing]): return false
	for key in FILES:
		if seen.has(key+"_secret") and not solved(int(data.get(key,0))): return false
	return true

static func points(s) -> Dictionary:
	var h=s.harbor
	var t=h.trail
	if not h.roaming or h.area!="street" or not t.road.is_empty(): return {}
	var row:Dictionary=t.current()
	if not row.has("wing"): return {}
	var floor_id:int=h.TrailRun.Layout.base(t.at)
	if s.level!=floor_id: return {}
	match row.role:
		"evidence": return {"case_read":[820,floor_id,""]}
		"listen": return {"case_ear":[820,floor_id,""]}
		"verdict":
			var places:={}
			for handle in HANDLES[row.wing]: places[PREFIX+handle]=[HANDLES[row.wing][handle],floor_id,""]
			return places
	return {}

static func _operate(t,key:String,handle:String,state:int) -> String:
	if solved(state): return FILES[key][2]
	if not can_work(key,state,t.sources.get(key,0)): return COLD[key]
	var was:int=t.apparatus.get(key,START[key])
	var now:=advance(key,was,handle)
	if key=="mill" and handle=="belt" and now==was:
		return "传动带绷得像块铁。另一头的电机还在转。"
	t.apparatus[key]=now
	if key=="dorm" and now<=was:
		return "错孔的卡片滑进了废纸筐。打卡钟又咬住了一张。" if now==0 else "废卡滑了出来。新卡上只留着十点的进门孔。"
	if key=="sewer" and now==was:
		if handle=="tide": return "左罐顶满了。多出来的水正沿溢流管淌走。"
		if handle=="outlet": return "右边已经放干了。"
		return "两边水压几乎一样。铜闸底下连个泡都没冒。"
	if key=="mill" and (now&4) and not (now&1):
		return "Ⅰ 号机冒出一股焦味，卷扬绳又松了下来。"
	if now!=SOLVED[key]: return "@mechanism"
	t.cases[key]=state|CLOSED
	return FILES[key][2]

static func use(s,id:String,quiet:bool) -> String:
	if not s.run.active(s) or s.run.carrying(): return ""
	var point:Array=points(s).get(id,[])
	if not point or not s.harbor._close(s,point[0],point[1]): return ""
	var t=s.harbor.trail
	var row:Dictionary=t.current()
	var key:String=row.wing
	var file:Array=FILES[key]
	var state:int=t.cases.get(key,0)
	if id.begins_with(PREFIX):
		var result:=_operate(t,key,id.trim_prefix(PREFIX),state)
		if not solved(state) and solved(t.cases.get(key,0)): s.day.record(row.building+" · "+result)
		return result
	var bit:=1 if id=="case_read" else 2
	var heard:=bool(int(t.sources.get(key,0))&EAR)
	if bit==2 and not heard:
		if s.lit(): return "「管口怎么有光？」\n传来的声音断了。" if key in ["villa","sewer"] else "「百叶窗里怎么有光？」\n隔壁一下静了。"
		if not quiet: return "「嘘，外面有脚步声。」"
	var line:String=file[bit-1]
	if not (state&bit) or (bit==2 and not heard):
		if bit==2: t.sources[key]=int(t.sources.get(key,0))|EAR
		t.cases[key]=state|bit
		s.day.record(row.building+" · "+line)
	return line
