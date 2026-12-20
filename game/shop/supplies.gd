extends RefCounted
## 预付款的归属是运单。跨日只改到货状态，领取事务成功才生成库存。
const Goods=preload("res://pack/consumables.gd")
const Grid=preload("res://pack/grid.gd")
const FREIGHT:=50
const DELIVERY_X:=1351
const DAILY:=12
const INDUSTRIAL:=["cap","energy","tester","tester_basic","tester_pro","test_cell","coil","wire","cell","bulb","scrap_radio","flashlight","lens","kit"]
const STOCK:={"sealed_container":30,"industrial_part":120,"insulation":65,"cracker":6,"paste":12,"soda":14,"nutrition":32,"dinner":45,"vegetable":10,"bottle":12,"card":5,"document":8,"bread":12,"juice":24,"soup":28,"fish":26,"meat":32,"milk":18,
	"water_large":85,"water_small":10,"apple":8,"tester_basic":40,"tester":120,"tester_pro":350,"test_cell":28,
	"meal":10,"water":14,"beef":57,"cup":4,"coffee":27,"flashlight":15,
	"empty_bottle":12,"electronic":65,"pipe":12,"filter":22,"energy":7,"seal":11,"raw":5,
	"metal":4,"wood":3,"screw":2,"cloth":4,"cap":25,"gloves":14,"boots":35,"raincoat":36,
	"grain_seed":12,"leaf_seed":14,"grape_seed":20,"cigar":24,"beer":16,"wax":4,"cord":6,"lens":9,
	"wire":4,"coil":10,"spring":5,"cell":7,"bulb":12,"oilskin":12,"scrap_radio":11,"umbrella":5,"packaging":8,"synthetic":35,"clock":26,"relic":44,"kit":13,"satchel":23,"patch":10}
const LIMIT:=24
const COLUMNS:=10
const ROWS:=24
const SIZE:=Vector2i(COLUMNS,ROWS)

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

const PORT:=["sealed_container","empty_bottle","electronic","meal","water","beef","cup","coffee","cigar","beer","bread","juice","soup","fish","meat","milk","water_large","water_small","apple","dinner","cracker","paste","soda","nutrition","bottle","packaging","synthetic"]

static func update_transit(s) -> void:
	var strike:Dictionary=s.market.events(s.day.day).get("strike",{})
	if not strike: return
	var affected:={}
	for row in s.flow.deliveries:
		if row.kind in PORT and row.eta>=s.day.day and row.eta<=strike.end: affected[row.get("order",row.uid)]=true
	for row in s.flow.deliveries:
		if affected.has(row.get("order",row.uid)): row.eta=strike.end+1

static func arrival(s,kinds:Array=[]) -> int:
	var eta:int=s.day.day+1
	if kinds.any(func(k): return k in INDUSTRIAL): eta+=1
	var strike:Dictionary=s.market.events(s.day.day).get("strike",{})
	if kinds.any(func(k):return k in PORT):
		# A published stoppage affects an order already on the water as well.
		if strike: eta=maxi(strike.end+1,eta)
		if s.day.day in [13,14,15]:
			var announced:Dictionary=s.market.events(eta).get("strike",{})
			if announced: eta=maxi(announced.end+1,eta)
	return eta

static func order(s,kind:String,stamp:int) -> String:
	return checkout(s,[kind],stamp)

static func checkout(s,cart:Array,stamp:int) -> String:
	var f=s.flow
	if f.report or s.away() or f.stage!="trading": return "请在店内订货。"
	if f.rank<2: return "Lv.2 开通供应商。"
	if cart.is_empty(): return "清单是空的。"
	if stamp!=f.supply_serial: return "订购单已更新。"
	if f.deliveries.size()+cart.size()>LIMIT: return "先领取已送达的货物。"
	var total:=FREIGHT
	for kind in cart:
		if not STOCK.has(kind) or not allowed(s,kind) or s.inv.info(kind).is_empty(): return "没有这件商品。"
		if cart.count(kind)>remaining(s,kind): return "超过今日限量。"
		total+=int(STOCK[kind])
	var eta:=arrival(s,cart)
	var rows:=[]
	for kind in cart:
		rows.append({"uid":stamp+rows.size()+1,"order":stamp+1,"eta":eta,"kind":kind,"cost":STOCK[kind]})
	if not _layout(s.inv,rows): return "配送箱空间不足。"
	if not s.day.post(-total,"采购","第 %d 日达"%eta,cart[0] if cart.size()==1 else "",cart.size()): return "金币不足。"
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
	if rot<0 or rot>7: return "请核对物品朝向。"
	var excess:int=s.inv.weight()+s.inv.grams_of(item)-s.inv.limit()
	if excess>0: return "超出 %d 克"%excess
	return s.inv._layout_error(item.kind,"bag",cell,rot,s.inv.occupied("bag","",true))

static func collect(s,uid:int,to_bin:=false,cell:=Vector2i(-1,-1),orientation:=-1) -> String:
	if not delivery_near(s): return "先到配送箱旁。"
	for row in s.flow.deliveries:
		if row.uid!=uid: continue
		if row.eta>s.day.day: return "还没送到。"
		var item:=preview(s,row)
		if to_bin and Goods.factor(item)<=0: return "变质物品不能补货。"
		if to_bin and (not s.inv.can_restock(s,"bag") or not s.inv.stockable(item)): return "此处不能补货。"
		var rot:=Grid.orientation(item)
		var id:=""
		if orientation>=0:
			if to_bin: return "不能手动选择补货格。"
			var error:=can_place(s,item,cell,orientation)
			if error!="": return error+"，货物仍在箱里。"
			id=s.inv._create_item(row.kind,"bag",item.q,item.origin,Vector3i(cell.x,cell.y,orientation))
		else:
			id=s.inv.add_restock(row.kind,item.q,item.origin,rot) if to_bin else s.inv.add(row.kind,"bag",item.q,item.origin,rot)
		if id=="":
			if to_bin: return "售货区放不下，货物仍在箱里。"
			var reason:String=s.inv.room_for(row.kind,"bag")
			return (reason if reason!="" else "背包放不下")+"，货物仍在箱里。"
		s.inv.items[id].cost=item.cost
		if item.has("age"): s.inv.items[id].age=item.age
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

static func _layout(inv,rows:Array) -> bool:
	var boxes:={}
	for row in rows:
		var shape:String=inv.info(row.kind).get("shape","")
		if shape=="": return false
		if not boxes.has(row.order): boxes[row.order]={}
		var taken:Dictionary=boxes[row.order]
		if row.has("x") or row.has("y") or row.has("rot") or row.has("mirror"):
			for key in ["x","y","rot"]:
				if not _whole(row.get(key)): return false
				row[key]=int(row[key])
			if row.rot>3 or row.x>=COLUMNS or row.y>=ROWS or not row.get("mirror",false) is bool: return false
		else:
			var pos:=Grid.first_fit(SIZE,taken,shape)
			if pos.x<0: return false
			row.x=pos.x
			row.y=pos.y
			row.rot=pos.z%4
			if pos.z & 4: row.mirror=true
		var anchor:=Vector2i(row.x,row.y)
		var cells:=Grid.cells(shape,Grid.orientation(row))
		if Grid.check(SIZE,taken,cells,anchor)!="": return false
		for cell in cells: taken[anchor+cell]=row.uid
	return true

static func prepare(s) -> bool:
	return valid(s.flow,s.inv)

static func valid(f,inv) -> bool:
	var seen:={}
	var old_boxes:={}
	var dates:={}
	if f.deliveries.size()>LIMIT: return false
	for row in f.deliveries:
		if not row is Dictionary or not row.has_all(["uid","eta","kind","cost"]): return false
		if not STOCK.has(row.kind): return false
		for key in ["uid","eta","cost"]:
			if not _whole(row[key]) or row[key]<=0: return false
			row[key]=int(row[key])
		if seen.has(row.uid) or row.uid>f.supply_serial: return false
		seen[row.uid]=true
		if not row.has("order"):
			# Old manifests only recorded the delivery date.
			if row.has("x") or row.has("y") or row.has("rot") or row.has("mirror"): return false
			old_boxes[row.eta]=mini(row.uid,old_boxes.get(row.eta,row.uid))
		elif not _whole(row.order) or row.order<1 or row.order>row.uid or not row.has_all(["x","y","rot"]): return false
	for row in f.deliveries:
		row.order=int(row.order) if row.has("order") else old_boxes[row.eta]
		if dates.get(row.order,row.eta)!=row.eta: return false
		dates[row.order]=row.eta
	return _layout(inv,f.deliveries)
