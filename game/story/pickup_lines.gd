extends RefCounted
## 机位、发话人、单句台词、当下能给的回答。切镜和音响由表演层处理。
## 普通回答只换段。带 @ 的末句在柜台再次核对来客和实物后才成交。
static func scene(s,visit:String)->Dictionary:
	match visit:
		"raincoat": return _milo()
		"shipmates": return _cup(s)
		"peaches","custody","permit","mother","daughter": return _crossing(s,visit)
		"call": return _wire(s)
		"offer","recovery","again","ward": return _price(s,visit)
		"photo","return","meal": return _sun(s,visit)
	return {}

static func _milo()->Dictionary:
	return {
	"start":[
		["pair","黑雨衣","你还活着。",[
			["你是谁？","name"],["你怎么找到这儿的？","where"],["有屁快放。","quick"]]]
	],
	"name":[["collar","黑雨衣","我在电话里订过东西。","order"]],
	"where":[["pair","黑雨衣","隔着河就认出你这件夹克了。","order"]],
	"quick":[["collar","黑雨衣","成。那我只拿东西。","order"]],
	"order":[
		["collar","黑雨衣","我的咖啡呢？"],
		["pair","老雷","……三包。"],
		["pair","老雷","米洛。"],
		["pair","老雷","她呢？"],
		["collar","米洛","我还指望你告诉我呢。",[
			["你哪年生的？","born"],["你也管她叫妈？","born"]]]
	],
	"born":[
		["collar","米洛","别算了。我爸妈都好好地在西岸。"],
		["collar","米洛","十七岁那年，脑袋开了瓢。换完这块东西……"],
		["pair","米洛","又多了个妈。"],
		["pair","米洛","你小时候，在这铺子里爱躲哪儿？",[
			["柜台底下。","moth"],["你先说。","first"]]]
	],
	"first":[["collar","米洛","柜台底下。往左挪一点儿，能看见灯。","moth"]],
	"moth":[
		["rain","米洛","那只蛾子，撞了几下？"],
		["strikes","老雷","两下。"],
		["still","米洛","那好。说件晴天的事。"],
		["rain","老雷","有一年夏天，她……"],
		["strikes","老雷","等会儿。"],
		["rain","老雷","……操。"],
		["pair","米洛","我在旧港口给人拆义体。西岸退下来的货，堆在七号仓。"],
		["collar","米洛","那天试机子，我听见咱家楼梯响了。",[
			["哪一级？","stair"],["仓在哪儿？","address"]]]
	],
	"stair":[["rain","米洛","从底下数，第三阶。","address"]],
	"address":[
		["pair","米洛","引船桩。仓里按移交号排箱。我把查号的地方发你。"],
		["pair","老雷","等我打了烊，自己去听。"],
		["hand","老雷","三年了。我就盼有个大夫告诉我，你脑子里这段是装的。"],
		["collar","米洛","我找大夫问过。"],
		["pair","米洛","他问我，你用的哪一型。"],
		["till","米洛","咖啡……再给我订三包吧。明天来取。"],
		["till","老雷","三包 360 G。先放 100 G，取货再付 260 G。",[
			["接单，明天交货。","deposit"],["没把握，不收定金。","pass"]]]
	],
	"deposit":[["till","米洛","明天没货，退我这 100 G 就行。",[
		["先等等。",".."],["收 100 G 定金","@ordered"]]]],
	"pass":[["pair","米洛","那我明天也来。我还欠你个东西。","@declined"]]
	}

static func _cup(s)->Dictionary:
	var opening:Array
	match s.pickup.coffee:
		"kept": opening=[["pair","老雷","三包都拿走了。你一晚上睡几个钟头？"]]
		"broken": opening=[["pair","米洛","咖啡没拿着。我跟他们说了。"],["pair","老雷","他们？"]]
		_: opening=[["collar","米洛","船上俩人打赌，说我上回认错了门。"],["pair","老雷","赌什么？"],["collar","米洛","三包咖啡。"]]
	opening.append_array([
		["pair","米洛","头一回管她要三包，怕她听出来我一个朋友也没有。"],
		["collar","米洛","现在倒真凑齐了。两个换班的，东岸一个，西岸一个。"],
		["pair","米洛","一说那只蛾子，都认识。",[
			["你们坐一块儿喝？","mug"],["那晚我报名字，你听见了吗？","plate"]]]
	])
	return {"start":opening,
	"mug":[["pair","米洛","轮着用一个杯子。谁下班谁洗。"],["pair","老雷","那晚我报名字，你听见了吗？","plate"]],
	"plate":[
		["collar","米洛","听见了。后头那句也听见了。"],
		["badge","老雷","上车。谁问你叫什么，就照着牌子念。"],
		["truck","米洛","那你呢？"],
		["window","老雷","我他妈本地的。"],
		["pair","米洛","后来才想起来。你连回家的路都不知道。"],
		["pair","老雷","那时候，怕把她亲儿子打死了。"],
		["hand","老雷","我在堤底下泡了一宿。那一宿，特别盼着你是个假的。"],
		["collar","米洛","在车上，我也这么盼过。","@farewell"]
	]}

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
			var ask:="照片里穿花布鞋的，是不是岚？" if s.pickup.news_on else "穿花布鞋的这位，叫什么？"
			return {"start":[
				["sailor","素秋","雷老板，托你藏样东西。等我闺女下船就来取。"],
				["box","素秋","她外婆唱的数数歌。船上查老港话的录音，查到就扣。"],
				["box","老雷",ask],
				["sailor","素秋","岚姨。以前开你这间铺子的。西岸扣着她，说她替东岸收军报。"],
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
	choices.append(["验货棚那晚，我送他上车了。","return"])
	var opening:Array=[
		["dial","接线员","探访人和她什么关系？"],
		["caller","老雷","……"],
		["dial","接线员","这栏我得填。"],
		["caller","老雷","老顾客。"],
		["lan","岚","喂？"],
		["caller","老雷","今天怎么这么快？"],
		["lan","岚","这儿就一层。"],
		["knuckle","岚","维克，手还抖不抖？"],
		["caller","老雷","怎么认出我的？"],
		["lan","岚","你打电话，开口以前，总先清两下嗓子。"],
		["smile","岚","今天就一下。我还想，八成是戒烟了。"],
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
		["shoes","老雷","两岸的话我都会，那句怎么听不懂？"],
		["lan","岚","那是我们家里说的话。"],
		["caller","老雷","他们给我换成了，妈给你留了饭。"],
		["smile","岚","我可舍不得。那时候米多贵。"],
		["shoes","岚","我说，往里挪一点儿。"],
		["lan","岚","后头还有个人没进来呢。","ask"]],
	"return":[
		["lan","岚","我知道。你一捎信，米洛就往遣返处跑。"],
		["caller","老雷","他填的什么关系？"],
		["lan","岚","母子。"],
		["vic_smile","老雷","他倒不害臊。"],
		["lan","岚","他说你剩一个位子都能把他塞上车。这船上空那么多，他也想试试。"],
		["badge","岚","人家管他要证明。他往桌上一搁。你猜，牌上谁的名字？"],
		["vic_smile","老雷","他妈的。还没还我。"],
		["tram","接线员","还剩半分钟。",[
			["岚姨，我有个事，琢磨了三年。","last"],["我还想问你件事。","ask"]]]],
	"last":[
		["knuckle","老雷","明知道我跟你没关系。后来我每回打过去，你怎么还接？"],
		["lan","岚","维克。头一回，我就说你打错了。记得吧？"],
		["caller","老雷","记得。"],
		["lan","岚","第二天你又打。那回你找谁？",[
			["……找你。","you"]]]],
	"you":[["smile","岚","哎。","@hang"]]
	}

static func _price(s,key:String)->Dictionary:
	match key:
		"recovery": return {"start":[
			["patient","年轻人","从医院出来，头一回睡了个整觉。"],
			["patient","年轻人","大夫说多走走。我也不知道，怎么就走到你这儿了。"],
			["patient","年轻人","奇怪。你家灯罩里那只蛾子呢？","@reply"]]}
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
	var hi:="又是你。上回收咖啡的。" if s.trade.memories.has("coffee_rush") else "想买点什么？"
	var opening:=[
		["ice","老雷",hi],
		["crack","采购员","地方声音馆，第十一卷。柜台底下那段。"],
		["buyer","老雷","我七岁那年。"],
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
		["buyer","采购员","您不是把房子都买下来了吗？"],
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
		["sun","米洛","岚姨来信了。遣返处叫补张亲属合照。"],
		["sun","老雷","她手头哪有？"],
		["sun","米洛","她叫咱俩现照。"],
		["sun","老雷","等我换件衣服。"],
		["sun","米洛","她说就穿这件。怕你换了，她认不出来。"]]
	if s.wearing_glasses(): lead.append(["sun","米洛","倒是让你把墨镜摘了。拍通缉照呢？"])
	lead.append(["sun","老雷","往里挪一点儿。",[["按下快门","snap"]]])
	return {"start":lead,
	"snap":[
		["print","老雷","哎。晴天那事，再问一遍。"],
		["print","米洛","你小时候，在这铺子里，记不记得一件晴天的事？"],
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
	for value in path:
		if stage=="dialect" and i==5: heard=true
		var list:=exits(pages[stage][i])
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value!=int(value) or value<0 or value>=list.size(): return {}
		var jump:String=list[int(value)][1]
		if jump=="": i+=1
		else:
			stage=jump
			i=0
		if not pages.has(stage) or i>=pages[stage].size(): return {}
	return {"stage":stage,"i":i,"heard":heard,"row":pages[stage][i]}
