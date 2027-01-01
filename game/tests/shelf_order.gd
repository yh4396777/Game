extends "res://tests/retail_growth.gd"
## 同一张主柜挪动同一批货。保留实际人物队列、已经约好的客人和当日需求。
const DAYS:=[5,8,13,16,22]

func _stock(s,kind:String,n:int)->Array:
	success(s.facilities._grant(s,{kind:n},64,"炉边",{"basis":14},"备料","shelf"))
	return s.inv.list_at("shelf").filter(func(p):return p.kind==kind).map(func(p):return p.id)

func _look(s)->String:
	s.prepare_counter()
	var guests:Array=s.trade.queue.filter(func(g):return g.has("shift_limit"))
	check(guests.size()<=1,"一天最多一个代买人")
	return guests[0].kind if guests else "-"

func _direct()->void:
	var s:=shop()
	set_queue(s,[])
	var six:=_stock(s,"bread",4)
	var two:=_stock(s,"kit",2)
	Walk.prepare(s)
	check(_look(s)=="bread","柜头摆面包")
	var all:Array=six+two
	for id in all: success(s.inv.move(id,"bag"))
	for id in two+six: success(s.inv.move(id,"shelf"))
	var kit:Dictionary=s.inv.items[two[0]]
	check("修理包" in Prices.display_note(s,kit) and "修理包" in Prices.gate_note(s),"柜前和营业牌同一批")
	check(_look(s)=="kit" and _look(s)=="kit","挪到柜头，原编号更早的四个面包不抢走机会")
	kit.marked=true
	check(_look(s)=="bread" and Prices.display_note(s,kit)=="","自留一包不算整批")
	kit.erase("marked")
	success(Prices.sign(s,"sale",six[0],s.day.day))
	check(_look(s)=="bread" and "挂了牌的面包" in Prices.display_note(s,kit),"挂牌先于柜头")
	success(Prices.sign(s,"plain",six[0],s.day.day))
	# 卸牌后次序按眼前的柜位。开门才定下来。
	check(_look(s)=="kit","摘牌让回柜头")
	var copy:=restore(s)
	check(_look(copy)=="kit","开门前恢复原位置")
	success(s.trade.open(s.day,s.market.orders))
	s.market.opened(s)
	var queue:Array=s.trade.queue.duplicate(true)
	success(s.inv.move(two[0],"bag"))
	check(_look(s)=="kit" and s.trade.queue==queue,"迎客后不因撤货临时换人")
	copy=restore(s)
	check(_look(copy)=="kit" and copy.trade.queue==queue,"开门后续玩保留来客")
	check(s.inv.items.has_all(all) and s.day.cash==800,"陈列和挂牌没有代卖")

func _series()->void:
	var tally:={}
	for day_id in DAYS:
		for seed_id in range(1,97):
			var s:=shop(3,seed_id,day_id)
			s.flow.flags.sale_days=mini(13,day_id-1)
			var fixed:Array=s.trade.queue.filter(func(g):return g.story or g.seller or g.get("important",false) or g.has("pickup")).map(func(g):return g.id)
			var bread:=_stock(s,"bread",3)
			var kits:=_stock(s,"kit",3)
			var first:=_look(s)
			var all:Array=bread+kits
			for uid in all: success(s.inv.move(uid,"bag"))
			for uid in kits+bread: success(s.inv.move(uid,"shelf"))
			var next:=_look(s)
			check(Prices.displays(s,day_id).keys()[0]=="kit","同一批调了位置")
			check(s.trade.queue.map(func(g):return g.id).filter(func(id):return id in fixed)==fixed,"约访和独立来客留在原序")
			check(s.trade.queue.size()<=10 and s.trade.queue.size()==s.trade.total,"代买不添额外队列")
			check(s.inv.items.has_all(all) and s.day.cash==800,"仍未成交")
			var pair:=first+"→"+next
			tally[pair]=int(tally.get(pair,0))+1
			if next!="kit":
				for who in ["keeper","porter"]:
					check(s.trade.queue.any(func(g):return g.id==who and not g.get("local_pick",false)),"另有约在先才让出班单")
			success(Prices.sign(s,"sale",kits[0],day_id))
			var sign_result:=_look(s)
			check(sign_result==next,"左上这批挂牌，不挤走本要捎两包的人")
			check(not s.trade.queue.any(func(g):return g.get("advert",false) and g.kind==sign_result),"同一批不重复招客")
	print("Display ",tally)
	check(tally.get("bread→kit",0)>450,"调换前后，优先陈列确实能改变大多数班单")

func _initialize()->void:
	_direct()
	_series()
	print("Shelf order ",checks," checks, ",failures," failed")
	quit(int(failures>0))
