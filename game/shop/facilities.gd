extends RefCounted
## Owns permanent plans, construction permissions and installed/stored machines.
## Draft IDs stay in the panel. No inventory leaves the bag until a commit succeeds.
const Catalog = preload("res://shop/facility_catalog.gd")
const Inventory = preload("res://pack/inventory.gd")
const Decor = preload("res://shop/decor.gd")
const Sites = preload("res://shop/placement.gd")
const PLANS = Catalog.PLANS
const EXTRA = Catalog.EXTRA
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

func buy(s, key:String, expansion:=false) -> String:
	var book:Dictionary=EXTRA if expansion else PLANS
	var target:Dictionary=expansions if expansion else known
	if not book.has(key) or target.has(key): return "已经解锁"
	if s.away() or s.day.shop=="open": return "请在营业前后回店办理"
	var entry:Array=book[key]
	if expansion and key=="roof":
		for decoration in s.installs.get("decor",{}):
			var record:Dictionary=s.installs.decor[decoration]
			if record.level==2 and Catalog.LADDER.intersects(Decor.box(decoration,record.x,2)): return "请先移开二楼东窗边的装饰"
	if expansion and entry[3]!="" and not expansions.has(entry[3]): return "请先开通"+EXTRA[entry[3]][0]
	if s.shop_level()<entry[1]: return "需要店铺 Lv.%d"%entry[1]
	var title:String=entry[0]+("" if expansion else "蓝图")
	if not s.day.post(-entry[2],"build",title): return "金币不足"
	target[key]=true
	if expansion and key=="roof": units.intake=_gutter()
	s.day.record("购入"+title)
	return ""

static func material_error(item:Dictionary,manual:=true) -> String:
	if item.get("loc")!="bag" or item.get("home","")!="": return "背包内容已变化，请重新选择"
	if item.get("lock",false): return "先在背包中取消「固定位置」"
	if not manual and (item.get("marked",false) or item.get("personal",false) or item.get("order","")!=""):
		return "预留或标记的物品不会自动消耗"
	return ""

func available(s, need:Dictionary,manual:=false) -> Array:
	var result:=[]
	var left:=need.duplicate()
	for item in s.inv.list_at("bag"):
		if left.get(item.kind,0)<=0 or material_error(item,manual)!="": continue
		result.append(item.id)
		left[item.kind]-=1
	return result

func outstanding(s, need:Dictionary, ids:Array) -> Dictionary:
	var left:=need.duplicate()
	var seen:={}
	for id in ids:
		var item:Dictionary=s.inv.items.get(id,{})
		if seen.has(id) or material_error(item)!="": continue
		seen[id]=true
		if left.has(item.kind):
			left[item.kind]-=1
			if left[item.kind]<=0: left.erase(item.kind)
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
		if seen.has(id) or item.get("id")!=id: return "背包内容已变化，请重新选择"
		var blocked:=material_error(item,manual)
		if blocked!="": return blocked
		if left.get(item.kind,0)<=0: return "材料与配方不符"
		seen[id]=true
		left[item.kind]-=1
		if not left[item.kind]: left.erase(item.kind)
	if left: return "缺少　"+Catalog.list_text(s.inv,left)
	return ""

static func box(x:int, level:int, dir:int=1) -> Rect2:
	var width:=68 if dir>0 else 64
	return Rect2(x-width*0.5,765-150*level-89,width,87)

static func approach(unit:Dictionary) -> int:
	return int(unit.x)+int(unit.dir)*12

func bounds(id:String) -> Rect2:
	if not units.has(id) or units[id].level not in range(4): return Rect2()
	var u:Dictionary=units[id]
	return box(u.x,u.level,u.dir)

func near(s,id:String) -> bool:
	if not units.has(id) or s.away() or units[id].level<0: return false
	if units[id].level==4: return roof_station==(1 if id=="intake" else 2)
	if roof_station or units[id].level!=s.level: return false
	return absf(s.feet.x-approach(units[id]))<=47

func overlap(rect:Rect2, ignore:="") -> String:
	if expansions.has("roof") and Catalog.LADDER.intersects(rect): return "外梯通道需要留空"
	for id in units:
		if id!=ignore and units[id].level in range(4) and bounds(id).grow(3).intersects(rect):
			return "挡住了"+units[id].name
	return ""

func blocked(s, x:int, level:int, dir:int, ignore:="") -> String:
	if s.away() or s.day.shop=="open": return "请在营业前后布置"
	if abs(dir)!=1: return "请重新转向"
	if level==4:
		if not expansions.has("roof") or roof_station!=2 or x!=Catalog.PAD_X: return "请到屋顶安装台旁"
		if roof_device()!="": return "请先清空安装台"
		return ""
	var rect:=box(x,level,dir)
	# Equipment occupies a recessed service wall. The continuous foreground walk lane
	# and full stair width are never buildable, even during a move preview.
	var fits:=false
	for zone in Catalog.spans(expansions):
		if zone[0]==level and rect.position.x>=zone[1] and rect.end.x<=zone[2]: fits=true
	if not fits: return "请选择已开放的安装区，门口与楼梯须留空"
	var reason:=overlap(rect,ignore)
	if reason!="": return reason
	for key in s.installs.get("decor",{}):
		var pos:Dictionary=s.installs.decor[key]
		if pos.level==level and rect.grow(3).intersects(Decor.box(key,pos.x,level)): return "请先移开装饰"
	for k in ["store","waterworks"]:
		if not Sites.built(s,k): continue
		var slot:=Sites.site(s,k)
		if Sites.SITES[slot][1]!=level: continue
		if absf(Sites.point(slot).x-x)<(106 if k=="store" else 90): return "这里已有设备"
		if absi(Sites.approach(slot,Sites.facing(s,k))-x-12*dir)<44: return "操作面重叠，请转向"
	return ""

func place(s, key:String, ids:Array, x:int, level:int, dir:int, mirror:bool) -> String:
	var moving:=units.has(key)
	if key=="intake": return "集雨槽固定在檐沟上"
	if level==4 and units.get(key,{}).get("plan",key) not in Catalog.ROOF_PLANS: return "安装台仅连接水处理设备"
	var err:=blocked(s,x,level,dir,key)
	if err!="": return err
	if moving:
		if units[key].level>=0 and not near(s,key): return "请靠近设施"
		if not units[key].batch.is_empty(): return "请完成生产并取空托盘"
	else:
		if not known.has(key): return "请先购买蓝图"
		err=check(s,PLANS[key][3],ids,false)
		if err!="": return err
		for uid in ids: s.inv.remove(uid)
		serial+=1
		var id:="unit_%d"%serial
		units[id]={"plan":key,"name":"%s %02d"%[PLANS[key][0],serial],"tier":1,"batch":{}}
		key=id
	units[key].merge({"x":x,"level":level,"dir":dir,"mirror":mirror},true)
	s.day.record("安装 · "+units[key].name)
	return ""

func manage_error(s,id:String) -> String:
	if id=="intake": return "集雨槽固定在檐沟上"
	if not near(s,id): return "请靠近设施"
	if s.day.shop=="open": return "请在营业前后调整"
	if units[id].batch: return "请完成生产并取空托盘"
	return ""

func rename_unit(s,id:String,title:String) -> String:
	if id=="intake": return "集雨槽固定在檐沟上"
	if not near(s,id): return "请靠近设施"
	title=title.strip_edges()
	if title.is_empty() or title.length()>14 or not title.is_valid_filename(): return "请使用 1 至 14 个有效字符"
	units[id].name=title
	return ""

func stow(s,id:String) -> String:
	var err:=manage_error(s,id)
	if err!="": return err
	units[id].level=-1
	units[id].x=0
	return ""

func upgrade(s,id:String,ids:Array) -> String:
	var err:=manage_error(s,id)
	if err!="": return err
	var unit:Dictionary=units[id]
	var need:=Catalog.upgrade_cost(unit.plan,unit.tier)
	if not need: return "已经满级"
	err=check(s,need,ids)
	if err!="": return err
	for uid in ids: s.inv.remove(uid)
	unit.tier+=1
	s.day.record("%s 升至 Lv.%d"%[unit.name,unit.tier])
	return ""

func salvage(id:String) -> Dictionary:
	var unit:Dictionary=units[id]
	var spent:Dictionary=PLANS[unit.plan][3].duplicate()
	for tier in range(1,unit.tier):
		var extra:=Catalog.upgrade_cost(unit.plan,tier)
		for kind in extra: spent[kind]=spent.get(kind,0)+extra[kind]
	var result:={}
	for kind in spent:
		if spent[kind]>=2: result[kind]=floori(spent[kind]*.5)
	if not result: result[spent.keys()[0]]=1
	return result

func dismantle(s,id:String,confirmed:bool) -> String:
	var err:=manage_error(s,id)
	if err!="": return err
	if not confirmed: return "请确认拆除"
	err=_grant(s,salvage(id),40,"拆除 · "+units[id].name)
	if err!="": return err
	s.day.record("拆除 · "+units[id].name)
	units.erase(id)
	return ""

func start(s,id:String,line:String,ids:Array) -> String:
	if not near(s,id): return "请靠近设施"
	var unit:Dictionary=units[id]
	if unit.batch: return "本机已有批次"
	if line not in PLANS[unit.plan][4]: return "本机不支持该配方"
	var spec:=Catalog.recipe(line,unit.tier)
	var err:=check(s,spec.need,ids)
	if err!="": return err
	for uid in ids: s.inv.remove(uid)
	unit.batch={"line":line,"left":spec.days,"began":s.day.day,"last":s.day.day,"paused":false}
	s.day.record("启动 · "+unit.name)
	return ""

func next_day(s,weather:String="") -> void:
	for unit in units.values():
		var batch:Dictionary=unit.batch
		if not batch or batch.left<=0 or batch.last>=s.day.day: continue
		batch.last=s.day.day
		batch.paused=batch.line=="catch" and weather not in ["雨天","暴雨"]
		if batch.paused: continue
		batch.left-=1
		if not batch.left: s.day.record("%s · 整批待领取"%unit.name)

func state(id:String) -> String:
	var unit:Dictionary=units[id]
	if unit.level<0: return "已收纳"
	if not unit.batch: return "空闲"
	if not unit.batch.left: return "已完成 · 待领取"
	if unit.batch.paused: return "等待降雨"
	return "生产中"

func claim(s,id:String) -> String:
	if not near(s,id): return "请靠近设施"
	var unit:Dictionary=units[id]
	if not unit.batch or unit.batch.left: return "没有待领取的批次"
	var spec:=Catalog.recipe(unit.batch.line,unit.tier)
	var err:=_grant(s,spec.out,spec.quality,unit.name)
	if err!="": return err
	unit.batch={}
	s.day.record("领取 · "+Catalog.list_text(s.inv,spec.out))
	return ""

func _grant(s,goods:Dictionary,quality:int,source:String) -> String:
	# Stage against a cloned inventory so a rejected batch cannot consume even one UID.
	var trial:=Inventory.new()
	if not trial.restore(s.inv.dump()): return "背包暂时无法接收"
	for kind in goods:
		for i in goods[kind]:
			var err:=trial.room_for(kind,"bag")
			if err!="": return err+"，请先整理背包"
			if trial.add(kind,"bag",quality,source)=="": return "无法整批放入背包"
	return "" if s.inv.restore(trial.dump()) else "请先整理背包"

func dump() -> Dictionary:
	return {"known":known,"expansions":expansions,"units":units,"serial":serial,"tracked":tracked}.duplicate(true)

static func _number(v,lo:int,hi:int) -> bool:
	return (v is float or v is int) and is_finite(v) and lo<=v and v<=hi and int(v)==v

func restore(data:Dictionary) -> bool:
	if data.is_empty():
		roof_station=0
		known={}
		expansions={}
		units={}
		tracked=""
		serial=0
		return true
	if not data.get("known") is Dictionary or not data.get("expansions") is Dictionary or not data.get("units") is Dictionary: return false
	if not _number(data.get("serial"),0,100000000): return false
	for key in data.known:
		if not PLANS.has(key) or not is_same(data.known[key],true): return false
	if data.get("tracked","")!="" and not data.known.has(data.tracked): return false
	for key in data.expansions:
		if not EXTRA.has(key) or not is_same(data.expansions[key],true): return false
		if EXTRA[key][3]!="" and not data.expansions.has(EXTRA[key][3]): return false
	var restored:Dictionary=data.units.duplicate(true)
	if data.expansions.has("roof") and not restored.has("intake"): restored.intake=_gutter()
	var has_device:=false
	var taken:Array[Rect2]=[]
	for id in restored:
		if not id is String: return false
		var u=restored[id]
		if not u is Dictionary or not u.get("batch") is Dictionary: return false
		if id=="intake":
			for key in _gutter():
				if key!="batch" and u.get(key)!=_gutter()[key]: return false
		else:
			var n:=int(id.trim_prefix("unit_"))
			if n<1 or n>data.serial or id!="unit_%d"%n or not data.known.has(u.get("plan")): return false
		if not u.get("name") is String or u.name.strip_edges()=="" or u.name.length()>14: return false
		if not _number(u.get("tier"),1,3) or not _number(u.get("level"),-1,4) or not _number(u.get("x"),0,1600): return false
		if not _number(u.get("dir"),-1,1) or not u.dir or not u.get("mirror") is bool: return false
		for key in ["x","level","tier","dir"]: u[key]=int(u[key])
		if u.level<0:
			if u.batch or u.x!=0: return false
			continue
		var rect:=box(u.x,u.level,u.dir)
		var fits:=false
		if u.level==4:
			if not data.expansions.has("roof"): return false
			if id!="intake":
				if has_device or u.plan not in Catalog.ROOF_PLANS or u.x!=Catalog.PAD_X: return false
				has_device=true
			fits=true
		for zone in Catalog.spans(data.expansions):
			if zone[0]==u.level and rect.position.x>=zone[1] and rect.end.x<=zone[2]: fits=true
		if not fits: return false
		for prev in taken:
			if prev.grow(3).intersects(rect): return false
		taken.append(rect)
		var b:Dictionary=u.batch
		if not b: continue
		if b.get("line") not in PLANS[u.plan][4] or not b.get("paused") is bool: return false
		var duration:int=Catalog.LINES[b.line][2]
		if not _number(b.get("left"),0,duration) or not _number(b.get("began"),1,100000000) or not _number(b.get("last"),b.began,100000000): return false
		for key in ["left","began","last"]: b[key]=int(b[key])
		if b.paused and (b.line!="catch" or b.left==0): return false
		if b.last-b.began<duration-b.left: return false
	known=data.known.duplicate()
	roof_station=0
	expansions=data.expansions.duplicate()
	units=restored
	serial=int(data.serial)
	tracked=data.get("tracked","")
	return true
