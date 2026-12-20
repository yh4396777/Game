extends RefCounted
## A remembered visit is written on departure. Preparing tomorrow's queue,
## reopening a panel and replaying a line never count as meeting a person.

const CONTACTS := {
	"coffee":["咖啡取货人","coffee","交班前煮上了。整栋楼都是咖啡味。","上次早班只喝了开水。今天我自己来挑。","烘焙咖啡还有吗？"],
	"repair":["港口维修工","gloves","旧吊车又转起来了。试车的时候，半条街都在看。","零件没凑齐，那台吊车还在等。","干活的手套有吗？"],
	"clinic":["旧城区诊所","sealed_container","消毒间能用了。门口那条长凳终于空出来了。","那批东西没齐，消毒间还在借隔壁的。","这次只找密封容器。"],
	"lab":["企业实验室","water","上批水复测过了。报告上盖了章。","上次没拿到水，实验只能往后排。","有证明的极纯水，今天有吗？"]
}
const REGULARS := {
	"john":["老雷，给我看看%s。","%s还有吗？烟盒里只剩张旧船票了。","上回那包东西，我没舍得给人分。","昨儿老伙计来串门，开口就问起你。"],
	"bar":["今晚要换菜单。我想看看%s。","吧台刚腾了块地方，能放点%s。","那天你给的货，打烊前就用完了。","码头那桌人又把凳子搬到门口吹风去了。"],
	"office":["采购单上写的%s，成色得有八十分。","%s有吗？八十分起，我得拿回去验。","上回那批过了验收。总算有人肯签字了。","这次连外包装都要拍照存底。"],
	"broker":["%s还有吗？我转手也得挣点。","我找%s。你到底卖不卖？","上回那笔，过桥就有人接手了。","我收旧货。货船一走，买卖也跟着走。"],
	"engineer":["老雷，帮我找找%s。","修旧机器，还差点%s。","上回的东西用上了。现在能听清报时了。","我把那台老机器搬到了窗边，天线就用晾衣绳。"],
	"collector":["有%s吗？我带了只空匣子来。","这趟我只看%s。","那件已经摆进橱柜了。来人都要问它的来历。","我给每件旧货都留个空签，等知道来历再写。"]
}
const ACCESSORIES:=["dock_badge","memory_ring","old_lcd","company_pin","pocket_radio"]
# Each discovery is made in conversation. Taking the trinket off afterwards
# never removes the entry. John's answer needs the bartender's earlier lead.
const OBJECT_TALKS:={
	"dock_badge":["porter","认得这块工牌？","这铃铛是夜班的记号。有阵子码头没电，白班退下来，照着工牌上的铃铛给我们让道。","夜班的工牌","那枚小铃铛，原来是给夜班的人认路用的。"],
	"old_lcd":["collector","一星期怎么少一天？","旧港排班，干五天休一天。腕表只给你算班次。礼拜天？厂里可不认。","六格腕表","少的那一天不在表上。那会儿旧港按六天排一轮班。"],
	"pocket_radio":["engineer","这档还能收到什么？","嘘。听见了吗？「旧城围墙外通道开放。」拆迁队拿旧频段喊话，整点播一次。","整点的广播","工程师把指针往左拨了点。拆迁队在旧电台的频段上报路况，旧城墙外可以走了。"],
	"company_pin":["office","认得这枚别针？","抱歉，刚才没认出来。我们这批别针都交上去了。您那儿也要收回去吗？","收回的别针","企业职员一见别针就改了称呼。他说他们那一批已经收走了。"],
	"memory_ring":["bar","小铜勺是你们的？","开张那天，老约翰拿打弯的勺子做了一对戒指。我那枚还挂在酒柜上。这枚你得问他。","酒吧的铜勺","一对戒指，一枚在酒柜上。老约翰知道另一枚是给谁的。"],
	"ring_answer":["john","认得这枚戒指吗？","哈哈，给我自己打的。那时候合伙开酒馆，买不起招牌。我俩伸出手，客人就知道哪儿有酒。","两位合伙人","另一枚是老约翰给自己打的。那会儿他俩抬抬手，就算挂上了招牌。"]
}

static func accessory(g:Dictionary,s,clues:Dictionary) -> void:
	if g.story or g.seller or g.has("purpose") or g.has("pickup") or g.has("street_pick") or g.has("bench_return") or g.has("concert") or g.get("topic","")!="": return
	for key in OBJECT_TALKS:
		var row:Array=OBJECT_TALKS[key]
		if g.id!=row[0] or clues.has(key): continue
		if key=="ring_answer" and not clues.has("memory_ring"): return
		if key=="pocket_radio" and not s.market.flags.get("city_events",{}).has("demolition"): return
		var kind:String="memory_ring" if key=="ring_answer" else key
		if not s.inv.equipped.values().any(func(uid):return s.inv.items.get(uid,{}).get("kind")==kind): return
		if key=="company_pin": g.line="您好，打扰了。"+g.line
		g.ask_label=row[1]
		g.more=row[2]
		g.topic=key
		return

const LOCAL := {
	"porter":["换班铃一响，我得带点%s上船。","工棚缺%s。你这儿有吗？","工棚里还在传，上次的货是从你这儿买的。"],
	"baker":["明早开炉前想把%s备好。","赶在下一炉之前，我得买点%s。","上回带回去的东西，帮我省了一趟脚。"],
	"clerk":["路过，顺道问问你这儿有%s吗？","送完这条街就回局里。想捎点%s。","上回也从你这儿买，正好赶上最后一班车。"],
	"tailor":["关了铺子特地跑来看看%s。","隔壁说你这儿能买到%s。","上回的货我带回店里了，徒弟问了好几遍地址。"],
	"keeper":["楼上新来的住客在找%s。","前台刚来电话，还缺点%s。","上回你卖我的东西，住客说还挺顺手。"]
}

static func prepare(g:Dictionary,old:Dictionary,date:int,news:Dictionary,catalog:Dictionary) -> void:
	var n:=int(old.get("visits",0))
	if g.id=="tao":
		if n==0: return
		if not g.has("reply"):
			g.line=["下了班嗓子干。有能喝的水吗？","开工前先灌口水。还是老价钱？","饭我带了，水忘在工棚了。"][n%3]
		g.more=["饭盒的搭扣又松了。老梁以前一掰就好。","码头的长凳刷了漆，往后一靠，整件衣裳全红了。","停船那几天，我天天听见食堂那口锅响。"][n%3]+"\n明天还开门吧？"
		return
	if g.seller or g.story or g.has("purpose") or g.has("bench_return") or g.has("concert"): return
	if g.id=="bar" and g.kind=="wine" and g.min_q==40: return
	var label:String=catalog[g.kind].name
	if g.id in REGULARS:
		var lines:Array=REGULARS[g.id]
		g.line=lines[n%2]%label
		if n>0: g.more=lines[2 if old.last=="sold" else 3]
		if g.id=="broker" and n%2==1:
			g.ask_label="你收来干什么？"
			g.offer_label="卖。算你有眼光。"
		return
	if g.id not in LOCAL: return
	if g.kind=="water":
		if g.get("water_min",60)==60 and news.has("water"):
			g.line="有干净的水吗？最近管道里流出来的东西都他妈开始冒泡了。"
			g.more="拧开龙头，全是白沫。街口几栋楼都在排队接水。"
			g.ask_label="管道怎么了？"
			g.topic="water"
		return
	if g.get("both",false) or g.get("food_or_drink",false): return
	if g.id=="porter" and date>=9 and (news.has("strike") or (not g.get("food",false) and g.kind=="screw")):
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
	if n==0 or g.get("food",false) or g.kind in ["gloves","juice"]: return
	var lines:Array=LOCAL[g.id]
	g.line=lines[n%2]%label
	if g.min_q>1: g.line+="成色至少得有 %d 分。"%g.min_q
	if old.last=="sold" and not news.has("protest"): g.more=lines[2]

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
