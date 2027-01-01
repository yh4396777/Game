extends SceneTree
## 自动补货从手动首批、按柜投料到跨夜交接。不写用户存档。
const Session=preload("res://core/session.gd")
const Catalog=preload("res://shop/facility_catalog.gd")
const Goods=preload("res://pack/consumables.gd")
var checks:=0
var failed:=0

func check(ok:bool,description:String)->void:
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",description)

func success(err:String)->void:
	check(err.is_empty(),err)

func new_shop()->Session:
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
	for n in 4: success(s.inv.upgrade_bag())
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	return s

func stand(s:Session,id:String)->void:
	var u:Dictionary=s.facilities.units[id]
	s.level=u.level
	s.feet=Vector2(s.facilities.approach(u),765-150*s.level)

func supply(s:Session,kind:String,bin_id:="kitchen",cost:=0)->String:
	var uid:=s.inv.add(kind,bin_id,60,"试产")
	check(uid!="","放入 "+kind)
	if uid!="": s.inv.items[uid].cost=cost
	return uid

func materials(s:Session,need:Dictionary)->Array:
	var ids:=[]
	for k in need:
		for n in need[k]: ids.append(supply(s,k,"bag"))
	return ids

func install(s:Session,plan:String,x:int,level:=1)->String:
	var f=s.facilities
	if not f.known.has(plan): success(f.buy(s,plan))
	success(f.place(s,plan,materials(s,Catalog.PLANS[plan][3]),x,level,1,false))
	var id:="unit_%d"%f.serial
	stand(s,id)
	return id

func advance(s:Session)->void:
	s.day.day+=1
	s.facilities.next_day(s,"晴天")

func teach(s:Session,id:String,line:String)->void:
	stand(s,id)
	var f=s.facilities
	check(f.auto_info(s,id,line).is_empty(),"第一次操作前不出现开关")
	check(f.auto_set(s,id,line,1)!="","不可跳过首批")
	var spec:=Catalog.recipe(line,1)
	success(f.start(s,id,line,materials(s,spec.need)))
	for n in spec.days: advance(s)
	check(f.auto_info(s,id,line).is_empty(),"做完还没收")
	success(f.claim(s,id))
	check(f.auto_info(s,id).get("line","")==line,"手领后学会")
	for it in s.inv.list_at("bag"): s.inv.remove(it.id)

func chain()->bool:
	var s:=new_shop()
	var f=s.facilities
	var stove:=install(s,"stove",860)
	var grow:=install(s,"grow",740,2)
	var water:=install(s,"purifier",870,2)
	teach(s,stove,"meal")
	teach(s,grow,"grain")
	teach(s,water,"clean")
	var reserve:=supply(s,"water_large","bag")
	s.inv.items[reserve].proof=1
	s.inv.items[reserve].ml=1000
	var bottles:=[]
	for n in 6: bottles.append(supply(s,"raw","kitchen",5))
	supply(s,"grain_seed","kitchen",12)
	s.power.energy=8
	# 先授权最下游。净水交接后，无论装机顺序，培养机都能在同一晨取料。
	for row in [[stove,"meal",6],[grow,"grain",3],[water,"clean",4]]:
		stand(s,row[0])
		success(f.auto_set(s,row[0],row[1],row[2]))
		check(f.auto_set(s,row[0],row[1],row[2])!="","重复授权")
	check(s.power.energy==7 and f.units[water].batch.basis==10,"首批只开净水")
	advance(s)
	check(f.units[grow].batch.left==3 and f.units[grow].batch.basis==17,"接力不偷跑一晚，原料价传递")
	check(f.auto_receipt(s).contains("瓶装水") and s.inv.count_kind("water")==1,"真实入柜记录")
	for it in s.inv.list_at("kitchen"):
		if it.kind=="water": check(it.id in bottles and it.proof==0,"回用原瓶且仍需验水")
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var copy:=Session.new()
	if not copy.restore(snapshot):
		check(false,"同版存读 "+copy.restore_issue)
		return false
	var before:=JSON.stringify(copy.dump())
	copy.facilities.next_day(copy,"晴天")
	check(JSON.stringify(copy.dump())==before,"跨日重复调用不二次转料")
	for n in 6:
		advance(s)
		advance(copy)
	check(s.inv.count_kind("meal")==6 and s.inv.count_kind("water")==2,"三机连续做满三批，留下备用水")
	var total:=0
	for it in s.inv.list_at("kitchen"):
		if it.kind=="meal": total+=it.cost
	check(total==32 and s.power.energy==1,"进价 32，7 次开工")
	check(JSON.stringify(copy.facilities.dump())==JSON.stringify(f.dump()) and copy.inv.count_kind("meal")==6 and copy.power.energy==1,"读档后同结果")
	check(f.auto_receipt(s).contains("口粮"),"成品入柜")
	check(f.auto_info(s,stove).stock==6 and f.auto_info(s,stove).status.contains("已备足"),"达量等待")
	advance(s)
	check(f.auto_receipt(s)=="" and s.power.energy==1,"次日不重报")
	for key in ["production","learned","links","date","received","bin","target","line","refuel","auto"]:
		var bad:=snapshot.duplicate(true)
		if key=="production": bad.facilities.erase(key)
		elif key=="auto": bad.facilities.units[grow].batch.erase(key)
		elif key in ["learned","links","date","received"]: bad.facilities.production.erase(key)
		else: bad.facilities.production.links[water].erase(key)
		check(not Session.new().restore(bad),"缺少必需状态 "+key)
	for pair in [["bin","bag"],["target",0],["target",1],["target",3.5],["target",100],["refuel",1],["line","grain"]]:
		var bad:=snapshot.duplicate(true)
		bad.facilities.production.links[water][pair[0]]=pair[1]
		check(not Session.new().restore(bad),"无效授权 "+str(pair))
	return true

func blocked()->bool:
	var s:=new_shop()
	var f=s.facilities
	var stove:=install(s,"stove",860)
	var box:=install(s,"cabinet",722)
	teach(s,stove,"meal")
	var grain:=supply(s,"grain",box)
	var spare:=supply(s,"water",box)
	var token:=supply(s,"energy",box)
	s.inv.items[token].marked=true
	var snapshot:=s.dump().duplicate(true)
	var draft:Dictionary=f.auto_info(s,stove,"meal",box,2,false)
	check(draft.usable=={"grain":1,"water":0} and draft.stock==0,"缺电也能看柜里可投多少，饮水另留")
	check(not draft.ready and draft.inputs.is_empty() and snapshot==s.dump(),"查看材料不扣料、不改饮水预留")
	check(f.auto_set(s,stove,"meal",1,"bag")!="" and f.auto_set(s,stove,"soup",1)!="","只取指定柜与已学会配方")
	success(f.auto_set(s,stove,"meal",4,box,true))
	check(not f.units[stove].batch and f.auto_info(s,stove).status.contains("饮水还差 1000 mL"),"只留一瓶还差一升，投料另算")
	var reserve:=supply(s,"water_large","bag")
	s.inv.items[reserve].proof=1
	advance(s)
	check(not f.units[stove].batch and f.auto_info(s,stove).status.contains("能源券"),"无电不扣料，不动标记券")
	check(f.auto_info(s,stove).usable=={"grain":1,"water":1},"随身饮水足够，柜里整瓶可投")
	s.inv.items[spare].ml-=1
	check(f.auto_info(s,stove).usable.water==0,"少一毫升不能当整瓶")
	s.inv.items[spare].ml+=1
	s.inv.items[spare].refilled=true
	check(f.auto_info(s,stove).usable.water==0,"回灌瓶不是未启封的规格")
	s.inv.items[spare].erase("refilled")
	s.inv.items[token].marked=false
	for flag in ["personal","marked","order_tags","lock"]:
		s.inv.items[grain][flag]=["x"] if flag=="order_tags" else true
		check(f.auto_info(s,stove).usable.grain==0,"不把留货显示成可用 "+flag)
		advance(s)
		check(s.inv.items.has(grain) and s.inv.items.has(spare) and s.inv.items.has(token),"不能取 "+flag)
		s.inv.items[grain].erase(flag)
	s.market.orders["test"]={"id":"test","kind":"grain","qty":1,"min_q":50}
	check(f.auto_info(s,stove).usable.grain==0,"能交预约的唯一一份谷物不显示为可用")
	advance(s)
	check(not f.units[stove].batch,"手边唯一能交订单的物品")
	s.market.orders.clear()
	draft=f.auto_info(s,stove)
	check(draft.ready and draft.usable=={"grain":1,"water":1} and draft.coupon==token and draft.inputs.has(grain) and draft.inputs.has(spare),"订单放开后本柜可用原件和能源券一致")
	advance(s)
	check(f.units[stove].batch and not s.inv.items.has(token) and s.power.energy==4,"够料后自动兑券1张并扣1储能")
	check(f.auto_info(s,stove).usable.is_empty() and not s.inv.items.has(grain) and not s.inv.items.has(spare),"本批已扣不再报一轮缺料")
	check(f.start(s,stove,"meal",[])!="","自动期间不手工开机")
	stand(s,box)
	check(f.stow(s,box)!="" and f.dismantle(s,box,true)!="","在用柜不可移走")
	var filler:=[]
	while s.inv.room_for("screw",box)=="": filler.append(supply(s,"screw",box))
	advance(s)
	check(f.units[stove].batch.left==0 and s.inv.count_kind("meal")==0 and f.auto_receipt(s)=="","空间不足整批在托盘")
	for uid in filler: s.inv.remove(uid)
	advance(s)
	check(not f.units[stove].batch and s.inv.list_at(box).size()==2,"下晨整批入指定柜")
	stand(s,stove)
	success(f.auto_stop(s,stove))
	check(f.auto_stop(s,stove)!="","不可重复停机")
	stand(s,box)
	for it in s.inv.list_at(box): s.inv.remove(it.id)
	success(f.stow(s,box))
	return true

func pause()->bool:
	var s:=new_shop()
	var f=s.facilities
	var stove:=install(s,"stove",860)
	teach(s,stove,"bread")
	var ticket:=supply(s,"energy","bag")
	success(f.charge(s,stove,ticket))
	for n in 4: supply(s,"grain")
	success(f.auto_set(s,stove,"bread",4))
	success(f.auto_stop(s,stove))
	check(s.inv.count_kind("grain")==2 and s.power.energy==4 and not f.units[stove].batch.has("auto"),"停机不撤回已扣料")
	advance(s)
	check(s.inv.count_kind("bread")==0 and f.units[stove].batch.left==0,"停机后手领")
	success(f.claim(s,stove))
	check(s.inv.count_kind("bread")==2 and s.inv.count_kind("grain")==2,"只领一次")
	check(f.claim(s,stove)!="","防重复领取")
	success(f.dismantle(s,stove,true))
	check(not f.production.learned.has(stove),"拆除撤销本机经验")
	return true

func powered()->bool:
	var s:=new_shop()
	var f=s.facilities
	var plant:=install(s,"power",860)
	var stove:=install(s,"stove",1160)
	teach(s,plant,"power")
	teach(s,stove,"bread")
	supply(s,"cell")
	for n in 4: supply(s,"grain")
	s.power.energy=1
	stand(s,plant)
	success(f.auto_set(s,plant,"power",1))
	stand(s,stove)
	success(f.auto_set(s,stove,"bread",2,"kitchen",true))
	check(s.power.energy==0 and not f.units[stove].batch,"没有能源券不能凭空充电")
	for n in 2:
		s.day.shop="closed"
		s.flow.acknowledged=s.day.day
		s.body.consume(100,1500)
		success(s.close_day())
		if n==0:
			check(f.auto_receipt(s).contains("能源券"),"日结时先入柜")
			check(s.power.energy==4 and s.inv.count_kind("energy")==0 and f.units[stove].batch.left==1,"同晨用供能机成品补电")
			var copy:=Session.new()
			if not copy.restore(JSON.parse_string(JSON.stringify(s.dump()))):
				check(false,"正式结算后同版读档 "+copy.restore_issue)
				return false
			s=copy
			f=s.facilities
	check(f.auto_receipt(s).contains("面包") and s.inv.count_kind("bread")==2,"次晨自动入柜")
	check(s.inv.count_kind("grain")==2 and s.power.energy==4,"已有足量不重复扣费")
	return true

func parallel()->bool:
	var s:=new_shop()
	var f=s.facilities
	var left:=install(s,"stove",860)
	var right:=install(s,"stove",1160)
	teach(s,left,"bread")
	teach(s,right,"bread")
	for n in 4: supply(s,"grain")
	s.power.energy=3
	for id in [left,right]:
		stand(s,id)
		success(f.auto_set(s,id,"bread",2))
	check(f.units[left].batch and not f.units[right].batch,"同一柜在制品不重复补货")
	advance(s)
	check(s.inv.count_kind("bread")==2 and s.power.energy==2,"整批入柜即停")
	var sold:=s.inv.list_at("kitchen").filter(func(it):return it.kind=="bread")
	s.inv.remove(sold[0].id)
	advance(s)
	check(s.inv.count_kind("bread")==1 and s.power.energy==2,"只缺半批时不会超量")
	s.inv.remove(sold[1].id)
	advance(s)
	check(f.units[left].batch and not f.units[right].batch and s.power.energy==1,"缺整批再开工")
	return true

func spoiled()->bool:
	var s:=new_shop()
	var f=s.facilities
	var stove:=install(s,"stove",860)
	teach(s,stove,"soup")
	s.power.energy=3
	var old:=supply(s,"meat")
	s.inv.items[old].age=Goods.LIFE
	var drinking:=supply(s,"water")
	s.inv.items[drinking].proof=1
	var reserve:=supply(s,"water_large","bag")
	s.inv.items[reserve].proof=1
	s.inv.items[reserve].ml=1000
	var pure:=supply(s,"distilled")
	success(f.auto_set(s,stove,"soup",2))
	check(not f.units[stove].batch and s.inv.items.has(pure),"过期原料不投")
	supply(s,"meat")
	advance(s)
	check(s.inv.items.has(drinking) and not s.inv.items.has(pure),"先保留验过的水，蒸馏水可供汤锅")
	var filler:=[]
	while s.inv.room_for("screw","kitchen")=="": filler.append(supply(s,"screw"))
	for n in 3: advance(s)
	for uid in filler: s.inv.remove(uid)
	advance(s)
	check(f.tray(s,stove).spoiled and s.inv.count_kind("soup")==0,"滞留托盘变质不自动入柜")
	success(f.discard(s,stove,f.units[stove].batch.finished))
	check(f.auto_info(s,stove).active and not f.units[stove].batch,"清坏货后可继续等料")
	return true

func restock_after_sale()->bool:
	# 两个相同的早晨，保留一整批与卖空一整批。走真实生成的来客、开店、打烊与次日补货。
	var s:=new_shop()
	var stove:=install(s,"stove",860)
	teach(s,stove,"bread")
	s.flow.flags.sale_days=3
	s.flow.flags.last_sale=s.day.day
	s.flow.acknowledged=s.day.day
	s.day.shop="closed"
	for n in 4: supply(s,"grain","kitchen",5)
	s.power.energy=5
	success(s.facilities.auto_set(s,stove,"bread",2))
	success(s.close_day())
	var stock:=s.inv.list_at("kitchen").filter(func(i):return i.kind=="bread")
	check(stock.size()==2 and s.inv.count_kind("grain")==2,"补满一批，下一批仍留作原料")
	var start:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	for sell in [false,true]:
		var play:=Session.new()
		if not play.restore(start.duplicate(true)): return false
		var trade=play.trade
		play.prepare_counter()
		success(trade.open(play.day,play.market.orders))
		play.market.opened(play)
		var price:=0
		var before:int=play.day.cash
		for i in trade.queue.size():
			var g:Dictionary=trade.current()
			success(trade.start_service())
			trade.greet(play)
			if g.get("important",false):
				if g.id=="rain": success(trade.answer_rain(play.day,0))
				success(trade.conclude(play.day))
				continue
			var ids:=stock.map(func(unit):return unit.id)
			if sell and not price and trade.selection(play.inv,ids).error=="":
				price=trade.selection(play.inv,ids).price
				success(trade.sell_group(play,ids))
				check(play.day.receipts.back().basis==10,"自动生产的成本跟货到柜台")
			else: success(trade.dismiss(play.day))
		play.flow.close(play)
		check((price>0)==sell and play.day.cash==before+price,"亲自成交才入账")
		check(play.flow.report.rows["商品销售"]==price and play.flow.ack(play),"结清当日销售")
		var energy:int=play.power.energy
		success(play.close_day())
		check(play.facilities.units[stove].batch.is_empty()!=sell,"卖空后自动开下一锅，惜售则不投料")
		check(play.inv.count_kind("grain")==int(not sell)*2 and play.power.energy==energy-int(sell),"用料耗电与实际缺口一致")
		print("Restock sold=",sell," receipt=",price," G, energy used=",energy-play.power.energy)
	return true

func scaled_manual()->bool:
	var s:=new_shop()
	var f=s.facilities
	var id:=install(s,"reclaim",860)
	var u:Dictionary=f.units[id]
	u.return_spring=true
	for tier in range(1,4):
		if tier>1: success(f.upgrade(s,id,materials(s,Catalog.upgrade_cost(u.plan,u.tier))))
		var spec:=Catalog.machine_recipe(u,"kits",tier)
		check(spec.need=={"screw":2*tier,"wire":tier,"cloth":tier} and spec.out=={"kit":3*tier},"升阶扩批与回位簧叠加")
		check(spec.days==1 and f.forecast(s,id,"kits",tier).spec==spec,"同一晚的投料与估产")
		var ids:=materials(s,spec.need)
		if "" in ids: return false
		for uid in ids: s.inv.items[uid].cost=4
		var before:=JSON.stringify(s.inv.dump())
		check(f.start(s,id,"kits",ids,{},tier+1)!="" and f.start(s,id,"kits",ids.slice(1),{},tier)!="","越级或缺件不扣料")
		check(not u.batch and before==JSON.stringify(s.inv.dump()),"库存、实物编号不变")
		success(f.start(s,id,"kits",ids,{},tier))
		check(f.start(s,id,"kits",ids,{},tier)!="" and u.batch.lots==tier,"不可重复开工")
		var data:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
		var resumed:=Session.new()
		if not resumed.restore(data.duplicate(true)):
			check(false,"同版续做 "+resumed.restore_issue)
			return false
		check(resumed.facilities.output(id)==spec,"读回同批材料与成品")
		for value in [null,0,1.5,tier+1,true]:
			var bad:=data.duplicate(true)
			if value==null: bad.facilities.units[id].batch.erase("lots")
			else: bad.facilities.units[id].batch.lots=value
			check(not Session.new().restore(bad),"拒绝批数缺失或不合法 "+str(value))
		advance(s)
		check(f.tray(s,id).out.kit==tier*3 and f.tray(s,id).basis==tier*16,"同夜完工，成本按整批记")
		var filler:=[]
		while s.inv.room_for("screw","bag")=="": filler.append(supply(s,"screw","bag"))
		check(f.claim(s,id)!="" and f.tray(s,id).out.kit==tier*3 and not s.inv.count_kind("kit"),"满包整批留盘")
		for uid in filler: s.inv.remove(uid)
		success(f.claim(s,id))
		check(s.inv.count_kind("kit")==3*tier and f.claim(s,id)!="","只领一次")
		var cost:=0
		for item in s.inv.list_at("bag"):
			if item.kind!="kit": continue
			check(item.material==Catalog.list_text(s.inv,spec.need),"实物带本次投料")
			cost+=item.cost
			s.inv.remove(item.id)
		check(cost==16*tier,"进价不多摊")
	check(Catalog.machine_recipe(u,"echo",2).is_empty(),"回声匣仍须单做")
	success(f.start(s,id,"kits",materials(s,Catalog.LINES.kits[0])))
	check(f.output(id).out.kit==3 and u.batch.lots==1,"满级机器仍可只做一批")
	return true

func scaled_auto()->bool:
	var s:=new_shop()
	var f=s.facilities
	var id:=install(s,"stove",860)
	teach(s,id,"bread")
	for tier in [1,2]: success(f.upgrade(s,id,materials(s,Catalog.upgrade_cost("stove",tier))))
	var u:Dictionary=f.units[id]
	var keep:=supply(s,"grain")
	s.inv.items[keep].personal=true
	for n in 5: supply(s,"grain","kitchen",3)
	s.power.energy=4
	success(f.auto_set(s,id,"bread",7))
	if not u.batch: return false
	check(u.batch.lots==2 and f.output(id).out.bread==4 and s.power.energy==3,"留用、缺料后缩为两批，共用一点储能")
	var data:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	check(Session.new().restore(data.duplicate(true)),"并批自动续玩")
	data.facilities.production.links[id].target=3
	check(not Session.new().restore(data),"不可载入超出授权的批次")
	for n in 5: supply(s,"grain","kitchen",3)
	advance(s)
	var stock:=s.inv.list_at("kitchen").filter(func(item): return item.kind=="bread")
	check(stock.size()==4 and u.batch.lots==1 and s.power.energy==2,"按缺口只做一批")
	for item in stock:
		check(item.cost==3 and item.material==Catalog.list_text(s.inv,{"grain":4}),"自动入柜实物成本与总用料")
	advance(s)
	check(not u.batch and s.inv.count_kind("bread")==6 and s.power.energy==2,"达量停机")
	for item in s.inv.list_at("kitchen"):
		if item.kind=="bread": s.inv.remove(item.id)
	for n in 2: supply(s,"grain")
	advance(s)
	check(u.batch.lots==3 and s.power.energy==1 and s.inv.items.has(keep),"清柜后一次补足三批，留用不动")
	success(f.auto_stop(s,id))
	advance(s)
	success(f.claim(s,id))
	check(s.inv.count_kind("bread")==6 and s.power.energy==1,"停机后按实际批数领取")
	return true

func _initialize()->void:
	for scenario in [chain,blocked,pause,powered,parallel,spoiled,restock_after_sale,scaled_manual,scaled_auto]: check(scenario.call()==true,"演练未完成 "+scenario.get_method())
	print("Production flow ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<250))
