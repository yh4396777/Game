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
	return {"day":s.day.day,"seed":s.draw_seed,"q":80 if first else GRADES[grade],
		"ask":s.bench.OFFERS.radio[1] if first else ASKS[grade],"fault":PARTS[roll%3]}

static func machine(offer:Dictionary,id:String,price:int)->Dictionary:
	var d:=Device.make({"id":id,"kind":"scrap_radio","q":offer.q,"cost":price,"origin":"旧磅房 · 城南旧货行"})
	for slot in PARTS: d.parts[slot].broken=slot==offer.fault
	return d

static func available(s)->bool:
	return s.bench.bought.get("radio",0)!=s.day.day and s.bench.radio_refused!=s.day.day

# 货主按实际坏件决定底价。玩家只写金额，不必替货主勾选零件。
static func minimum(s,row:Dictionary)->int:
	return int(row.ask)-int(s.bench.OFFERS[row.fault][1])

static func buy(s,quoted:Dictionary={},amount:=-1,preview:Dictionary={})->String:
	var b=s.bench
	if not s.flow.modern or s.flow.stage!="trading" or not b.available(s) or s.flow.report or s.ending: return "歇业时再谈。"
	if not available(s): return "今天那台已经不在了。"
	if b.rack.size()>=b.RACK: return "工位满了，先收起一台装好的机器。"
	var row:=lot(s)
	var pay:int=amount
	if quoted.is_empty() and amount==-1 and preview.is_empty():
		pay=row.ask
	elif quoted!=row: return "换过货了，再试试这台。"
	if pay<1 or pay>row.ask: return "在签上写个不超过开价的数。"
	if pay>s.day.cash: return "还差 %d G。"%(pay-s.day.cash)
	# 验货时只允许动外面的旋钮和波段键。没按过开关的档位不补记。
	if not preview.is_empty():
		var fresh:=machine(row,"sample",row.ask)
		if not preview.get("tests") is Dictionary or not preview.get("freq") is int or preview.freq<880 or preview.freq>1080:
			return "再试试这台。"
		fresh.freq=preview.freq
		fresh.view=preview.get("view")
		for key in preview.tests:
			if key not in ["0","1"]: return "再试试这台。"
			Device.listen(fresh,int(key))
		if fresh!=preview: return "这台的机件换过了，重新看看。"
	if pay<minimum(s,row):
		b.radio_refused=s.day.day
		b._note(s,"旧货行嫌 %d G 太低，收走了旧磅房那台机子。没付钱。"%pay)
		return ""
	if not s.day.post(-pay,"采购",b.offer_name(s,"radio"),"scrap_radio",1): return "钱不够了。"
	var id:String=s.inv.issue()
	b.rack[id]=machine(row,id,pay)
	if not preview.is_empty():
		b.rack[id].tests=preview.tests.duplicate()
		b.rack[id].freq=preview.freq
	b.bought.radio=s.day.day
	if pay<row.ask: b._note(s,"旧磅房的收音机，开价 %d G，谈到 %d G。"%[row.ask,pay])
	return ""
