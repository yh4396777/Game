extends RefCounted
## 预付款的归属是运单。跨日只改到货状态，领取事务成功才生成库存。
const STOCK:={"meal":10,"water":14,"beef":57,"cup":4,"coffee":27,"flashlight":15,
	"electronic":38,"pipe":12,"filter":22,"energy":7,"seal":11,"raw":5,
	"metal":4,"wood":3,"screw":2,"cloth":4,"cap":25,"gloves":14,"boots":35,"raincoat":36,
	"grain_seed":12,"leaf_seed":14,"grape_seed":20,"cigar":24,"beer":16,"wax":4,"cord":6,"lens":9,
	"wire":4,"coil":10,"spring":5,"cell":7,"bulb":12,"oilskin":12,"scrap_radio":11,"umbrella":5}
const LIMIT:=24

static func arrival(s) -> int:
	# 港口封航只改新订单的承诺日，已经签收的单据不受影响。
	return 18 if s.day.day in [16,17] else s.day.day+1

static func order(s,kind:String,stamp:int) -> String:
	return checkout(s,[kind],stamp)

static func checkout(s,cart:Array,stamp:int) -> String:
	var f=s.flow
	if s.away() or f.stage!="trading" or s.day.shop=="open": return "歇业时可订货。"
	if f.rank<2: return "Lv.2 开通供应商。"
	if cart.is_empty(): return "清单是空的。"
	if stamp!=f.supply_serial: return "订购单已更新。"
	if f.deliveries.size()+cart.size()>LIMIT: return "先领取已送达的货物。"
	var total:=0
	for kind in cart:
		if not STOCK.has(kind) or s.inv.info(kind).is_empty(): return "没有这件商品。"
		total+=int(STOCK[kind])
	var eta:=arrival(s)
	if not s.day.post(-total,"采购","第 %d 日达"%eta,cart[0] if cart.size()==1 else "",cart.size()): return "金币不足。"
	for kind in cart:
		f.supply_serial+=1
		f.deliveries.append({"uid":f.supply_serial,"eta":eta,"kind":kind,"cost":STOCK[kind]})
	return ""

static func collect(s,uid:int,to_bin:=false) -> String:
	if s.away() or s.level!=1 or absf(s.feet.x-977)>48: return "先到配送箱旁。"
	for row in s.flow.deliveries:
		if row.uid!=uid: continue
		if row.eta>s.day.day: return "还没送到。"
		if to_bin and (not s.inv.can_restock(s,"bag") or not s.inv.stockable(row)): return "此处不能补货。"
		var dest:String=s.inv.SALES_BIN if to_bin else "bag"
		var id:String=s.inv.add(row.kind,dest,50,"港口配送 · #"+str(uid))
		if id=="": return (s.inv.bin_name() if to_bin else "背包")+"放不下，货物仍在箱里。"
		s.inv.items[id].cost=int(row.cost)
		s.flow.deliveries.erase(row)
		return ""
	return "已领取。"

static func valid(f) -> bool:
	var seen:={}
	if f.deliveries.size()>LIMIT: return false
	for row in f.deliveries:
		if not row is Dictionary or not row.has_all(["uid","eta","kind","cost"]): return false
		if not STOCK.has(row.kind): return false
		for value in [row.uid,row.eta,row.cost]:
			if not (value is int or value is float) or value!=int(value) or value<=0: return false
		if seen.has(int(row.uid)) or row.uid>f.supply_serial: return false
		seen[int(row.uid)]=true
	return true
