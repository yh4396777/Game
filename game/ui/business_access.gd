extends RefCounted
## 入口与页内跳转共用同一判断。账本、工位与柜台仍在成交时复核实物和金额。
const Growth=preload("res://shop/growth.gd")
const Stock=preload("res://shop/supplies.gd")
const Phone=preload("res://shop/terminal.gd")
const C=preload("res://shop/facility_catalog.gd")
const Craft=preload("res://shop/handcraft.gd")

static func has_order(s)->bool:
	return not s.flow.deliveries.is_empty() or s.facilities.units.values().any(func(u):return u.has("eta"))

static func slip(s)->bool:
	if s.flow.stage!="trading": return s.flow.plans_waiting()
	return Stock.local_open(s) and has_order(s)

static func plan(s,id:String)->bool:
	return id!="tailor" and C.PLANS.has(id) and (s.facilities.known.has(id) or C.PLANS[id][1]<=s.shop_level())

static func expansion(s,id:String)->bool:
	if not C.EXTRA.has(id) or C.EXTRA[id][1]>s.shop_level(): return false
	var previous:String=C.EXTRA[id][3]
	return previous=="" or s.facilities.expansions.has(previous)

static func facility(s,arg:String)->bool:
	if s.away() or not Growth.allows(s,"facilities"): return false
	var f=s.facilities
	var page:=arg.get_slice(":",0)
	var id:=arg.get_slice(":",1)
	if page=="fixed" or page=="fill" and C.FIXED.has(id):
		return f.fixed_near(s,id) and (page=="fixed" or arg.get_slice(":",2)=="upgrade")
	match page:
		"use","manage","remove","auto","samples","discard","fill":
			if not f.units.has(id) or f.units[id].level<0: return false
			if page=="fill":
				var line:=arg.get_slice(":",2)
				var unit:Dictionary=f.units[id]
				if line=="upgrade":
					if not C.PLANS.has(unit.plan) or unit.tier>=C.MAX_TIER: return false
				elif not C.can_produce(unit.plan,line,unit.tier): return false
			if page=="samples" and f.units[id].plan!="test_station": return false
			return true
		"roof": return f.roof_station==2
		"fit":
			if f.roof_station!=2: return false
			if f.units.has(id): return f.units[id].level<0 and f.units[id].plan in C.ROOF_PLANS
			return id in C.ROOF_PLANS and f.known.has(id)
	if not Stock.local_open(s): return false
	match page:
		"shop","": return true
		"expand","furniture": return s.shop_level()>=2
		"product": return s.shop_level()>=2 and C.PRODUCTS.has(id)
		"quote": return expansion(s,id) and not f.expansions.has(id)
		"plan": return plan(s,id)
		"unlocked": return not f.known.is_empty()
		"pending": return f.units.values().any(func(u):return u.has("eta"))
		"stored": return f.units.values().any(func(u):return u.level<0 and not u.has("eta"))
		"owned": return f.units.values().any(func(u):return u.level>=0)
	return false

static func bench_offer(s,key:String)->bool:
	if not s.flow.modern or s.flow.rank>=2 or s.bench.handmade or s.bench.rack or s.bench.box or s.bench.sold: return true
	# 刚摸到零散材料时，缺布才需要去旧货行。第一件做好后再看整批旧货。
	return key=="cloth" and Craft.known(s) and s.inv.count_kind("cloth")==0

static func desk(s,arg:String)->bool:
	var tab:=arg.get_slice(":",0)
	match tab:
		"practice": return arg=="practice" and s.skills.can_rehearse(s)
		"sort": return not preload("res://shop/landed_goods.gd").stock(s).is_empty() and not s.flow.report and not s.ending
		"make": return Craft.known(s) and (arg.get_slice_count(":")<3 or Craft.shown(s,arg.get_slice(":",2)))
		"stock": return bench_offer(s,arg.get_slice(":",2) if arg.get_slice_count(":")>=3 else "cloth")
		"parts": return not s.bench.box.is_empty() or not s.bench.sold.is_empty()
	return tab in ["","rack"]

static func _market(s,arg:String)->bool:
	if s.flow.stage!="trading" or s.away(): return false
	var m=s.market
	var key:=arg.get_slice(":",1) if ":" in arg else ""
	match arg.get_slice(":",0):
		"counter": return not m.orders.is_empty() or m.debt>0 or m.partner_count(s)>0 or not m.offer(s).is_empty()
		"offer","tao": return not m.offer(s,arg=="tao").is_empty()
		"buyers": return m.partner_count(s)>0
		"partner": return not m.partner_offer(s,key).is_empty()
		"tags": return m.orders.has(key)
		"pickup": return m.orders.has(key) and s.trade.serving and s.trade.current().get("pickup","")==key
		"freight":
			if not Stock.local_open(s) or not Phone.known(s,"05"): return false
			if key=="charter": return m.flags.get("landed",false)
			return key=="" or key in m.FREIGHT and s.day.day>=3
		"canteen","pass": return m.events(s.day.day).has("water")
	return false

static func allows(s,id:String,arg:="")->bool:
	if not s.flow.modern: return true
	var f=s.flow
	match id:
		"lock": return s.skills.can_rehearse(s) if arg=="practice" else s.away()
		"mobile": return f.pocket("mobile")
		"mail":
			if arg=="opening": return f.pocket("mobile")
			if f.stage!="trading": return false
			if arg in ["draft:0","draft:1","draft:2"]: return s.day.day>=2 and not f.flags.has("reply")
			if arg.begins_with("letter:"):
				var job:=arg.get_slice(":",1)
				if job not in s.neighbours.letters(s) or s.neighbours.unread(s,job): return false
				return arg=="letter:"+job or (arg=="letter:"+job+":reply" and Stock.local_open(s) and s.neighbours.can_accept(s,job))
			if arg=="inbox": return not s.neighbours.letters(s).is_empty() or s.water_book.available(s)
			if arg=="water": return s.water_book.available(s)
			if arg=="water_vic": return s.water_book.remembered
			if arg in ["water_full","water_cover"]: return s.water_book.available(s) and s.water_book.heard and not s.water_book.filed_on
			return arg in ["","amos","notices"]
		"phone": return not s.away() and Growth.allows(s,"phone") and (arg=="" or Phone.known(s,arg))
		"supply_log": return slip(s)
		"local_stock": return Stock.local_open(s)
		"suppliers","supply","cart": return Stock.local_open(s) and f.rank>=2
		"coast","voyage": return false
		"quay": return s.coast.landing!="" and s.coast.available(s)
		"pilot": return s.coast.launch_ready(s)
		"delivery": return f.stage=="trading" and not s.away() and f.deliveries.any(func(row):return row.eta<=s.day.day)
		"shop_rank": return Stock.local_open(s) and Growth.allows(s,"upgrade")
		"management": return false
		"build": return Stock.local_open(s) and (Growth.allows(s,"facilities") or s.installs.get("decor",{}) or not s.gear.current(s).is_empty())
		"desk": return Growth.allows(s,"workshop") and s.bench.available(s) and desk(s,arg)
		"facilities": return facility(s,arg)
		"market": return _market(s,arg)
	return true

static func offered(p,intent:String)->bool:
	return p.visible and p._choices.any(func(b):return is_instance_valid(b) and not b.disabled and b.get_meta("intent","")==intent)

static func at_threshold(g)->bool:
	if g.paused or g.focus_lost or g.world.stair or g.s.coast.landing!="" or g.s.away(): return false
	if not g.world.places.has("door"): return false
	var door:Array=g.world.places.door
	return g.s.level==door[1] and absf(g.s.feet.x-float(door[0]))<=47.

static func command(g,op:String,param:String)->bool:
	var s=g.s
	var p=g.panel
	match op:
		"depart","claim","aid","routes","mark":
			if g.focus_lost or g.paused or g.world.stair: return false
			if op=="depart" and s.flow.stage=="intro":
				return param=="street" and not p.visible and g.world.nearby()=="door"
			if s.flow.stage!="trading" or p.page not in ["night","routes"] or p.arg in ["papers","filter"]: return false
			if op in ["routes","mark"]:
				if not s.away() or s.harbor.roaming or param.is_empty(): return false
			elif not at_threshold(g) or p.page!="night" or p.arg!="": return false
			elif not p.card or not p.card.has_method("ready_for") or not p.card.ready_for(op+("/"+param if param!="" else "")): return false
			return offered(p,op+("/"+param if param!="" else ""))
		"register_port": return not g.paused and not g.focus_lost and p.visible and Phone.known(s,param)
		"phone","shop_rank","build": return allows(s,op,param)
		"shop": return offered(p,"shop/"+param) and facility(s,param)
		"supplier": return offered(p,"supplier/"+param)
		"market":
			if param.begins_with("freight"):
				if g.paused or g.focus_lost or not _market(s,param) or s.coast.landing!="": return false
				if not ((p.page=="phone" and p.arg=="05") or (p.page=="market" and p.arg.begins_with("freight"))): return false
			return param=="tao" or offered(p,"market/"+param)
		"page":
			if not offered(p,"page/"+param): return false
			return allows(s,param.get_slice(":",0),param.get_slice(":",1) if ":" in param else "")
		"facility":
			if p.page!="facilities" or not facility(s,p.arg): return false
			if param.begins_with("fill:"): return facility(s,param)
		"desk_do": return p.page=="desk" and allows(s,"desk",p.arg) and offered(p,"desk_do/"+param)
		"deal":
			if p.page!="market" or not _market(s,p.arg): return false
			if param.begins_with("charter:") or param.begins_with("freight:"):
				if g.paused or g.focus_lost or s.coast.landing!="" or not p.arg.begins_with("freight:"): return false
				if param.begins_with("charter:") != (p.arg=="freight:charter"): return false
			return offered(p,"deal/"+param)
	return true
