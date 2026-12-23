extends SceneTree
## 对照组使用同一个原箱与种子。只改变是否由吊篮带回，记录的是商品基础价，不预测成交。
const Session=preload("res://core/session.gd")
var errors:=0
var checks:=0

func check(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(what)

func sample(seed_value:int):
	var s=Session.new()
	s.start(seed_value)
	preload("res://tests/trading_fixture.gd").prepare(s)
	s.day.day=2
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=2
	return s

func reload(s):
	var loaded=Session.new()
	check(loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))),"reload")
	return loaded

func photograph() -> void:
	var s=sample(2)
	var uid:String=s.inv.add("cup","shelf",60,"蓝边杯 · 老街木箱")
	check(s.display.place(s,uid,56,60,31,0)=="","cup on display")
	s.neighbours.casebook.expose(s)
	var record:Dictionary=s.inv.items[uid].duplicate(true)
	s.inv.remove(uid)
	s.market.sold(s,[record],{"name":"老街坊","id":"clerk","story":true,"kind":"cup"},7,false)
	s.day.day+=15
	var saved=reload(s)
	var book=saved.neighbours.casebook
	check(book.ready(saved) and saved.harbor.lines.bells.apartment.serial==uid,"same identity")
	check("雨巷" in book.clues(saved)[2],"testimony")
	book.active=true
	book.evidence=7
	var other:String=saved.inv.add("cup","shelf",60,"别的杯子")
	book.resolve(saved,other)
	check(not book.finished and saved.harbor.lines.bells.has("apartment"),"same kind cannot replace original")
	book.resolve(saved,uid)
	check(saved.inv.items.has(uid) and not saved.harbor.lines.bells.has("apartment"),"reclaimed hook")
	var after=reload(saved)
	var cash:int=after.day.cash
	after.neighbours.casebook.resolve(after,uid)
	check(after.day.cash==cash and after.harbor.lines.bells.is_empty(),"no duplicate fee or bell")

func trial(seed_value:int,ask:bool,power:float) -> Dictionary:
	var s=sample(seed_value)
	var h=s.harbor
	h.shortcuts.apartment=true
	s.enter("apartment")
	var uid:String=h.lines._cargo(s,"apartment",power)
	var kind:String=s.inv.items[uid].kind
	var cash:int=s.day.cash
	check(s.inv.move(uid,"bag")=="","source to bag")
	if ask: h.lines.collected.apartment=uid
	s.finish(true)
	check(s.day.cash==cash and s.inv.items[uid].loc=="bag","no payment or duplicate")
	var prior:Array=s.inv.list_at("tools").duplicate(true)
	s.day.day=5
	s.flow.acknowledged=5
	s.day.raid="fresh"
	s.day.hour=18
	s.harbor.morning(s)
	check(s.enter("apartment")=="","revisit")
	var fresh:Array=s.inv.list_at("tools").filter(func(i):return i.origin.ends_with("第 5 日补货"))
	check(fresh.size()==1 and (not ask or fresh[0].kind==kind),"one ordinary slot")
	for old in prior: check(not s.inv.items.has(old.id),"retired serial not reused")
	return {"kind":fresh[0].kind,"value":s.inv.info(fresh[0].kind).price}

func _initialize() -> void:
	photograph()
	for power in [60.,130.,200.]:
		var changed:=0
		var delta:=0
		var mix:={}
		var directed:={}
		for i in 64:
			var original:=trial(i,false,power)
			var priority:=trial(i,true,power)
			mix[original.kind]=mix.get(original.kind,0)+1
			directed[priority.kind]=directed.get(priority.kind,0)+1
			changed+=int(original.kind!=priority.kind)
			delta+=priority.value-original.value
		print("impact ",power," samples 64, control ",mix,", priority ",directed,", changed ",changed,", base value delta ",delta," G")
	print("Line supply ",checks," checks, ",errors," failures")
	quit(int(errors>0))
