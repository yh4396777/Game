extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## Owns permanent plans, construction permissions and installed/stored machines.
## Draft IDs stay in the panel. No inventory leaves the bag until a commit succeeds.
const Climate=preload("res://world/climate.gd")
const SUN_CROPS:=["grain","grape"]
const SUN_QUALITY:=3
const MAX_BASIS:=2147483647
const Goods=preload("res://pack/consumables.gd")
const Catalog = preload("res://shop/facility_catalog.gd")
const Inventory = preload("res://pack/inventory.gd")
const Decor = preload("res://shop/decor.gd")
const Sites = preload("res://shop/placement.gd")
const PLANS = Catalog.PLANS
const EXTRA = Catalog.EXTRA
const Paths = preload("res://shop/facility_paths.gd")
const Fluid = preload("res://shop/facility_fluid.gd")
const Supply = preload("res://shop/supplies.gd")
const Craft=preload("res://shop/handcraft.gd")
const Landed=preload("res://shop/landed_goods.gd")
const Display=preload("res://shop/facility_display.gd")
const Production=preload("res://shop/production_flow.gd")
var production:=Production.new()
var shelf_labels:={}
var fixed_levels := {"till":1,"shelf":1}
var known := {}
var expansions := {}
var units := {}
var tracked := ""
var serial := 0
## The operator position is transient. Loading a game always starts back inside.
var roof_station := 0

static func _gutter() -> Dictionary:
	return {"plan":"rain","name":"屋顶集雨槽","tier":1,"x":Catalog.GUTTER_X,"level":4,"dir":1,"mirror":false,"batch":{}}

func roof_device() -> String:
	for id in units:
		if units[id].level==4 and id!="intake": return id
	return ""

func source(s,key:String) -> String:
	if not PLANS.has(key) or known.has(key) or s.shop_level()<PLANS[key][1]: return ""
	if key=="test_station" and s.inv.owned().any(func(item):return item.kind=="lab_record" and item.home==""): return "停电记录"
	if key=="packer" and s.flow.flags.has_all(["reply","port"]) and s.flow.flags.get("asked_port",false): return "港口供货人"
	return ""

func redeem(s,key:String) -> String:
	if s.flow.report: return "先看完今天的账。"
	if s.away() or s.flow.stage!="trading": return "回店后再领图纸。"
	var origin:=source(s,key)
	if origin=="":
		if known.has(key): return "这张图纸已经收好了。"
		return "这张图纸还领不到。"
	known[key]=true
	s.day.record("%s · 收到%s图纸"%[origin,PLANS[key][0]])
	return ""

func buy(s, key:String, expansion:=false) -> String:
	var book:Dictionary=EXTRA if expansion else PLANS
	var target:Dictionary=expansions if expansion else known
	if s.flow.report: return "先看完今天的账。"
	if key=="tailor" or not book.has(key): return "这张图纸已经停售。"
	if target.has(key): return "这里已经扩建过了。" if expansion else "这张图纸已经收好了。"
	if s.away(): return "回店再买。"
	if expansion and s.day.shop=="open": return "打烊后才能动工。"
	var entry:Array=book[key]
	if expansion and key=="roof":
		for decoration in s.installs.get("decor",{}):
			var record:Dictionary=s.installs.decor[decoration]
			if record.level==2 and Catalog.LADDER.intersects(Decor.box(decoration,record.x,2)): return "先挪开二楼东窗边的装饰。"
	if expansion and entry[3]!="" and not expansions.has(entry[3]): return "先把"+EXTRA[entry[3]][0]+"建好。"
	if s.shop_level()<entry[1]: return "店铺得先升到 %d 级。"%entry[1]
	if not expansion and source(s,key)!="": return "这张图纸可以免费领。"
	var title:String=entry[0]+("" if expansion else "蓝图")
	if not s.day.post(-entry[2],"build",title): return "还差 %d G。"%(entry[2]-s.day.cash)
	target[key]=true
	if expansion and key=="roof": units.intake=_gutter()
	s.day.record("购入"+title)
	return ""

static func material_error(item:Dictionary,manual:=true) -> String:
	if item.get("loc")!="bag" or item.get("home","")!="": return "先把这份材料装进背包。"
	if not manual and Landed.special_oilskin(item): return "要用蓝印油布，得亲手选。"
	if Goods.factor(item)<=0: return "这份已经变质，换一份新鲜的。"
	if item.get("liquid")=="water" and (item.ml!=500 or item.capacity!=500): return "换一整瓶 500 mL 的水。"
	if not manual and (item.get("marked",false) or item.get("personal",false) or item.get("order","")!="" or item.get("order_tags",[])):
		return "这份留过记号，先换一份。"
	return ""

static func ingredient(kind:String,need:Dictionary) -> String:
	# Steam-distilled water can directly supply a drinking-water ingredient.
	if kind=="distilled" and need.has("water"): return "water"
	return kind

static func reserved(s,item:Dictionary) -> bool:
	return item.id in s.inv.equipped.values() or s.trade.held_for(item.id)!=""

func available(s, need:Dictionary,manual:=false) -> Array:
	var result:=[]
	var left:=need.duplicate()
	for item in s.inv.list_at("bag"):
		var kind:=ingredient(item.kind,need)
		if left.get(kind,0)<=0 or material_error(item,manual)!="": continue
		if not manual and reserved(s,item): continue
		result.append(item.id)
		left[kind]-=1
	return result

func outstanding(s, need:Dictionary, ids:Array) -> Dictionary:
	var left:=need.duplicate()
	var seen:={}
	for id in ids:
		var item:Dictionary=s.inv.items.get(id,{})
		if seen.has(id) or material_error(item)!="": continue
		seen[id]=true
		var kind:=ingredient(item.kind,need)
		if left.has(kind):
			left[kind]-=1
			if left[kind]<=0: left.erase(kind)
	return left

func tracked_hint(s, kind:String) -> String:
	if not known.has(tracked): return s.local_trade.demand_hint(s,kind)
	var need:Dictionary=PLANS[tracked][3]
	var count:int=outstanding(s,need,available(s,need)).get(kind,0)
	return "%s　尚缺 %d 件"%[PLANS[tracked][0],count] if count else s.local_trade.demand_hint(s,kind)

func check(s, need:Dictionary, ids:Array, manual:=true) -> String:
	var left:=need.duplicate()
	var seen:={}
	for id in ids:
		var item:Dictionary=s.inv.items.get(id,{})
		if seen.has(id): return "这份料已经选过了，换一份吧。"
		if item.get("id")!=id: return "这份材料不在包里了。"
		var blocked:=material_error(item,manual)
		if blocked!="": return blocked
		if not manual and reserved(s,item): return "正在穿戴或替客人留着，换一份吧。"
		var kind:=ingredient(item.kind,need)
		if left.get(kind,0)<=0: return "这批用不着更多"+Catalog.material_name(s.inv,kind)+"。"
		seen[id]=true
		left[kind]-=1
		if not left[kind]: left.erase(kind)
	if left: return "缺少　"+Catalog.list_text(s.inv,left)
	return ""

static func box(x:int, level:int, dir:int=1,plan:="",tier:=1,product:=false) -> Rect2:
	if plan in Catalog.STORAGE and level==1 and x<820: return Catalog.drawer_face(x)
	var w:=Catalog.placed_width(plan,tier,product,level,x)
	var base:=765-150*level
	var height:int={"cot":60,"neon":32,"statue":46,"sofa":52,"table":57,"sconce":40,"pendant":39,"rug":8,"poster":56,"plant":42,"wallpaper":136,"boards":7}.get(plan,43 if product else 87)
	if w<=20 and Catalog.benchtop(plan): height=31 if product else 58
	var dy:int={"wall":-127,"ceiling":-144,"rug":-9,"paper":-139,"boards":-5}.get(Catalog.layer(plan),-height-2)
	return Rect2(x-w*.5,base+dy,w,height)

static func footprint(u:Dictionary) -> Rect2:
	return box(u.x,u.level,u.dir,u.plan,u.tier,u.has("purchase"))

static func fixed_near(s,id:String) -> bool:
	if not Catalog.FIXED.has(id) or s.away() or s.flow.stage!="trading" or s.level!=1: return false
	return absf(s.feet.x-(524 if id=="till" else 773))<=47

func upgrade_fixed(s,id:String,ids:Array) -> String:
	if not fixed_near(s,id): return "走近些再动手。"
	if s.day.shop=="open" or s.flow.report: return "打烊后再调整。"
	var need:=Catalog.upgrade_cost(id,fixed_levels[id])
	if not need: return "已经满级"
	var err:=check(s,need,ids)
	if err!="": return err
	for uid in ids: s.inv.remove(uid)
	fixed_levels[id]+=1
	if id=="shelf": s.inv.shelves=mini(7,s.inv.shelves+1)
	s.day.record("%s 升至 Lv.%d"%[Catalog.FIXED[id],fixed_levels[id]])
	return ""

func order_product(s,key:String,stamp:int) -> String:
	if not Catalog.PRODUCTS.has(key) or serial!=stamp: return "家具单改过了，再看一眼报价。"
	if s.flow.stage!="trading" or s.flow.rank<2 or s.away() or s.flow.report: return "回店后再订家具。"
	var product:Array=Catalog.PRODUCTS[key]
	var eta:=Supply.arrival(s,[key])
	if not s.day.post(-product[1]-Supply.FREIGHT,"采购","%s · 预计%s送到"%[product[0],Relative.when(eta,s.day.day)]): return "算上运费还差 %d G。"%(product[1]+Supply.FREIGHT-s.day.cash)
	serial+=1
	units["unit_%d"%serial]={"plan":key,"name":product[0],"tier":1,"batch":{},"purchase":serial,
		"eta":eta,"level":-1,"x":0,"dir":1,"mirror":false}
	if key=="cabinet": s.inv.sync_cabinets(units)
	return ""

static func approach(unit:Dictionary) -> int:
	var reach:=mini(12,Catalog.placed_width(unit.plan,unit.get("tier",1),unit.has("purchase"),unit.level,unit.x)/3)
	return int(unit.x)+int(unit.dir)*reach

func bounds(id:String) -> Rect2:
	if not units.has(id) or units[id].level not in range(4): return Rect2()
	var u:Dictionary=units[id]
	return footprint(u)

func at_bed(s,id:String) -> bool:
	return id=="bed" or (units.get(id,{}).get("plan")=="cot" and near(s,id))

func remote(s,id:String) -> bool:
	return not s.away() and s.level==1 and s.feet.x<=820 and units.has(id) and units[id].level==1 and units[id].x<820

func chillers() -> Array:
	var result:=[]
	for id in units:
		if units[id].plan in Catalog.COLD and units[id].level>=0: result.append(id)
	result.sort_custom(func(a,b): return int(units[a].get("priority",int(a.trim_prefix("unit_"))))<int(units[b].get("priority",int(b.trim_prefix("unit_")))))
	return result

func cold_display(s,id:String) -> Dictionary:
	var info:Dictionary=units[id].duplicate()
	info.outage=chillers().find(id)>=s.power.energy
	info.contents=[]
	for item in s.inv.list_at(id):
		if info.contents.size()>=6: break
		info.contents.append(item.kind)
	return info

func cooling(s) -> Dictionary:
	var levels:={}
	for id in chillers():
		if s.power.energy<1: break
		var unit:Dictionary=units[id]
		var loc:String=id
		s.power.energy-=1
		levels[loc]=maxi(levels.get(loc,0),mini(2,unit.tier))
	return levels

func test_rain(s,id:String,last:int,amount:int) -> String:
	if not near(s,id): return "到集雨槽边取样。"
	var b:Dictionary=units[id].batch
	if b.get("line")!="catch" or b.left!=0 or b.get("ml",0)!=amount or b.last!=last: return "槽里的水量变了，重新取样吧。"
	if b.proof==3: return ""
	if units[id].tier<3:
		if s.power.energy<1: return "检测需要 1 点储能"
		s.power.energy-=1
	b.proof=3
	return ""

func charge(s,id:String,uid:String) -> String:
	if not near(s,id) and not remote(s,id): return "走到机器旁再动手。"
	var unit:Dictionary=units[id]
	if unit.plan not in ["test_station","chiller","cold_case","power","rain"] and not (unit.tier==3 and unit.plan in Catalog.ROOF_PLANS) and not production.learned.has(id): return "能源券可以拿去供能机换电。"
	var item:Dictionary=s.inv.items.get(uid,{})
	if item.get("kind")!="energy" or item.loc!="bag": return "这张能源券不在包里。"
	if material_error(item,false)!="" or reserved(s,item): return "这张券留着有用，先取消预留。"
	s.inv.remove(uid)
	s.power.energy+=5
	return ""

func near(s,id:String) -> bool:
	if not units.has(id) or s.away() or units[id].level<0: return false
	if units[id].level==4: return roof_station==(1 if id=="intake" else 2) and s.level==2
	if roof_station or units[id].level!=s.level: return false
	var unit:Dictionary=units[id]
	if Catalog.room(s.level,roundi(s.feet.x))!=Catalog.room(s.level,unit.x): return false
	return absf(s.feet.x-approach(unit))<=47

func overlap(rect:Rect2, ignore:="", floor_space:=false) -> String:
	if expansions.has("roof") and Catalog.LADDER.intersects(rect): return "外梯通道需要留空"
	for id in units:
		var u:Dictionary=units[id]
		if id==ignore or u.level not in range(4): continue
		var area:=bounds(id)
		if area.grow(3).intersects(rect): return "挡住了"+u.name
	return ""

func blocked(s, x:int, level:int, dir:int, ignore:="",tier:=0) -> String:
	if s.away() or s.day.shop=="open" or s.flow.report: return "打烊后再摆放。"
	if abs(dir)!=1: return "换个朝向再试。"
	if level==4:
		if not expansions.has("roof") or roof_station!=2 or x!=Catalog.PAD_X: return "到屋顶引水台旁再装。"
		if roof_device()!="" and roof_device()!=ignore: return "先把引水台上的机器搬开。"
		return ""
	var plan:String=units.get(ignore,{}).get("plan",ignore)
	var draft:Dictionary=units.get(ignore,{}).duplicate()
	draft.merge({"plan":plan,"dir":dir,"level":level,"x":x,"tier":tier if tier else draft.get("tier",1)},true)
	var rect:=footprint(draft)
	if not Paths.fits(expansions,draft,rect): return "这里摆不下，换块更宽的空地。"
	for id in units:
		if id==ignore: continue
		var other:Dictionary=units[id]
		if other.level!=level or Catalog.layer(other.plan)!=Catalog.layer(plan): continue
		if bounds(id).grow(3).intersects(rect) or absi(other.x-x)<(bounds(id).size.x+rect.size.x)*.5+3:
			return "挡住了"+other.name
	for key in s.installs.get("decor",{}):
		var pos:Dictionary=s.installs.decor[key]
		if (Catalog.layer(plan)=="wall")!=Decor.ITEMS[key][4]: continue
		if pos.level==level and rect.grow(3).intersects(Decor.box(key,pos.x,level)): return "先挪开这里的装饰。"
	var trial:=units.duplicate()
	trial[ignore]=draft
	if not Paths.connected(trial,expansions,level,s.level,s.feet.x): return "过道被堵住了，往旁边挪一挪。"
	if Catalog.layer(plan)!="floor": return ""
	for k in ["store","waterworks"]:
		if not Sites.built(s,k): continue
		var slot:=Sites.site(s,k)
		if Sites.SITES[slot][1]!=level: continue
		if absf(Sites.point(slot).x-x)<(106 if k=="store" else 90): return "这里已有设备"
		if absi(Sites.approach(slot,Sites.facing(s,k))-x-12*dir)<44: return "两台机器挤在一起，转个方向试试。"
	return ""

func place(s, key:String, ids:Array, x:int, level:int, dir:int, mirror:bool) -> String:
	var moving:=units.has(key)
	if units.get(key,{}).get("plan",key)=="tailor": return "旧缝制台已经停用了。"
	if key=="intake": return "集雨槽固定在檐沟上"
	if level==4 and units.get(key,{}).get("plan",key) not in Catalog.ROOF_PLANS: return "引水台只能装水处理设备。"
	var err:=blocked(s,x,level,dir,key)
	if err!="": return err
	if moving:
		if key==production.bakery.station: return "先到炉边停掉码头早班车。"
		if production.manages(key): return "先关掉连在这里的自动补货。"
		if units[key].has("eta") and units[key].eta>s.day.day: return "还在路上，预计%s送到。"%Relative.when(units[key].eta,s.day.day)
		if units[key].level>=0 and not near(s,key): return "走近些再动手。"
		if units[key].batch: return "等这批做完再搬。" if units[key].batch.left else "先把托盘清空。"
	else:
		if not known.has(key) or not PLANS.has(key): return "先买下这张图纸。"
		err=check(s,PLANS[key][3],ids,false)
		if err!="": return err
		for uid in ids: s.inv.remove(uid)
		serial+=1
		var id:="unit_%d"%serial
		units[id]={"plan":key,"name":"%s %02d"%[PLANS[key][0],serial],"tier":1,"batch":{}}
		if key=="reclaim": units[id].return_spring=false
		key=id
	units[key].erase("eta")
	units[key].merge({"x":x,"level":level,"dir":dir,"mirror":mirror},true)
	if units[key].plan in Catalog.STORAGE: s.inv.sync_cabinets(units)
	s.day.record("安装 · "+units[key].name)
	return ""

func manage_error(s,id:String) -> String:
	if id=="intake": return "集雨槽固定在檐沟上"
	if not near(s,id): return "走近些再动手。"
	if s.day.shop=="open" or s.flow.report: return "打烊后再调整。"
	if id==production.bakery.station: return "先到炉边停掉码头早班车。"
	if production.manages(id): return "先关掉连在这里的自动补货。"
	if units[id].batch: return "等这批做完再动工。" if units[id].batch.left else "先把托盘清空。"
	return ""

# 旧发条压成回位簧后留在这一台。保留同款中的好料、在手物和已答应的货。
func spring_offer(s,id:String) -> Dictionary:
	if not s.flow.modern or s.flow.stage!="trading" or s.ending: return {}
	var u:Dictionary=units.get(id,{})
	if u.get("plan")!="reclaim" or u.return_spring or manage_error(s,id)!="": return {}
	var best:={}
	for part in s.inv.list_at("bag"):
		if part.kind!="spring" or not part.has("landed_from") or part.has("cost"): continue
		if not Landed.valid(part,s.inv.Field): continue
		if not Craft._free(s,part) or Craft._promised(s,part) or s.display.placements.has(part.id): continue
		if not best or part.q<best.q or (part.q==best.q and part.id<best.id): best=part
	if not best: return {}
	return {"unit":id,"day":s.day.day,"tier":u.tier,"level":u.level,"x":u.x,
		"trained":"kits" in production.learned.get(id,[]),"part":best.duplicate(true)}

func fit_spring(s,id:String,offer:Dictionary) -> String:
	if not offer or offer!=spring_offer(s,id):
		var reason:=manage_error(s,id)
		if reason!="": return reason
		var part:Dictionary=s.inv.items.get(offer.get("part",{}).get("id",""),{})
		if part.get("loc")!="bag": return "这根发条不在背包里了。"
		if not Craft._free(s,part) or Craft._promised(s,part): return "这根发条还得留着，没装上。"
		return "没装上，得再看看分拣台和发条。"
	s.inv.remove(offer.part.id)
	units[id].return_spring=true
	# 调整过分料爪，领过新的整批才能让机器照样续做。
	if production.learned.has(id):
		production.learned[id].erase("kits")
		if production.learned[id].is_empty(): production.learned.erase(id)
	s.day.record("%s装上回位簧，修理包每批 2 → 3 份。"%units[id].name)
	return ""

func rename_unit(s,id:String,title:String) -> String:
	if id=="intake": return "集雨槽固定在檐沟上"
	if not near(s,id): return "走近些再动手。"
	title=title.strip_edges()
	if title.is_empty() or title.length()>14 or not title.is_valid_filename(): return "名字写 1 到 14 个字，别用特殊符号。"
	units[id].name=title
	if units[id].plan in Catalog.STORAGE: s.inv.sync_cabinets(units)
	return ""

func _disconnect_cabinet(s,id:String) -> void:
	for unit in units.values():
		if unit.get("cabinet","")==id: unit.erase("cabinet")
	s.inv.sync_cabinets(units)

func stow(s,id:String) -> String:
	var err:=manage_error(s,id)
	if err!="": return err
	if units[id].plan in Catalog.STORAGE and s.inv.list_at(id): return "先把柜子腾空。"
	units[id].level=-1
	units[id].x=0
	if units[id].plan in Catalog.STORAGE: _disconnect_cabinet(s,id)
	s.day.record("收纳 · "+units[id].name)
	return ""

func upgrade(s,id:String,ids:Array) -> String:
	var err:=manage_error(s,id)
	if err!="": return err
	var unit:Dictionary=units[id]
	var need:=Catalog.upgrade_cost(unit.plan,unit.tier)
	if not need: return "已经满级"
	err=check(s,need,ids)
	if err!="": return err
	err=blocked(s,unit.x,unit.level,unit.dir,id,unit.tier+1)
	if err!="": return err
	for uid in ids: s.inv.remove(uid)
	unit.tier+=1
	if unit.plan in Catalog.STORAGE: s.inv.sync_cabinets(units)
	s.day.record("%s 升至 Lv.%d"%[unit.name,unit.tier])
	return ""

func salvage(id:String) -> Dictionary:
	var unit:Dictionary=units[id]
	var spent:Dictionary={} if unit.has("purchase") else PLANS[unit.plan][3].duplicate()
	for tier in range(1,unit.tier):
		var extra:=Catalog.upgrade_cost(unit.plan,tier)
		for kind in extra: spent[kind]=spent.get(kind,0)+extra[kind]
	var result:={}
	for kind in spent:
		if spent[kind]>=2: result[kind]=floori(spent[kind]*.5)
	if not result and spent: result[spent.keys()[0]]=1
	return result

func dismantle(s,id:String,confirmed:bool) -> String:
	var err:=manage_error(s,id)
	if err!="": return err
	var cabinet:bool=units[id].plan in Catalog.STORAGE
	if cabinet and s.inv.list_at(id): return "先把柜子腾空。"
	if not confirmed: return "确定要拆掉吗？"
	err=_grant(s,salvage(id),40,"拆除 · "+units[id].name)
	if err!="": return err
	s.day.record("拆除 · "+units[id].name)
	production.learned.erase(id)
	units.erase(id)
	if cabinet: _disconnect_cabinet(s,id)
	return ""

static func input_basis(inv,ids:Array,receipt:Dictionary={}) -> int:
	var total:=0
	for uid in ids:
		var item:Dictionary=inv.items.get(uid,{})
		if not item or not _number(item.get("cost",0),0,MAX_BASIS): return -1
		if not _number(item.get("vessel_price",0),0,MAX_BASIS): return -1
		total+=Goods.material_cost(item)
	if receipt: total=Fluid.basis(inv,receipt)
	return total if total<=MAX_BASIS else -1

func start(s,id:String,line:String,ids:Array,amounts:Dictionary={},lots:=1) -> String:
	if not near(s,id) and not remote(s,id): return "走近些再动手。"
	if production.links.has(id): return "先关掉这台机器的自动补货。"
	var unit:Dictionary=units[id]
	if unit.plan=="tailor" or not PLANS.has(unit.plan): return "这台旧机器已经停用了。"
	if unit.batch: return "上一批还没做完。" if unit.batch.left else "先把托盘清空。"
	if line=="echo" and (s.inv.count_kind("echo")>0 or units.values().any(func(u): return u.batch.get("line","")=="echo")):
		return "已有回声匣"
	if not Catalog.can_produce(unit.plan,line,unit.tier): return unit.name+"还做不了这个。"
	var spec:=Catalog.machine_recipe(unit,line,lots)
	if not spec: return "这道工序一次最多做 %d 批。"%Catalog.lot_capacity(unit,line)
	var batch:={"line":line,"lots":lots,"left":spec.days,"began":s.day.day,"last":s.day.day,"paused":false}
	# 一台机只留一组独占托盘。输出位由配方指定，材料不足或托盘有货都不能开工。
	var receipt:={}
	if line in Catalog.WATER_LINES:
		receipt=Fluid.quote(s.inv,line,unit.tier,ids,amounts)
		if receipt.error!="": return receipt.error
		batch.vessels=receipt.vessels
	else:
		var err:=check(s,spec.need,ids)
		if err!="": return err
	batch.basis=input_basis(s.inv,ids,receipt)
	if batch.basis<0: return "这批料算不出成本，还没开工。"
	if receipt: Fluid.consume(s.inv,receipt)
	else:
		for uid in ids: s.inv.remove(uid)
	if spec.days==0: batch.finished=s.day.day
	unit.batch=batch
	s.day.record("%s · 开工 %d 批，%s"%[unit.name,lots,Catalog.list_text(s.inv,spec.out)] if lots>1 else "开工 · "+unit.name)
	return ""

func boost(s,id:String) -> String:
	if not near(s,id) and not remote(s,id): return "走到机器旁再动手。"
	var unit:Dictionary=units[id]
	var b:Dictionary=unit.batch
	if unit.tier!=3 or b.get("line") not in Catalog.WATER_LINES or b.left!=1: return "只有三级机器正在处理的水能加速。"
	if _pause_reason(unit,s.weather_name())!="": return "酸雨时不能加速"
	if s.power.energy<Catalog.BOOST_COST: return "储能不足"
	s.power.energy-=Catalog.BOOST_COST
	b.left=0
	b.last=s.day.day
	b.finished=s.day.day
	b.paused=false
	b.boosted=true
	s.day.record("%s · 加速完成，消耗 %d 点储能"%[unit.name,Catalog.BOOST_COST])
	return ""

# 以入睡当日的天气推进一次。预览使用同样的函数作用在副本上。
static func _acid_risk(unit:Dictionary) -> bool:
	return Catalog.room(unit.level,unit.x) in ["yard","roof"] and (unit.plan in Catalog.ROOF_PLANS or unit.plan=="grow")

static func _pause_reason(unit:Dictionary,weather:String) -> String:
	if weather=="酸雨" and (unit.plan=="rain" or _acid_risk(unit)): return "酸雨暂停"
	if unit.plan=="rain" and weather not in ["雨天","暴雨"]: return "等待降雨"
	return ""

static func _advance_batch(unit:Dictionary,date:int,weather:String) -> bool:
	if unit.plan=="rain" and unit.level>=0 and not unit.batch and weather in ["雨天","暴雨"] and unit.get("last_rain",0)<date:
		unit.batch={"line":"catch","lots":1,"left":1,"began":date-1,"last":date-1,"paused":false,"basis":0}
	var batch:Dictionary=unit.batch
	if not batch or batch.last>=date: return false
	var rain:bool=batch.line=="catch"
	if not rain and batch.left<=0: return false
	batch.last=date
	batch.paused=batch.left>0 and _pause_reason(unit,weather)!=""
	if batch.paused: return false
	if rain and weather in ["雨天","暴雨"]:
		unit.last_rain=date
		Fluid.catch_rain(batch,unit.tier,weather)
	if batch.left<=0: return false
	if weather=="晴天" and unit.level>0 and batch.line in SUN_CROPS:
		batch.sun_days=int(batch.get("sun_days",0))+1
	batch.left-=1
	if batch.left>0: return false
	batch.finished=date
	return true

func next_day(s,weather:String="") -> void:
	Supply.update_transit(s)
	for id in units:
		var unit:Dictionary=units[id]
		if _advance_batch(unit,s.day.day,weather) and not production.links.has(id):
			s.day.record("%s · %s待领"%[unit.name,Catalog.list_text(s.inv,output(id).out)])
	if s.flow.modern: production.morning(s)

func auto_info(s,id:String,line:="",bin_id:="kitchen",target:=0,refuel:=false)->Dictionary:
	return production.info(s,id,line,bin_id,target,refuel)

func auto_set(s,id:String,line:String,target:int,bin_id:="kitchen",refuel:=false)->String:
	return production.enable(s,id,line,target,bin_id,refuel)

func auto_stop(s,id:String)->String:
	return production.disable(s,id)

func auto_receipt(s)->String:
	if production.date!=s.day.day or not production.received: return ""
	return "今早入柜 · "+Catalog.list_text(s.inv,production.received)

static func _output(unit:Dictionary) -> Dictionary:
	var spec:=Catalog.machine_recipe(unit,unit.batch.line,unit.batch.lots)
	if unit.batch.line=="catch" and unit.batch.has("ml"): spec.out.rainwater=int(unit.batch.ml/500.)
	if unit.batch.line in SUN_CROPS: spec.quality=mini(100,spec.quality+SUN_QUALITY*int(unit.batch.get("sun_days",0)))
	return spec

func output(id:String) -> Dictionary:
	return _output(units[id])

# 与真正发货共用同一个完工日期和常温保鲜规则。-1 表示不腐败。
func tray(s,id:String) -> Dictionary:
	var u:Dictionary=units.get(id,{})
	if u.get("level",-1)<0 or not u.batch or u.batch.left: return {}
	var spec:=_output(u)
	var age:=maxi(0,s.day.day-int(u.batch.get("finished",s.day.day)))
	var life:=-1
	for kind in spec.out:
		if not Goods.NIGHTS.has(kind): continue
		var left:=maxi(0,Goods.NIGHTS[kind][0]-age)
		if life<0 or left<life: life=left
	return {"out":spec.out,"quality":spec.quality,"basis":u.batch.basis,"life":life,"spoiled":life==0}

func forecast(s,id:String,line:="",lots:=1) -> Dictionary:
	if not units.has(id) or units[id].level<0: return {}
	var u:Dictionary=units[id].duplicate(true)
	var today:int=s.day.day
	if line!="":
		if not Catalog.can_produce(u.plan,line,u.tier): return {}
		var spec:=Catalog.machine_recipe(u,line,lots)
		if not spec: return {}
		u.batch={"line":line,"lots":lots,"left":spec.days,"began":today,"last":today,"paused":false,"basis":0}
	if not u.batch and (u.plan!="rain" or _pause_reason(u,s.weather_name())!=""): return {}
	if u.batch and u.batch.left==0:
		if line=="" and tray(s,id).spoiled: return {}
		return {"day":today,"spec":_output(u),"pause":""}
	var pause:=_pause_reason(u,s.weather_name())
	var seed_:=posmod(s.draw_seed,65521)
	# 各生产配方最长五天。集雨若两周都无雨，界面仍显示待雨，不承诺收货日。
	for date in range(today,today+14):
		if _advance_batch(u,date+1,Climate.forecast(date,seed_)):
			return {"day":date+1,"spec":_output(u),"pause":pause}
	return {"day":0,"spec":_output(u),"pause":pause}

func tonight(s) -> Dictionary:
	var result:={"running":0,"ready":0,"paused":0}
	for id in units:
		var u:Dictionary=units[id]
		if u.batch and not u.batch.left:
			var life:int=tray(s,id).life
			if life==1: result.expiring=result.get("expiring",0)+1
			elif life==0: result.spoiled=result.get("spoiled",0)+1
			continue
		var plan:=forecast(s,id)
		if plan.is_empty(): continue
		if plan.pause!="": result.paused+=1
		else: result.running+=1
		if plan.day==s.day.day+1: result.ready+=1
	return result

# 运行灯和阀门反映今天，批次保存的 paused 则是上一次结算结果。
func display_unit(s,id:String) -> Dictionary:
	var view:=_display_unit(s,id)
	if not production.links.has(id): return view
	var live:=view.duplicate()
	live.auto_active=true
	live.auto_waiting=not view.batch or not view.batch.left or view.batch.paused
	return live

func _display_unit(s,id:String) -> Dictionary:
	var u:Dictionary=units[id]
	if u.plan in Catalog.COLD: return cold_display(s,id)
	if u.level<0: return u
	if not u.batch:
		if u.plan!="rain" or _pause_reason(u,s.weather_name())!="": return u
		var gutter:=u.duplicate()
		gutter.batch={"line":"catch","lots":1,"left":1,"paused":false}
		return gutter
	if not u.batch.left: return u
	var paused:=_pause_reason(u,s.weather_name())!=""
	if u.batch.paused==paused: return u
	var view:=u.duplicate(true)
	view.batch.paused=paused
	return view

func state(id:String,s=null) -> String:
	var unit:Dictionary=units[id]
	if unit.level<0: return "待摆放" if unit.has("eta") else "已收纳"
	if not unit.batch:
		if production.links.has(id): return "自动补货 · 待开工"
		if s and unit.plan=="rain": return "集雨中" if _pause_reason(unit,s.weather_name())=="" else _pause_reason(unit,s.weather_name())
		return "已摆放" if Catalog.decor(unit.plan) else "空闲"
	if not unit.batch.left:
		if s:
			var life:int=tray(s,id).life
			if life==0: return "托盘里的货坏了"
			if life==1: return "今晚变质 · 待领取"
		return "已完成 · 待领取"
	if s:
		var pause:=_pause_reason(unit,s.weather_name())
		if pause!="": return pause
	elif unit.batch.paused: return "等待降雨" if unit.plan=="rain" else "酸雨暂停"
	return "生产中"

func claim(s,id:String) -> String:
	if not near(s,id) and not remote(s,id): return "走近些再动手。"
	var unit:Dictionary=units[id]
	if not unit.batch: return "托盘是空的。"
	if unit.batch.left: return "这批还没做好。"
	var spec:=output(id)
	var train:bool=s.flow.modern and not production.links.has(id) and not tray(s,id).spoiled
	var err:=_grant(s,spec.out,spec.quality,unit.name,unit.batch,Catalog.list_text(s.inv,spec.need))
	if err!="": return err
	if train: production.train(id,unit,unit.batch.line)
	unit.batch={}
	s.day.record("领取 · "+Catalog.list_text(s.inv,spec.out))
	return ""

func discard(s,id:String,finished:int) -> String:
	if not near(s,id) and not remote(s,id): return "走到机器旁再动手。"
	if units[id].batch.get("finished")!=finished or not tray(s,id).get("spoiled",false): return "托盘里的货换过了，这次没扔。"
	s.day.record("清除变质品 · "+Catalog.list_text(s.inv,output(id).out))
	units[id].batch={}
	return ""

func _grant(s,goods:Dictionary,quality:int,source:String,batch:Dictionary={},material:="",dest:="bag") -> String:
	# Stage against a cloned inventory so a rejected batch cannot consume even one UID.
	var trial:=Inventory.new()
	if not trial.restore(s.inv.dump()): return "先整理背包，货还在原处。"
	var count:=0
	for kind in goods: count+=int(goods[kind])
	var basis:int=batch.basis if batch else -1
	var index:=0
	for kind in goods:
		for i in goods[kind]:
			var err:=trial.room_for(kind,dest)
			if err!="": return err+"，请先整理背包"
			var uid:String=trial.add(kind,dest,quality,source)
			if uid=="": return "背包装不下这一整批。"
			var item:Dictionary=trial.items[uid]
			if basis>=0:
				# 所有产物共同分摊，跨品种沿用同一序号，余款只分一次。
				item.cost=floori(float(basis)/count)+int(index<basis%count)
				item.material=material
				index+=1
			if kind=="echo": item.loops=5
			if batch.has("vessels"):
				if i>=batch.vessels.size(): return "这批水的原瓶不够了。"
				var old:String=batch.vessels[i]
				if trial.items.has(old) or not trial.issued(old): return "这只瓶子和原来那批对不上。"
				trial.items.erase(uid)
				item.id=old
				trial.items[old]=item
			if item.has("age"):
				var nights:int=maxi(0,s.day.day-int(batch.get("finished",s.day.day)))
				item.age=mini(Goods.LIFE,nights*int(Goods.LIFE/float(Goods.NIGHTS[kind][0])))
			if item.get("liquid")=="water":
				item.quality={"clean":82.0 if quality<70 else 91.,"distill":96.0,"strain":51.0,"catch":batch.get("quality",42.0)}.get(batch.get("line",""),item.quality)
				item.proof=int(batch.get("proof",0)) if batch.get("line")=="catch" else 0
	return "" if s.inv.restore(trial.dump()) else "请先整理背包"

func sections(inv) -> Array:
	return Display.sections(inv,fixed_levels.shelf,shelf_labels)

func dump() -> Dictionary:
	return {"shelf_labels":shelf_labels,"fixed_levels":fixed_levels,"known":known,"expansions":expansions,"units":units,"serial":serial,"tracked":tracked,"production":production.dump()}.duplicate(true)

static func _number(v,lo:int,hi:int) -> bool:
	return (v is float or v is int) and is_finite(v) and lo<=v and v<=hi and int(v)==v

func restore(data:Dictionary,today:=100000000) -> bool:
	if not data.has_all(dump().keys()): return false
	if not data.get("known") is Dictionary or not data.get("expansions") is Dictionary or not data.get("units") is Dictionary: return false
	if not _number(data.get("serial"),0,100000000): return false
	for key in data.known:
		if not PLANS.has(key) or not is_same(data.known[key],true): return false
	if data.tracked!="" and not data.known.has(data.tracked): return false
	for key in data.expansions:
		if not EXTRA.has(key) or not is_same(data.expansions[key],true): return false
		if EXTRA[key][3]!="" and not data.expansions.has(EXTRA[key][3]): return false
	var restored:Dictionary=data.units.duplicate(true)
	if data.expansions.has("roof")!=restored.has("intake"): return false
	var has_device:=false
	var taken:={}
	var fixed=data.fixed_levels
	if not fixed is Dictionary: return false
	for key in Catalog.FIXED:
		if not _number(fixed.get(key),1,3): return false
	for id in restored:
		if not id is String: return false
		var u=restored[id]
		if not u is Dictionary or not u.get("batch") is Dictionary: return false
		if id=="intake":
			for key in _gutter():
				if key!="batch" and u.get(key)!=_gutter()[key]: return false
		else:
			var n:=int(id.trim_prefix("unit_"))
			if n<1 or n>data.serial or id!="unit_%d"%n: return false
			if u.has("purchase"):
				if not Catalog.PRODUCTS.has(u.get("plan")) or u.purchase!=n: return false
				if Catalog.decor(u.plan) and (u.get("tier")!=1 or u.batch): return false
				if u.has("eta") and (u.get("level")!=-1 or not _number(u.eta,1,100000000)): return false
			elif not data.known.has(u.get("plan")) or u.has("eta"): return false
		if u.plan=="reclaim":
			if not u.get("return_spring") is bool: return false
		elif u.has("return_spring"): return false
		if not u.get("name") is String or u.name.strip_edges()=="" or u.name.length()>14: return false
		if not _number(u.get("tier"),1,3) or not _number(u.get("level"),-1,4) or not _number(u.get("x"),0,1600): return false
		if not _number(u.get("dir"),-1,1) or not u.dir or not u.get("mirror") is bool: return false
		for key in ["x","level","tier","dir"]: u[key]=int(u[key])
		if not _number(u.get("last_rain",0),0,100000000): return false
		if u.level<0:
			if u.batch or u.x!=0: return false
			continue
		var rect:=footprint(u)
		var fits:=false
		if u.level==4:
			if not data.expansions.has("roof"): return false
			if id!="intake":
				if has_device or u.plan not in Catalog.ROOF_PLANS or u.x!=Catalog.PAD_X: return false
				has_device=true
			fits=true
		if not fits and not Paths.fits(data.expansions,u,rect): return false
		var layer:=Catalog.layer(u.plan)
		if not taken.has(layer): taken[layer]=[]
		for prev in taken[layer]:
			if prev.grow(3).intersects(rect): return false
		taken[layer].append(rect)
		if not _number(u.get("priority",0),0,100000000): return false
		var b:Dictionary=u.batch
		if not b: continue
		if not b.get("line") is String or not Catalog.can_produce(u.plan,b.line,u.tier) or not b.get("paused") is bool: return false
		if not _number(b.get("lots"),1,Catalog.lot_capacity(u,b.line)): return false
		b.lots=int(b.lots)
		var duration:int=Catalog.machine_recipe(u,b.line,b.lots).days
		if not _number(b.get("left"),0,duration) or not _number(b.get("began"),1,100000000) or not _number(b.get("last"),b.began,100000000): return false
		for key in ["left","began","last"]: b[key]=int(b[key])
		if b.has("finished") and (b.left!=0 or not _number(b.finished,b.began,b.last)): return false
		if b.has("finished")!=(b.left==0): return false
		if not _number(b.get("basis"),0,MAX_BASIS) or b.line=="catch" and b.basis!=0: return false
		b.basis=int(b.basis)
		if b.has("boosted"):
			if not is_same(b.boosted,true) or u.tier!=3 or b.line not in Catalog.WATER_LINES or b.left!=0 or b.finished!=b.last: return false
			duration=0
		if b.has("vessels")!=(b.line in Catalog.WATER_LINES): return false
		if b.line=="catch" and not b.left:
			var amount:int=Catalog.recipe("catch",u.tier).out.rainwater*500
			if not _number(b.get("ml"),amount,2*amount) or int(b.ml)%amount!=0: return false
			if not (b.get("quality") is float or b.get("quality") is int) or not is_finite(b.quality) or b.quality<0 or b.quality>100: return false
			if not _number(b.get("proof"),0,3): return false
			b.ml=int(b.ml)
		if b.has("vessels"):
			if b.line not in ["clean","distill","strain"] or not b.vessels is Array: return false
			if b.vessels.size()!=(4 if u.tier>=2 else 2): return false
			for v in b.vessels:
				if not v is String or b.vessels.count(v)!=1: return false
		if b.paused and (b.left==0 or (b.line!="catch" and not _acid_risk(u))): return false
		if b.has("sun_days"):
			if u.level<=0 or b.line not in SUN_CROPS or not _number(b.sun_days,0,duration-b.left): return false
			b.sun_days=int(b.sun_days)
		if b.last-b.began<duration-b.left: return false
	for u in restored.values():
		var loc=u.get("cabinet","kitchen")
		if loc in ["kitchen","shelf","store"]: continue
		if u.plan not in Catalog.COLD or not restored.has(loc) or restored[loc].plan not in Catalog.STORAGE or restored[loc].level<0: return false
	for level in range(4):
		if not Paths.connected(restored,data.expansions,level): return false
	var labels=data.shelf_labels
	if not labels is Dictionary or labels.size()>20: return false
	for key in labels:
		if not key is String or not labels[key] is String: return false
	if not data.production is Dictionary or not production.restore(data.production,restored,today): return false
	shelf_labels=labels.duplicate()
	fixed_levels={"till":int(fixed.till),"shelf":int(fixed.shelf)}
	known=data.known.duplicate()
	roof_station=0
	expansions=data.expansions.duplicate()
	units=restored
	serial=int(data.serial)
	tracked=data.tracked
	return true
