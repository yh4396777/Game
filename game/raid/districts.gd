extends RefCounted
const Relative = preload("res://core/relative_time.gd")
## 栈桥以北。玩家、寻路、物件、光标和存档都用同一组脚点。
const Night = preload("res://raid/night_catalog.gd")
const Lines = preload("res://shop/order_lines.gd")
static var SITES: Dictionary = Night.INDEX.sites
static var CONTRACTS: Dictionary = Night.INDEX.contracts
const INTERVAL := 6
const DELIVERY_DAYS := 3
const PRICE := 38
# 报价只在现场保留。成功的订单、采购和环境变化分别由经营、库存和夜探快照持有。
var preview := ""
var _shown_at := 0.0

func cancel() -> void:
	preview = ""

static func places(s) -> Dictionary:
	var site: Dictionary = SITES[s.harbor.area]
	var stock: Array = site.stock.duplicate()
	stock.append(s.harbor.ROOMS[site.room])
	var points := {"exit":[s.run.exit_x,s.run.exit_level,"撤离"],"district_event":site.event.duplicate()}
	points[site.room] = stock
	if not available(s):
		points.district_event[2] = Relative.when(next_day(s,s.harbor.area),s.day.day)+"再来"
	elif s.harbor.area=="fringe" and s.harbor.searched.has("relay_call"):
		points.district_event[2] = "听回音" if s.harbor.searched.has("relay_lit") else "答复北岸"
	return points

static func bounds(area: String, id: String) -> Rect2:
	var site: Dictionary = SITES[area]
	var event := id=="district_event"
	if not event and id!=site.room: return Rect2()
	var target: Array = site.event if event else site.stock
	if event and site.action in ["purchase","contract"]:
		return Rect2(target[0]-109,765-target[1]*150-108,150,108)
	if event and area=="fringe": return Rect2(target[0]-147,765-target[1]*150-103,195,103)
	if event and area=="factory": return Rect2(target[0]-45,765-target[1]*150-75,40,44)
	if event and area=="scrapyard": return Rect2(target[0]-78,765-target[1]*150-93,156,93)
	return Rect2(target[0]-61,765-target[1]*150-101,122,101)

static func next_day(s,area: String) -> int:
	return int(s.harbor.searched.get("last:"+area,-INTERVAL))+INTERVAL

static func available(s) -> bool:
	return s.day.day>=next_day(s,s.harbor.area)

func inspect(s) -> String:
	var h = s.harbor
	if not SITES.has(h.area) or not s.run.active(s): return ""
	var site: Dictionary = SITES[h.area]
	if not h._close(s,site.event[0],site.event[1]): return ""
	if site.action in ["purchase","contract","relay"] and not h.trail.People.can_talk(s):
		cancel()
		return ""
	if site.action=="relay": return _relay(s)
	var stamp := "last:"+str(h.area)
	if not available(s):
		return Relative.when(next_day(s,h.area),s.day.day)+"再来。"
	if site.action=="produce":
		var kind: String = site.product
		var origin: String = site.origin
		var grade: int = h.quality(h._rng(s,origin+str(s.day.day)))
		if s.inv.add(kind,site.room,grade,origin)=="": return "先腾出"+str(h.ROOMS[site.room])+"的位置"
		h.searched[stamp] = s.day.day
		return h._record(s,"%s里多了一件%s。" % [h.ROOMS[site.room],s.inv.info(kind).name])
	var shop: bool = site.action=="purchase"
	var deadline:=Relative.when(s.day.day+DELIVERY_DAYS,s.day.day)
	if preview=="":
		if shop:
			preview = "「这张卡，港口的老师傅还认。」\n藏品卡 1 张　品质 85　付 %d G\n买下就归你，撤离失败也能保留" % PRICE
		else:
			var job: Dictionary = CONTRACTS[h.area]
			preview = site.quote+"\n"
			preview += "%s %d%s　品质至少 %d\n" % [
				s.inv.info(job.kind).name,job.qty,Lines.unit(job),job.min_q]
			if s.flow.modern:
				preview += "%s到店取货　无定金　交货收 %d G" % [deadline,job.total]
			else:
				preview += "%s交　无定金　交货收 %d G　失约声望 −6" % [deadline,job.total]
		_shown_at = s.run.elapsed_trip
		return ""
	# 双击、按键连发不会签单，也不能反复点同一笔交易。
	if s.run.elapsed_trip-_shown_at<0.28: return ""
	cancel()
	var error := _purchase(s) if shop else _sign(s)
	if error!="": return error
	h.searched[stamp] = s.day.day
	if shop: return h._record(s,"废线夜市 · 藏品卡入包，付 %d G" % PRICE)
	return h._record(s,"%s的委托签好了，%s交货。" % [CONTRACTS[h.area].name,deadline])

func _purchase(s) -> String:
	if s.day.cash<PRICE: return "还差 %d G" % (PRICE-s.day.cash)
	var reason: String = s.inv.room_for("relic","bag")
	if reason!="": return reason
	var item: String = s.inv.add("relic","bag",85,"废线夜市 · 旧货商")
	if item=="": return "背包放不下藏品卡"
	if not s.day.post(-PRICE,"采购","旧货商","relic",1):
		s.inv.remove(item)
		return "现金不足"
	s.inv.items[item].cost = PRICE
	return ""

func _sign(s) -> String:
	if s.market.orders.size()>=3: return "手上还有三笔单子，先交一笔。"
	if s.day.pressure>=4: return "压力太大，先歇一歇。"
	var id := "city-%s-%d" % [s.harbor.area,s.day.day]
	if s.market.flags.has("signed:"+id) or s.market.orders.has(id): return "这份委托已处理"
	var order: Dictionary = CONTRACTS[s.harbor.area].duplicate()
	order.merge({"id":id,"due":s.day.day+DELIVERY_DAYS,"deposit":0})
	s.market.orders[id] = order
	s.market.flags["signed:"+id] = true
	if s.harbor.area=="club": s.run.reassess(s)
	return ""

func _relay(s) -> String:
	var h = s.harbor
	if not h.searched.has("relay_call"):
		h.searched.relay_call = true
		return h._record(s,"「南堤的车到了没？我只听见六个人报到。」")
	if not h.registered: return "老雷　「去南堤仓库楼上查查。司机也得算上。」"
	if h.searched.has("relay_lit"): return "北岸亮着七盏灯。"
	h.searched.relay_lit = true
	return h._record(s,"「七个人，都到了。」海堤尽头，七盏灯依次亮起。")
