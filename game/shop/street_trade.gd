extends RefCounted
## 只有货品离开店铺才推进合作。柜台、订单和歇业送样走同一条规则。
const Coast=preload("res://shop/coastal.gd")
const Contacts=preload("res://shop/street_contacts.gd")
const Landed=preload("res://shop/landed_goods.gd")
const Inventory=preload("res://pack/inventory.gd")
const STITCH_FEE:=36
const COAT_GRADE:=75
const COAT_PARTS:=["oilskin","cord"]
const BONDS:={
	"L":{"name":"旧港广播室","partner":"engineer","gift":"scrap_radio","needs":[["cup","cell","wire"],["bulb","electronic","coil"],["lamp","lantern","receiver"],["receiver"]]},
	"R":{"name":"雨巷邮局","partner":"clerk","gift":"umbrella","needs":[["beef","grain","cloth"],["patch","oilskin","cord"],["raincoat","satchel","travel_set"],["raincoat"]]},
	"T":{"name":"临街旅店","partner":"keeper","gift":"cloth","needs":[["tin","wood","bottle"],["lens","spring","seal"],["chime","sailboat","desk_fan"],["desk_fan"]]}}
var progress:Dictionary={}
var dates:Dictionary={}
var claimed:Dictionary={}
var recovered:Dictionary={}
var posted:=0
var today:=0

func dump()->Dictionary:
	return {"progress":progress.duplicate(),"dates":dates.duplicate(),"claimed":claimed.duplicate(),
		"recovered":recovered.duplicate(),"posted":posted,"today":today}

func restore(data:Dictionary,s)->bool:
	if not data.has_all(dump().keys()) or not Coast.whole(data.today,0,s.day.day) or not Coast.whole(data.posted,0,2): return false
	for key in ["progress","dates","claimed","recovered"]:
		if not data[key] is Dictionary: return false
		for k in data[key]:
			if not k is String: return false
			if key=="recovered":
				if not Coast.whole(data[key][k],1,s.day.day): return false
			elif k not in BONDS or not Coast.whole(data[key][k],1,4 if key=="progress" else s.day.day): return false
			get(key)[k]=int(data[key][k])
	today=int(data.today)
	posted=int(data.posted)
	return recovered.size()<=8 and dates.size()==progress.size() and dates.keys().all(func(k):return progress.has(k)) and claimed.keys().all(func(k):return progress.has(k))

func stage(k:String)->int:
	return mini(3,int(progress.get(k,0)))

func eligible(k:String,item:Dictionary)->bool:
	if k not in BONDS or item.kind not in BONDS[k].needs[stage(k)]: return false
	return stage(k)<3 or Coast.signature(k,item)

func notice(s,item:Dictionary)->void:
	if not s.flow.modern or s.flow.stage!="trading": return
	for k in BONDS:
		if dates.get(k,0)==s.day.day or not eligible(k,item): continue
		dates[k]=s.day.day
		progress[k]=mini(4,int(progress.get(k,0))+1)
		var buyer:Dictionary=BONDS[k]
		var text:String=buyer.name+"看过店里卖的"+s.inv.info(item.kind).name+"。"
		if progress[k]==1: text+="给店里留了"+s.inv.info(buyer.gift).name+"。"
		elif progress[k]==2:
			s.market.introduce(s,buyer.partner,s.inv.info(item.kind).name)
			text+="留下了收货地址。"
		elif progress[k]==3: text+="还想订一件工坊样品。"
		else: text+="认下这门手艺，会替你向外港作保。"
		if k=="R" and progress[k]==1: text+="带油布和棉绳到理货台，邮局能请裁缝代做雨衣。"
		if progress[k]!=2: s.day.record(text)

func remaining(s)->int:
	return 1+int(s.facilities.expansions.has("ground"))-(posted if today==s.day.day else 0)

func tailor_here(s)->bool:
	return progress.has("R") and s.coast.available(s) and s.harbor._close(s,preload("res://world/locations.gd").SHOP.till[0])

func tailoring(s)->Dictionary:
	if not progress.has("R"): return {}
	var ids:=[]
	var need:=COAT_PARTS.duplicate()
	for item in s.inv.owned():
		if Landed.special_oilskin(item): continue
		if item.kind not in need or not Coast.free_stock(s,item) or Coast.Advice.warning(s,item)!="" or item.get("lock",false): continue
		need.erase(item.kind)
		ids.append(item.id)
	var cost:int=s.facilities.input_basis(s.inv,ids)
	return {"day":s.day.day,"ids":ids,"need":need,"materials":cost,"fee":STITCH_FEE}

func tailor(s,shown:Dictionary)->String:
	if not tailor_here(s): return "带着料到一楼理货台碰面。"
	var quote:=tailoring(s)
	if quote!=shown or quote.need or quote.materials<0: return "用料变了，再核对一次。"
	if s.day.cash<STITCH_FEE: return "工钱还差 %d G。"%(STITCH_FEE-s.day.cash)
	var trial:=Inventory.new()
	if not trial.restore(s.inv.dump()): return "先把货理好。材料和工钱都没动。"
	for id in quote.ids: trial.remove(id)
	var uid:=trial.add("raincoat","bag",COAT_GRADE,"雨巷邮局 · 裁缝代做")
	if uid=="": return "包里放不下雨衣，先腾个位置。"
	trial.items[uid].cost=quote.materials+STITCH_FEE
	trial.items[uid].material="油布、棉绳"
	if not s.inv.restore(trial.dump()): return "先把货理好。材料和工钱都没动。"
	s.day.post(-STITCH_FEE,"采购","雨巷邮局 · 雨衣工钱","raincoat",1)
	s.day.record("交给裁缝油布和棉绳，另付 %d G。雨衣收进背包。"%STITCH_FEE)
	s.changed()
	return ""

func gift(s,k:String)->String:
	if not s.coast.available(s) or not progress.has(k) or claimed.has(k): return "这份样料已领过。"
	var kind:String=BONDS[k].gift
	for loc in ["bag","shelf","store","kitchen"]:
		var uid:String=s.inv.add(kind,loc,68,BONDS[k].name+" · 试样")
		if uid!="":
			claimed[k]=s.day.day
			s.inv.items[uid].cost=0
			s.changed()
			return ""
	return "先腾出空位。"

func missed(s)->Dictionary:
	if s.flow.modern: return {}
	for row in s.market.misses:
		if row.day<s.day.day-2 or row.need<1 or recovered.has(row.id) or row.kind in ["meal","water","open_plate","shades","disc_seat"]: continue
		if row.kind not in s.inv.PROTECTED: return row
	return {}

func stock(s,k:String)->Array:
	var rows:=[]
	var missed_row:=missed(s) if k=="M" else {}
	if (k=="M" and not missed_row) or dates.get(k,0)==s.day.day: return rows
	for item in s.inv.owned():
		if k=="M":
			if item.kind!=missed_row.kind or item.q<missed_row.q: continue
		elif not eligible(k,item): continue
		if not Coast.free_stock(s,item): continue
		rows.append(item)
	rows.sort_custom(func(a,b): return a.q>b.q if a.q!=b.q else a.id<b.id)
	return rows

func quote(s,k:String,item:Dictionary)->int:
	var base:int=s.trade.suggested(s.inv,item)
	if k=="M": return roundi(base*1.3)+10
	var rate:int=s.neighbours.rates().get(item.kind,0)
	var extra:=0
	if item.get("device",{}).get("fixed",false): extra+=36
	if item.get("sewn",{}).get("crest",false): extra+=25
	var trial:int=[12,28,65,145][stage(k)]
	if progress.get(k,0)>=4:
		trial=18
		if k=="T" and Coast.Device.state(item.device).swing: trial+=44
	return maxi(1,roundi(base*(1.15+rate/100.)))+trial+extra

func handover(s,k:String,uid:String,day:int,amount:int)->String:
	if not s.coast.available(s) or remaining(s)<=0 or day!=s.day.day: return "今天的跑腿已经出发了。"
	var item:Dictionary=s.inv.items.get(uid,{})
	if not item or not stock(s,k).any(func(a):return a.id==uid) or quote(s,k,item)!=amount: return "货品或需求已变，请再选一次。"
	var miss:=missed(s) if k=="M" else {}
	var buyer:String=miss.name if miss else BONDS[k].name
	if today!=day:
		posted=0
		today=day
	posted+=1
	if miss:
		recovered[miss.id]=day
		for key in recovered.keys():
			if recovered[key]<day-2: recovered.erase(key)
	if item.has("device"):
		item.device.holder=buyer
		s.bench.outside[uid]=item.device
	s.inv.remove(uid)
	s.day.post(amount,"零售",buyer,item.kind,1,int(item.get("cost",0)),amount)
	s.market.sold(s,[item],{"name":buyer,"id":"sample","kind":item.kind,"story":true},amount,false)
	s.day.record("%s收下%s。"%[buyer,s.inv.info(item.kind).name])
	s.trade.prune(s.inv)
	s.changed()
	return ""

func supply_hint(s)->String:
	var left:int=s.day.days_left(s.inv)
	if s.day.day in [16,17]: return "断桥封航，优先找轮渡冷藏室和公寓冰箱。"
	if s.day.day==2: return "今晚去轮渡冷藏室找餐水，明晚南堤到船。"
	if s.day.day%3==0: return "南堤今晚到船。餐水留够三晚再卖。"
	if s.harbor.shipment<s.day.day-s.day.day%3: return "南堤还有一班补给没去看。"
	return "餐水够 %d 晚，南堤还有 %d 天到船。"%[left,3-s.day.day%3]

## 街坊收货以后接受搭伙。只补今晚缺的部分，不能拿回柜台转卖。
func supper(s,use_can:bool)->int:
	if not available_for_food(s): return 0
	var cost:=0
	if not use_can and s.inv.count_kind("meal")==0: cost+=16
	if s.inv.count_kind("water")==0: cost+=22
	return cost

func available_for_food(s)->bool:
	return s.coast.available(s) and s.day.shop=="closed" and s.flow.acknowledged==s.day.day and s.day.day not in [16,17] and (s.market.day_sales>0 or s.day.receipts.any(func(r):return r.category=="尾款" and r.amount>0))


## 一次性建议加入未到货的原料。未签订货单前不扣款，不改变追踪的蓝图。
const Supply=preload("res://shop/supplies.gd")
const MATERIALS:={
	"L":[["cup"],["bulb"],["bulb","wire","electronic"],["scrap_radio"]],
	"R":[["cloth"],["cord"],["raincoat"],["oilskin","cord"]],
	"T":[["wood"],["lens"],[],[]]}

func shopping(s,key:String,basket:Array)->Array:
	if s.flow.rank<2 or not key in MATERIALS or dates.get(key,0)==s.day.day: return []
	var need:Array=MATERIALS[key][stage(key)].duplicate()
	for item in s.inv.owned():
		if Landed.special_oilskin(item): continue
		if item.kind in need and Coast.free_stock(s,item): need.erase(item.kind)
	for row in s.flow.deliveries: need.erase(row.kind)
	for kind in basket: need.erase(kind)
	for machine in s.facilities.units.values():
		if not machine.batch: continue
		var batch:Dictionary=s.facilities.Catalog.recipe(machine.batch.line,machine.tier)
		for kind in batch.out:
			if kind in BONDS[key].needs[stage(key)] and stage(key)<3: return []
			for j in batch.out[kind]: need.erase(kind)
	if stage(key)==3:
		if key=="R" and stock(s,key): return []
		if key=="L" and s.bench.rack.values().any(func(d):return d.owner=="" and d.model=="radio"): return []
	return need

func demand_hint(s,kind:String)->String:
	if not s.flow.modern or s.flow.stage!="trading": return ""
	# 地址来自当面相识或此前的收货、修理。柜边、备货页和外出看料共用这条口径。
	var known:=BONDS.keys().filter(func(k): return dates.get(k,0)!=s.day.day and Contacts.knows_address(s,k))
	for key in known:
		if kind in BONDS[key].needs[stage(key)]:
			return BONDS[key].name+" · "+(Coast.SPECIAL[key] if stage(key)==3 else "收货")
	for key in known:
		if kind in MATERIALS[key][stage(key)]: return BONDS[key].name+" · 备料"
	if s.flow.rank>=3 and s.coast.available(s):
		for key in Coast.PORTS:
			if s.coast.stamps.has(key) and kind==Coast.preferred(s,key,s.day.day): return Coast.PORTS[key].name+" · 急收"
	return ""
