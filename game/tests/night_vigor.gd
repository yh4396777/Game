extends SceneTree
## 只用内存里的新局和同版快照。饮食、货重、装备耐久都按实际物件结算。
const Session=preload("res://core/session.gd")
const Goods=preload("res://pack/consumables.gd")
const Gear=preload("res://pack/field_gear.gd")
const Load=preload("res://pack/return_load.gd")
const Access=preload("res://raid/trail_access.gd")
const Supplies=preload("res://shop/supplies.gd")
var checks:=0
var failed:=0

func check(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(what)

func _initialize() -> void:
	var first:=Session.new()
	first.new_game(338)
	first.body.consume(100,1500)
	check(Load.bare_limit(first)==12000 and Session.Run.water_saving(first)==0.,"开场没有夜探加成")
	_pipe(14000)
	_pipe(17000)
	_evade()
	print("Night vigor · %d checks, %d failed"%[checks,failed])
	quit(int(failed>0 or checks<40))

func _evening():
	var s:=Session.new()
	s.new_game(338)
	s.flow.stage="trading"
	s.flow.rank=1
	s.inv.opening_kit=false
	s.day.day=9 # 雨天，检验雨衣效果与饮水同时生效。
	s.day.hour=18
	s.day.cash=100
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.level=1
	s.feet=Vector2(305,615)
	return s

func _resume(s):
	var again:=Session.new()
	var ok:=again.restore(JSON.parse_string(JSON.stringify(s.dump())))
	check(ok,"同版续玩 "+again.restore_issue)
	return again

func _wear(s,kind:String) -> String:
	var id:String=s.inv.add(kind,"bag",60,"随身装备")
	check(id!="" and s.inv.equip(id)=="","穿戴 "+kind)
	return id

func _pipe(weight:int) -> void:
	var s=_evening()
	var gloves:=_wear(s,"gloves")
	s.inv.items[gloves].uses_left=1
	check(s.inv.upgrade_bag()=="","换包腾出格子")
	var cargo:=["wood","wood","wood","wood"] if weight==14000 else ["metal","metal","cup","cup","cup","cup"]
	for kind in cargo: check(s.inv.add(kind,"bag",60,"随身旧料")!="","装入 "+kind)
	var receipt:={}
	check(Supplies.local_buy(s,"meal",9,2,receipt)=="" and s.day.cash==90,"打烊后用现金买一份口粮")
	check(s.inv.move(receipt.uid,"bag")=="" and s.enter("trail")=="","把口粮带进夜探")
	s.feet.x=s.harbor.trail.RIGHT
	check(s.harbor.cross(s,"trail_laundry")=="" and s.harbor.trail.at=="laundry","从铺门走到晾衣巷")
	s.level=2
	s.feet=Vector2(1135,465)
	check(Load.bare_limit(s)==12000 and Load.pipe_limit(s)==15000,"未吃口粮沿用原限重")
	if weight==17000:
		check("15 kg" in s.harbor.cross(s,"bypass_pipe") and Gear.left(s.inv.items[gloves])==1,"没爬过去不磨手套")
	var meal:Dictionary=s.inv.items[receipt.uid].duplicate(true)
	check(Goods.eat(s.inv,s.body,meal)=="" and s.inv.weight()==weight,"途中吃掉口粮，包里只剩旧料")
	check(Goods.eat(s.inv,s.body,meal)!="" and Load.bare_limit(s)==14000 and Load.pipe_limit(s)==17000,"只加一次，徒手和手套叠加")
	check("17 kg" in Access.routes(s).bypass_pipe.label and s.inv.limit()==35000 and Load.blocked_drain(s)!="","水管提示更新，背包和窄渠限制不变")
	if weight==17000:
		check("17 kg" in Load.preview(s,{"kind":"screw","loc":"tools"}),"再拿螺丝会超过吃饱戴手套的限重")
	s=_resume(s)
	check(s.harbor.cross(s,"bypass_pipe")=="" and s.harbor.trail.at=="pump","续玩后按实际限重过管")
	var needs_gloves:=weight>14000
	check(Gear.left(s.inv.items[gloves])==int(not needs_gloves),"只有超过当下徒手限重才磨损")
	if needs_gloves:
		check("14 kg" in s.harbor.cross(s,"bypass_pipe") and s.harbor.trail.at=="pump","手套磨坏后按饱腹徒手限重折返")
	s.finish(true)
	check(s.close_day()=="" and Load.bare_limit(s)==12000,"休息后按新一天的饮食算")

func _evade() -> void:
	var s=_evening()
	var boots:=_wear(s,"boots")
	var coat:=_wear(s,"raincoat")
	var bottle:String=s.inv.add("water_large","bag",60,"自留水")
	check(s.enter("trail")=="" and s.run._raincoat(s),"穿雨衣出门")
	check(Goods.drink(s.inv,s.body,s.inv.items[bottle],1499)=="" and Session.Run.water_saving(s)==0.,"少一毫升仍未喝足")
	check(Goods.drink(s.inv,s.body,s.inv.items[bottle])=="" and Session.Run.water_saving(s)==2.,"途中喝足立即省力")
	s=_resume(s)
	var load_cost:float=4.*s.inv.weight()/s.inv.limit()
	var cost:float=s.run.evade_cost(s)
	check(is_equal_approx(cost,1.+load_cost),"喝足、雨靴和雨衣叠加，保留负重消耗")
	s.run.patrols=[{"x":s.feet.x+80.,"floor":s.level,"state":"walk","gone":false}]
	s.body.stamina=cost-.1
	check(not s.run.evade(s.feet.x,s.level,1) and Gear.left(s.inv.items[boots])==40,"体力不足时不磨损")
	s.body.stamina=cost
	check(s.run.evade(s.feet.x,s.level,1) and is_zero_approx(s.body.stamina),"体力刚够完成一次侧闪")
	check(not s.run.evade(s.feet.x,s.level,1) and Gear.left(s.inv.items[boots])==39 and Gear.left(s.inv.items[coat])==31,"连按不多扣耐久")
	var sick=_evening()
	var bad:String=sick.inv.add("raw","bag",50,"原水")
	var fresh:String=sick.inv.add("water_large","bag",60,"清水")
	check(Goods.drink(sick.inv,sick.body,sick.inv.items[bad])=="" and Goods.drink(sick.inv,sick.body,sick.inv.items[fresh])=="","喝过原水又补足清水")
	check(sick.body.water==1500 and sick.body.illness>0 and Session.Run.water_saving(sick)==0.,"带病喝足也不减耗")
	s.finish(true)
	check(s.close_day()=="" and Session.Run.water_saving(s)==0.,"过夜后不再享受昨晚的饮水效果")
