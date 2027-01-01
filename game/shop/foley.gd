extends RefCounted
## 小满的母带与工作带分开保存。录音只保存演奏动作及借物凭据。
const Reel=preload("res://world/foley_audio.gd")
const Device=preload("res://shop/device.gd")
const Facilities=preload("res://shop/facilities.gd")
const FEE:=160
const RENT:=6
const MAX_HITS:=96
const MIN_KINDS:=4
const MIN_SPAN:=4000
const NAMES:=["老式电风扇","米粒铁罐","空玻璃瓶","搪瓷杯","旧卷闸门","雨伞","剧场唱机"]
const MOTION:=["转动","摇晃","吹响","敲击","拉动","轻拍","放针"]
const SOUNDS:=["轮船发动机","海浪","汽笛","船钟","港口机械","雨棚","换幕信号"]
const NEEDS:=[["desk_fan"],["tin","grain"],["bottle"],["cup"],[],["umbrella"],[]]
# Stage coordinates 0–1000. Y increases towards the microphone.
const START:=[[203,615],[426,907],[699,593],[847,880],[493,65],[829,120],[137,85]]
var accepted:=false
var delivered:=0
var archive_click:=false
var master:=[]
var draft:=[]
var layout:=START.duplicate(true)
var _listener:WeakRef

# 进门和柜台上尚未成交的交换只在眼前有效。读档后仍是原来的工作带。
class Visit:
	var date:int
	var tape:Array
	var rent:int
	var approach:=0.
	var offered:=false
	var passed:=0.
	const WALK:=1.85
	const REACH:=.72

var _visit:Visit

func available() -> int:
	return 7 if archive_click else 6

func owns(s,n:int) -> bool:
	if n==6: return archive_click
	if n==0:
		for d in s.bench.rack.values():
			if d.model=="fan" and Device.state(d).runs and (not s.bench.jobs.has(d.id) or s.bench.jobs[d.id].status=="settled"): return true
		for i in s.inv.owned():
			if i.kind=="desk_fan" and (not i.has("device") or Device.state(i.device).runs): return true
		return false
	for kind in NEEDS[n]:
		if s.inv.count_kind(kind)==0: return false
	return true

func hit(s,n:int,t:int,force:int) -> Dictionary:
	return {"n":n,"t":clampi(t,0,Reel.LIMIT-1),"x":layout[n][0],"y":layout[n][1],
		"force":clampi(force,0,100),"loan":not owns(s,n)}

func types(events:Array) -> int:
	var heard:={}
	for item in events: heard[item.n]=true
	return heard.size()

func rental(events:Array) -> int:
	var loans:={}
	for item in events:
		if item.loan: loans[item.n]=true
	return loans.size()*RENT

# 从第一声到最后一声的尾音。空带、开头的空白和带尾外的余音都不计入。
func recorded_span(events:Array)->int:
	if events.is_empty(): return 0
	var start:=Reel.LIMIT
	for item in events: start=mini(start,int(item.t))
	return Reel.length(events)-start

func ready(events:Array) -> bool:
	return types(events)>=MIN_KINDS and recorded_span(events)>=MIN_SPAN

func at_counter(s)->bool:
	if s.foley!=self or not accepted or delivered or s.day.shop=="open" or s.flow.report or s.ending or s.trade.serving: return false
	return Facilities.fixed_near(s,"till") and s.trade.clues.has("asked:foley") and not s.neighbours.unread(s,"foley")

func wait_at_counter(s)->Visit:
	if not at_counter(s) or not ready(draft): return null
	_visit=Visit.new()
	_visit.date=s.day.day
	_visit.tape=draft.duplicate(true)
	_visit.rent=rental(draft)
	return _visit

func present(s,v:Visit)->bool:
	return v!=null and v==_visit and at_counter(s) and v.date==s.day.day and v.tape==draft and v.rent==rental(draft) and ready(draft)

func leave(v:Visit)->void:
	if v==_visit: _visit=null

func advance(s,v:Visit,dt:float)->void:
	if not present(s,v):
		leave(v)
		return
	if not is_finite(dt) or dt<=0.: return
	if v.offered: v.passed=minf(v.passed+dt,Visit.REACH)
	else: v.approach=minf(v.approach+dt,Visit.WALK)

func pass_tape(s,v:Visit)->bool:
	if not present(s,v) or v.approach<Visit.WALK or v.offered: return false
	v.offered=true
	return true

func deliver(s,v:Visit=null) -> String:
	if not present(s,v):
		leave(v)
		return "带子还没交到小满手里。"
	if not v.offered or v.approach!=Visit.WALK or v.passed!=Visit.REACH: return "带子还没交到小满手里。"
	var cost:=v.rent
	if not s.day.post(FEE,"尾款","小满 · 末班船"): return "款项未入账。"
	if cost: s.day.post(-cost,"租借","拟音道具")
	master=v.tape.duplicate(true)
	leave(v)
	delivered=s.day.day
	s.day.record("小满在柜台收了《末班船》。"+s.neighbours.family_news(s))
	s.day.record("小满留下老纪的名片。银桥戏院那台海燕在他车上。")
	return ""

func play(parent:Node) -> Node:
	if master.is_empty(): return null
	if _listener and _listener.get_ref():
		var old=_listener.get_ref()
		old.stop()
		old.queue_free()
	var reader:=Reel.new()
	reader.disposable=true
	parent.add_child(reader)
	_listener=weakref(reader)
	reader.start(master)
	return reader

func dump() -> Dictionary:
	return {"accepted":accepted,"delivered":delivered,"archive_click":archive_click,
		"master":master.duplicate(true),"draft":draft.duplicate(true),"layout":layout.duplicate(true)}

static func _number(value:Variant,top:int) -> bool:
	return (value is int or value is float) and value>=0 and value<=top and value==int(value)

func restore(data:Dictionary) -> bool:
	if not data.get("accepted") is bool or not data.get("archive_click") is bool: return false
	if not _number(data.get("delivered"),2147483647) or (data.delivered>0 and not data.accepted): return false
	if not data.get("layout") is Array or data.layout.size()!=START.size(): return false
	var coords:=[]
	for pair in data.layout:
		if not pair is Array or pair.size()!=2 or not _number(pair[0],1000) or not _number(pair[1],1000): return false
		coords.append([int(pair[0]),int(pair[1])])
	var reels:={}
	for key in ["master","draft"]:
		if not data.get(key) is Array or data[key].size()>MAX_HITS: return false
		var take:=[]
		for item in data[key]:
			if not item is Dictionary or not item.get("loan") is bool: return false
			if not _number(item.get("n"),6 if data.archive_click else 5) or not _number(item.get("t"),Reel.LIMIT-1): return false
			if not _number(item.get("x"),1000) or not _number(item.get("y"),1000) or not _number(item.get("force"),100): return false
			if item.n in [4,6] and item.loan: return false
			take.append({"n":int(item.n),"t":int(item.t),"x":int(item.x),"y":int(item.y),"force":int(item.force),"loan":item.loan})
		reels[key]=take
	if (data.delivered==0 and not reels.master.is_empty()) or (data.delivered>0 and not ready(reels.master)): return false
	layout=coords
	master=reels.master
	draft=reels.draft
	accepted=data.accepted
	archive_click=data.archive_click
	delivered=int(data.delivered)
	_visit=null
	return true
