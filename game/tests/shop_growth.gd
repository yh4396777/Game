extends SceneTree
## 从真实开店木箱走到第一次缺货、补货、回访。不直接填写顾客或订单。
const Session=preload("res://core/session.gd")
const Stock=preload("res://shop/supplies.gd")
const Growth=preload("res://shop/growth.gd")
const Meeting=preload("res://story/pickup_lines.gd")
const WalkIns=preload("res://shop/walk_ins.gd")
var failures:=0
var checks:=0

func check(value:bool,msg:String) -> void:
	checks+=1
	if not value:
		printerr("FAIL ",msg)
		failures+=1

func copy(s:Session) -> Session:
	var next:=Session.new()
	check(next.restore(JSON.parse_string(JSON.stringify(s.dump()))),"恢复存档")
	return next

func shop(seed_id:int,extras:bool) -> Session:
	var s:=Session.new()
	s.new_game(seed_id)
	var f=s.flow
	f.do_step(s,"bag")
	check(not f.pocket("bag") and not f.pocket("mobile") and s.enter()!="","没拿到手机不能取包出门")
	f.do_step(s,"mobile")
	check(f.pocket("mobile") and not f.pocket("bag") and f.unread(s) and s.enter()!="","手机拿在手上，还有一条未读，不能空手出门")
	f.do_step(s,"bag")
	check(f.pocket("bag") and f.unread(s) and not f.flags.has("read_tip"),"取包不用拆信，拿包不代读")
	check(copy(s).flow.unread(s),"续玩保留未读消息")
	check(s.enter()=="","出门")
	for step in ["well","stall"]: f.do_step(s,step)
	for item in s.inv.list_at("opening_box"):
		if not extras and item.kind in ["water","cup","beef"]: continue
		check(s.inv.move(item.id,"bag")=="","取货")
	check(s.finish(true)=="","回家")
	for step in ["prints","till","shelf"]: f.do_step(s,step)
	f.flags.view_shelf=true
	for item in s.inv.list_at("bag"):
		if item.kind in ["water","cup","beef"]: check(s.inv.move(item.id,"shelf")=="","陈列")
	f.do_step(s,"sign")
	check(s.close_day()=="" and s.day.cash==100 and f.rank==1,"正常开张")
	check(s.inv.count_kind("meal")==2 and s.inv.count_kind("water")==2+int(extras),"第一批货")
	for key in ["orders","workshop","facilities","neighbours","phone","upgrade","coast"]:
		check(not Growth.allows(s,key),"初次开门前未解锁 "+key)
	return s

# 走当面问价与翻画的真实分支。没答应就不收定金，第二次登门才带过磅联。
func milo(s:Session,scene:String)->void:
	var guest:Dictionary=s.trade.queue.front()
	var first:=scene=="raincoat"
	check((first and not s.pickup.met_milo() and s.trade.memories.has("first")) or (scene=="shipmates" and s.pickup.coffee=="declined" and s.pickup.milo_on<s.day.day),"米洛按来由出场 "+scene)
	var pages:=Meeting.scene(s,scene)
	var cash:int=s.day.cash
	for i in 60:
		var beat:=Meeting.locate(pages,guest.path)
		if beat.is_empty(): break
		var exits:=Meeting.exits(beat.row)
		var index:=1 if beat.stage in ["seven","terms","pass"] and exits.size()==2 else 0
		var next:String=exits[index][1]
		if next.begins_with("@"):
			check(next==("@declined" if first else "@farewell"),"米洛到店目的 "+next)
			check(s.pickup.resolve(s,scene,next.substr(1))=="","米洛当面谈完")
			check(s.day.cash==cash and s.market.orders.is_empty() and not s.market.flags.has("signed:milo"),"拒单与送磅单不收订金")
			return
		guest.path.append(index)
	check(false,"米洛的问话应有结尾")

func serve(s:Session) -> Dictionary:
	var t=s.trade
	s.prepare_counter()
	var scheduled:Array=t.queue.duplicate(true)
	s.prepare_counter()
	check(scheduled==t.queue,"同一批货不反复抽客")
	check(t.open(s.day,s.market.orders)=="","翻牌")
	s.market.opened(s)
	var sales:=0
	var inquiry:={}
	for i in t.total:
		check(t.start_service()=="","接待")
		var g:Dictionary=t.current()
		t.greet(s)
		check(not g.has("pickup") and not g.has("purpose") and s.market._booking(s,g).is_empty(),"新店无预约或定制 "+g.id)
		if g.has("scene_id"):
			milo(s,g.scene_id)
			continue
		if g.get("important",false):
			if g.id=="rain": t.answer_rain(s.day,0)
			t.conclude(s.day)
			continue
		if g.has("keepsake") or g.seller:
			t.dismiss(s.day)
			continue
		var sale:=""
		for item in WalkIns.stock(s):
			if t.selection(s.inv,[item.id]).error=="":
				sale=item.id
				break
		if g.get("lead",false):
			check(sale=="" and sales>=2 and inquiry.is_empty() and s.day.day>2,"先成交两次，再穿插一次缺货")
			t.hear(s.day)
			inquiry=g
			var cash:int=s.day.cash
			s.shortage()
			check(t.dismiss(s.day)=="" and s.day.cash==cash and s.market.orders.is_empty() and s.market.debt==0,"问价无定金、债务或约期")
			check(t.memories[g.id].get("wanted")==g.kind,"记得在找的货")
		else:
			check(sale!="","顾客应能用实际货品完成结算 D%d %s %s"%[s.day.day,g.id,g.kind])
			if sale=="": t.dismiss(s.day)
			else:
				check(t.sell_group(s,[sale])=="","售出实物")
				sales+=1
				if g.has("lead_return"):
					check(g.rate==135 and not t.memories[g.id].has("wanted"),"溢价回访结清")
	check(s.day.shop=="closed" and sales>=2,"营业反馈 %d D%d %s"%[s.draw_seed,s.day.day,scheduled.map(func(g):return g.id)])
	s.flow.close(s)
	check(s.flow.ack(s) and not s.flow.guiding(s),"确认首份日报后撤掉引导")
	return inquiry

func replenish(s:Session) -> void:
	for kind in ["bread","meal","water","cup"]:
		if s.inv.count_kind(kind)>0: continue
		var left:=Stock.local_left(s,kind)
		check(Stock.local_buy(s,kind,s.day.day,left)=="","即时补货 "+kind)
		var balance:int=s.day.cash
		check(Stock.local_buy(s,kind,s.day.day,left)!="" and balance==s.day.cash,"过期订单不重复扣钱")

func sequence(seed_id:int) -> void:
	var s:=shop(seed_id,seed_id%2==0)
	check(s.trade.queue[0].id=="first" and s.trade.total<=3,"初次营业人流")
	check(serve(s).is_empty(),"首轮不问缺货")
	check(s.trade.clues.get("met:foley")==2 and s.trade.clues.has("bought:foley") and s.neighbours.letters(s).is_empty(),"小满只来买东西，没有托事或留信")
	check(Growth.sale_days(s)==1 and Growth.allows(s,"upgrade") and not Growth.allows(s,"neighbours"),"同天成交只算一天")
	check(s.close_day()=="","过夜")
	replenish(s)
	check(not s.trade.queue.any(func(g):return g.id=="coffee_rush") and s.inv.count_kind("coffee")==0,"空柜不引来临时收咖啡的采购员")
	var ask:=serve(s)
	check(s.pickup.milo_on==3 and s.pickup.coffee=="declined","米洛问过咖啡，没订货")
	check(not ask.is_empty(),"获得第一条进货线索")
	if ask.is_empty(): return
	s=copy(s)
	check(s.trade.memories[ask.id].wanted==ask.kind and Growth.sale_days(s)==2,"保存客源")
	check(s.close_day()=="","次日回访")
	replenish(s)
	check(not s.trade.queue.any(func(g):return g.has("lead")),"连续两天不追问")
	check(s.inv.add(ask.kind,"shelf",50,"晾衣巷公寓")!="","找到客人问过的商品")
	s.prepare_counter()
	var back:Array=s.trade.queue.filter(func(g):return g.has("lead_return"))
	check(back.size()==1 and back[0].id==ask.id and back[0].kind==ask.kind,"原客带原需求来店 %d %s %s"%[seed_id,ask.id,s.trade.queue.map(func(g):return g.id)])
	s=copy(s)
	check(serve(s).is_empty(),"回访日不叠加询价")
	check(not s.trade.memories.get(ask.id,{}).has("wanted"),"回访售出")
	check(s.pickup.returned_on==4 and s.pickup.coffee=="declined","米洛回店送过磅联，未重复问价")

func slow_start() -> void:
	var s:=shop(23,false)
	for a in s.inv.owned(): s.inv.remove(a.id)
	s.prepare_counter()
	check(s.trade.vendor and s.trade.queue.back().seller,"断货时有补货渠道")
	for date in [4,8,15,18,22,25,48]:
		s.day.day=date
		s.market.morning(s)
		s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
		s.neighbours.morning(s)
		s.prepare_counter()
		check(s.market.offer(s).is_empty() and not Growth.allows(s,"orders") and not Growth.allows(s,"neighbours"),"空过日历不解锁委托")
		check(s.trade.queue.all(func(g):return g.seller or g.get("important",false) and g.id!="notice"),"无成交时不反复询价")
	var old:=Session.new()
	old.new_game(76)
	old.flow.flags={"cabinet":true,"bag":true}
	check(not Session.new().restore(old.dump()) and not old.flow.pocket("mobile"),"跳过拿手机的存档不能补发手机")

func _initialize() -> void:
	for n in 16: sequence(n+1)
	slow_start()
	print("Shop growth · ",checks," checks, ",failures," failed")
	quit(int(failures>0))
