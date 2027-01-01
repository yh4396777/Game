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

const CREW_OPEN:={
	"porter":"天车班要修理包。能匀两包吗？凑齐多给 %d G。一包也成。",
	"keeper":"住我那儿的检修工托我买修理包。两包，多给 %d G。只剩一包我也拿。"
}
const CREW_REPLY:="桥架两头各缺一包。凑齐了，今晚天车道就能试车。马达一响，隔半条街说话都得喊。"

static func shift(g:Dictionary,label:String,unit:String,pair_pay:int)->void:
	if g.kind=="kit":
		g.line=CREW_OPEN[g.id]%pair_pay
		g.ask_label="两包都用得上？"
		g.more=CREW_REPLY
		g.offer_label="我看看能匀多少。"
		return
	var reason:String={"porter":"夜班赶不上饭点","keeper":"有几位住客要赶早船","clerk":"邮局今天都得跑外堤"}[g.id]
	g.line="%s。我想捎点柜上这批%s。两%s多给 %d G，一%s也行。"%[reason,label,unit,pair_pay,unit]
	g.ask_label="一趟能带多少？"
	g.more="最多 %d %s。能在你这儿凑齐，就不用再雇人跑一趟。省下的脚钱归你。"%[g.shift_limit,unit]
	g.offer_label="我看看能匀多少。"

static func rain_cup(memory:String)->Dictionary:
	return {"id":"rain_return","name":"黑雨衣","kind":"cup","budget":80,
		"line":memory+"\n有搪瓷杯吗？","ask_label":"你说我差点死了。那晚你也在？",
		"offer_label":"我给你找个杯子。",
		"more":"我叫邱平。你最后一趟押货，架子塌了。我拿搪瓷杯敲铁管，底下回了两声。\n扒开一看，梁压着你的手。满脸是血，还是认那道铜缝才认出你的。\n那只杯子卖了。夜市失物摊楼下，收旧货的那家。",
		"priority":3,"story":true,"seller":false,"offers":[]}

const RAIN_PRICE:="买节干电池，我就在这儿录段话给你作证。我跟师父都可能丢饭碗。"

static func rain_statement(cup:Dictionary)->Dictionary:
	var opening:="你卖我的杯子，我带去守夜了。" if cup.last=="sold" else "上回跟你说的那两声，我夜里还听得见。"
	if not cup.get("asked",false): opening="我叫邱平。"+opening
	return {"id":"rain_return","name":"邱平","kind":"cell","budget":80,
		"line":opening+"\n收旧货的说你去过。他替我修好了录音机。厂里在追查你伤手那一班。\n"+RAIN_PRICE,
		"ask_label":"你师父怎么也扯进来了？","offer_label":"我先看看有没有电池。",
		"more":"那晚师父家孩子烧得直抽。他抱着往医院跑，我替他守门，没办换班。\n厂里咬定你翻墙进去偷货。可车是我放进去的，派车单也是我验的。\n师父一家四口靠他。我妈做透析，靠我。可那声「贼」，怎么能让你认？",
		"priority":3,"story":true,"seller":false,"offers":[]}

# 已约好上门的人按上一笔成交换需求。问过的来由留在追问里，不替老雷作答。
const NEIGHBOUR_VISITS:={
	"L":[
		["我替旧港广播室修机器，拆下来的螺丝又滚了一地。","不是停播了？","停的是发射台。每天的潮报，得靠那两台老机子抄下来。"],
		["昨晚把机壳拆开了，还缺点料。","机子怎么了？","灯丝烧了，线圈也焦了半边。如今得从三台里拼出一台来。"],
		["广播室没顶灯，入夜得摸着黑换台。","值夜的还在？","我值。海难频道一有人喊，港务台得听得到。"],
		["守灯人要听潮报。收音机得听得清港务台。","替哪座灯塔收的？","白塔礁。上回潮水进了屋，机子搁在地上，没救回来。"]],
	"R":[
		["雨巷邮局开了条外堤线。我在你这儿备点东西。","路上没处买？","堤上就一个卖报纸的。包带子又快断了，得垫一块布。"],
		["外堤一路淋到邮局。明天得把袋口补上。","裁缝那件雨衣呢？","我给你带来了。"],
		["又添了个跑外堤的，给他置点行头。","裁缝那件雨衣呢？","我给你带来了。"],
		["苇湾的船来取信袋。船长托我挑件结实的雨衣。","裁缝那件雨衣呢？","我给你带来了。"]],
	"T":[
		["我从临街旅店过来。新腾出两间房，还有几样没置齐。","先修哪间？","临街那间。前台的钥匙也没处搁，夜里总听见人翻抽屉。"],
		["旅店前台那只报时钟又罢工了。","差了几分？","整整一班船。客人从梦里赶到码头，船都靠对岸了。"],
		["夜船来得晚，旅客都坐在前台等。我想添点东西。","还是赶早船的？","这回是剧团，连人带箱子，把过道都占上了。"],
		["剧团想带台扇回去。拧到高档也得安静。","怕吵着客人？","怕抢了台上人的声音。领班说，合适就给剧场也订几台。"]]
}

static func neighbour(s,g:Dictionary)->void:
	var k:String=g.neighbour
	var step:int=g.neighbour_round
	var words:Array=NEIGHBOUR_VISITS[k][mini(3,step)]
	if step==4:
		words={
			"L":["灯塔那台收得清。值班室还缺一台，也得能听港务台。","还是阿源要的？","这一台给我自己。风一大，两边要对着抄，少听错几个数。"],
			"R":["上次的雨衣没漏。外堤那头也想带一件。","裁缝那件雨衣呢？","我给你带来了。"],
			"T":["剧场那台扇子好用。给旅店走廊也挑一台，高档别吵着人。","放哪头？","楼梯口。那儿对着天井，正好把凉风往里送。"]
		}[k]
	g.line=words[0]
	if step<3:
		var goods:=[]
		for kind in s.local_trade.BONDS[k].needs[step]: goods.append(s.inv.info(kind).name)
		var endings:Dictionary={
			"L":["%s，匀我一样就行。","%s，今儿先买一样。","%s，哪样有现货？"],
			"R":["%s，车筐里还装得下一样。","%s，有一样我就能补。","%s，我先捎一样。"],
			"T":["%s，先给我挑一样。","%s，我来碰个运气。","%s，你说摆哪样好？"]
		}
		g.line+="\n"+endings[k][step]%"、".join(goods)
	g.ask_label=words[1]
	g.more=words[2]
	g.offer_label="我拿给你瞧瞧。"

static func sale_line(g:Dictionary) -> String:
	if g.get("neighbour")=="R" and g.neighbour_round>=3: return "雨衣　成衣品质 75 以上，手缝的要有兜、针脚严实。"
	match g.get("id",""):
		"rain_return": return RAIN_PRICE if g.kind=="cell" else "我想买个搪瓷杯。"
		"first": return "兜里就 %d G。来点现成的，吃完我好回去补个觉。"%g.budget
		"dockworker": return "我只有 %d G，想给丫头买份口粮。"%g.budget
		"tao": return "给我挑瓶能喝的水，路上带着。"
	# Earlier lines may be about a worn keepsake or a previous repair.
	var request:String=g.get("line","")
	return request.get_slice("\n",request.count("\n"))

static func thanks(g:Dictionary) -> String:
	if g.has("neighbour"):
		var replies:Dictionary={
			"L":["成，广播室那台旧机子留给你拆零件。","我把广播室的收货地址写给你。","等我找着能收港务台的机子，就给灯塔送去。","这封信捎去白塔礁，阿源认得我的字。","这台我带去值班室。"],
			"R":["这把旧伞给你。下回我能捎件裁缝铺的雨衣来换。","邮局那边补货，往后也找你。","苇湾还想要件结实的雨衣。","拿这封信去苇湾，秋婶见过我的邮戳。","我给跑外堤的捎回去。"],
			"T":["这块布是旅店换下来的，给你留着。","旅店要补的货多，我把地址留下。","剧团还想找台开高档也安静的扇子。","这封信给潮声剧场的孟叔，他认我这家旅店。","这台放走廊，凉风能送到楼梯口。"]
		}
		return replies[g.neighbour][int(g.neighbour_round)]
	var line:=""
	if g.get("lead_return",false) or g.get("lead",false):
		line={"cloth":"正好，赶得上把袖子缝回去。","apple":"我闺女惦记这口苹果派好久了。",
			"screw":"得了，待会儿听我按两声车铃。","gloves":"工头这回扣不着我的钱了。",
			"raincoat":"还来得及，我这就给客人送去。"
		}.get(g.kind,"多谢，还惦记着我这件事。")
	elif g.id=="first": line="省得绕去旧街了，能多睡半个钟头。谢了，老板。"
	elif g.id=="dockworker": line="谢谢你，老雷。我这就给丫头送去。"
	elif g.id=="dockreturn": line="我得赶紧回去，牛奶该凉了。"
	elif g.id=="tao": line="正好够路上喝。谢了，老雷。"
	elif g.id=="rain_return":
		if g.kind=="cell": line="我叫邱平。那晚我替班，车是我放进厂的。"
		elif g.get("heard",false): line="往后这杯子就拿来喝茶。"
		else: line="谢了。我还得去趟夜市，找失物摊楼下收旧货的。"
	return line

static func callback(id:String,row:Dictionary) -> Dictionary:
	var data:Array=CONTACTS[id]
	var guest:={"id":"return_"+id,"name":data[0],"kind":data[1],"story":true,"priority":3,
		"seller":false,"offers":[],"budget":row.budget,"line":data[2 if row.kept else 3]+data[4],
		"more":"这趟只拿现货，今天就带走。","followup":id}
	if id=="lab": guest.water_min=90
	return guest

static func pickup_line(o:Dictionary,label:String) -> String:
	match o.id:
		"milo": return "来拿那三袋咖啡。尾款 260 G，我带着。"
		"coffee": return "早班快开了。说好的三袋咖啡，给我带上吧。"
		"worker": return "说好给丫头留的口粮，我带钱来了。"
		"tao": return "老雷，来拿你答应留给我的水。"
		"repair": return "吊车还架着呢。五份工业零件，两份绝缘材料，都齐了吗？"
		"clinic": return "诊所来取八瓶蒸馏水，还有六只密封容器。"
	if o.has("ml"): return "来取 %d mL 水。每瓶都要有水质达到 %d 的证明。"%[o.ml,o.min_q]
	if o.has("lines"): return o.get("pickup_line","来取订好的几样货。咱们照着单子核对一下。")
	return "来取订好的%s，%d 份。"%[label,o.qty]

static func response(o:Dictionary,kept:bool) -> String:
	if o.id=="milo": return "一班一袋。夜班那份，我单独拎。" if kept else "这是班里的钱，我得拿张退单回去。"
	if o.id=="worker":
		return "趁热给丫头送去。改天我再来。" if kept else "我去食堂碰碰运气。别等我了。"
	if o.id=="coffee":
		return "来得及，水刚烧上。" if kept else "下次别拿我的早班开玩笑。"
	if o.id=="tao": return "这下路上有水喝了。" if kept else "算了，我去隔壁问问。"
	if kept: return o.get("thanks","货齐了。我带回去。")
	return "单子作废，定金咱们算清楚。" if o.deposit else "明白了。我去别处找找。"
