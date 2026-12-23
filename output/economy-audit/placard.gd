extends SceneTree
## 隔离同款陈列实验。每组使用同一批种子，商品由脚本放入，收入只计杯子。
const Session=preload("res://core/session.gd")
const Prices=preload("res://shop/street_prices.gd")
const Bins=preload("res://raid/loot_cycles.gd")
var failures:=0

func verify(ok:bool) -> void:
	if not ok: failures+=1

func trial(seed_id:int,qty:int,tag:String,bulk:bool,rank:int) -> Dictionary:
	var s:=Session.new()
	s.new_game(seed_id)
	s.flow.stage="trading"
	s.flow.rank=rank
	s.flow.flags={"bag":true,"mobile":true,"read_tip":true,"sale_days":2,"last_sale":3,"shelf":true,"till":true}
	s.flow.acknowledged=3
	s.day.day=4
	s.day.hour=8
	s.day.cash=400
	s.inv.opening_kit=false
	s.market.flags.shop_rank=rank
	s.market.morning(s)
	var t=s.trade
	t.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	var uid:=""
	for i in qty:
		uid=s.inv.add("cup","shelf",64,"旧街")
		verify(uid!="")
	if tag!="plain": verify(Prices.sign(s,tag,uid,4)=="")
	s.prepare_counter()
	verify(t.open(s.day,s.market.orders)=="")
	s.market.opened(s)
	var ad:=0
	var ad_sold:=0
	var visits:=0
	var deals:=0
	for i in t.queue.size():
		verify(t.start_service()=="")
		t.greet(s)
		var g:Dictionary=t.current()
		if g.get("important",false):
			if g.id=="rain": verify(t.answer_rain(s.day,0)=="")
			verify(t.conclude(s.day)=="")
			continue
		if g.get("advert",false): ad+=1
		if not g.seller and g.kind=="cup": visits+=1
		var ids:=[]
		for it in s.inv.owned():
			if it.kind=="cup" and t.selection(s.inv,ids+[it.id]).error=="":
				ids.append(it.id)
				if not bulk: break
		if ids:
			if g.get("advert",false): ad_sold+=1
			verify(t.sell_group(s,ids)=="")
			deals+=1
		else: verify(t.dismiss(s.day)=="")
	s.flow.close(s)
	var units:int=qty-s.inv.count_kind("cup")
	var amount:int=s.day.cash-400
	verify(s.flow.report.count==deals and s.flow.report.units==units and s.flow.report.net==amount)
	var misses:int=s.flow.flags.get("turnover",[{"miss":{}}])[0].miss.get("cup",0)
	return {"ad":ad,"ad_sold":ad_sold,"visits":visits,"deals":deals,"units":units,"cash":amount,"miss":misses,"tomorrow":Prices.demand(s,5).get("cup",0)}

func _initialize()->void:
	for rank in [1,3]:
		for qty in [1,5]:
			for bulk in [false,true]:
				if bulk and qty==1: continue
				for tag in ["plain","sale","select"]:
					var totals:={}
					for n in 64:
						var row:=trial(n+1,qty,tag,bulk,rank)
						for k in row: totals[k]=totals.get(k,0)+row[k]
						print("DATA ",JSON.stringify([rank,qty,bulk,tag,n+1,row]))
					print("TOTAL ",[rank,qty,bulk,tag],totals)
	var s:=Session.new()
	s.new_game(908)
	s.day.day=40
	s.flow.stage="trading"
	var hits:=0
	for n in 2000:
		for it in s.inv.list_at("lathe"): s.inv.remove(it.id)
		s.draw_seed=n+10
		Bins._generate(s,"lathe",40)
		if s.inv.list_at("lathe").any(func(it):return it.kind=="slug_pistol"): hits+=1
	print("LATHE ",hits," / 2000")
	print("FAILURES ",failures)
	quit(int(failures>0))
