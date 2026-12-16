extends RefCounted
## The morning draw and the remaining queue survive closing the counter and reloading.

const WAIT := 60.0
const Device=preload("res://shop/device.gd")
const REQUESTS := ["water", "cloth", "wood", "screw"]
const STOCK := {"wood": 3, "screw": 2, "metal": 5, "cloth": 5, "cup": 6}

var event_driven:=false
var queue: Array = []
var buyers := 0
var vendor := false
var patience := 0.0
var serving := false
var _draw_day := 0
var _tao_due := 1
var _tao_bought := false
var scarce := false
var demand := ""
var received := 0
var paid := 0
const PROCESSED := ["beer","medicine","tobacco","spirits","wine","lamp","raincoat","lantern","flask","chime","sailboat","satchel","flashlight"]
const PRECIOUS := ["water","wine","craft","custom","receiver","compass","musicbox","glass_ship","travel_set"]
## A requested item is always considered. An unsolicited item must suit this
## visitor, independent of prices, storage and previous offers.
const INTERESTS := {
	"tao":["餐具","织物","饭盒","值班簿","食物","钥匙","照明"],
	"porter":["施工","配件","照明","录音","商品","旅行"],
	"baker":["作物","水源","种源","餐具","建材","酒坊","诊所"],
	"tailor":["织物","旅行","拆解","配件","收藏"],
	"clerk":["线索","收音机","照明","旅行","收藏"],
	"keeper":["食物","饮水","日用品","酒坊","诊所","水源","种源"]
}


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
static var _people := {}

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
	if flags.get("sewn",false):
		keys.append_array(["带兜雨衣","旧绣样"])
	if flags.get("radio_craft",false): keys.append("港务台广播")
	if flags.get("fan_demo",false): keys.append("客房通风")
	var purpose: String = keys[(date-2)%keys.size()]
	var task: Dictionary = NEEDS[purpose]
	for person in _guests().buyers:
		if person.id==task.id:
			g.name=person.name
			break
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
	if _people.is_empty():
		_people = JSON.parse_string(FileAccess.get_file_as_string("res://data/customers.json"))
	return _people


func level_name() -> String:
	return LEVELS[level]


func regulars() -> Dictionary:
	var names := {}
	var pool: Dictionary = _guests().regulars
	for id in pool: names[id] = pool[id].name
	return names


func can_hold(item: Dictionary, regular_id: String) -> bool:
	var profile: Dictionary = _guests().regulars.get(regular_id,{})
	return not profile.is_empty() and item.get("kind","") in profile.likes and item.get("q",0)>=profile.minimum


func hold(inv, id: String, regular_id: String) -> String:
	var item: Dictionary = inv.items.get(id,{})
	if item.is_empty() or item.loc not in inv.OWN or item.home!="": return "只能留下店里的现货。"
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


func generate(d, seed_value: int, flags := {}, orders := {}) -> void:
	if _draw_day == d.day or d.pressure >= 5: return
	_draw_day = d.day
	scarce = d.scarce
	demand = d.demand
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
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d" % [seed_value, d.day])
	total = rank + rng.randi_range(2,3)
	var chance := 0.35 if score>=8 else (0.30 if score>=5 else (0.25 if score>=2 else 0.20))
	var peddler := rng.randf()<chance
	var people := _guests()
	# 重要情节、订单、回访、普通剧情、特殊交易依次占位。溢出的剧情留到下次。
	if d.day>=6 and _reopening_end==0:
		var notice := _story("notice","wine",0,1)
		notice.important = true
		queue.append(notice)
	if flags.get("confirmed",false) and not _cen_seen:
		var cen := _story("cen","ledger",0,1)
		cen.important = true
		queue.append(cen)
	var necessary := queue.size()
	if event_driven:
		var due:int=orders.values().filter(func(o):return o.due==d.day).size()
		total=mini(10,maxi(total,necessary+due))
	var tao_pickup := false
	for order in orders.values():
		if order.due!=d.day or queue.size()>=total: continue
		queue.append(_pickup(order))
		if order.id=="tao": tao_pickup = true
	if d.day>=_tao_due and not tao_pickup and queue.size()<total:
		queue.append(_tao(flags))
	if _worker_due>0 and d.day>=_worker_due and queue.size()<total:
		queue.append(_story("dockreturn","cup",24,3))
	if d.day>=3 and not _worker_met and queue.size()<total:
		queue.append(_story("dockworker","meal",5,4))
	if orders.has("coffee") and orders.coffee.due==d.day+1 and queue.size()<total:
		queue.append(coffee_guest())
	var regulars_today := []
	if d.day>=2:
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
	vendor = peddler and queue.size()<total
	if vendor: queue.append(_vendor(d.day,seed_value))
	for n in range(int(bar_due),2 if rank>=5 else 1):
		if regulars_today.is_empty() or queue.size()>=total: break
		queue.append(_regular(regulars_today.pop_front(),rng,false))
	var pool: Array = []
	var seek_task: bool = d.day>=2 and (d.day%3==2 or flags.get("sewn",false) or flags.get("radio_craft",false) or flags.get("fan_demo",false))
	while queue.size()<total:
		if pool.is_empty(): pool = people.buyers.duplicate()
		var i := rng.randi_range(0,pool.size()-1)
		if not queue.is_empty() and pool[i].id==queue.back().id: i=(i+1)%pool.size()
		var guest: Dictionary = pool.pop_at(i)
		var buyer := _ordinary(guest,rng,d.day,queue.size()==total-1)
		if event_driven and demand in ["water","gloves","raincoat"] and queue.size()==total-1:
			buyer.kind=demand
			buyer.qty=1
			buyer.min_q=1
			buyer.budget=maxi(65,buyer.budget)
			buyer.line={"water":"码头上晒了一天。给我留瓶水。","gloves":"冷风灌进袖口，手都僵了。还有手套吗？","raincoat":"雨点把我的领子蚀出了洞。有雨衣吗？"}[demand]
		if seek_task and buyer.qty==1 and buyer.kind!=demand:
			_contextual(buyer,flags,d.day)
			seek_task=false
		queue.append(buyer)
	if event_driven:
		_price_visits(seed_value,d.day,rank,flags)
		for customer in queue:
			if customer.get("regular",false):
				if flags.get("familiar",false): customer.line="老雷，这副眼镜还是你戴着顺眼。"+customer.line
				elif flags.get("private_disc",false): customer.line="……这段曲子，我好像听过。"+customer.line
				break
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
		if g.get("regular",false) and g.qty==2: continue # 已约定的复航批次
		var row:Array=_guests().get("prices",{}).get(g.id,[130,480,88,108])
		var progress:=clampf((rank-1)/6.+rng.randf_range(0.,.24),0.,1.)
		g.budget=maxi(g.budget,roundi(lerpf(float(row[0]),float(row[1]),progress)))
		g.rate=rng.randi_range(int(row[2]),int(row[3]))
		g.qty=1
		if g.has("purpose"): continue
		var name:String=_catalog()[g.kind].name
		if g.id=="broker": g.line="%s还有吗？我转手也得挣点。"%name
		elif g.min_q>1: g.line="我找%s。成色得有 %d 分。"%[name,g.min_q]
		elif g.get("regular",false): g.line="%s，老样子。"%name
		elif g.kind in _guests().requests:
			g.line={"water":"赶了半天路。还有饮用水吗？","cloth":"我想找点布料补包。","wood":"窗框松了，有木板吗？","screw":"我想买些螺丝。"}.get(g.kind,g.line)
		if date==18 and g.id=="bar" and flags.has("coffee_result"):
			g.more="咖啡按时送到了，早班那帮人总算能醒醒。" if flags.coffee_result=="kept" else "昨天有人空着手回去，早班只能喝开水。"

func coffee_guest() -> Dictionary:
	return {"id":"coffee_rush","name":"会所管事","kind":"coffee","qty":3,"priority":5,
		"line":"今晚来了贵客。三袋咖啡，五百四十，我现在就拿。","more":"听说你替人留着？明天的事明天再说吧。",
		"story":true,"seller":false,"offers":[],"budget":540}

func teach() -> void:
	if queue.is_empty(): return
	var last:Dictionary=queue.pop_back()
	if last.seller: vendor=false
	queue.push_front({"id":"first","name":"街坊","kind":"beef","budget":105,"line":"老板，有吃的吗？",
		"more":"工地刚下夜班。给我来份能直接吃的。","story":true,"seller":false,"offers":[],"priority":1})
	buyers=total-int(vendor)

func _story(id: String,kind: String,budget: int,priority: int) -> Dictionary:
	var profile: Dictionary = _guests()[id]
	return {"id":id,"name":profile.name,"kind":kind,"story":true,"priority":priority,
		"line":profile.line,"more":profile.more,"budget":budget,"seller":false,"offers":[]}


func _tao(flags: Dictionary) -> Dictionary:
	var guest := _story("tao","water",8,3)
	if _tao_bought: guest.line = _guests().tao.again
	if flags.get("reunion",false): guest.line = "今天一份。他自己来买。"
	elif flags.get("sent",false): guest.line = "好。那我今天拿个有盖的。"
	elif flags.get("promise","")=="broken": guest.line = "先问一句，今天有现货吗？"
	elif flags.get("promise","")=="kept": guest.line = "答应我的水，准时收到了。"
	elif flags.get("reply","")=="open": guest.line = "你说照常开，我就照常来了。"
	elif flags.get("reply","")=="night": guest.line = "昨晚收成怎么样？"
	return guest


func _pickup(o: Dictionary) -> Dictionary:
	var label: String = _catalog()[o.kind].name
	return {"id":"pickup-"+o.id,"pickup":o.id,"name":o.name,"kind":o.kind,"story":true,"priority":2,
		"line":"来取订好的%s，%d 份。这是尾款。" % [label,o.qty],
		"more":"按约定交货，缺货就退定金。" if event_driven else "还没齐的话，今晚之前送到交货箱也行。","seller":false,"offers":[],
		"min_q":int(o.min_q),"qty":int(o.qty),"budget":int(o.total-o.deposit)}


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
	for i in 3:
		var kind: String = kinds[stock_rng.randi_range(0,kinds.size()-1)]
		var quality := stock_rng.randi_range(10,39 if date<3 else 94)
		offers.append({"kind":kind,"q":quality,"price":purchase_price(kind,quality)})
	var person: Dictionary = _guests().vendor
	return {"id":"vendor","name":person.name,"kind":"","story":false,"priority":5,
		"line":person.line,"more":person.more,"seller":true,"offers":offers,"budget":0}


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
		return "今天的来客名单尚未排好。"
	if orders is Dictionary: sync_orders(orders)
	level = maxi(1,level)
	total = queue.size()
	arrived = 1
	d.shop = "open"
	patience = WAIT
	serving = false
	return ""


func current() -> Dictionary:
	if patience <= 0.0 or queue.is_empty():
		return {}
	return queue.front().duplicate(true)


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
		_definitions = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	return _definitions

static func purchase_price(kind: String,q: int) -> int:
	if kind in ["wood","screw","metal"]: return STOCK[kind]
	return roundi(_catalog()[kind].price*_rate(q)*0.8)

func accepts(guest: Dictionary,kind: String) -> bool:
	if guest.id.begins_with("coast_"):
		var ports:Dictionary=preload("res://shop/coastal.gd").PORTS
		return kind in ports.get(guest.id.trim_prefix("coast_"),{}).get("needs",[])
	if guest.get("concert",false) and guest.id=="bar": return kind in ["beer","wine","spirits"]
	if guest.get("important",false) or guest.has("pickup"): return false
	if guest.has("purpose"): return kind in NEEDS[guest.purpose].goods
	if guest.get("kind","")==kind: return true
	if guest.id in _guests().regulars: return kind in _guests().regulars[guest.id].likes
	var interests: Array = INTERESTS.get(guest.id,[])
	for tag in _catalog()[kind].tags:
		if tag in interests: return true
	return false

func suggested(inv,item: Dictionary) -> int:
	var premium: bool = (scarce and item.kind=="water") or demand==item.kind
	return roundi(inv.info(item.kind).price*_rate(item.q)*(1.25 if premium else 1.0))

func batch(inv,id: String, free_only := false) -> Array:
	var g := current()
	if g.is_empty() or g.seller or not inv.items.has(id): return []
	if g.get("important",false) or g.has("pickup") or _holds.get(id,g.id)!=g.id: return []
	var i: Dictionary = inv.items[id]
	if i.kind in ["open_plate","shades","disc_seat"]: return []
	if free_only and (i.has("device") or i.has("part") or i.has("sewn") or g.has("purpose") or g.has("concert")): return []
	if requirement(g,i)!="": return []
	if i.loc not in inv.OWN or (free_only and (i.loc!="shelf" or i.get("order","")!="")): return []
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

func unit_offer(inv,id:String) -> int:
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
		var market:=1.25 if (scarce and i.kind=="water") or demand==i.kind else 1.
		market*=1.+.01*float(g.get("street",{}).get(i.kind,0))
		var preference:=1. if g.id.begins_with("coast_") or i.kind==g.kind or g.has("purpose") or g.get("regular",false) else .6
		return maxi(1,roundi(inv.info(i.kind).price*_rate(i.q)*market*preference*int(g.rate)/100.))
	var price:=suggested(inv,i)
	if g.id in _guests().regulars:
		var rate:float=_guests().regulars[g.id].percent
		if g.id=="bar" and i.kind=="beef": rate=131.25
		return roundi(price*rate/100.)
	return price if i.kind==g.kind or g.has("purpose") else maxi(1,roundi(price*.6))

func selection(inv,ids:Array) -> Dictionary:
	var result:={"price":0,"error":"","items":[]}
	var guest:=current()
	if not serving or guest.is_empty() or guest.seller: result.error="请先接待顾客。"; return result
	var seen:={}
	for id in ids:
		if seen.has(id): continue
		seen[id]=true
		var value:=unit_offer(inv,id)
		if value<=0:
			var item:Dictionary=inv.items.get(id,{})
			result.error="物品已移动。" if item.is_empty() else "%s不符合要求。"%inv.info(item.kind).name
			return result
		result.items.append(inv.items[id])
		result.price+=value
	if result.price>guest.budget: result.error="超出预算 %d G"%(result.price-guest.budget)
	elif result.items.size()<int(guest.get("qty",1)): result.error="还需 %d 件"%(int(guest.get("qty",1))-result.items.size())
	return result

func sell_group(s,ids:Array) -> String:
	if s.day.shop!="open" or not serving: return "接待已结束。"
	var g:=current()
	var deal:=selection(s.inv,ids)
	if deal.error!="": return deal.error
	# 提交前完成整单验证。即使折叠多个来源，同一实物只入账一次。
	var basis:=0
	for item in deal.items:
		basis+=int(item.get("cost",0))
		_holds.erase(item.id)
		s.inv.remove(item.id)
		if item.has("device"):
			item.device.holder=g.name
			s.bench.outside[item.id]=item.device
	var kind:String=deal.items[0].kind
	s.day.post(deal.price,"零售",g.name,kind,deal.items.size(),basis,deal.price)
	received+=int(deal.price)
	if g.id=="tao" and kind=="water": _tao_bought=true
	if g.id=="dockworker" and kind=="meal":
		_worker_due=s.day.day+2
		s.day.record("工人把口粮裹进外套。「后天我下了工再来。」")
	if g.id=="coffee_rush": s.market.flags.coffee_sold=true
	s.market.sold(s,deal.items,g,deal.price,false)
	s.bench.concert_sale(s,g,deal.items)
	s.changed()
	return dismiss(s.day)

func sell(d,inv,id: String,free_only := false) -> String:
	if not serving or d.shop!="open": return "请先接待买家。"
	var price := quote(inv,id,free_only)
	if price<=0: return "数量、品质或预算不合适。物品已保留。"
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
	d.record("购入%s · %s −%d G" % [inv.info(offer.kind).name, guest.name, offer.price])
	return ""


func collect(s) -> String:
	var guest := current()
	if not serving or s.day.shop!="open" or not guest.has("pickup"): return "没有正在取货的订单。"
	var o: Dictionary = s.market.orders.get(guest.pickup,{})
	if o.is_empty() or o.due!=s.day.day: return "这笔订单已不在今天的交货单上。"
	if o.kind!=guest.kind or o.qty!=guest.qty or o.total-o.deposit!=guest.budget:
		return "交货单和尾款对不上。"
	var stock: Array = s.market.locked(s,o)
	if stock.size()!=o.qty: return "请先在交货箱备齐这单货。"
	for item in stock:
		if item.kind!=o.kind or item.q<o.min_q: return "成色或货品不符。"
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
	queue = queue.filter(func(g): return g.get("important",false) or (event_driven and g.has("pickup")))
	closing = not queue.is_empty()
	if active: return ""
	_advance(d)
	return ""


func conclude(d) -> String:
	if d.shop!="open" or not serving or not current().get("important",false):
		return "先接待这位客人。"
	if queue[0].id=="notice":
		_reopening_end = d.day+3
		d.record("复航 · 明起三天，酒吧每天收两瓶葡萄酒，至少 40 分，预算 375 G。")
	elif queue[0].id=="cen":
		_cen_seen = true
		d.record("阿岑认出了老梁改过的班次。去南堤安置点核对。")
	queue.pop_front()
	_advance(d)
	return ""


func dismiss(d, timeout: bool = false) -> String:
	if d.shop != "open" or queue.is_empty():
		return "没有可以送走的来客。"
	if queue[0].get("important",false): return "先听完这位客人的话。"
	var guest: Dictionary = queue.pop_front()
	if guest.id == "tao":
		_tao_due = d.day + 3
	if guest.id=="dockworker": _worker_met = true
	if guest.id=="dockreturn": _worker_due = 0
	if timeout:
		d.record("%s等候超时，已离开。" % guest.name)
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
	return "%s等候超时，已离开。%s" % [guest.name, "三天后再来。" if guest.id=="tao" else ""]


func dump() -> Dictionary:
	return {
		"requested":requested.duplicate(),
		"level":level,"total":total,"arrived":arrived,"served":served,"closing":closing,"greeted":_greeted,
		"cen_seen":_cen_seen,"worker_met":_worker_met,"worker_due":_worker_due,"reopening_end":_reopening_end,"holds":_holds.duplicate(),
		"paid":paid,"received":received,"scarce":scarce,"demand":demand,"queue": queue.duplicate(true), "buyers": buyers, "vendor": vendor,
		"patience": patience, "serving": serving, "draw_day": _draw_day,
		"tao_due": _tao_due, "tao_bought": _tao_bought
	}


func restore(data: Dictionary) -> bool:
	if not data.get("requested",{}) is Dictionary: return false
	requested.clear()
	for key in data.get("requested",{}):
		if not key is String or not _catalog().has(key.get_slice(":",0)): return false
		var q := int(key.get_slice(":",1))
		var count = data.requested[key]
		if q<1 or q>100 or not (count is int or count is float) or int(count)!=count or count<1: return false
		requested[key]=int(count)
	for field in ["level","total","arrived","served","worker_due","reopening_end"]:
		var n = data.get(field,0)
		if not (n is float or n is int) or int(n)!=n or n<0: return false
	for field in ["closing","greeted","worker_met","cen_seen"]:
		if not data.get(field,false) is bool: return false
	if not data.get("holds",{}) is Dictionary: return false
	for id in data.get("holds",{}):
		if not id is String or not data.holds[id] is String or data.holds[id] not in _guests().regulars: return false
	for guest in data.queue:
		if not guest.get("street",{}) is Dictionary: return false
		for k in guest.get("street",{}):
			var v=guest.street[k]
			if not _catalog().has(k) or not (v is int or v is float) or v!=int(v) or v< -50 or v>60: return false
		if guest.has("keepsake") and (guest.keepsake not in ["foley","parcel","vitrine","case"] or not guest.get("ask") is String): return false
		if guest.has("rate") and (not (guest.rate is int or guest.rate is float) or guest.rate!=int(guest.rate) or guest.rate<1 or guest.rate>300): return false
		if guest.has("purpose"):
			if guest.purpose not in NEEDS or guest.get("qty")!=1 or not guest.has("min_q"): return false
			if guest.kind!=NEEDS[guest.purpose].goods[0] or guest.id!=NEEDS[guest.purpose].id: return false
		if not guest.get("important",false) is bool or not guest.get("pickup","") is String: return false
		if not guest.get("regular",false) is bool: return false
		var priority = guest.get("priority",6)
		if not (priority is int or priority is float) or int(priority)!=priority or priority<1 or priority>6: return false
		if data.get("closing",false) and not guest.get("important",false) and not guest.has("pickup"): return false
	if data.get("level",0)>=LEVELS.size(): return false
	paid = int(data.get("paid",0))
	received = int(data.get("received",0))
	scarce = data.get("scarce",false)
	demand = data.get("demand","water" if scarce else "")
	queue = data.queue.duplicate(true)
	for guest in queue:
		guest.budget = int(guest.budget)
		for field in ["qty","min_q","priority","rate"]:
			if guest.has(field): guest[field]=int(guest[field])
		for offer in guest.offers:
			offer.price = int(offer.price)
			offer.q = int(offer.q)
	buyers = int(data.buyers)
	vendor = data.vendor
	patience = float(data.patience)
	serving = data.serving
	_draw_day = int(data.draw_day)
	_tao_due = int(data.tao_due)
	_tao_bought = data.tao_bought
	total = int(data.get("total",buyers+int(vendor)))
	level = int(data.get("level",clampi(total-2,1,7)))
	arrived = int(data.get("arrived",maxi(0,total-queue.size()+int(patience>0))))
	served = int(data.get("served",maxi(0,arrived-int(patience>0 and not serving))))
	closing = data.get("closing",false)
	_greeted = data.get("greeted",serving)
	_cen_seen = data.get("cen_seen",false)
	_worker_met = data.get("worker_met",false)
	_worker_due = int(data.get("worker_due",0))
	_reopening_end = int(data.get("reopening_end",0))
	_holds = data.get("holds",{}).duplicate()
	return served<=arrived and arrived<=total
