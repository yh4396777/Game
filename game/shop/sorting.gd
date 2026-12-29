extends RefCounted
## 只在手作台决定这一件旧料的去向。所有报价都带实物号，复核后同一件只能交割一次。
const Goods=preload("res://shop/landed_goods.gd")
const Craft=preload("res://shop/handcraft.gd")
const Inventory=preload("res://pack/inventory.gd")
const Advice=preload("res://shop/transfer_advice.gd")
const USES:=["sell","pack","upkeep"]
const ENGINE_USES:=["sell","strip","pack","upkeep"]
# 料名、配料和维修部位。第一件永远是亲自选中的，辅料优先用低品相的闲料。
const WORK:={
	"cloth":["patch",[],"糊窗缝"],
	"cord":["gloves",["patch"],"捆紧风挡"],
	"wood":["plank",["screw"],"补门板"],
	"plank":["kit",["wire","screw"],"补门板"],
	"metal":["fitting",["screw"],"补炉壁"],
	"fitting":["kit",["cloth","wire"],"紧固窗框"],
	"screw":["kit",["wire","cloth"],"紧固窗框"],
	"spring":["kit",["wire","cloth"],"修回弹门闩"],
	"wire":["kit",["screw","cloth"],"接好充电线"],
	"lens":["flashlight",["tin","wire","cell"],"补窗玻璃"],
	"tin":["flashlight",["lens","wire","cell"],"补炉管"],
	"cell":["flashlight",["tin","wire","lens"],"接入备用电池"],
	"bulb":["flashlight",["tin","lens","cell"],"修好充电灯"],
	"coil":["kit",["screw","cloth"],"重绕发电线圈"],
	"filter":["spare_filter",["cloth"],"清理炉头"],
	"soap":["raincoat",["oilskin","cord"],"清洗炉网"],
	"seal":["boots",["oilskin","cord"],"封窗缝"],
	"insulation":["gloves",["cord"],"补屋顶隔热层"],
	"wax":["raincoat",["cloth","cord"],"封窗缝"],
	"oilskin":["raincoat",["cord"],"钉风挡"],
	"electronic":["flashlight",["tin","lens","cell"],"修充电器"],
	"industrial_part":["kit",["wire","cloth"],"修发电机"],
	"dynamo":["field_dynamo",["kit","wire"],"修好接入铺里"],
	"pipe":["kit",["wire","screw"],"换炉管"]
}
const POWER:=["cell","coil","wire","bulb","electronic","industrial_part"]
const WARM:=16

static func options(kind:String) -> Array:
	return ENGINE_USES if kind=="dynamo" else USES

static func quote(s,id:String,use:String) -> Dictionary:
	var lot:Dictionary=s.inv.items.get(id,{})
	if not lot.has("landed_from") or use not in options(lot.kind) or not WORK.has(lot.kind): return {}
	var engine:bool=lot.kind=="dynamo"
	if engine and not Goods.valid(lot,s.inv.Field): return {}
	if s.away() or not s.flow.modern or s.flow.stage!="trading" or not s.bench.available(s) or s.flow.report or s.ending: return {}
	if not s.inv.is_owned_location(lot.loc) or lot.home!="": return {}
	var job:Array=WORK[lot.kind]
	var plan:={"id":id,"use":use,"kind":lot.kind,"parts":[lot.duplicate(true)],"error":"","detail":"","result":"","day":s.day.day}
	if not Craft._free(s,lot) or Craft._promised(s,lot):
		plan.error="已留用或许给客人。"
	match "pack" if engine and use=="upkeep" else use:
		"sell":
			var coins:=maxi(1,floori(s.inv.info(lot.kind).price*(.32+.003*lot.q)))
			if s.flow.counter_book.premium(lot,s.day.day)>0: coins=maxi(10,coins)
			plan.coins=coins
			plan.result="旧货行收料"
			if engine: plan.result="整机交旧货行"
			plan.detail="交货收 %d G"%coins
		"strip":
			plan.result="拆出铜线和线圈"
			plan.detail="电子装配台能用来做零件"
			plan.outputs=["wire","wire","coil"]
			plan.q=lot.q
			plan.cost=lot.get("cost",0)
		"pack":
			var missing:=PackedStringArray()
			var names:=PackedStringArray()
			var sum:int=lot.q
			var cost:int=lot.get("cost",0)
			for kind in job[1]:
				var extra:Dictionary={}
				var name:String=s.inv.info(kind).name
				for part in s.inv.items.values():
					if Goods.special_cord(part) or Goods.special_oilskin(part): continue
					if part.kind!=kind or not Craft._free(s,part) or Craft._promised(s,part): continue
					if extra.is_empty() or part.q<extra.q or (part.q==extra.q and part.id<extra.id): extra=part
				if not extra:
					missing.append(name)
					continue
				plan.parts.append(extra.duplicate(true))
				sum+=extra.q
				cost+=int(extra.get("cost",0))
				names.append(name)
			plan.product=job[0]
			plan.q=maxi(1,floori(float(sum)/plan.parts.size()))
			plan.cost=cost
			plan.extra=s.flow.counter_book.craft_pay(s,plan.parts.map(func(i):return i.id))
			plan.braid=Goods.special_cord(lot)
			plan.printed=Goods.special_oilskin(lot)
			plan.result=Goods.BRAID if plan.braid else s.inv.info(plan.product).name
			if plan.printed: plan.result=Goods.PRINT_COAT
			plan.detail="另用"+"、".join(names) if names else "裁好后放进背包"
			if plan.braid: plan.detail+="，掌心能抓牢湿锚链"
			if plan.printed: plan.detail+="，西潮能过泄水管"
			if missing and plan.error=="": plan.error="缺"+"、".join(missing)
			if plan.error=="" and not Advice.gaps(s,plan.parts.map(func(i):return i.id)).is_empty(): plan.error="这批料还要交订单。"
			if plan.error=="" and cost>2147483647: plan.error="成本太高，换些料。"
			if engine:
				if use=="pack":
					plan.detail="接通老泵房的电车道"
				else:
					plan.result=job[2]
					plan.power=true
					plan.start=s.power.energy
					plan.detail="立即供电一格，每晨再充一格"
					plan.extra=0
					plan.erase("q")
					if s.bench.generator: plan.error="铺里的机座已经装满了。"
		"upkeep":
			plan.result=job[2]
			plan.power=lot.kind in POWER
			if plan.power:
				plan.start=s.power.energy
				plan.detail="铺内储能 %d → %d"%[plan.start,plan.start+1]
			else:
				plan.start=s.day.temperature
				plan.finish=mini(WARM,plan.start+2)
				plan.rest=minf(8.,100.-s.body.stamina)
				plan.detail="室温 %d → %d °C"%[plan.start,plan.finish]
				if plan.rest>=1.: plan.detail+="　体力 ＋%d"%floori(plan.rest)
				if plan.start>=WARM: plan.error="店里够暖了。"
	return plan

static func commit(s,plan:Dictionary) -> String:
	if not plan or plan!=quote(s,plan.get("id",""),plan.get("use","")): return "眼前的东西变了，重新选一次。"
	if plan.error!="": return plan.error
	var lot:Dictionary=plan.parts[0]
	var material:=Goods.title(lot,s.inv.info(lot.kind).name)
	var text:String
	match plan.use:
		"strip":
			var trial:=Inventory.new()
			if not trial.restore(s.inv.dump()): return "先理一理背包。"
			trial.remove(lot.id)
			for i in plan.outputs.size():
				var part:String=trial.add(plan.outputs[i],"bag",plan.q,"分洪闸 · 旧机绕组")
				if part=="": return "背包装不下绕组，发电机还在。"
				trial.items[part].material=material
				trial.items[part].cost=plan.cost if i==2 else 0
			if not s.inv.restore(trial.dump()): return "背包没理好，发电机还在。"
			s.bench.handmade=true
			text="从旧机拆出两束铜线、一只线圈。"
		"pack":
			var trial:=Inventory.new()
			if not trial.restore(s.inv.dump()): return "先理一理背包。"
			var names:=PackedStringArray()
			for part in plan.parts:
				names.append(Goods.title(part,s.inv.info(part.kind).name))
				trial.remove(part.id)
			var source:String=plan.result if plan.braid or plan.printed else "手作台"
			if plan.kind=="dynamo": source=Goods.MOBILE
			var made:String=trial.add(plan.product,"bag",plan.q,source)
			if made=="": return "背包装不下成品，原料还在。"
			trial.items[made].cost=plan.cost
			trial.items[made].material="、".join(names)
			if plan.braid: trial.items[made].braided=true
			if plan.printed: trial.items[made].printed=true
			if not s.inv.restore(trial.dump()): return "背包没理好，原料还在。"
			s.flow.counter_book.made(s,plan.parts.map(func(i):return i.id),made)
			s.bench.handmade=true
			text="把"+"、".join(names)+"做成"+plan.result+"，放进背包。"
			if plan.kind=="dynamo": text="便携发电机修好了，已装进背包。"
		"upkeep":
			for part in plan.parts: s.inv.remove(part.id)
			if plan.kind=="dynamo":
				s.bench.generator={"id":lot.id,"source":lot.landed_from,"installed":plan.day,"last":plan.day}
				s.bench.handmade=true
			if plan.power: s.power.energy+=1
			else:
				s.day.temperature=plan.finish
				s.body.stamina+=plan.rest
			text="用"+material+plan.result+"。"+plan.detail
			if plan.kind=="dynamo": text="旧机接上了电，储能增加一格。"
		"sell":
			if not s.day.post(plan.coins,"回收","旧货行收料",lot.kind,1,int(lot.get("cost",0)),plan.coins): return "未能交割，原料还在。"
			s.inv.remove(lot.id)
			text="旧货行收走了%s，入账 %d G。"%[material,plan.coins]
	s.bench._note(s,text)
	return ""
