extends RefCounted
## 栈桥以北。玩家、寻路、物件、光标和存档都用同一组脚点。
const SITES := {
	"factory":{"room":"lathe","stock":[543,1],"event":[692,2,"拉下料闸"],"lamp":Color("feb076")},
	"office":{"room":"counterfeit","stock":[695,1],"event":[479,2,"看采购单"],"lamp":Color("a7dded")},
	"subway":{"room":"barter","stock":[528,1],"event":[665,0,"问价"],"lamp":Color("ef8b7d")},
	"scrapyard":{"room":"circuit","stock":[684,1],"event":[466,0,"拆机壳"],"lamp":Color("a8d8c0")},
	"fringe":{"room":"relay","stock":[508,1],"event":[699,3,"接通中继"],"lamp":Color("9fc5ed")},
	"club":{"room":"vault","stock":[705,1],"event":[522,3,"听管家说"],"lamp":Color("ffd591")}
}
const CONTRACTS := {
	"office":{"kind":"flask","name":"银厦采购","min_q":65,"qty":2,"total":98},
	"club":{"kind":"glass_ship","name":"云庭会所","min_q":80,"qty":1,"total":148}
}
const INTERVAL := 6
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
		points.district_event[2] = "第 %d 日再来" % next_day(s,s.harbor.area)
	elif s.harbor.area=="fringe" and s.harbor.searched.has("relay_call"):
		points.district_event[2] = "听回音" if s.harbor.searched.has("relay_lit") else "答复北岸"
	return points

static func bounds(area: String, id: String) -> Rect2:
	var site: Dictionary = SITES[area]
	var event := id=="district_event"
	if not event and id!=site.room: return Rect2()
	var target: Array = site.event if event else site.stock
	if event and area in ["subway","club","office"]:
		return Rect2(target[0]-109,765-target[1]*150-108,150,108)
	if event and area=="fringe": return Rect2(target[0]-147,765-target[1]*150-103,195,103)
	if event and area=="factory": return Rect2(target[0]-73,765-target[1]*150-97,88,97)
	if event and area=="scrapyard": return Rect2(target[0]-78,765-target[1]*150-93,156,93)
	return Rect2(target[0]-61,765-target[1]*150-101,122,101)

static func next_day(s,area: String) -> int:
	return int(s.harbor.searched.get("last:"+area,-INTERVAL))+INTERVAL

static func available(s) -> bool:
	return s.day.day>=next_day(s,s.harbor.area)

func inspect(s) -> String:
	var h = s.harbor
	if not SITES.has(h.area) or not s.away() or s.run.remaining<=0 or s.run.health<=0: return ""
	var site: Dictionary = SITES[h.area]
	if not h._close(s,site.event[0],site.event[1]): return ""
	if h.area=="fringe": return _relay(s)
	var stamp := "last:"+str(h.area)
	if not available(s):
		return "下回再来　·　第 %d 日" % next_day(s,h.area)
	if h.area in ["factory","scrapyard"]:
		var kind := "coil" if h.area=="factory" else "cell"
		var origin := "机厂余料" if h.area=="factory" else "废机拆件"
		var grade: int = h.quality(h._rng(s,origin+str(s.day.day)))
		if s.inv.add(kind,site.room,grade,origin)=="": return "先腾出"+str(h.ROOMS[site.room])+"的位置"
		h.searched[stamp] = s.day.day
		return h._record(s,"%s里多了一件%s。" % [h.ROOMS[site.room],s.inv.info(kind).name])
	var shop: bool = h.area=="subway"
	if preview=="":
		if shop:
			preview = "「这张卡，港口的老师傅还认。」\n藏品卡 ×1　85 分　付 %d G\n买下放进背包，撤离失败仍保留" % PRICE
		else:
			var job: Dictionary = CONTRACTS[h.area]
			preview = "「夜班的两个伙计，想喝口热的。」\n" if h.area=="office" else "「他想带一艘雾港的船回家。」\n"
			preview += "%s ×%d　至少 %d 分　第 %d 日交\n无定金　交货收 %d G　失约声望 −6" % [
				s.inv.info(job.kind).name,job.qty,job.min_q,s.day.day+3,job.total]
		_shown_at = s.run.elapsed_trip
		return ""
	# 双击、按键连发不会签单，也不能反复点同一笔交易。
	if s.run.elapsed_trip-_shown_at<0.28: return ""
	cancel()
	var error := _purchase(s) if shop else _sign(s)
	if error!="": return error
	h.searched[stamp] = s.day.day
	return h._record(s,"废线夜市 · 藏品卡入包" if shop else "接下%s的委托。" % CONTRACTS[h.area].name)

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
	if s.market.orders.size()>=3: return "交货箱已满"
	if s.day.pressure>=4: return "压力过高，暂缓接单"
	var id := "city-%s-%d" % [s.harbor.area,s.day.day]
	if s.market.flags.has("signed:"+id) or s.market.orders.has(id): return "这份委托已处理"
	var order: Dictionary = CONTRACTS[s.harbor.area].duplicate()
	order.merge({"id":id,"due":s.day.day+3,"deposit":0})
	s.market.orders[id] = order
	s.market.flags["signed:"+id] = true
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
