extends RefCounted
## 小满的母带与工作带分开保存。录音只保存演奏动作及借物凭据。
const Reel=preload("res://world/foley_audio.gd")
const Device=preload("res://shop/device.gd")
const FEE:=160
const RENT:=6
const MAX_HITS:=96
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

func ready(events:Array) -> bool:
	if types(events)<4: return false
	var start:=Reel.LIMIT
	for item in events: start=mini(start,int(item.t))
	return Reel.length(events)-start>=4000

func deliver(s) -> String:
	if not accepted or delivered or s.away() or s.day.shop=="open": return "收市后再给小满送去。"
	if not ready(draft): return "至少四种声音，录满四秒。"
	var cost:=rental(draft)
	if not s.day.post(FEE,"尾款","小满 · 末班船"): return "款项未入账。"
	if cost: s.day.post(-cost,"租借","拟音道具")
	master=draft.duplicate(true)
	delivered=s.day.day
	s.day.record("小满抱走了《末班船》。"+s.neighbours.family_news(s))
	s.day.record("小满看我能拿旧物录出船声，捎来旧货行的名片。银桥戏院有台旧唱机要出手。")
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
	return true
