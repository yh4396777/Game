extends RefCounted
## 夜探按货号记账，复购按买家与实际收下的品类记账。只留最近一趟的实物明细。
const Prices=preload("res://shop/street_prices.gd")
const Goods=preload("res://shop/landed_goods.gd")
const RAW_PAY:=12
const MADE_PAY:=30
var night:=0
var arrivals:={}
var sold_ids:={}
# 每件可加价的实物只对应一份原料。加工转移资格，不能把一件成品按用料件数计价。
var sources:={}
var premiums:={}
var night_sales:=0
var customers:={}
var credited_day:=0
var display_pay:=0
var lot_pay:=0
var crew_kits:=0

# 只归因已经收进柜台的货款。预览、撤回选货和送样均不计入。
func credit(day:int,display:int,lot:int)->void:
	if credited_day!=day:
		credited_day=day
		display_pay=0
		lot_pay=0
		crew_kits=0
	display_pay+=display
	lot_pay+=lot

func extra(day:int)->String:
	if day!=credited_day: return ""
	var lines:=PackedStringArray()
	if display_pay: lines.append("主柜陈列 %d G"%display_pay)
	if lot_pay: lines.append("街坊凑单 %d G"%lot_pay)
	if not lines: return ""
	return "其中加价　"+"　".join(lines)

func landed(s,success:bool)->void:
	night=s.day.day
	arrivals.clear()
	sold_ids.clear()
	sources.clear()
	premiums.clear()
	night_sales=0
	if not success: return
	for item in s.inv.pending_loot():
		if item.has("cost") or item.has("landed_from"): continue
		arrivals[item.id]=item.kind
		if s.harbor.roaming and item.kind in Goods.CORE and s.inv.Field.is_box(item.home):
			sources[item.id]=item.id

func made(s,parts:Array,product:String)->void:
	if s.day.day!=night+1 or not s.inv.items.has(product): return
	var source:=""
	for uid in parts:
		if not sources.has(uid) or s.inv.items.has(uid): continue
		source=sources[uid]
		sources.erase(uid)
	if source=="": return
	arrivals[product]=s.inv.items[product].kind
	sources[product]=source

func premium(item:Dictionary,day:int)->int:
	if not sources.has(item.id) or not new_stock(item,day): return 0
	if item.get("personal",false) or item.get("marked",false) or item.get("order_tags",[]) or item.get("order","")!="": return 0
	return RAW_PAY if sources[item.id]==item.id else MADE_PAY

func craft_pay(s,ids:Array)->int:
	if s.day.shop!="fresh" or night+1!=s.day.day: return 0
	return MADE_PAY if ids.any(func(uid):return sources.has(uid)) else 0

func home_note(s)->String:
	if night!=s.day.day: return ""
	for id in sources:
		var item:Dictionary=s.inv.items.get(id,{})
		if item and premium(item,night+1)>0:
			return "%s带回来了。"%Goods.title(item,s.inv.info(item.kind).name)
	var meals:=0
	var water:=0
	for id in arrivals:
		var item:Dictionary=s.inv.items.get(id,{})
		if item.get("kind")=="meal": meals+=1
		if item.get("liquid")=="water" and s.inv.proof_floor(item)>=60: water+=int(item.ml)
	var parts:=PackedStringArray()
	if meals: parts.append("口粮 %d 份"%meals)
	if water: parts.append("饮用水 %d mL"%water)
	return "带回"+"、".join(parts)+"。" if parts else ""

func new_stock(item:Dictionary,day:int)->bool:
	return night+1==day and arrivals.get(item.id)==item.kind and not sold_ids.has(item.id)

func familiar(id:String,kind:String)->int:
	return int(customers.get(id,{}).get(kind,{}).get("days",0))

func sold(s,guest:Dictionary,items:Array)->void:
	for item in items:
		if new_stock(item,s.day.day): sold_ids[item.id]=true
		if guest.has("intro_job"): continue
		var key:=Prices.kind_of(s.inv,item)
		var who:String=guest.get("id","")
		if key not in Prices.ERRANDS.get(who,[]): continue
		var client:Dictionary=customers.get_or_add(who,{})
		if client.get(key,{}).get("date",0)==s.day.day: continue
		client[key]={"date":s.day.day,"days":mini(3,familiar(who,key)+1)}

func summary(s)->String:
	if night+1!=s.day.day or sold_ids.is_empty(): return ""
	var first:String=arrivals[sold_ids.keys()[0]]
	var title:String=s.inv.info(first).name
	var same:=sold_ids.keys().all(func(id):return arrivals[id]==first)
	var worked:=sold_ids.keys().any(func(id):return sources.has(id) and sources[id]!=id)
	var subject:="昨夜带回的"+(title if same else "货")
	if worked: subject="昨夜取料做的"+title if same else "昨夜的货和手作"
	var line:="%s卖出 %d 件"%[subject,sold_ids.size()]
	var extra_pay:=0
	for value in premiums.values(): extra_pay+=int(value)
	if not extra_pay: return line+"。"
	if premiums.size()==sold_ids.size():
		return "%s %d 件　%d G（含加价 %d G）"%[subject,sold_ids.size(),night_sales,extra_pay]
	return line+"。其中主柜夜货收 %d G（含加价 %d G）。"%[night_sales,extra_pay]

func dump()->Dictionary:
	return {"night":night,"arrivals":arrivals.duplicate(),"sold_ids":sold_ids.duplicate(),"customers":customers.duplicate(true),
		"sources":sources.duplicate(),"premiums":premiums.duplicate(),"night_sales":night_sales,
		"credited_day":credited_day,"display_pay":display_pay,"lot_pay":lot_pay,"crew_kits":crew_kits}

func restore(data:Variant,s)->bool:
	if not data is Dictionary or not data.has_all(dump().keys()): return false
	if not s.flow.whole(data.night) or data.night<0 or data.night>s.day.day: return false
	for field in ["arrivals","sold_ids","customers","sources","premiums"]:
		if not data[field] is Dictionary: return false
	for field in ["credited_day","display_pay","lot_pay","night_sales","crew_kits"]:
		if not s.flow.whole(data[field]) or data[field]<0: return false
	# 十个来客中仅一人能为整班代买，其余按普通复购上限。
	if data.credited_day>s.day.day or data.lot_pay>9*28+Prices.batch_pay(Prices.SHIFT_MAX) or int(data.lot_pay)%4!=0: return false
	if data.credited_day==0 and (data.lot_pay!=0 or data.display_pay!=0): return false
	if data.crew_kits!=0:
		if data.crew_kits<2 or data.crew_kits>Prices.SHIFT_MAX or data.lot_pay<Prices.batch_pay(int(data.crew_kits)): return false
	if data.night==0 and not data.arrivals.is_empty(): return false
	for id in data.arrivals:
		if not id is String or not s.inv.issued(id) or not data.arrivals[id] is String or s.inv.info(data.arrivals[id]).is_empty(): return false
	for id in data.sold_ids:
		if not data.arrivals.has(id) or data.sold_ids[id]!=true or s.inv.items.has(id) or data.night>=s.day.day: return false
	var seen:={}
	for id in data.sources:
		var source=data.sources[id]
		if not data.arrivals.has(id) or data.arrivals.get(source) not in Goods.CORE or seen.has(source): return false
		seen[source]=true
		var item:Dictionary=s.inv.items.get(id,{})
		if item and item.kind!=data.arrivals[id]: return false
		if id==source:
			if item and (not item.has("landed_from") or item.has("cost")): return false
		else:
			if data.night>=s.day.day or s.inv.items.has(source) or data.sold_ids.has(source): return false
			if item and not item.has("material"): return false
	var minimum:=0
	for id in data.premiums:
		if not data.sold_ids.has(id) or not data.sources.has(id): return false
		if data.premiums[id]!=(RAW_PAY if data.sources[id]==id else MADE_PAY): return false
		minimum+=int(data.premiums[id])+1
	if data.premiums.is_empty()!=(data.night_sales==0) or data.night_sales<minimum or data.night_sales>2147483647: return false
	for who in data.customers:
		if who not in Prices.ERRANDS or not data.customers[who] is Dictionary or data.customers[who].is_empty(): return false
		for kind in data.customers[who]:
			if kind not in Prices.ERRANDS[who]: return false
			var entry=data.customers[who][kind]
			if not entry is Dictionary or not s.flow.whole(entry.get("date")) or not s.flow.whole(entry.get("days")): return false
			if entry.days<1 or entry.days>3 or entry.date<entry.days or entry.date>s.day.day: return false
	credited_day=int(data.credited_day)
	display_pay=int(data.display_pay)
	lot_pay=int(data.lot_pay)
	crew_kits=int(data.crew_kits)
	night=int(data.night)
	arrivals=data.arrivals.duplicate()
	sources=data.sources.duplicate()
	premiums=data.premiums.duplicate()
	night_sales=int(data.night_sales)
	sold_ids=data.sold_ids.duplicate()
	customers=data.customers.duplicate(true)
	return true
