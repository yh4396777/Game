extends RefCounted
const Relative=preload("res://core/relative_time.gd")
## 只给眼前的一步建议。物品、在途订单和生产托盘仍由原系统持有。
const C=preload("res://shop/facility_catalog.gd")
const Supply=preload("res://shop/supplies.gd")
const Fluid=preload("res://shop/facility_fluid.gd")
const MAKERS:={"rainwater":"rain","raw":"strain","energy":"power","grain":"grow","grape":"grow","leaf":"grow","distilled":"distiller"}

static func _find(s,plans:Array,installed_only:=false) -> Dictionary:
	var f=s.facilities
	for id in f.units:
		var u:Dictionary=f.units[id]
		if u.plan in plans and u.level>=0 and not u.batch and not f.production.links.has(id):
			return {"label":"去"+u.name,"target":id}
	if installed_only: return {}
	for plan in plans:
		if f.known.has(plan): return {"label":"查看"+C.PLANS[plan][0],"plan":plan}
	for plan in plans:
		if s.shop_level()>=C.PLANS[plan][1]:
			return {"label":"查看"+C.PLANS[plan][0],"plan":plan}
	return {}

# 浮窗背包可以同时移动物品。去清单前从原配方重新核对，不能沿用旧的短缺数。
static func draft_lots(arg:String)->int:
	return int(arg.get_slice(":",5)) if arg.get_slice_count(":")>5 else 1

static func missing_now(s,arg:String) -> Dictionary:
	var f=s.facilities
	var key:=arg.get_slice(":",1)
	var need:Dictionary={"energy":1}
	if arg.begins_with("plan:"): need=C.PLANS[key][3]
	elif arg.begins_with("fill:"):
		var line:=arg.get_slice(":",2)
		var fixed:=C.FIXED.has(key)
		if not fixed and not f.units.has(key): return {}
		var tier:int=f.fixed_levels[key] if fixed else f.units[key].tier
		if line in C.WATER_LINES: return Fluid.shortfall(s.inv,line,tier)
		if line=="upgrade": need=C.upgrade_cost(key if fixed else f.units[key].plan,tier)
		else:
			var spec:=C.machine_recipe(f.units[key],line,draft_lots(arg))
			if not spec: return {}
			need=spec.need
	return f.outstanding(s,need,f.available(s,need,not arg.begins_with("plan:")))

static func _consume(left:Dictionary,kind:String,n:=1) -> void:
	if left.has(kind):
		left[kind]-=n
		if left[kind]<=0: left.erase(kind)

# 图纸上有通用件规格，凭带回的旧件才能认出具体出处。
static func fitting_note(s,missing:Dictionary)->String:
	if s.flow.rank!=1: return ""
	for item in s.inv.owned():
		if not missing.has(item.kind): continue
		match item.get("landed_from",""):
			"tank": return "这款%s在雨巷水箱见过。"%C.material_name(s.inv,item.kind)
			"tools": return "这款%s在雨巷工具箱见过。"%C.material_name(s.inv,item.kind)
	for kind in ["pipe","filter","seal"]:
		if missing.has(kind): return "图注　旧水箱通用备件。"
	for kind in ["metal","wood","screw"]:
		if missing.has(kind): return "图注　旧工具箱常备料。"
	return ""

static func source(s,missing:Dictionary,cart:Array) -> Dictionary:
	if not missing or s.away() or s.day.shop=="open": return {}
	var f=s.facilities
	var left:=missing.duplicate()
	for item in s.inv.owned():
		if item.loc not in ["shelf","store"] and not s.inv.is_bin(item.loc): continue
		if not left.has(f.ingredient(item.kind,left)) or f.reserved(s,item): continue
		var loc:String=item.loc
		item.loc="bag" # owned() 返回副本，用真实投料规则检查陈列品。
		if f.material_error(item,false)!="": continue
		var cabinet:String=s.inv.bin_name(loc) if s.inv.is_bin(loc) else ("主陈列柜" if loc=="shelf" else "仓库")
		return {"label":"去"+cabinet+"取料","target":loc}
	var waiting:=""
	for id in f.units:
		var u:Dictionary=f.units[id]
		if u.level<0 or not u.batch or not u.batch.left and f.tray(s,id).spoiled: continue
		var out:Dictionary=f.output(id).out
		for kind in out:
			var slot:String=f.ingredient(kind,left)
			if not left.has(slot): continue
			if not u.batch.left: return {"label":"去领"+C.material_name(s.inv,kind),"target":id}
			_consume(left,slot,out[kind])
			waiting=u.name+"正在生产"
	for row in s.flow.deliveries:
		var kind:String=f.ingredient(row.kind,left)
		if not left.has(kind): continue
		if row.eta<=s.day.day:
			if s.inv.fresh_factor(Supply.preview(s,row))>0: return {"label":"去一楼配送箱","target":"delivery"}
			continue
		_consume(left,kind)
		waiting="%s在途，预计%s到一楼配送箱"%[C.material_name(s.inv,row.kind),Relative.when(row.eta,s.day.day)]
	var basket:=cart.duplicate()
	for kind in cart: _consume(left,f.ingredient(kind,left))
	if left.size()==1:
		var kind:String=left.keys()[0]
		if MAKERS.has(kind):
			var maker:=_find(s,[MAKERS[kind]],Supply.STOCK.has(kind))
			if maker: return maker
	if Supply.local_open(s) and s.flow.rank>=2:
		for kind in left:
			for n in left[kind]:
				if Supply.add_error(s,basket,kind)!="": break
				basket.append(kind)
		if basket.size()>cart.size():
			return {"label":"把能源券加入清单" if left.keys()==["energy"] else "把缺的料加入清单","cart":basket}
		if cart.any(func(k):return missing.has(f.ingredient(k,missing))):
			return {"label":"查看订货清单","cart":basket}
	if waiting!="": return {"label":waiting}
	return {}

static func cooling_bin(s,kind:String) -> String:
	var cold:Array=s.facilities.chillers()
	for i in mini(cold.size(),s.power.energy):
		if s.inv.room_for(kind,cold[i])=="": return cold[i]
	return ""

static func after_claim(s,line:String,urgent:=false) -> Dictionary:
	if urgent:
		var cold:=cooling_bin(s,C.LINES[line][1].keys()[0])
		if cold!="": return {"label":"去"+s.inv.bin_name(cold)+"冷藏","target":cold}
	match line:
		"catch": return _find(s,["strain"])
		"strain": return _find(s,["distiller","purifier"])
		"clean","distill": return _find(s,["test_station"])
		"power": return {} # 供能机本身即可兑换
		_:
			# 下道工序备料齐全才指路，仍可直接售出或留用。
			for id in s.facilities.units:
				var unit:Dictionary=s.facilities.units[id]
				if unit.level<0 or unit.batch or C.decor(unit.plan) or s.facilities.production.links.has(id): continue
				var lines:=C.lines_for(unit.plan,unit.tier)
				if line in lines: continue
				for next in lines:
					var spec:=C.recipe(next,unit.tier)
					if not spec.need.keys().any(func(k):return k in C.LINES[line][1]): continue
					if next=="echo" and (s.inv.count_kind("echo")>0 or s.facilities.units.values().any(func(u):return u.batch.get("line","")=="echo")): continue
					if s.facilities.outstanding(s,spec.need,s.facilities.available(s,spec.need)): continue
					var output:String=spec.out.keys()[0]
					return {"label":"去做"+C.material_name(s.inv,output),"target":id}
			for kind in C.LINES[line][1]:
				if s.inv.list_at("bag").any(func(item):return item.kind==kind and s.inv.sellable(item)):
					return {"label":"去主陈列柜摆货","target":"shelf"}
	return {}
