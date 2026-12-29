extends RefCounted
## 只保存不能由 Day、Trade 和真实库存还原的里程碑。金币始终由 Day 记账。
const VERSION := "design-v0.28.0"
const Growth=preload("res://shop/growth.gd")
const Prices=preload("res://shop/street_prices.gd")
const COST := [0,0,390,1100,2800,6400,13600,28000]
const KIT := ["plank","plank","fitting","electronic","beef","water","cup","open_plate"]
const PARTS := {"till":["plank","electronic"],"shelf":["plank","fitting"],"sign":["open_plate"]}
const AMOS := ["我以前也经常跟人谈生意。","只要他们肯付钱。","滚。"]
const INTRO_LINE:="又梦见停火那天了。妈提着空桶，认出了车上的我。"
const PHONE_LINE:="阿莫斯。昨晚托他找个坐着干的活。再找不着就得卖铺子了。"
const OLD_SLIP:="七号车的单子翻出来了。"
const BAG_LINE:="押夜车的滤罐还在。肩带补好了，膝盖凑合用吧。"
const WALK_LINE:="过了废井就是木箱。拆点旧货卖了，先把明天的饭钱挣出来。"
const FIRST_SHIFT:="雨巷那位街坊换了晾衣绳，长的捆车去了。晾衣巷木架上剩的旧料，谁用得上都能挑。"
const FOG_ROUTE:="他说从铺门往东走。他戴着滤罐走过，回来认的是我家门灯。"
var modern := false
var stage := ""
var rank := 0
var report := {}
var acknowledged := 0
var settled := 0
var flags := {}
var deliveries := []
var supply_serial := 0
var counter_book:=preload("res://shop/counter_book.gd").new()

func fresh(s) -> void:
	counter_book=preload("res://shop/counter_book.gd").new()
	modern=true
	s.day.event_driven=true
	stage="intro"
	s.day.cash=0
	s.market.day_start=0
	s.inv.init_stock()
	s.inv.shelves=5
	for i in s.inv.owned(): s.inv.remove(i.id)
	s.inv.starter_bag()
	s.harbor.issue_shades(s)
	s.inv.opening_kit=true
	s.feet=Vector2(400,465)
	s.level=2
	s.day.record(INTRO_LINE)

func floor_open(s,n:int) -> bool:
	if not modern or s.away() or n in [1,2]: return true
	return s.facilities.expansions.has("third" if n==3 else "base")

func can_leave(s) -> String:
	if not s.ending.is_empty(): return "营业终止"
	if stage=="intro": return "" if flags.has_all(["mobile","read_tip","bag"]) else objective(s)
	if stage!="trading": return objective(s)
	if s.day.shop=="open": return "店还开着呢，要不干脆把钱也留在柜台上？"
	if acknowledged!=s.day.day: return "今天还没开张。" if s.day.shop=="fresh" else "请完成营业并确认打烊报告。"
	if s.day.raid!="fresh":
		return ["今天已经出去过了。","再出去一趟？我这两条腿可没答应。","今天的破事已经够多了。"][posmod(hash([s.draw_seed,s.day.day]),3)]
	return ""

func plans_waiting()->bool:
	return stage=="setup" and not flags.has("prints")

func phone_task()->String:
	if stage=="intro" and flags.has("mobile") and not flags.has("read_tip"): return "读短信"
	if plans_waiting(): return "看图纸"
	return ""

func objective_key()->int:
	if phone_task()!="": return KEY_P
	return KEY_E if stage=="intro" and not flags.has("bag") else 0

func pocket(key:String) -> bool:
	return not modern or stage!="intro" or flags.has(key)

func amos_unread(s) -> bool:
	if stage=="intro": return not flags.has("read_tip")
	return s.day.day>=2 and not flags.has("read_shop_sms") and not flags.has("reply")

func unread_count(s) -> int:
	var count:=int(amos_unread(s))
	if stage=="trading":
		if s.water_book.unread(s): count+=1
		for job in s.neighbours.LETTERS:
			if s.neighbours.unread(s,job): count+=1
	return count

func unread(s) -> bool:
	return unread_count(s)>0

func guiding(s) -> bool:
	return modern and (stage!="trading" or (s.day.day==2 and acknowledged<2))

# 场景、日志和键鼠共用同一件正在等玩家处理的物件。手机和账单没有场景脚点。
func guide(s) -> String:
	if not guiding(s) or not report.is_empty() or phone_task()!="": return ""
	match stage:
		"intro":
			if not flags.has("mobile"): return "bedside"
			return "closet_home" if not flags.has("bag") else "door"
		"walk":
			if not flags.has("lost"): return "well"
			if not flags.has("plan"): return "stall"
			return "exit" if complete(s) else "opening_box"
		"setup":
			if not flags.has("till"): return "till"
			return "sign" if flags.has("shelf") and displayed(s) else "shelf"
		"ready": return "bed"
	if s.day.shop=="fresh": return "sign"
	if s.day.shop=="open": return "till"
	return ""

func objective(s) -> String:
	if stage=="intro" and phone_task()!="": return "阿莫斯发来了短信。"
	if plans_waiting(): return "手机里有阿莫斯发来的图纸。"
	if stage!="trading":
		match guide(s):
			"bedside": return "手机还在床头充电。"
			"closet_home": return "缝好的旧包挂在二楼柜门上。"
			"door": return "一楼的门通往旧街。"
			"well": return "废井边的路障挡着路。"
			"stall": return "井边的摊子上有人在买水。"
			"opening_box":
				if s.inv.list_at("bag").is_empty(): return "清仓的木箱在水摊后头。"
				return "木箱里还有%s没装进包。"%missing_parts(s)
			"exit": return "开店的东西齐了，沿来路回家。"
			"till": return "一楼柜台还缺台收银机。"
			"shelf":
				if not flags.has("shelf"): return "柜台右边正好放得下薄柜。"
				return "薄柜里还没摆货。" if s.inv.owned().any(opening_product) else "手头没货，先看看薄柜。"
			"sign": return "门边那对钩子正好挂营业牌。"
			"bed": return "上楼睡一觉，明早开张。"
	if not report.is_empty(): return "今天的账还没看过。"
	if s.day.shop=="fresh": return "门上还挂着歇业牌。"
	if s.day.shop=="open": return "柜台前有人在等。"
	if s.away(): return ""
	return "已经打烊了，街上还亮着灯。" if s.day.raid=="fresh" else "今晚已经出去过了。"

func walk(s) -> void:
	stage="walk"
	s.day.record(WALK_LINE)
	s.day.hour=9
	s.feet=Vector2(305,615)
	s.level=1
	s.run.patrols.clear()
	for kind in KIT:
		var uid:String=s.inv.add(kind,"opening_box",50,"旧街 · 木箱")
		if uid!="" and kind=="water":
			s.inv.items[uid].quality=80.0
			s.inv.items[uid].proof=2

func _needed(s) -> Array:
	var left:Array=[]
	for kinds in PARTS.values(): left.append_array(kinds)
	for i in s.inv.list_at("bag"): left.erase(i.kind)
	return left

func complete(s) -> bool:
	return _needed(s).is_empty()

func missing_parts(s) -> String:
	var left:=_needed(s)
	var parts:=PackedStringArray()
	while left:
		var kind:String=left[0]
		var count:=left.count(kind)
		var title:String={"open_plate":"营业牌","electronic":"旧电子零件"}.get(kind,s.inv.info(kind).name)
		parts.append(title+("×%d"%count if count>1 else ""))
		for i in count: left.erase(kind)
	return "、".join(parts)

func opening_product(item:Dictionary)->bool:
	return item.kind in ["beef","cup"] or (item.kind=="water" and item.get("ml",0)>0)

func displayed(s) -> bool:
	if s.inv.list_at("shelf").any(opening_product): return true
	return flags.has("view_shelf") and not s.inv.owned().any(opening_product)

func _take(s,kinds:Array) -> bool:
	var remove:=[]
	var left:=kinds.duplicate()
	for i in s.inv.owned():
		if i.kind in left and i.get("order","")=="":
			remove.append(i.id)
			left.erase(i.kind)
	if not left.is_empty(): return false
	for id in remove: s.inv.remove(id)
	return true

func do_step(s,key:String) -> String:
	var d=s.day
	match key:
		"mobile":
			if stage!="intro" or flags.has(key): return objective(s)
			flags.mobile=true
			d.record("海峡停火那天，喇叭里喊完停火，又叫七号车不许在西巷停。阿莫斯开车，我押水。我俩就生在这条巷子里。")
			return PHONE_LINE
		"bag":
			if stage!="intro" or not flags.has_all(["mobile","read_tip"]) or flags.has(key): return objective(s)
			flags.bag=true
			flags.cabinet=true
			d.record("阿莫斯说，七号车的单子上有妈的手印。他替旧街清仓的店搬货，拿工钱抵了个木箱给我。背上旧包，去废井后头取。")
			return BAG_LINE
		"well":
			if stage!="walk" or flags.has("lost"): return objective(s)
			s.harbor.drop_shades(s)
			flags.lost=true
			d.hour=11
			d.record("丢失的墨镜 · 左镜腿那道铜缝还是我自己补的。现在井里只剩一圈水纹。")
			return "操！戴了十几年的镜子……一道坎都迈不利索，还押个屁的车。"
		"stall","stall_name":
			if not flags.has("lost") or stage!="walk" or flags.has("plan"): return objective(s)
			s.water_book.public_name=key=="stall_name"
			flags.plan=true
			d.hour=13
			var note:="摊主肯在西巷卸货，下夜班的人能少走两条街。我回了阿莫斯，房子不卖了，妈的杂货铺重开。"
			if s.water_book.public_name:
				d.record("我在水摊的寻人纸上写了真名。七号车押车人，维克·雷恩。\n"+note)
				return "他把纸挂出去了。打头一个念出我名字的，嗓子哑得厉害。"
			d.record(note)
			return "能坐着干的活……嘿，我打小就坐在我妈柜台后头。"
		"prints":
			if stage!="setup" or flags.has(key): return objective(s)
		"till","shelf":
			if stage!="setup" or not flags.has("prints") or flags.has(key): return objective(s)
			if key=="shelf" and not flags.has("till"): return objective(s)
			if not _take(s,PARTS[key]): return "把木板和配件从柜里取回来。"
			d.hour=mini(20,d.hour+1)
		"sign":
			if stage!="setup" or not flags.has("till") or not flags.has("shelf") or not displayed(s): return objective(s)
			if not _take(s,PARTS[key]): return "先取回营业牌。"
			s.inv.opening_kit=false
			stage="ready"
			d.hour=21
			d.record("维克·雷恩。雇佣兵那行划掉。往后，西巷杂货铺。")
		_: return objective(s)
	flags[key]=true
	return {"prints":"两块板，一块搭台，一块做柜子。","till":"还响。小时候妈一听这声，就知道我在偷摸练手。","shelf":"这窗缝漏风，货得往里搁点。","sign":"维克·雷恩，杂货铺老板。嘿，比雇佣兵好听点儿。"}.get(key,"")

func return_home(s) -> String:
	if stage!="walk" or not flags.has("plan") or not complete(s): return objective(s)
	s.inv.finish_run(true)
	s.day.raid="returned"
	s.day.hour=17
	s.feet=Vector2(305,615)
	s.level=1
	stage="setup"
	return ""

func sleep_error(s) -> String:
	if not s.ending.is_empty(): return "营业终止"
	if stage=="ready": return ""
	if s.day.shop=="open": return "让顾客自己收钱？真是个天才的主意。"
	if stage=="trading" and s.day.shop=="fresh": return "一毛钱还没赚，就想着睡觉？"
	if stage!="trading" or s.away() or s.day.shop=="open" or acknowledged!=s.day.day: return "还不能睡。"+objective(s)
	if settled>=s.day.day: return "今晚已经睡过了。"
	return ""

func before_sleep(s) -> void:
	var d=s.day
	settled=d.day
	if stage=="ready":
		stage="trading"
		rank=1
		d.day=2
		d.cash=100
		d.hour=7
		d.shop="fresh"
		d.raid="fresh"
		d.record("阿莫斯说是还小时候欠我妈的早饭钱。他转来 100 G，托轮渡食堂送了吃喝。送饭的姑娘顺手垫好了卡住的卷闸门。")
		# 开店木箱的食品可留在旧街，也可能已被吃掉。随开业金送来的这份货只入库一次。
		var stock:={}
		for kind in ["meal","water","meal","water"]:
			var uid:String=s.inv.add_restock(kind,50,"阿莫斯的开业礼")
			if uid=="": continue
			if kind=="water": s.inv.items[uid].proof=1
			stock[kind]=stock.get(kind,0)+1
		var receipt:PackedStringArray=[]
		for kind in stock: receipt.append("%s × %d"%[s.inv.info(kind).name,stock[kind]])
		if receipt: d.record("阿莫斯的开业礼已入柜，%s。"%"、".join(receipt))
	else:
		d.hour=22

const REPORT_KEYS:=["商品销售","订单收入","商品采购","店铺升级","其他收支"]

func close(s) -> void:
	var d=s.day
	if not modern or not s.ending.is_empty() or stage!="trading" or d.shop!="closed" or not report.is_empty() or acknowledged>=d.day: return
	# 名额不足的旧单也要在关店时结清，绝不拖到下一轮重复处理。
	for order in s.market.orders.values():
		if order.due<=d.day: s.market.resolve_due(s,order)
	d.hour=18
	report=s.trade.report(s)

func ack(s) -> bool:
	if not s.ending.is_empty() or report.is_empty() or report.date!=s.day.day or acknowledged>=s.day.day: return false
	acknowledged=s.day.day
	s.day.receipts.clear()
	report.clear()
	return true

# 只在翻过第一张真实账单后回想，不代替开门、问路或出发。
func closing_thought(s)->String:
	if stage!="trading" or s.day.day!=2 or acknowledged!=2 or not flags.has("sign"): return ""
	var first:Dictionary=s.trade.memories.get("first",{})
	if first.get("asked",false):
		return "风直往膝盖上钻。去晾衣巷找点补窗的料，值不值得耗这趟滤罐？"
	if first.get("last")=="sold":
		return "明天还得进货。门外那卷篷布倒有条好边，裁下来兴许能换点钱。"
	return "吃饭和进货都要钱。以前押夜车靠滤罐穿雾，今晚也能去门外找点旧料。"

func upgrade(s) -> String:
	if rank>=7: return "铺子已经扩到头了。"
	if stage!="trading" or s.away() or report or not s.ending.is_empty(): return "回店看完账再谈扩建。"
	if not Growth.allows(s,"upgrade"): return "先开张做成一笔买卖。"
	if not s.day.post(-COST[rank+1],"升级","店铺"): return "金币不足"
	rank+=1
	# 晨间扩店赶得上当天陈列。已经开门的报价和约好的人不重新抽取。
	if s.day.shop=="fresh":
		s.market.flags.shop_rank=rank
		s.trade.level=rank
		s.prepare_counter()
	return ""

func dump() -> Dictionary:
	return {"design":VERSION,"modern":modern,"stage":stage,"rank":rank,"counter_book":counter_book.dump(),
		"report":report.duplicate(true),"ack":acknowledged,"settled":settled,"flags":flags.duplicate(true),
		"deliveries":deliveries.duplicate(true),"serial":supply_serial}

func restore(data:Dictionary,s) -> bool:
	if data.get("design")!=VERSION or data.has("legacy") or not data.has_all(dump().keys()): return false
	if not data.modern is bool or not data.stage is String: return false
	if not data.report is Dictionary or not data.flags is Dictionary or not data.deliveries is Array: return false
	for val in [data.rank,data.ack,data.settled,data.serial]:
		if not whole(val) or val<0: return false
	if data.flags.has("reply") and (not whole(data.flags.reply) or int(data.flags.reply) not in [0,1,2]): return false
	modern=data.modern
	stage=data.stage
	rank=int(data.rank)
	report=data.report.duplicate(true)
	acknowledged=int(data.ack)
	settled=int(data.settled)
	flags=data.flags.duplicate(true)
	if not counter_book.restore(data.counter_book,s): return false
	if not Prices.valid(s,flags): return false
	if stage=="intro" and flags.has("bag") and not flags.has_all(["mobile","read_tip"]): return false
	if flags.has("hand_hint"):
		if stage!="trading" or not flags.hand_hint is String or flags.hand_hint not in preload("res://shop/handcraft.gd").DISCOVERY: return false
	for key in ["mobile","read_tip","bag","read_shop_sms","tried_feature"]:
		if flags.has(key) and flags[key]!=true: return false
	if stage=="intro" and flags.has("read_tip") and not flags.has("mobile"): return false
	for key in ["sale_days","last_sale"]:
		if flags.has(key):
			if not whole(flags[key]) or flags[key]<0 or flags[key]>s.day.day: return false
			flags[key]=int(flags[key])
	deliveries=data.deliveries.duplicate(true)
	supply_serial=int(data.serial)
	if not preload("res://shop/supplies.gd").valid(self,s.inv): return false
	if not modern: return true
	if stage not in ["intro","walk","setup","ready","trading"] or rank<0 or rank>7: return false
	if (stage=="walk")!=(s.away() and stage!="trading"): return false
	s.inv.opening_kit=stage in ["intro","walk","setup"]
	if stage=="trading" and rank<1: return false
	if stage!="trading" and (rank!=0 or s.day.day!=1): return false
	if acknowledged>s.day.day or settled>s.day.day: return false
	if not report.is_empty():
		if not report.has_all(["date","rows","net","cash","arrived","count"]) or not report.rows is Dictionary: return false
		if report.rows.size()!=REPORT_KEYS.size() or not report.rows.has_all(REPORT_KEYS): return false
		for val in report.rows.values()+[report.date,report.net,report.cash,report.arrived,report.count]:
			if not whole(val): return false
		if report.cash!=s.day.cash or report.count<0 or report.arrived<0: return false
		if report.date!=s.day.day or acknowledged>=s.day.day or s.day.shop!="closed": return false
	return true

static func whole(n:Variant) -> bool:
	return (n is int or n is float) and is_finite(n) and absf(n)<=9007199254740991 and int(n)==n
