extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## Only real tickets count. Reservations are labels on physical items.
const Lines=preload("res://shop/order_lines.gd")
const Growth=preload("res://shop/growth.gd")
const Supplies=preload("res://shop/supplies.gd")
var refunds:={}
const Day = preload("res://shop/day.gd")
const Charter=preload("res://shop/charter.gd")
var reserve := {"meal":2,"water":2}
var flags := {}
var legend := {}
var orders := {}
var history: Array = []
var debt := 0
var rent := 0
var overdue := 0
var given := 0
var facade := false
var authorised := false
var kept := 0
var broken := 0
var best := {}
var holders := {}
var first_trade := ""
var review := ""
var day_start := 60
var last_cash := 0
var _held := {}
var targets := {}
var misses: Array = []
var accounts: Array = []
var sold_lines := {}
var event_filled := {}
var opened_day := 0
var settled_day := 0
var peak_sale := {}
var short_totals := {}
var day_sales := 0
var builds: Array = []
var idle := {}
var _assets := {}
var inbound := {}
var partners := {}
var last_load := ""
# Buyers keep their own reorder calendars. A delivery moves only that buyer
# onto their next actual job. Walking away from an unsigned quote costs nothing.
const PARTNERS := {
	"bar":{"name":"码头酒吧","goods":["beer","spirits","wine","beef"],
		"line":"夜班散场得晚。开到两点，后半夜还要补一趟货。","cycle":[["beer",2,40],["wine",2,40],["spirits",2,60]]},
	"engineer":{"name":"旧港广播室","goods":["receiver","echo"],
		"line":"广播室重新开张，机架上还有好几处空位。","cycle":[["coil",2,40],["kit",2,40],["bulb",2,60]]},
	"keeper":{"name":"临街旅店","goods":["flask","travel_set","raincoat","lamp","desk_fan"],
		"line":"顶楼住满了人。每间留一份，先给临街的几间送。","cycle":[["water",3,40],["flask",2,40],["lamp",2,40]]},
	"clerk":{"name":"雨巷邮局","goods":["raincoat","oilskin","travel_set"],
		"line":"东堤那一班也想试试你做的，取货时带来就好。","cycle":[["raincoat",2,40],["satchel",2,60],["oilskin",3,40]]},
	"tailor":{"name":"公寓裁缝铺","goods":["raincoat","patch","oilskin"],
		"line":"旧衣服改成挎包，剩下的边角料正好补在袖子上。","cycle":[["patch",3,40],["cord",3,40],["cloth",2,60]]},
	"porter":{"name":"装卸班","goods":["lantern","flashlight","lamp","raincoat"],
		"line":"这趟去南堤守夜，兄弟们的东西一并托给我。","cycle":[["flashlight",2,40],["raincoat",2,40],["medicine",2,40]]},
	"baker":{"name":"渡口面包房","goods":["grain","grape"],
		"line":"今早的面包全订出去了。接下来几批货有着落吗？","cycle":[["grain",2,40],["grape",2,40],["water",3,60]]}
}
const FREIGHT := {
	"lumber":{"wood":3,"metal":2,"screw":3},
	"repairs":{"cloth":2,"wire":2,"tin":2},
	"grain":{"grain_seed":2,"grain":1},
	"orchard":{"grape_seed":1,"leaf_seed":1},
	"clinic":{"chem":2},
	"craft":{"relic":1,"design":1}
}
const CAMPAIGNS := {0:["wood","栈桥检修","修栈桥"],5:["medicine","诊所补货","送诊所"],10:["cloth","车队启程","给车队"]}
const SOURCES := {
	"desk_fan":"工业废墟区、旧货行","turntable":"电子垃圾场、返航拼舱","port_tone":"地下黑市",
	"port_box":"云庭会所、旧货行","umbrella":"公寓衣柜、旧货行","scrap_radio":"南堤磅房、电子垃圾场",
	"water":"南堤补给船、轮渡冷藏室", "meal":"南堤补给船、轮渡冷藏室", "raw":"公寓 B1 水箱、轮渡配餐台",
	"cloth":"公寓衣柜、南堤磅房", "wood":"南堤卸货区、低潮货箱", "screw":"公寓工具箱、低潮货箱",
	"metal":"南堤卸货区、工具箱", "cup":"轮渡办公室、公寓衣柜", "relic":"南堤封存区",
	"design":"南堤封存区、推销员", "chem":"轮渡办公室、南堤封存区",
	"grain":"轮渡配餐台、后院", "grape":"后院、推销员", "leaf":"后院、推销员",
	"grain_seed":"轮渡冷藏室、推销员", "grape_seed":"南堤封存区、推销员", "leaf_seed":"轮渡配餐台、推销员"
}

func dump() -> Dictionary:
	return {"reserve":reserve,"flags":flags,"legend":legend,"orders":orders,"history":history,
		"debt":debt,"refunds":refunds,"rent":rent,"overdue":overdue,"given":given,"facade":facade,"authorised":authorised,
		"kept":kept,"broken":broken,"best":best,"holders":holders,"first_trade":first_trade,"review":review,
		"day_start":day_start,"last_cash":last_cash,"held":_held,
		"targets":targets,"misses":misses,"accounts":accounts,"sold_lines":sold_lines,"event_filled":event_filled,
		"opened_day":opened_day,"settled_day":settled_day,"peak_sale":peak_sale,"short_totals":short_totals,
		"day_sales":day_sales,"builds":builds,"idle":idle,"assets":_assets,"inbound":inbound,"partners":partners,"last_load":last_load}.duplicate(true)

func restore(data: Dictionary, inv) -> bool:
	var all := dump()
	for k in all:
		if not data.has(k): return false
		if all[k] is int:
			if not (data[k] is float or data[k] is int) or int(data[k])!=data[k]: return false
			all[k]=int(data[k])
		elif typeof(data[k])==typeof(all[k]): all[k]=data[k]
		else: return false
	if all.flags.has("city_seed") and (not _whole_fields(all.flags,["city_seed"]) or all.flags.city_seed>=65521): return false
	for key in ["meal","water"]:
		if not _whole_fields(all.reserve,[key]): return false
		all.reserve[key] = clampi(int(all.reserve[key]),0,14)
	if all.given<0 or all.given>2 or all.debt<0 or all.rent<0 or all.overdue<0: return false
	for key in all.partners:
		var row = all.partners[key]
		if key not in PARTNERS or not row is Dictionary or not row.get("source") is String: return false
		if not _whole_fields(row,["count","next","misses"]): return false
	var unpaid:=0
	for id in all.refunds:
		if not id is String or not _whole_fields(all.refunds,[id]): return false
		unpaid+=all.refunds[id]
	if unpaid>all.debt: return false
	for order_id in all.orders:
		var o = all.orders[order_id]
		if not o is Dictionary or not o.has_all(["id","kind","name","qty","min_q","total","due","deposit"]): return false
		if o.id!=order_id or not o.kind is String or inv.info(o.kind).is_empty(): return false
		for attr in ["qty","min_q","total","due","deposit"]:
			if not (o[attr] is float or o[attr] is int) or o[attr]<0 or int(o[attr])!=o[attr]: return false
			o[attr]=int(o[attr])
		if o.qty<=0 or o.min_q<1 or o.min_q>100 or o.deposit>o.total or not o.name is String: return false
		if not Lines.valid(inv,o): return false
		for attr in ["contact","pickup_line","thanks","request"]:
			if not o.get(attr,"") is String: return false
		if o.has("buyer"):
			if not all.partners.has(o.buyer): return false
			var partner: Dictionary=all.partners[o.buyer]
			var cycle: Array=PARTNERS[o.buyer].cycle
			if order_id!=_partner_id(o.buyer,partner) or o.name!=PARTNERS[o.buyer].name: return false
			if [o.kind,o.qty,o.min_q]!=cycle[partner.count%cycle.size()]: return false
	var counts := {}
	for i in inv.items.values():
		if not i.get("order_tags",[]) is Array: return false
		var marked:={}
		for id in i.get("order_tags",[]):
			if not id is String or marked.has(id) or not all.orders.has(id): return false
			marked[id]=true
		var tag = i.get("order","")
		if tag=="": continue
		if i.has("device") or i.has("part"): return false
		if not all.orders.has(tag) or not inv.is_owned_location(i.loc): return false
		var o: Dictionary = all.orders[tag]
		if o.kind!=i.kind or i.q<o.min_q: return false
		counts[tag]=int(counts.get(tag,0))+1
		if counts[tag]>o.qty: return false
	for batch in all.history:
		if not batch is Dictionary: return false
		for k in batch:
			if not k is String or not _whole_fields(batch,[k]) or inv.info(k.get_slice(":",0)).is_empty(): return false
			if not k.get_slice(":",1).is_valid_int() or int(k.get_slice(":",1))<1 or int(k.get_slice(":",1))>100: return false
	for key in all.targets:
		if not key is String or inv.info(key).is_empty() or not _whole_fields(all.targets,[key]): return false
		all.targets[key] = clampi(int(all.targets[key]),0,99)
	for row in all.misses:
		if not row is Dictionary or not row.has_all(["id","day","name","kind","qty","q","need","declined","reason"]): return false
		for key in ["id","name","kind","reason"]:
			if not row[key] is String: return false
		if inv.info(row.kind).is_empty() or not _whole_fields(row,["day","qty","q","need","declined"]): return false
	for row in all.accounts:
		if not row is Dictionary or not row.get("balanced") is bool: return false
		if not _whole_fields(row,["day","start","cash","paid","income","buyers","sales"]): return false
		if not row.get("receipts") is Array or not Day.valid_receipts(row.receipts,inv): return false
	for key in all.sold_lines:
		var row = all.sold_lines[key]
		if not key is String or not row is Dictionary or inv.info(key).is_empty() or not _whole_fields(row,["qty","cost","sold","last"]): return false
	for row in all.builds:
		if not row is Dictionary or not row.get("name") is String or not _whole_fields(row,["day","level"]): return false
	if all.last_load!="" and Charter.unpack(inv,all.last_load).is_empty(): return false
	if not all.inbound.is_empty():
		var manifest: Dictionary=all.inbound
		if not _whole_fields(manifest,["arrival","total","q"]): return false
		if manifest.q<1 or manifest.q>100 or manifest.arrival<6 or manifest.arrival%3!=0: return false
		if not inv.list_at("freight").is_empty(): return false
		if manifest.get("id")=="charter":
			if manifest.get("code")!=all.last_load or all.last_load=="": return false
			if not manifest.get("cargo") is Dictionary or not manifest.get("prices") is Dictionary: return false
			if not _whole_fields(manifest.cargo,manifest.cargo.keys()) or not _whole_fields(manifest.prices,manifest.prices.keys()): return false
			if manifest!=Charter.invoice(inv,all.last_load,manifest.arrival,manifest.q): return false
		else:
			if manifest.get("id") not in FREIGHT: return false
			if not manifest.get("prices") is Dictionary or not _whole_fields(manifest.prices,FREIGHT[manifest.id].keys()): return false
			var amount:=0
			for kind in FREIGHT[manifest.id]: amount+=int(manifest.prices[kind])*int(FREIGHT[manifest.id][kind])
			if amount!=manifest.total: return false
	if not all.peak_sale.is_empty():
		if not all.peak_sale.get("line") is String or not (all.peak_sale.get("margin") is float or all.peak_sale.get("margin") is int): return false
	for key in all.best:
		if not key is String or inv.info(key).is_empty(): return false
		if not all.best[key] is Dictionary or not _whole_fields(all.best[key],["q","day"]): return false
		if not all.best[key].get("source") is String or not all.best[key].get("buyer") is String: return false
		if not all.best[key].get("material") is String: return false
	for key in all.short_totals:
		if not key is String or inv.info(key).is_empty(): return false
	for table in [all.idle,all.short_totals,all.assets,all.event_filled]:
		for key in table:
			if not (table[key] is float or table[key] is int) or int(table[key])!=table[key] or table[key]<0: return false
			table[key]=int(table[key])
	for k in all:
		set({"held":"_held","assets":"_assets"}.get(k,k), all[k])
	return true

static func _whole_fields(row: Dictionary,keys: Array) -> bool:
	for key in keys:
		var n=row.get(key)
		if not (n is float or n is int) or int(n)!=n or n<0: return false
		row[key]=int(n)
	return true

func exposure(s) -> int:
	if overdue>=2: return 0
	var stations: int = s.industry.stations_count()+int(s.day.waterworks)
	return clampi(2*int(s.day.sign)+s.inv.shelves-3+int(stations>=2)+int(stations>=4)+2*int(facade),0,9)

const NEWS:=[
	["water",5,7,"港口供水管道再次发生故障。"],
	["demolition",8,0,"旧城拆迁，围墙外的通道开了。"],
	["rain",9,11,"雾港预计三日持续降雨。"],
	["shutdown",12,14,"南部工业区停产整顿，工业品供应减少。"],
	["strike",16,17,"港口工人罢工，港口供货延迟。"],
	["water",16,17,"断桥延误，饮用水告急。"],
	["festival",20,21,"街区节庆开幕，饮料摊排起长队。"],
	["layoffs",25,27,"企业裁员，工人勒紧裤腰带。"],
	["protest",27,29,"旧城居民抗议生活物资涨价。"]
]

func events(date:int) -> Dictionary:
	var active:={}
	if flags.has("city_seed"):
		active=preload("res://raid/city_events.gd").outlook(date,int(flags.city_seed))
	for row in NEWS:
		if date>=row[1] and (row[2]==0 or date<=row[2]):
			active[row[0]]={"start":row[1],"end":row[2],"text":row[3]}
	return active

func morning(s) -> void:
	s.day.receipts.clear()
	if s.flow.flags.get("placard",{}).get("day",s.day.day)<s.day.day: s.flow.flags.erase("placard")
	if not s.bench.sample.is_empty() or s.inv.count_kind("desk_fan")>0: flags.fan_demo=true
	day_sales = 0
	s.day.exposure = exposure(s)
	s.day.scarce = s.day.day in [16,17] and given<2
	var event := campaign(s.day.day)
	s.day.demand = event.get("kind","")
	if s.flow.modern:
		flags.city_seed=posmod(s.draw_seed,65521)
		flags.weather=s.weather_name()
		flags.city_events=events(s.day.day)
		var change:String={"寒潮":"gloves","高温":"water","酸雨":"raincoat"}.get(flags.weather,"")
		if change!="": s.day.demand=change
		match flags.weather:
			"晴天":
				if s.facilities.known.has("grow"): s.day.record("晴天 · 谷物和葡萄品质提升。")
			"酸雨": s.day.record("酸雨 · 露天种植、水处理和集雨暂停。")
			"高温": s.day.record("高温 · 饮料和净水紧缺。")
			"寒潮": s.day.record("寒潮 · 保暖手套紧缺。")
			"暴雨": s.day.record("暴雨 · 停渡，集雨量翻倍。")
		for news in flags.city_events.values():
			if news.start==s.day.day: s.day.record(news.text)
		if flags.city_events.has("water"):
			s.day.demand="water"
			s.day.scarce=true
		elif flags.city_events.has("festival"): s.day.demand="juice"
	if not event.is_empty() and event.kind==s.day.demand: s.day.record("%s · %s紧缺" % [event.name,s.inv.info(event.kind).name])
	day_start = s.day.cash
	_arrival(s)
	if s.day.day==18: s.day.record("食堂重新开伙。")
	if s.harbor.registered: legend["陈渡"]=true
	if flags.get("handoff",false) and not flags.get("confirmed",false):
		flags.confirmed = true
		s.day.record("原件交出去了。等阿岑看过，再问那道压痕。")
	s.industry.dawn(s)
	if s.day.day==31 and not s.flow.modern:
		var story := "老梁还没有消息。"
		if flags.get("reunion",false): story = "窗边的第三双筷子，是老梁留给小满的。"
		elif s.harbor.registered: story = "车队七人已登记，食堂还等着归期。"
		elif s.harbor.driver_found: story = "老梁还在替六个工人补登记。"
		elif s.lid_read(): story = "饭盒上两个日期，留下了一天的空白。"
		var sale: String = peak_sale.get("line",first_trade if first_trade!="" else "三十天，柜台还没收过一笔货款。")
		review = "%s\n%s\n准时交付 %d 笔，失约 %d 笔。\n%s" % [sale,story,kept,broken,need_text(s)]

func opened(s) -> void:
	if opened_day==s.day.day: return
	opened_day=s.day.day
	if s.flow.modern:
		s.neighbours.opened(s)
		preload("res://shop/street_prices.gd").open(s)

func _observed(s) -> Array:
	var recent := history.duplicate()
	if opened_day==s.day.day and settled_day<s.day.day and not s.trade.requested.is_empty():
		recent.append(s.trade.requested.duplicate())
	return recent.slice(-3)

# Present only confirmed quantities. A possible recipe or known vendor is not a shipment.
func _scheduled(s)->Array:
	var incoming:=[]
	for row in s.flow.deliveries:
		incoming.append({"kind":row.kind,"q":50,"date":int(row.eta),"count":1})
	for jobs in s.industry.jobs.values():
		for job in jobs:
			incoming.append({"kind":job.kind,"q":int(job.q),"date":int(job.due),"count":1})
	for field in s.industry.fields:
		for crop in field.get("ready",[]):
			incoming.append({"kind":crop.kind,"q":int(crop.q),"date":s.day.day,"count":1})
	for id in s.facilities.units:
		var plan:Dictionary=s.facilities.forecast(s,id)
		if plan.is_empty() or plan.day==0: continue
		var spec:Dictionary=plan.spec
		for kind in spec.out:
			incoming.append({"kind":kind,"q":spec.quality,"date":plan.day,"count":spec.out[kind]})
	if inbound:
		var goods:Dictionary=FREIGHT.get(inbound.id,inbound.get("cargo",{}))
		for kind in goods:
			incoming.append({"kind":kind,"q":int(inbound.q),"date":int(inbound.arrival),"count":goods[kind]})
	for item in s.inv.list_at("freight"):
		incoming.append({"kind":item.kind,"q":item.q,"date":s.day.day,"count":1})
	incoming.sort_custom(func(a,b):return a.date<b.date if a.date!=b.date else a.q<b.q)
	return incoming

func stock_plan(s,with_arrivals:=false) -> Array:
	var totals := {}
	var recent := _observed(s)
	for batch in recent:
		for k in batch: totals[k] = int(totals.get(k,0))+int(batch[k])
	var rows := []
	for k: String in totals:
		var target := ceili(2.0*totals[k]/recent.size())
		rows.append({"kind":k.get_slice(":",0),"q":int(k.get_slice(":",1)),"target":target,"requests":totals[k]})
	for kind in targets:
		if not totals.has(kind+":1") and targets[kind]>0:
			rows.append({"kind":kind,"q":1,"target":int(targets[kind]),"requests":0})
	rows.sort_custom(func(a,b): return a.q>b.q if a.q!=b.q else a.kind<b.kind)
	# Forecast retail only after allowing for contracts and the kitchen. A forecast
	# never locks a UID or changes what the player may choose to sell.
	var groups:={}
	for row in rows:
		if not groups.has(row.kind): groups[row.kind]=[]
		groups[row.kind].append(row)
		row.arrivals={}
	var stock:={}
	for kind in groups: stock[kind]=[]
	for item in s.inv.owned():
		if stock.has(item.kind) and _unreserved(item):
			stock[item.kind].append({"q":item.q,"count":1,"date":0})
	var due:=_scheduled(s) if with_arrivals else []
	for kind in groups:
		var contracts:=[]
		for order in _orders_for(kind):
			# Soft tags leave items in stock, so subtract the contract exactly once.
			var left:=int(order.qty) if s.flow.modern else int(order.qty)-locked(s,order).size()
			if left>0: contracts.append({"q":order.min_q,"count":left,"date":order.due})
		_allocate(groups[kind],stock[kind],contracts,reserve.get(kind,0),0)
		# Rebalance at each delivery. Lower-grade water can free better bottles
		# for the counter without making the incoming water usable today.
		var date:=0
		for batch in due:
			if batch.kind!=kind: continue
			var day:=maxi(s.day.day,batch.date)
			if date and day!=date: _allocate(groups[kind],stock[kind],contracts,reserve.get(kind,0),date)
			date=day
			stock[kind].append(batch)
		if date: _allocate(groups[kind],stock[kind],contracts,reserve.get(kind,0),date)
	return rows

static func _take_grade(pool:Array,minimum:int,count:int,deadline:=0)->int:
	var taken:=0
	for batch in pool:
		if taken==count: break
		if batch.q<minimum or (deadline and batch.date>deadline): continue
		var n:=mini(batch.count,count-taken)
		taken+=n
		batch.count-=n
	return taken

static func _allocate(rows:Array,stock:Array,contracts:Array,life:int,date:int)->void:
	var pool:=stock.duplicate(true)
	pool.sort_custom(func(a,b):return a.q<b.q if a.q!=b.q else a.date<b.date)
	for contract in contracts:
		_take_grade(pool,contract.q,contract.count,contract.date)
	_take_grade(pool,0,life)
	for row in rows:
		var fill:=_take_grade(pool,row.q,row.target)
		if date==0:
			row.usable=fill
			row.need=row.target-fill
			row.uncovered=row.need
		else:
			var gain:=fill-int(row.target)+int(row.uncovered)
			if gain>0:
				row.arrivals[date]=gain
				row.uncovered-=gain

func _orders_for(kind:String)->Array:
	var sorted:=orders.values().filter(func(o):return o.kind==kind)
	sorted.sort_custom(func(a,b):
		if a.min_q!=b.min_q: return a.min_q>b.min_q
		if a.due!=b.due: return a.due<b.due
		return a.id<b.id)
	return sorted

func gap(s) -> Array:
	return stock_plan(s).filter(func(r):return r.need>0)

func order_short(s,kind: String,omit := []) -> Array:
	var result := []
	if s.flow.modern:
		for order in orders.values():
			for line in Lines.rows(order):
				if line.kind!=kind: continue
				var need:=Lines.target(line)-Lines.stock(s.inv,line,omit)
				if need>0: result.append({"q":line.min_q,"need":need,"due":order.due,"name":order.name,"id":order.id})
		return result
	var eligible := options(s,kind).filter(func(i): return i.id not in omit)
	for o in _orders_for(kind):
		var need := int(o.qty)-locked(s,o).filter(func(i):return i.id not in omit).size()
		for item in eligible.duplicate():
			if not need: break
			if item.q<o.min_q: continue
			eligible.erase(item)
			need-=1
		if need: result.append({"q":o.min_q,"need":need,"due":o.due,"name":o.name,"id":o.id})
	return result

func risks(s,items: Array,with_terms:=false) -> Array:
	var changes := []
	if items.is_empty() or orders.is_empty(): return changes
	var omitted:={}
	for i in items:
		if not omitted.has(i.kind): omitted[i.kind]=[]
		omitted[i.kind].append(i.id)
	var checked:={}
	for o in orders.values():
		var kind:String=o.kind
		if checked.has(kind) or not omitted.has(kind): continue
		checked[kind]=true
		var before := {}
		for row in order_short(s,kind): before[row.id]=row.need
		for row in order_short(s,kind,omitted[kind]):
			var prev := int(before.get(row.id,0))
			if row.need<=prev: continue
			var risk:={"name":row.name,"due":row.due,"before":prev,"after":row.need}
			if with_terms:
				risk.kind=kind
				risk.deposit=orders[row.id].deposit
			changes.append(risk)
	changes.sort_custom(func(a,b): return a.due<b.due)
	return changes

func supply(s,kind: String,q: int) -> Dictionary:
	var a = s.industry
	var out := {"source":SOURCES.get(kind,"推销员"),"ready":0,"incoming":0}
	if s.flow.modern and kind=="spirits":
		out.source="云庭会所酒柜"
		return out
	if s.skills.RECIPES.has(kind):
		out.source="二楼工作台"
		if s.skills.preview(s,kind,true).get("quality",0)>=q:
			out.ready=s.day.day+int(s.day.hour>=18)
	if not a.RECIPES.has(kind): return out
	var recipe: Dictionary = a.RECIPES[kind]
	var bench: String = recipe.bench
	out.source=a.STATIONS[bench]+" · "+SOURCES.get(recipe.source,"推销员")
	for item in a.jobs.get(bench,[]):
		if item.kind==kind and item.q>=q:
			out.incoming+=1
			out.ready=maxi(s.day.day,int(item.due))
	if out.ready or not a.level(s,bench): return out
	if not options(s,recipe.source,q).is_empty():
		var first: int = s.day.day+int(s.day.hour>=18 or a.used.get(bench)==s.day.day)
		if a.jobs.has(bench): first=maxi(first,int(a.jobs[bench][0].due))
		if bench=="customs": first=maxi(first,8)
		out.ready=first+int(recipe.nights)
	return out

func arrival_warning(s,o: Dictionary) -> String:
	if inbound.is_empty() or options(s,o.kind,o.min_q).size()>=o.qty: return ""
	var cargo: Dictionary=FREIGHT.get(inbound.id,inbound.get("cargo",{}))
	var first:=int(inbound.arrival)
	if not cargo.has(o.kind):
		if s.industry.RECIPES.has(o.kind):
			var job: Dictionary=s.industry.RECIPES[o.kind]
			if not cargo.has(job.source): return ""
			first+=1+int(job.nights)
		elif s.skills.RECIPES.has(o.kind):
			var parts: Dictionary=s.skills.inputs(o.kind)
			if not parts.keys().any(func(kind): return cargo.has(kind)): return ""
			first+=1
		else: return ""
	if first>o.due:
		if inbound.arrival>o.due: return "南堤的船晚 %d 天才到，等不了这批货。" % (inbound.arrival-o.due)
		return "%s夜里取料，最快%s才能做好。"%[Relative.when(inbound.arrival,s.day.day),Relative.when(first,s.day.day)]
	return ""

func need_text(s) -> String:
	if s.flow.modern:
		return "有 %d 笔进行中的订单"%orders.size() if orders else "没有进行中的订单"
	if not s.inv.count_kind("water"):
		if s.day.hour>=18: return "今晚缺水，原水来不及加工"
		if s.industry.busy(s,"waterworks")=="" and s.inv.count_kind("raw"): return "今晚缺水　·　供水台可加工原水"
		return "今晚缺水　·　低潮货箱或南堤补给船"
	if not s.inv.count_kind("meal"): return "今晚缺餐　·　公寓冰箱或轮渡冷藏室"
	for o in orders.values():
		if locked(s,o).size()<o.qty: return "%s交%s　还缺 %d 份"%[Relative.when(o.due,s.day.day),s.inv.info(o.kind).name,o.qty-locked(s,o).size()]
	var rows := gap(s)
	if rows.is_empty(): return "餐水还够 %d 天" % s.day.days_left(s.inv)
	var first: Dictionary = rows[0]
	var minimum: String="　至少 %d 分" % first.q if first.q>1 else ""
	return "备货　%s × %d%s" % [s.inv.info(first.kind).name,first.need,minimum]

func offer(s, tao := false) -> Dictionary:
	if s.flow.modern:
		if not Growth.allows(s,"orders"): return {}
		if not tao and ((s.flow.rank<2) or s.trade.queue.any(func(g):return g.id=="first")): return {}
	var proposal:=_offer(s,tao)
	if s.flow.modern and proposal and proposal.id.begins_with("dock-"):
		# 码头的散单要有货源。酒和手工艺品得先实际经手，或已装好生产设备。
		if not _sourced(s,proposal.kind): return {}
	return schedule(proposal) if s.flow.modern else proposal

func _sourced(s,kind:String) -> bool:
	if s.inv.count_kind(kind)>0 or best.has(kind): return true
	if s.flow.rank>=2 and preload("res://shop/supplies.gd").STOCK.has(kind): return true
	if kind=="craft":
		return s.facilities.units.values().any(func(u):return u.plan=="press" and u.level>=0 and not u.has("eta") and u.get("tier",1)>=3)
	return Growth.installed(s,{"wine":["vat"],"medicine":["still"]}.get(kind,[]))

# Never accept an eleventh appointment. Reserve known mandatory visits too.
func schedule(proposal:Dictionary) -> Dictionary:
	if proposal.is_empty(): return {}
	var date:=int(proposal.due)
	while true:
		var required:=int(date in [2,4,6])
		for order in orders.values(): required+=int(order.due==date)
		if required<10: break
		date+=1
	proposal.due=date
	return proposal

func worker_offer(s) -> Dictionary:
	if not s.flow.modern or not s.trade.serving or s.trade.current().get("id")!="dockworker": return {}
	var guest:Dictionary=s.trade.current()
	if (not guest.get("returning_worker",false) or not guest.get("heard",false) or not s.trade.memories.has("dockworker")): return {}
	if s.flow.rank<2 and Growth.sale_days(s)<2: return {}
	if not s.trade.worker_heard or orders.has("worker") or flags.has("signed:worker"): return {}
	var meal:={"id":"worker","name":"港口工人","kind":"meal","min_q":1,
		"qty":1,"total":5,"deposit":0,"due":s.day.day+1}
	if Lines.stock(s.inv,meal)<1: return {}
	return schedule(meal)

func _offer(s, tao:bool) -> Dictionary:
	var d = s.day
	if not tao and s.flow.modern:
		if d.day>=25: return _neighbour_request(s)
		if d.day in [18,19] and Growth.allows(s,"clinic") and not flags.has("signed:clinic") and not orders.has("clinic"):
			return {"id":"clinic","name":"旧城区诊所","kind":"distilled","qty":8,"min_q":90,
				"total":2400,"deposit":0,"due":20,"lines":[{"kind":"distilled","qty":8,"min_q":90},{"kind":"sealed_container","qty":6,"min_q":1}]}
		if d.day in [22,23] and s.flow.rank>=3 and not flags.has("signed:lab") and not orders.has("lab"):
			return {"id":"lab","name":"企业实验室","kind":"water","qty":1,"ml":5000,
				"min_q":85,"total":2800,"deposit":500,"due":24}
	if not tao and s.flow.modern and d.day in [15,16] and not flags.has("signed:coffee") and not orders.has("coffee"):
		return {"id":"coffee","kind":"coffee","qty":3,"min_q":1,"name":"早班领班","deposit":100,"total":360,"due":17}
	if not tao and s.flow.modern and d.day in [14,15,16,17] and not flags.has("signed:repair") and not orders.has("repair"):
		return {"id":"repair","kind":"industrial_part","qty":5,"min_q":1,"name":"港口维修工",
			"total":1200,"deposit":300,"due":18,"lines":[{"kind":"industrial_part","qty":5,"min_q":1},{"kind":"insulation","qty":2,"min_q":1}]}
	var id := "tao" if tao else "dock-%d" % floori((d.day-1)/3.0)
	if flags.has("signed:"+id) or orders.has(id): return {}
	if tao:
		if not s.trade.serving or s.trade.current().get("id")!="tao": return {}
		if s.flow.modern:
			if not s.trade._tao_bought or not s.trade.current().get("heard",false): return {}
			if Lines.stock(s.inv,{"kind":"water","qty":1,"min_q":80})<1: return {}
		elif d.day<15: return {}
	var stage := floori((d.day-1)/3.0)
	var kind: String = "water" if tao else ["cloth","wood","beer","medicine","wine","craft"][stage%6]
	var q := 80 if tao else (40 if stage%6>=2 else 1)
	var qty := 1 if tao or q>=40 else 2
	var base_price: int = 44 if tao else roundi(s.inv.info(kind).price*qty*(1.45 if q>=40 else 1.2))
	var total := roundi(base_price*(1.1 if not s.flow.modern and d.rep>=70 else 1.0))
	# 码头公开收购按整批报价。新铺即使单独叫一趟车也有赚头，合并进货更划算。
	if s.flow.modern and not tao and Supplies.STOCK.has(kind):
		total=maxi(total,int(Supplies.STOCK[kind])*qty+Supplies.FREIGHT+12)
	return {"id":id,"kind":kind,"min_q":q,"qty":qty,"due":d.day+2,"name":"陶叔" if tao else "码头","total":total,
		"deposit":roundi(total*0.2) if s.flow.modern or d.rep>=30 else 0}

# Three-day notices. Each customer has a second need and a different
# response when their previous delivery fell through. The signed contract
# freezes every line, including freshness and water evidence.
const NOTICES:=[
	["baker","渡口面包房","店里要烤一批果馅面包，取货那天才开炉。","果子齐了，我得回去生火。",["apple",4,1],["milk",2,1],["grape",3,1]],
	["clerk","雨巷邮局","新邮路走外堤。信和人都怕湿。","能赶上出发。今晚的信不会湿了。",["raincoat",2,40],["oilskin",2,1],["boots",2,40]],
	["porter","港口装卸班","夜班进了新人，缺些随身工具。","这班总算不用摸黑干活了。",["flashlight",3,40],["cell",3,1],["gloves",3,1]],
	["keeper","临街旅店","房客赶早船，替我备点路上吃的。","船还没开，我去码头送给他们。",["bread",3,1],["juice",3,1],["milk",3,1]],
	["engineer","旧港广播室","机房里一股焦味，得换线。","我回去试机，晚上听听报时吧。",["wire",4,1],["coil",2,40],["industrial_part",1,40]],
	["bar","码头酒吧","夜班要来包桌，替我留点下酒菜。","正好，后厨还没关火。",["beef",3,1],["beer",3,40],["wine",2,40]],
	["tailor","公寓裁缝铺","船上退下来的帆布，我想裁几只包。","这根线够用到下趟船了。",["cord",3,1],["cloth",4,40],["oilskin",3,40]],
	["office","企业采购部","样品柜里得备齐检测用品。","明早就送去验收。",["tester",2,1],["test_cell",3,1],["tester_pro",1,1]],
	["baker","渡口面包房","后厨的水桶空了。水质得有凭据。","这批水能用。今早的面发得起来。",["water",2000,60],["sealed_container",2,1],["filter",2,1]],
	["porter","港口装卸班","大伙儿得在堤上熬夜，带点干粮。","我把吃的放值班室里，换班就能拿。",["cracker",4,1],["soda",4,1],["nutrition",3,1]],
	["keeper","临街旅店","楼上浴室漏水了，想趁客人出门修好。","我先回去把总闸关了。",["pipe",3,40],["seal",2,1],["industrial_part",1,40]],
	["clerk","雨巷邮局","给远洋轮备午饭，得能开袋就吃。","这一趟正好赶上。",["meal",3,1],["apple",3,1],["paste",3,1]]
]
const RARE:=[
	["collector","收藏家","留个海上的念想，能摆在书房里。","窗边给它们腾好地方了。",["glass_ship",1,80],["compass",1,60],["musicbox",1,60]],
	["engineer","退休工程师","旧港那段报时，我想再听清楚一回。","听见那三声报时了，替我开窗。",["receiver",1,80],["coil",2,60],["cell",4,60]]
]

# The ordinary notice stays available to a shop without a workshop.
# Special orders use the same street slot, pickup, evidence and refund rules.
# Values are agreed lot prices, independent of the player's cash or inventory.
const WORKSHOP_JOBS:={
	1:["stove","邮船开得早。留两份热汤，另带干粮上船。","汤还热着，正好赶上开船。",["soup",2,55],["cracker",2,1],["paste",2,1],320],
	2:["mill","夜里下雾，栈桥上想挂只风铃辨方向。","这下远处也听得见栈桥的风了。",["chime",1,55],["cord",2,1],["oilskin",1,1],340],
	4:["bench","报时器的灯座烧坏了，得连电路一起换。","我这就回去接线试机。",["electronic",1,55],["bulb",2,1],["wire",3,1],490],
	5:["stove","夜班散场时，给留下的伙计备几碗汤。","我得趁热端过去。",["soup",2,55],["beer",2,40],["soda",2,1],370],
	7:["distiller","化验室要洗样，蒸馏水要整瓶验过。","封样的人已经到了。",["distilled",4,90],["sealed_container",2,1],["test_cell",2,1],1050],
	10:["bench","旅店要修床头灯，灯座和备件都带上。","这下夜里上楼不用摸黑了。",["lamp",1,55],["bulb",2,1],["wire",2,1],580],
	11:["mill","水手托邮局捎一只木船给家里。","小船能赶上今晚的邮袋。",["sailboat",1,55],["cloth",2,1],["cord",2,1],390]
}

func _neighbour_request(s) -> Dictionary:
	var period:=floori((s.day.day-25)/3.)
	var id:="street-%d"%period
	if flags.has("signed:"+id) or orders.has(id): return {}
	var round_no:=floori(period/float(NOTICES.size()))
	var index:=period%NOTICES.size()
	var row:Array=NOTICES[index]
	var rare:bool=s.flow.rank>=6 and index in [3,9]
	if rare:
		var work:String="mill" if index==3 else "bench"
		rare=best.has(RARE[int(index==9)][4][0]) or s.facilities.units.values().any(func(u):return u.level>=0 and not u.has("eta") and u.plan==work and u.tier>=3)
	var job:Array=WORKSHOP_JOBS.get(index,[])
	var custom:=false
	if rare:
		row=RARE[int(index==9)]
	elif s.flow.rank>=2 and job:
		for unit in s.facilities.units.values():
			if unit.level>=0 and not unit.has("eta") and (unit.plan==job[0] or (job[0]=="distiller" and unit.plan=="purifier")):
				row=[row[0],row[1],job[1],job[2],job[3],job[4],job[5]]
				custom=true
				break
	var previous:String=flags.get("last_notice:"+row[0],"")
	var second:int=6 if (round_no%2==1)!=(previous=="broken") else 5
	var lines:=[]
	var total:=0
	for spec in [row[4],row[second]]:
		var line:={"kind":spec[0],"qty":spec[1],"min_q":spec[2]}
		if line.kind=="water":
			line.ml=spec[1]+500*(round_no%3)
			line.qty=1
			total+=roundi(40.*line.ml/500.*1.25)
		else:
			if not custom: line.qty+=round_no%3
			if line.kind in ["apple","milk","bread","grape","juice","soup"]: line.fresh=true
			total+=roundi(s.inv.info(line.kind).price*line.qty*s.trade._rate(line.min_q)*1.25)
		lines.append(line)
	if rare:
		# Quoted per finished commission, not the resale value of loose parts.
		total=(920 if index==3 else 810)*int(lines[0].qty)
	elif custom:
		total=job[6]
	var prompt:String=row[2]
	if previous=="broken": prompt="上回扑了空，这次不付定金。"
	elif previous=="kept" and not custom: prompt="上回准时，这次也托给你了。"
	var order:Dictionary=lines[0].duplicate()
	order.erase("ml")
	order.merge({"id":id,"contact":row[0],"name":row[1],"request":prompt,"thanks":row[3],
		"pickup_line":"来取%s和%s。"%[s.inv.info(lines[0].kind).name,s.inv.info(lines[1].kind).name],
		"lines":lines,"total":total,"deposit":0 if previous=="broken" else roundi(total*.2),"due":s.day.day+3})
	return order

func introduce(s,buyer: String,source: String) -> void:
	if buyer not in PARTNERS or partners.has(buyer): return
	partners[buyer]={"source":source,"count":0,"misses":0,"next":s.day.day+1}
	s.day.record("%s留下了收货地址。"%PARTNERS[buyer].name)

func _partner_id(key: String,row: Dictionary) -> String:
	return "supply-%s-%d" % [key,row.next]

func partner_offer(s,key: String) -> Dictionary:
	if s.flow.modern and (not Growth.allows(s,"orders") or s.trade.queue.any(func(g):return g.id=="first")): return {}
	var proposal:=_partner_offer(s,key)
	if s.flow.modern and proposal and s.flow.rank<3 and not _sourced(s,proposal.kind):
		# 前两批已交，酒吧会在报价里告诉老雷去哪里找烈酒。
		if key!="bar" or proposal.kind!="spirits": return {}
	return schedule(proposal) if s.flow.modern else proposal

func _partner_offer(s,key:String) -> Dictionary:
	if not partners.has(key) or s.bench.trust.get(key,0)<0: return {}
	var row: Dictionary=partners[key]
	var id:=_partner_id(key,row)
	if s.day.day<row.next or orders.has(id): return {}
	var profile: Dictionary=PARTNERS[key]
	var goods: Array=profile.cycle[row.count%profile.cycle.size()]
	var total := roundi(s.inv.info(goods[0]).price*goods[1]*s.trade._rate(goods[2])*(1.15 if row.count<2 else 1.25))
	var order:={"id":id,"kind":goods[0],"qty":goods[1],"min_q":goods[2],"buyer":key,
		"due":s.day.day+3,"name":profile.name,"total":total,"deposit":roundi(total*0.2) if row.misses==0 else 0}
	if s.flow.modern:
		order.contact=key
		if row.misses>0: order.request="上回没拿到货。这趟收齐了再付钱。"
		elif row.count>0: order.request="上一批已经用上了，这次再帮我备些货。"
		else: order.request="上回是为%s留的地址。"%row.source+profile.line
		if row.count>=3:
			var extra:Array=profile.cycle[(row.count+1+floori(row.count/3.)%2)%profile.cycle.size()]
			var extra_qty:=1+floori(row.count/3.)%3
			order.lines=[{"kind":goods[0],"qty":goods[1],"min_q":goods[2]},
				{"kind":extra[0],"qty":extra_qty,"min_q":extra[2]}]
			order.total+=roundi(s.inv.info(extra[0]).price*extra_qty*s.trade._rate(extra[2])*1.25)
			if row.misses==0: order.deposit=roundi(order.total*.2)
	return order

func partner_count(s) -> int:
	var count:=0
	for key in partners:
		if not partner_offer(s,key).is_empty(): count+=1
	return count

# 先看到报价才知道酒吧收哪种酒。只按亲手动过的酒柜、已带回的整瓶和下次固定补货算，
# 不读取未开的柜子，也不把可能多出来的那瓶当作承诺。白天取货，交货日当晚已太迟。
func spirits_terms(s,order:Dictionary)->Dictionary:
	if not s.flow.modern or order.get("buyer","")!="bar": return {}
	for line in Lines.rows(order):
		if line.kind!="spirits": continue
		var missing:int=Lines.target(line)-Lines.stock(s.inv,line)
		if missing<=0: return {}
		var cycle:Dictionary=s.inv.field.cycles.get("vault",{})
		var signed:=orders.has(order.id)
		if cycle.is_empty():
			return {"wait":true,"note":"酒吧收云庭会所的烈酒，去一楼酒柜找整瓶。"}
		if order.due<=s.day.day:
			return {"wait":true,"note":"今天取货，夜里再去会所就迟了。"}
		var due:int=cycle.due
		if cycle.round>0 and due-s.inv.field.DAYS==s.day.day and s.day.raid=="fresh":
			return {"wait":missing>1,"note":"云庭会所酒柜今天补货，今晚去一楼找整瓶烈酒。"}
		if not signed and missing==1 and due==order.due:
			return {"wait":true,"note":"会所酒柜要到取货当天才补酒。明天再谈交期。"}
		if due>=order.due:
			return {"wait":true,"note":"会所下次补酒赶不上取货。"+("还得找整瓶现货。" if signed else "等备齐再接。")}
		var eta:=Relative.when(due,s.day.day)
		if missing>1:
			return {"wait":true,"note":"会所酒柜预计 %s补一瓶，%s。"%[eta,"还得另找现货" if signed else "先多备些再接"]}
		return {"wait":false,"note":"云庭会所酒柜预计 %s补一瓶，得亲自带回来。"%eta}
	return {}

func tagged(item:Dictionary,id:String) -> bool:
	return Lines.has_tag(item,id)

func can_tag(s,o:Dictionary,item:Dictionary) -> bool:
	return orders.has(o.id) and Lines.tag_matches(s.inv,o,item)

func toggle_tag(s,order_id:String,uid:String) -> String:
	if not orders.has(order_id) or not s.inv.items.has(uid): return "单子或货找不到了，没能留下这件。"
	var item:Dictionary=s.inv.items[uid]
	var marked:=tagged(item,order_id)
	if not marked and not can_tag(s,orders[order_id],item): return "客人要的不是这种货。"
	var reason:String=s.inv.separate_mark([uid])
	if reason!="": return reason
	if marked:
		Lines.clear_tag(item,order_id)
		return ""
	if not item.has("order_tags"): item.order_tags=[]
	item.order_tags.append(order_id)
	return ""

func locked(s,o: Dictionary) -> Array:
	if s.flow.modern: return s.inv.owned().filter(func(i):return tagged(i,o.id))
	return s.inv.owned().filter(func(i):return i.get("order","")==o.id)

func _unreserved(i: Dictionary) -> bool:
	return i.get("order","")=="" and not i.has("device") and not i.has("part") and i.home==""

func options(s,kind: String,minimum := 1) -> Array:
	var stock: Array = s.inv.owned().filter(func(i):return i.kind==kind and i.q>=minimum and _unreserved(i))
	# A hold is a preference, not a ban on fulfilling a contract.
	var retained:={}
	for item in stock:
		if item.get("personal",false) or s.trade.held_for(item.id)!="": retained[item.id]=true
	stock.sort_custom(func(a,b):
		if retained.has(a.id)!=retained.has(b.id): return not retained.has(a.id)
		return a.q<b.q if a.q!=b.q else a.id<b.id)
	return stock

func _pickup_items(s,o:Dictionary) -> Array:
	var units:=locked(s,o)
	var need:=int(o.qty)-units.size()
	if need>0:
		var spare:=options(s,o.kind,o.min_q)
		if spare.size()<need: return []
		units.append_array(spare.slice(0,need))
	return units

func pickup_ready(s,o:Dictionary) -> bool:
	if o.is_empty(): return false
	if s.flow.modern:
		return Lines.rows(o).all(func(line):return Lines.stock(s.inv,line)>=Lines.target(line))
	return _pickup_items(s,o).size()==o.qty

func pickup_notice(s,o:Dictionary) -> String:
	if s.flow.modern or o.is_empty() or not orders.has(o.id): return ""
	var people:={}
	var held:=0
	var personal:=0
	for item in _pickup_items(s,o):
		var guest:String=s.trade.held_for(item.id)
		if guest!="":
			people[guest]=true
			held+=1
		elif item.get("personal",false): personal+=1
	var notes:=PackedStringArray()
	if held:
		notes.append("给%s留的 %d 件"%[people.keys()[0],held] if people.size()==1 else "熟客留货 %d 件"%held)
	if personal: notes.append("自留 %d 件"%personal)
	return "含"+"、".join(notes) if notes.size() else ""

func _complete(s,o: Dictionary,success: bool,submitted:=[]) -> void:
	var d = s.day
	if success and s.flow.modern: Growth.sold(s)
	var basis := 0
	var units:Array=submitted if s.flow.modern else locked(s,o)
	if s.flow.modern:
		for item in s.inv.items.values(): Lines.clear_tag(item,o.id)
	for i in units:
		if success:
			basis+=int(i.get("cost",0))
			_trace(i,o.name,d.day)
			s.inv.remove(i.id)
		else: s.inv.items[i.id].erase("order")
	if success:
		s.trade.prune(s.inv)
		d.post(int(o.total-o.deposit),"尾款",o.name,o.kind,units.size(),basis,int(o.total))
		kept+=1
		if not s.flow.modern: d.record("%s收货，尾款 +%d G" % [o.name,o.total-o.deposit])
	else:
		broken+=1
		debt+=int(o.deposit)
		if s.flow.modern and o.deposit>0: refunds[o.id]=int(o.deposit)
		d.record("%s失约 · 应退 %d G" % [o.name,o.deposit])
	if not s.flow.modern: d.rep=clampi(d.rep+(3 if success else -6),0,100)
	else: flags["result:"+o.id]="kept" if success else "broken"
	if o.id.begins_with("street-") and o.has("contact"):
		flags["last_notice:"+o.contact]="kept" if success else "broken"
	orders.erase(o.id)
	if o.id=="tao": flags.promise = "kept" if success else "broken"
	if o.has("buyer"):
		var buyer: Dictionary=partners[o.buyer]
		if success: buyer.count+=1
		buyer.misses=0 if success else buyer.misses+1
		buyer.next=d.day+2+mini(7,3*buyer.misses)
		if not success: d.record("%s暂停进货，等对方再来联系。"%o.name)

# The only successful modern handoff requires an explicit, still-valid draft.
func submit(s,id:String,selection:Dictionary,decline:=false) -> String:
	var g:Dictionary=s.trade.current()
	if not s.flow.modern or s.away() or s.day.shop!="open" or not s.trade.serving or g.get("pickup")!=id:
		return "取货人已离开。"
	var o:Dictionary=orders.get(id,{})
	if o.is_empty() or o.due!=s.day.day or o.total-o.deposit!=g.budget or o.kind!=g.kind:
		return "交货单和客人说的对不上，先别交货。"
	var result:=Lines.check(s.inv,o,selection)
	if not decline and result.error!="": return result.error
	_finish_order(s,o,not decline,[] if decline else result.items)
	if not decline: s.trade.received+=int(g.budget)
	s.changed()
	s.trade.queue[0].resolved=true
	return s.trade.dismiss(s.day)

func _finish_order(s,o:Dictionary,success:bool,submitted:Array) -> void:
	_complete(s,o,success,submitted)
	s.trade.order_result(o,success,s.day.day)
	if o.id=="milo": s.pickup.coffee="kept" if success else "broken"
	s.day.record("%s「%s」"%[o.name,s.trade.Dialogue.response(o,success)])
	if o.id=="worker" and success: s.trade.worker_helped(s.day)
	if o.id=="coffee":
		flags.coffee_result="kept" if success else "broken"
	if not success and o.deposit>0:
		var refund:=mini(int(o.deposit),s.day.cash)
		s.day.post(-refund,"退款",o.name)
		debt-=refund
		refunds[o.id]-=refund
		if refunds[o.id]==0: refunds.erase(o.id)
		else: s.day.record("%s的定金还有 %d G 待退。"%[o.name,refunds[o.id]])

func resolve_due(s,o:Dictionary) -> bool:
	if s.flow.modern:
		# 未当面交货的订单只结算违约，不扣库存。
		if not o.is_empty() and orders.has(o.id) and s.day.shop=="closed" and orders[o.id].due<=s.day.day:
			_finish_order(s,orders[o.id],false,[])
		return false
	if o.is_empty() or not orders.has(o.id) or o.due>s.day.day: return false
	var units:=_pickup_items(s,o)
	var ok:bool=units.size()==o.qty
	if ok:
		for item in units: s.inv.items[item.id].order=o.id
	_complete(s,o,ok)
	if o.id=="coffee":
		flags.coffee_result="kept" if ok else "broken"
		s.day.record("早班领班接过三袋咖啡。「赶上了，这下大伙能喝口热的。」" if ok else "取货人收起收据。「下次别拿我的早班开玩笑。」")
	if not ok:
		var due:=mini(debt,s.day.cash)
		s.day.post(-due,"退款",o.name)
		debt-=due
		if debt>0: s.day.record("定金待退 %d G。"%debt)
	return ok

func _pay(s) -> void:
	var refund := mini(debt,s.day.cash)
	s.day.post(-refund,"退款","定金")
	debt-=refund
	var rest:=refund
	for id in refunds.keys():
		if rest==0: break
		var n:=mini(refunds[id],rest)
		refunds[id]-=n
		rest-=n
		if refunds[id]==0: refunds.erase(id)
	if s.flow.modern: return
	var paid := mini(rent,s.day.cash)
	s.day.post(-paid,"付租","铺租")
	rent-=paid
	if rent==0: overdue=0
	if not s.flow.modern and (refund or paid): s.day.record("退定金 %d G · 付租 %d G" % [refund,paid])

func settle(s) -> void:
	if settled_day==s.day.day: return
	history=_observed(s)
	settled_day=s.day.day
	for o in orders.values():
		if o.due<=s.day.day:
			if s.flow.modern: resolve_due(s,o)
			else: _complete(s,o,locked(s,o).size()==o.qty)
	if s.flow.modern:
		_pay(s)
		last_cash=s.day.cash-day_start
		return
	if s.day.day%5==0: rent+=50
	_pay(s)
	if rent>0:
		overdue+=1
		s.day.record("欠租 %d G · %s" % [rent,"转临时摊位" if overdue>=2 else "宽限一晚"])
	last_cash = s.day.cash-day_start
	if not s.flow.modern: _close(s)

func _trace(i: Dictionary,buyer: String,date: int) -> void:
	if i.kind in ["ledger","clue","brass","old_map","lab_record"]: holders[i.kind]=buyer
	if not best.has(i.kind) or best[i.kind].q<i.q:
		best[i.kind]={"q":i.q,"source":i.origin,"buyer":buyer,"day":date,"material":str(i.get("material",""))}

func sold(s,items: Array,guest: Dictionary,price: int,delegated: bool) -> void:
	day_sales+=1
	if s.flow.modern: Growth.sold(s)
	if s.flow.modern and guest.get("id","")!="sample": s.flow.counter_book.sold(s,guest,items)
	if guest.get("id","")!="sample": preload("res://shop/street_prices.gd").sold(s,items)
	if s.flow.modern and items.any(func(i):return preload("res://pack/consumables.gd").FOOD.has(i.kind)):
		if not s.body.has_food(s.inv): flags.sold_last_food=s.day.day
		if items.any(func(i):return i.kind=="beef") and not s.inv.owned().any(func(i):return i.kind=="beef"):
			flags.sold_last_can=s.day.day
	s.harbor.lines.sold(s,guest,items)
	var supplied:=0
	var matches:=[]
	for i in items:
		_trace(i,guest.name,s.day.day)
		s.neighbours.casebook.sold(s,i,guest.name)
		if i.id==s.neighbours.theatre.uid:
			s.neighbours.theatre.buyer=guest.name
			s.neighbours.theatre.background=false
		if i.kind==guest.kind: supplied+=1
		if i.kind in PARTNERS.get(guest.id,{}).get("goods",[]): matches.append(i.kind)
	if not matches.is_empty() and not guest.has("intro_job") and not guest.has("neighbour"):
		matches.sort()
		introduce(s,guest.id,s.inv.info(matches[0]).name)
	if not s.flow.modern and supplied<int(guest.get("qty",1)) and not guest.has("purpose"):
		_miss(s,guest,0,items[0].kind)
		if not guest.story and options(s,guest.kind,int(guest.get("min_q",1))).size()<int(guest.get("qty",1)):
			s.industry.shortage(s,guest)
	if not s.flow.modern and first_trade=="":
		first_trade = "第 %d 天，%s用 %d G买走了%s。" % [s.day.day,guest.name,price,s.inv.info(items[0].kind).name]
	if not s.flow.modern and not guest.story: s.industry.record_sale(s,delegated)
	s.display.prune(s)

func family_visit(s,action:String) -> String:
	if action=="message":
		if not s.harbor.driver_found or flags.get("sent",false): return "还没找到老梁，或已带过口信"
		flags.sent=true
		s.day.record("给食堂送了老梁的平安信。")
	elif action=="supper":
		if not s.harbor.registered or not flags.get("sent",false) or flags.get("reunion",false) or s.day.hour<18: return "再等等晚饭。"
		flags.reunion=true
		s.day.record("小满把车停好，老梁又摆了一双筷子。")
		if s.neighbours.father_ready(s): s.day.record(s.neighbours.family_news(s))
	else: return "食堂没有这件事。"
	return ""

func execute(s,action: String) -> String:
	if s.away(): return "回到柜台再接单。"
	if s.flow.report: return "先看完今天的打烊单。"
	if s.day.pressure>=5 or not s.ending.is_empty(): return "店里已经忙不过来了。"
	var op := action.get_slice(":",0)
	var id := action.get_slice(":",1)
	var d = s.day
	var o: Dictionary = orders.get(id,{})
	if s.flow.modern and op in ["delegate","keep","target"]: return "这笔生意得在柜台当面谈。"
	match op:
		"accept":
			if not s.flow.modern and orders.size()>=3: return "交货箱只能同时处理三笔委托"
			if not s.flow.modern and d.pressure>=4: return "压力过高，暂缓接单"
			var proposal := worker_offer(s) if id=="worker" else offer(s,id=="tao")
			if id.begins_with("supply-"): proposal=partner_offer(s,id.get_slice("-",1))
			if proposal.is_empty() or proposal.id!=id: return "这份委托已处理"
			var terms:=spirits_terms(s,proposal)
			if terms.get("wait",false): return terms.note
			if not proposal.has("buyer"): flags["signed:"+id]=true
			orders[id]=proposal
			if proposal.deposit>0: d.post(int(proposal.deposit),"定金",proposal.name,proposal.kind)
			if not s.flow.modern: d.record("接下%s的委托 · 定金 +%d G" % [proposal.name,proposal.deposit])
		"lock","free","deliver":
			if o.is_empty() or d.day>o.due: return "已过交期"
			var stock := locked(s,o)
			if s.flow.modern:
				if op=="deliver": return "到期时由顾客来取。"
				if op=="free":
					if stock.is_empty(): return "没有标记。"
					return toggle_tag(s,id,stock.back().id)
				for candidate in s.inv.owned():
					if can_tag(s,o,candidate) and not tagged(candidate,id): return toggle_tag(s,id,candidate.id)
				return "没有可标记的货。"
			if op=="deliver":
				if stock.size()!=o.qty: return "这单货还没凑齐"
				if s.flow.modern: return "到期时由顾客来取。"
				_complete(s,o,true)
			elif op=="free":
				if stock.is_empty(): return "没有预留物"
				s.inv.items[stock.back().id].erase("order")
			else:
				var valid := options(s,o.kind,o.min_q)
				if valid.is_empty() or stock.size()>=o.qty: return "缺合格现货或已备齐"
				s.inv.items[valid[0].id].order=id
		"relieve":
			var event := campaign(d.day)
			if event.is_empty() or event.kind!=id or id=="water": return "这批已经收齐了"
			var stock := options(s,id)
			if stock.is_empty(): return "手边没这批货"
			s.inv.remove(stock[0].id)
			event_filled[str(event.start)] = event.filled+1
			d.record("%s · %s %d / 2" % [event.name,s.inv.info(id).name,event.filled+1])
		"donate":
			if d.day not in [16,17] or given>=2: return "食堂已经收齐，或已过收货日"
			var stock := options(s,"water")
			if stock.is_empty(): return "手边没有能喝的水"
			s.inv.remove(stock[0].id)
			given+=1
			flags.canteen=true
			d.record("小满带走一瓶水 · 食堂 %d / 2" % given)
		"pass":
			if id not in ["clue","ledger"] or options(s,id).is_empty(): return "原件不在手里"
			holders[id]="阿岑"
			flags.handoff=true
			flags.canteen=true
			s.inv.remove(options(s,id)[0].id)
			d.record("把%s原件交给阿岑" % s.inv.info(id).name)
		"message","supper":
			var issue:=family_visit(s,op)
			if issue!="": return issue
		"shelf","front":
			var cost := 40 if op=="shelf" else 60
			if d.hour>=18 or d.shop=="open" or d.cash<cost: return "请在白天备足现金"
			if op=="shelf":
				if s.inv.shelves>=6: return "已经有六架了"
				s.inv.shelves+=1
			else:
				if facade: return "门面已经修好"
				facade=true
			d.post(-cost,"扩建","货架" if op=="shelf" else "门面")
			d.advance_hour()
			d.record("扩建花了 %d G，明早再看生意。" % cost)
		"pay": _pay(s)
		"freight": return _prepay(s,id,int(action.get_slice(":",2)))
		"charter": return _prepay(s,"charter",int(id),action.get_slice(":",2))
		"delegate": authorised=not authorised
		"keep":
			if not reserve.has(id): return "请选择餐或水"
			reserve[id]=clampi(int(reserve[id])+int(action.get_slice(":",2)),0,14)
		"target":
			if s.inv.info(id).is_empty(): return "货单上没这样东西。"
			targets[id]=clampi(int(targets.get(id,0))+int(action.get_slice(":",2)),0,99)
		_: return "这笔生意已经过了时候。"
	return ""


func waybill(s,id: String) -> Dictionary:
	if id not in FREIGHT: return {}
	var arrival := int(s.day.day)-int(s.day.day)%3+3
	var rng := RandomNumberGenerator.new()
	rng.seed=hash("freight:%d:%d:%s" % [s.draw_seed,arrival,id])
	var grade := 35 if id=="lumber" else rng.randi_range(40,94)
	var prices := {}
	var total := 0
	for kind in FREIGHT[id]:
		prices[kind]=s.trade.purchase_price(kind,grade)
		total+=int(prices[kind])*int(FREIGHT[id][kind])
	return {"id":id,"arrival":arrival,"q":grade,"prices":prices,"total":total}

func _prepay(s,id: String,date: int,code:="") -> String:
	if s.flow.modern and (s.coast.landing!="" or not preload("res://shop/supplies.gd").local_open(s) or not preload("res://shop/terminal.gd").known(s,"05")): return "还没和南堤谈妥。"
	if s.day.day<3: return "首船靠港后可订货"
	if s.day.shop=="open" or s.day.hour>=18: return "请在白天停业时订货"
	if not inbound.is_empty(): return "已付清本船托运款"
	if not s.inv.list_at("freight").is_empty(): return "上次托运的货还在南堤"
	var bill:=waybill(s,id)
	if id=="charter":
		if not flags.get("landed",false): return "先去南堤看看哪天有船。"
		if date!=s.day.day-s.day.day%3+3: return "这趟赶不上了，得另挑船期。"
		bill=Charter.invoice(s.inv,code,date,Charter.grade(s,date))
	if bill.is_empty() or bill.arrival!=date: return "这趟赶不上了，得另挑船期。"
	if not s.day.post(-int(bill.total),"托运","南堤补给船"): return "余额不足"
	inbound=bill
	if id=="charter": last_load=code
	s.day.record("已付托运费 %d G。船靠南堤后，夜里去取货。"%bill.total)
	return ""

func _arrival(s) -> void:
	if inbound.is_empty() or s.day.day<inbound.arrival: return
	var charter: bool=inbound.id=="charter"
	var manifest: Dictionary=inbound.cargo if charter else FREIGHT[inbound.id]
	var layout:=Charter.unpack(s.inv,inbound.code) if charter else {}
	var before: Dictionary=s.inv.dump()
	var ids := []
	for kind in manifest:
		for n in manifest[kind]:
			var id: String=s.inv.add(kind,"freight",inbound.q,"南堤第 %d 日托运" % inbound.arrival)
			var failed:=id==""
			if charter and not failed:
				var place: Array=layout[kind]
				failed=s.inv.move(id,"freight",place[0],place[1],place[2])!=""
			if failed:
				s.inv.restore(before)
				s.day.record("托运柜里还有货，新货先留在船上。")
				return
			ids.append(id)
			s.inv.items[id].cost=int(inbound.prices[kind])
			if charter:
				s.inv.items[id].cost+=floori(float(Charter.FEE)/layout.size())+int(ids.size()<=Charter.FEE%layout.size())
	s.day.record("南堤补给船 · 托运柜到货 %d 件" % ids.size())
	flags.landed=true
	inbound={}


func offer_booking(s,g: Dictionary) -> Dictionary:
	var proposal:=_booking(s,g)
	return schedule(proposal) if s.flow.modern else proposal

func _booking(s,g:Dictionary) -> Dictionary:
	var id := "held-%d" % s.day.day
	if s.flow.modern:
		if g.get("no_booking",false) or g.get("lead",false) or g.get("lead_return",false) or not Growth.allows(s,"orders"): return {}
		if s.trade.memories.get(g.get("id",""),{}).get("last")!="sold": return {}
		if s.flow.rank<3 and not _sourced(s,g.get("kind","")): return {}
	if g.get("purpose","") in ["带兜雨衣","旧绣样","港务台广播","客房通风"]: return {}
	if g.is_empty() or flags.has("signed:"+id) or g.get("story",true) or g.get("seller",true): return {}
	var qty := int(g.get("qty",1))
	var q := int(g.get("min_q",1))
	if s.flow.modern and g.kind=="water": q=maxi(1,int(g.get("water_min",60)))
	var base:=roundi(qty*s.inv.info(g.kind).price*s.trade._rate(q)*(1.1 if not s.flow.modern and s.day.rep>=70 else 1.0))
	var both:bool=s.flow.modern and g.get("both",false)
	if both: base+=roundi(s.inv.info("water").price*s.trade._rate(60))
	var total:=mini(int(g.budget),base)
	var proposal:={"id":id,"name":g.name,"kind":g.kind,"qty":qty,"min_q":q,"due":s.day.day+2,"total":total,
		"deposit":roundi(total*0.2) if s.flow.modern or s.day.rep>=30 else 0}
	if s.flow.modern: proposal.contact=g.id
	if both: proposal.lines=[{"kind":g.kind,"qty":qty,"min_q":q},{"kind":"water","qty":1,"min_q":60}]
	if s.flow.modern and g.kind=="water" and g.get("water_min",60)<0: proposal.allow_untested=true
	return proposal

func accept_booking(s,g: Dictionary) -> String:
	if s.flow.modern and (s.day.shop!="open" or not s.trade.serving or s.trade.current()!=g): return "这位客人已经离开。"
	var o := offer_booking(s,g)
	if o.is_empty(): return "客人没留下订金，这单没接成。"
	if not s.flow.modern and (orders.size()>=3 or s.day.pressure>=4): return "手头忙不过来，先把接下的单子交了。"
	flags["signed:"+o.id]=true
	orders[o.id]=o
	if s.flow.modern: s.trade.queue[0].outcome="booked"
	s.day.post(int(o.deposit),"定金",o.name,o.kind)
	if not s.flow.modern: s.day.record("接下%s的预订 · 定金 +%d G" % [o.name,o.deposit])
	return ""


func campaign(date: int) -> Dictionary:
	if date in [16,17]:
		if given>=2: return {}
		return {"kind":"water","name":"断桥延误","deliver":"送食堂","start":16,"filled":given}
	if date<20: return {}
	var step := (date-20)%15
	var start := date-step%5
	if step%5>=2: return {}
	var done := int(event_filled.get(str(start),0))
	if done>=2: return {}
	var event: Array = CAMPAIGNS[step-step%5]
	return {"kind":event[0],"name":event[1],"deliver":event[2],"start":start,"filled":done}

func missed(s) -> void:
	if s.flow.modern: return
	var guest: Dictionary = s.trade.current()
	if guest.is_empty() or guest.seller: return
	var value := 0
	if s.trade.serving:
		for item in options(s,guest.kind,int(guest.get("min_q",1))):
			value = maxi(value,s.trade.quote(s.inv,item.id))
	_miss(s,guest,value,"")

func _miss(s,guest: Dictionary,declined: int,substitute: String) -> void:
	var id := "%d:%d" % [s.day.day,s.trade.queue.size()+int(substitute!="")]
	if misses.any(func(row): return row.id==id): return
	var q := int(guest.get("min_q",1))
	var qty := int(guest.get("qty",1))
	var shortfall := maxi(0,qty-options(s,guest.kind,q).size())
	var why := "缺货" if shortfall else ("未售" if declined else "超预算")
	if substitute!="": why="改购"+s.inv.info(substitute).name
	elif not s.trade.serving and not shortfall: why="未接待"
	if shortfall: short_totals[guest.kind]=int(short_totals.get(guest.kind,0))+shortfall
	misses.push_front({"id":id,"day":s.day.day,"name":guest.name,"kind":guest.kind,
		"q":q,"qty":qty,"need":shortfall,"declined":declined,"reason":why})
	if misses.size()>64: misses.pop_back()

func balance(s) -> Dictionary:
	var income := 0
	var paid := 0
	for row in s.day.receipts:
		income+=maxi(0,int(row.amount))
		paid+=maxi(0,-int(row.amount))
	return {"day":s.day.day,"start":day_start,"income":income,"paid":paid,"cash":s.day.cash,
		"buyers":s.trade.arrived if opened_day==s.day.day else 0,"sales":day_sales,
		"balanced":day_start+income-paid==s.day.cash,"receipts":s.day.receipts.duplicate(true)}

func _close(s) -> void:
	var bill := balance(s)
	accounts.push_front(bill)
	if accounts.size()>30: accounts.pop_back()
	for receipt in bill.receipts:
		if int(receipt.gross)<=0: continue
		var line: Dictionary = sold_lines.get(receipt.kind,{"qty":0,"cost":0,"sold":0,"last":0})
		line.qty+=int(receipt.qty)
		line.cost+=int(receipt.basis)
		line.sold+=int(receipt.gross)
		line.last=s.day.day
		sold_lines[receipt.kind]=line
		var gain := int(receipt.gross-receipt.basis)
		if peak_sale.is_empty() or gain>int(peak_sale.margin):
			var text := "第 %d 天，%s用 %d G买走%s × %d。" % [s.day.day,receipt.name,receipt.gross,s.inv.info(receipt.kind).name,receipt.qty]
			peak_sale={"margin":gain,"line":text}
	for station in s.industry.STATIONS:
		var level: int = s.industry.level(s,station)
		if level<=0: continue
		var tag: String = s.industry.STATIONS[station]
		if int(_assets.get(station,0))!=level:
			_assets[station]=level
			builds.append({"day":s.day.day,"name":tag,"level":level})
		var state: String = s.industry.busy(s,station)
		if s.industry.used.get(station)==s.day.day: continue
		var reason := "未排产"
		if state.begins_with("待领"): reason="积压"
		elif state!="": continue
		else:
			var stocked := false
			for recipe in s.industry.RECIPES.values():
				if recipe.bench==station and s.inv.count_kind(recipe.source)>0: stocked=true
			if not stocked: reason="缺料"
		var key := tag+" · "+reason
		idle[key]=int(idle.get(key,0))+1
	for key in ["sign","store","shelf","front"]:
		var lv: int = {"sign":int(s.day.sign),"store":int(s.inv.built)*s.inv.store_pages,"shelf":s.inv.shelves-3,"front":int(facade)}[key]
		if lv<=int(_assets.get(key,0)): continue
		_assets[key]=lv
		var label: String = {"sign":"招牌","store":"仓库","shelf":"添货架","front":"门面"}[key]
		builds.append({"day":s.day.day,"name":label,"level":lv})
	if builds.size()>64: builds = builds.slice(-64)
