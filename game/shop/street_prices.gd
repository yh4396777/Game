extends RefCounted
## 库存限制了销量。只把亲口询过但没货的需求、柜台实际售出的货带到接下来三天。
const DAYS:=3
const COUNTS:=["miss","sold"]
const Growth=preload("res://shop/growth.gd")
const FindGrade=preload("res://raid/find_grade.gd")
const Orders=preload("res://shop/order_lines.gd")
const SHIFT_GOODS:={"kit":"包","bread":"个","soup":"份","meal":"份"}
const SHIFT_PAY:={2:12,4:28,6:48,9:80}
const SHIFT_MAX:=9

const ERRANDS:={
	"porter":["meal","bread","water","gloves","screw","wood","wire","cell","flashlight","cup","cracker","soda","beef","kit","soup","tin","coil","spare_filter","industrial_part","plank","fitting","pipe","boots","metal"],
	"keeper":["cup","soap","meal","milk","water","tin","wood","cloth","apple","bottle","beef","soup","dinner","juice","packaging","bread","clock","lamp","filter","bulb","seal","insulation","pipe","kit"],
	"clerk":["bread","meal","soda","milk","water","umbrella","oilskin","raincoat","cup","cloth","screw","cracker","paste","packaging","cord","cell","gloves","patch","wax","electronic","flashlight"],
	"baker":["apple","grain","milk","water","cup","grape","wood","cloth","packaging","vegetable","bottle"],
	"tailor":["cloth","patch","cord","metal","screw","umbrella","cup","water","spring","lens","gloves"],
	"family":["water","cup"]
}

static func available(s)->bool:
	return s.flow.modern and s.flow.stage=="trading" and Growth.sale_days(s)>0 and s.flow.acknowledged>=2

static func pricing(s)->bool:
	if not available(s) or s.away() or s.day.shop not in ["fresh","closed"] or s.flow.report: return false
	var book=s.flow.counter_book
	return Growth.sale_days(s)>=2 or (book.night+1==next_day(s) and not book.arrivals.is_empty())

static func wanted(s,kind:="")->String:
	for who in s.trade.memories:
		var memory:Dictionary=s.trade.memories[who]
		if not memory.has("wanted") or not memory.get("asked",false) or memory.kind!=memory.wanted: continue
		if kind!="" and kind!=memory.wanted: continue
		if kind=="" and s.inv.count_kind(memory.wanted)>0: continue
		return preload("res://core/cast.gd").name_for(who)+"在找"+s.inv.info(memory.wanted).name+"。"
	return ""

static func _row(s)->Dictionary:
	var f:Dictionary=s.flow.flags
	if not f.has("turnover"): f.turnover=[]
	if not f.turnover or f.turnover[0].date!=s.day.day:
		f.turnover.push_front({"date":s.day.day,"miss":{},"sold":{}})
		if f.turnover.size()>DAYS: f.turnover.pop_back()
	return f.turnover[0]

static func valid(s,flags:Dictionary)->bool:
	var list=flags.get("turnover",[])
	if not list is Array or list.size()>DAYS: return false
	var last:int=s.day.day+1
	for row in list:
		if not row is Dictionary or not row.has_all(COUNTS+["date"]): return false
		if not s.flow.whole(row.date): return false
		row.date=int(row.date)
		if row.date<1 or row.date>=last: return false
		last=row.date
		for k in COUNTS:
			if not row[k] is Dictionary: return false
			for kind in row[k]:
				var n=row[k][kind]
				if not kind is String or s.inv.info(kind).is_empty() or not s.flow.whole(n) or n<=0 or n>10000: return false
				row[k][kind]=int(n)
	if flags.has("placard"):
		var ad=flags.placard
		if not ad is Dictionary or not ad.get("kind") is String or s.inv.info(ad.kind).is_empty(): return false
		if ad.get("mode") not in ["sale","select","feature"] or not s.flow.whole(ad.get("day")): return false
		if ad.mode=="feature" and (not ad.get("uid") is String or not s.inv.issued(ad.uid)): return false
		ad.day=int(ad.day)
		if ad.day<s.day.day or ad.day>s.day.day+1: return false
	return true

static func _add(table:Dictionary,kind:String)->void:
	table[kind]=int(table.get(kind,0))+1

static func regular(g:Dictionary)->bool:
	if g.get("important",false) or g.seller or g.story or g.id.begins_with("coast_"): return false
	for key in ["pickup","purpose","lead_return","followup","intro_job","concert","keepsake","bench_return"]:
		if g.has(key): return false
	return true

# 主柜有专门陈列，散客愿意多付。故事指定价、约单和包内的货仍按原报价。
static func display_rate(level:int)->int:
	return [0,0,4,14,21,29,38,48][clampi(level,0,7)]

static func lot_pay(g:Dictionary)->int:
	return 28 if g.get("lot")==3 else (12 if g.get("lot")==2 else 0)

# 限主柜的实物成品。夜里直接带回的同款、进货和留给自己的那包不能替代。
static func batch_piece(inv,item:Dictionary)->bool:
	return item.loc=="shelf" and item.kind in SHIFT_GOODS and item.has("material") and item.has("cost") \
		and not item.get("marked",false) and not item.get("lock",false) and not item.get("order_tags",[]) and item.id!=inv.held \
		and inv.sellable(item) and inv.stockable(item)

static func batch_stock(s)->Dictionary:
	var stock:={}
	for item in s.inv.list_at("shelf"):
		if batch_piece(s.inv,item) and s.trade.held_for(item.id)=="": stock[item.id]=item
	if stock and s.market.orders:
		# 按订单原件、品相、鲜度先留够。能从别处交货就保留摆出来的这份。
		var owned:Array=s.inv.owned()
		var pool:=owned.filter(func(it):return not stock.has(it.id))+stock.values()
		for row in Orders.allocation(s.inv,s.market.orders,pool):
			for id in row.ids: stock.erase(id)
	return stock

# 先认有价牌的货。没挂牌就照主柜上从上到下、从左到右的实际摆法。
# 取走、移格、履约与留用都能改变次序，不用建档编号或英文品名破同数平局。
static func displays(s,day:int)->Dictionary:
	var stock:=batch_stock(s).values()
	if stock.size()<2: return {}
	var ad:=active(s,day)
	var groups:={}
	stock.sort_custom(func(a,b): return a.y<b.y if a.y!=b.y else a.x<b.x)
	for item in stock: groups.get_or_add(item.kind,[]).append(item)
	var visible:={}
	var tagged:String=ad.get("kind","")
	if groups.get(tagged,[]).size()>=2: visible[tagged]=groups[tagged]
	for kind in groups:
		if groups[kind].size()>=2 and kind!=tagged: visible[kind]=groups[kind]
	return visible

static func display_note(s,item:Dictionary)->String:
	if not batch_piece(s.inv,item): return ""
	var day:=next_day(s)
	var groups:=displays(s,day)
	if groups.size()<2 or not groups.has(item.kind): return ""
	if not groups[item.kind].any(func(piece):return piece.id==item.id): return ""
	var front:String=groups.keys()[0]
	var source:="挂了牌" if active(s,day).get("kind")==front else "柜头"
	return "%s的%s"%[source,s.inv.info(front).name]

static func batch_pay(count:int)->int:
	var pay:=0
	for step in SHIFT_PAY:
		if step<=count: pay=SHIFT_PAY[step]
	return pay

static func next_batch(count:int,limit:int)->int:
	for step in SHIFT_PAY:
		if count<step and step<=limit: return step
	return 0

static func observe(s,g:Dictionary)->void:
	if not s.flow.modern or not regular(g): return
	# 自己的牌子招来的顾客遇到售罄，不能再靠同一块牌子抬价。
	if g.get("advert",false): return
	# 泛问吃喝和套装不等于点名要其中某一件。
	if g.get("both",false) or g.get("food",false) or g.get("food_or_drink",false): return
	for item in s.inv.owned():
		if s.trade.price_for(s.inv,item.id,g)>0.: return
	_add(_row(s).miss,g.kind)

static func sold(s,goods:Array)->void:
	if not s.flow.modern: return
	var row:=_row(s)
	for item in goods:
		var liquid:String=s.inv.liquid(item)
		_add(row.sold,liquid if liquid!="" else item.kind)

static func gate_note(s)->String:
	if s.day.shop!="fresh": return ""
	if not pricing(s): return ""
	var ad:=active(s,s.day.day)
	if ad:
		var mode:String={"sale":"九折","select":"精选加价 15%","feature":"新货原价"}[ad.mode]
		return "主柜挂了%s牌 · %s"%[mode,s.inv.info(ad.kind).name]
	var batches:=displays(s,s.day.day)
	if not batches.is_empty():
		var kind:String=batches.keys()[0]
		var count:int=batches[kind].size()
		return "柜头摆着 %d %s%s。"%[count,SHIFT_GOODS[kind],s.inv.info(kind).name]
	if s.flow.flags.has("tried_feature"): return ""
	for item in s.inv.list_at("shelf"):
		if feature(s,item,s.day.day):
			return "主柜的%s是昨夜新货。"%s.inv.info(kind_of(s.inv,item)).name
	for item in s.inv.list_at("bag"):
		if s.flow.counter_book.new_stock(item,s.day.day) and _eligible(s,item):
			return "昨夜的%s还在包里。"%s.inv.info(kind_of(s.inv,item)).name
	return ""

static func closing_note(s,date:int)->String:
	var news:=""
	if s.flow.flags.get("last_sale",0)==date:
		match Growth.sale_days(s):
			1:
				var gifts:bool=s.local_trade.progress.keys().any(func(k):return not s.local_trade.claimed.has(k))
				news="还有份回礼，下次见面再拿。" if gifts else ""
			2: news="主柜能挂九折牌，品相好的货能挂精选牌。"
	var book=s.flow.counter_book
	if date==s.day.day and date==book.credited_day and book.crew_kits>=2:
		news+=("\n" if news!="" else "")+"检修班捎走了修理包。今晚天车道试车。"
	var rows:Array=s.flow.flags.get("turnover",[])
	if not rows or rows[0].date!=date: return news
	var missing:Dictionary=rows[0].miss
	var wanted:=""
	for k in missing:
		if int(missing[k])>int(missing.get(wanted,0)): wanted=k
	if wanted=="": return news
	var name:String=s.inv.info(wanted).name
	var miss:="%d 位客人问过%s，没找到合适的货。"%[missing[wanted],name]
	return miss if news=="" else miss+"\n"+news

static func demand(s,day:int)->Dictionary:
	var scores:={}
	for row in s.flow.flags.get("turnover",[]):
		var age:int=day-row.date
		if age<1 or age>DAYS: continue
		for kind in row.miss.keys()+row.sold.keys().filter(func(k):return not row.miss.has(k)):
			var gap:=mini(2,row.miss.get(kind,0))
			var surplus:=clampi(int(row.sold.get(kind,0))-1,0,3)
			scores[kind]=int(scores.get(kind,0))+(DAYS+1-age)*(2*gap-surplus)
	for k in scores.keys():
		scores[k]=clampi(scores[k],-10,15)
		if scores[k]==0: scores.erase(k)
	return scores

static func next_day(s)->int:
	return s.day.day+int(s.day.shop=="closed")

static func posted(s,day:int)->Dictionary:
	var ad:Dictionary=s.flow.flags.get("placard",{})
	return ad if ad.get("day",0)==day else {}

static func kind_of(inv,item:Dictionary)->String:
	var liquid:String=inv.liquid(item)
	return liquid if liquid!="" else item.kind

static func can_tag(s,item:Dictionary)->bool:
	return item.get("loc","")=="shelf" and _eligible(s,item)

static func _eligible(s,item:Dictionary)->bool:
	if not s.inv.sellable(item) or not s.inv.stockable(item): return false
	if s.trade.held_for(item.id)!="" or item.get("order_tags",[]) or item.get("marked",false): return false
	var kind:=kind_of(s.inv,item)
	if kind=="water" and s.inv.proof_floor(item)<60: return false
	return FindGrade.is_red(kind) or ERRANDS.values().any(func(goods):return kind in goods)

static func grade(inv,item:Dictionary)->bool:
	return inv.proof_floor(item)>=75 if inv.liquid(item)=="water" else item.q>=60

static func feature(s,item:Dictionary,day:int)->bool:
	return can_tag(s,item) and s.flow.counter_book.new_stock(item,day)

static func sign(s,mode:String,id:String,day:int)->String:
	if not pricing(s) or next_day(s)!=day: return "打烊后再换价牌。"
	var item:Dictionary=s.inv.items.get(id,{})
	if item.get("loc","")!="shelf": return "先把要卖的货摆上主陈列柜。"
	var kind:=kind_of(s.inv,item)
	if mode=="plain" and posted(s,day).get("kind","")==kind:
		s.flow.flags.erase("placard")
		return ""
	if mode not in ["sale","select","feature"] or not can_tag(s,item): return "选一件没留给别人的现货。"
	if mode!="feature" and Growth.sale_days(s)<2: return "先给昨夜带回的货挂牌。"
	if mode=="feature" and not feature(s,item,day): return "这张牌只挂刚带回的那件货。"
	if mode=="select" and not grade(s.inv,item): return "精选水要验到 75。" if kind=="water" else "精选货要品相 60 以上。"
	s.flow.flags.placard={"day":day,"mode":mode,"kind":kind}
	if mode=="feature":
		s.flow.flags.placard.uid=id
		s.flow.flags.tried_feature=true
	return ""

# 搬走、留货、变质都可能发生在挂牌之后。开门时核验，之后照牌成交。
static func active(s,day:int)->Dictionary:
	var ad:=posted(s,day)
	if not ad: return {}
	if ad.mode=="feature":
		var piece:Dictionary=s.inv.items.get(ad.uid,{})
		return ad if feature(s,piece,day) and kind_of(s.inv,piece)==ad.kind else {}
	for item in s.inv.list_at("shelf"):
		if kind_of(s.inv,item)==ad.kind and can_tag(s,item) and (ad.mode=="sale" or grade(s.inv,item)): return ad
	return {}

static func open(s)->void:
	if not available(s): return
	var prices:=demand(s,s.day.day)
	var ad:=active(s,s.day.day)
	for g in s.trade.queue:
		if not regular(g): continue
		if prices: g.market_delta=prices.duplicate()
		if ad: g.placard=ad.duplicate()

static func _marked(inv,item:Dictionary,kind:String,g:Dictionary)->String:
	var ad:Dictionary=g.get("placard",{})
	if ad.get("kind","")!=kind: return ""
	if ad.mode=="feature" and ad.get("uid")!=item.id: return ""
	if ad.mode=="select" and not grade(inv,item): return ""
	return ad.mode

static func multiplier(inv,item:Dictionary,kind:String,g:Dictionary)->float:
	var value:=1.+.01*float(g.get("market_delta",{}).get(kind,0))
	match _marked(inv,item,kind,g):
		"sale": return value*.9
		"select": return value*1.15
	return value

static func quote_note(inv,item:Dictionary,g:Dictionary)->String:
	var kind:=kind_of(inv,item)
	match _marked(inv,item,kind,g):
		"sale": return "街坊价 · 已打九折"
		"select": return "精选货 · 加价 15%"
		"feature": return "新到货 · 原价招客"
	var delta:=int(g.get("market_delta",{}).get(kind,0))
	if delta>0: return "前几天缺货，客人肯多出些钱。"
	if delta<0: return "前几天卖得多，出价低了些。"
	return ""

static func valid_quote(g:Dictionary,catalog:Dictionary)->bool:
	if not g.get("advert",false) is bool or not g.get("market_delta",{}) is Dictionary: return false
	for kind in g.get("market_delta",{}):
		var val=g.market_delta[kind]
		if not catalog.has(kind) or not (val is float or val is int) or val!=int(val) or val< -10 or val>15: return false
	for flag in ["shop_visit","repeat_buy"]:
		if not g.get(flag,false) is bool: return false
	if g.has("lot"):
		if not (g.lot is int or g.lot is float) or (g.lot!=2 and g.lot!=3): return false
		if not g.get("repeat_buy",false) or g.get("kind") not in ERRANDS.get(g.get("id"),[]): return false
	if g.get("repeat_buy",false)!=g.has("lot"): return false
	if g.get("local_pick",false) and g.get("no_booking",false) and g.get("kind") in SHIFT_GOODS and not g.get("advert",false) and not g.has("shift_limit"): return false
	if g.has("shift_limit"):
		var n=g.shift_limit
		if not (n is int or n is float) or int(n)!=n or n<2 or n>SHIFT_MAX: return false
		if g.get("kind") not in SHIFT_GOODS or g.kind not in ERRANDS.get(g.get("id"),[]): return false
		if not g.has("shop_visit") or not g.get("local_pick",false) or not g.get("no_booking",false) or g.get("qty")!=1 or g.get("min_q")!=1: return false
		var cash=g.get("budget")
		if not (cash is int or cash is float) or int(cash)!=cash or cash<batch_pay(int(n))+n: return false
		for flag in ["food","food_or_drink","both","regular","street_pick"]:
			if g.get(flag,false): return false
		if g.has("lot") or g.has("lead") or g.get("advert",false) or g.get("story",true) or g.get("seller",true) or not regular(g): return false
	if g.has("placard"):
		var ad=g.placard
		if not ad is Dictionary or ad.get("mode") not in ["sale","select","feature"] or not catalog.has(ad.get("kind")): return false
		if ad.mode=="feature" and not ad.get("uid") is String: return false
	return true
