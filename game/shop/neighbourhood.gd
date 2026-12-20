extends RefCounted
## 只在开门时公开装置，次晨结算。来客报价随当日名单一起存盘。
const STOCK:={"tin":6,"bottle":9,"crate":12,"watch":21,"bird_neon":26,"cup":4,
	"umbrella":5,"desk_fan":16,"lamp":28,"bulb":12,"cell":7,"receiver":38,"grain":5,"scrap_radio":11}
const PROJECTS:={
	"rain":["檐下的雨桶","铁皮盒放在空瓶上方，接住雨水。","街坊用旧瓶接雨，空容器卖得快。",{"bottle":42,"tin":28}],
	"night":["夜校的灯","灯芯靠近电池，放在玻璃瓶旁。","夜校学会了做灯。灯芯缺货，成灯没人问。",{"lamp":-48,"bulb":35,"cell":24}],
	"air":["楼下的广播","收音机架在木箱上，朝着街口。","酒吧也开了点歌台，四处找旧音响。",{"receiver":45,"scrap_radio":50,"turntable":25}],
	"retro":["旧物展","用红鸟霓虹灯照亮两种不同旧物。","旧物在码头流行开来。",{"clock":44,"umbrella":45,"watch":55,"desk_fan":30,"crate":30}]}
const JOBS:={
	"foley":[3,"xiaoman","小满","老板，能不能帮我录一趟末班船？","我知道。我要它回来的时候。","那条船八年前就拆了。","末班船"],
	"parcel":[4,"clerk","离港少年的母亲","明早，他就搭远洋轮走了。能替我包点东西吗？","让他先吃饭，拿到船票，最后才看见那张照片。否则，怕他走不了。","想让他先看见什么？","离港包裹"],
	"vitrine":[5,"announcer","电车售票员","我儿子从街上看见一头鲸。我在车上，看见一条船。","同一扇橱窗，两种影子。赶上晚班车，就请你收设计费。","同一扇窗？","鲸与船"]}
var theatre=preload("res://shop/theatre.gd").new()
var casebook=preload("res://shop/casebook.gd").new()
var spread:Dictionary={}
var open_day:=0
var visit_day:=0
var catch_day:=0
var father_day:=0
var stock_day:Dictionary={}
var flags:Dictionary={}

func dump()->Dictionary:
	return {"theatre":theatre.dump(),"casebook":casebook.dump(),"spread":spread.duplicate(),
		"open_day":open_day,"visit_day":visit_day,"catch_day":catch_day,"father_day":father_day,
		"stock_day":stock_day.duplicate(),"flags":flags.duplicate()}

func restore(data:Dictionary,s)->bool:
	if data.is_empty(): return true
	if not data.has_all(dump().keys()): return false
	for k in ["open_day","visit_day","catch_day","father_day"]:
		var n=data[k]
		if not (n is float or n is int) or n!=int(n) or n<0 or n>s.day.day: return false
		set(k,int(n))
	for k in ["theatre","casebook","spread","stock_day","flags"]:
		if not data[k] is Dictionary: return false
	for k in data.spread:
		var v=data.spread[k]
		if k not in PROJECTS or not (v is int or v is float) or v!=int(v) or v<1 or v>5: return false
		spread[k]=int(v)
	for k in data.stock_day:
		var v=data.stock_day[k]
		if k not in STOCK or not (v is int or v is float) or v!=int(v) or v<1 or v>s.day.day: return false
		stock_day[k]=int(v)
	for k in data.flags:
		if not PROJECTS.has(k) or not data.flags[k] is bool: return false
	flags=data.flags.duplicate()
	return theatre.restore(data.theatre,s) and casebook.restore(data.casebook,s)

func buy(s,kind:String)->String:
	if not STOCK.has(kind) or stock_day.get(kind,0)==s.day.day: return "今天那件已经卖了。"
	var cost:int=STOCK[kind]
	if s.day.cash<cost: return "还差 %d G。"%(cost-s.day.cash)
	var id:=""
	for loc in ["bag","shelf","kitchen"]:
		id=s.inv.add(kind,loc,50+posmod(hash([s.draw_seed,s.day.day,kind]),31),"旧街摊 · 第 %d 日"%s.day.day)
		if id!="": break
	if id=="": return "背包和货柜放不下。"
	s.inv.items[id].cost=cost
	s.day.post(-cost,"采购","旧街摊",kind,1)
	stock_day[kind]=s.day.day
	return "%s   −%d G"%[s.inv.info(kind).name,cost]

static func near(a:Dictionary,b:Dictionary,radius:=27.)->bool:
	return Vector3(a.x,a.y,a.z*.6).distance_to(Vector3(b.x,b.y,b.z*.6))<=radius

static func above(a:Dictionary,b:Dictionary)->bool:
	return absf(a.x-b.x)<=14 and a.y<b.y and b.y-a.y<=36 and absf(a.z-b.z)<=26

func projects(s)->Array:
	var out:=[]
	var props:Array=s.display.placements.values()
	for a in props:
		var vintage:={}
		for b in props:
			if not near(a,b,39.): continue
			if a.kind=="tin" and b.kind=="bottle" and above(a,b) and "rain" not in out: out.append("rain")
			if a.kind=="receiver" and b.kind=="crate" and above(a,b) and "air" not in out: out.append("air")
			if a.kind=="bird_neon" and b.kind in ["watch","umbrella","desk_fan","crate","scrap_radio"]: vintage[b.kind]=true
			if a.kind=="bulb" and b.kind=="cell" and near(a,b) and "night" not in out:
				for c in props:
					if c.kind=="bottle" and near(a,c): out.append("night");break
		if vintage.size()>=2 and "retro" not in out: out.append("retro")
	return out

func opened(s)->void:
	if open_day==s.day.day: return
	open_day=s.day.day
	s.display.prune(s)
	casebook.expose(s)
	flags.clear()
	for k in projects(s):
		if k=="rain" and s.weather_name() not in ["雨天","暴雨"]: continue
		flags[k]=true
		if k=="rain": catch_day=s.day.day
		s.day.record(PROJECTS[k][0]+" · 有人蹲下来照着画了一张。")

func rates()->Dictionary:
	var result:={}
	for k in spread:
		for kind in PROJECTS[k][3]:
			result[kind]=roundi(PROJECTS[k][3][kind]*minf(1.,spread[k]/3.))
	return result

func is_taken(s,job:String)->bool:
	match job:
		"foley": return s.foley.accepted
		"parcel": return s.parcel.accepted
		"vitrine": return s.display.accepted
		"case": return casebook.active or casebook.finished
	return false

func accept(s,job:String)->void:
	if is_taken(s,job): return
	match job:
		"foley": s.foley.accepted=true
		"parcel": s.parcel.accepted=true
		"vitrine": s.display.accepted=true
		"case": casebook.active=true
		_: return
	s.day.record("柜台 · 街坊委托　"+("玻璃上的倒影" if job=="case" else JOBS[job][6]))

func father_ready(s)->bool:
	return s.foley.delivered>0 and s.day.day>=s.foley.delivered+3

func morning(s)->void:
	if s.day.day<=2: return
	for k in PROJECTS:
		if flags.has(k):
			if not spread.has(k): s.day.record(PROJECTS[k][2])
			spread[k]=5
		elif spread.has(k):
			spread[k]-=1
			if spread[k]<=0: spread.erase(k)
	flags.clear()
	if s.foley.delivered>0 and s.day.day==s.foley.delivered+3:
		s.day.record("小满托人捎话。今晚来轮渡餐厅，听听靠窗那桌。")
	_visits(s)
	var changes:=rates()
	if changes.is_empty(): return
	# 影响普通客的意愿，也改变同类商品的成交价。保留订单和已经约定的交易。
	var askable:=[]
	for kind in changes:
		if changes[kind]>0: askable.append(kind)
	for guest in s.trade.queue:
		if guest.story or guest.seller or not guest.has("rate") or guest.has("concert"): continue
		guest.street=changes.duplicate()
		if askable.is_empty() or guest.has("purpose") or guest.get("regular",false): continue
		for flag in ["food","food_or_drink","both","water_min"]: guest.erase(flag)
		guest.street_pick=true
		guest.kind=askable[posmod(s.day.day+s.draw_seed,askable.size())]
		guest.min_q=1
		guest.line="邻居说你这儿有%s。我也想试试。"%s.inv.info(guest.kind).name
		guest.more="摆在窗里的那套，隔壁几家都在学。"
		askable.clear()

func _visits(s)->void:
	var candidates:=[]
	for k in JOBS:
		if s.day.day>=JOBS[k][0] and not is_taken(s,k) and not s.trade.clues.has("asked:"+k):
			candidates.append(k)
	# A declined invitation is still in the neighbourhood book. Another
	# visit requires new evidence, not just sleeping through another night.
	var new_case:bool=casebook.ready(s) and s.trade.clues.get("asked:case",0)<casebook.plate.date
	if candidates.is_empty() and not new_case: return
	# 只替换随机普通客，不额外增加人数或挤占回访。
	for n in range(s.trade.queue.size()-1,-1,-1):
		var slot:Dictionary=s.trade.queue[n]
		if slot.get("priority",6)!=6 or slot.seller or slot.story or slot.has("concert") or slot.has("purpose"): continue
		var job:String="case" if new_case else candidates.front()
		var info:Array=casebook.dialogue(s) if job=="case" else JOBS[job]
		s.trade.queue[n]={"id":info[1],"name":info[2],"line":info[3],"more":info[4],"kind":"cup",
			"story":true,"seller":false,"offers":[],"budget":0,"priority":4,"keepsake":job,"ask":info[5]}
		visit_day=s.day.day
		break
