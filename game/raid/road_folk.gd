extends RefCounted
## 站点决定谁在场，街道决定站位与可帮的忙。重返或读档后仍能找到同一人。
const Cast=preload("res://core/cast.gd")
const Roads=preload("res://raid/avenues.gd")
const Yards=preload("res://raid/yards.gd")
const Decks=preload("res://raid/road_decks.gd")
const Patrol=preload("res://raid/patrol_sense.gd")
const Watch=preload("res://world/watch_device.gd")
const PEOPLE:=[
	{"x":761,"print":"tailor","sluice":"baker"},
	{"x":918,"keel":"porter","tank":"bar"},
	{"x":864,"relay":"notice","platform":"vendor"},
	{"x":694,"flies":"collector","cinema":"john"},
	{"x":985,"aerial":"broker","horn":"dockworker"}
]
const WAY:={"pipe":"水管","lift":"货梯","spiral":"旋梯","steps":"台阶","escalator":"扶梯","heap":"废料堆"}
const GAP:=47
const SHARE:=300.

static func station(s,index:int) -> Dictionary:
	var h=s.harbor
	var t=h.trail
	if not h.roaming or h.area!="street" or t.road.is_empty(): return {}
	var line:int=t.road.line
	var key:=Yards.find_site(line,index)
	if key=="": return {}
	var site:Dictionary=Yards.SITES[key]
	if index%Roads.SPAN!=site.watch-2: return {}
	var local:Dictionary=PEOPLE[line]
	var who:String=local[key]
	return {"key":key,"line":line,"face":who,"x":local.x,"level":Decks.street(s),
		"label":"港口工人" if who=="dockworker" else Cast.name_for(who),
		"watch":"way:%d/%d"%[line,site.stop*Roads.SPAN+site.watch],
		"step":t.yards.get(key,0),"done":t.yards.get(key,0)==site.work.size()}

static func _guard(s,row:Dictionary) -> Dictionary:
	var team:Array=s.harbor.patrols.get(row.watch,[])
	return team[0] if team and team[0] is Dictionary else {}

static func point(s) -> Array:
	var road:Dictionary=s.harbor.trail.road
	if road.is_empty() or not s.run.active(s) or s.run.carrying(): return []
	var row:=station(s,road.index)
	if not row or row.level!=s.level: return []
	return [row.x-GAP,row.level,row.label]

# 夹层有时在脚下。找真实的西端梯口，走到尽头往东折返，避开街面的岗哨。
static func _turn(t) -> String:
	var road:Dictionary=t.road
	for i in range(road.index,road.index-Roads.SPAN,-1):
		var deck:=Decks.profile(road,i)
		if deck.is_empty(): break
		if deck.head: return "沿西边%s%s去，折东。"%[WAY[deck.climb],"上" if deck.offset>0 else "下"]
	return ""

static func _advice(s,row:Dictionary) -> String:
	var t=s.harbor.trail
	var dial:int=t.settings.get(row.key,Yards.Puzzles.CONFIG.get(row.key,{}).get("initial",0))
	match row.key:
		"print":
			if row.done:
				if t.breaches.has("print"): return "轴销断了。检修阶倒是下来了，布得从货栈那头拿。"
				return "袖口的名字保住了。布轴旁边那根三号索，运的是蓝印油布。"
			return "工装卷进布轴了。"+_turn(t)+"看蓝布底下。"
		"sluice":
			if row.done: return "水退了，明早还有面包出炉。排水轮旁的管子能走。"
			if row.step: return "水还没退。"+_turn(t)+"铃架后有排水轮。"
			return "面粉袋子快泡水了。往东，先关街面上那只进水阀。"
		"keel":
			if row.done: return "小徒弟不用再扛着铁板爬了。吊钩旁的货梯能走。"
			return "吊钩还咬着船底。"+_turn(t)+"过了吊车再摘钩。"
		"tank":
			if row.done: return "压力表落下来了。西塔脚下的旋梯能走，别再烫着。"
			if not row.step: return "今晚吧台连杯子都没水洗。"+_turn(t)+"先拧东塔旁通轮。"
			var small:=floori(dial/6.)
			if dial%6==5: return "西塔街面，大罐满了就排空。小罐里剩的水千万留住。"
			if small==1: return "就拿这剩下的一格打底，再添一满小罐。大罐得留四格。"
			return "回西塔街面。三格一罐往五格的罐里倒，留意小罐剩几格。"
		"relay":
			if row.done: return "检票机歇了。走信号臂旁的检修管，别再踩道岔。"
			var lever:="西柄牵着头两段" if dial&4 else ("中柄牵着后两段" if dial&2 else "东柄只管最后一段")
			return "末班车还等着接轨。"+_turn(t)+lever+"。"
		"platform":
			if row.done: return "末班车的踏板落稳了。旁边有台阶，慢点儿。"
			if row.step: return "回车灯亮了。穿过检票机，去东边街面放下踏板。"
			return "这担货我可挑不回去。"+_turn(t)+"先放下进车信号。"
		"flies":
			if row.done: return "票根上这位，每回谢幕都走后幕的旋梯。你也能走了。"
			return "我在找戏班的落款。"+_turn(t)+"灯后有块幕布配重。"
		"cinema":
			if row.done: return "银幕上是我爹年轻的时候。散场了，放映层的扶梯能走。"
			if row.step: return "片尾指的是放映层的电闸。"+_turn(t)+"越过橱窗灯就到。"
			if s.lit(): return "手电一照，全是反光。熄了它，再给你看这两个白孔。"
			if dial%2: return "往东找街面的片盘。右片差单数格，得先让两片一起退。"
			if dial%4: return "右边那孔还差两格，右柄正好走两格。两孔都得朝天。"
			return "右片已经正了。单推左柄，让左孔也转到顶。"
		"aerial":
			if row.done: return "探照灯熄了，车讯听清了。制动柄旁能搭吊笼。"
			if row.step: return "线不抖了。往东刚到探照灯前，街面上有个制动柄。"
			return "收不到车讯，今晚这笔买卖就黄了。"+_turn(t)+"过了哨灯，转开天线。"
		"horn":
			if row.done: return "我爹的名字也在帆布底下。踩着那堆麻袋，上下都能走。"
			return "想看看我爹签的名。"+_turn(t)+"卸掉压舱袋。"
	return ""

# 调车铃发往离岗哨远的一端。出画街段不走钟，抵达后交还原巡逻的听声与搜索过程。
static func _ring(s,row:Dictionary,guard:Dictionary) -> String:
	if guard.is_empty():
		guard={"x":1170.,"dir":-1,"floor":row.level,"gone":false,"state":"walk","delay":0.}
		s.harbor.patrols[row.watch]=[guard]
	if guard.get("sense",{}).get("task","")=="listen": return "他正竖着耳朵听。"
	if guard.state in ["alert","rush","leave"]: return "他正忙着，先绕开。"
	var east:bool=guard.x<Watch.X
	Patrol.hear(guard,Watch.EAST if east else Watch.WEST,row.level,Patrol.RIGHT)
	if guard.get("sense",{}).get("task","")!="listen": return "他还没回神，先等等。"
	return "我敲%s铃引开巡街的。"%("东" if east else "西")

static func _near(s) -> bool:
	var p:=point(s)
	if not p or not s.harbor.trail.People.can_talk(s): return false
	return absf(s.feet.x-p[0])<=47. and absf(s.feet.y-(765.-150.*s.level))<=2.

static func baker_here(s) -> bool:
	if not s.flow.modern or s.flow.stage!="trading" or not _near(s): return false
	var row:=station(s,s.harbor.trail.road.index)
	return row.key=="sluice" and row.face=="baker" and row.done

static func use(s) -> String:
	if not _near(s): return ""
	var t=s.harbor.trail
	var row:=station(s,t.road.index)
	var guard:=_guard(s,row)
	var gone:bool=guard.get("gone",false)
	var line:=_advice(s,row)
	if gone: line+="巡街的走了。"
	if row.line in [0,2] and not t.People.road_watch(s,row.line,t.road.index+2): return line
	match row.line:
		0:
			if not gone:
				s.run.forewarn=true
				line+="我替你听脚步。"
		1:
			# 只分壶底这一点。两处都修好、重读档或连按都不能把一壶水变成水源。
			if row.done and s.body.water<SHARE:
				var sip:float=SHARE-s.body.water
				s.body.consume(0.,sip)
				line+="壶底这口水给你。"
		2:
			if not gone: line+=_ring(s,row,guard)
		4:
			var way:="东" if t.road.index%Roads.SPAN<Roads.PLATFORM else "西"
			line+="回店往%s找%s站。"%[way,Roads.name_of(t.road)]
	return line
