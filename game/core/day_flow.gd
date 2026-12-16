extends RefCounted
## 只保存不能由 Day、Trade 和真实库存还原的里程碑。金币始终由 Day 记账。
const VERSION := "design-v0.17.0"
const COST := [0,0,500,1500,5000,12000,30000,80000]
const KIT := ["plank","plank","fitting","electronic","beef","water","cup","open_plate"]
const AMOS := ["我以前也经常跟人谈生意。","只要他们肯付钱。","滚。"]
var modern := false
var legacy := false
var stage := ""
var rank := 0
var report := {}
var acknowledged := 0
var settled := 0
var flags := {}
var deliveries := []
var supply_serial := 0

func fresh(s) -> void:
	modern=true
	s.day.event_driven=true
	stage="intro"
	s.day.cash=0
	s.market.day_start=0
	s.inv.init_stock()
	for i in s.inv.owned(): s.inv.remove(i.id)
	s.inv.starter_bag()
	s.inv.opening_kit=true
	s.feet=Vector2(400,465)
	s.level=2
	s.day.record("最后一根。没酒，没烟，没钱。倒是还有一屁股账单。")

func adopt(s) -> void:
	if modern: return
	modern=true
	s.day.event_driven=true
	legacy=true
	stage="trading"
	rank=maxi(1,s.trade.level)
	s.run.untimed=true
	s.trade.event_driven=true
	s.run.exit_time=0.
	if s.day.shop=="missed" or s.day.raid!="fresh" or s.day.shop=="closed":
		acknowledged=s.day.day
	s.day.record("旧店续营 · 库存、已开楼层和原有背包均保留。")

func floor_open(s,n:int) -> bool:
	if not modern or legacy or s.away() or n in [1,2]: return true
	return s.facilities.expansions.has("third" if n==3 else "base")

func can_leave(s) -> String:
	if stage=="intro": return "" if flags.has("bag") and flags.has("cabinet") else "先看看旧柜和随身包。"
	if stage!="trading": return objective(s)
	if acknowledged!=s.day.day: return "今天还没开张。" if s.day.shop=="fresh" else "请完成营业并确认打烊报告。"
	if s.day.raid!="fresh": return "今天已经出过门了。"
	return ""

func objective_key()->int:
	if stage=="intro":
		if not flags.has("cabinet"): return KEY_E
		if not flags.has("bag"): return KEY_TAB
	if stage=="setup" and not flags.has("prints"): return KEY_P
	return 0

func objective(s) -> String:
	match stage:
		"intro":
			if not flags.has("cabinet"): return "查看老旧储物柜"
			return "查看随身包" if not flags.has("bag") else "下楼，从临街门去旧城"
		"walk":
			if not flags.has("lost"): return "跨过废井旁的路障"
			if not flags.has("plan"): return "看看街边小店卖什么"
			return "取齐开店物资，向左回家" if not complete(s) else "从街口回家"
		"setup":
			if not flags.has("prints"): return "手机 · 已订购，领取两张蓝图"
			if not flags.has("till"): return "在一楼柜台位置装好收银台"
			if not flags.has("shelf"): return "在柜台右侧架起薄柜"
			if s.inv.list_at("shelf").is_empty(): return "把首批商品移入薄柜"
			return "在临街门旁的玻璃上挂起营业牌"
		"ready": return "上床睡觉，明天开始营业"
	if not report.is_empty(): return "请确认打烊报告"
	if s.day.shop=="fresh": return "到门旁翻开营业牌"
	if s.day.shop=="open": return "收银台接待  %d / %d" % [s.trade.served,s.trade.total]
	if s.away(): return ""
	return "去临街门夜探，或上床休息" if s.day.raid=="fresh" else "整理带回的物资，上床休息"

func walk(s) -> void:
	stage="walk"
	s.day.hour=9
	s.feet=Vector2(305,615)
	s.level=1
	s.run.patrols.clear()
	for kind in KIT: s.inv.add(kind,"opening_box",50,"旧街 · 木箱")

func complete(s) -> bool:
	var left:=KIT.duplicate()
	for i in s.inv.list_at("bag"): left.erase(i.kind)
	return left.is_empty()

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
		"well":
			if stage!="walk" or flags.has("lost"): return objective(s)
			flags.lost=true
			d.hour=11
			d.record("丢失的墨镜 · 废井里只剩一圈水纹。黑市也许有消息。")
			return "……操。那副眼镜比我这条腿还贵。算了，真他妈老了。"
		"stall":
			if not flags.has("lost") or stage!="walk": return objective(s)
			flags.plan=true
			d.hour=13
			return "一瓶破水卖八十？有房子，有柜子。开个店得了。"
		"prints":
			if stage!="setup" or flags.has(key): return objective(s)
		"till","shelf":
			if stage!="setup" or not flags.has("prints") or flags.has(key): return objective(s)
			if not _take(s,["plank","electronic" if key=="till" else "fitting"]): return "把木板和配件从柜里取回来。"
			d.hour=mini(20,d.hour+1)
		"sign":
			if stage!="setup" or not flags.has("till") or not flags.has("shelf") or s.inv.list_at("shelf").is_empty(): return objective(s)
			if not _take(s,["open_plate"]): return "先取回营业牌。"
			s.inv.opening_kit=false
			stage="ready"
			d.hour=21
			d.record("从今天起，老子就是个正经生意人了。……听着真他妈恶心。")
		_: return "当前不能操作"
	flags[key]=true
	return objective(s)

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
	if stage=="ready": return ""
	if stage!="trading" or s.away() or s.day.shop=="open" or acknowledged!=s.day.day: return "还不能睡。"+objective(s)
	if settled>=s.day.day: return "今天已经结算过了"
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
		d.record("阿莫斯发来一条短信。街边杂货铺 · 开业金 100 G。")
	else:
		d.hour=22

const REPORT_KEYS:=["商品销售","订单收入","商品采购","店铺升级","其他收支"]

func close(s) -> void:
	var d=s.day
	if not modern or stage!="trading" or d.shop!="closed" or not report.is_empty() or acknowledged>=d.day: return
	# 名额不足的旧单也要在关店时结清，绝不拖到下一轮重复处理。
	for order in s.market.orders.values():
		if order.due<=d.day: s.market.resolve_due(s,order)
	var rows:={}
	for label in REPORT_KEYS: rows[label]=0
	var count:=0
	for line in d.receipts:
		var group:="其他收支"
		match line.category:
			"零售","代售": group="商品销售"
			"尾款","定金","退款","订单奖励","工钱": group="订单收入"
			"采购","进货","补货","货款","托运": group="商品采购"
			"build","建设","升级","扩建": group="店铺升级"
		if line.category in ["零售","代售","尾款","工钱"]: count+=1
		rows[group]+=int(line.amount)
	d.hour=18
	report={"date":d.day,"arrived":s.trade.arrived,"count":count,"rows":rows,"net":d.cash-s.market.day_start,"cash":d.cash}

func ack(s) -> bool:
	if report.is_empty() or report.date!=s.day.day or acknowledged>=s.day.day: return false
	acknowledged=s.day.day
	report.clear()
	return true

func upgrade(s) -> String:
	if stage!="trading" or s.away() or rank>=7: return "当前无法升级"
	if not s.day.post(-COST[rank+1],"升级","店铺"): return "金币不足"
	rank+=1
	return ""

func dump() -> Dictionary:
	return {"design":VERSION,"modern":modern,"legacy":legacy,"stage":stage,"rank":rank,
		"report":report.duplicate(true),"ack":acknowledged,"settled":settled,"flags":flags.duplicate(true),
		"deliveries":deliveries.duplicate(true),"serial":supply_serial}

func restore(data:Dictionary,s) -> bool:
	if data.is_empty(): return true
	# 0.16 的日期和报告结构沿用。可选的吊篮状态独立迁移，不改读入的存档。
	if data.get("design") not in [VERSION,"design-v0.16.0"] or not data.has_all(dump().keys()): return false
	if not data.modern is bool or not data.legacy is bool or not data.stage is String: return false
	if not data.report is Dictionary or not data.flags is Dictionary or not data.deliveries is Array: return false
	for val in [data.rank,data.ack,data.settled,data.serial]:
		if not whole(val) or val<0: return false
	if data.flags.has("reply") and (not whole(data.flags.reply) or int(data.flags.reply) not in [0,1,2]): return false
	modern=data.modern
	legacy=data.legacy
	stage=data.stage
	rank=int(data.rank)
	report=data.report.duplicate(true)
	acknowledged=int(data.ack)
	settled=int(data.settled)
	flags=data.flags.duplicate(true)
	deliveries=data.deliveries.duplicate(true)
	supply_serial=int(data.serial)
	if not preload("res://shop/supplies.gd").valid(self): return false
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
