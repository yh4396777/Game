extends RefCounted
## 只在开门时公开装置，次晨结算。来客报价随当日名单一起存盘。
const Growth=preload("res://shop/growth.gd")
const WalkIns=preload("res://shop/walk_ins.gd")
const STOCK:={"tin":6,"bottle":9,"crate":12,"watch":21,"bird_neon":26,"cup":4,
	"umbrella":5,"desk_fan":16,"lamp":28,"bulb":12,"cell":7,"receiver":38,"grain":5,"scrap_radio":11}
const CART_X:=271
const JUG_X:=389
const PROJECTS:={
	"rain":["檐下的雨桶","铁皮盒放在空瓶上方，接住雨水。","街坊用旧瓶接雨，空容器卖得快。",{"bottle":42,"tin":28}],
	"night":["夜校的灯","灯芯靠近电池，放在玻璃瓶旁。","夜校学会了做灯。灯芯缺货，成灯没人问。",{"lamp":-48,"bulb":35,"cell":24}],
	"air":["楼下的广播","收音机架在木箱上，朝着街口。","酒吧也开了点歌台，四处找旧音响。",{"receiver":45,"scrap_radio":50,"turntable":25}],
	"retro":["旧物展","用红鸟霓虹灯照亮两种不同旧物。","旧物在码头流行开来。",{"clock":44,"umbrella":45,"watch":55,"desk_fan":30,"crate":30}]}
const JOBS:={
	"foley":{"id":"xiaoman","name":"小满","title":"末班船",
		"hello":"雷老板，我是食堂的小满。开张那天送饭、垫门的就是我。隔壁值夜的托我捎点东西，有%s吗？",
		"question":"卡了半天的门，你怎么弄好的？","answer":"塞片铁皮就行，我爹老梁教的。就是落下来的声音大，跟渡船放跳板似的。",
		"offer":"多亏你了。我给你找找。",
		"line":"雷老板，上回垫过的门还顺手吗？我回食堂一路都在想，那声儿真像我爹以前接的末班船。",
		"ask":"我这破门，哪儿像船了？",
		"more":"小时候，跳板一响，我就知道爹要回家吃饭了。老船拆了，我还想让他听一回。您把门往下带一点，再松手。"},
	"parcel":{"id":"sailor_mother","name":"离港少年的母亲","title":"离港的包裹",
		"hello":"我儿子头一回出海，包都快塞不下了。我来买点路上用的，有%s吗？",
		"question":"头一回出门，恨不得把家搬上船吧？","answer":"他一晕船就不肯去饭堂。怕他饿，偏偏这孩子总把吃的塞最底下。",
		"offer":"我拿给您。路上用的搁上头。",
		"line":"上回来买东西，我看你这柜子收得真齐整。儿子要登船了，我一瞧见全家福，手就往回缩。",
		"ask":"怕他舍不得走？",
		"more":"是我舍不得。饭盒搁袋口，回程票压在底下。全家福嘛，等他吃饱了再看。帮我寄一趟？他签收了我给你 45 G。"},
	"vitrine":{"id":"announcer","name":"电车售票员","title":"鲸与船",
		"hello":"我在高架电车上卖票。儿子在你这窗下等我，盯着货架的影子不肯走。劳驾，有%s吗？",
		"question":"影子有什么好瞧的？","answer":"他说像头鲸。我从车上往下看，明明是条船。下了班还得跟他争一回。",
		"offer":"我拿给你，让他再看会儿。",
		"line":"还记得在窗下等我的小子吗？他把你家橱窗的影子画给我了。下周我要换线，想留个纪念。",
		"ask":"是想让我照着画摆一回？",
		"more":"对，灯和图我带来了。你拿店里的旧货试摆，他从街上看见鲸，我从车上看见船。两边都像，给你 180 G。"}}
const LETTERS:=["foley","parcel","vitrine","case"]

func letters(s)->Array:
	var result:=[]
	for job in LETTERS:
		if not s.trade.clues.has("asked:"+job): continue
		if job=="case" and (not casebook.plate or s.trade.clues["asked:case"]<casebook.plate.date): continue
		result.append(job)
	result.sort_custom(func(a,b):return s.trade.clues["asked:"+a]>s.trade.clues["asked:"+b])
	return result

func unread(s,job:String)->bool:
	return s.trade.clues.get("asked:"+job,0)>s.trade.clues.get("read:"+job,0)

func pending_letter(s)->String:
	for job in letters(s):
		if unread(s,job): return job
	return ""

func sender(job:String)->String:
	return "橱窗前的客人" if job=="case" else JOBS[job].name

func subject(job:String)->String:
	return "玻璃上的倒影" if job=="case" else JOBS[job].title

func message(s,job:String)->String:
	match job:
		"foley":
			if s.foley.delivered: return "雷老板，带子收到了。靠岸那一下，我差点跑出去接船。谢谢您。"
			if is_taken(s,job): return "雷老板，录音机留下了。风扇像船机，敲杯沿像船钟。别忘了咱们那声跳板响，爹当年就是踩着它回家的。"
			if not tried(s): return "雷老板，我是食堂的小满。还记得我垫过的卷闸门吗？拉一小截，松手听听。像不像老渡船靠岸放跳板？我想给爹留段声音。"
			return "雷老板，要是您也觉得像，能帮我录一段吗？我把录音机借您。爹一听见跳板响，准能认出那班船。"
		"parcel": return "麻烦您替儿子包好行李。让他先拿到吃的，再看见回程票，全家福放在最底下。\n\n寄出两夜后签收，付您 %d G。"%s.parcel.CASES[0].price
		"vitrine": return "我儿子在街边等车，我在车上。就用您店里那些旧货，让他看见鲸，我看见船。\n\n两幅影子都摆好，我付 %d G。"%s.display.FEE
		"case": return "橱窗那件旧物，跟母亲年轻时用的一样。"+casebook.dialogue(s)[4]
	return ""

func tried(s)->bool:
	return s.trade.clues.has("trial:foley") or can_use(s,"foley")

func can_try_door(s)->bool:
	return s.flow.stage=="trading" and not s.away() and s.day.shop!="open" and s.trade.clues.has("asked:foley") and not unread(s,"foley") and not tried(s)

func try_sound(s)->bool:
	if tried(s) or s.away() or s.flow.stage!="trading": return false
	var t=s.trade
	if s.day.shop=="open":
		if not t.serving or t.current().get("keepsake","")!="foley" or not t.current().get("heard",false): return false
	elif not can_try_door(s): return false
	t.clues["trial:foley"]=s.day.day
	s.day.record("试着拉了一下卷闸门。哐当！还真像渡船放跳板。")
	return true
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

func closed_shop(s)->bool:
	return s.neighbours==self and s.flow.modern and s.flow.stage=="trading" and s.day.shop!="open" and not s.away() and s.coast.landing=="" and not s.flow.report and not s.ending

func barrow(s)->bool:
	return closed_shop(s) and (not stock_day.is_empty() or has_invitation(s) or Growth.allows(s,"coast"))

func at_cart(s)->bool:
	return barrow(s) and s.level==1 and absf(s.feet.x-CART_X)<=40.

func at_jug(s)->bool:
	return catch_day>0 and closed_shop(s) and s.level==1 and absf(s.feet.x-JUG_X)<=40.

func lift_jug(s,date:int)->String:
	if not at_jug(s) or catch_day!=date: return "这壶水已经收走了。"
	if s.inv.add("raw","bag",54,"檐下 · 第 %d 日"%date)=="": return "背包放不下，水还留在檐下。"
	catch_day=0
	return ""

# 铁皮盒和灯泡是老纪推来的孤件。先找货放哪儿，交钱时仍要认同一件、同一处空位。
func ask(s,kind:String)->Dictionary:
	if not at_cart(s): return {}
	if kind=="turntable": return theatre.offer(s)
	if not STOCK.has(kind) or stock_day.get(kind,0)==s.day.day: return {}
	var dest:=""
	for loc in ["bag","shelf","kitchen"]:
		if s.inv.room_for(kind,loc)=="": dest=loc; break
	var cost:int=STOCK[kind]
	var q:=50+posmod(hash([s.draw_seed,s.day.day,kind]),31)
	var why:="还差 %d G。"%(cost-s.day.cash) if s.day.cash<cost else ("背包和货柜放不下。" if dest=="" else "")
	return {"kind":kind,"day":s.day.day,"amount":-cost,"q":q,"dest":dest,"why":why}

func exchange(s,quote:Dictionary,trial=null)->String:
	if not quote or quote!=ask(s,quote.get("kind","")): return "货动过了，再看一眼。"
	if quote.why!="": return quote.why
	if quote.kind=="turntable": return theatre.exchange(s,quote,trial)
	var id:String=s.inv.add(quote.kind,quote.dest,quote.q,"老纪旧货 · 第 %d 日"%s.day.day)
	if id=="": return "先腾出个空位。"
	s.inv.items[id].cost=-quote.amount
	s.day.post(quote.amount,"采购","老纪旧货",quote.kind,1)
	stock_day[quote.kind]=s.day.day
	return ""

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

func has_invitation(s)->bool:
	return not visible_jobs(s).is_empty()

# 只按已读的邀约和已接的委托开放页面。
func visible_jobs(s)->Array:
	var tabs:=[]
	for job in JOBS:
		if job=="foley" and not tried(s): continue
		if not unread(s,job) and (is_taken(s,job) or s.trade.clues.has("asked:"+job)):
			tabs.append(job)
	if theatre.uid!="" or s.foley.delivered: tabs.append("theatre")
	if "vitrine" in tabs and can_use(s,"vitrine") and (spread or flags or catch_day or projects(s)): tabs.append("street")
	if casebook.plate and not unread(s,"case") and (is_taken(s,"case") or s.trade.clues.get("asked:case",0)>=casebook.plate.date): tabs.append("case")
	return tabs

func can_use(s,job:String)->bool:
	return is_taken(s,job)

func can_accept(s,job:String)->bool:
	if is_taken(s,job) or s.away() or s.flow.stage!="trading": return false
	if job=="foley" and not tried(s): return false
	if job=="case" and not casebook.ready(s): return false
	if s.day.shop=="open":
		var guest:Dictionary=s.trade.current()
		return s.trade.serving and guest.get("keepsake","")==job and guest.get("heard",false)
	if unread(s,job): return false
	if job=="case": return s.trade.clues.get("asked:case",0)>=casebook.plate.date
	return job in JOBS and s.trade.clues.has("asked:"+job)

func accept(s,job:String)->bool:
	if not can_accept(s,job): return false
	match job:
		"foley": s.foley.accepted=true
		"parcel": s.parcel.accepted=true
		"vitrine": s.display.accepted=true
		"case": casebook.active=true
		_: return false
	s.day.record("答应了%s，帮忙办《%s》。"%[sender(job),subject(job)])
	return true

func father_ready(s)->bool:
	return s.foley.delivered>0 and s.day.day>=s.foley.delivered+3 and (father_day>0 or s.market.flags.get("reunion",false))

func table(s)->String:
	if father_ready(s): return "listening"
	if not s.flow.modern or not s.harbor.driver_found or s.market.flags.get("reunion",false): return ""
	if not s.market.flags.get("sent",false): return "message"
	if s.harbor.registered and s.day.day>s.trade.clues.get("family_message",0): return "supper"
	return ""

func family_news(s)->String:
	if father_day: return "老梁在轮渡餐厅听过这卷带子了。"
	if father_ready(s): return "小满捎来口信。今晚来轮渡餐厅，听听靠窗那桌。"
	if s.market.flags.get("reunion",false): return "小满在找一副耳机，好让爹坐下来慢慢听。"
	if not s.harbor.driver_found: return "小满把带子收在饭盒旁边。爹跟车去了南堤，一直没回食堂。"
	if not s.market.flags.get("sent",false): return "在南堤见到了老梁。去轮渡餐厅给小满捎个平安信。"
	if not s.harbor.registered: return "小满放了心。南堤安置点的名单还少一个人。"
	return "小满留好了碗筷。下回去轮渡餐厅，陪他们吃顿饭。"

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
	if father_ready(s) and s.day.day==s.foley.delivered+3:
		s.day.record(family_news(s))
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

func _next_job(s)->String:
	if casebook.ready(s) and s.trade.clues.get("asked:case",0)<casebook.plate.date: return "case"
	if not Growth.allows(s,"neighbours"): return ""
	for job in JOBS:
		if is_taken(s,job) or s.trade.clues.has("asked:"+job): continue
		# 要有自己的相遇，不能靠替另一个人办过事跳过。刚来过的街坊给零客让一天。
		if s.trade.clues.get("met:"+job,s.day.day)>=s.day.day: continue
		if visit_day>0 and s.day.day<=visit_day+1 and not (job=="parcel" and s.foley.delivered): continue
		return job
	return ""

func _visits(s)->void:
	if visit_day==s.day.day: return
	var job:=_next_job(s)
	if job=="": return
	var pool:=WalkIns.stock(s)
	if pool.is_empty(): return
	var queue:Array=s.trade.queue
	var free:=[]
	var has_buyer:=false
	var fixed:={}
	for i in queue.size():
		var row:Dictionary=queue[i]
		var reserved:bool=row.story or row.seller or row.has("concert") or row.has("purpose")\
			or row.has("pickup") or row.has("bench_return") or row.has("followup") or row.id in s.trade._holds.values()
		var ordinary:bool=not reserved and row.get("priority",6)==6
		var random_regular:bool=not reserved and row.get("priority",6)==5 and row.get("regular",false) and row.get("qty",1)==1 and s.trade.level<=2
		var valid:bool=not ordinary and not row.get("both",false) and WalkIns._take(s,pool.duplicate(),row)
		if ordinary or (random_regular and not valid):
			# 轮到的熟客没找到中意的货，先把他的名额让给来托事的街坊。
			if random_regular: free.append(i)
			else: free.push_front(i)
		else:
			fixed[row.id]=true
			if valid: has_buyer=true
	if free.is_empty(): return
	# 没有确定能买的客人时，须给随后按现货匹配的零客留出一位。
	if not has_buyer:
		if free.size()<2: return
		fixed[JOBS[job].id if job in JOBS else "broker"]=true
		if WalkIns._match(s,pool,fixed).is_empty(): return
	var info:Dictionary=JOBS.get(job,{})
	if job=="case":
		var clues:Array=casebook.dialogue(s)
		info={"id":clues[1],"name":clues[2],"line":clues[3],"more":clues[4],"ask":clues[5]}
	var guest:=info.duplicate()
	for key in ["hello","question","answer","offer"]: guest.erase(key)
	if job=="parcel" and s.trade.clues.has("bought:parcel"):
		guest.line="上回在你这儿买的东西，儿子伸手就找着了。可这回包行李，一瞧见全家福，我就下不去手。"
	guest.merge({"kind":"cup","story":true,"seller":false,"offers":[],"budget":0,"priority":4,"keepsake":job})
	queue[free.back()]=guest
	visit_day=s.day.day
