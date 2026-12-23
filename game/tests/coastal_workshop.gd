extends SceneTree
## 从新档进入营业期。注入店级、资金、进货与可重复的买家需求，生产与账务全走正式接口。
const Session=preload("res://core/session.gd")
const Device=preload("res://shop/device.gd")
const Catalog=preload("res://shop/facility_catalog.gd")
var failed:=0
var checks:=0

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)
	return ok

func done(error:String,label:String)->bool:
	return check(error=="",label+" "+error)

func fresh():
	var s=Session.new()
	s.new_game(23)
	s.flow.stage="trading"
	s.flow.rank=7
	s.day.day=12
	s.day.cash=50000
	s.market.flags.shop_rank=s.flow.rank
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	return s

func reload_shop(s,label:String):
	var copy=Session.new()
	if not check(copy.restore(JSON.parse_string(JSON.stringify(s.dump()))),"读档 "+label): return s
	check(copy.coast.dump()==s.coast.dump() and copy.local_trade.dump()==s.local_trade.dump(),"恢复账本 "+label)
	return copy

func goods(s,kind:String,loc:="bag")->String:
	var uid:String=s.inv.add(kind,loc,84,"旧港 · "+kind)
	check(uid!="","库存空间 "+kind)
	return uid

func sleep(s)->void:
	if s.day.shop=="fresh":
		if not done(s.trade.open(s.day,s.market.orders),"开门"): return
	for i in 15:
		if s.day.shop!="open": break
		s.trade.start_service()
		if s.trade.current().get("id")=="rain": s.trade.answer_rain(s.day,0)
		if s.trade.current().get("important",false): s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	s.flow.close(s)
	check(s.flow.ack(s),"确认日结")
	s.body.consume(100,1500)
	done(s.close_day(),"跨天")

func ship_local(s,k:String,id:String)->void:
	var trade=s.local_trade
	var amount:int=trade.quote(s,k,s.inv.items[id])
	var cash:int=s.day.cash
	check(trade.handover(s,k,id,s.day.day,amount+1)!="" and s.inv.items.has(id),"失效报价不得扣货")
	if not done(trade.handover(s,k,id,s.day.day,amount),"送样 "+k): return
	check(trade.handover(s,k,id,s.day.day,amount)!="" and s.day.cash==cash+amount and not s.inv.items.has(id),"送样仅结算一次")

func till(group:bool)->void:
	var s=fresh()
	if not group:
		for section in ["coast","local_trade"]:
			var incomplete:Dictionary=s.dump()
			incomplete[section]={}
			check(not Session.new().restore(JSON.parse_string(JSON.stringify(incomplete))),"不能用空对象代替账册 "+section)
		s=reload_shop(s,"未开展业务的账册")
	done(s.trade.open(s.day,s.market.orders),"接单")
	while s.day.shop=="open":
		s.trade.start_service()
		if s.trade.current().get("id")=="rain": s.trade.answer_rain(s.day,0)
		var g:Dictionary=s.trade.current()
		if g.get("important",false): s.trade.conclude(s.day)
		elif g.get("priority",6)==6 and not g.seller and not g.story and not g.has("purpose"):
			s.trade.queue.front().merge({"kind":"cup","budget":500,"qty":1},true)
			var uid:=goods(s,"cup","shelf")
			if not group:
				check(s.sell(uid)!="" and s.inv.items.has(uid),"不能绕过售货栏直接成交")
			var error:String=s.trade.sell_group(s,[uid])
			done(error,"柜台成交 "+str(group))
			check(s.local_trade.stage("L")==1 and not s.inv.items.has(uid),"正式销售推动广播室")
			return
		else: s.trade.dismiss(s.day)
	check(false,"未找到散客")

func radio(s,uid:String)->void:
	var b=s.bench
	if not done(b.receive(s,uid),"故障收音机入台"): return
	var d:Dictionary=b.rack[uid]
	var fault:=""
	for part in d.parts.values():
		if part.broken: fault=part.slot
	if not check(fault!="","原始故障"): return
	done(b.turn(s,uid,4.4),"拧松")
	var slots:=["screw","cover"]
	if fault=="board": slots.append("plug")
	slots.append(fault)
	for slot in slots: done(b.detach(s,uid,slot),"拆 "+slot)
	var kit:=goods(s,"kit")
	done(b.mend(s,uid,d.original[fault],kit),"修复")
	check(not s.inv.items.has(kit),"修理包消耗")
	slots.reverse()
	for slot in slots: done(b.install(s,uid,d.original[slot],slot),"装 "+slot)
	done(b.turn(s,uid,-4.4),"固定外壳")
	d.freq=936
	check(not Device.tuned(d),"调频后仍需试收")
	check(Device.listen(d,1).sound=="radio","港务台信号")
	done(b.pack(s,uid),"修好收音机入柜")
	check(s.coast.signature("L",s.inv.items[uid]),"收音机验样")

func sew(s)->String:
	var inputs:=[]
	for kind in s.stitch.MODES[1]:
		goods(s,kind)
		inputs.append(s.stitch.available(s,kind)[0])
	var t=s.stitch
	if not done(t.cut(s,inputs,Vector2.ZERO,0,range(t.cut_line.size()-1)),"裁油布"): return ""
	for i in 3: t.clip(i)
	for i in t.track.size(): t.feed(0)
	t.lock_thread()
	t.flip()
	if not done(t.collect(s),"领取雨衣"): return ""
	for item in s.inv.owned():
		if item.kind!="raincoat": continue
		check(s.coast.signature("R",item) and item.sewn.seams==100,"手缝样衣")
		for defect in [{"holes":1},{"pocket":false},{"seams":74}]:
			var copy:Dictionary=item.duplicate(true)
			copy.sewn.merge(defect,true)
			check(not s.coast.signature("R",copy),"拒收次品 "+str(defect))
		return item.id
	check(false,"没有雨衣")
	return ""

func fan(s)->String:
	done(s.bench.buy(s,"fan_a"),"收旧扇")
	var d:Dictionary=s.bench.rack.values()[0]
	Device.listen(d,0)
	done(s.bench.pack(s,d.id),"低档试转后装箱")
	check(not s.coast.signature("T",s.inv.items[d.id]),"低档未通过")
	done(s.bench.receive(s,d.id),"重新上台")
	Device.listen(d,1)
	done(s.bench.pack(s,d.id),"高档试转后装箱")
	check(s.coast.signature("T",s.inv.items[d.id]),"静音扇通过")
	return d.id

func provisions(s,need:Dictionary)->Array:
	var ids:=[]
	for kind in need:
		for i in need[kind]: ids.append(goods(s,kind))
	return ids

func street()->void:
	var s=fresh()
	var f=s.facilities
	check(s.local_trade.remaining(s)==1,"初始跑腿")
	done(f.buy(s,"ground",true),"扩建")
	check(s.local_trade.remaining(s)==2,"加派跑腿")
	done(f.buy(s,"bench"),"电子装配台蓝图")
	var parts:=provisions(s,Catalog.PLANS.bench[3])
	if not done(f.place(s,"bench",parts,1164,1,1,false),"建台"): return
	s.level=1
	s.feet=Vector2(1164,615)
	done(f.start(s,"unit_1","lamp",provisions(s,Catalog.LINES.lamp[0])),"开工")
	ship_local(s,"L",goods(s,"cup"))
	ship_local(s,"R",goods(s,"grain"))
	check(s.local_trade.remaining(s)==0,"扩建后限两次")
	done(s.local_trade.gift(s,"L"),"取样")
	check(s.local_trade.gift(s,"L")!="","拒绝重复取样")
	sleep(s)
	ship_local(s,"L",goods(s,"coil"))
	check(s.market.partners.has("engineer"),"引见工程师")
	sleep(s)
	s.level=1
	s.feet=Vector2(1164,615)
	if not done(f.claim(s,"unit_1"),"两日后取灯"): return
	var uid:=""
	for item in s.inv.owned():
		if item.kind=="lamp":
			var alternate=reload_shop(s,"成品改送白塔礁")
			var draft:=[{"uid":item.id,"port":"L"}]
			var rows:Array=alternate.coast.quote(alternate,draft)
			done(alternate.coast.sail(alternate,draft,rows,alternate.day.day),"装配台灯具出海")
			check(alternate.coast.voyage.rows[0].kind=="lamp" and not alternate.inv.items.has(item.id),"出海灯具不能再送样")
			sleep(alternate)
			check(alternate.coast.trips==1 and alternate.coast.seals.is_empty(),"常规出货不冒充工艺样品")
			ship_local(s,"L",item.id)
		if item.kind=="scrap_radio": uid=item.id
	check(s.local_trade.stage("L")==3,"成品开样品委托")
	sleep(s)
	s=reload_shop(s,"待修样品")
	radio(s,uid)
	ship_local(s,"L",uid)
	s=reload_shop(s,"街坊担保")
	check(s.bench.outside.has(uid) and s.local_trade.progress.get("L")==4 and s.coast.referral(s,"L")=="旧港广播室","签收和介绍信")

func neighbours()->void:
	var s=fresh()
	done(s.facilities.buy(s,"ground",true),"扩建加派跑腿")
	for pair in [["cloth","tin"],["cord","spring"],["satchel","sailboat"]]:
		ship_local(s,"R",goods(s,pair[0]))
		ship_local(s,"T",goods(s,pair[1]))
		sleep(s)
	check(not s.local_trade.eligible("R",{"kind":"raincoat"}),"最后一单不收成衣")
	var jacket:=sew(s)
	var motor:=fan(s)
	ship_local(s,"R",jacket)
	ship_local(s,"T",motor)
	s=reload_shop(s,"样衣与静音扇送达")
	check(s.coast.referral(s,"R")=="雨巷邮局" and s.coast.referral(s,"T")=="临街旅店","样品换取两封介绍信")
	check(s.bench.outside[motor].holder=="临街旅店" and not s.inv.items.has(jacket),"工坊货号落在收货人名下")

func voyage()->void:
	var s=fresh()
	var uid:=goods(s,"scrap_radio")
	radio(s,uid)
	var ids:={"L":uid,"R":sew(s),"T":fan(s)}
	s=reload_shop(s,"三件样品装箱")
	var draft:=[]
	for k in s.coast.tide(s,s.day.day+1): draft.append({"port":k,"uid":ids[k]})
	check(s.coast.quote(s,draft,1).is_empty(),"无屋顶不能择潮")
	for key in ["yard","roof","base"]: done(s.facilities.buy(s,key,true),"扩建 "+key)
	var rows:Array=s.coast.quote(s,draft,1)
	if not check(rows.size()==3 and rows.all(func(r):return r.special and r.current),"三港认样和潮序"): return
	var net:int=s.coast.net(s,rows,s.flow.rank)
	var cash:int=s.day.cash
	check(s.coast.sail(s,draft,[],s.day.day,1)!="" and s.day.cash==cash,"过期清单")
	done(s.coast.sail(s,draft,rows,s.day.day,1),"装船")
	check(s.coast.sail(s,draft,rows,s.day.day,1)!="" and s.day.cash==cash-45,"一次性接驳")
	for id in ids.values(): check(not s.inv.items.has(id),"离店 "+id)
	s=reload_shop(s,"装船")
	sleep(s)
	check(s.coast.stamps.is_empty(),"择潮迟一天")
	sleep(s)
	check(s.coast.stamps.size()==2,"后院并行卸货")
	s=reload_shop(s,"航行中")
	var forged:Dictionary=s.dump()
	forged.coast.voyage.rows[1].uid=forged.coast.voyage.rows[0].uid
	check(not Session.new().restore(forged),"拒绝同一货号在两港复用")
	sleep(s)
	if not check(s.coast.trips==1 and s.coast.earned==net and s.coast.seals.size()==3 and s.coast.pennants.size()==1,"返港全额与首旗"): return
	s=reload_shop(s,"返港")
	for kit in [true,false]:
		var branch=reload_shop(s,"回程货选择")
		var kind:="kit" if kit else "electronic"
		done(branch.coast.collect(branch,"L",1,kit),"回程货 "+kind)
		check(branch.coast.collect(branch,"L",1,kit)!="","不得重复取货")
		check(branch.inv.owned().any(func(i):return i.kind==kind and i.q==77),"地下室提高回程货品质")
		reload_shop(branch,"已领取")

func returning_buyer()->void:
	var s=fresh()
	var draft:=[{"port":"L","uid":goods(s,"lamp")}]
	done(s.coast.sail(s,draft,s.coast.quote(s,draft),s.day.day),"单港试航")
	sleep(s)
	s=reload_shop(s,"驻店买手")
	done(s.trade.open(s.day,s.market.orders),"复航营业")
	while s.day.shop=="open":
		var g:Dictionary=s.trade.current()
		s.trade.start_service()
		if s.trade.current().get("id")=="rain": s.trade.answer_rain(s.day,0)
		if g.id=="coast_L":
			var cell:=goods(s,"cell")
			done(s.trade.sell_group(s,[cell]),"守灯人采购电池")
			check(s.local_trade.stage("L")==1 and not s.inv.items.has(cell),"外港回头客反哺广播室")
			return
		if g.get("important",false): s.trade.conclude(s.day)
		else: s.trade.dismiss(s.day)
	check(false,"未遇到守灯人")

func _initialize()->void:
	till(false)
	till(true)
	street()
	neighbours()
	voyage()
	returning_buyer()
	print("Coastal workshop ",checks," checks, ",failed," failed")
	quit(int(failed>0))
