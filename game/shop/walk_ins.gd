extends RefCounted
## 晨间先排约好的客人。开门前可补货，只调整还没见面的零客，开门后名单随存档冻结。
const Growth=preload("res://shop/growth.gd")
const Cast=preload("res://core/cast.gd")
const Prices=preload("res://shop/street_prices.gd")
const FindGrade=preload("res://raid/find_grade.gd")
const Dialogue=preload("res://shop/visitor_dialogue.gd")
const ERRANDS=Prices.ERRANDS
const Contacts=preload("res://shop/street_contacts.gd")
# 询价不是订单。带回实物后，同一个人优先回店，按更好的价钱收货。
const INQUIRIES:=[
	["tailor","cloth","有结实的布料吗？有件工装的袖子都磨透了。","旧帆布成吗？","成。晾衣巷那栋公寓的旧衣柜里兴许还有。你碰见了，我照厚布的价收。","去晾衣巷公寓看看旧衣柜。","这块料子正好补袖子。我按厚布的价收。"],
	["baker","apple","我想烤一炉苹果派，你这儿有苹果吗？","换口味了？","我闺女过生日。晾衣巷公寓还有台通电的冰箱，兴许能找到。","去晾衣巷公寓看看冰箱。","真找着苹果了？我连烤盘都刷好了。"],
	["clerk","screw","有螺丝吗？车铃颠得快掉了。","就为个破铃铛？","巷尾的老太太眼神不好，认得我的铃声。晾衣巷公寓的工具箱里应该还有。","留意晾衣巷公寓的工具箱。","这下好了，车铃终于能装牢了。"],
	["porter","gloves","老雷，有手套吗？麻绳快把手掌磨穿了。","工头连手套都省了？","他说领一双扣半天工钱。旧街制衣那头有便宜的，能进点吗？","旧街制衣有手套。","我瞧见你进的手套了。给我来一双。"],
	["keeper","raincoat","旅客要赶夜船，想买件雨衣。","伞凑合不了？","海风一吹，伞连人都得上天。旧街制衣的雨衣耐穿。","旧街制衣有雨衣。","上次问的雨衣，这回让我赶上了。"]
]

static func _key(s,item:Dictionary) -> String:
	var liquid:String=s.inv.liquid(item)
	return item.kind if liquid=="" else liquid

static func stock(s) -> Array:
	var pool:Array=s.inv.owned().filter(func(item):return s.inv.sellable(item) and s.inv.stockable(item) and not item.get("order_tags",[]))
	# 主柜的陈列先吸引路人。标记和留用的物品仍可由玩家亲自决定是否割舍。
	pool.sort_custom(func(a,b):return a.loc=="shelf" and b.loc!="shelf")
	return pool

static func _take(s,pool:Array,g:Dictionary) -> bool:
	for i in pool.size():
		var amount:=floori(s.trade.price_for(s.inv,pool[i].id,g)+1e-8)
		if amount<1 or amount>g.budget: continue
		pool.remove_at(i)
		return true
	return false

static func _buyer(s,id:String,kind:String) -> Dictionary:
	var profile:=Cast.person(id)
	if id=="collector":
		return {"id":id,"name":profile.name,"kind":kind,"min_q":int(profile.minimum),"qty":1,"priority":5,"story":false,
			"offers":[],"seller":false,"regular":Growth.allows(s,"regulars"),"local_pick":true,"no_booking":true,"budget":int(profile.budget),
			"line":"有%s吗？"%s.inv.info(kind).name,"more":profile.more}
	var roll:=posmod(hash([s.draw_seed,s.day.day,id]),12)
	return {"id":id,"name":profile.name,"kind":kind,"min_q":1,"qty":1,"priority":6,"story":false,
		"offers":[],"seller":false,"local_pick":true,"budget":130+roll*3,"rate":97+roll,
		"line":"有%s吗？"%s.inv.info(kind).name,"more":profile.more}

static func _inquiry(s,job:Array,again:bool) -> Dictionary:
	var g:=_buyer(s,job[0],job[1])
	g.ask_label=job[3]
	g.more=job[4]
	g.hint=job[5]
	g.rate=135
	if again:
		g.lead_return=true
		g.line=job[6]
		g.ask_label="还用得上？"
		g.more=["袖口还拆着呢，就等这一块了。","馅儿还没下锅，赶得上。","车铃还在我兜里搁着呢。","今天还得扛两船麻袋。","每班船总有人忘带。"][INQUIRIES.find(job)]
		g.offer_label="这回有了，瞧瞧。"
	else:
		g.lead=true
		g.line=job[2]
		g.offer_label="我翻翻柜子。"
	return g

# 看主柜夜货或旧港藏品的人，按当天挂牌与行情备好一件的钱。
static func _prepare_cash(s,item:Dictionary,g:Dictionary)->void:
	if item.loc!="shelf": return
	if s.trade.night_bonus(item,g)<=0 and (not FindGrade.is_red(item.kind) or not Prices.can_tag(s,item)): return
	var preview:=g.duplicate()
	if Prices.available(s):
		preview.market_delta=Prices.demand(s,s.day.day)
		preview.placard=Prices.active(s,s.day.day)
	g.budget=maxi(g.budget,maxi(int(s.trade.price_for(s.inv,item.id,g)),int(s.trade.price_for(s.inv,item.id,preview))))

static func _match(s,pool:Array,used:Dictionary,prefer_known:=false) -> Dictionary:
	var ids:=ERRANDS.keys()
	var offset:=posmod(hash([s.draw_seed,s.day.day,used.size()]),ids.size())
	for item in pool:
		var kind:=_key(s,item)
		# 藏品只在摆上主柜后招来收藏家，沿用他的单件报价，不拿普通货凑单。
		if FindGrade.is_red(kind):
			if used.has("collector") or not Prices.can_tag(s,item): continue
			var visitor:=_buyer(s,"collector",kind)
			_prepare_cash(s,item,visitor)
			if s.trade.price_for(s.inv,item.id,visitor)<=0: continue
			Dialogue.prepare(visitor,s.trade.memories.get("collector",{}),s.day.day,s.market.flags.get("city_events",{}),s.trade._catalog())
			pool.erase(item)
			return visitor
		var known:=""
		if prefer_known:
			for id in ids:
				if used.has(id) or kind not in ERRANDS[id]: continue
				if s.flow.counter_book.familiar(id,kind)>s.flow.counter_book.familiar(known,kind): known=id
		for n in ids.size():
			var id:String=ids[(n+(ids.find(known) if known!="" else offset))%ids.size()]
			if used.has(id) or kind not in ERRANDS[id]: continue
			var g:=_buyer(s,id,kind)
			if kind=="water":
				var utility:bool=s.inv.proof_floor(item)<60
				if utility and id not in ["porter","tailor"]: continue
				g.water_min=-1 if utility else 60
			_prepare_cash(s,item,g)
			var price:=floori(s.trade.price_for(s.inv,item.id,g)+1e-8)
			if price<=0 or price>g.budget: continue
			Dialogue.prepare(g,s.trade.memories.get(id,{}),s.day.day,s.market.flags.get("city_events",{}),s.trade._catalog())
			pool.erase(item)
			return g
	return {}

static func _next_request(s,used:Dictionary) -> Dictionary:
	var count:=INQUIRIES.size() if s.flow.rank>=2 else 3
	var start:=posmod(Growth.sale_days(s)-1,count)
	for i in count:
		var job:Array=INQUIRIES[(start+i)%count]
		if used.has(job[0]) or s.inv.count_kind(job[1])>0: continue
		if s.trade.memories.get(job[0],{}).has("wanted"): continue
		return _inquiry(s,job,false)
	return {}

# 初次上门只做一笔小买卖。说过话才记住人，没来、没货和没开门都留到下次。
static func _introduction(s,pool:Array,used:Dictionary) -> Dictionary:
	var n=s.neighbours
	for job in n.JOBS:
		var person:Dictionary=n.JOBS[job]
		if used.has(person.id) or n.is_taken(s,job) or s.trade.clues.has("met:"+job) or s.trade.clues.has("asked:"+job): continue
		for item in pool:
			var kind:=_key(s,item)
			if kind not in ["cup","water","bread","meal","cracker","milk","soda","apple","juice","bottle","umbrella","soap"]: continue
			if item.loc!="shelf" and job=="vitrine": continue
			var g:={"id":person.id,"name":person.name,"intro_job":job,"kind":kind,"qty":1,"rate":100,
				"min_q":1,"budget":130,"story":true,"seller":false,"offers":[],"priority":4,"local_pick":true,
				"line":person.hello%s.inv.info(kind).name,"ask_label":person.question,"more":person.answer,"offer_label":person.offer}
			if job=="foley" and (s.day.day>2 or s.market.flags.get("sent",false) or s.market.flags.get("canteen",false)):
				var hello:="多亏您给我捎了爹的口信。" if s.market.flags.get("sent",false) else "我是食堂的小满。"
				g.line="雷老板，%s刚进门看它卡着，顺手给您垫好了。值夜的想买%s，您有吗？"%[hello,s.inv.info(kind).name]
			if _take(s,pool,g): return g
	return {}

static func prepare(s) -> void:
	var t=s.trade
	# 开门以前重排一次，只重算尚未见面的街坊，保留故事、取货和约访。
	if t.queue.any(func(g):return g.has("neighbour")):
		# 小铺的名单由 _roster 整体重排。大店保留已约定的队位，防止重看门牌把人挤走。
		t.queue=t.queue.filter(func(g):return not g.has("neighbour") or (t.level>=3 and _expected(s,g.neighbour)))
		t.total=t.queue.size()
		t.buyers=t.total-int(t.vendor)
	# 重看门牌重算新增的街坊，不动原来的约访、故事、节庆和独立需求。
	while t.queue and (t.queue.back().get("advert",false) or t.queue.back().get("shop_visit",false)):
		t.queue.pop_back()
		t.total=t.queue.size()
		t.buyers=t.total-int(t.vendor)
	# 大店有时沿用原来的散客名额。开门前若撤了这批货，同一人仍可按单件询价。
	for i in t.queue.size():
		var old:Dictionary=t.queue[i]
		if not old.has("shift_limit"): continue
		var visitor:=_buyer(s,old.id,old.kind)
		Dialogue.prepare(visitor,t.memories.get(old.id,{}),s.day.day,s.market.flags.get("city_events",{}),t._catalog())
		t.queue[i]=visitor
	_roster(s)
	# 身份与成色对得上的老机先给收藏家看。错过这位，仍可按普通手摇机卖给码头客。
	preload("res://shop/till_antique.gd").collector(s)
	_radio_visit(s)
	# 成批陈列也能招揽散客。同一批先安排能捎整批的人，不让一张价牌再抢同一份现货。
	if Prices.available(s): _shift_visit(s)
	_advertise(s)
	var book=s.flow.counter_book
	if t.level>=3 or (book.night==s.day.day-1 and not book.arrivals.is_empty()): _bridge(s)
	for guest in t.queue:
		if guest.get("local_pick",false) and not guest.story and not guest.has("lead") and not guest.has("lead_return") and not guest.has("shift_limit"):
			_repeat(s,guest)
	preload("res://shop/till_antique.gd").add_visitor(s)
	_coffee_buyer(s)
	_neighbours(s)

static func _vacant(g:Dictionary,same_face:=false)->bool:
	if g.story or g.seller or g.get("important",false): return false
	# 同一人在开门前可把临时逛店的打算换成先前说好的采购。别人的安排和约单不动。
	if not same_face and g.has("purpose"): return false
	for field in ["scene_id","sale_visit","pickup","lead","lead_return","intro_job","keepsake","concert","topic","followup","bench_return","advert","shift_limit","street_pick","repeat_buy"]:
		if g.has(field): return false
	return not g.id.begins_with("coast_")

static func _expected(s,k:String)->bool:
	var a=s.local_trade
	if not Contacts.knows_address(s,k) or a.dates.get(k)==s.day.day: return false
	if a.progress.has(k) and not a.claimed.has(k): return true
	if s.flow.flags.get("street_"+k,false) and not s.trade.clues.has("neighbour:"+k): return true
	if k=="R" and a.progress.has(k) and a.tailoring(s).need.is_empty(): return true
	return not a.stock(s,k).is_empty()

static func _neighbours(s)->void:
	var t=s.trade
	var a=s.local_trade
	if not s.flow.modern or s.flow.stage!="trading" or s.day.shop!="fresh" or t.queue.any(func(g):return g.id=="first"): return
	var names:Array=a.BONDS.keys()
	# 大店队伍排满时轮换先后，不能让最后一家永远排不进门。
	for i in names.size():
		var k:String=names[(i+s.day.day)%names.size()]
		if not _expected(s,k): continue
		var partner:String=a.BONDS[k].partner
		var at:int=t.queue.find_custom(func(g):return g.id==partner)
		if at>=0 and t.queue[at].get("neighbour")!=k and (not _vacant(t.queue[at],true) or t._holds.values().has(partner)): continue
		var rows:Array=a.stock(s,k)
		var step:int=a.progress.get(k,0)
		if at<0 and t.queue.size()>=10:
			at=t.queue.find_custom(func(g):return _vacant(g) and not g.get("regular",false) and not t._holds.values().has(g.id))
			if at<0: continue
		var kind:String=rows[0].kind if rows else a.BONDS[k].needs[a.stage(k)][0]
		var g:={"id":partner,"name":Cast.name_for(partner),"kind":kind,"min_q":1,"qty":1,"priority":5,
			"offers":[],"story":true,"seller":false,"no_booking":true,"budget":1,"neighbour":k,"neighbour_round":step,
			"street":s.neighbours.rates().duplicate()}
		for item in rows: g.budget=maxi(g.budget,a.quote(s,k,item))
		if not rows: g.budget=int(Cast.person(partner).get("budget",100))
		Dialogue.neighbour(s,g)
		if at>=0: t.queue[at]=g
		else: t.queue.append(g)
	t.total=t.queue.size()
	t.buyers=t.total-int(t.vendor)

# 米洛给船上问的是明天的三袋，采购员只买今天能交的现货。独立约访不受影响。
static func _coffee_buyer(s)->void:
	var t=s.trade
	if t.queue.size()>=10 or t.queue.any(func(g):return g.id=="coffee_rush"): return
	if not t.queue.any(func(g):return g.get("scene_id")=="raincoat"): return
	var spare:=stock(s).filter(func(it):return it.kind=="coffee" and not it.get("marked",false) and t.held_for(it.id)=="")
	for guest in t.queue:
		if not spare: return
		if guest.get("kind")=="coffee": _take(s,spare,guest)
	var buyer:Dictionary=t.coffee_guest()
	if not _take(s,spare,buyer): return
	buyer.shop_visit=true
	buyer.name="穿浅色外套的采购员"
	buyer.line="收咖啡。一袋一百八。三袋我也要。"
	buyer.more="您留着自己用？"
	t.queue.append(buyer)
	t.total=t.queue.size()
	t.buyers=t.total-int(t.vendor)

# 约访和口信照旧。挂牌、挪货和留料只在翻营业牌之前影响这一位代买人。
static func _shift_visit(s)->void:
	var t=s.trade
	var groups:=Prices.displays(s,s.day.day)
	for kind in groups:
		var items:Array=groups[kind]
		# 只改开门前会随主柜重排的名额。不碰固定来客、挂价牌招来的人或另有口信的街坊。
		var index:int=t.queue.find_custom(func(g):
			return g.get("kind")==kind and g.get("local_pick",false) and kind in ERRANDS.get(g.id,[]) \
				and not g.get("advert",false) and not g.has("lead") and Prices.regular(g))
		var who:=""
		if index>=0: who=t.queue[index].id
		elif t.queue.size()<10:
			for id in ERRANDS:
				if kind in ERRANDS[id] and not t.queue.any(func(g):return g.id==id):
					who=id
					break
		if who=="": continue
		var guest:=_buyer(s,who,kind)
		guest.shop_visit=index<0 or t.queue[index].get("shop_visit",false)
		guest.no_booking=true
		guest.shift_limit=mini(Prices.SHIFT_MAX,items.size())
		var bakery=s.facilities.production.bakery
		if kind=="bread" and bakery.source!="":
			guest.shift_limit=mini(guest.shift_limit,bakery.demand(s))
		Dialogue.shift(guest,s.inv.info(kind).name,Prices.SHIFT_GOODS[kind],Prices.SHIFT_PAY[2])
		if kind=="bread":
			if bakery.source=="":
				guest.line="码头伙房找人烤面包。我带两个去，多付 12 G，再给你留张收货票。"
				guest.more="得留一个放凉，给夜班尝。今天最多带 %d 个。票搁炉边，往后能叫脚夫来收。"%guest.shift_limit
			else:
				guest.line="我替街坊带面包，最多 %d 个。两个多付 12 G。"%guest.shift_limit
				guest.more=["船还没进港，今天人少。","一条船卸了货，有人得留到天黑。","船都靠岸了，夜里还要再换一班。"][int(bakery.demand(s)/2)-1]
		# 带够当前牌价下最贵的一批，仍由店主选择具体的货。单件也按原来的散客价收。
		var preview:=guest.duplicate()
		preview.market_delta=Prices.demand(s,s.day.day)
		preview.placard=Prices.active(s,s.day.day)
		var quotes:Array=items.map(func(it):return int(t.price_for(s.inv,it.id,preview)))
		quotes.sort()
		guest.budget=Prices.batch_pay(guest.shift_limit)
		for i in guest.shift_limit: guest.budget+=quotes[-i-1]
		if index<0: t.queue.append(guest)
		else: t.queue[index]=guest
		t.total=t.queue.size()
		t.buyers=t.total-int(t.vendor)
		return

# 工棚只派一个人来。看得见的真机才招客，营业后仍按柜台上实际交出的频率和试音验收。
static func _radio_visit(s)->void:
	var t=s.trade
	if t.queue.size()>=10 or t.queue.any(func(g):return g.id=="porter" or g.get("kind","")=="receiver"): return
	for item in s.inv.list_at("shelf"):
		if item.kind!="receiver" or not item.has("device") or not t.Device.tuned(item.device): continue
		if item.get("personal",false) or item.get("marked",false) or item.get("order_tags",[]) or item.get("order","")!="" or t.held_for(item.id)!="": continue
		var g:=_buyer(s,"porter","receiver")
		g.purpose="港务台广播"
		g.shop_visit=true
		g.no_booking=true
		g.line="柜上那台手摇的，能收港务台吗？夜班得听货号。"
		g.more="九十三点六。绞盘那儿有三条索，听准了再拉，省得拖错箱。"
		g.rate=100
		var value:int=int(t.price_for(s.inv,item.id,g))
		if value<=0: continue
		g.budget=maxi(84,value)
		t.queue.append(g)
		t.total=t.queue.size()
		t.buyers=t.total-int(t.vendor)
		return

static func _advertise(s)->void:
	var t=s.trade
	var ad:=Prices.active(s,s.day.day)
	if not ad or t.queue.size()>=10 or not Prices.available(s): return
	var kind:String=ad.kind
	if t.queue.any(func(g):return g.has("shift_limit") and g.kind==kind): return
	var collectible:=FindGrade.is_red(kind)
	var candidates:=["collector"] if collectible else ERRANDS.keys().filter(func(id):return kind in ERRANDS[id])
	candidates=candidates.filter(func(id):return not t.queue.any(func(g):return g.id==id))
	if candidates.is_empty(): return
	# 精选价只吸引在意品相的回头客，折扣可以吸引陌生街坊。
	if ad.mode=="select":
		candidates=candidates.filter(func(id):
			var prior:Dictionary=t.memories.get(id,{})
			return prior.get("last")=="sold" and prior.get("kind")==kind)
		if not candidates: return
	var guest:=_buyer(s,candidates[posmod(s.draw_seed+s.day.day,candidates.size())],kind)
	# 不让最后一件货同时招来两人。照常保留本就会来的独立询价。
	var spare:=stock(s)
	for visit in t.queue:
		if visit.get("both",false) or visit.seller: continue
		_take(s,spare,visit)
	var label:String=s.inv.info(kind).name
	guest.advert=true
	guest.no_booking=true
	guest.more=""
	if ad.mode=="sale":
		guest.line=("牌上写着九折。那件%s能让我看看吗？" if collectible else "门口写着%s打九折，我来捎一份。")%label
	elif ad.mode=="feature":
		guest.line=("看见门口的新货牌了。那件%s还在吗？" if collectible else "看见门口的新货牌了。那批%s还有吗？")%label
		guest.budget=maxi(guest.budget,200)
		_prepare_cash(s,s.inv.items[ad.uid],guest)
	else:
		guest.min_q=60
		if kind=="water": guest.water_min=75
		guest.line="上回的水喝着好，给我挑瓶验过的，要 75 往上。" if kind=="water" else "看见牌上写着精选%s。上回买的就不错，今天也挑件好的。"%label
		if collectible: guest.line="上回那件已经入柜了。今天的精选%s，能看看吗？"%label
	guest.placard=ad.duplicate()
	if ad.mode!="feature" and collectible:
		for item in spare:
			if item.kind==kind and Prices.can_tag(s,item): _prepare_cash(s,item,guest)
	if not _take(s,spare.filter(func(item):return Prices.can_tag(s,item)),guest): return
	t.queue.append(guest)
	t.total=t.queue.size()
	t.buyers=t.total-int(t.vendor)

## 回头客实际买过同款，才会开口捎一批。水和散装饮料仍按体积结算。
static func _repeat(s,g:Dictionary)->void:
	var times:int=s.flow.counter_book.familiar(g.id,g.kind)
	if not times or g.kind in ["water","milk","juice","soda"]: return
	if g.get("advert",false) and g.placard.mode!="feature": return
	var lot:=3 if times>=2 and s.trade.level>=3 else 2
	if g.get("lot",0)==lot: return
	g.repeat_buy=true
	g.lot=lot
	g.budget=maxi(g.budget,130+40*s.trade.level)
	g.line=("看见新货牌了。" if g.get("advert",false) else "上回那批用得上。")+"%s还有吗？凑齐 %d 件多付 %d G，单件也收。"%[s.inv.info(g.kind).name,g.lot,Prices.lot_pay(g)]
	g.more="我替街坊一起带，凑齐了省得再跑一趟。"
	g.ask_label="这回要这么多？"

static func _score(s,item:Dictionary)->int:
	var v:int=mini(90,s.trade.suggested(s.inv,item))
	if item.loc=="shelf": v+=40
	if item.loc=="shelf" and FindGrade.is_red(item.kind): v+=100
	# 先让玩家卖上架的实物，别让找饮水的路人挤掉一整批可以出手的货。
	if s.inv.liquid(item)!="" or item.kind=="meal" and item.loc!="shelf": v-=110
	if s.flow.counter_book.new_stock(item,s.day.day): v+=75
	if item.loc=="shelf" and s.flow.counter_book.premium(item,s.day.day)>0: v+=100
	if item.has("material"): v+=60
	return v

# 原客源照常来。小店补一位看夜货的街坊，社区店起按陈列与复购逐步扩大熟客生意。
static func _bridge(s)->void:
	var t=s.trade
	var small:bool=t.level<3
	var pool:=stock(s).filter(func(it):return not it.get("marked",false) and s.trade.held_for(it.id)=="" and (not small or s.flow.counter_book.new_stock(it,s.day.day)))
	if not pool: return
	var score:={}
	for item in pool: score[item.id]=_score(s,item)
	pool.sort_custom(func(a,b):return score[a.id]>score[b.id] if score[a.id]!=score[b.id] else a.id<b.id)
	var used:={}
	var empty:=[]
	var ready:={}
	for i in t.queue.size():
		var g:Dictionary=t.queue[i]
		used[g.id]=true
		if g.seller or g.has("pickup") or g.get("important",false) or g.has("keepsake"): continue
		if g.has("shift_limit"):
			ready[g.kind]=true
			continue
		if not g.get("both",false) and _take(s,pool,g): ready[g.kind]=true
		elif not small and _ordinary(g) and g.id in ERRANDS and not g.get("street_pick",false) and not g.has("intro_job") and not g.has("lead_return") and g.kind!=s.day.demand and not g.get("both",false):
			empty.append(i)
	# 同品可整批卖给第一人，不再用剩下的同款把第二人也叫来。
	pool=pool.filter(func(it):return not ready.has(_key(s,it)))
	# 大店仍留一位自由询价的街坊。其余没找到货的散客能改买自己常用的现货。
	# 先用同一人的名额，避免人越多、可招徕的买家反而越少。
	if empty: empty.pop_front()
	var flexible:={}
	for i in empty:
		var id:String=t.queue[i].id
		if t.queue.filter(func(visit):return visit.id==id).size()!=1: continue
		flexible[id]=i
		used.erase(id)
	var target:int=ready.size()+1 if small else t.level+1
	while ready.size()<target and (t.queue.size()<10 or flexible):
		var blocked:=used.duplicate()
		if t.queue.size()>=10:
			blocked.collector=true
			for id in ERRANDS:
				if not flexible.has(id): blocked[id]=true
		var buyer:=_match(s,pool,blocked,true)
		if not buyer: break
		if flexible.has(buyer.id):
			t.queue[flexible[buyer.id]]=buyer
			flexible.erase(buyer.id)
		else:
			buyer.shop_visit=true
			t.queue.append(buyer)
		used[buyer.id]=true
		ready[buyer.kind]=true
		pool=pool.filter(func(it):return _key(s,it)!=buyer.kind)
	t.total=t.queue.size()
	t.buyers=t.total-int(t.vendor)

static func _roster(s) -> void:
	var t=s.trade
	if t.level>=3:
		_return_visit(s)
		if t.queue.any(func(g):return g.has("keepsake") or g.has("intro_job") or g.has("lead_return")): return
		var slot:int=t.queue.find_custom(_ordinary)
		if slot<0: return
		var busy:={}
		for i in t.queue.size():
			if i!=slot: busy[t.queue[i].id]=true
		var visitor:=_introduction(s,stock(s),busy)
		if visitor: t.queue[slot]=visitor
		return
	var days:=Growth.sale_days(s)
	var pool:=stock(s)
	# 主柜这件货若已能在普通名额里成交，就不用再挤进第二位同类买家。
	var book=s.flow.counter_book
	if book.night==s.day.day-1 and book.sources:
		var front:=pool.filter(func(i):return i.loc=="shelf" and book.premium(i,s.day.day)>0 and s.trade.held_for(i.id)=="")
		pool=front+pool.filter(func(i):return i not in front)
	var used:={}
	var planned:=[]
	var ready:=0
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("%d:%d"%[s.draw_seed,s.day.day])
	var limit:=maxi(t.total,t.level+rng.randi_range(2,3))
	if s.day.day==2 and t.level==1: limit=3
	var optional:=[]
	for g in t.queue:
		if g.has("local_pick"): continue
		if g.get("important",false) or g.has("pickup") or g.has("keepsake") or g.has("bench_return") or g.has("concert") or g.has("followup") or g.id in ["rain_return","dockreturn"] or g.id.begins_with("coast_"):
			planned.append(g)
		elif g.seller:
			if t.level==1: continue
			planned.append(g)
		elif g.story:
			if _take(s,pool,g): ready+=1
			elif g.id not in ["first","coffee_rush"]: continue
			planned.append(g)
		else:
			optional.append(g)
			continue
		used[g.id]=true
	# 优先回访。没找到货可以继续做别的买卖，不产生定金、罚款或交期。
	# 一次当面叙旧不能挤掉两笔现货买卖或紧跟其后的询价。所有人合计最多十位。
	var scenes:=planned.filter(func(g):return g.has("scene_id")).size()
	var try_lead:bool=days>0 and s.day.day-int(t.clues.get("last_inquiry",-2))>=2 and not planned.any(func(g):return g.has("keepsake"))
	if s.day.day>2:
		var room:=mini(10,t.level+3+scenes)
		limit=maxi(limit,mini(room,planned.size()+2-ready+int(scenes>0 and try_lead)))
	for job in INQUIRIES:
		if planned.size()>=limit or used.has(job[0]): continue
		if t.memories.get(job[0],{}).get("wanted")!=job[1]: continue
		var returning:=_inquiry(s,job,true)
		if not _take(s,pool,returning): continue
		planned.append(returning)
		used[returning.id]=true
		ready+=1
		break
	if planned.size()<limit and not planned.any(func(g):return g.has("keepsake") or g.has("lead_return")):
		var intro:=_introduction(s,pool,used)
		if intro:
			planned.append(intro)
			used[intro.id]=true
			ready+=1
	# 先让摆出来的夜货找到买家。否则同一位裁缝会先被排去打听已经裁掉的布。
	if planned.size()<limit and book.night==s.day.day-1 and book.sources:
		var night_goods:=pool.filter(func(i):return i.loc=="shelf" and book.premium(i,s.day.day)>0 and t.held_for(i.id)=="")
		night_goods.sort_custom(func(a,b):return _score(s,a)>_score(s,b))
		var buyer:=_match(s,night_goods,used,true)
		if buyer:
			pool=pool.filter(func(i):return i.kind!=buyer.kind)
			planned.append(buyer)
			used[buyer.id]=true
			ready+=1
	for g in optional:
		if planned.size()>=limit or used.has(g.id): continue
		if g.get("street_pick",false) or g.has("purpose") or g.get("regular",false) or g.has("topic"):
			if not g.get("both",false) and _take(s,pool,g):
				planned.append(g)
				used[g.id]=true
				ready+=1
	# 新店先有两次实际可成交的机会。询价穿插在后面，连续两日不追问缺货。
	try_lead=try_lead and not planned.any(func(g):return g.has("lead_return"))
	while planned.size()<limit:
		if try_lead and ready>=2:
			try_lead=false
			var request:=_next_request(s,used)
			if request:
				planned.append(request)
				used[request.id]=true
				continue
		var buyer:=_match(s,pool,used)
		if not buyer: break
		used[buyer.id]=true
		planned.append(buyer)
		ready+=1
	if planned.is_empty() or (planned.size()<limit and not used.has("vendor") and ready<2):
		var vendor:Dictionary=t._vendor(s.day.day,s.draw_seed)
		vendor.offers=[{"kind":"meal","q":50,"price":10},{"kind":"bread","q":50,"price":12},{"kind":"cup","q":50,"price":4}]
		planned.append(vendor)
	# 重要剧情与街坊委托之间留一笔买卖。
	var invitation:=planned.find_custom(func(g):return g.has("keepsake"))
	if invitation>=0:
		var buyer:=planned.find_custom(func(g):return not g.story and not g.seller and not g.has("keepsake") and not g.has("pickup"))
		if buyer>invitation: planned.insert(buyer,planned.pop_at(invitation))
	t.queue=planned
	t.vendor=planned.any(func(g):return g.seller)
	t.total=planned.size()
	t.buyers=t.total-int(t.vendor)

static func _ordinary(g:Dictionary)->bool:
	return g.get("priority",6)==6 and not g.seller and not g.story and not g.get("important",false) and not g.has("pickup") and not g.has("purpose") and not g.has("topic") and not g.has("followup") and not g.has("concert") and not g.has("keepsake") and not g.has("bench_return") and not g.id.begins_with("coast_")

# 成熟店铺保留城市、天气和市场独立产生的需求。只为已问过价的街坊留回访机会。
static func _return_visit(s) -> void:
	var t=s.trade
	if t.queue.any(func(g):return g.has("lead_return")): return
	for job in INQUIRIES:
		if t.memories.get(job[0],{}).get("wanted")!=job[1]: continue
		var guest:=_inquiry(s,job,true)
		if not _take(s,stock(s),guest): continue
		var slot:=-1
		for i in t.queue.size():
			var g:Dictionary=t.queue[i]
			var ordinary:=_ordinary(g)
			if g.id==job[0]:
				slot=i if ordinary else -1
				break
			if ordinary: slot=i
		if slot>=0:
			t.queue[slot]=guest
			return
