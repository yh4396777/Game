extends RefCounted
## 机位、发话人、单句台词、当下能给的回答。切镜和音响由表演层处理。
## 普通回答只换段。带 @ 的末句在柜台再次核对来客和实物后才成交。
static func scene(s,visit:String)->Dictionary:
	match visit:
		"raincoat": return _milo(s)
		"shipmates": return _cup(s)
		"peaches","custody","permit","mother","daughter": return _crossing(s,visit)
		"call": return _wire(s)
		"offer","recovery","again","ward": return _price(s,visit)
		"photo","return","meal": return _sun(s,visit)
	return {}

# 先有一笔普通生意。只有老丁亲口提过拆仓，老雷才会接着问。
# 翻手册以前，米洛没看过老雷的纸。右灯、铆钉和两声响分三次揭开。
static func _milo(s)->Dictionary:
	var first:Dictionary=s.trade.memories.get("first",{})
	var warehouse:="老丁说你们在拆七号仓。拆到哪儿了？" if first.get("asked",false) else "你们船停哪儿？"
	var bread:=_shift(s)
	return {
	"start":[
		["counter","船工","老丁说等车的檐下开了家铺子。老板，卖咖啡吗？",[
			["你跟老丁一班？","crew"],["几个人喝？","count"]]]],
	"crew":[["counter","船工","对。清库船上的，我叫米洛。三班人的咖啡归我买。","berth"]],
	"count":[["counter","船工","船上三班人，老丁让我来问问。我叫米洛，跟他一个班。","berth"]],
	"berth":[
		["counter","老雷",warehouse],
		["counter","米洛","引船桩，七号仓。剩最后一排倒架子了。"],
		["counter","老雷","倒下来的时候，我的手就在底下。停战前，替海通押车。"],
		["counter","米洛","那排都是两边退下来的义手。我管试回传，接上面罩，一条条清。"],
		["counter","老雷","能替我找找那车的单子吗？"],
		["counter","米洛","能查船上的。你这只……也在医院练过抓握？",[
			["怎么，看得出来？","thumb"],["你也换过？","sleeve"]]]],
	"thumb":[["counter","米洛","那只手，摊开的时候，拇指先松。我练了半年才改过来。","seven"]],
	"sleeve":[["counter","米洛","十七岁，西岸。也是右手。","seven"]],
	"seven":[
		["counter","米洛","昨天接上条旧胳膊，里面还存了七秒。下着雨，一个女人弯下腰，说我回来了。"],
		["counter","米洛","怪就怪在，我住院那会儿，天天梦见她。"],
		["counter","老雷","穿花布鞋的？她还给你留了饭。"],
		["counter","米洛","你也见过她？先别说。她背后那扇窗，你记得吗？"],
		["book","米洛","我画过，先扣着。省得咱俩照着说。",[
			["我那张在楼上，等我拍下来。","fetch"],["不用看画。我记得。","recall"]]]],
	# fetch 的第一项只有从二楼拍下纸背才走到 pictured。柜台只能离席或凭记忆继续。
	"fetch":[["book","米洛","没找着？我还不急着上船。",[
		["我再上楼找找。","pictured"],["算了，我凭记性。","recall"]]]],
	"pictured":[["book","老雷","我拍下来了。先扣在这儿，谁也不许看。","lamps"]],
	"recall":[["book","老雷","那会儿我蹲在柜台底下。","lamps"]],
	"lamps":[
		["book","老雷","窗外是座桥。左灯是圆的，右边那盏怎么只剩半个？"],
		["book","米洛","窗角补了块铁皮。两颗铆钉，下沿有个尖，往下翘着。",[
			["把手册翻过来。","drawing"]]]],
	"drawing":[
		["drawn","米洛","这儿。右边挡住半盏。"],
		["drawn","米洛","我盖着底下这截。风一吹，它怎么响？",[
			["拿笔尾敲一下包角。","metal"]]]],
	"metal":[["brass","老雷","头一下，磕在包角上。",[["再敲一下木头。","wood"]]]],
	"wood":[["wood","米洛","……你看。",[["把底下那张纸挪开。","float"]]]],
	"float":[
		["float","米洛","红漆鱼漂。先碰铁，再碰木头。"],
		["float","老雷","你多大？"],
		["float","米洛","二十三。"],
		["counter","老雷","我五十二。那扇窗底下，我顶多七岁。"],
		["counter","米洛","那你给我说件晴天的事。",[
			["有年夏天，我……","summer"],["你先说。","loop"]]]],
	"summer":[["counter","老雷","……操。想不起来。你呢？","loop"]],
	"loop":[
		["counter","米洛","我只能想起她下楼。再往后想，雨又从头下。"],
		["counter","米洛","我手术前有爸有妈。睡一觉，怎么就多了个妈？你呢？"],
		["counter","老雷","我爸炖一锅肉，能吃仨礼拜。问他给没给我留饭，他能骂我半天。"],
		["counter","老雷","那七秒，还在你那儿吗？"],
		["counter","米洛","我亲手清掉了。不清，船上不收。"],
		["counter","老雷","给你留个铺里的号。查到什么，发给我。"],
		["float","米洛","你那张单子，我回船上问。这页你也拍一份吧。手册还得带回去记工。",[
			["拍下这页，手册还你。","coffee"]]]],
	"coffee":[
		["counter","米洛","对了，三班人，三袋烘焙咖啡。明天来取，能留吗？",[
			["三袋得三百六。","terms"],["你们换班，吃的怎么分？","bread"]]]],
	"bread":bread,
	"terms":[["counter","老雷","三袋 360 G。先付 100 G，明天取货再付 260 G。",[
		["我开张收条。","deposit"],["没把握，不收定金。","pass"]]]],
	"deposit":[["counter","米洛","写米洛。明天交不齐，得退班里 100 G。等我来取。",[
		["先等等。",".."],["收 100 G 定金","@ordered"]]]],
	"pass":[["counter","米洛","成。我让老丁拐一趟。单子我照样给你找。",[
		["再想想。",".."],["这单不接了。","@declined"]]]]
	}

static func _shift(s)->Array:
	var bakery=s.facilities.production.bakery
	if bakery.trips>0:
		if bakery.shipped<s.day.day:
			return [["counter","米洛","你家的面包，早班还藏了一个给我。凉了也还是软的。","terms"]]
		return [["counter","米洛","今早收了你家的面包。头班给我留了一个，夜里尝。","terms"]]
	if bakery.source!="":
		return [["counter","米洛","伙房试过你烤的面包，一个趁热掰，一个留到了夜班。收货票给你了吧？","terms"]]
	return [
		["counter","米洛","伙房的面包，软的叫头班挑光了。剩下的能拿来垫桌脚。"],
		["counter","米洛","你要是会烤，给替伙房带货的人尝两个。一个趁热掰，一个留到夜里。","terms"]]

static func _cup(s)->Dictionary:
	var opening:Array
	match s.pickup.coffee:
		"kept": opening=[["counter","米洛","三袋分了三个网兜，一班一袋。上回没分，夜班连袋子都没见着。"]]
		"broken":
			var due:int=s.market.refunds.get("milo",0)
			var refund:="还有 %d G 没退，班里得留个底。"%due if due>0 else "退的 100 G，我交还班里了。"
			opening=[["counter","米洛","咖啡没拿着。"+refund]]
		_: opening=[["counter","米洛","老丁去别家买咖啡了。我来送那张单子。"]]
	opening.append_array([
		["weigh","米洛","船上的过磅联。废铜，三吨半。两边的义体都算在一块儿。"],
		["weigh","老雷","船有名字，人倒没有。"],
		["counter","米洛","我问了给我装手的医院。他们说，病历烧了。",[
			["你也是晚上练？","night"],["仓里还有底单吗？","road"]]]])
	var read:Dictionary=s.harbor.trail.stories.read
	var route:Array
	if read.has("jetty_scale"):
		route=[["counter","老雷","那两版我都听了。连留饭那句话都一样。"],
			["counter","米洛","她本来想跟谁说？"],
			["counter","老雷","我也想问她。"]]
	elif read.has("pump_copy"):
		route=[["counter","老雷","我翻过泵房那联了。"],
			["counter","米洛","复检机留在引船桩。按那联的号找，不然光匣子就有三面墙。"]]
	elif read.has("bucket_tag"):
		route=[["counter","老雷","两件衣裳夹在一起，号我记下了。"],
			["counter","米洛","对。两件共一张签。老泵房拿这个号查底单。"]]
	else:
		route=[["counter","米洛","晾衣巷找那两件旧军衣。我在领口缝了两针白线。按移交号去老泵房查。"]]
	route.append_array([
		["counter","米洛","下回靠岸，也给我听听吧。有时候我都拿不准，那天是不是在船上睡着了。"],
		["counter","老雷","靠岸就来。查到的，给你留着。","@farewell"]])
	return {"start":opening,
	"night":[
		["counter","米洛","嗯。半睡半醒的，托着胳膊往前送。醒了问你，回家头一件事干什么。"],
		["counter","老雷","开灯。"],
		["counter","米洛","我也是。"],
		["counter","老雷","我还以为我学得快。","road"]],
	"road":route}

static func _crossing(s,key:String)->Dictionary:
	match key:
		"peaches":
			return {"start":[
				["sailor","女船工","有水果罐头吗？"],
				["sailor","老雷","黄桃。带拉环的。"],
				["sailor","女船工","你还记得？",[
					["普通的，一只手拧不开。","knee"],["上次没说，怎么称呼？","name"]]]],
			"knee":[["sailor","老雷","我在医院拿膝盖夹过。左腿上还一道口子呢。","name"]],
			"name":[
				["sailor","素秋","我叫素秋。闺女说，回来的头一天，要吃口冰凉的黄桃。"],
				["ice","老雷","糖水倒碗里。冻到边上起一圈薄冰。"],
				["crack","老雷","勺背一敲，全漂起来。"],
				["sailor","素秋","你还挺会过日子。"],
				["sailor","老雷","医院食堂。礼拜四。吃了九个月。",[["看看柜里还有没有。","@shop"]]]]}
		"custody":
			var ask:="照片里穿花布鞋的，是不是岚？" if s.pickup.news_on else "这双花布鞋……是岚姨吗？"
			return {"start":[
				["sailor","素秋","雷老板，托你藏样东西。等我闺女下船就来取。"],
				["box","素秋","她外婆唱的数数歌。船上查老港话的录音，查到就扣。"],
				["box","老雷",ask],
				["sailor","素秋","岚姨。槐树街九号的。西岸扣着她，说她替东岸收军报。"],
				["sailor","老雷","她？收军报？"],
				["sailor","素秋","一个师的兵都往她这儿打电话。她拿什么说清楚？"],
				["tape","素秋","上个月我还给她捎过眼镜。探访船联络处，"+s.pickup.NUMBER_PRINT+"。",[
					["东西留下。","keep"],["放我这儿未必安全。","refuse"]]]],
			"keep":[["box","素秋","就剩这盘了。",[
				["让我再想想。",".."],["收进背包　占一格","@stored"]]]],
			"refuse":[["tape","素秋","好。号码你留着。","@refused"]]}
		"permit":
			return {"start":[
				["dealer","旧货商","听说有人寄存过旧录音。想换张探访证吗？"],
				["dealer","老雷","拿带子换？"],
				["dealer","旧货商","带子你留着。写下谁交给你的。今晚电话就能通。","decide"]],
			"decide":[["dealer","旧货商","一个名字。",[
				["这行，多少钱一个名字？","ask"],["没听说过。","no"],["我给你写。","sign"]]]],
			"ask":[["dealer","旧货商","看这人认识多少人。","decide"]],
			"sign":[["dealer","老雷","她那班船正在靠岸。交了这张纸，她可能走不了。",[
				["把纸拿回来。",".."],["交出素秋的名字","@told"]]]],
			"no":[["dealer","老雷","带上你的纸。","@refused"]]}
		"mother":
			return {"start":[["together","素秋","我教了她一路。来，跟雷老板说谢谢。"],["together","女儿","……再来一罐。"],["together","老雷","再来一罐。","@introduce"]]}
	var first:=["alone","女儿","我妈还扣在码头问话。船已经走了。"] if s.pickup.broker=="told" else ["together","女儿","这回我会说了。谢谢。"]
	if s.pickup.tape_present(s):
		return {"start":[first,["box","女儿","外婆的数数歌，能还给我吗？",[["把「渡口·童谣」还给她","@returned"]]]]}
	return {"start":[first,[first[0],"老雷","那盘带子，我弄丢了。"],[first[0],"女儿","那你还记得怎么唱吗？"],[first[0],"老雷","我没敢听。","@lost"]]}

static func _wire(s)->Dictionary:
	var choices:=[["你什么时候知道他们打错了？","wrong"]]
	if s.water_book.complete(s): choices.append(["录那天，你说的到底是什么？","dialect"])
	choices.append(["您什么时候能过来？","return"])
	var opening:Array=[
		["dial","接线员","探访人和她什么关系？"],
		["caller","老雷","……"],
		["dial","接线员","这栏我得填。"],
		["caller","老雷","老顾客。"],
		["lan","岚","喂？"],
		["caller","老雷","从前得等您跑下楼。今天怎么这么快？"],
		["lan","岚","这儿就一层。"],
		["knuckle","岚","维克，手还抖不抖？"],
		["caller","老雷","怎么认出我的？"],
		["lan","岚","单子上写的，维克·雷恩，老顾客。一分钱东西没买过。"],
		["caller","老雷","我倒自己开了一家。西巷九号。"],
		["smile","岚","就你这张嘴，留得住人吗？"],
		["vic_smile","老雷","我把门修好了。朝里开的，往外跑得慢。"],
		["caller","老雷","有个叫米洛的小子，西岸的。他也画过您那扇窗。"],
		["lan","岚","下回让我也瞧瞧，你们俩怎么挤在那么小的地方。"],
		["smile","岚","你嗓子怎么还那样？雪茄没戒？"],
		["vic_smile","老雷","……快了。","ask"]]
	if s.pickup.call_on: opening=[["lan","岚","喂？维克？"],["caller","老雷","还有件事。","ask"]]
	return {"start":opening,
	"ask":[["lan","岚","我听着呢。",choices]],
	"wrong":[
		["lan","岚","一天十几回，我一接就说，打错了。有个小伙子说，知道。"],
		["caller","老雷","知道还打？"],
		["lan","岚","他说他花了三分钟的钱。能不能让他把三分钟说完。"],
		["tram","岚","后头有人笑。问，哎，你妈说什么了？"],
		["caller","老雷","你怎么说？"],
		["lan","岚","我说，回来想要点什么？我给你留着。"],
		["smile","岚","他要一把左撇子的剪刀。人家原来是个裁缝。","ask"]],
	"dialect":[
		["shoes","老雷","我看见您给机器披雨衣了。那天您蹲下来，说了句什么？"],
		["lan","岚","那是我们家里说的话。"],
		["caller","老雷","他们给我换成了，妈给你留了饭。"],
		["smile","岚","我可舍不得。那时候米多贵。"],
		["shoes","岚","我说，往里挪一点儿。"],
		["lan","岚","后头还有个人没进来呢。"],
		["caller","老雷","那间铺子，哪年盖的？"],
		["lan","岚","六三年。第二年那帮人来录的。盖房子以前那儿还是海呢。"],
		["vic_smile","老雷","我七岁那年，还得坐船才能到您柜台底下。","ask"]],
	"return":[
		["lan","岚","两边医院都回了函。确实有那么些病人往我店里打过电话。"],
		["lan","岚","长途账还给我了。现在就等排船。"],
		["caller","老雷","船到我去接您。"],
		["smile","岚","西巷九号。听见了。我认得路。"],
		["tram","接线员","还剩半分钟。",[
			["岚姨，还有件事。","last"],["我还想问你件事。","ask"]]]],
	"last":[
		["knuckle","老雷","头一晚上您说我打错了。后来那四晚，怎么还接？"],
		["lan","岚","你说你那只手，一碰鸡蛋就给捏烂。纸团还响不响了？"],
		["knuckle","老雷","您听。"],
		["smile","岚","嗯。没响。"],
		["lan","岚","第二天你又打。那回你找谁？",[
			["……找你。","you"]]]],
	"you":[["smile","岚","哎。","@hang"]]
	}

static func _price(s,key:String)->Dictionary:
	match key:
		"recovery": return {"start":[
			["patient","年轻人","从医院出来，头一回睡了个整觉。"],
			["patient","年轻人","大夫说多走走。我也不知道，怎么就走到你这儿了。"],
			["patient","年轻人","我认得那排桥灯。可你这窗外，怎么是电车道？","@reply"]]}
		"ward": return {"start":[
			["buyer","安德烈","有能盖住铁皮屋顶那点动静的东西吗？"],
			["buyer_away","安德烈","软和点的布也行。我给病房缝几副耳罩。",[["我给你找找。","@reply"]]]]}
		"again": return {"start":[
			["buyer","安德烈","那天回去，又听了一遍我那份。她说不认识外头那些人的时候，我挺难受。"],
			["buyer_away","老雷","那下回少听一遍。"],
			["buyer","安德烈","我想过来认认人。","@reply"]]}
	var terms:=[["再看一眼报价。","bid"],["今儿不卖。","keep"],["改天再谈。","@later"]]
	if s.water_book.has_reel(s): terms.insert(1,["我拿原带给你。","sell"])
	else: terms.insert(1,["我手里没那卷东西。","absent"])
	var hi:="又是你。上回收咖啡的。" if s.trade.memories.get("coffee_rush",{}).get("last")=="sold" else "想买点什么？"
	var opening:=[
		["ice","老雷",hi],
		["crack","采购员","地方声音馆，第十一卷。柜台底下那段。"],
		["buyer","老雷","从前还当那是我七岁那年。"],
		["buyer_away","采购员","就改一个地方。"],
		["buyer_away","采购员","这回，能让天晴着吗？"],
		["rain","老雷","雨怎么了？"],
		["buyer","采购员","我住过康复院。雨点一敲铁皮顶，半个病房往床底下钻。"],
		["buyer","老雷","你躲哪儿？"],
		["buyer_away","采购员","我睡上铺。爬下去，底下早没地方了。"],
		["buyer","采购员","旧片里，人声跟雨声压在一块儿。原卷能拆开。",[
			["你打算卖给谁？","quote"]]]]
	if s.pickup.offer=="absent": opening=[["buyer","安德烈","上回说的那卷带子，带回来了？","bid"]]
	return {"start":opening,
	"quote":[
		["bid_front","采购员","南边三家康复院。",[["把报价翻过来。","reverse"]]]],
	"reverse":[
		["bid_back","采购员","还有两岸的新兵营。他们订得多，病房那份就能便宜些。"],
		["buyer","老雷","这种东西，真有人信？"],
		["buyer","采购员","光听那句话，您也觉得是说给自己的吧？"],
		["buyer_away","采购员","我能给您单做一份。她说什么，由您定。"],
		["buyer","采购员","我给自己那份，她说……"],
		["rain","采购员","外头那些人？妈一个也不认识。我就你这么一个儿子。"],
		["buyer","老雷","你叫什么？"],
		["buyer","安德烈","……安德烈。","terms"]],
	"terms":[["buyer","安德烈","四千八。您想好了？",terms]],
	"bid":[["bid_front","安德烈","原带一盘。四千八百。",[["翻到背面","bid2"]]]],
	"bid2":[["bid_back","安德烈","三家康复院。两岸新兵营。","terms"]],
	"sell":[["bid_back","老雷","带子只此一盘。交出去，往后谁来用，我就管不着了。",[
		["放回去。",".."],["交出原带　收 4,800 G","@sold"]]]],
	"keep":[["buyer_away","老雷","安德烈。睡上铺那会儿，底下人往里挤挤，你下得去吗？"],["buyer","安德烈","挤挤能。",[["再想想。",".."],["不卖了。","@kept"]]]],
	"absent":[["buyer","安德烈","可惜了。您还记得多少？",[["够我自己用的。","@absent"]]]]}

static func _sun(s,key:String)->Dictionary:
	if key=="meal": return {"start":[["lan_door","岚","老板，有吃的吗？",[["我看看柜里。","@shop"]]]]}
	if key=="return":
		var answer:=[["妈。","mom"],["岚姨。","aunt"],["……欢迎光临。","shop"]]
		var entries:={"start":[
			["boots","老太太","老板，想打听个人。"],
			["boots","老雷","叫什么？"],
			["boots","老太太","名字我记得。他说现如今，叫那个名儿不大方便。"],
			["boots","老雷","干什么的？"],
			["boots","老太太","裁缝。"],
			["lan_door","老太太","你管这叫快戒了？",answer]]}
		for name in ["mom","aunt","shop"]:
			entries[name]=[
				["lan_door","岚",{"mom":"哎。","aunt":"哎，维克。","shop":"这句还得练练。"}[name]],
				["lan_door","岚","那裁缝再来，你告诉他一声。我给他找着了。"],
				["lan_door","老雷","下趟船不一定有他。搞不好得等几年。"],
				["lan_door","岚","你急着关门？"],
				["sun","老雷","不急。"],
				["lan_door","岚","船上那顿饭，实在是不好吃。"],
				["lan_door","岚","老板，有吃的吗？",[["看看货架。","@"+name]]]]
		return entries
	var lead:=[
		["sun","米洛","探访船捎来岚姨的信。她想看看咱俩的合照。"],
		["sun","老雷","咱俩哪有合照？"],
		["sun","米洛","她叫咱俩现照。"],
		["sun","老雷","等我换件衣服。"],
		["sun","米洛","就穿这件吧。红夹克，隔着河都认得。"]]
	if s.wearing_glasses(): lead.append(["sun","米洛","倒是让你把墨镜摘了。拍通缉照呢？"])
	lead.append(["sun","老雷","往里挪一点儿。",[["按下快门","snap"]]])
	return {"start":lead,
	"snap":[
		["print","老雷","哎。晴天那事，再问一遍。"],
		["print","米洛","桥脚那间铺，你想得起一件晴天的事吗？"],
		["print","老雷","小时候，还是没有。"],
		["print","米洛","那你让我问个屁。"],
		["sun","老雷","今儿有了。"],
		["print","老雷","大晴天的，有个傻子穿着雨衣来跟我照相。"],
		["sun","米洛","我就这一件像样的。","@print"]]}

# 对话位置只保存走过的选择序号，回读必须从首句逐次走通，不接受跳到收款的页码。
static func exits(row:Array)->Array:
	if row.size()<4: return [["",""]]
	if row[3] is String: return [["",row[3]]]
	return row[3]

static func locate(pages:Dictionary,path:Array)->Dictionary:
	if path.size()>384 or not pages.has("start"): return {}
	var stage:="start"
	var i:=0
	var heard:=false
	var pictured:=false
	for value in path:
		if stage=="dialect" and i==5: heard=true
		var list:=exits(pages[stage][i])
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value!=int(value) or value<0 or value>=list.size(): return {}
		var jump:String=list[int(value)][1]
		if stage=="fetch" and jump=="pictured": pictured=true
		if jump=="": i+=1
		else:
			stage=jump
			i=0
		if not pages.has(stage) or i>=pages[stage].size(): return {}
	return {"stage":stage,"i":i,"heard":heard,"pictured":pictured,"row":pages[stage][i]}
