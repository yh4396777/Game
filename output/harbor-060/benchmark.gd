extends "res://tests/first_week.gd"
## 复用正式首周种子。走连续街道的过门判定，省去步行、开盖与战斗。在内存里新开一局。
const Food = preload("res://pack/consumables.gd")
const ROUTE = ["留店", "晾衣巷", "晾衣巷和公寓", "公寓每三晚失败一次", "留店隔日吃喝", "公寓加测水", "公寓加测水并补杂货", "留店补杂货", "测水每三晚失败一次"]
const TARGET = {"water":4, "meal":2}
const PICK = ["meal","water","cloth","screw","cup","apple","bread","wire"]
var tests := 0
var drinkable := 0
var haul := 0
var sold_loot := 0
var nights := 0
var safe_nights := 0

const COLUMNS := "版本,策略,种子,最后日期,终局原因,第8夜后结余G,第30夜或终局结余G,首次达到390G日,升二级日,夜探数,成功数,带回件数,其中卖出件数,补货支出G,柜台回款G,验水瓶数,可饮瓶数"
var version := ""
var reference := {}
var compare := false

func load_reference(path:String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	check(file != null, "无法读取对照数据 " + path)
	if file == null: return
	check(",".join(file.get_csv_line()).trim_prefix("\ufeff") == COLUMNS, "数据列名不符")
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 1 and row[0].is_empty(): continue
		if row[0] != version: continue
		check(row.size() == COLUMNS.count(",")+1, "数据列数不符")
		if row.size()<3: continue
		var key := row[1]+"/"+row[2]
		check(not reference.has(key), "重复的策略和种子 " + key)
		reference[key] = ",".join(row)
	file.close()
	check(reference.size() == ROUTE.size()*SEEDS.size(), "对照数据不齐，工程版本 " + version)

func _initialize() -> void:
	version = str(ProjectSettings.get_setting("application/config/version"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--verify="):
			compare = true
			load_reference(arg.trim_prefix("--verify="))
	if failures:
		quit(1)
		return
	print("CSV,", COLUMNS)
	for mode in ROUTE.size():
		for roll in SEEDS:
			context = "%s 种子%d" % [ROUTE[mode],roll]
			simulate(roll,mode)
	if compare: check(reference.is_empty(), "仍有未复核的记录")
	print("CHECKS version=",version," rows=",ROUTE.size()*SEEDS.size()," compare=",compare," failures=",failures)
	quit(int(failures>0))

func opening(roll:int) -> Session:
	var s := Session.new()
	s.new_game(roll)
	s.flow.do_step(s,"mobile")
	s.flow.flags.read_tip = true
	s.flow.do_step(s,"bag")
	success(s.enter())
	for key in ["well","stall"]: s.flow.do_step(s,key)
	for item in s.inv.list_at("opening_box"): success(s.inv.move(item.id,"bag"))
	success(s.finish(true))
	for key in ["prints","till","shelf"]: s.flow.do_step(s,key)
	for item in s.inv.list_at("bag"): success(s.inv.move(item.id,"shelf"))
	s.flow.do_step(s,"sign")
	success(s.close_day())
	check(s.day.cash==100 and s.flow.rank==1,"开张")
	return s

func clean(s:Session) -> void:
	for item in s.inv.owned():
		if not item.kind.begins_with("empty_") and s.inv.fresh_factor(item)>0 and not (item.kind=="test_cell" and item.charge==0): continue
		if item.loc!="bag" and s.inv.move(item.id,"bag")!="": continue
		success(s.inv.discard(item.id))

func eat_and_stock(s:Session,consume_now:bool) -> void:
	for kind in TARGET:
		var stock := 0
		for it in s.inv.owned():
			if it.kind==kind and (kind!="water" or s.inv.proof_floor(it)>=60): stock+=1
		for i in maxi(0,TARGET[kind]-stock):
			if s.day.cash<Supply.LOCAL[kind].cost: break
			var err:=Supply.local_buy(s,kind,date,Supply.local_left(s,kind))
			if err!="":
				check("放不下" in err,err)
				break
	if consume_now:
		for it in s.inv.owned():
			if it.kind=="meal" and s.body.food<100: success(Food.eat(s.inv,s.body,it.duplicate(true)))
			if it.kind=="water" and s.inv.proof_floor(it)>=60 and s.body.water<1500:
				success(Food.drink(s.inv,s.body,it.duplicate(true)))

func test_water(s:Session) -> void:
	var meter:Dictionary={}
	for it in s.inv.owned():
		if it.kind=="tester_basic": meter=s.inv.items[it.id]
	if meter.is_empty(): return
	for it in s.inv.owned():
		if it.kind!="water" or it.proof>0: continue
		if meter.get("battery",{}).get("charge",0)==0:
			for cell in s.inv.owned():
				if cell.kind=="test_cell" and cell.charge>0:
					success(Food.replace_cell(s.inv,meter,cell))
					break
		if meter.get("battery",{}).get("charge",0)==0: break
		success(Food.test_portable(s.inv,it,meter))
		tests+=1
		drinkable+=int(s.inv.proof_floor(s.inv.items[it.id])>=60)

func replenish_goods(s:Session) -> void:
	if "stock" not in s.neighbours.visible_jobs(s): return
	for kind in ["grain","lamp"]:
		if s.inv.count_kind(kind)>0 or s.day.cash<s.neighbours.STOCK[kind]: continue
		s.neighbours.buy(s,kind)
		for it in s.inv.owned():
			if it.kind==kind and it.loc!="shelf": s.inv.move(it.id,"shelf")

func retail(s:Session,from_field:Dictionary) -> void:
	s.prepare_counter()
	var t = s.trade
	success(t.open(s.day,s.market.orders))
	s.market.opened(s)
	for slot in t.queue.size():
		var g:Dictionary = t.current()
		success(t.start_service())
		t.greet(s)
		if g.get("important",false):
			if g.id=="rain": success(t.answer_rain(s.day,0))
			success(t.conclude(s.day))
			continue
		if g.has("keepsake") or g.seller:
			success(t.dismiss(s.day))
			continue
		if g.has("lead"): t.hear(s.day)
		var choices:Array = s.inv.owned()
		choices.sort_custom(func(a,b):return t.unit_offer(s.inv,a.id)>t.unit_offer(s.inv,b.id))
		var picks := []
		for item in choices:
			if item.kind in ["tester_basic","test_cell"]: continue
			var price:int = t.unit_offer(s.inv,item.id)
			if price<=0 or price<Supply.LOCAL.get(item.kind,{}).get("cost",0): continue
			if t.selection(s.inv,picks+[item.id]).price<=g.budget: picks.append(item.id)
		if picks and t.selection(s.inv,picks).error=="":
			success(t.sell_group(s,picks))
			for uid in picks:
				if from_field.has(uid) and not s.inv.items.has(uid): sold_loot+=1
		else:
			s.shortage()
			success(t.dismiss(s.day))
	s.flow.close(s)
	check(s.flow.ack(s),"打烊")

func trip(s:Session,mode:int,from_field:Dictionary) -> void:
	nights+=1
	success(s.enter("trail"))
	var h=s.harbor
	var t=h.trail
	s.feet.x=t.gates().trail_laundry.x
	success(h.cross(s,"trail_laundry"))
	check(t.at=="laundry","晾衣巷")
	var ids:=[]
	for item in s.inv.list_at(t.current().bin):
		if s.inv.move(item.id,"bag")=="": ids.append(item.id)
	if mode>=2:
		s.feet.x=t.current().door
		success(h.cross(s,"path_site"))
		check(h.area=="apartment","进入雨巷公寓")
		for room in ["fridge","closet","tools"]:
			s.inv.field.touch(room)
			for item in s.inv.list_at(room):
				if mode in [5,6,8] and item.kind in ["tester_basic","test_cell"]:
					if item.kind=="tester_basic" and s.inv.count_kind("tester_basic")>0: continue
					if item.kind=="test_cell" and s.inv.owned().any(func(it):return it.kind=="test_cell" and it.charge>0): continue
				elif item.kind not in PICK or s.inv.fresh_factor(item)<=0: continue
				if item.kind!="test_cell" and s.inv.count_kind(item.kind)>=3: continue
				if s.inv.move(item.id,"bag")=="": ids.append(item.id)
		success(h.cross(s,"to_street"))
		check(h.area=="street","原门出楼")
	var safe:bool=mode not in [3,8] or nights%3!=0
	if safe:
		s.feet.x=t.gates().trail_shop.x
		success(h.cross(s,"trail_shop"))
		check(t.at==t.HOME,"走回铺门")
		s.feet.x=t.HOME_X
		safe_nights+=1
	s.finish(safe)
	check(not s.away() and h.last_return.get("success",false)==safe,"结算")
	for uid in ids:
		check((s.inv.items[uid].loc=="bag")==safe,"撤离物权")
		if safe:
			haul+=1
			from_field[uid]=true
	for it in s.inv.list_at("bag"):
		if it.kind not in ["tester_basic","test_cell"]: s.inv.move(it.id,"shelf")
	s.changed()

func simulate(roll:int,mode:int) -> void:
	date=1
	tests=0
	drinkable=0
	haul=0
	sold_loot=0
	nights=0
	safe_nights=0
	var from_field:={}
	var s:=opening(roll)
	var reached:=0
	var upgraded:=0
	var week_cash:=-1
	var spent:=0
	var income:=0
	for n in range(2,31):
		date=n
		check(s.day.day==n,"日期")
		clean(s)
		var before:int=s.day.cash
		if mode in [5,6,8]: test_water(s)
		eat_and_stock(s,mode!=4 or date%2==0)
		if n>=3 and mode in [6,7]: replenish_goods(s)
		spent+=before-s.day.cash
		before=s.day.cash
		retail(s,from_field)
		income+=s.day.cash-before
		if s.day.cash>=390 and not reached: reached=n
		if s.day.cash>=474 and not upgraded:
			success(s.flow.upgrade(s))
			upgraded=n
		if mode in [1,2,3,5,6,8]: trip(s,mode,from_field)
		success(s.close_day())
		check(s.day.cash==100+income-spent-(390 if upgraded else 0),"现金对账")
		if n==8: week_cash=s.day.cash
		if s.ending: break
		if n in [8,15,30]:
			var clone:=Session.new()
			check(clone.restore(JSON.parse_string(JSON.stringify(s.dump()))),"跨日读档 "+clone.restore_issue)
			s=clone
	var reason:="、".join(s.ending.get("causes",[]))
	var row := ",".join([version,ROUTE[mode],roll,s.day.day,reason,week_cash,s.day.cash,reached,upgraded,
		nights,safe_nights,haul,sold_loot,spent,income,tests,drinkable])
	print("CSV,",row)
	if compare:
		var key:String = ROUTE[mode]+"/"+str(roll)
		check(reference.get(key,"") == row, "对照值 %s\n本次值 %s" % [reference.get(key,"缺行"),row])
		reference.erase(key)
