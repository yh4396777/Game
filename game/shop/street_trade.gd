extends RefCounted
## 街坊本人带着当次需要来柜台。只有给眼前这位买家成交的原件才算数。
const Coast=preload("res://shop/coastal.gd")
const Contacts=preload("res://shop/street_contacts.gd")
const Landed=preload("res://shop/landed_goods.gd")
const Counter=preload("res://world/locations.gd")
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

func dump()->Dictionary:
	return {"progress":progress.duplicate(),"dates":dates.duplicate(),"claimed":claimed.duplicate()}

func restore(data:Dictionary,s)->bool:
	if data.size()!=3 or not data.has_all(["progress","dates","claimed"]): return false
	for key in ["progress","dates","claimed"]:
		if not data[key] is Dictionary: return false
		var result:={}
		for k in data[key]:
			if not k is String or k not in BONDS or not Coast.whole(data[key][k],1,4 if key=="progress" else s.day.day): return false
			result[k]=int(data[key][k])
		set(key,result)
	if dates.size()!=progress.size() or not dates.keys().all(func(k):return progress.has(k)): return false
	if not claimed.keys().all(func(k):return progress.has(k)): return false
	for k in progress:
		if not Contacts.knows_address(s,k) or dates[k]<progress[k]: return false
		if progress[k]>=2 and not s.market.partners.has(BONDS[k].partner): return false
	var planned:={}
	for g in s.trade.queue:
		if not g.has("neighbour"): continue
		var k:String=g.neighbour
		if planned.has(k) or not Contacts.knows_address(s,k) or g.neighbour_round!=progress.get(k,0): return false
		if dates.get(k)==s.day.day or s.trade._draw_day!=s.day.day: return false
		if g.has("coat_received") and (g!=s.trade.queue.front() or not g.get("greeted",false) or not s.inv.issued(g.coat_received)): return false
		planned[k]=true
	return true

static func valid_guest(g:Dictionary)->bool:
	if not g.has("neighbour"): return not g.has("neighbour_round") and not g.has("coat_received")
	var k=g.neighbour
	if not k is String or k not in BONDS or g.get("id")!=BONDS[k].partner or g.get("name")!=Contacts.Cast.name_for(BONDS[k].partner): return false
	if not Coast.whole(g.get("neighbour_round"),0,4) or g.get("kind") not in BONDS[k].needs[mini(3,int(g.neighbour_round))]: return false
	if g.get("qty")!=1 or g.get("min_q")!=1 or g.get("seller")!=false or g.get("story")!=true or g.get("no_booking")!=true or g.get("offers")!=[]: return false
	if not g.get("ask_label") is String or not g.get("offer_label") is String or not g.get("street") is Dictionary: return false
	if g.has("coat_received") and (k!="R" or g.neighbour_round==0 or not g.coat_received is String): return false
	for key in ["pickup","important","lead","lead_return","purpose","concert","bench_return","keepsake","lot","shift_limit","intro_job","sale_visit","scene_id","followup","advert","street_pick","rate"]:
		if g.has(key): return false
	return true

static func visit_offer(g:Dictionary,item:Dictionary,base:int)->int:
	var k:String=g.neighbour
	var step:int=g.neighbour_round
	if item.kind not in BONDS[k].needs[mini(3,step)] or (step>=3 and not Coast.signature(k,item)): return 0
	if item.get("personal",false) or item.get("marked",false) or item.get("order","")!="" or item.get("order_tags",[]): return 0
	if item.id==g.get("coat_received") or item.get("lock",false): return 0
	if item.has("device") and (not Coast.Device.saleable(item.device) or item.device.owner!="" or not Coast.Device.state(item.device).runs): return 0
	return price(k,step,item,base,g.street.get(item.kind,0))

func stage(k:String)->int:
	return mini(3,int(progress.get(k,0)))

func eligible(k:String,item:Dictionary)->bool:
	if k not in BONDS or item.kind not in BONDS[k].needs[stage(k)]: return false
	return stage(k)<3 or Coast.signature(k,item)

# 价钱和资格按同一次来访计算。看名片、街谈、寄货和代售都没有这个在场条件。
func here(s,k:String)->bool:
	if k not in BONDS or not s.flow.modern or s.flow.stage!="trading" or s.away() or s.day.shop!="open": return false
	if not s.trade.serving or s.trade._draw_day!=s.day.day or not s.harbor._close(s,Counter.SHOP.till[0]): return false
	var g:Dictionary=s.trade.current()
	return g.get("neighbour")==k and g.id==BONDS[k].partner and g.get("greeted",false) and not g.seller \
		and g.neighbour_round==progress.get(k,0) and dates.get(k)!=s.day.day and Contacts.knows_address(s,k)

func tailor_here(s)->bool:
	return progress.has("R") and here(s,"R") and not s.trade.current().has("coat_received")

func tailoring(s)->Dictionary:
	if not progress.has("R"): return {}
	var ids:=[]
	var need:=COAT_PARTS.duplicate()
	# 与柜台同口径，只拿得到的普通料。相同材料先用低品相的一份。
	var stock:Array=s.inv.owned().filter(func(i):return i.kind in COAT_PARTS and s.inv.sellable(i))
	stock.sort_custom(func(a,b):return a.q<b.q if a.q!=b.q else a.id<b.id)
	for item in stock:
		if item.kind not in need or item.id==s.inv.held or Landed.special_oilskin(item): continue
		if not Coast.free_stock(s,item) or Coast.Advice.warning(s,item)!="" or item.get("lock",false): continue
		need.erase(item.kind)
		ids.append(item.id)
	var cost:int=s.facilities.input_basis(s.inv,ids)
	var originals:=[]
	for id in ids: originals.append(s.inv.items[id].duplicate(true))
	return {"day":s.day.day,"visit":s.trade.visit_key(),"ids":ids,"originals":originals,"need":need,"materials":cost,"fee":STITCH_FEE}

func sew_at_counter(s,shown:Dictionary)->String:
	if not tailor_here(s): return "得等邮差带雨衣过来。"
	var quote:=tailoring(s)
	if quote!=shown or quote.need or quote.materials<0 or Coast.Advice.gaps(s,quote.ids): return "用料变了，再核对一次。"
	if s.day.cash<STITCH_FEE: return "工钱还差 %d G。"%(STITCH_FEE-s.day.cash)
	var trial:=Inventory.new()
	if not trial.restore(s.inv.dump()): return "先把货理好。材料和工钱都没动。"
	for id in quote.ids: trial.remove(id)
	var uid:=trial.add("raincoat","bag",COAT_GRADE,"雨巷邮局 · 裁缝代做")
	if uid=="": return "包里放不下雨衣，先腾个位置。"
	trial.items[uid].cost=quote.materials+STITCH_FEE
	trial.items[uid].material="油布、棉绳"
	if not s.inv.restore(trial.dump()): return "先把货理好。材料和工钱都没动。"
	s.trade.queue[0].coat_received=uid
	s.day.post(-STITCH_FEE,"采购","雨巷邮局 · 雨衣工钱","raincoat",1)
	s.day.record("交给邮差油布、棉绳和 %d G，换下裁缝做好的雨衣。"%STITCH_FEE)
	s.changed()
	return ""

func can_collect(s)->bool:
	var k:String=s.trade.current().get("neighbour","")
	return progress.has(k) and not claimed.has(k) and here(s,k)

func collect_at_counter(s)->String:
	if not can_collect(s): return "等送东西的人到柜台来。"
	var k:String=s.trade.current().neighbour
	if not _receive(s,k): return "先腾出空位。"
	s.changed()
	return ""

func _receive(s,k:String)->bool:
	if not progress.has(k) or claimed.has(k): return false
	var kind:String=BONDS[k].gift
	for loc in ["bag","shelf","store","kitchen"]:
		var uid:String=s.inv.add(kind,loc,68,BONDS[k].name+" · 回礼")
		if uid!="":
			claimed[k]=s.day.day
			s.inv.items[uid].cost=0
			s.day.record("%s把%s送给我了。"%[Contacts.Cast.name_for(BONDS[k].partner),s.inv.info(kind).name])
			return true
	return false

func stock(s,k:String)->Array:
	var rows:=[]
	if k not in BONDS or dates.get(k)==s.day.day: return rows
	for item in s.inv.owned():
		if saleable(s,k,item): rows.append(item)
	rows.sort_custom(func(a,b): return a.q>b.q if a.q!=b.q else a.id<b.id)
	return rows

func saleable(s,k:String,item:Dictionary)->bool:
	if not eligible(k,item) or not s.inv.sellable(item) or not Coast.free_stock(s,item): return false
	if item.get("lock",false) or s.trade.held_for(item.id)!="" or item.id==s.inv.held: return false
	if item.get("personal",false) or item.get("marked",false) or item.get("order","")!="" or item.get("order_tags",[]): return false
	if item.id==s.trade.current().get("coat_received"): return false
	return Coast.Advice.gaps(s,[item.id]).is_empty()

func quote(s,k:String,item:Dictionary)->int:
	if not eligible(k,item): return 0
	return price(k,int(progress.get(k,0)),item,s.trade.suggested(s.inv,item),s.neighbours.rates().get(item.kind,0))

static func price(k:String,step:int,item:Dictionary,base:int,rate:int)->int:
	var extra:=0
	if item.get("device",{}).get("fixed",false): extra+=36
	if item.get("sewn",{}).get("crest",false): extra+=25
	var trial:int=[12,28,65,145][mini(3,step)]
	if step>=4:
		trial=18
		if k=="T" and Coast.Device.state(item.device).swing: trial+=44
	return maxi(1,roundi(base*(1.15+rate/100.)))+trial+extra

# sell_group 已核过人、货、原价。只接收这张刚从柜台过账的单，不从全店流水猜测买主。
func paid(s,g:Dictionary,item:Dictionary)->void:
	var k:String=g.neighbour
	if not here(s,k) or not eligible(k,item) or s.inv.items.has(item.id) or s.trade.current().get("outcome")!="sold": return
	dates[k]=s.day.day
	progress[k]=mini(4,int(progress.get(k,0))+1)
	var buyer:Dictionary=BONDS[k]
	var kind:String=s.inv.info(item.kind).name
	var note:String=g.name+"给"+buyer.name+"买走了"+kind+"。"
	if progress[k]==1:
		if not _receive(s,k): note+="没地方放回礼，下次见面再拿。"
		if k=="R": note+="下次邮差会带件裁缝铺的雨衣来，拿油布、棉绳和 %d G 换。"%STITCH_FEE
	elif progress[k]==2:
		s.market.introduce(s,buyer.partner,kind)
	elif progress[k]==3:
		note+={"L":"守灯人想要一台收得清港务台的收音机。","R":"下回要一件结实的雨衣。","T":"下回要台开到高档也安静的扇子。"}[k]
	elif g.neighbour_round==3: note+="给"+Coast.PORTS[k].name+"的介绍信也写好了。"
	s.day.record(note)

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
