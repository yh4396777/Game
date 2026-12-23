extends RefCounted
## 夜探按货号记账，复购按买家与实际收下的品类记账。只留最近一趟的实物明细。
const Prices=preload("res://shop/street_prices.gd")
var night:=0
var arrivals:={}
var sold_ids:={}
var customers:={}
var credited_day:=0
var display_pay:=0
var lot_pay:=0

# 只归因已经收进柜台的货款。预览、撤回选货和送样均不计入。
func credit(day:int,display:int,lot:int)->void:
	if credited_day!=day:
		credited_day=day
		display_pay=0
		lot_pay=0
	display_pay+=display
	lot_pay+=lot

func extra(day:int)->String:
	if day!=credited_day: return ""
	var sources:=PackedStringArray()
	if display_pay: sources.append("主柜陈列 %d G"%display_pay)
	if lot_pay: sources.append("熟客凑单 %d G"%lot_pay)
	if not sources: return ""
	return "其中加价　"+"　".join(sources)

func landed(s,success:bool)->void:
	night=s.day.day
	arrivals.clear()
	sold_ids.clear()
	if not success: return
	for item in s.inv.pending_loot():
		arrivals[item.id]=item.kind

func new_stock(item:Dictionary,day:int)->bool:
	return night+1==day and arrivals.get(item.id)==item.kind and not sold_ids.has(item.id)

func familiar(id:String,kind:String)->int:
	return int(customers.get(id,{}).get(kind,{}).get("days",0))

func sold(s,guest:Dictionary,items:Array)->void:
	for item in items:
		if new_stock(item,s.day.day): sold_ids[item.id]=true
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
	if sold_ids.size()==1: return "昨夜带回的%s，今天卖出了一件。"%title
	if sold_ids.keys().all(func(id):return arrivals[id]==first):
		return "昨夜带回的%s，今天卖出了 %d 件。"%[title,sold_ids.size()]
	return "昨夜带回的货，今天卖出了 %d 件。"%sold_ids.size()

func dump()->Dictionary:
	return {"night":night,"arrivals":arrivals.duplicate(),"sold_ids":sold_ids.duplicate(),"customers":customers.duplicate(true),
		"credited_day":credited_day,"display_pay":display_pay,"lot_pay":lot_pay}

func restore(data:Variant,s)->bool:
	if not data is Dictionary or not data.has_all(dump().keys()): return false
	if not s.flow.whole(data.night) or data.night<0 or data.night>s.day.day: return false
	for field in ["arrivals","sold_ids","customers"]:
		if not data[field] is Dictionary: return false
	for field in ["credited_day","display_pay","lot_pay"]:
		if not s.flow.whole(data[field]) or data[field]<0: return false
	if data.credited_day>s.day.day or data.lot_pay>280 or int(data.lot_pay)%4!=0: return false
	if data.credited_day==0 and (data.lot_pay!=0 or data.display_pay!=0): return false
	if data.night==0 and not data.arrivals.is_empty(): return false
	for id in data.arrivals:
		if not id is String or not s.inv.issued(id) or not data.arrivals[id] is String or s.inv.info(data.arrivals[id]).is_empty(): return false
	for id in data.sold_ids:
		if not data.arrivals.has(id) or data.sold_ids[id]!=true or s.inv.items.has(id) or data.night>=s.day.day: return false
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
	night=int(data.night)
	arrivals=data.arrivals.duplicate()
	sold_ids=data.sold_ids.duplicate()
	customers=data.customers.duplicate(true)
	return true
