extends RefCounted
## One save owns one economy. The scene only dispatches player commands.
const Day = preload("res://shop/day.gd")
const Trade = preload("res://shop/trade.gd")
const Workshop = preload("res://shop/workshop.gd")
const Inventory = preload("res://pack/inventory.gd")
const Run = preload("res://raid/run.gd")
const Air = preload("res://raid/air.gd")

var local_trade=preload("res://shop/street_trade.gd").new()
var coast=preload("res://shop/coastal.gd").new()
var neighbours=preload("res://shop/neighbourhood.gd").new()
var pickup=preload("res://story/pickup.gd").new()
var water_book=preload("res://story/water_book.gd").new()
var foley=preload("res://shop/foley.gd").new()
var parcel=preload("res://shop/parcel.gd").new()
var display=preload("res://shop/window_display.gd").new()
var flow=preload("res://core/day_flow.gd").new()
var facilities=preload("res://shop/facilities.gd").new()
var records=preload("res://raid/record_story.gd").new()
var day = Day.new()
var trade = Trade.new()
var inv = Inventory.new()
var run = Run.new()
var gear = preload("res://raid/gear.gd").new()
var harbor = preload("res://raid/harbor.gd").new()
var industry = preload("res://shop/industry.gd").new()
var skills = preload("res://shop/skills.gd").new()
var bench = preload("res://shop/bench.gd").new()
var stitch = preload("res://shop/stitch.gd").new()
var market = preload("res://shop/market.gd").new()
var copy := preload("res://core/catalog.gd").read()
var body=preload("res://core/body.gd").new()
var run_id := ""
var ending := {}
var power := {"energy":0}
var draw_seed: int
var note := false
var tao := false
var relief := false
var feet := Vector2(512,315)
var level := 3
var installs := {}
var broadcast := false
var unlocked := false
var tuning := 884
var torch := ""
var restore_issue := ""
# 物件编号只留在这次拒读诊断里。读档提示不引用存档里的自由文本。
var restore_detail := ""

func new_game(seed_value:int) -> void:
	pickup=preload("res://story/pickup.gd").new()
	water_book=preload("res://story/water_book.gd").new()
	draw_seed=seed_value
	run_id=Crypto.new().generate_random_bytes(16).hex_encode()
	skills.disabled=true
	flow.fresh(self)
	run.untimed=true

func buy_back() -> String:
	return harbor.buy_back(self)

func wearing_glasses() -> bool:
	for uid in inv.equipped.values():
		if inv.items.get(uid,{}).get("kind")=="shades": return true
	return false

func die(causes:Array) -> void:
	if not ending.is_empty() or causes.is_empty(): return
	ending={"run_id":run_id,"day":day.day,"causes":causes.duplicate(),"rank":shop_level(),"cash":day.cash}
	trade.serving=false
	flow.report.clear()

func shop_level() -> int:
	return flow.rank if flow.modern else trade.level

func weather_name() -> String:
	return preload("res://world/climate.gd").forecast(day.day,posmod(draw_seed,65521))

func start(seed_value: int) -> void:
	draw_seed = seed_value
	inv.init_stock()
	inv.add("flashlight","bag",55,"店里的旧手电")
	market.morning(self)
	trade.prune(inv)
	trade.generate(day, draw_seed, market.flags, market.orders)

func away() -> bool:
	return day.raid == "away"

func enter(area := "",filter_day:=0) -> String:
	if coast.landing!="": return "先把船开回店里。"
	if filter_day!=0:
		if area!="trail" or filter_day!=day.day or not Air.offered(self): return "换芯前再看看包里的东西。"
		if day.cash<Air.FEE: return "换芯还差 %d G。"%(Air.FEE-day.cash)
	if flow.modern:
		var why:String=flow.can_leave(self)
		if why!="": return why
		if flow.stage=="intro": area="street"
	if day.raid != "fresh" or (day.hour < 18 and flow.stage!="intro") or day.hour >= 22 or day.shop == "open" or day.pressure >= 5:
		return "夜探时段为 18:00 至 22:00"
	if not harbor.can_start(area): return "要先走到那里，修通近路"
	day.raid = "away"
	run = Run.new()
	run.untimed=flow.modern
	run.begin(day.pressure)
	run.link(self)
	inv.extra_slots = industry.bonus_slots()
	feet = Vector2(388,615)
	level = 1
	var error: String = harbor.enter(self,area)
	if error != "":
		day.raid = "fresh"
		inv.extra_slots = 0
		return error
	if flow.stage=="intro": flow.walk(self)
	else:
		Air.start(self,filter_day!=0)
		records.depart(self)
	day.record("进入"+harbor.title())
	return ""

func finish(success: bool) -> String:
	if not away():
		return ""
	if run.lethal or not ending.is_empty():
		die(["探索事故"])
		return "营业终止"
	if flow.stage=="walk": return flow.return_home(self)
	var exhausted:bool=Air.active(self) and run.remaining<=0.
	if exhausted: success=false
	var best:Dictionary={}
	for item in inv.pending_loot():
		if best.is_empty() or inv.base_value(item)>inv.base_value(best): best=item
	harbor.finish(self,success)
	harbor.roaming=false
	harbor.trail.road={}
	run.air_capacity=0.
	inv.finish_run(success)
	if not lit(): torch=""
	records.finish(self,success)
	inv.unload_extra()
	day.hour = 22
	day.raid = "returned"
	feet = Vector2(305,615)
	level = 1
	var result := "撤离成功" if success else "撤回店里了。"
	if exhausted: result="滤罐耗尽，撤回店里了。"
	elif flow.modern and not success and run.health<=0: result="伤得太重，撤回店里了。"
	if not success and best: result+=inv.info(best.kind).name+"没能带回来。"
	day.record(result)
	if success and flow.modern:
		var landed:String=flow.counter_book.home_note(self)
		if best and preload("res://raid/find_grade.gd").is_red(best.kind):
			landed="绝品 · %s带回来了。"%inv.info(best.kind).name
		if landed!="":
			result=landed
			day.record(landed)
	# 店门和站台都要等实物入账后才认出可用的手作材料。
	if success and flow.modern and not flow.flags.has("hand_hint") and not flow.counter_book.arrivals.is_empty():
		const Craft=preload("res://shop/handcraft.gd")
		var source:=Craft.first_material(self)
		if source!="":
			var hint:=Craft.hint(self,source)
			flow.flags.hand_hint=source
			day.record(hint)
			return result if best and preload("res://raid/find_grade.gd").is_red(best.kind) else hint
	return result

func close_day(use_can := false,supper_cost:=0) -> String:
	if coast.landing!="": return "船还在外港。"
	if inv.extra_slots>0: return "先把临时格的物品卸下"
	var tutorial:bool=flow.stage=="ready"
	var weather:=weather_name()
	if flow.modern:
		if use_can or supper_cost!=0: return "要垫垫肚子，先打开背包。"
		var why:String=flow.sleep_error(self)
		if why!="": return why
		var forecast:Dictionary=body.forecast()
		if not forecast.causes.is_empty():
			die(forecast.causes)
			return ""
		if not body.sleep(day.day): return "今晚已经睡过了。"
		preload("res://pack/consumables.gd").overnight(inv,day.day,facilities.cooling(self))
		flow.before_sleep(self)
	if not tutorial and (day.hour!=22 or day.shop=="open" or away() or day.pressure>=5): return "晚上十点回店歇下吧。"
	var err:=""
	if not tutorial:
		market.settle(self)
		industry.before_night(self)
		err=day.settle(inv,industry,use_can,supper_cost>0)
	if err == "" and day.pressure < 5:
		if not tutorial:
			industry.after_night(self)
			bench.charge(self)
			facilities.next_day(self,weather)
		records.daily(self)
		for unit in inv.owned():
			if unit.kind=="echo": inv.items[unit.id].loops = 5
		day.outside = [10,8,9,7,6,8,4,6,5,8,9,4,6,8][(day.day-1)%14]
		if flow.modern and weather_name()=="高温": day.outside=34
		day.temperature = day.outside + 4 + skills.insulation()
		if flow.modern:
			market.flags.shop_rank=flow.rank
			market.flags.private_disc=records.flags.has("private")
			market.flags.familiar=flow.flags.has("bought_glasses") and wearing_glasses()
		if flow.modern: harbor.morning(self)
		market.morning(self)
		if flow.modern: facilities.production.bakery.morning(self)
		trade.prune(inv)
		trade.generate(day, draw_seed, market.flags, market.orders,self if flow.modern else null)
		bench.morning(self)
		if flow.modern:
			display.prune(self)
			parcel.morning(self)
			neighbours.morning(self)
			coast.morning(self)
		if tutorial: trade.teach(water_book.public_name)
		if flow.modern:
			pickup.schedule(self)
			prepare_counter()
		if flow.modern:
			feet=Vector2(284,465)
			level=2
		else:
			feet = Vector2(512,315)
			level = 3
	return err

func prepare_counter() -> void:
	if flow.stage!="trading" or day.shop!="fresh" or trade.queue.is_empty(): return
	preload("res://shop/walk_ins.gd").prepare(self)

func carried(kind: String) -> Dictionary:
	for it in inv.list_at("bag"):
		if it.kind==kind and (flow.modern or it.get("order","")==""): return it
	return {}

func lit() -> bool:
	return torch!="" and light_source(torch)

func light_source(id:String) -> bool:
	var it:Dictionary=inv.items.get(id,{})
	return it.get("kind") in ["flashlight","lamp_oil"] and it.loc=="bag" and (flow.modern or it.get("order","")=="")

func carried_light() -> String:
	if lit(): return torch
	if light_source(inv.held): return inv.held
	return carried("flashlight").get("id",carried("lamp_oil").get("id",""))

func switch_light(id:="") -> String:
	if lit() and (id=="" or id==torch):
		torch = ""
		return ""
	if id=="": id=carried_light()
	if not light_source(id): return "包里没有能点亮的灯。"
	torch=id
	return ""

func echo_left() -> int:
	var unit := carried("echo")
	if unit.is_empty(): return 0
	return clampi(int(unit.get("loops",5)),0,5)

func can_echo() -> bool:
	return echo_left()>0

func use_echo() -> bool:
	if not can_echo(): return false
	var unit := carried("echo")
	inv.items[unit.id].loops = echo_left()-1
	return true

func changed() -> void:
	display.prune(self)
	records.changed(self)
	trade.prune(inv)
	if not lit(): torch = ""
	if day.raid == "returned": inv.unload_extra()
	harbor.changed(self)
	if not away():
		return
	for item in inv.owned():
		if item.home == "relief" and not relief:
			relief = true
			day.record("首周救济已发放")
		if item.kind == "clue" and not note:
			note = true
			if not market.flags.has("lid"): market.flags.lid = false
			day.record("找到一只旧饭盒")

# 拿到饭盒和翻开盒盖是两件事。
func lid_read() -> bool:
	return market.flags.get("lid",false)

func after_sale(id: String) -> int:
	var meals: int = inv.count_kind("meal")
	var water: int = inv.count_kind("water")
	for i in trade.batch(inv,id):
		if i.get("order","")!="": continue
		if i.kind=="meal": meals-=1
		if i.kind=="water": water-=1
	return mini(water,meals)

func protected_sale(id: String) -> bool:
	for i in trade.batch(inv,id):
		if i.get("order","")!="": return true
		if i.kind in ["meal","water"] and (i.loc=="kitchen" or inv.count_kind(i.kind)-trade.batch(inv,id).size()<market.reserve[i.kind]): return true
	return false

func sell(id: String, delegate := false) -> String:
	var guest: Dictionary = trade.current()
	var items: Array = trade.batch(inv,id,delegate)
	var amount: int = trade.quote(inv,id,delegate)
	if delegate and (not industry.on_duty("clerk") or not market.authorised or guest.get("story",true) or items.is_empty() or items[0].kind!=guest.kind or inv.count_kind(guest.kind)-items.size()<market.reserve.get(guest.kind,0)):
		return "未授权代售"
	var err: String = trade.sell(day,inv,id,delegate)
	if err=="":
		market.sold(self,items,guest,amount,delegate)
		if guest.get("sale_visit")=="meal": pickup.fed=true
		records.changed(self)
		bench.concert_sale(self,guest,items)
		for item in items:
			if item.has("device"):
				item.device.holder=guest.name
				bench.outside[item.id]=item.device
		if not lit(): torch=""
	return err

func delegate_sale() -> String:
	if flow.modern: return ""
	if not industry.on_duty("clerk") or not market.authorised or trade.serving: return ""
	var guest: Dictionary = trade.current()
	if guest.is_empty() or guest.story or guest.seller: return ""
	for i in inv.list_at("shelf"):
		if i.kind!=guest.kind or trade.quote(inv,i.id,true)<=0: continue
		trade.start_service()
		if sell(i.id,true)=="": return i.kind
		trade.serving=false
	return ""

func shortage() -> void:
	var guest: Dictionary = trade.current()
	if guest.get("important",false) or guest.get("pickup","")!="": return
	market.missed(self)
	if guest.is_empty() or guest.story or guest.seller: return
	if market.options(self,guest.kind,int(guest.get("min_q",1))).size()<guest.get("qty",1):
		industry.shortage(self,guest)

func dump() -> Dictionary:
	return {"run_id":run_id,"body":body.dump(),"power":power.duplicate(),"ending":ending.duplicate(true),
		"water_book":water_book.dump(),"pickup":pickup.dump(),
		"local_trade":local_trade.dump(),"coast":coast.dump(),"neighbours":neighbours.dump(),"foley":foley.dump(),"display":display.dump(),"parcel":parcel.dump(),"flow":flow.dump(),"facilities":facilities.dump(),"records":records.dump(),"bench":bench.dump(),"stitch":stitch.dump(),"gear":gear.dump(),"skills":skills.dump(), "harbor":harbor.dump(), "market":market.dump(), "industry":industry.dump(), "day":day.dump(), "trade":trade.dump(), "inventory":inv.dump(), "run":run.dump(),
		"world":{"seed":draw_seed, "x":feet.x, "floor":level, "tao":tao, "note":note, "relief":relief,
			"installs":installs.duplicate(true),"broadcast":broadcast,"unlocked":unlocked,"tuning":tuning,"torch":torch}}

func restore(data: Dictionary) -> bool:
	restore_issue=""
	restore_detail=""
	# Reject foreign snapshots before inventory, calendar or quest state can change.
	if not data.get("flow") is Dictionary or data.flow.get("design")!=flow.VERSION or data.flow.has("legacy"):
		restore_issue="存档版本不兼容"
		return false
	for part in ["inventory","day","trade","run","world","harbor","market","industry","facilities","records","gear","skills","bench","stitch","local_trade","coast","neighbours","foley","display","parcel","body","power","ending"]:
		if not data.get(part) is Dictionary: return false
	if not data.get("water_book") is Dictionary or not data.get("pickup") is Dictionary: return false
	if not data.get("run_id") is String or (data.flow.get("modern")==true and data.run_id.is_empty()): return false
	if not data.power.has("energy") or not data.ending.is_empty(): return false
	if not data.inventory.get("field") is Dictionary or not data.inventory.field.has("originals"): return false
	if not data.world.has_all(["seed","x","floor","tao","note","relief","installs","broadcast","unlocked","tuning","torch"]): return false
	# 存档将 64 位种子按十进制原样写回整数。只有 JSON 浮点数要额外检查安全精度。
	if not data.world.seed is int and not flow.whole(data.world.seed): return false
	# 夜市里卖走的是本日摊位上的那一件。核对现货前先恢复当天抽签依据。
	draw_seed=int(data.world.seed)
	if not inv.restore(data.inventory):
		return false
	if not gear.restore(data.gear): return false
	if not skills.restore(data.skills): return false
	if not harbor.restore(data.harbor): return false
	if not market.restore(data.market,inv): return false
	if data.world.note and not market.flags.get("lid") is bool: return false
	if not industry.restore(data.industry): return false
	if not day.restore(data.day): return false
	run_id=data.run_id
	if not body.restore(data.body,day.day): return false
	var energy=data.power.energy
	if not flow.whole(energy) or energy<0: return false
	power.energy=int(energy)
	if not trade.restore(data.trade): return false
	if not bench.restore(data.bench,self): return false
	if not preload("res://shop/till_antique.gd").valid_queue(self): return false
	if not stitch.restore(data.stitch) or not stitch.valid(self): return false
	if not run.restore(data.run): return false
	if not flow.restore(data.flow,self): return false
	trade.counter_book=flow.counter_book
	if not Air.valid(self):
		restore_issue="夜探滤罐余量无效"
		return false
	if flow.modern:
		if skills.saw_lock and flow.stage!="trading": return false
		if skills.progress.has("pick")!=skills.studied.has("pick"): return false
		if skills.progress.has("pick") and (not skills.saw_lock or skills.studied.pick<1 or skills.studied.pick>day.day): return false
		for item in inv.items.values():
			if item.get("order","")!="": return false
		day.pressure=0
		industry.duty.clear()
		skills.disabled=true
	run.untimed=flow.modern
	run.link(self)
	trade.event_driven=flow.modern
	day.event_driven=flow.modern
	if not facilities.restore(data.facilities,day.day) or not records.restore(data.records,self): return false
	if not inv.sync_cabinets(facilities.units): return false
	# A consumed vessel still belongs to one machine until collection. It
	# cannot also be an installed cell, a story original or a second batch.
	var in_use:={}
	for item in inv.items.values():
		if item.has("battery"): in_use[item.battery.id]=true
	for record in inv.field.originals.values(): in_use[record.id]=true
	for id in facilities.units:
		var unit:Dictionary=facilities.units[id]
		for uid in unit.batch.get("vessels",[]):
			if in_use.has(uid) or not inv.issued(uid) or inv.items.has(uid):
				restore_issue=_restore_problem("机器里用的容器和库存对不上","设施「%s」的容器 %s 归属冲突"%[unit.name,str(uid).left(16)])
				return false
			in_use[uid]=true
	for field in ["foley","display","parcel"]:
		if not get(field).restore(data[field]): return false
	if not neighbours.restore(data.neighbours,self): return false
	display.prune(self)
	var w: Dictionary = data.world
	level = clampi(int(w.floor),0,3)
	feet = Vector2(float(w.x),765-level*150)
	tao = w.tao
	note = w.note
	relief = w.relief
	if flow.modern and not harbor.TrailRun.Bottom.consistent(self): return false
	harbor.lines.reconcile(self)
	if not local_trade.restore(data.local_trade,self): return false
	if not coast.restore(data.coast,self):
		restore_issue="停船的位置或当面收款的记录不符。"
		return false
	if not pickup.restore(data.pickup,self):
		restore_issue="取货人的来访记录与订单对不上。"
		return false
	if not water_book.restore(data.water_book,self,in_use):
		restore_issue="第十一卷的来历或交接记录对不上。"
		return false
	if not pickup.consistent(self,in_use):
		restore_issue="柜台来客、寄存物和原带的交接记录不符。"
		return false
	torch = w.torch
	if flow.modern:
		restore_issue=_reference_error(data)
		if restore_issue!="": return false
	if not lit(): torch=""
	broadcast = w.broadcast
	unlocked = w.unlocked
	tuning = clampi(int(w.tuning),880,1080)
	preload("res://shop/placement.gd").restore(self,w.installs)
	return harbor.reconcile(self) if flow.modern else true

func _restore_problem(message:String,detail:String)->String:
	restore_detail=detail
	return message

# Validate cross-references after each module has checked its own records.
func _reference_error(data:Dictionary) -> String:
	if (trade.memories.has("rain_statement") or trade.queue.any(func(g):return g.id=="rain_return" and g.kind=="cell")) and not records.counter.visited:
		return "邱平的录音机缺少夜市旧货摊的来往记录。"
	if flow.settled>=day.day or (flow.settled>0 and body.last_sleep!=flow.settled):
		return _restore_problem("就寝日期和打烊记录对不上","第 %d 日的睡眠结算记录不一致"%day.day)
	if torch!="" and not lit(): return _restore_problem("随身物品里找不到手电筒","找不到随身手电筒 %s"%torch.left(16))
	for uid in data.trade.holds:
		if not inv.items.has(uid): return _restore_problem("留给客人的货不在库存里","预留品 %s 已缺失"%uid.left(16))
	var pickups:={}
	for guest in trade.queue:
		if guest.has("lot"):
			var days:int=flow.counter_book.familiar(guest.id,guest.kind)
			var expected:=3 if days>=2 and trade.level>=3 else 2
			if days==0 or guest.lot!=expected or not guest.get("local_pick",false) or guest.story or guest.seller or guest.kind in ["water","milk","juice","soda"]:
				return _restore_problem("熟客上次买的东西和账本对不上","顾客复购与实际成交记录不符")
		if not guest.has("pickup"): continue
		var id:String=guest.pickup
		if pickups.has(id): return _restore_problem("同一张取货单重复登记了","取货单「%s」重复登记"%id.left(24))
		pickups[id]=true
		var order:Dictionary=market.orders.get(id,{})
		if not order: return _restore_problem("找不到取货人对应的订单","取货人「%s」缺少订单 %s"%[guest.name.left(18),id.left(24)])
		if order.due!=day.day or guest.kind!=order.kind or guest.budget!=order.total-order.deposit:
			return _restore_problem("取货单的日期、货物或尾款不符","取货单「%s」的日期、货物或尾款不符"%id.left(24))
	for id in market.orders:
		if market.flags.has("result:"+id) or market.refunds.has(id):
			return _restore_problem("待交货的订单里有一笔已经结清","订单「%s」已有结算记录"%id.left(24))
	var mark=data.get("reading",{})
	if not mark is Dictionary: return "对话进度格式有误"
	if mark and (not trade.serving or trade.queue.is_empty() or mark.get("day")!=day.day or mark.get("visit")!=trade.arrived or mark.get("guest")!=trade.queue.front().id):
		return "对话记录与本次来客不符"
	return ""


# Salvage a small part from a separate inner compartment. Opening a compartment
# does not grant an inventory item directly. It still has to fit and make it home.
const CASES := {
	"shore":["street","油布匣",["oilskin","cord","wax"]],
	"office":["ferry","电工匣",["coil","lens","spring"]],
	"sealed":["depot","零件匣",["spring","coil","metal"]]
}

func can_pick() -> bool:
	return skills.knows("pick") and (not flow.modern or not carried("lockpick").is_empty())

func case_available(loc: String) -> bool:
	if harbor.TrailRun.Bottom.eligible(loc): return harbor.TrailRun.Bottom.available(self,loc)
	if not away() or loc not in CASES or harbor.area!=CASES[loc][0]: return false
	if loc=="shore" and harbor.tide(day.day)!="low": return false
	var last := int(market.flags.get("case:"+loc,-3))
	if day.day<last+3: return false
	var stamp: String=CASES[loc][1]
	for item in inv.items.values():
		if (item.loc==loc or item.home==loc) and item.origin==stamp: return false
	return true

func open_case(loc: String) -> String:
	if not can_pick() or not case_available(loc): return "匣子仍锁着。"
	if harbor.TrailRun.Bottom.eligible(loc): return harbor.TrailRun.Bottom.pry(self,loc)
	var spec: Array=CASES[loc]
	var turn := floori((day.day-1)/3.0)
	var kind: String=spec[2][turn%spec[2].size()]
	var rng := RandomNumberGenerator.new()
	rng.seed=hash([draw_seed,loc,turn])
	if inv.add(kind,loc,harbor.quality(rng),spec[1])=="": return "先给匣里的零件腾个位置。"
	market.flags["case:"+loc]=day.day
	skills.practice("pick")
	return ""

func key_in_bag() -> bool:
	for item in inv.list_at("bag"):
		if item.kind=="brass" and item.get("order","")=="": return true
	return false

func can_seek_aid() -> bool:
	if coast.landing!="": return false
	if day.pressure<3 or day.pressure>=5 or day.raid!="fresh" or day.hour<18 or day.hour>=22 or day.shop=="open":
		return false
	return not flow.modern or (flow.stage=="trading" and flow.can_leave(self)=="")

func seek_aid() -> String:
	if not can_seek_aid(): return "今晚不能求助"
	var original: Dictionary = inv.dump()
	for kind in ["meal","water"]:
		var added := ""
		for loc in ["kitchen","bag","shelf","store"]:
			added = inv.add(kind,loc,24,"小满 · 短途求助")
			if added!="": break
		if added=="":
			inv.restore(original)
			return "腾出放一餐一水的地方"
	# 求助占用当晚外出。事件制时钟不能等待，按夜探归来的时间落账。
	if day.event_driven: day.hour = 22
	else: day.wait_until(22)
	day.raid = "returned"
	day.record("小满把自己的那份饭和水塞给了我。")
	market.flags.aid = true
	return ""
