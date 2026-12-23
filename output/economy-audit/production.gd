extends SceneTree
## 只测设备。脚本扮演准时收盘与投料的人，正式版没有自动搬运。
const Session=preload("res://core/session.gd")
const C=preload("res://shop/facility_catalog.gd")
const Supply=preload("res://shop/supplies.gd")
var failed:=false

func ok(reason:String)->bool:
	if reason.is_empty(): return true
	failed=true
	printerr("FAIL ",reason)
	return false

func stand(s,id:String)->void:
	var u:Dictionary=s.facilities.units[id]
	s.level=u.level
	s.feet=Vector2(s.facilities.approach(u),765-150*s.level)

func trial(raw:bool,period:int,cap:int,horizon:=12)->void:
	var s:=Session.new()
	s.new_game(732)
	s.flow.stage="trading"
	s.flow.rank=3
	s.market.flags.shop_rank=3
	s.day.day=9
	s.day.cash=5000
	s.inv.opening_kit=false
	s.level=1
	s.feet=Vector2(1164,615)
	for n in 4:
		if not ok(s.inv.upgrade_bag()): return
	s.market.morning(s)
	var f=s.facilities
	var lines:={}
	for spec in [["grow","grain",740,2],["stove","meal",860,1],["purifier","clean",870,2]]:
		if spec[0]=="purifier" and not raw: continue
		if not ok(f.buy(s,spec[0])): return
		var parts:=[]
		var need:Dictionary=C.PLANS[spec[0]][3]
		for kind in need:
			for n in need[kind]: parts.append(s.inv.add(kind,"bag",60,"建材样本"))
		if not ok(f.place(s,spec[0],parts,spec[2],spec[3],1,false)): return
		lines["unit_%d"%f.serial]=spec[1]
	var before:int=s.day.cash
	var cart:=["grain_seed","grain_seed","grain_seed"]
	for n in 12: cart.append("raw" if raw else "water")
	if not ok(Supply.checkout(s,cart,s.flow.supply_serial)): return
	s.day.day=s.flow.deliveries[0].eta
	s.level=1
	s.feet=Vector2(Supply.DELIVERY_X,615)
	for row in s.flow.deliveries.duplicate():
		if not ok(Supply.collect(s,row.uid)): return
	var cost:int=before-s.day.cash-Supply.FREIGHT
	var starts:=0
	var claims:=0
	for night in range(horizon+1):
		if night>0:
			s.day.day+=1
			f.next_day(s,"晴天")
		if night%period!=0: continue
		for id in lines:
			var batch:Dictionary=f.units[id].batch
			if batch and batch.left==0:
				stand(s,id)
				if not ok(f.claim(s,id)): return
				claims+=1
		if night==horizon: break
		for id in lines:
			if f.units[id].batch: continue
			if cap and s.inv.count_kind("meal")>=cap: continue
			var need:Dictionary=C.recipe(lines[id],1).need
			var ids:Array=f.available(s,need)
			if f.outstanding(s,need,ids): continue
			stand(s,id)
			if not ok(f.start(s,id,lines[id],ids)): return
			starts+=1
	var meals:=s.inv.count_kind("meal")
	var basis:=0
	for it in s.inv.owned():
		if it.kind=="meal": basis+=it.cost
	print("CASE ",JSON.stringify([raw,period,cap,horizon,5000-before,cost,starts,claims,meals,basis,s.inv.count_kind("grain"),s.inv.count_kind("water"),s.inv.count_kind("raw")]))
	if period==1 and cap==0 and horizon>=12+int(raw) and (meals!=18 or basis!=cost): ok("成品数量或成本不符")
	if cap and (meals!=cap or basis!=(32 if raw else 68)): ok("限量收取或成本不符")

func _initialize()->void:
	for raw in [false,true]:
		for period in [3,1]: trial(raw,period,0)
		trial(raw,1,6)
	trial(true,1,0,13)
	quit(int(failed))
