extends "res://main.gd"
## 只供独立试玩场景。正式项目的 main.tscn 和起始库存不加载本脚本。
static func arrange(inv,cup:String) -> void:
	inv.move(cup,"bag",2,0)
	var lens:String=inv.add("lens","bag",50,"试音 · 旧镜片")
	inv.move(lens,"bag",1,3)
	var screw:String=inv.add("screw","bag",50,"试音 · 螺丝")
	inv.move(screw,"bag",3,3)

# Cross the D2 flood from the central shop and return along the same
# walkway to release a lowered basket. Walking west through the alley now
# changes rooms, so the old straight-line demo would miss the bell.
static func flight(game,target:int) -> bool:
	var ev:=InputEventKey.new()
	ev.keycode=KEY_W if target==2 else KEY_S
	ev.pressed=true
	game._input(ev)
	for i in 420:
		game.step(1./60.)
		if game.s.level==target and not game.world.stair: return true
	return false

static func west_landing(game) -> bool:
	for i in 300:
		if game.s.feet.x<332: break
		game.step(1./60.,-1)
	return flight(game,1) and game.s.feet.x<450 and game.s.harbor.area=="street"

static func leave_rope(game) -> bool:
	if not flight(game,2): return false
	for i in 90:
		if game.s.feet.x>581: return true
		game.step(1./60.,1)
	return false

func _ready() -> void:
	sandbox=true
	super._ready()
	for item in s.inv.owned(): s.inv.remove(item.id)
	s.inv.starter_bag()
	s.day.day=2
	s.day.cash=100
	s.market.day_start=100
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,{})
	s.trade.teach()
	var beef:String=s.inv.add("beef","shelf",50,"旧街 · 木箱")
	s.inv.add("water","bag",50,"旧街 · 木箱")
	var cup:String=s.inv.add("cup","bag",50,"旧街 · 木箱")
	s.trade.open(s.day)
	s.trade.start_service()
	s.trade.sell_group(s,[beef])
	s.trade.early_close(s.day)
	s.flow.close(s)
	s.flow.ack(s)
	s.enter("street")
	arrange(s.inv,cup)
	_sync(true)
	if not flight(self,2) or not west_landing(self):
		push_error("试走未到达西巷吊篮")
		get_tree().quit(1)
		return
	for i in 11: step(1./60.,-1)
	toast("街坊　「往右走，听见两声，照着回。轻响捎小件，重响捎大件。」")
	if OS.get_cmdline_user_args().has("--verify-demo"): _verify.call_deferred()

func _verify() -> void:
	var lines=s.harbor.lines
	set_process(false)
	for i in 22: step(1./60.,1)
	for i in 44: step(1./60.)
	if s.day.cash!=205 or not lines.lowered.is_empty() or world.nearby()!="rope_apartment":
		push_error("试玩开场状态异常")
		get_tree().quit(1)
		return
	var cup:Dictionary=s.inv.list_at("bag").filter(func(a):return a.kind=="cup")[0]
	var screw:Dictionary=s.inv.list_at("bag").filter(func(a):return a.kind=="screw")[0]
	for row in [[screw.id,2,3,"screw"],[screw.id,1,0,"wood"],[cup.id,1,0,"metal"]]:
		s.inv.move(screw.id,"bag",3,3)
		s.inv.move(row[0],"bag",row[1],row[2])
		interact("rope_apartment")
		for i in 58: step(1./60.)
		if lines.cargo(s,"apartment").get("kind")!=row[3]:
			push_error("实物判定与试听不符 "+row[3])
			get_tree().quit(1)
			return
		if row[3]!="metal":
			if not leave_rope(self) or not west_landing(self):
				push_error("试走未能返回吊篮")
				get_tree().quit(1)
				return
	interact("rope_apartment")
	var ok:bool=lines.collected.has("apartment") and s.day.cash==205
	print("Demo 3 cargo weights, collected=",ok)
	get_tree().quit(int(not ok))
