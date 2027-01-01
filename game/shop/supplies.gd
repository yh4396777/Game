extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## 预付款的归属是运单。跨日只改到货状态，领取事务成功才生成库存。
const Goods=preload("res://pack/consumables.gd")
const Grid=preload("res://pack/grid.gd")
const FREIGHT:=50
const DELIVERY_X:=1351
const DAILY:=12
const INDUSTRIAL:=["cap","energy","tester","tester_basic","tester_pro","test_cell","coil","wire","cell","bulb","scrap_radio","flashlight","lens","kit"]
const STOCK:={"sealed_container":30,"industrial_part":120,"insulation":65,"cracker":6,"paste":12,"soda":14,"nutrition":32,"dinner":45,"vegetable":10,"bottle":12,"card":5,"document":8,"bread":12,"juice":24,"soup":28,"fish":26,"meat":32,"milk":18,
	"water_large":85,"water_small":10,"apple":8,"tester_basic":40,"tester":120,"tester_pro":350,"test_cell":28,
	"meal":10,"water":9,"beef":57,"cup":4,"coffee":27,"flashlight":15,
	"empty_bottle":12,"electronic":65,"pipe":12,"filter":22,"energy":7,"seal":11,"raw":5,
	"metal":4,"wood":3,"screw":2,"cloth":4,"cap":25,"gloves":14,"boots":35,"raincoat":36,
	"grain_seed":12,"leaf_seed":14,"grape_seed":20,"cigar":24,"beer":16,"wax":4,"cord":6,"lens":9,
	"wire":4,"coil":10,"spring":5,"cell":7,"bulb":12,"oilskin":12,"scrap_radio":11,"umbrella":5,"packaging":8,"synthetic":35,"clock":26,"relic":44,"kit":13,"satchel":23,"patch":10}
const LIMIT:=24
const COLUMNS:=10
const ROWS:=24
const SIZE:=Vector2i(COLUMNS,ROWS)

# 旧街摊只送现货。按每种实物分别记当天已进数量，不占港口运单或配额。
const LOCAL:={
	"water":{"cost":10,"limit":4},
	"meal":{"cost":10,"limit":2},
	"bread":{"cost":12,"limit":1},
	"cup":{"cost":4,"limit":1},
	"peach":{"cost":19,"limit":2},
	"coffee":{"cost":54,"limit":3}
}
const DOCK_GOODS:=["peach","coffee"]

static func dock_stock(s)->bool:
	return s.flow.flags.has("sign") and s.flow.stage=="trading"

static func local_rows(s,dock:bool)->Array:
	if dock and dock_stock(s): return DOCK_GOODS.duplicate()
	return LOCAL.keys().filter(func(k):return k not in DOCK_GOODS)

static func local_open(s) -> bool:
	return s.flow.modern and s.flow.stage=="trading" and not s.away() and s.day.shop!="open" and not s.flow.report and not s.ending

static func local_left(s,kind:String) -> int:
	if not LOCAL.has(kind) or (kind in DOCK_GOODS and not dock_stock(s)): return 0
	if kind=="coffee": return LOCAL.coffee.limit-int(s.flow.flags.get("dock_coffee",0))
	var bought:Dictionary=s.flow.flags.get("local_purchases",{})
	var used:int=int(bought.get(kind,0)) if bought.get("day")==s.day.day else 0
	return LOCAL[kind].limit-used

static func stock_bin(s,kind:String,q:=50,orientation:=0) -> String:
	# 和 add_restock 按同一个柜序、堆叠规则找空位。报价时不发物品号，也不占格。
	var item:={"kind":kind,"q":q,"rot":orientation%4}
	if orientation & 4: item.mirror=true
	for loc in s.inv.restock_bins(kind):
		if s.inv._stock_slot(item,loc).x>=0: return loc
	return ""

static func private_bins(s) -> bool:
	return s.inv.sale_locations(true).size()>s.inv.sale_locations().size()

static func title(s,kind:String) -> String:
	if kind in ["water","water_small","water_large"]:
		return "瓶装水 %d mL"%Goods.BOTTLES[kind][0]
	return s.inv.info(kind).name

static func local_buy(s,kind:String,date:int,left:int,receipt:Dictionary={}) -> String:
	if not local_open(s): return "回店歇业后再进货。"
	if not LOCAL.has(kind) or date!=s.day.day or left!=local_left(s,kind): return "摊上的货换过了，再挑一次。"
	if left<=0: return "今天这份卖完了。"
	var cost:int=LOCAL[kind].cost
	if s.day.cash<cost: return "还差 %d G。"%(cost-s.day.cash)
	# 只有找到可用的售货柜才创建实物。余量、进价与现金在同一次操作中落账。
	var uid:String=s.inv.add_restock(kind,50,"旧街摊")
	if uid=="": return "到理货台把副柜恢复售货。" if private_bins(s) else "副柜放不下，先卖掉一些存货。"
	s.inv.items[uid].cost=cost
	if kind=="water": s.inv.items[uid].proof=1
	s.day.post(-cost,"采购","旧街摊",kind,1)
	var flags:Dictionary=s.flow.flags
	if flags.get("local_purchases",{}).get("day")!=date: flags.local_purchases={"day":date}
	if kind=="coffee": flags.dock_coffee=LOCAL.coffee.limit-left+1
	else: flags.local_purchases[kind]=LOCAL[kind].limit-left+1
	receipt.uid=uid
	return ""

const INSPECTED:=["satchel","bulb","coil","cell","cloth"]
const SPECIAL:=["clock","relic"]

static func allowed(s,kind:String) -> bool:
	return kind not in SPECIAL or s.flow.rank>=4 and s.flow.flags.has("port")

static func remaining(s,kind:String) -> int:
	if not allowed(s,kind): return 0
	var history:Dictionary=s.flow.flags.get("purchases",{})
	var quota:=3 if kind in INDUSTRIAL and s.market.events(s.day.day).has("shutdown") else DAILY
	if kind in SPECIAL: quota=1
	if history.get("day")!=s.day.day: return quota
	return maxi(0,quota-int(history.get(kind,0)))

static func add_error(s,basket:Array,kind:String) -> String:
	if not local_open(s) or s.flow.rank<2: return "歇业时再订货。"
	if not STOCK.has(kind) or not allowed(s,kind): return "供货单上没有这件货。"
	if basket.count(kind)>=remaining(s,kind): return "这件货今天不能再订了。"
	if basket.size()+s.flow.deliveries.size()>=LIMIT:
		return limit_hint(s)
	return ""

static func limit_hint(s) -> String:
	if s.flow.deliveries.size()<LIMIT: return "清单已满，先删一件。"
	var first:int=s.flow.deliveries[0].eta
	for row in s.flow.deliveries: first=mini(first,row.eta)
	if first<=s.day.day: return "配送箱已满，先领到货。"
	return "配送箱已订满，预计%s能取货。"%Relative.when(first,s.day.day)

const PORT:=["sealed_container","empty_bottle","electronic","meal","water","beef","cup","coffee","cigar","beer","bread","juice","soup","fish","meat","milk","water_large","water_small","apple","dinner","cracker","paste","soda","nutrition","bottle","packaging","synthetic"]

static func update_transit(s) -> void:
	var strike:Dictionary=s.market.events(s.day.day).get("strike",{})
	if not strike: return
	var affected:={}
	for row in s.flow.deliveries:
		if row.kind in PORT and row.eta>=s.day.day and row.eta<=strike.end: affected[row.order]=true
	for row in s.flow.deliveries:
		if affected.has(row.order): row.eta=strike.end+1

static func arrival(s,kinds:Array=[]) -> int:
	var eta:int=s.day.day+1
	if kinds.any(func(k): return k in INDUSTRIAL): eta+=1
	var strike:Dictionary=s.market.events(s.day.day).get("strike",{})
	if kinds.any(func(k):return k in PORT):
		# 合单只走一趟。按实际到港日核对首月和之后的停工日历。
		if strike: eta=maxi(strike.end+1,eta)
		var announced:Dictionary=s.market.events(eta).get("strike",{})
		if announced: eta=announced.end+1
	return eta

static func order(s,kind:String,stamp:int) -> String:
	return checkout(s,[kind],stamp)

static func cart_error(s,cart:Array) -> String:
	if not local_open(s): return "回店歇业后再订货。"
	if s.flow.rank<2: return "店铺升到二级再找批发商。"
	if cart.is_empty(): return "清单是空的。"
	if s.flow.deliveries.size()+cart.size()>LIMIT: return limit_hint(s)
	for kind in cart:
		if not STOCK.has(kind) or not allowed(s,kind) or s.inv.info(kind).is_empty(): return "供货单上找不到这件货。"
		var excess:int=cart.count(kind)-remaining(s,kind)
		if excess>0: return "%s超限，减 %d 件。"%[s.inv.info(kind).name,excess]
	return ""

static func cost(cart:Array) -> int:
	var sum:=0
	for kind in cart: sum+=int(STOCK[kind])
	return sum

static func checkout(s,cart:Array,stamp:int) -> String:
	var f=s.flow
	if stamp!=f.supply_serial: return "请再看一眼清单，这次没扣钱。"
	var issue:=cart_error(s,cart)
	if issue!="": return issue
	var total:=cost(cart)+FREIGHT
	if s.day.cash<total: return "还差 %d G。"%(total-s.day.cash)
	var eta:=arrival(s,cart)
	var rows:=[]
	for kind in cart:
		rows.append({"uid":stamp+rows.size()+1,"order":stamp+1,"eta":eta,"kind":kind,"cost":STOCK[kind]})
	if not _layout(s.inv,rows,true): return "配送箱空间不足。"
	if not s.day.post(-total,"采购","送至一楼配送箱",cart[0] if cart.size()==1 else "",cart.size()): return "金币不足。"
	if f.flags.get("purchases",{}).get("day")!=s.day.day: f.flags.purchases={"day":s.day.day}
	for kind in cart:
		f.flags.purchases[kind]=int(f.flags.purchases.get(kind,0))+1
	f.supply_serial+=rows.size()
	f.deliveries.append_array(rows)
	return ""

static func preview(s,row:Dictionary) -> Dictionary:
	# A manifest entry has no inventory UID until the player takes it.
	var item:={"id":"parcel_%d"%int(row.uid),"kind":row.kind,"q":60 if row.kind in INSPECTED else 50,"cost":int(row.cost),
		"origin":"港口配送 · #%d"%int(row.uid),"loc":"delivery","home":"",
		"x":int(row.get("x",0)),"y":int(row.get("y",0)),"rot":int(row.get("rot",0))}
	if row.get("mirror",false): item.mirror=true
	Goods.fresh(item)
	if item.has("age"):
		var nights:=maxi(0,s.day.day-int(row.eta))
		item.age=mini(Goods.LIFE,nights*int(Goods.LIFE/float(Goods.NIGHTS[row.kind][0])))
	return item

static func delivery_near(s) -> bool:
	return not s.away() and s.level==1 and absf(s.feet.x-DELIVERY_X)<=47 and s.feet.x>=1310

static func can_place(s,item:Dictionary,cell:Vector2i,rot:int) -> String:
	if not delivery_near(s): return "先到配送箱旁。"
	if rot<0 or rot>7: return "转个方向再放。"
	var excess:int=s.inv.weight()+s.inv.grams_of(item)-s.inv.limit()
	if excess>0: return "超出 %d 克"%excess
	return s.inv._layout_error(item.kind,"bag",cell,rot,s.inv.occupied("bag","",true))

static func collect(s,uid:int,to_bin:=false,cell:=Vector2i(-1,-1),orientation:=-1) -> String:
	if not delivery_near(s): return "先到配送箱旁。"
	for row in s.flow.deliveries:
		if row.uid!=uid: continue
		if row.eta>s.day.day: return "还没送到。"
		var item:=preview(s,row)
		if to_bin and Goods.factor(item)<=0: return "货已变质，只能装包。"
		if to_bin and (not s.inv.can_restock(s,"bag") or not s.inv.stockable(item)): return "这件货上不了柜，先装进包里。"
		var rot:=Grid.orientation(item)
		var id:=""
		if orientation>=0:
			if to_bin: return "上柜时会自动找空位。"
			var error:=can_place(s,item,cell,orientation)
			if error!="": return error+"，货物仍在箱里。"
			id=s.inv._create_item(row.kind,"bag",item.q,item.origin,Vector3i(cell.x,cell.y,orientation))
		else:
			id=s.inv.add_restock(row.kind,item.q,item.origin,rot) if to_bin else s.inv.add(row.kind,"bag",item.q,item.origin,rot)
		if id=="":
			if to_bin:
				if s.inv.room_for(row.kind,"bag")=="": return "副柜放不下，改装随身包。"
				return "包和副柜都放不下，先腾位置。"
			if s.inv.can_restock(s,"bag") and s.inv.stockable(item) and stock_bin(s,row.kind,item.q,rot)!="":
				return "随身包装不下，改放售货柜。"
			var reason:String=s.inv.room_for(row.kind,"bag")
			return (reason if reason!="" else "背包放不下")+"，货物仍在箱里。"
		s.inv.items[id].cost=item.cost
		if item.has("age"): s.inv.items[id].age=item.age
		if s.flow.deliveries.size()==s.flow.supply_serial and not s.flow.flags.get("port",false):
			s.day.record("金燕子送货单 · 回单背面有几家商号的分机，南堤托运是 05。")
		s.flow.deliveries.erase(row)
		return ""
	return "已领取。"

static func collect_many(s,ids:Array,stock:bool) -> Dictionary:
	var seen:={}
	var moved:=0
	var reason:=""
	for uid in ids:
		if not _whole(uid) or seen.has(int(uid)): continue
		seen[int(uid)]=true
		var error:=collect(s,int(uid),stock)
		if error=="": moved+=1
		elif reason=="": reason=error
	return {"moved":moved,"remaining":seen.size()-moved,"reason":reason}

static func _whole(n) -> bool:
	return (n is int or n is float) and is_finite(n) and n>=0 and int(n)==n

static func _layout(inv,rows:Array,packing:=false) -> bool:
	var boxes:={}
	for row in rows:
		var shape:String=inv.info(row.kind).get("shape","")
		if shape=="": return false
		if not boxes.has(row.order): boxes[row.order]={}
		var taken:Dictionary=boxes[row.order]
		if packing:
			var pos:=Grid.first_fit(SIZE,taken,shape)
			if pos.x<0: return false
			row.x=pos.x
			row.y=pos.y
			row.rot=pos.z%4
			if pos.z & 4: row.mirror=true
		else:
			for key in ["x","y","rot"]:
				if not _whole(row.get(key)): return false
				row[key]=int(row[key])
			if row.rot>3 or row.x>=COLUMNS or row.y>=ROWS or not row.get("mirror",false) is bool: return false
		var anchor:=Vector2i(row.x,row.y)
		var cells:=Grid.cells(shape,Grid.orientation(row))
		if Grid.check(SIZE,taken,cells,anchor)!="": return false
		for cell in cells: taken[anchor+cell]=row.uid
	return true

static func prepare(s) -> bool:
	return valid(s.flow,s.inv)

static func valid(f,inv) -> bool:
	if f.flags.has("dock_coffee"):
		var count=f.flags.dock_coffee
		if not _whole(count) or count<1 or count>LOCAL.coffee.limit or not f.flags.has("sign"): return false
	var bought=f.flags.get("local_purchases",{})
	if not bought is Dictionary: return false
	for key in bought:
		if not _whole(bought[key]) or key=="coffee" or (key=="peach" and not f.flags.has("sign")): return false
		if key!="day" and (not LOCAL.has(key) or bought[key]>LOCAL[key].limit): return false
	if bought and bought.get("day",0)<1: return false
	var seen:={}
	var dates:={}
	if f.deliveries.size()>LIMIT: return false
	for row in f.deliveries:
		if not row is Dictionary or not row.has_all(["uid","order","eta","kind","cost"]): return false
		if not STOCK.has(row.kind): return false
		for key in ["uid","order","eta","cost"]:
			if not _whole(row[key]) or row[key]<=0: return false
			row[key]=int(row[key])
		if seen.has(row.uid) or row.uid>f.supply_serial: return false
		seen[row.uid]=true
		if row.order>row.uid: return false
		if dates.get(row.order,row.eta)!=row.eta: return false
		dates[row.order]=row.eta
	return _layout(inv,f.deliveries)
