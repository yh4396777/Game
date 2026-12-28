extends SceneTree
const Session=preload("res://core/session.gd")
var failed:=0

func _check(ok:bool,label:String) -> void:
	if not ok:
		failed+=1
		push_error(label)

func _create(place:String):
	var s=Session.new()
	s.start(352)
	s.day.shop="closed"
	s.day.hour=18
	s.day.cash=2500
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.harbor.shortcuts[place]=true
	_check(s.enter(place)=="","enter "+place)
	s.level=1
	s.feet=Vector2(556,615)
	s.run.patrols[0].x=601.
	s.run.grace=0.
	return s

func _initialize() -> void:
	var s=_create("ferry")
	var run=s.run
	var e=run.encounter
	_check(run.pulse(556,1)=="","ordinary action")
	_check(run.pulse(556,1)!="","reject double input")
	run.tick(.1,556,1,false)
	_check(int(run.patrols[0].get("marks",3))==3,"windup")
	run.tick(.22,556,1,false)
	_check(run.patrols[0].marks==2 and run.health==3,"accepted K")
	var restored=Session.new()
	_check(restored.restore(JSON.parse_string(JSON.stringify(s.dump()))),"save pending recovery")
	restored.run.link(restored)
	restored.run.tick(.12,556,1,false)
	_check(restored.run.patrols[0].marks==2,"no duplicate impact")
	run.tick(.12,556,1,false)
	run.confront(556,1,s)
	run.tick(.56,556,1,false)
	_check(run.patrols[0].points==1 and run.patrols[0].marks==1,"reply")
	var n:int=s.inv.items.size()
	var cargo:String=e.handover(s).item.id
	_check(e.interact(run,cargo) and not e.interact(run,cargo),"handover once")
	run.tick(.31,556,1,false)
	var mid=Session.new()
	_check(mid.restore(JSON.parse_string(JSON.stringify(s.dump()))),"save a handover in progress")
	_check(mid.run.carrying() and mid.run.encounter.cargo==cargo and mid.inv.items.has(cargo),"the same box stays in hand")
	mid.run.tick(.4,556,1,false)
	_check(not mid.inv.items.has(cargo) and mid.harbor.searched.get("handed")==1,"one box after resume")
	_check(not mid.run.encounter.interact(mid.run,cargo),"no duplicate on resume")
	run.tick(.40,556,1,false)
	_check(s.inv.items.size()==n-1 and int(s.harbor.searched.get("handed",0))==1,"one box")
	s.finish(false)
	_check(s.inv.items.size()==n-1,"delivered box stays delivered")
	s=_create("apartment")
	var meals:int=s.inv.list_at("fridge").size()
	s.feet.x=692
	var meal:String=s.run.encounter.handover(s).item.id
	_check(s.run.encounter.interact(s.run,meal),"return other person's crate")
	_check(s.run.patrols[0].gone and s.inv.list_at("fridge").size()==meals-1,"peaceful end")
	_check(not s.run.encounter.interact(s.run,meal),"no duplicated return")
	s=_create("ferry")
	run=s.run
	e=run.encounter
	run.tick(.04,556,1,false)
	e.target.tracks=["night","seat"]
	e.target.points=1
	_check(e.interact(run,e.handover(s).item.id),"start protected handover")
	run._bump(run.patrols[0])
	_check(run.health==2 and not run.carrying() and s.harbor.searched.get("handed")==1,"protect once but lose health")
	e.target.points=1
	var second:String=e.handover(s).item.id
	_check(e.interact(run,second),"start second handover")
	run.grace=0.
	run._bump(run.patrols[0])
	_check(run.health==1 and not run.carrying() and s.harbor.searched.get("handed")==1 and s.inv.items[second].loc=="galley","second interruption")
	s=_create("subway")
	s.level=0
	s.feet.x=760
	var counter=s.records.counter
	var id:String=s.inv.add("cup","bag",57,"旧港拾来的搪瓷杯")
	var old:int=s.day.cash
	var sell:int=counter._pay(s,s.inv.items[id])
	counter.deal(s,id,sell)
	counter.deal(s,id,sell)
	_check(not s.inv.items.has(id) and counter.lots.has(id) and s.day.cash==old+sell,"sale commits once")
	var other=Session.new()
	_check(other.restore(JSON.parse_string(JSON.stringify(s.dump()))),"restore dealer stock")
	var row=other.records.counter.quotes(other).filter(func(unit):return unit.id==id)[0]
	other.records.counter.deal(other,id,row.amount)
	_check(other.inv.items.has(id) and other.inv.items[id].q==57 and other.inv.items[id].origin=="旧港拾来的搪瓷杯","reclaimed original item")
	other.finish(false)
	_check(other.inv.items.has(id) and other.day.cash<old,"market purchase is final")
	s.day.day+=4
	counter.daily(s)
	_check(not counter.lots.has(id),"expired offer")
	var site=s.harbor.city.SITES.subway.event
	s.level=site[1]
	s.feet.x=site[0]
	var cash:int=s.day.cash
	s.harbor.city.inspect(s)
	s.harbor.city.inspect(s)
	_check(s.day.cash==cash,"no double-click purchase")
	s.run.tick(.31,s.feet.x,s.level,true)
	s.harbor.city.inspect(s)
	s.finish(false)
	_check(s.day.cash==cash-s.harbor.city.PRICE and s.inv.count_kind("relic")==1,"payment and item survive retreat")
	print("record encounters failures = ",failed)
	quit(int(failed>0))
