extends RefCounted
## A remembered visit is written on departure. Preparing tomorrow's queue,
## reopening a panel and replaying a line never count as meeting a person.

const Cast = preload("res://core/cast.gd")
const CONTACTS := {
	"coffee":["早班领班","coffee","交班前煮上了。整栋楼都是咖啡味。","上次早班只喝了开水。今天我自己来挑。","烘焙咖啡还有吗？"],
	"repair":["港口维修工","gloves","旧吊车又转起来了。试车的时候，半条街都在看。","零件没凑齐，那台吊车还在等。","干活的手套有吗？"],
	"clinic":["旧城区诊所","sealed_container","消毒间能用了。门口那条长凳终于空出来了。","那批东西没齐，消毒间还在借隔壁的。","这次只找密封容器。"],
	"lab":["企业实验室","water","上批水复测过了。报告上盖了章。","上次没拿到水，实验只能往后排。","有证明的极纯水，今天有吗？"]
}
const ACCESSORIES:=["dock_badge","memory_ring","old_lcd","company_pin","pocket_radio"]

const JOB_QUESTIONS := {
	"夜班照明":"多大的屋？", "雨夜送信":"拿什么裹信？", "客房热水":"要保温多久？",
	"补旅行袋":"针线也要吗？", "开炉备料":"想往面里加点什么？", "港务台广播":"平常听哪个台？",
	"客房通风":"怕吵？", "带兜雨衣":"还挑做工？", "旧绣样":"要整幅花样？"
}

static func _exchange(g:Dictionary, words:Array) -> void:
	g.line=words[0]
	g.ask_label=words[1]
	g.more=words[2]

static func prepare(g:Dictionary,old:Dictionary,date:int,news:Dictionary,catalog:Dictionary) -> void:
	var n:=int(old.get("visits",0))
	if g.seller or g.story or g.has("purpose") or g.has("bench_return") or g.has("concert") or g.has("lead") or g.has("lead_return"): return
	if g.id=="bar" and g.kind=="wine" and g.min_q==40: return
	var label:String=catalog[g.kind].name
	var profile := Cast.person(g.id)
	var speech: Dictionary = profile.get("speech",{})
	var sold:bool=n>0 and old.get("last")=="sold"
	if profile.get("type")=="regular":
		g.line=speech.requests[n%speech.requests.size()]%label
		g.offer_label=speech.get("offer","我给你找找。")
		g.ask_label=speech.get("ask","")
		if n>0:
			g.more=speech.sold if sold else speech.missed
			g.ask_label="上回的货怎么样？" if sold else speech.get("missed_ask","")
		if g.id=="broker" and n%2==1:
			g.offer_label="卖。先看看你出多少。"
		return
	if profile.get("type")!="buyer" and g.id!="family": return
	var local:bool=g.get("local_pick",false)
	g.offer_label=speech.get("offer","我找找，稍等。")
	if g.get("both",false):
		_exchange(g,["住客要赶船，能直接吃的和饮用水，两样都要。","不等开饭了？","船要提前走。我给他们打个包，路上也能吃。"])
		return
	if g.get("food_or_drink",false):
		_exchange(g,["来点吃的，喝的也行。我就剩这点钱了。","码头没开饭？","去晚了，锅底都让人刮干净了。我这班还得熬到天亮。"])
		return
	if g.kind=="water":
		var proof:int=g.get("water_min",60)
		if proof==60 and news.has("water"):
			_exchange(g,["有干净的水吗？最近管道里流出来的东西都他妈开始冒泡了。","管道怎么了？","拧开龙头，全是白沫。街口几栋楼都在排队接水。"])
			g.topic="water"
			return
		if proof<0:
			_exchange(g,["能匀点水吗？冲工具用，没测过也行。","沾什么了？","一层泥。趁没干，拿水一冲就掉。"])
			return
		if proof>60:
			_exchange(g,["我替人捎点%s，得有检测结果。"%("极纯水" if proof>=90 else "优质水"),"多少才肯收？","单子上写了，水质至少 %d。"%proof])
			return
	if not local and g.id=="porter" and g.kind!="water" and date>=9 and (news.has("strike") or (not g.get("food",false) and g.kind=="screw")):
		g.kind="meal"
		g.budget=350
		g.food=true
		g.min_q=1
		g.line="有没有能填饱肚子的东西？我今天身上就剩这些钱了。"
		g.ask_label="最近码头怎么样？"
		if news.has("strike"):
			g.topic="strike"
			g.more="装卸班罢工了。吊车全停着，港口的货得晚些到。"
		elif date<16:
			g.topic="meeting"
			g.more="装卸班正凑在一起谈工钱。有人提议停工，还没定。"
		else: g.more="下了工还得排队领钱。等轮到我，食堂早关门了。"
		return
	if g.get("food",false): return
	var errand:Array=profile.get("errands",{}).get(g.kind,[])
	var repeat:bool=old.get("kind")==g.kind
	if errand and (not (sold or repeat) or n%2==0 or speech.is_empty()):
		_exchange(g,errand)
	elif not speech.is_empty():
		if g.kind=="water": label="能喝的水"
		g.line=speech.requests[n%speech.requests.size()]%label
		g.ask_label=speech.get("ask","")
		g.more=profile.more
		if sold:
			g.ask_label="上回买的还合用吗？"
			g.more=speech.sold
	if g.kind!="water" and g.min_q>1: g.line+="成色至少得有 %d 分。"%g.min_q
	if news.has("protest") and g.id in ["porter","baker","keeper"]:
		g.ask_label="城门口吵什么呢？"
		g.more="又涨价了。街坊们正堵在旧城门口讨说法呢。"

static func question(g:Dictionary) -> String:
	if g.get("more","").is_empty(): return ""
	if g.get("street_pick",false): return "街坊怎么说的？"
	if g.id.begins_with("coast_"): return "这回还收什么？"
	if g.has("concert"): return "唱片找着了？" if g.id=="bar" else "哪儿还有那花样？"
	if g.has("purpose"): return JOB_QUESTIONS.get(g.purpose,"")
	if g.has("followup"): return "还是照上次下单？"
	if g.has("ask_label"): return g.ask_label
	match g.id:
		"vendor": return "你从哪儿进货？" if g.get("topic")=="number" else ""
		"unemployed": return "厂里出什么事了？"
		"steward": return "没检测过的呢？"
		"dockreturn": return "丫头吃上饭了？"
		"rain_return": return "上回你说的那口井呢？"
		"coffee_rush": return "这么急着要？"
		"bar": return "夜班客多吗？"
	return ""

static func sale_line(g:Dictionary) -> String:
	match g.get("id",""):
		"first": return "我身上就 %d G。来份能直接吃的就行。"%g.budget
		"dockworker": return "我只有 %d G，想给丫头买份口粮。"%g.budget
		"tao": return "给我挑瓶能喝的水，路上带着。"
	# Earlier lines may be about a worn keepsake or a previous repair.
	var request:String=g.get("line","")
	return request.get_slice("\n",request.count("\n"))

static func thanks(g:Dictionary) -> String:
	var line:=""
	if g.get("lead_return",false) or g.get("lead",false):
		line={"cloth":"正好，赶得上把袖子缝回去。","apple":"我闺女惦记这口苹果派好久了。",
			"screw":"得了，待会儿听我按两声车铃。","gloves":"工头这回扣不着我的钱了。",
			"raincoat":"还来得及，我这就给客人送去。"
		}.get(g.kind,"多谢，还惦记着我这件事。")
	elif g.id=="first": line="往后下了夜班，少走两条街。谢了，老板。"
	elif g.id=="dockworker": line="谢谢你，老雷。我这就给丫头送去。"
	elif g.id=="dockreturn": line="我得赶紧回去，牛奶该凉了。"
	elif g.id=="tao": line="正好够路上喝。谢了，老雷。"
	return g.name+"　「"+line+"」" if line!="" else ""

static func callback(id:String,row:Dictionary) -> Dictionary:
	var data:Array=CONTACTS[id]
	var guest:={"id":"return_"+id,"name":data[0],"kind":data[1],"story":true,"priority":3,
		"seller":false,"offers":[],"budget":row.budget,"line":data[2 if row.kept else 3]+data[4],
		"more":"这趟只拿现货，今天就带走。","followup":id}
	if id=="lab": guest.water_min=90
	return guest

static func pickup_line(o:Dictionary,label:String) -> String:
	match o.id:
		"coffee": return "早班快开了。说好的三袋咖啡，给我带上吧。"
		"worker": return "说好给丫头留的口粮，我带钱来了。"
		"tao": return "老雷，来拿你答应留给我的水。"
		"repair": return "吊车还架着呢。五份工业零件，两份绝缘材料，都齐了吗？"
		"clinic": return "诊所来取八瓶蒸馏水，还有六只密封容器。"
	if o.has("ml"): return "来取 %d mL 水。每瓶都要有水质达到 %d 的证明。"%[o.ml,o.min_q]
	if o.has("lines"): return o.get("pickup_line","来取订好的几样货。咱们照着单子核对一下。")
	return "来取订好的%s，%d 份。"%[label,o.qty]

static func response(o:Dictionary,kept:bool) -> String:
	if o.id=="worker":
		return "趁热给丫头送去。改天我再来。" if kept else "我去食堂碰碰运气。别等我了。"
	if o.id=="coffee":
		return "来得及，水刚烧上。" if kept else "下次别拿我的早班开玩笑。"
	if o.id=="tao": return "这下路上有水喝了。" if kept else "算了，我去隔壁问问。"
	if kept: return o.get("thanks","货齐了。我带回去。")
	return "单子作废，定金咱们算清楚。" if o.deposit else "明白了。我去别处找找。"
