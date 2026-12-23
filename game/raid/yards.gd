extends RefCounted
## 十处旧设施。站内坐标沿途展开，side 为 0 在街面，1 在夹层。通道开在最后一道机关旁。
const Roads=preload("res://raid/avenues.gd")
const Puzzles=preload("res://raid/yard_puzzles.gd")
const SITES:={
	"print":{"line":0,"stop":0,"watch":17,"shape":"roller","via":"steps","shaft":952,"quiet":false,
		"work":[[16,1,724,"松开印布轴 · 放下检修阶","蓝布卷回去了。通往街上的检修阶露了出来。"]]},
	"sluice":{"line":0,"stop":7,"watch":49,"shape":"valve","via":"pipe","shaft":625,"quiet":true,
		"work":[[48,0,545,"关渠口进水阀","水声小了。东边夹层的排水轮还在转。"],[50,1,877,"泄掉余水 · 停潮铃","水线退过了管箍，潮位铃也停了。"]]},
	"keel":{"line":1,"stop":2,"watch":17,"shape":"block","via":"lift","shaft":690,"quiet":false,
		"work":[[18,1,935,"摘下船底吊钩 · 接通货梯","吊钩空了，能从船台中间搭货梯。"]]},
	"tank":{"line":1,"stop":7,"watch":49,"shape":"valve","via":"spiral","shaft":990,"quiet":true,
		"work":[[50,1,1054,"拧回东塔旁通轮","西塔底的压力表终于离开了红格。"],[48,0,704,"切断蒸汽 · 停吊车灯","白汽散了。西塔的旋梯露了出来。"]]},
	"relay":{"line":2,"stop":3,"watch":17,"shape":"signal","via":"pipe","shaft":942,"quiet":true,
		"work":[[16,1,658,"拨到侧线 · 停检票机","白臂落向侧线，检票机断电了。检修管就在旁边。"]]},
	"platform":{"line":2,"stop":9,"watch":49,"shape":"signal","via":"steps","shaft":632,"quiet":false,
		"work":[[48,1,951,"给站台落下进车信号","候车棚东头亮了回车灯。"],[50,0,849,"解开车厢踏板","踏板抵住站台。旧车票还卡在折缝里。"]]},
	"flies":{"line":3,"stop":5,"watch":17,"shape":"curtain","via":"spiral","shaft":1062,"quiet":false,
		"work":[[18,1,768,"放下配重 · 卷起后幕","幕布后有条演员们谢幕用的旋梯。"]]},
	"cinema":{"line":3,"stop":11,"watch":49,"shape":"roller","via":"escalator","shaft":721,"quiet":true,
		"work":[[48,0,1043,"倒转胶片盘","片尾那道白光落在东边放映层的开关上。"],[50,1,984,"切到散场供电 · 停防盗灯","橱窗暗下来，停了十年的扶梯开始走了。"]]},
	"aerial":{"line":4,"stop":5,"watch":17,"shape":"dish","via":"lift","shaft":664,"quiet":true,
		"work":[[18,1,705,"转开天线迎风面","索轮的震动停了。西边街上的制动柄可以拔了。"],[16,0,916,"释放吊笼 · 停探照灯","升降机接上哨灯的电。"]]},
	"horn":{"line":4,"stop":13,"watch":49,"shape":"dish","via":"heap","shaft":997,"quiet":false,
		"work":[[48,1,724,"卸下雾笛压舱袋","麻袋堆出一条斜坡。帆布底下露出一行水手的签名。"]]}
}
static var _by_stop:=_lookup()

static func _lookup() -> Dictionary:
	var out:={}
	for key in SITES:
		var site:Dictionary=SITES[key]
		out[site.line*16+site.stop]=key
	return out

static func find_site(line:int,index:int) -> String:
	if index<0 or index>=Roads.COUNT: return ""
	return _by_stop.get(line*16+floori(index/float(Roads.SPAN)),"")

static func valid(data:Variant,seen:Dictionary) -> bool:
	if not data is Dictionary: return false
	for key in data:
		if not SITES.has(key): return false
		var site:Dictionary=SITES[key]
		var step=data[key]
		if typeof(step) not in [TYPE_FLOAT,TYPE_INT] or step!=int(step) or step<1 or step>site.work.size(): return false
		var ends:Array=Roads.LINKS[site.line]
		if not seen.has(ends[0]) and not seen.has(ends[1]): return false
	return true

static func asleep(t) -> bool:
	var r:Dictionary=t.road
	if r.is_empty(): return false
	var key:=find_site(r.line,r.index)
	if key=="": return false
	var site:Dictionary=SITES[key]
	return not t.breaches.has(key) and site.quiet and r.index%Roads.SPAN==site.watch and t.yards.get(key,0)==site.work.size()

static func station(s,index:int) -> Dictionary:
	var t=s.harbor.trail
	var key:=find_site(t.road.line,index)
	if key=="": return {}
	var site:Dictionary=SITES[key]
	var steps:Array=site.work
	var done:int=t.yards.get(key,0)
	for i in steps.size():
		var job:Array=steps[i]
		if index%Roads.SPAN!=job[0]: continue
		var decks=s.harbor.TrailRun.Decks
		var deck:Dictionary=decks.profile(t.road,index)
		var level:int=decks.street(s)+job[1]*deck.offset
		var text:String=job[3]
		if i>done:
			var prev:Array=steps[done]
			text="先去"+("西边" if prev[0]<job[0] else "东边")+("夹层" if prev[1] else "街面")
		var n:int=t.settings.get(key,Puzzles.CONFIG.get(key,{}).get("initial",0))
		if i<done: n=4 if key=="tank" else 0
		return {"broken":t.breaches.has(key),"dial":n,"key":key,"id":i,"x":job[2],"level":level,"label":text,"done":i<done,
			"ready":i==done,"shape":site.shape,"open":i==steps.size()-1 and i<done}
	return {}

static func use(s,id:="road_work") -> String:
	var h=s.harbor
	var t=h.trail
	if not h.roaming or h.area!="street" or t.road.is_empty() or not s.run.active(s) or s.run.carrying(): return ""
	var row:=station(s,t.road.index)
	if not row or row.done or s.level!=row.level or absf(s.feet.y-(765.-150.*row.level))>2.: return ""
	var control:Array=Puzzles.points(row).get(id,[])
	if control.is_empty() or absf(s.feet.x-control[0])>2.: return ""
	if not row.ready: return row.label+"，这里还带着劲。"
	if Puzzles.at(row):
		var next:=Puzzles.shift(row.key,row.dial,Puzzles.LEVERS.find(id))
		if not Puzzles.solved(row.key,next):
			t.settings[row.key]=next
			return Puzzles.clue(row.key,next)
		t.settings.erase(row.key)
	t.yards[row.key]=row.id+1
	var site:Dictionary=SITES[row.key]
	return site.work[row.id][4]
