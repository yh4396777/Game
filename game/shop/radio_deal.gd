extends RefCounted
## 旧磅房一天一台。取样和交割看同一件货，试音不占物品号或工位。
const Device=preload("res://shop/device.gd")
const PARTS:=["plug","speaker","board"]
const GRADES:=[48,63,82,96]
const ASKS:=[20,30,46,69]

static func lot(s)->Dictionary:
	var roll:=posmod(hash(["旧磅房",s.draw_seed,s.day.day]),12)
	var grade:=roll/3
	var first:bool=not s.bench.bought.has("radio")
	return {"day":s.day.day,"q":80 if first else GRADES[grade],
		"ask":s.bench.OFFERS.radio[1] if first else ASKS[grade],"fault":PARTS[roll%3]}

static func machine(offer:Dictionary,id:String,price:int)->Dictionary:
	var d:=Device.make({"id":id,"kind":"scrap_radio","q":offer.q,"cost":price,"origin":"旧磅房 · 城南旧货行"})
	for slot in PARTS: d.parts[slot].broken=slot==offer.fault
	return d

static func available(s)->bool:
	return s.bench.bought.get("radio",0)!=s.day.day and s.bench.radio_refused!=s.day.day

static func price(s,part:String)->int:
	if part not in PARTS: return 0
	return int(lot(s).ask)-int(s.bench.OFFERS[part][1])

static func ticket(s,part:String)->String:
	var row:=lot(s)
	return "%s:%d:%d:%d"%[part,row.day,row.q,price(s,part)]

static func buy(s,bid:="")->String:
	var b=s.bench
	if not s.flow.modern or s.flow.stage!="trading" or not b.available(s) or s.flow.report or s.ending: return "歇业时再谈。"
	if not available(s): return "今天那台已经不在了。"
	if b.rack.size()>=b.RACK: return "工位满了，先收起一台装好的机器。"
	var row:=lot(s)
	var pay:int=row.ask
	if bid!="":
		var part:=bid.get_slice(":",0)
		if part not in PARTS or ticket(s,part)!=bid: return "换过货了，再试试这台。"
		pay=price(s,part)
	if pay>s.day.cash: return "还差 %d G。"%(pay-s.day.cash)
	if pay<price(s,row.fault):
		b.radio_refused=s.day.day
		b._note(s,"旧货行嫌 %d G 太低，收走了旧磅房那台机子。没付钱。"%pay)
		return ""
	if not s.day.post(-pay,"采购",b.offer_name(s,"radio"),"scrap_radio",1): return "钱不够了。"
	var id:String=s.inv.issue()
	b.rack[id]=machine(row,id,pay)
	if bid!="": Device.listen(b.rack[id],0)
	b.bought.radio=s.day.day
	if bid!="": b._note(s,"旧磅房的收音机，开价 %d G，谈到 %d G。"%[row.ask,pay])
	return ""
