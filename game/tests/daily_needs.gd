extends SceneTree
## 一天的吃喝、隔日欠账和机器取料沿用正式规则，不读写存档。
const Body=preload("res://core/body.gd")
const Session=preload("res://core/session.gd")
const Stock=preload("res://shop/supplies.gd")
const Goods=preload("res://pack/consumables.gd")
const Flow=preload("res://shop/production_flow.gd")
const Store=preload("res://ui/storefront.gd")
var checks:=0
var failed:=0

func check(ok:bool,description:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(description)

func _initialize()->void:
	_recovery()
	_budget()
	_reserve()
	print("Daily needs ",checks," checks, ",failed," failed")
	quit(int(failed>0))

func _recovery()->void:
	var b:=Body.new()
	for day in range(1,4): check(b.sleep(day),"前三晚留有补救机会")
	var starving:=Body.new()
	starving.hunger=b.hunger
	check("明早" in starving.remark(4) and starving.remark(4)=="","饥饿致命时只预警一次")
	b.consume(99.5,1499.25)
	check(b.daily_need()=="还缺饱腹 1、饮水 1 mL" and b.pace()==.6,"零头也计入当天缺口")
	b.consume(.5,0)
	check(b.pace()==.8 and b.hunger==250 and b.thirst==4500,"只补回吃的")
	b.consume(0,.75)
	check(b.pace()==1 and b.hunger==250 and b.thirst==3750 and b.status()=="","补足后立即恢复步速")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(b.dump()))
	var loaded:=Body.new()
	check(loaded.restore(saved,4),"足量仍有积欠可续玩")
	loaded.consume(100,1500)
	check(loaded.dump()==b.dump(),"读档后重复吃喝不再抵扣")
	saved.thirst=5250
	check(not Body.new().restore(saved,4),"拒绝不可能的足量积欠")
	check(loaded.sleep(4) and loaded.status()!="","次日仍能感到此前亏空")
	for day in range(5,10):
		loaded.consume(100,1500)
		check(loaded.sleep(day),"连续吃喝逐日恢复")
	check(loaded.status()=="" and loaded.forecast().causes.is_empty(),"连续吃喝可还清")
	b=Body.new()
	for day in range(1,14):
		if day%2==0: b.consume(100,1500)
		check(b.sleep(day)==(day<13),"隔天断食不能无限持续 "+str(day))

func _shop()->Session:
	var s:=Session.new()
	s.new_game(581)
	s.flow.stage="trading"
	s.flow.rank=1
	s.day.day=2
	s.day.cash=100
	s.inv.opening_kit=false
	return s

func _budget()->void:
	var s:=_shop()
	check("旧街补货" in Store._provisions(s,[]),"补货确实有现货")
	for kind in ["meal","water","water","water"]:
		check(Stock.local_buy(s,kind,2,Stock.local_left(s,kind))=="","送达 "+kind)
	check(s.day.cash==60 and Stock.local_left(s,"water")==1 and Stock.local_left(s,"meal")==1,"40 G 备足一天，仍能留货出售")
	check("已验" in Store._provisions(s,[]),"睡前指明已有的饮用水")
	for it in s.inv.owned():
		if it.kind=="meal": check(Goods.eat(s.inv,s.body,it)=="","一份口粮")
		if it.kind=="water": check(Goods.proof_floor(it)>=60 and Goods.drink(s.inv,s.body,it)=="","已验水可直接饮用")
	check(s.body.forecast().hunger==0 and s.body.forecast().thirst==0,"一天实物补给足量")
	check(s.inv.count_kind("empty_bottle")==3,"原瓶留在原处")

func _reserve()->void:
	var s:=_shop()
	var jug:=s.inv.add("water_large","bag",50,"大瓶")
	var bottle:=s.inv.add("water","kitchen",50,"瓶装")
	var extra:=s.inv.add("water","kitchen",50,"瓶装")
	var bad:=s.inv.add("water","kitchen",50,"污染")
	s.inv.items[jug].proof=1
	s.inv.items[jug].ml=1000
	s.inv.items[bad].proof=1
	s.inv.items[bad].quality=5.
	var keep:=Flow._reserve(s,"kitchen",{"water":1})
	check(keep.size()==2 and keep.has_all([jug,bottle]) and "待验" in keep[bottle],"大瓶看余量，另留待验水")
	s.inv.items[bottle].quality=5.
	check(Flow._reserve(s,"kitchen",{"water":1})==keep,"留用不偷看未知水质")
	s.inv.items[extra].proof=1
	keep=Flow._reserve(s,"kitchen",{"water":1})
	check(keep.size()==2 and keep.has_all([jug,extra]),"优先已验水")
	s.inv.items[extra].order_tags=["contract"]
	keep=Flow._reserve(s,"kitchen",{"water":1})
	check(keep.has(bottle) and not keep.has(extra) and not keep.has(bad),"预订品和已知污染水不能抵饮用余量")
