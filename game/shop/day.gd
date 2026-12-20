extends RefCounted
## World time advances only through commands. Customer and expedition clocks are independent.

var event_driven:=false
var day := 1
var hour := 7
var pressure := 0
var cash := 60
var rep := 50
var shop := "fresh"
var raid := "fresh"
var sign := false
var waterworks := false
var made := false
var temperature := 14
var exposure := -1
var outside := 10
var scarce := false
var log: Array = []
var receipts: Array = []
var demand := ""


## Cash changes at the point of transfer. The selling price of an unfulfilled
## contract and the carrying cost of owned stock are never posted to cash.
func post(amount: int, category: String, name: String, kind := "", qty := 0, basis := 0, gross := 0) -> bool:
	if cash+amount<0: return false
	if amount==0 and gross==0: return true
	cash+=amount
	receipts.append({"category":category,"hour":hour,"name":name,"amount":amount,"balance":cash,
		"kind":kind,"qty":qty,"basis":basis,"gross":gross})
	return true


static func valid_receipts(rows: Array,inv) -> bool:
	var prior := -1
	for row in rows:
		if not row is Dictionary: return false
		for attr in ["category","name","kind"]:
			if not row.get(attr) is String: return false
		if row.kind!="" and inv.info(row.kind).is_empty(): return false
		for attr in ["hour","amount","balance","qty","basis","gross"]:
			var n = row.get(attr)
			if not (n is float or n is int) or int(n)!=n: return false
			if attr!="amount" and n<0: return false
		if row.hour<7 or row.hour>22: return false
		if row.gross and (row.kind=="" or not row.qty): return false
		if prior>=0 and prior+int(row.amount)!=row.balance: return false
		prior=int(row.balance)
	return true


func record(entry: String) -> void:
	log.append("第%d日 · %s" % [day, entry])
	if log.size() > 24:
		log.pop_front()


func days_left(inv) -> int:
	return mini(inv.count_kind("meal"), inv.count_kind("water"))


func advance_hour() -> void:
	_set_hour(hour + 1)


func hour_after_work() -> int:
	return _clock(hour + 1)


func misses_opening() -> bool:
	return not event_driven and shop == "fresh" and hour_after_work() >= 12


func _clock(target: int) -> int:
	# 开业前最多推进到 11 点。未离店时预留晚间外出的时段。
	if event_driven: return mini(target,11 if shop=="fresh" else (21 if raid=="fresh" else 22))
	return target


func _set_hour(target: int) -> void:
	hour = _clock(target)
	if event_driven: return
	if hour >= 12 and shop == "fresh":
		shop = "missed"
	if hour >= 22 and raid == "fresh":
		raid = "missed"


func wait_until(target: int) -> String:
	if event_driven: return "按事件推进钟点，到床边才能结束这一天。"
	if pressure >= 5:
		return "店主已经撤离。"
	if shop == "open" or raid == "away":
		return "营业或外出期间不能等待。"
	if target not in [12, 18, 22] or target <= hour:
		return "请选择今天稍后的时段。"
	_set_hour(target)
	return ""


func _consume(inv, kind: String) -> bool:
	# Preserve higher grades. Prefer the kitchen at equal quality.
	var choice: Dictionary = {}
	for item in inv.owned():
		if item.kind != kind or item.get("order","")!="":
			continue
		if choice.is_empty() or item.q < choice.q or (
			item.q == choice.q and item.loc == "kitchen" and choice.loc != "kitchen"
		):
			choice = item
	if choice.is_empty():
		return false
	inv.remove(choice.id)
	return true


# Shared with both sleep screens. Preview never spends medicine or the weekly rescue.
func night_pressure(inv,industry,ate:bool,drank:bool,commit:=false)->int:
	var missing:=int(not ate)+int(not drank)
	var value:=maxi(0,pressure-1) if not missing else pressure+missing
	if industry: value=maxi(0,value-industry.recovery(inv,ate and drank,commit))
	value=mini(5,value+int(temperature<10))
	if value==5 and industry and industry.rescue(day,commit):
		if commit: record("林岚赶来值夜，争取到一晚喘息。")
		return 4
	return value


func settle(inv, industry=null,use_can := false, shared_supper:=false) -> String:
	if pressure >= 5:
		return "店主已经撤离。"
	if hour != 22 or shop == "open" or raid == "away":
		return "请在 22:00 回店后结算。"
	if event_driven:
		day+=1
		hour=7
		shop="fresh"
		raid="fresh"
		made=false
		return ""
	var ate := _consume(inv, "beef" if use_can else "meal")
	var drank := _consume(inv, "water")
	if shared_supper:
		ate=true
		drank=true
	var previous := pressure
	pressure = night_pressure(inv,industry,ate,drank,true)
	record("夜结 · %s，%s%s · 压力 %d → %d" % [
		"用餐" if ate else "缺餐", "饮水" if drank else "缺水",
		"，室温过低" if temperature < 10 else "", previous, pressure
	])
	if pressure < 5:
		day += 1
		hour = 7
		shop = "fresh"
		raid = "fresh"
		made = false
	return ""


func dump() -> Dictionary:
	return {
		"day": day, "hour": hour, "pressure": pressure, "cash": cash, "rep": rep,
		"shop": shop, "raid": raid, "sign": sign, "waterworks": waterworks,
		"receipts":receipts.duplicate(true),"demand":demand,
		"scarce":scarce,"outside":outside, "exposure":exposure, "made": made, "temperature": temperature, "log": log.duplicate()
	}


func restore(data: Dictionary) -> void:
	day = int(data.day)
	hour = int(data.hour)
	pressure = int(data.pressure)
	cash = int(data.cash)
	rep = int(data.rep)
	shop = data.shop
	raid = data.raid
	sign = data.sign
	waterworks = data.waterworks
	made = data.made
	temperature = int(data.temperature)
	scarce = data.get("scarce",false)
	outside = int(data.get("outside",temperature-4))
	exposure = int(data.get("exposure",2 if sign else 0))
	log = data.log.duplicate()
	receipts = data.get("receipts",[]).duplicate(true)
	demand = data.get("demand","")
