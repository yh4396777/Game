extends RefCounted
## 头回替街坊凑齐面包才接到码头的装车票。当天的散车和早班车共用收货口。
const Lines=preload("res://shop/order_lines.gd")
const Cast=preload("res://core/cast.gd")
const PRICE:=32
const WAGE:=12
const REGULAR:=4
const DRIVERS:=["porter","keeper","clerk"]
var source:=""
var trips:=0
var station:=""
var checked:=0
var shipped:=0
var count:=0

# 昨晚只播排船计划。到港结果由同一航次决定，换价牌、重看名单、读档都不重抽。
static func _traffic(s,date:int)->int:
	if s.market.events(date).has("strike"): return 0
	return posmod(hash([s.draw_seed,date,"berth"]),3)+1

static func broadcast(s)->String:
	return ["港务台　明天装卸班停工，只留守夜人。",
		"港务台　明早泊位空着，可能有船临时靠岸。",
		"港务台　明早有船候潮，装卸班等靠岸信号。",
		"港务台　明早两条船排队，顺潮就加开一班。"][_traffic(s,s.day.day+1)]

static func demand(s)->int:
	var plan:=_traffic(s,s.day.day)
	if not plan or s.weather_name()=="暴雨": return 2
	var roll:=posmod(hash([s.draw_seed,s.day.day,"landfall"]),100)
	if roll<[0,70,25,10][plan]: return 2
	if roll<[0,93,80,30][plan]: return 4
	return 6

func referred(s,customer:String)->void:
	if source!="" or customer not in DRIVERS: return
	source=customer
	s.day.record("%s把第二个面包包好，留给夜班。伙房的票搁在炉边，开门前能叫脚夫来收。"%Cast.person(source).name)

func received_today(s)->bool:
	return source in DRIVERS and trips>0 and shipped==s.day.day and count in [2,4,6]

func crate_at_home(s)->bool:
	# 和签收共用一只周转箱。当天没搭车或没出门，司机也照常在晚班后还箱。
	return trips>0 and (shipped<s.day.day or (received_today(s) and s.day.raid=="returned"))

func accessible(s,id:String)->bool:
	return source!="" and s.flow.modern and s.flow.stage=="trading" and not s.ending and not s.flow.report \
		and s.day.shop!="open" and s.facilities.near(s,id) and "bread" in s.facilities.production.learned.get(id,[])

func _stock(s,regular:bool)->Array:
	var pool:Array=s.inv.owned()
	var ready:=[]
	var other:=[]
	for it in pool:
		if it.kind!="bread": continue
		if it.get("order_tags",[]) or it.get("order","")!="":
			other.append(it)
			continue
		if s.facilities.production._protected(s,it) or not s.inv.stockable(it): continue
		if it.has("cost") and it.has("material") and (it.loc=="kitchen" or (not regular and it.loc=="bag")):
			ready.append(it)
		else: other.append(it)
	ready.sort_custom(func(a,b):
		if a.q!=b.q: return a.q<b.q
		if a.get("age",0)!=b.get("age",0): return a.get("age",0)>b.get("age",0)
		return a.id<b.id)
	if s.market.orders:
		var keep:={}
		for row in Lines.allocation(s.inv,s.market.orders,other+ready,{},true):
			for uid in row.ids: keep[uid]=true
		ready=ready.filter(func(it):return not keep.has(it.id))
	return ready

func quote(s,id:String,n:int)->Dictionary:
	if not accessible(s,id) or n not in [2,4,6]: return {}
	var sent:bool=shipped==s.day.day
	var stock:=_stock(s,false)
	var max_count:=demand(s)
	var reason:=""
	if sent or s.day.shop!="fresh": reason="今天的车已经走了。"
	elif n>max_count: reason="伙房今天只收 %d 个。"%max_count
	elif stock.size()<n: reason="还差 %d 个自家烤的面包。"%(n-stock.size())
	var pieces:=[]
	var basis:=0
	for it in stock.slice(0,n):
		pieces.append(it.duplicate(true))
		basis+=int(it.cost)
	return {"date":s.day.day,"id":id,"trips":trips,"station":station,"qty":n,"max":max_count,"sent":sent,
		"available":stock.size(),"pieces":pieces,"basis":basis,"reason":reason}

func send(s,id:String,offer:Dictionary)->String:
	var q:=quote(s,id,offer.get("qty",0))
	if not q or offer!=q: return "车次或货变了，再核对一下。"
	if q.reason!="": return q.reason
	_ship(s,q.pieces)
	if trips==2: s.day.record("伙房捎来回票。「两车都收齐了。往后能每天早上给咱们装四个吗？」")
	return ""

func _ship(s,pieces:Array)->void:
	count=pieces.size()
	trips+=1
	shipped=s.day.day
	var cost:=0
	for item in pieces:
		cost+=int(item.cost)
		s.inv.remove(item.id)
	s.day.post(count*PRICE,"尾款","码头伙房","bread",count,cost,count*PRICE)
	s.day.post(-WAGE,"工资","装箱送货")
	s.day.record("码头伙房签收面包 %d 个。付脚钱 %d G，实收 %d G。"%[count,WAGE,count*PRICE-WAGE])
	if trips==1: s.day.record("脚夫捎话。「今晚从干船坞回西巷还箱子，车上还有个空座。」")

func schedule(s,id:String,offer:Dictionary,start:bool)->String:
	var q:=quote(s,id,offer.get("qty",0))
	if not q or offer!=q or trips<2 or start!=(station==""): return "收货票变了，再看一眼。"
	station=id if start else ""
	checked=s.day.day
	s.day.record("明早起，脚夫每天到后厨收四个面包。" if start else "从明早起，脚夫不来收面包了。")
	return ""

# 晨间交接必须在清掉昨日收据、入柜之后，排顾客之前。缺货不拆单、不欠款。
func morning(s)->void:
	if station=="" or checked>=s.day.day or shipped>=s.day.day: return
	checked=s.day.day
	var stock:=_stock(s,true)
	if stock.size()<REGULAR:
		s.day.record("后厨没凑齐四个面包。早班车没装货，脚夫没收钱。")
		return
	_ship(s,stock.slice(0,REGULAR))
	s.facilities.production.after_cart(s)

func dump()->Dictionary:
	return {"source":source,"trips":trips,"station":station,"checked":checked,"shipped":shipped,"count":count}

func restore(raw,units:Dictionary,trained:Dictionary,today:int)->bool:
	if not raw is Dictionary or raw.size()!=6 or not raw.has_all(dump().keys()): return false
	if not raw.source is String or (raw.source!="" and raw.source not in DRIVERS) or not raw.station is String: return false
	for field in ["trips","checked","shipped","count"]:
		var num=raw[field]
		if not (num is int or num is float) or not is_finite(num) or num<0 or int(num)!=num: return false
	if raw.checked>today or raw.shipped>today or raw.trips>raw.shipped: return false
	if (raw.trips==0)!=(raw.shipped==0) or (raw.trips==0)!=(raw.count==0): return false
	if int(raw.count) not in [0,2,4,6] or (raw.trips>0 and raw.source=="") or (raw.checked>0 and raw.trips<2): return false
	if raw.station!="":
		if raw.checked!=today or raw.trips<2 or not units.has(raw.station) or units[raw.station].level<0: return false
		if "bread" not in trained.get(raw.station,[]): return false
	source=raw.source
	trips=int(raw.trips)
	station=raw.station
	checked=int(raw.checked)
	shipped=int(raw.shipped)
	count=int(raw.count)
	return true
