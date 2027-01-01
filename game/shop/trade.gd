extends RefCounted
## The morning draw and the remaining queue survive closing the counter and reloading.

const Cast = preload("res://core/cast.gd")
const WAIT := 60.0
const Lines=preload("res://shop/order_lines.gd")
const Food=preload("res://pack/consumables.gd")
const Dialogue=preload("res://shop/visitor_dialogue.gd")
const DayFlow=preload("res://core/day_flow.gd")
const Growth=preload("res://shop/growth.gd")
const Prices=preload("res://shop/street_prices.gd")
const Local=preload("res://shop/street_trade.gd")
var memories:={}
var clues:={}
var callbacks:={}
const RAIN_REPLIES:=["你是谁？","你怎么找到这里的？","有屁快放。"]
const RAIN_MEMORY:=["上回没报名字。你那趟车进门，是我开的闸。","这回没打听。门上那块牌子，我认得了。","别急着骂，今儿我来买东西。"]
var rain_pending:=false
var rain_reply:=-1
var rain_return:=0
var worker_heard:=false

const Device=preload("res://shop/device.gd")
const REQUESTS := ["water", "cloth", "wood", "screw"]
const STOCK := {"wood": 3, "screw": 2, "metal": 5, "cloth": 5, "cup": 6}

var event_driven:=false
var queue: Array = []
var buyers := 0
var vendor := false
var patience := 0.0
var serving := false
var _opening_receipts:=0
var last_cart:={}
var _draw_day := 0
# 与会话共用这本实物账，报价和复核都按当前货号、位置和留用状态重算。
var counter_book
var _tao_due := 1
var _tao_bought := false
var scarce := false
var demand := ""
# 当日名单生成时锁定，可与供水故障或节庆的行情并存。
var weather := ""
var received := 0
var paid := 0
const PROCESSED := ["beer","medicine","tobacco","spirits","wine","lamp","raincoat","lantern","flask","chime","sailboat","satchel","flashlight"]
const PRECIOUS := ["water","wine","craft","custom","receiver","compass","musicbox","glass_ship","travel_set"]
# 一次晨间抽签。名额按优先级分配，实际进门顺序可以不同。
const LEVELS := ["未正式营业","街边杂货铺","小型杂货铺","社区杂货铺","综合杂货铺","知名杂货铺","区域贸易商店","雾港贸易中心"]
const LEVEL_BY_EXPOSURE := [1,1,2,3,4,5,5,6,7,7]
var level := 0
var total := 0
var arrived := 0
var served := 0
var closing := false
var _greeted := false
var _cen_seen := false
var _worker_met := false
var _worker_due := 0
var _reopening_end := 0
var _holds := {}
var requested := {}

# A visitor describes the job. Only the nominal order is reserved if the
# player asks them to come back. Other suitable items are tried in person.
const NEEDS := {
	"夜班照明":{"id":"porter","goods":["lantern","flashlight","lamp"],"budget":88,
		"line":"宿舍停了电。再过两小时得起来接夜班，身边连根蜡烛都没有。",
		"more":"就六张床。能照亮床头，我找得着工牌就行。"},
	"雨夜送信":{"id":"clerk","goods":["raincoat","oilskin","travel_set"],"budget":102,
		"line":"我得沿着外堤走，今天这些信，一封也不能再湿了。",
		"more":"衣襟里塞得下这捆信。实在不行，包在防水布里也成。"},
	"客房热水":{"id":"keeper","goods":["flask","travel_set"],"budget":125,
		"line":"顶楼来了几个老人家。夜里想喝口热的，总不能让人摸黑下楼。",
		"more":"水我有。装好到半夜还得是热的。"},
	"补旅行袋":{"id":"tailor","goods":["patch","cloth","oilskin"],"budget":29,
		"line":"有位客人的旅行袋扯了个巴掌大的口子，手头没一片结实的料了。",
		"more":"我手里针线都齐，就差这一块。"},
	"开炉备料":{"id":"baker","goods":["grain","grape"],"budget":97,
		"line":"今天早点都卖光了。下午那炉小面包，总得加点什么。",
		"more":"压成碎粒拌进去也香，有果子就更好了。"},
	"港务台广播":{"id":"porter","goods":["receiver"],"budget":84,
		"line":"今晚得在货场听靠岸时间。上回那台只剩沙沙声了。",
		"more":"要能收到港务台，九十三点六。替我调好试过再拿来吧。"},
	"客房通风":{"id":"keeper","goods":["desk_fan"],"budget":56,
		"line":"临街的客房闷得很，住客又睡得浅。",
		"more":"送风得足。开到高档试试，别有那种搅得人睡不着的嗡嗡声。"},
	"带兜雨衣":{"id":"porter","goods":["raincoat"],"budget":105,
		"line":"下雨也要卸船。我得腾出两只手来，工牌得有个兜放。",
		"more":"别拿胶粘的糊弄我。扛着货磨一趟，缝线得撑得住。"},
	"旧绣样":{"id":"tailor","goods":["raincoat"],"budget":112,
		"line":"街坊说你把旧伞裁成了雨衣。我师父缝的老花样，还有留着的吗？",
		"more":"记不清整幅怎么绣了，有一块原样我就能照着起针。"}
}

func _contextual(g: Dictionary,flags: Dictionary,date: int) -> void:
	var keys := ["夜班照明","雨夜送信","客房热水","补旅行袋","开炉备料"]
	if not event_driven and flags.get("sewn",false):
		keys.append_array(["带兜雨衣","旧绣样"])
	if flags.get("radio_craft",false): keys.append("港务台广播")
	if flags.get("fan_demo",false): keys.append("客房通风")
	if event_driven:
		keys=keys.filter(func(job):return memories.get(NEEDS[job].id,{}).get("last")=="sold")
		keys=keys.filter(func(job):return not queue.any(func(person):return person.id==NEEDS[job].id))
		if keys.is_empty(): return
	var purpose: String = keys[(date-2)%keys.size()]
	var task: Dictionary = NEEDS[purpose]
	g.name=Cast.name_for(task.id)
	g.id=task.id
	g.kind=task.goods[0]
	g.line=task.line
	g.more=task.more
	g.budget=task.budget
	g.purpose=purpose
	if g.min_q>1: g.more+=" 至少要 %d 分。" % g.min_q

static func requirement(g: Dictionary,item: Dictionary) -> String:
	if not g.has("purpose"): return ""
	if item.kind not in NEEDS[g.purpose].goods: return "这件派不上用场。"
	if item.q<g.min_q: return "至少要 %d 分。" % g.min_q
	var sewn: Dictionary=item.get("sewn",{})
	match g.purpose:
		"客房通风":
			var fan: Dictionary=item.get("device",{})
			if fan.is_empty() or not fan.tests.has("1"): return "还没试过这台的高档吧？"
			if not Device.state(fan).quiet: return "这动静怕是要把人吵醒。"
		"港务台广播":
			var d: Dictionary=item.get("device",{})
			if d.is_empty() or absi(int(d.freq)-936)>3 or not d.tests.has("1"):
				return "还没在工作台试过港务台的信号吧？"
			if d.tests["1"]!=Device.listen(d.duplicate(true),1).text: return "先听听现在的频率。"
		"带兜雨衣":
			if not sewn.get("pocket",false): return "没个能用的兜，工牌往哪儿搁？"
			if sewn.get("seams",0)<60: return "这线头已经松了，扛不住磨。"
		"旧绣样":
			if not sewn.get("crest",false): return "这件上没找到那块旧刺绣。"
	return ""

static func _guests() -> Dictionary:
	return Cast.customers()


func level_name() -> String:
	return LEVELS[level]


func regulars(known_only:=false) -> Dictionary:
	var names := {}
	var pool: Dictionary = _guests().regulars
	for id in pool:
		if known_only and not memories.has(id) and id not in _holds.values(): continue
		names[id] = pool[id].name
	return names


func can_hold(item: Dictionary, regular_id: String) -> bool:
	var profile: Dictionary = _guests().regulars.get(regular_id,{})
	return not profile.is_empty() and item.get("kind","") in profile.likes and item.get("q",0)>=profile.minimum


func hold(inv, id: String, regular_id: String) -> String:
	var item: Dictionary = inv.items.get(id,{})
	if item.is_empty() or not inv.is_owned_location(item.loc) or item.home!="": return "只能留下店里的现货。"
	if regular_id=="":
		_holds.erase(id)
		return ""
	if item.get("order","")!="": return "这件已经留给订单了。"
	if not can_hold(item,regular_id): return "品类或成色不合这位熟客的要求。"
	_holds[id] = regular_id
	return ""


func held_for(id: String) -> String:
	if not _holds.has(id): return ""
	return _guests().regulars[_holds[id]].name


func prune(inv) -> void:
	for id in _holds.keys():
		if not inv.items.has(id): _holds.erase(id)


func generate(d, seed_value: int, flags := {}, orders := {}, shop=null) -> void:
	if shop!=null: counter_book=shop.flow.counter_book
	if _draw_day == d.day or d.pressure >= 5: return
	_draw_day = d.day
	_opening_receipts=0
	scarce = d.scarce
	demand = d.demand
	weather = str(flags.get("weather",""))
	received = 0
	paid = 0
	arrived = 0
	served = 0
	requested.clear()
	queue.clear()
	serving = false
	patience = 0.0
	closing = false
	_greeted = false
	var score: int = d.exposure if d.exposure>=0 else 2*int(d.sign)
	var rank: int = LEVEL_BY_EXPOSURE[clampi(score,0,9)]
	if flags.has("shop_rank"):
		event_driven=true
		rank=clampi(int(flags.shop_rank),1,7)
	level = 0 if d.day==1 and d.shop=="fresh" else rank
	var small:bool=shop!=null and event_driven and rank<=2
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d" % [seed_value, d.day])
	total = rank + rng.randi_range(2,3)
	var chance := 0.35 if score>=8 else (0.30 if score>=5 else (0.25 if score>=2 else 0.20))
	var peddler := rng.randf()<chance
	var people := _guests()
	# 重要情节、订单、回访、普通剧情、特殊交易依次占位。溢出的剧情留到下次。
	if d.day>=6 and _reopening_end==0 and (not small or Growth.allows(shop,"bar")):
		var notice := _story("notice","wine",0,1)
		if event_driven:
			notice.line="老雷，明晚复航。接下来三天，酒吧老板都要来收葡萄酒。"
			notice.more="船员们要庆祝。老板说了，酒得有四十分。"
		notice.important = true
		queue.append(notice)
	if flags.get("confirmed",false) and not _cen_seen:
		var cen := _story("cen","ledger",0,1)
		cen.important = true
		if shop!=null and shop.harbor.driver_found:
			cen.more="老梁写的。你在南堤见过他吧？他替小满早跑了一班，所以登记的日子对不上。"
			cen.reply_label="难怪。谢谢你，阿岑。"
		queue.append(cen)
	if event_driven and rain_reply<0:
		if shop!=null and shop.flow.flags.has("lost"):
			if Growth.sale_days(shop)>=2 or shop.harbor.trail.seen.has("booth"): rain_pending=true
		elif d.day==4: rain_pending=true
	if event_driven and rain_pending and rain_reply<0:
		var tip:="你丢的那副墨镜，左边镜腿上那道铜缝，我认得。\n从检票亭旁下站台西阶，往右走到夜市站台。\n去地下黑市问问，一楼有个失物摊。"
		if shop!=null and shop.flow.flags.has("bought_glasses"):
			tip="你买回去那副墨镜，左边镜腿上的铜缝，我认得。\n井里捞起它的是个收旧货的，地下黑市，失物摊楼下。"
		queue.append({"id":"rain","name":Cast.name_for("rain"),"kind":"cup","budget":0,
			"line":"好久不见，老雷。我还以为那天晚上你已经死了。",
			"more":tip,
			"important":true,"priority":1,"story":true,"seller":false,"offers":[]})
	if event_driven:
		var appointments:int=orders.values().filter(func(o):return o.due==d.day).size()
		# A story whose date is flexible stays pending if reservations fill the day.
		queue.resize(mini(queue.size(),maxi(0,10-appointments)))
	var necessary := queue.size()
	if event_driven:
		var due:int=orders.values().filter(func(o):return o.due==d.day).size()
		total=mini(10,maxi(total,necessary+due))
	var tao_pickup := false
	for order in orders.values():
		if order.due!=d.day or queue.size()>=total: continue
		queue.append(_pickup(order))
		if order.id=="tao": tao_pickup = true
	if event_driven and rain_reply>=0 and queue.size()<total:
		if rain_return>0 and d.day>=rain_return:
			queue.append(Dialogue.rain_cup(RAIN_MEMORY[rain_reply]))
		elif shop!=null and _can_record(shop):
			queue.append(Dialogue.rain_statement(memories.rain_return))
	if event_driven and queue.size()<total:
		for id in callbacks:
			if d.day>=callbacks[id].due:
				queue.append(Dialogue.callback(id,callbacks[id]))
				break
	if d.day>=_tao_due and not tao_pickup and queue.size()<total:
		queue.append(_tao(flags))
	if _worker_due>0 and d.day>=_worker_due and queue.size()<total:
		queue.append(_story("dockreturn","cup",24,3))
	if queue.size()<total and (not small or Growth.sale_days(shop)>0):
		var worker:=_worker_visit(d.day,flags)
		if worker: queue.append(worker)
	if queue.size()<total and ((orders.has("coffee") and orders.coffee.due==d.day+1) or (event_driven and d.day==16 and (not small or shop.inv.count_kind("coffee")>0))):
		var rush:=coffee_guest()
		if not orders.has("coffee"): rush.more="客人夜里才到，少不了要喝咖啡。"
		queue.append(rush)
	var regulars_today := []
	if d.day>=2 and (not small or Growth.allows(shop,"regulars") or _holds or _reopening_end>=d.day):
		if _reopening_end>=d.day: regulars_today.append("bar")
		var pool: Array = people.regulars.keys()
		# Rotate the first regular deterministically. A saved item brings its owner
		# into the next available specialty slot, without changing today's draw.
		var base: int = posmod(seed_value+d.day-2,pool.size())
		var expected := []
		for id in _holds.values():
			if id not in regulars_today and id not in expected: expected.append(id)
		for n in expected.size():
			regulars_today.append(expected[(n+d.day)%expected.size()])
		for offset in pool.size():
			var candidate: String = pool[(base+offset)%pool.size()]
			if candidate not in regulars_today: regulars_today.append(candidate)
	var bar_due: bool = _reopening_end>=d.day
	if bar_due and queue.size()<total:
		queue.append(_regular(regulars_today.pop_front(),rng,true))
	vendor = peddler and queue.size()<total and (not small or rank>=2)
	if vendor: queue.append(_vendor(d.day,seed_value))
	for n in range(int(bar_due),2 if rank>=5 else 1):
		if regulars_today.is_empty() or queue.size()>=total: break
		var client:=_regular(regulars_today.pop_front(),rng,false)
		if shop!=null and event_driven: _reserved_request(shop,client,rank)
		queue.append(client)
	var pool: Array = []
	# 社区店以上先给晨间陈列留出客位，避免先抽满散客。约访照常排，街市需求至少保留一席。
	if shop!=null and event_driven and rank>=3 and shop.flow.counter_book.night==d.day-1 and not shop.flow.counter_book.arrivals.is_empty():
		var street:=2 if weather in ["高温","寒潮"] else 1
		total=mini(total,maxi(queue.size()+street,5))
	var seek_task: bool = (not small or rank>=2) and d.day>=2 and (d.day%3==2 or flags.get("sewn",false) or flags.get("radio_craft",false) or flags.get("fan_demo",false))
	while queue.size()<total:
		if event_driven and d.day>=9:
			pool=(people.buyers+people.walk_ins).filter(func(person):return not queue.any(func(entry):return entry.id==person.id))
		if pool.is_empty(): pool = people.buyers.duplicate()
		var i := rng.randi_range(0,pool.size()-1)
		if not queue.is_empty() and pool[i].id==queue.back().id: i=(i+1)%pool.size()
		var guest: Dictionary = pool.pop_at(i)
		var buyer := _ordinary(guest,rng,d.day,queue.size()==total-1)
		var requested_kind:=""
		if event_driven and queue.size()==total-1 and demand in ["water","gloves","raincoat","juice"]:
			requested_kind=demand
		elif event_driven and queue.size()==total-2:
			if weather=="高温": requested_kind="water" if demand=="juice" else "juice"
			elif weather=="寒潮" and demand!="gloves": requested_kind="gloves"
		if requested_kind!="":
			buyer.kind=requested_kind
			buyer.qty=1
			buyer.min_q=1
			buyer.budget=maxi(65,buyer.budget)
			var drink:="热得嗓子冒烟了。来瓶果汁吧。" if weather=="高温" else "节庆摊位上还少些果汁。"
			buyer.line={"juice":drink,"water":"码头上晒了一天。给我留瓶水。","gloves":"冷风灌进袖口，手都僵了。还有手套吗？","raincoat":"雨点把我的领子蚀出了洞。有雨衣吗？"}[requested_kind]
		if requested_kind=="" and seek_task and buyer.qty==1 and buyer.kind!=demand:
			_contextual(buyer,flags,d.day)
			seek_task=false
		queue.append(buyer)
	if event_driven:
		_price_visits(seed_value,d.day,rank,flags)
		for customer in queue:
			var prior:Dictionary=memories.get(customer.id,{})
			Dialogue.prepare(customer,prior,d.day,flags.get("city_events",{}),_catalog())
			if prior.has("order_result") and not customer.story and not customer.seller:
				customer.line=("上次按时拿到货了。" if prior.order_result=="kept" else "上次白跑了一趟，今天只看现货。")+customer.line
				customer.no_booking=prior.order_result=="broken"
	buyers = total - int(vendor)
	# A necessary visitor can arrive after a neighbour. Closing the sign brings
	# them forward. The opening tutorial keeps Tao first.
	if necessary and queue.size()>necessary:
		queue.push_front(queue.pop_at(necessary))


# 报价独立抽取，改变店级不会消耗排队、工坊或地图的随机序列。
func _price_visits(seed_value:int,date:int,rank:int,flags:Dictionary) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(["counter",seed_value,date])
	for g in queue:
		if g.seller or g.story or g.has("concert") or g.has("bench_return"): continue
		if g.get("regular",false) and g.qty==2:
			g.qty=1
			g.line="复航这几天都得备点葡萄酒。得有四十分。"
			continue
		var row:Array=_guests().prices.get(g.id,[130,480,88,108])
		var progress:=clampf((rank-1)/6.+rng.randf_range(0.,.24),0.,1.)
		g.budget=clampi(maxi(g.budget,roundi(lerpf(float(row[0]),float(row[1]),progress))),int(row[0]),int(row[1]))
		g.rate=rng.randi_range(int(row[2]),int(row[3]))
		g.qty=1
		var news:Dictionary=flags.get("city_events",{})
		if news.has("layoffs") and g.id=="porter" and not g.has("purpose"):
			g.id="unemployed"
			g.name=Cast.name_for(g.id)
			g.kind="meal"
			g.food=true
			g.min_q=1
			g.budget=rng.randi_range(40,180)
			g.rate=rng.randi_range(70,95)
			g.line="有没有能填饱肚子的？身上就剩这点钱了。"
			g.more="工厂裁了人，明天还得去街口等活儿。"
			continue
		if news.has("protest") and g.id in ["porter","baker","keeper"]: g.more="又涨价了。街坊们正堵在旧城门口讨说法呢。"
		if g.has("purpose"): continue
		if g.id=="keeper" and date>=8 and date%4==2 and g.kind in ["screw","cloth","wood"] and g.min_q==1:
			g.kind="soap"
			g.line="楼上退了三间房。给我块洗衣皂，我得去洗床单。"
			continue
		if g.id=="family":
			g.kind="water"
			g.min_q=1
			g.water_min=60
			g.line="家里断水了，来点能喝的。"
			if news.has("water"):
				g.line="有干净的水吗？最近管道里流出来的东西都他妈开始冒泡了。"
				g.topic="water"
				g.ask_label="管道怎么了？"
				g.more="拧开龙头，全是白沫。街口几栋楼都在排队接水。"
			continue
		if g.id=="steward":
			g.kind="water"
			g.min_q=1
			g.water_min=90 if date%2 else 75
			g.line="采购部要的是极纯水，别拿旧瓶子糊弄我。" if g.water_min==90 else "有检测结果吗？我要优质水。"
			continue
		if g.id=="dealer":
			g.kind=["scrap_radio","clock","turntable","desk_fan"][date%4]
			g.min_q=1
			var label:String=_catalog()[g.kind].name
			g.offer_label="我找找，你先看看成色。"
			if not clues.has("dealer"):
				g.name="？？？"
				g.line="老板，有%s吗？旧一点也行，我能拆开用。"%label
				g.ask_label="拆了能做什么？"
				g.more="我在废线夜市收旧货。几台坏机器，拆拆拼拼，总能凑出一台好的。"
			else:
				g.line="老雷，今天来收%s。有没有能拆的？"%label
				g.ask_label="夜市的生意还行吗？"
				g.more="有人专买修过的。说新机器不肯给人看里头，还是老家伙好。"
			continue
		var name:String=_catalog()[g.kind].name
		if g.id=="broker": g.line="%s还有吗？我转手也得挣点。"%name
		elif g.min_q>1: g.line="我找%s。成色得有 %d 分。"%[name,g.min_q]
		elif g.get("regular",false): g.line="%s，老样子。"%name
		elif g.kind in _guests().requests:
			g.line={"water":"赶了半天路。还有饮用水吗？","cloth":"我想找点布料补包。","wood":"窗框松了，有木板吗？","screw":"我想买些螺丝。"}.get(g.kind,g.line)
		if g.kind=="water" and not g.get("regular",false):
			var thresholds:=[60,60,60,-1,75,90]
			g.water_min=thresholds[rng.randi_range(0,thresholds.size()-1)]
			if news.has("water"):
				g.more="港口水管又坏了。楼里的水都冒着泡。"
				g.water_min=60
			g.line={-1:"拿回去给机器用的，没测过也行。",60:"家里断水了，你这儿还有能喝的吗？",
				75:"有检测结果吗？我要优质水。",90:"采购部只收极纯水，得有证明。"}[g.water_min]
		elif g.id=="porter" and g.kind=="cloth" and date%2==1:
			g.kind="meal"
			g.food_or_drink=true
			g.line="来点吃的，喝的也行。今天就剩这么多钱了。"
		elif g.id=="keeper" and g.kind=="wood" and date%2==0:
			g.kind="meal"
			g.both=true
			g.line="能直接吃的，还有能喝的水，两样我都要。"

func coffee_guest() -> Dictionary:
	return {"id":"coffee_rush","name":Cast.name_for("coffee_rush"),"kind":"coffee","qty":1 if event_driven else 3,"priority":5,
		"line":"今晚来了贵客。咖啡每袋一百八，我这儿有五百四十。" if event_driven else "今晚来了贵客。三袋咖啡，五百四十，我现在就拿。",
		"more":"听说你替人留着？明天的事明天再说吧。",
		"story":true,"seller":false,"offers":[],"budget":540}

const FIRST_HELLO:="老板，有吃的吗？"
const FIRST_SIGNED:="雷师傅？水摊上那张纸是你签的吧？"+FIRST_HELLO
const FIRST_ASK:="有钱吗？"
const FIRST_BUDGET:="有，105 G。刚下码头夜班。在你檐下等车回雨巷。来点现成的。嚯，你这窗漏风。"
const FIRST_WINDOW:="七号仓还用吗？我缺点料补窗。"
const FIRST_REPLY:="七号仓？我们班在拆。往东，晾衣巷。木架上的旧工衣边料谁都能挑。雾里戴滤罐。回来认门灯。"

func teach(public_name:=false) -> void:
	if queue.is_empty(): return
	var free:=queue.size()-1
	while free>=0 and (queue[free].has("pickup") or queue[free].get("important",false)): free-=1
	if free>=0:
		if queue[free].seller: vendor=false
		queue.remove_at(free)
	elif queue.size()<10: total+=1
	else: return
	queue.push_front({"id":"first","name":Cast.name_for("first"),"kind":"beef","budget":105,
		"line":FIRST_SIGNED if public_name else FIRST_HELLO,
		"more":FIRST_REPLY,
		"story":true,"seller":false,"offers":[],"priority":1})
	buyers=total-int(vendor)

func _story(id: String,kind: String,budget: int,priority: int) -> Dictionary:
	var profile: Dictionary = _guests()[id]
	return {"id":id,"name":profile.name,"kind":kind,"story":true,"priority":priority,
		"line":profile.line,"more":profile.more,"budget":budget,"seller":false,"offers":[]}

# 去过旧货摊，和邱平谈过那一晚或做过买卖，才有录音机这趟回访。
# 进了名单没招呼就关店，隔天仍有机会。没卖出电池也不替玩家表态。
func _can_record(s)->bool:
	if rain_return!=0 or memories.has("rain_statement") or not memories.has("rain_return"): return false
	var cup:Dictionary=memories.rain_return
	return cup.date<s.day.day and (cup.get("asked",false) or cup.last=="sold") and s.records.counter.visited

func _worker_visit(date:int,flags:Dictionary)->Dictionary:
	if date<3: return {}
	var guest:=_story("dockworker","meal",5,4)
	if not _worker_met: return guest
	# 上回没买到的工人只再来问一次。已经买到或约过的，走取货和道谢的回访。
	var prior:Dictionary=memories.get("dockworker",{})
	if not event_driven or prior.get("visits",0)!=1 or prior.get("last")!="skipped": return {}
	if date<int(prior.date)+2 or _worker_due!=0 or flags.has("signed:worker"): return {}
	guest.returning_worker=true
	guest.name="港口工人"
	guest.line="上回没买到口粮，食堂分了碗热汤给丫头。今天有口粮吗？"
	guest.more="我接了个早班，明早得赶着出门。手里有 5 G，想给丫头带份口粮。"
	return guest


func _tao(flags: Dictionary) -> Dictionary:
	var guest := _story("tao","water",40 if event_driven else 8,3)
	if event_driven:
		var past:Dictionary=memories.get("tao",{})
		guest.heard_facts={}
		var knows:bool=past.get("asked",false) or past.get("knows_liang",false)
		if knows: guest.heard_facts.knows_liang=true
		for fact in ["reunion","sent","promise","reply"]:
			if flags.has(fact): guest.heard_facts[fact]=flags[fact]
		if flags.get("reunion",false):
			guest.ask_label="老梁又跟你搭班了？"
			guest.more="嗯，食堂那份饭再不用留到半夜了。他吃得比我都快。\n明天还开门吗？"
		elif flags.get("sent",false):
			guest.ask_label="食堂捎的信收到了？"
			guest.more="收到了。知道老梁平安，靠窗那份饭我就放心给他留着了。\n老雷，明天还开门吧？"
		elif knows:
			guest.ask_label="靠窗那份饭还留着？"
			guest.more="留着呢。他闺女小满在食堂帮忙，每晚都把他那双筷子搁在碗边。\n明天还开门吗？"
		else:
			guest.ask_label="另一份给谁？"
		if flags.get("reunion",false) and not past.get("reunion",false):
			guest.line="老梁回来了，饭不用我替他留了。"
		elif flags.get("sent",false) and not past.get("sent",false) and not flags.get("reunion",false):
			guest.line="食堂捎了口信。老梁平安就好。"
		elif flags.has("promise") and flags.promise!=past.get("promise"):
			guest.line="答应我的水，准时收到了。" if flags.promise=="kept" else "上次没拿到水。今天我先看看现货。"
		elif not past.is_empty() and flags.has("reply") and flags.reply!=past.get("reply"):
			guest.line="你说照常开，我就照常来了。" if flags.reply=="open" else "上回你说要出门，我怕扑空，先看了眼窗牌。"
		elif past.get("last")=="sold":
			guest.line="上回那点水，一趟班下来喝得一滴不剩。"
		elif past.is_empty(): return guest
		else: guest.line="老雷，我刚换完班。"
		guest.reply=true
		if not knows and not flags.get("sent",false) and not flags.get("reunion",false):
			guest.line+=" 食堂还给我留着两份饭。"
		guest.line+=" 有能喝的水吗？"
		return guest
	if _tao_bought: guest.line = _guests().tao.again
	if flags.get("reunion",false): guest.line = "今天一份。他自己来买。"
	elif flags.get("sent",false): guest.line = "好。那我今天拿个有盖的。"
	elif flags.get("promise","")=="broken": guest.line = "先问一句，今天有现货吗？"
	elif flags.get("promise","")=="kept": guest.line = "答应我的水，准时收到了。"
	elif flags.get("reply","")=="open": guest.line = "你说照常开，我就照常来了。"
	elif flags.get("reply","")=="night": guest.line = "昨晚收成怎么样？"
	return guest


func _pickup(o: Dictionary) -> Dictionary:
	var label: String = _catalog().get(o.kind,{}).get("name","货")
	var line:="来取订好的%s，%d 份。这是尾款。" % [label,o.qty]
	if o.has("ml"): line="来取 %d mL 水。每瓶都要有水质达到 %d 的证明。"%[o.ml,o.min_q]
	elif o.has("lines"): line="来取订好的几样货。咱们照着单子核对一下。"
	if event_driven: line=Dialogue.pickup_line(o,label)
	return {"id":"pickup-"+o.id,"pickup":o.id,"name":o.name,"kind":o.kind,"story":true,"priority":2,
		"line":line,
		"more":"按约定交货，缺货就退定金。" if event_driven else "还没齐的话，今晚之前送到交货箱也行。","seller":false,"offers":[],
		"min_q":int(o.min_q),"qty":mini(int(o.qty),3),"budget":int(o.total-o.deposit)}


# 先看店主给本人留的货。知名店的熟客也会浏览主柜，只挑合口味、够成色的东西。
func _reserved_request(s,g:Dictionary,rank:int)->void:
	var ids:=_holds.keys()
	if rank>=5:
		for item in s.inv.list_at("shelf"):
			if not _holds.has(item.id): ids.append(item.id)
	for uid in ids:
		var item:Dictionary=s.inv.items.get(uid,{})
		if _holds.get(uid,g.id)!=g.id or not can_hold(item,g.id) or not s.inv.sellable(item): continue
		if item.get("order_tags",[]) or item.get("marked",false): continue
		var candidate:=g.duplicate()
		candidate.kind=item.kind
		var price:=price_for(s.inv,uid,candidate)
		if price<=0 or price>candidate.budget: continue
		g.kind=item.kind
		return

func _regular(id: String,rng: RandomNumberGenerator,festival: bool) -> Dictionary:
	var profile: Dictionary = _guests().regulars[id]
	var choices: Array = profile.likes.filter(func(kind): return _catalog().has(kind))
	var kind: String = "wine" if festival else choices[rng.randi_range(0,choices.size()-1)]
	var q := 40 if festival else int(profile.minimum)
	var label: String = _catalog()[kind].name
	var line := "想收一份%s。" % label
	if q>1: line += "得有%d分。" % q
	if festival: line = "复航这几天，天天两瓶葡萄酒。得有四十分。"
	if id=="broker": line = "%s有吗？今天只肯出六成二。" % label
	return {"id":id,"name":profile.name,"kind":kind,"priority":5,"story":false,"regular":true,
		"qty":2 if festival else 1,"min_q":q,"line":line,"more":profile.more,"seller":false,
		"offers":[],"budget":375 if festival else int(profile.budget)}


func _ordinary(guest: Dictionary,rng: RandomNumberGenerator,date: int,local_demand: bool) -> Dictionary:
	var kind: String = REQUESTS[rng.randi_range(0, REQUESTS.size()-1)]
	var amount := 1
	var minimum := 1
	if date>=8:
		var roll := rng.randf()
		if date>=15 and roll>=0.75:
			amount = rng.randi_range(2,3)
			minimum = 80
			kind = PRECIOUS[rng.randi_range(0,PRECIOUS.size()-1)]
		elif roll>=(0.40 if date>=15 else 0.60):
			amount = rng.randi_range(1,2)
			minimum = 40
			kind = PROCESSED[rng.randi_range(0,PROCESSED.size()-1)]
	if local_demand and demand in ["wood","cloth","medicine"] and minimum==(40 if demand=="medicine" else 1):
		kind = demand
	var line: String = _guests().requests.get(kind,"")
	if minimum>1:
		var label: String = _catalog()[kind].name
		line = "想收%d份%s。至少得有%d分。" % [amount,label,minimum]
	return {"qty":amount,"min_q":minimum,"id":guest.id,"name":guest.name,"kind":kind,"story":false,
		"priority":6,"line":line,"more":guest.more,"seller":false,"offers":[],
		"budget":rng.randi_range(85,175)*amount if minimum>1 else (52 if kind=="water" else rng.randi_range(20,52))}


func _vendor(date: int,seed_value: int) -> Dictionary:
	var stock_rng := RandomNumberGenerator.new()
	stock_rng.seed = hash("stock:%d:%d" % [seed_value,date])
	var offers: Array = []
	var kinds := STOCK.keys()
	if date>=3:
		kinds.append_array(["grain","leaf","grape","grain_seed","grape_seed","leaf_seed","chem","relic"])
		kinds.append_array(["wire","lens","cell","wax","cord","spring","tin","scrap_radio","umbrella","clock"])
	if date>=8: kinds.append_array(["design","coil","bulb","oilskin","kit","patch"])
	if event_driven: kinds.append("soap")
	for i in 3:
		var kind: String = kinds[stock_rng.randi_range(0,kinds.size()-1)]
		var quality := stock_rng.randi_range(10,39 if date<3 else 94)
		offers.append({"kind":kind,"q":quality,"price":purchase_price(kind,quality)})
	if event_driven:
		for n in 2:
			var k:String="test_cell" if n==1 else ("tester_basic" if date<5 else ("tester" if date<12 else "tester_pro"))
			offers[n]={"kind":k,"q":35,"price":purchase_price(k,35)}
		var met:int=memories.get("vendor",{}).get("visits",0)
		if date>=8 and met%3!=2:
			var kind:String=Dialogue.ACCESSORIES[(met-floori(met/3.))%Dialogue.ACCESSORIES.size()]
			offers[2]={"kind":kind,"q":45,"price":purchase_price(kind,45)}
	var person: Dictionary = _guests().vendor
	var note:Dictionary={}
	if event_driven and not clues.has("number"):
		note={"topic":"number","more":"进货的名片你抄一下。港口，682-3017。拨过去问。"}
	elif event_driven:
		var visits:int=memories.get("vendor",{}).get("visits",0)
		note.more=["扁担上压出两道槽了。明天得换头挑。","摊位挪到了桥底下，雨天能少淋半边。","到了港口，认准那块缺个角的招牌。"][visits%3]
	return {"id":"vendor","name":person.name,"kind":"","story":false,"priority":5,
		"line":person.line,"more":note.get("more",person.more),"topic":note.get("topic",""),"seller":true,"offers":offers,"budget":0}


# Hand-delivered before opening or while someone else was at the desk.
func sync_orders(orders: Dictionary) -> void:
	for n in range(int(patience>0.0),queue.size()):
		var id: String = queue[n].get("pickup","")
		if id=="" or orders.has(id): continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_draw_day,id])
		var pool: Array = _guests().buyers
		queue[n] = _ordinary(pool[rng.randi_range(0,pool.size()-1)],rng,_draw_day,false)


func open(d,orders = null) -> String:
	if d.shop != "fresh" or d.hour < 7 or d.hour >= 12 or d.pressure >= 5:
		return "今天已经不能再开门了。"
	if _draw_day != d.day or queue.is_empty():
		return "门外还没人，等一会儿再开门吧。"
	if orders is Dictionary: sync_orders(orders)
	level = maxi(1,level)
	total = queue.size()
	arrived = 1
	_opening_receipts=d.receipts.size()
	last_cart.clear()
	d.shop = "open"
	patience = WAIT
	serving = false
	return ""


func current() -> Dictionary:
	if patience <= 0.0 or queue.is_empty():
		return {}
	return queue.front().duplicate(true)

func dialogue_pending() -> bool:
	if serving: return true
	if patience<=0. or queue.is_empty(): return false
	var visitor:Dictionary=queue.front()
	return visitor.get("important",false) or visitor.has("pickup") or visitor.id=="first"


# The recognition check belongs to the first face-to-face greeting. An
# accessory can be removed between the morning draw and reaching the counter.
func greet(s) -> void:
	if not event_driven or not serving or queue.is_empty(): return
	var g:Dictionary=queue.front()
	if g.get("greeted",false): return
	g.greeted=true
	if g.has("neighbour") and s.local_trade.here(s,g.neighbour): clues["neighbour:"+g.neighbour]=s.day.day
	Prices.observe(s,g)
	preload("res://story/chronicle.gd").greet(g, s)
	if not g.get("regular",false): return
	if not clues.has("recognized") and s.flow.flags.has("bought_glasses") and s.wearing_glasses():
		g.line="老雷，这副眼镜还是你戴着顺眼。"+g.line
		clues.recognized=g.name
	elif not clues.has("finder") and s.market.flags.get("glasses_witness",false):
		g.line="拾得人跟我说过了。原来是你，老雷。"+g.line
		clues.finder=g.name
	elif not clues.has("disc") and s.market.flags.get("private_disc",false):
		g.line="……这段曲子，我好像听过。"+g.line
		clues.disc=g.name

func hear(d,lid_known:=false) -> void:
	if not event_driven or not serving or queue.is_empty(): return
	var g:Dictionary=queue.front()
	if g.id=="tao" and lid_known and not clues.has("lid"):
		g.lid_story=true
		clues.lid=d.day
	if g.get("heard",false): return
	g.heard=true
	if g.id=="dockworker": worker_heard=true
	if g.has("keepsake") or g.has("street_pick") or g.id.begins_with("coast_"): return
	if g.id=="dealer":
		g.name=Cast.name_for(g.id)
		if not clues.has("dealer"): clues.dealer=d.day
	var topic:String=g.get("topic","")
	if topic=="" or clues.has(topic): return
	clues[topic]=d.day
	d.record(g.name+"告诉我，"+g.more)

func reply_to_tao(answer:String) -> bool:
	if not serving or current().get("id")!="tao" or answer not in ["open","night"] or queue[0].has("answer"): return false
	queue[0].answer=answer
	return true

func order_result(o:Dictionary,kept:bool,date:int) -> void:
	if o.id in Dialogue.CONTACTS:
		callbacks[o.id]={"kept":kept,"due":date+1,"budget":clampi(int(o.total-o.deposit),120,750)}
	elif o.has("contact"):
		var row:Dictionary=memories.get(o.contact,{"date":date,"visits":0,"last":"booked","kind":o.kind})
		row.order_result="kept" if kept else "broken"
		memories[o.contact]=row

func _remember(g:Dictionary,date:int) -> void:
	if g.get("regular",false) and not g.get("greeted",false) and not g.get("heard",false) and g.get("outcome")!="sold": return
	if g.has("intro_job"):
		if g.get("greeted",false):
			clues["met:"+g.intro_job]=date
			if g.get("outcome")=="sold": clues["bought:"+g.intro_job]=date
		return
	if g.has("followup"): callbacks.erase(g.followup)
	if g.has("keepsake"):
		if g.get("greeted",false): clues["asked:"+g.keepsake]=date
		return
	if g.has("pickup") or g.get("important",false) or g.has("bench_return"): return
	if g.id=="tao": _tao_due=date+3
	if g.id in ["dockworker","dockreturn","rain_return","tao","dealer"] and not g.get("greeted",false) and not g.get("heard",false) and g.get("outcome")!="sold": return
	if g.id=="rain_return": rain_return=0
	if g.id=="dockworker": _worker_met=true
	if g.id=="dockreturn": _worker_due=0
	# 两趟都沿用同一张脸，手记要能把问杯子和买电池分开记。
	var memory_id:String="rain_statement" if g.id=="rain_return" and g.kind=="cell" else g.id
	var last:Dictionary=memories.get(memory_id,{})
	var result:={"date":date,"visits":int(last.get("visits",0))+1,"last":g.get("outcome","skipped"),
		"asked":g.get("heard",false),"kind":g.kind}
	if g.has("heard_facts"): result.merge(g.heard_facts)
	if g.get("lead",false) and result.last!="sold":
		result.wanted=g.kind
		clues.last_inquiry=date
	elif last.has("wanted") and (g.kind!=last.wanted or result.last!="sold"):
		result.wanted=last.wanted
	# A pickup can happen after today's guests have already been drawn.
	if last.has("order_result") and not g.has("no_booking"): result.order_result=last.order_result
	memories[memory_id]=result


func start_service() -> String:
	if current().is_empty():
		return "现在没有客人在等候。"
	if not _greeted:
		served += 1
		_greeted = true
		var g: Dictionary=queue.front()
		if not g.seller and not g.has("pickup") and not g.get("important",false) and not g.has("bench_return"):
			var key := "%s:%d" % [g.kind,g.get("min_q",1)]
			requested[key]=int(requested.get(key,0))+int(g.get("qty",1))
	serving = true
	return ""


static func _rate(q: int) -> float:
	if q >= 95:
		return 2.6
	if q >= 80:
		return 2.0
	if q >= 60:
		return 1.5
	if q >= 40:
		return 1.2
	return 1.0


static var _definitions := {}

static func _catalog() -> Dictionary:
	if _definitions.is_empty():
		_definitions = preload("res://core/content.gd").table("items")
	return _definitions

static func purchase_price(kind: String,q: int) -> int:
	if kind in ["wood","screw","metal"]: return STOCK[kind]
	return roundi(_catalog()[kind].price*_rate(q)*0.8)

func accepts(guest: Dictionary,kind: String) -> bool:
	if guest.has("neighbour"): return kind in Local.BONDS[guest.neighbour].needs[mini(3,guest.neighbour_round)]
	if guest.id.begins_with("coast_"):
		var ports:Dictionary=preload("res://shop/coastal.gd").PORTS
		return kind in ports.get(guest.id.trim_prefix("coast_"),{}).get("needs",[])
	if guest.get("concert",false) and guest.id=="bar": return kind in ["beer","wine","spirits"]
	if guest.get("important",false) or guest.has("pickup"): return false
	if guest.has("purpose"): return kind in NEEDS[guest.purpose].goods
	if guest.get("kind","")==kind: return true
	if guest.id in _guests().regulars: return kind in _guests().regulars[guest.id].likes
	var interests: Array = Cast.person(guest.id).get("interests",[])
	for tag in _catalog().get(kind.get_slice("@",0),{}).get("tags",[]):
		if tag in interests: return true
	return false

func in_demand(kind:String) -> bool:
	if demand==kind or (scarce and kind=="water"): return true
	if not event_driven: return false
	return (weather=="高温" and kind in ["water","juice","soda"]) or (weather=="寒潮" and kind=="gloves")

func suggested(inv,item: Dictionary) -> int:
	var premium:=in_demand(item.kind)
	return roundi(inv.info(item.kind).price*_rate(item.q)*(1.25 if premium else 1.0))

func batch(inv,id: String, free_only := false) -> Array:
	var g := current()
	if g.is_empty() or g.seller or not inv.items.has(id): return []
	if g.get("important",false) or g.has("pickup") or _holds.get(id,g.id)!=g.id: return []
	var i: Dictionary = inv.items[id]
	if i.kind in ["open_plate","shades","disc_seat"]: return []
	if free_only and (i.has("device") or i.has("part") or i.has("sewn") or g.has("purpose") or g.has("concert")): return []
	if requirement(g,i)!="": return []
	if not inv.is_owned_location(i.loc) or (free_only and (i.loc!="shelf" or i.get("order","")!="")): return []
	if g.id in _guests().regulars and i.q<g.get("min_q",1): return []
	if i.kind!=g.kind and not g.has("concert"): return [i]
	var qty := int(g.get("qty",1))
	var minimum := int(g.get("min_q",1))
	if i.q<minimum: return []
	var result := [i]
	if qty>1:
		var stock: Array = inv.owned()
		stock.sort_custom(func(a,b):return a.q<b.q if a.q!=b.q else a.id<b.id)
		for obj in stock:
			if obj.id==id or obj.kind!=i.kind or obj.q<minimum or obj.get("order","")!="": continue
			# Never attach an individually tracked device to a bundle by accident.
			if obj.has("device") or obj.has("part") or obj.has("sewn"): continue
			if _holds.get(obj.id,g.id)!=g.id or (free_only and obj.loc!="shelf"): continue
			result.append(obj)
			if result.size()==qty: break
	return result if result.size()==qty else []

func quote(inv, id: String, free_only := false) -> int:
	var bundle := batch(inv,id,free_only)
	if bundle.is_empty(): return 0
	var guest := current()
	var item: Dictionary = bundle[0]
	if guest.has("neighbour"): return 0 if free_only else unit_offer(inv,id)
	if guest.id in ["first","tao","dockworker"] and item.kind==guest.kind: return guest.budget
	if not accepts(guest,item.kind): return 0
	if guest.has("rate"):
		var sum:=0
		for unit in bundle:
			var single:=unit_offer(inv,unit.id)
			if single<=0: return 0
			sum+=single
		return sum if sum<=guest.budget else 0
	var total := 0
	for i in bundle: total += suggested(inv,i)
	if guest.id in _guests().regulars:
		var percent: float = _guests().regulars[guest.id].percent
		if guest.id=="bar" and item.kind=="beef": percent=131.25
		var offer := roundi(total*percent/100.0)
		return offer if offer<=guest.budget else 0
	if guest.kind==item.kind or guest.has("purpose"):
		return total if total<=guest.budget else 0
	return mini(maxi(1,roundi(total*0.6)),guest.budget)

func _legacy_offer(inv,id:String) -> int:
	if not inv.items.has(id) or queue.is_empty(): return 0
	var i:Dictionary=inv.items[id]
	var g:Dictionary=queue.front()
	if i.loc not in ["bag","shelf","kitchen"] or i.get("home","")!="": return 0
	if i.kind in ["open_plate","shades","disc_seat"] or _holds.get(id,g.id)!=g.id: return 0
	if g.seller or g.has("pickup") or g.get("important",false) or i.q<g.get("min_q",1): return 0
	if not accepts(g,i.kind) or requirement(g,i)!="": return 0
	if g.id in ["first","tao","dockworker"] and i.kind==g.kind: return g.budget
	if g.id=="coffee_rush": return 180
	if g.has("rate"):
		var market:=1.25 if in_demand(i.kind) else 1.
		market*=1.+.01*float(g.get("street",{}).get(i.kind,0))
		var preference:=1. if g.id.begins_with("coast_") or i.kind==g.kind or g.has("purpose") or g.get("regular",false) else .6
		return maxi(1,roundi(inv.info(i.kind).price*_rate(i.q)*market*preference*int(g.rate)/100.))
	var price:=suggested(inv,i)
	if g.id in _guests().regulars:
		var rate:float=_guests().regulars[g.id].percent
		if g.id=="bar" and i.kind=="beef": rate=131.25
		return roundi(price*rate/100.)
	return price if i.kind==g.kind or g.has("purpose") else maxi(1,roundi(price*.6))

# Keep fractional prices until all selected liquids are accounted for.
func offer_amount(inv,id:String) -> float:
	if not event_driven: return _legacy_offer(inv,id)
	if queue.is_empty(): return 0.
	return price_for(inv,id,queue[0])

func price_for(inv,id:String,g:Dictionary,with_display:=true) -> float:
	if not inv.items.has(id) or _holds.get(id,g.id)!=g.id: return 0.
	var item:Dictionary=inv.items[id]
	if g.seller or g.has("pickup") or g.get("important",false) or not inv.sellable(item): return 0.
	if g.has("neighbour"):
		if _holds.has(id) or id==inv.held: return 0.
		return Local.visit_offer(g,item,suggested(inv,item))
	if g.has("shift_limit") and (_holds.has(id) or not Prices.batch_piece(inv,item)): return 0.
	var liquid:String=inv.liquid(item)
	var key:String=liquid if liquid!="" else item.kind
	var food:bool=Food.FOOD.has(item.kind)
	if inv.fresh_factor(item)<=0: return 0.
	if g.id=="first" or g.get("food",false):
		if not food: return 0.
	elif g.get("food_or_drink",false):
		if not food and liquid=="": return 0.
	elif g.get("both",false):
		if not food and key!="water": return 0.
	elif not _matches(g,key): return 0.
	if key=="water":
		if inv.proof_floor(item)<float(g.get("water_min",60)): return 0.
	elif item.q<g.get("min_q",1) or requirement(g,item)!="": return 0.
	if g.id=="tao" and key=="water": return float(g.budget)*item.ml/500.
	if g.id in ["first","dockworker"] and item.kind==g.kind: return float(g.budget)
	if g.id=="coffee_rush": return 180.
	var base:float=inv.base_value(item)
	if base<=0: return 0.
	var quality:=1. if liquid!="" else _rate(item.q)
	var market:=1.25 if in_demand(key) else 1.
	market*=1.+.01*float(g.get("street",{}).get(key,0))
	market*=Prices.multiplier(inv,item,key,g)
	if with_display: market*=1.+.01*display_bonus(inv,item,g)
	var profile:Dictionary=_guests().regulars.get(g.id,{})
	var rate:float=float(g.get("rate",profile.get("percent",100)))/100.
	var preference:float=g.get("preference",1.)
	if g.has("purpose") and key!=g.kind: preference*=.9
	elif g.get("food_or_drink",false) and food: preference*=1.1
	var price:=base*quality*market*rate*preference
	return price if liquid!="" else maxf(1.,roundf(price))+night_bonus(item,g)

func night_bonus(item:Dictionary,g:Dictionary)->int:
	if not event_driven or not counter_book or item.loc!="shelf" or _holds.has(item.id): return 0
	if not Prices.regular(g) and not g.get("lead_return",false): return 0
	return counter_book.premium(item,_draw_day)

func display_bonus(inv,item:Dictionary,g:Dictionary)->int:
	# 散装饮品沿用按毫升与水质报价的规则。
	if not event_driven or level<2 or item.loc!="shelf" or inv.liquid(item)!="" or not Prices.regular(g): return 0
	return Prices.display_rate(level)

func _matches(g:Dictionary,kind:String) -> bool:
	if g.has("purpose"): return kind in NEEDS[g.purpose].goods
	if g.has("concert") or g.id.begins_with("coast_"): return accepts(g,kind)
	return g.kind==kind

func unit_offer(inv,id:String) -> int:
	return floori(offer_amount(inv,id)+1e-8)

func visit_key() -> String:
	if queue.is_empty(): return ""
	return "%d/%d/%s"%[_draw_day,arrived,queue[0].id]

func snapshot(inv,id:String) -> Array:
	if not inv.items.has(id) or queue.is_empty(): return []
	var view:=[visit_key(),queue[0].budget,Lines.stamp(inv.items[id]),offer_amount(inv,id),queue[0].get("shift_limit",0),queue[0].get("lot",0)]
	if queue[0].has("neighbour"): view.append_array([queue[0].neighbour,queue[0].neighbour_round,inv.items[id].duplicate(true)])
	return view

func selection(inv,ids:Array,versions:Dictionary={},shop=null) -> Dictionary:
	var result:={"price":0,"error":"","items":[],"stale":[]}
	var guest:=current()
	if not serving or guest.is_empty() or guest.seller: result.error="请先接待顾客。"; return result
	if guest.has("neighbour"):
		if shop==null or not shop.local_trade.here(shop,guest.neighbour):
			result.error="得当面把货给这位街坊。"
			return result
		if ids.size()>1:
			result.error="这趟只带一件，换着挑吧。"
			return result
	var seen:={}
	var fluids:=0.
	var water:=false
	var food:=false
	var batch:bool=shop!=null and guest.has("shift_limit")
	var free:=Prices.batch_stock(shop) if batch else {}
	for id in ids:
		if seen.has(id): continue
		seen[id]=true
		var value:=offer_amount(inv,id)
		if guest.has("neighbour") and value>0:
			if not shop.local_trade.saleable(shop,guest.neighbour,inv.items[id]) or shop.local_trade.quote(shop,guest.neighbour,inv.items[id])!=int(value):
				result.stale.append(id)
				continue
		if value<=0 or (batch and not free.has(id)) or (not versions.is_empty() and versions.get(id)!=snapshot(inv,id)):
			result.stale.append(id)
			continue
		var item:Dictionary=inv.items[id]
		result.items.append(item)
		var bonus:=night_bonus(item,guest)
		if bonus:
			result.get_or_add("premiums",{})[id]=bonus
			result.night_sales=result.get("night_sales",0)+int(value)
		if inv.liquid(item)!="": fluids+=value
		else: result.price+=int(value)
		water=water or inv.liquid(item)=="water"
		food=food or Food.FOOD.has(item.kind)
	result.price+=floori(fluids+1e-8)
	if not result.stale:
		var count:int=result.items.size()
		var pay:=0
		if guest.has("shift_limit") and count<=guest.shift_limit: pay=Prices.batch_pay(count)
		elif guest.has("lot") and count>=guest.lot: pay=Prices.lot_pay(guest)
		if pay:
			result.lot_pay=pay
			result.price+=pay
	if result.stale:
		result.error="这批货的价钱得重新算，先别收钱。"
	elif guest.has("shift_limit") and result.items.size()>guest.shift_limit:
		result.error="这趟最多带 %d %s。"%[guest.shift_limit,Prices.SHIFT_GOODS[guest.kind]]
	elif fluids>0. and floori(fluids+1e-8)==0: result.error="液体合计不足 1 G，请再合并一些。"
	elif result.price>guest.budget: result.error="超出预算 %d G"%(result.price-guest.budget)
	elif guest.get("both",false) and not (water and food): result.error="还需要饮用水。" if food else "还需要即食食品。"
	elif result.items.is_empty(): result.error="请先选货。"
	elif not event_driven and result.items.size()<int(guest.get("qty",1)): result.error="还需 %d 件"%(int(guest.get("qty",1))-result.items.size())
	return result

func sell_group(s,ids:Array,versions:Dictionary={}) -> String:
	if s.day.shop!="open" or not serving: return "柜台前没人等着买货。"
	var g:=current()
	if g.has("neighbour") and versions.is_empty(): return "先看过这件货的价钱。"
	var deal:=selection(s.inv,ids,versions,s)
	if deal.error!="": return deal.error
	# 提交前完成整单验证。即使折叠多个来源，同一实物只入账一次。
	var basis:=0
	var display:=0
	for item in deal.items:
		if display_bonus(s.inv,item,g)>0:
			display+=int(offer_amount(s.inv,item.id))-int(price_for(s.inv,item.id,g,false))
		basis+=int(item.get("cost",0))
		_holds.erase(item.id)
		s.inv.remove(item.id)
		if item.has("device"):
			item.device.holder=Local.BONDS[g.neighbour].name if g.has("neighbour") else g.name
			s.bench.outside[item.id]=item.device
	var kind:String=deal.items[0].kind
	last_cart={}
	if s.flow.modern and g.has("shift_limit") and kind=="bread" and deal.items.size()>=2:
		s.facilities.production.bakery.referred(s,g.id)
		last_cart={"date":s.day.day,"count":deal.items.size(),"cash":deal.price,"name":g.name}
	s.day.post(deal.price,"零售",g.name,kind,deal.items.size(),basis,deal.price)
	if s.flow.modern:
		s.flow.counter_book.credit(s.day.day,display,deal.get("lot_pay",0))
		if g.has("shift_limit") and kind=="kit" and deal.items.size()>=2:
			s.flow.counter_book.crew_kits=deal.items.size()
			s.day.record("%s把两包料分开扎好。「一头一包。今晚上天车道试车，老远就能听见。」"%g.name)
		s.flow.counter_book.premiums.merge(deal.get("premiums",{}))
		s.flow.counter_book.night_sales+=deal.get("night_sales",0)
	if deal.has("lot_pay"):
		s.day.record("%s捎走 %d %s%s，收了 %d G，里头有 %d G 是凑单多给的。"%[g.name,deal.items.size(),Prices.SHIFT_GOODS.get(kind,"件"),s.inv.info(kind).name,deal.price,deal.lot_pay])
	received+=int(deal.price)
	if g.id=="tao" and s.inv.liquid(deal.items[0])=="water": _tao_bought=true
	if g.id=="dockworker" and kind=="meal": worker_helped(s.day)
	if g.id=="rain_return" and kind=="cell":
		s.day.record("邱平在柜台上装好电池，按下红键。「我叫邱平。那晚我替班，车是我放进厂的。」")
	if g.id=="coffee_rush": s.market.flags.coffee_sold=true
	queue[0].outcome="sold"
	if g.get("sale_visit")=="meal": s.pickup.fed=true
	if g.has("neighbour"):
		g.kind=kind
		queue[0].kind=kind
		s.local_trade.paid(s,g,deal.items[0])
	s.market.sold(s,deal.items,g,deal.price,false)
	s.bench.concert_sale(s,g,deal.items)
	s.changed()
	return dismiss(s.day)

func worker_helped(d) -> void:
	_worker_due=d.day+2
	d.record("港口工人把口粮裹进外套。「丫头在等我。改天再来道谢。」")

func sell(d,inv,id: String,free_only := false) -> String:
	if event_driven: return "从柜上挑出要卖的货。"
	if not serving or d.shop!="open" or current().has("neighbour"): return "等客人到柜台再卖。"
	var price := quote(inv,id,free_only)
	if price<=0: return "客人没买，货还在柜上。"
	var guest := current()
	var bundle := batch(inv,id,free_only)
	var kind: String = bundle[0].kind
	var basis := 0
	for i in bundle: basis+=int(i.get("cost",0))
	if price>guest.budget: return "这位顾客的钱不够。"
	for i in bundle:
		inv.remove(i.id)
		_holds.erase(i.id)
	d.post(price,"代售" if free_only else "零售",guest.name,kind,bundle.size(),basis,price)
	received+=price
	d.record("售出%s × %d · %s +%d G" % [inv.info(kind).name,bundle.size(),guest.name,price])
	if guest.id=="tao" and kind=="water": _tao_bought=true
	if guest.id=="dockworker" and kind=="meal":
		_worker_due = d.day+2
		d.record("工人把口粮裹进外套。「后天我下了工再来。」")
	return dismiss(d)

func buy(d, inv, offer_index: int) -> String:
	var guest := current()
	if not serving or d.shop != "open" or guest.is_empty() or not guest.seller:
		return "请先接待推销员。"
	if offer_index < 0 or offer_index >= guest.offers.size():
		return "这批货已经不在货单上。"
	var offer: Dictionary = guest.offers[offer_index]
	if d.cash < offer.price:
		return "余额不足。"
	var error: String = inv.room_for(offer.kind, "bag")
	if not error.is_empty():
		return error
	var id: String = inv.add(offer.kind, "bag", offer.q, guest.name)
	if id.is_empty():
		return "背包里放不下这批货。"
	inv.items[id].cost = int(offer.price)
	d.post(-int(offer.price),"采购",guest.name,offer.kind,1)
	paid+=int(offer.price)
	queue[0].offers.remove_at(offer_index)
	if not event_driven: d.record("购入%s · %s −%d G" % [inv.info(offer.kind).name, guest.name, offer.price])
	return ""


func collect(s) -> String:
	if s.flow.modern: return "挑出这单要交的货。"
	var guest := current()
	if not serving or s.day.shop!="open" or not guest.has("pickup"): return "没有正在取货的订单。"
	var o: Dictionary = s.market.orders.get(guest.pickup,{})
	if o.is_empty() or o.due!=s.day.day: return "这笔订单已不在今天的交货单上。"
	if o.kind!=guest.kind or o.qty!=guest.qty or o.total-o.deposit!=guest.budget:
		return "交货单和尾款对不上。"
	var stock: Array = s.market.locked(s,o)
	if stock.size()!=o.qty: return "交货箱里还缺货。"
	for item in stock:
		if item.kind!=o.kind or item.q<o.min_q: return "这件跟客人订的对不上。"
	var error: String = s.market.execute(s,"deliver:"+o.id)
	if error!="": return error
	received += guest.budget
	prune(s.inv)
	return dismiss(s.day)


func early_close(d) -> String:
	if d.shop!="open" or queue.is_empty(): return "店已经关了。"
	if queue[0].get("important",false) or (event_driven and queue[0].id=="first"): return "先接待完这位客人。"
	# Do not use dismiss/shortage here. Cancelled visits, pending orders and
	# unplayed story beats remain eligible on their own original terms.
	var active:bool=event_driven and queue[0].has("pickup")
	if event_driven and _greeted and not active and not queue[0].has("keepsake") and not queue[0].has("intro_job") and not queue[0].has("lead"): _remember(queue[0],d.day)
	queue = queue.filter(func(g): return g.get("important",false) or (event_driven and g.has("pickup")))
	closing = not queue.is_empty()
	if active: return ""
	_advance(d)
	return ""


func answer_rain(d,answer:int) -> String:
	if d.shop!="open" or not serving or current().get("id")!="rain" or answer<0 or answer>=RAIN_REPLIES.size(): return "穿黑雨衣的人不在柜台前。"
	if rain_reply>=0: return "已经问过了。"
	rain_pending=false
	rain_reply=answer
	rain_return=d.day+4
	d.record("黑雨衣 · 检票亭下站台西阶，往右到夜市站台。地下黑市一楼有失物摊，楼下收旧货。")
	return ""

func conclude(d) -> String:
	if d.shop!="open" or not serving or not current().get("important",false):
		return "先接待这位客人。"
	if queue[0].id=="rain" and rain_reply<0: return "先问问他的来意。"
	if queue[0].id=="notice":
		_reopening_end = d.day+3
		d.record("复航 · 明起三天，酒吧收葡萄酒，至少 40 分。" if event_driven else "复航 · 明起三天，酒吧每天收两瓶葡萄酒，至少 40 分，预算 375 G。")
	elif queue[0].id=="cen":
		_cen_seen = true
		d.record("阿岑认出了老梁改过的班次。他替小满提前跑了一班。" if queue[0].has("reply_label") else "阿岑认出了老梁改过的班次。去南堤仓库三楼的安置点核对。")
	queue.pop_front()
	_advance(d)
	return ""


func dismiss(d, timeout: bool = false) -> String:
	if d.shop != "open" or queue.is_empty():
		return "没有可以送走的来客。"
	if queue[0].get("important",false): return "先听完这位客人的话。"
	if event_driven and queue[0].has("pickup") and not queue[0].get("resolved",false): return "请先处理取货。"
	var guest: Dictionary = queue.pop_front()
	if guest.has("intro_job") and guest.get("greeted",false):
		d.record({"foley":"轮渡食堂的小满来替值夜的人买东西。开张那天替我垫卷闸门的，原来就是她。","parcel":"有位母亲来挑路上用的东西。她儿子头一回出海。","vitrine":"高架电车的售票员来了。他家孩子喜欢看店里的影子。"}[guest.intro_job])
	if guest.get("lead",false) and guest.get("greeted",false) and guest.get("outcome")!="sold":
		d.record(guest.name+"在找"+_catalog()[guest.kind].name+"。"+(guest.hint if guest.get("heard",false) else ""))
	if event_driven:
		if _greeted: _remember(guest,d.day)
	elif guest.id == "tao":
		_tao_due = d.day + 3
	elif guest.id=="dockworker": _worker_met = true
	elif guest.id=="dockreturn": _worker_due = 0
	if timeout:
		d.record("%s等了好一阵，走了。"%guest.name)
	_advance(d)
	return ""


func _advance(d) -> void:
	_greeted = false
	serving = false
	if queue.is_empty():
		closing = false
		patience = 0.0
		d.shop = "closed"
		if event_driven: d.hour=18
		else: d.advance_hour()
	else:
		arrived += 1
		if event_driven: d.hour=maxi(d.hour,mini(17,8+floori(9.0*(arrived-1)/maxi(1,total))))
		patience = WAIT


func tick(d, delta: float) -> String:
	if d.shop != "open" or serving or queue.is_empty() or delta <= 0.0 or queue[0].get("important",false):
		return ""
	if event_driven:
		patience=maxf(56.,patience-delta)
		return ""
	patience -= delta
	if patience > 0.0:
		return ""
	var guest: Dictionary = queue[0]
	dismiss(d, true)
	return "%s没等到人，走了。"%guest.name


func report(s) -> Dictionary:
	var rows:={}
	for label in s.flow.REPORT_KEYS: rows[label]=0
	var units:=0
	var deals:=0
	var completed:=0
	for entry in s.day.receipts.slice(_opening_receipts):
		match entry.category:
			"零售","代售":
				rows["商品销售"]+=int(entry.amount)
				units+=int(entry.qty)
				deals+=1
			"尾款":
				rows["订单收入"]+=int(entry.amount)
				completed+=1
			"定金": rows["订单收入"]+=int(entry.amount)
	return {"date":s.day.day,"arrived":served,"count":deals,"units":units,"completed":completed,
		"rows":rows,"net":rows["商品销售"]+rows["订单收入"],"cash":s.day.cash}

func dump() -> Dictionary:
	return {"opening_receipts":_opening_receipts,"rain_pending":rain_pending,"rain_reply":rain_reply,"rain_return":rain_return,"worker_heard":worker_heard,
		"memories":memories.duplicate(true),"clues":clues.duplicate(),"callbacks":callbacks.duplicate(true),
		"requested":requested.duplicate(),
		"level":level,"total":total,"arrived":arrived,"served":served,"closing":closing,"greeted":_greeted,
		"cen_seen":_cen_seen,"worker_met":_worker_met,"worker_due":_worker_due,"reopening_end":_reopening_end,"holds":_holds.duplicate(),
		"paid":paid,"received":received,"scarce":scarce,"demand":demand,"weather":weather,"queue": queue.duplicate(true), "buyers": buyers, "vendor": vendor,
		"patience": patience, "serving": serving, "draw_day": _draw_day,
		"tao_due": _tao_due, "tao_bought": _tao_bought
	}


func restore(data: Dictionary) -> bool:
	if not data.has_all(dump().keys()): return false
	for table in ["memories","clues","callbacks"]:
		if not data[table] is Dictionary: return false
	memories=data.memories.duplicate(true)
	clues=data.clues.duplicate()
	callbacks=data.callbacks.duplicate(true)
	for id in memories:
		var old=memories[id]
		if not id is String or not old is Dictionary or old.get("last") not in ["sold","skipped","booked"]: return false
		for k in ["date","visits"]:
			if not DayFlow.whole(old.get(k)) or old[k]<0: return false
			old[k]=int(old[k])
		if old.get("order_result","") not in ["","kept","broken"]: return false
		if old.has("wanted") and (not old.wanted is String or not _catalog().has(old.wanted)): return false
	for id in clues:
		if not id is String: return false
		if id in ["recognized","finder","disc"]:
			if not clues[id] is String: return false
		elif not DayFlow.whole(clues[id]) or clues[id]<0: return false
		else: clues[id]=int(clues[id])
	for id in callbacks:
		var row=callbacks[id]
		if id not in Dialogue.CONTACTS or not row is Dictionary or not row.get("kept") is bool: return false
		for k in ["due","budget"]:
			if not DayFlow.whole(row.get(k)) or row[k]<1: return false
			row[k]=int(row[k])
	if not data.requested is Dictionary: return false
	if not data.queue is Array or data.queue.size()>10: return false
	for key in ["rain_reply","rain_return","opening_receipts"]:
		var value=data[key]
		if not (value is int or value is float) or int(value)!=value: return false
	if not data.rain_pending is bool: return false
	_opening_receipts=int(data.opening_receipts)
	if _opening_receipts<0: return false
	rain_pending=data.rain_pending
	rain_reply=int(data.rain_reply)
	rain_return=int(data.rain_return)
	if rain_reply< -1 or rain_reply>=RAIN_REPLIES.size() or rain_return<0: return false
	if not data.worker_heard is bool: return false
	worker_heard=data.worker_heard
	requested.clear()
	for key in data.requested:
		if not key is String or not _catalog().has(key.get_slice(":",0)): return false
		var q := int(key.get_slice(":",1))
		var count = data.requested[key]
		if q<1 or q>100 or not (count is int or count is float) or int(count)!=count or count<1: return false
		requested[key]=int(count)
	for field in ["level","total","arrived","served","worker_due","reopening_end"]:
		var n = data[field]
		if not (n is float or n is int) or int(n)!=n or n<0: return false
	for field in ["closing","greeted","worker_met","cen_seen"]:
		if not data[field] is bool: return false
	if not data.holds is Dictionary: return false
	for id in data.holds:
		if not id is String or not data.holds[id] is String or data.holds[id] not in _guests().regulars: return false
	var shift_seen:=false
	for guest in data.queue:
		if not guest is Dictionary: return false
		if not Local.valid_guest(guest) or not Prices.valid_quote(guest,_catalog()): return false
		if guest.has("shift_limit"):
			if shift_seen: return false
			shift_seen=true
		var min_water=guest.get("water_min",60)
		if not (min_water is float or min_water is int) or int(min_water)!=min_water or int(min_water) not in [-1,60,75,90]: return false
		for key in ["food","both","food_or_drink","resolved","heard","greeted","no_booking","lid_story","lead","lead_return","local_pick","returning_worker"]:
			if not guest.get(key,false) is bool: return false
		if guest.get("lead",false) and (not guest.get("hint") is String or not _catalog().has(guest.get("kind",""))): return false
		for key in ["ask_label","offer_label","reply_label","topic","followup"]:
			if not guest.get(key,"") is String: return false
		if guest.has("followup") and not callbacks.has(guest.followup): return false
		if not guest.get("heard_facts",{}) is Dictionary: return false
		if guest.has("answer") and (guest.get("id")!="tao" or guest.answer not in ["open","night"]): return false
		if guest.get("resolved",false): return false
		if not guest.get("street",{}) is Dictionary: return false
		for k in guest.get("street",{}):
			var v=guest.street[k]
			if not _catalog().has(k) or not (v is int or v is float) or v!=int(v) or v< -50 or v>60: return false
		if guest.has("keepsake") and (guest.keepsake not in ["foley","parcel","vitrine","case"] or not guest.get("ask") is String): return false
		if guest.has("intro_job") and (guest.intro_job not in ["foley","parcel","vitrine"] or guest.has("keepsake")): return false
		if guest.has("rate") and (not (guest.rate is int or guest.rate is float) or guest.rate!=int(guest.rate) or guest.rate<1 or guest.rate>300): return false
		if guest.has("purpose"):
			if guest.purpose not in NEEDS or guest.get("qty")!=1 or not guest.has("min_q"): return false
			if guest.kind!=NEEDS[guest.purpose].goods[0] or guest.id!=NEEDS[guest.purpose].id: return false
		if not guest.get("important",false) is bool or not guest.get("pickup","") is String: return false
		if not guest.get("regular",false) is bool: return false
		var priority = guest.get("priority",6)
		if not (priority is int or priority is float) or int(priority)!=priority or priority<1 or priority>6: return false
		if data.closing and not guest.get("important",false) and not guest.has("pickup") and not guest.has("sale_visit"): return false
	if data.level>=LEVELS.size() or data.total>10: return false
	paid = int(data.paid)
	received = int(data.received)
	scarce = data.scarce
	demand = data.demand
	weather = str(data.weather)
	queue = data.queue.duplicate(true)
	for guest in queue:
		guest.budget = int(guest.budget)
		for field in ["qty","min_q","priority","rate","water_min","lot","shift_limit","neighbour_round"]:
			if guest.has(field): guest[field]=int(guest[field])
		for offer in guest.offers:
			offer.price = int(offer.price)
			offer.q = int(offer.q)
	buyers = int(data.buyers)
	last_cart={}
	vendor = data.vendor
	patience = float(data.patience)
	serving = data.serving
	_draw_day = int(data.draw_day)
	_tao_due = int(data.tao_due)
	_tao_bought = data.tao_bought
	total = int(data.total)
	level = int(data.level)
	arrived = int(data.arrived)
	served = int(data.served)
	closing = data.closing
	_greeted = data.greeted
	_cen_seen = data.cen_seen
	_worker_met = data.worker_met
	_worker_due = int(data.worker_due)
	_reopening_end = int(data.reopening_end)
	_holds = data.holds.duplicate()
	return served<=arrived and arrived<=total and _rain_consistent()

# 问杯在前，录音在后。名单中的来客还没有这趟买卖的结果。
func _rain_consistent()->bool:
	var visits:=queue.filter(func(g):return g.get("id")=="rain_return")
	if visits.size()>1: return false
	var cup:Dictionary=memories.get("rain_return",{})
	var voice:Dictionary=memories.get("rain_statement",{})
	if rain_reply<0: return rain_return==0 and not visits and not cup and not voice
	if rain_pending: return false
	if not cup:
		return rain_return>0 and not voice and (not visits or (_draw_day>=rain_return and visits[0].get("kind")=="cup"))
	if rain_return!=0 or cup.get("kind")!="cup" or not cup.get("asked") is bool: return false
	if cup.date<1 or cup.date>_draw_day or cup.visits!=1 or cup.last=="booked": return false
	if not visits and not voice: return true
	if not cup.asked and cup.last!="sold": return false
	if visits: return not voice and visits[0].get("kind")=="cell" and _draw_day>cup.date
	return voice.get("kind")=="cell" and voice.get("asked") is bool and voice.visits==1 \
		and voice.last!="booked" and voice.date>cup.date and voice.date<=_draw_day
