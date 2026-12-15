extends RefCounted
## The morning draw and the remaining queue survive closing the counter and reloading.

const WAIT := 60.0
const REQUESTS := ["water", "cloth", "wood", "screw"]
const STOCK := {"wood": 3, "screw": 2, "metal": 5, "cloth": 5, "cup": 6}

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


func generate(d, seed_value: int, flags := {}) -> void:
	if _draw_day == d.day or d.pressure >= 5:
		return
	var people = JSON.parse_string(FileAccess.get_file_as_string("res://data/customers.json"))
	if not people is Dictionary:
		push_error("来客数据读取失败。")
		return
	_draw_day = d.day
	scarce = d.scarce
	demand = d.demand
	received = 0
	paid = 0
	queue.clear()
	serving = false
	patience = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d" % [seed_value, d.day])
	var score: int = d.exposure if d.exposure>=0 else 2*int(d.sign)
	var tier := 3 if score>=8 else (2 if score>=5 else (1 if score>=2 else 0))
	buyers = rng.randi_range([2,4,6,9][tier],[3,5,8,12][tier])
	vendor = rng.randf() < [0.20,0.25,0.30,0.35][tier]
	var has_tao: bool = d.day >= _tao_due
	var pool: Array = people.buyers.duplicate()
	for i in range(buyers - int(has_tao)):
		if pool.is_empty(): pool = people.buyers.duplicate()
		var guest: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var kind: String = REQUESTS[rng.randi_range(0, REQUESTS.size() - 1)]
		var amount := 1
		var minimum := 1
		if d.day>=8:
			var roll := rng.randf()
			if d.day>=15 and roll>=0.75:
				amount = rng.randi_range(2,3)
				minimum = 80
				kind = PRECIOUS[rng.randi_range(0,PRECIOUS.size()-1)]
			elif roll>=(0.40 if d.day>=15 else 0.60):
				amount = rng.randi_range(1,2)
				minimum = 40
				kind = PROCESSED[rng.randi_range(0,PROCESSED.size()-1)]
		if i==0 and demand in ["wood","cloth","medicine"] and minimum==(40 if demand=="medicine" else 1):
			kind = demand
		var line: String = people.requests.get(kind,"")
		if minimum>1:
			var label: String = _catalog()[kind].name
			line = "想收%d份%s。至少得有%d分。" % [amount,label,minimum]
		queue.append({
			"qty":amount, "min_q":minimum, "id": guest.id, "name": guest.name, "kind": kind, "story": false,
			"line": line, "more": guest.more, "seller": false,
			"offers": [], "budget": rng.randi_range(85,175)*amount if minimum>1 else (52 if kind=="water" else rng.randi_range(20,52))
		})
	if vendor:
		var stock_rng := RandomNumberGenerator.new()
		stock_rng.seed = hash("stock:%d:%d" % [seed_value,d.day])
		var offers: Array = []
		var kinds := STOCK.keys()
		if d.day>=3: kinds.append_array(["grain","leaf","grape","grain_seed","grape_seed","leaf_seed","chem","relic"])
		if d.day>=3:
			kinds.append_array(["wire","lens","cell","wax","cord","spring","tin","scrap_radio","umbrella","clock"])
		if d.day>=8: kinds.append_array(["design","coil","bulb","oilskin","kit","patch"])
		for i in 3:
			var kind: String = kinds[stock_rng.randi_range(0, kinds.size() - 1)]
			var quality := stock_rng.randi_range(10,39 if d.day<3 else 94)
			var price := purchase_price(kind,quality)
			offers.append({"kind":kind,"q":quality,"price":price})
		queue.append({
			"id": "vendor", "name": people.vendor.name, "kind": "", "story": false,
			"line": people.vendor.line, "more": people.vendor.more, "seller": true,
			"offers": offers, "budget": 0
		})
	# Reserve the original three (item, grade) draw pairs. This keeps the
	# established encounter order even if vendor stock generation changes.
	if vendor:
		for step in 6: rng.randi()
	for i in range(queue.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var item: Dictionary = queue[i]
		queue[i] = queue[j]
		queue[j] = item
	if has_tao:
		var words: String = people.tao.again if _tao_bought else people.tao.line
		if flags.get("reunion",false): words = "今天一份。他自己来买。"
		elif flags.get("sent",false): words = "好。那我今天拿个有盖的。"
		elif flags.get("promise","")=="broken": words = "先问一句，今天有现货吗？"
		elif flags.get("promise","")=="kept": words = "答应我的水，准时收到了。"
		elif flags.get("reply","")=="open": words = "你说照常开，我就照常来了。"
		elif flags.get("reply","")=="night": words = "昨晚收成怎么样？"
		queue.push_front({
			"id": "tao", "name": people.tao.name, "kind": "water", "story": true,
			"line":words,
			"more": people.tao.more, "seller": false, "offers": [], "budget": 8
		})


func open(d) -> String:
	if d.shop != "fresh" or d.hour < 7 or d.hour >= 12 or d.pressure >= 5:
		return "今天已经不能再开门了。"
	if _draw_day != d.day or queue.is_empty():
		return "今天的来客名单尚未排好。"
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
	if guest.get("kind","")==kind: return true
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
	var i: Dictionary = inv.items[id]
	if i.loc not in inv.OWN or (free_only and (i.loc!="shelf" or i.get("order","")!="")): return []
	if i.kind!=g.kind: return [i]
	var qty := int(g.get("qty",1))
	var minimum := int(g.get("min_q",1))
	if i.q<minimum: return []
	var result := [i]
	if qty>1:
		var stock: Array = inv.owned()
		stock.sort_custom(func(a,b):return a.q<b.q if a.q!=b.q else a.id<b.id)
		for obj in stock:
			if obj.id==id or obj.kind!=i.kind or obj.q<minimum or obj.get("order","")!="": continue
			if free_only and obj.loc!="shelf": continue
			result.append(obj)
			if result.size()==qty: break
	return result if result.size()==qty else []

func quote(inv, id: String, free_only := false) -> int:
	var bundle := batch(inv,id,free_only)
	if bundle.is_empty(): return 0
	var guest := current()
	var item: Dictionary = bundle[0]
	if guest.id=="tao" and item.kind=="water": return guest.budget
	var total := 0
	for i in bundle: total += suggested(inv,i)
	if guest.kind==item.kind:
		return total if total<=guest.budget else 0
	if not accepts(guest,item.kind): return 0
	return mini(maxi(1,roundi(total*0.6)),guest.budget)

func sell(d,inv,id: String,free_only := false) -> String:
	if not serving or d.shop!="open": return "请先接待买家。"
	var price := quote(inv,id,free_only)
	if price<=0: return "数量、品质或预算不合适。物品已保留。"
	var guest := current()
	var bundle := batch(inv,id,free_only)
	var kind: String = bundle[0].kind
	var basis := 0
	for i in bundle: basis+=int(i.get("cost",0))
	d.post(price,"代售" if free_only else "零售",guest.name,kind,bundle.size(),basis,price)
	for i in bundle: inv.remove(i.id)
	received+=price
	d.record("售出%s × %d · %s +%d 券" % [inv.info(kind).name,bundle.size(),guest.name,price])
	if guest.id=="tao" and kind=="water": _tao_bought=true
	return dismiss(d)

func buy(d, inv, offer_index: int) -> String:
	var guest := current()
	if not serving or d.shop != "open" or guest.is_empty() or not guest.seller:
		return "请先接待推销员。"
	if offer_index < 0 or offer_index >= guest.offers.size():
		return "这批货已经不在货单上。"
	var offer: Dictionary = guest.offers[offer_index]
	if d.cash < offer.price:
		return "代金券不足。"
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
	d.record("购入%s · %s −%d 券" % [inv.info(offer.kind).name, guest.name, offer.price])
	return ""


func dismiss(d, timeout: bool = false) -> String:
	if d.shop != "open" or queue.is_empty():
		return "没有可以送走的来客。"
	var guest: Dictionary = queue.pop_front()
	if guest.id == "tao":
		_tao_due = d.day + 3
	if timeout:
		d.record("%s等候超时，已离开。" % guest.name)
	serving = false
	if queue.is_empty():
		patience = 0.0
		d.shop = "closed"
		d.advance_hour()
	else:
		patience = WAIT
	return ""


func tick(d, delta: float) -> String:
	if d.shop != "open" or serving or queue.is_empty() or delta <= 0.0:
		return ""
	patience -= delta
	if patience > 0.0:
		return ""
	var guest: Dictionary = queue[0]
	dismiss(d, true)
	return "%s等候超时，已离开。%s" % [guest.name, "三天后再来。" if guest.story else ""]


func dump() -> Dictionary:
	return {
		"paid":paid,"received":received,"scarce":scarce,"demand":demand,"queue": queue.duplicate(true), "buyers": buyers, "vendor": vendor,
		"patience": patience, "serving": serving, "draw_day": _draw_day,
		"tao_due": _tao_due, "tao_bought": _tao_bought
	}


func restore(data: Dictionary) -> void:
	paid = int(data.get("paid",0))
	received = int(data.get("received",0))
	scarce = data.get("scarce",false)
	demand = data.get("demand","water" if scarce else "")
	queue = data.queue.duplicate(true)
	for guest in queue:
		guest.budget = int(guest.budget)
		for field in ["qty","min_q"]:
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
