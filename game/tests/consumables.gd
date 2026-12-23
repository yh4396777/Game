extends SceneTree
const Inv=preload("res://pack/inventory.gd")
const C=preload("res://pack/consumables.gd")
const Body=preload("res://core/body.gd")
const Market=preload("res://shop/market.gd")
var inv:=Inv.new()
var body:=Body.new()
var total:=0
var failed:=0

func _check(ok:bool, description:String) -> void:
	total+=1
	if not ok:
		failed+=1
		push_error(description)

func _unit(kind:String,loc:="bag") -> Dictionary:
	var id:=inv.add(kind,loc,45,"测试")
	assert(id!="")
	return inv.items[id]

func _round_trip() -> void:
	var restored:=Inv.new()
	_check(restored.restore(JSON.parse_string(JSON.stringify(inv.dump()))),"应当可读档")

func _initialize() -> void:
	_food()
	_freshness()
	_drinks()
	_pouring()
	_pour_cost()
	_proof()
	_stacks()
	print("物品、食物、饮品和水质：%d / %d"%[total-failed,total])
	quit(1 if failed or total<40 else 0)

func _food() -> void:
	var soup:=_unit("soup")
	soup.order_tags=["lunch"]
	body.consume(80,600)
	_check(C.eat(inv,body,soup.duplicate(true))=="" and body.food==100 and body.water==900,"T31 汤食两项分别计入")
	_check(not inv.items.has(soup.id) and C.eat(inv,body,soup)!="","T31 旧选择失效")
	var beef:=_unit("beef")
	beef.order_tags=["dinner"]
	beef.cost=55
	inv.hold(beef.id)
	var old:=beef.duplicate(true)
	_check(C.eat(inv,body,old)=="" and inv.held=="","T32 手持消失")
	_check(beef.kind=="empty_beef" and not beef.has("cost") and not beef.has("order_tags"),"T32 空罐不带价与标记")
	_check(C.eat(inv,body,old)!="" and inv.items.size()==1,"T32 重复确认不产生第二只罐头")
	_round_trip()

func _freshness() -> void:
	inv=Inv.new()
	var fish:=_unit("fish")
	var meat:=_unit("meat")
	var milk:=_unit("milk","shelf")
	var water:=_unit("water")
	C.overnight(inv,1)
	C.overnight(inv,1)
	_check(inv.fresh_factor(fish)==0. and not inv.sellable(fish),"T34 鲜鱼过夜仍占位但不能正常卖")
	_check(meat.age==840 and milk.age==840,"T36 无电常温，重复过夜无效")
	_check(inv.move(meat.id,"kitchen")=="","T35 移柜")
	for i in [2,3]: C.overnight(inv,i,{"kitchen":1})
	_check(meat.age==1400 and C.freshness(meat)=="临期","T35 冷藏后累计六分之五")
	C.overnight(inv,4,{"kitchen":1})
	_check(C.freshness(meat)=="已变质" and water.ml==500 and not water.has("age"),"T35 变质边界与长期保存")
	_check(C.drink(inv,body,milk,1)!="" and C.pour(inv,milk,water,1)!="","T34 禁用变质牛奶")
	_round_trip()

func _drinks() -> void:
	inv=Inv.new()
	body=Body.new()
	var juice:=_unit("juice")
	C.overnight(inv,1)
	var tall:=_unit("empty_tall")
	_check(C.drink(inv,body,juice.duplicate(true),100)=="" and body.food==5 and juice.ml==300,"T33 按量先喝")
	_check(C.pour(inv,juice,tall,1000)=="" and tall.age==840 and juice.ml==0,"T33 换瓶保持保鲜")
	C.overnight(inv,1)
	_check(tall.age==840,"T33 分装后重放当天结算不可重复老化")
	_round_trip()
	_check(C.drink(inv,body,tall,300)=="" and body.food==20 and body.water==400,"T33 合计效果不变")
	var bottle:=_unit("water_large")
	bottle.proof=2
	bottle.cost=85
	var old:=bottle.duplicate(true)
	_check(C.drink(inv,body,old,700)=="" and bottle.ml==800 and inv.grams_of(bottle)==850,"T37 体积和重量")
	_check(inv.base_value(bottle)==64 and inv.purchase_price(bottle.id)==85,"T37 原购价与剩余价值")
	_check(C.drink(inv,body,old,700)!="" and bottle.ml==800,"T37 失效的旧数量")
	body=Body.new()
	var raw:=_unit("raw")
	for n in 2: _check(C.drink(inv,body,raw.duplicate(true),200)=="","T47 原水能喝")
	_check(body.illness==1 and body.water==300 and raw.proof==0,"T47 不重复叠加")
	var polluted:=_unit("water")
	polluted.quality=10.
	_check(C.warning(polluted)==C.warning(raw),"T47 未测水风险措辞一致")
	C.drink(inv,body,polluted,1)
	C.drink(inv,body,raw,1)
	body.consume(0,1200)
	_check(body.illness==2 and body.water==1500,"T48 不会被后续饮水治好")
	_check(C.drink(inv,body,bottle)!="" and bottle.ml==800,"补足时不主动喝空")
	body=Body.new()
	body.consume(0,1498)
	_check(C.drink(inv,body,raw)=="" and raw.ml==96 and body.water==1500,"T47 快捷饮用按真实有效量向上取整")
	for kind in ["beer","wine","spirits"]:
		var glass:=_unit(kind)
		var volume:int=glass.ml
		var mass:int=inv.grams_of(glass)
		_check(C.drink(inv,body,glass,volume)=="" and glass.kind=="bottle" and inv.grams_of(glass)==mass-volume,"饮品原瓶回收 "+kind)
	_round_trip()

func _pour_cost() -> void:
	inv=Inv.new()
	var paid:=_unit("raw")
	var glass:=_unit("empty_bottle")
	var bottle:=_unit("empty_bottle")
	paid.cost=11
	glass.cost=3
	bottle.cost=5
	_check(C.pour(inv,paid,glass,250)=="" and paid.cost==6 and glass.cost==8,"先分一半，余款留原瓶")
	_check(C.pour(inv,glass,bottle,250)=="" and glass.cost==3 and bottle.cost==10,"倒空后收回原瓶，瓶价不随水走")
	_check(C.pour(inv,paid,bottle,250)=="" and not paid.has("cost") and bottle.cost==16,"混入剩余水，三瓶合计仍为 19 G")
	_check(inv.purchase_price(bottle.id)==-1 and inv.purchase_price(glass.id)==3,"只显示未分装过的购入价")
	_round_trip()
	var zero:=_unit("raw")
	zero.cost=0
	_check(C.pour(inv,zero,glass,500)=="" and glass.cost==3 and C.portion(glass,500)==0,"零成本的水不分摊瓶价")
	var large:=_unit("raw")
	large.cost=2147483647
	var spare:=_unit("empty_bottle")
	spare.cost=1
	var before:=inv.dump()
	_check(C.pour(inv,large,spare,500)!="" and inv.dump()==before,"极端进价不得损坏原瓶或空瓶")

func _pouring() -> void:
	inv=Inv.new()
	var src:=_unit("water_large")
	var dst:=_unit("bottle")
	src.quality=90.
	src.proof=3
	src.ml=1200
	dst.cost=12
	var raw:=_unit("water_large")
	raw.quality=40.
	raw.proof=2
	_check(C.pour(inv,raw,dst,800)=="" and dst.quality==40 and dst.proof==2 and not dst.has("cost"),"T41 空瓶继承")
	var before:=inv.weight()
	var snapshot:=src.duplicate(true)
	_check(C.pour(inv,src,src,1)!="" and C.pour(inv,src,dst,-1)!="","T38 不合法操作")
	_check(C.pour(inv,snapshot,dst,1200)=="" and dst.quality==50 and dst.ml==1000 and src.ml==1000,"T40 只实际倒入 200")
	_check(src.proof==3 and dst.proof==0 and inv.weight()==before,"T40 两边证据及总重")
	_check(C.pour(inv,snapshot,dst,100)!="" and C.pour(inv,src,dst,1)!="","T38 拒绝重复确认及满瓶")
	var glass:=_unit("bottle")
	var stale:=glass.duplicate(true)
	inv.move(glass.id,"kitchen")
	_check(C.pour(inv,src,stale,10)!="" and glass.ml==0,"T38 目标已移动")
	_round_trip()
	for example in [[500,40.,500,100.,70.],[300,60.,700,90.,81.],[500,80.,500,90.,85.]]:
		var x:=_unit("water_large")
		x.quality=example[1]
		x.ml=example[0]
		x.proof=3
		var y:=_unit("water_large")
		y.quality=example[3]
		C.pour(inv,y,x,example[2])
		_check(x.quality==example[4] and inv.proof_floor(x)==-1.,"T39 T52 按实际毫升混合")
	var near:=_unit("water")
	near.quality=74.99
	near.proof=3
	for n in 4:
		var empty:=_unit("empty_bottle")
		C.pour(inv,near,empty,100)
		_check(inv.proof_floor(empty)==74.9 and C.proof(empty)=="饮用水 74.9","T41 不向上取整")
		_round_trip()
	inv=Inv.new()
	inv.starter_bag()
	for n in 3: _unit("metal")
	var large:=_unit("water_large","shelf")
	var dest:=_unit("empty_tall")
	_check(C.pour(inv,large,dest,1500)!="" and dest.ml==0 and large.ml==1500,"T38 超重回滚")

func _proof() -> void:
	inv=Inv.new()
	var qualities:=[0.,19.99,20.,59.99,60.,74.99,75.,89.99,90.,100.]
	for i in qualities.size():
		_check(C.grade(qualities[i])==C.GRADES[floori(i*.5)],"T43 水质分界")
	var low:=_unit("tester_basic")
	var pro:=_unit("tester_pro")
	var water:=_unit("water")
	water.quality=85.8
	var first:=_unit("test_cell")
	var second:=_unit("test_cell")
	var mass:=inv.weight()
	_check(C.test_portable(inv,water,low)!="" and water.proof==0,"T44 无电")
	C.replace_cell(inv,low,first)
	C.replace_cell(inv,pro,second)
	_check(inv.weight()==mass and not inv.items.has(first.id),"T44 电池随设备移动")
	var snapshot:=water.duplicate(true)
	_check(C.test_portable(inv,snapshot,low)=="" and low.battery.charge==9 and water.ml==500,"T44 新读数扣一格")
	_check(C.test_portable(inv,snapshot,low)!="" and C.test_portable(inv,water,low)=="" and low.battery.charge==9,"T44 重试和查看不扣电")
	_check(inv.proof_floor(water)==60. and C.test_portable(inv,water,pro)=="" and inv.proof_floor(water)==85.8,"T45 简易后再用专业")
	_check(C.test_portable(inv,water,low)=="" and water.proof==3 and low.battery.charge==9,"T45 低级不覆盖")
	var power:={"energy":2}
	var batch:=[water,_unit("water"),_unit("raw"),_unit("distilled")]
	_check(C.test_batch(inv,batch,power)!="" and power.energy==2 and batch[1].proof==0,"T46 整批失败")
	batch.pop_back()
	batch.append(batch[1])
	_check(C.test_batch(inv,batch,power)=="" and power.energy==0 and batch[2].proof==3,"T46 去重")
	var replacement:=_unit("test_cell")
	C.replace_cell(inv,low,replacement)
	_check(low.battery.id==replacement.id and inv.items[first.id].charge==9,"T44 旧电池原量退回")
	_round_trip()
	var invalid:=inv.dump()
	invalid.items[water.id].ml=1501
	_check(not inv.restore(invalid),"T59 不接收损坏容量")
	var current:=inv.dump()
	for id in [water.id,low.id,first.id]:
		invalid=current.duplicate(true)
		for key in ["revision","ml","capacity","liquid","quality","proof","battery","charge","vessel","tare"]:
			invalid.items[id].erase(key)
		_check(not inv.restore(invalid) and inv.dump()==current,"T59 读档不补写耗材 "+id)

func _stacks() -> void:
	inv=Inv.new()
	var a:=_unit("card")
	var b:=_unit("card")
	a.cost=20
	_check(inv.merge_stack(a.id,b.id)=="" and inv.stack(a.id).size()==2,"T09 普通卡合并")
	_check(inv.split_stack(a.id)=="" and inv.purchase_price(a.id)==-1,"T09 拆开仍不显示购价")
	a.order_tags=["key"]
	_check(inv.merge_stack(a.id,b.id)!="","T09 标记不同不合并")
	a.erase("order_tags")
	var c:=_unit("card")
	_check(inv.merge_stack(a.id,b.id)=="" and inv.merge_stack(c.id,b.id)=="","T09 合并三件")
	_check(inv.set_mark([a.id,c.id],"personal",true)=="" and inv.stack(a.id).size()==2 and inv.stack(b.id).size()==1,"T09 拆出被标记的两件")
	while inv.add("document","bag",45,"测试")!="": pass
	var before:=inv.dump()
	_check(inv.set_mark([a.id],"personal",false)!="" and inv.dump()==before,"T09 无处拆分时保留整堆")
	var market:=Market.new()
	market.orders.cards={"id":"cards","kind":"card","qty":1,"min_q":1}
	_check(market.toggle_tag({"inv":inv},"cards",a.id)!="" and inv.dump()==before,"T09 订单标记不能绕过拆分检查")
	inv.remove(b.id)
	_check(market.toggle_tag({"inv":inv},"cards",a.id)=="" and inv.stack(a.id).size()==1 and not market.tagged(c,"cards"),"T09 订单只标记实际选中件")
	_round_trip()
