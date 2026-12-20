extends SceneTree
## godot --headless --path game --script res://tests/rules.gd

const Day = preload("res://shop/day.gd")
const Trade = preload("res://shop/trade.gd")
const Workshop = preload("res://shop/workshop.gd")
const Inventory = preload("res://pack/inventory.gd")
const Grid = preload("res://pack/grid.gd")
const Run = preload("res://raid/run.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	for test in [
		_layout, _cargo, _expedition, _clock, _customers, _quotes, _vendor, _workshop,
		_route.bind("store"), _route.bind("sign"), _route.bind("waterworks")
	]:
		if test.call() != true:
			_check(false, "%s did not finish" % test.get_method())
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("FAIL " + label)


func _stock():
	var inv := Inventory.new()
	inv.init_stock()
	return inv


func _copy(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


func _layout() -> bool:
	var inv := Inventory.new()
	_check(inv.dimensions("bag") == Vector2i(8, 6), "bag size")
	_check(inv.dimensions("store") == Vector2i.ZERO, "basement starts empty")
	_check(inv.add("cup", "store", 30, "").is_empty(), "unbuilt store rejects items")
	var raw := inv.add("raw", "bag", 70, "tank")
	var cup := inv.add("cup", "bag", 40, "closet")
	_check(inv.move(cup, "bag", 1, 0) == "", "L shape leaves a real hole")
	var before := inv.dump()
	_check(inv.move(raw, "bag", 0, 0, 1) != "", "rotated L collides")
	_check(inv.move(cup, "bag", 8, 0) != "", "right edge")
	_check(inv.move(cup, "bag", 0, -1) != "", "top edge")
	_check(inv.dump() == before, "rejected moves preserve every item")
	var wood := inv.add("wood", "bag", 40, "tools")
	_check(inv.move(wood, "bag", 7, 2) != "", "horizontal plank protrudes")
	_check(inv.move(wood, "bag", 7, 2, 1) == "", "vertical plank fits bottom corner")
	_check(inv.occupied("bag").size() == 8 and inv.items.size() == 3, "unique cells")
	var orientation:=0
	for turn in 4: orientation=Grid.rotate(orientation)
	_check(orientation==0 and Grid.cells("10/11",orientation)==Grid.cells("10/11"),"full rotation")
	for turn in range(8):
		_check(Grid.mirror(Grid.mirror(turn))==turn,"two mirrors preserve the original turn")
	var mirrored:=Grid.cells("10/11",Grid.mirror(0))
	_check(mirrored.has(Vector2i(1,0)) and not mirrored.has(Vector2i.ZERO),"mirror moves the notch")
	var invalid := inv.dump()
	invalid.items[cup].x = 0
	before = inv.dump()
	_check(not inv.restore(invalid) and inv.dump() == before, "reject overlapping save")
	_check(inv.restore(_copy(before)) and inv.dump() == before, "integer layout after JSON")
	return true


func _cargo() -> bool:
	var inv := Inventory.new()
	for i in 8:
		inv.add("metal", "bag", 33, "tools")
	var bottle:=inv.add("water_large", "shelf", 40, "tank")
	inv.items[bottle].ml=950
	_check(inv.move(bottle,"bag")=="","partially filled bottle fits at exact limit")
	_check(inv.weight() == 65000, "65 kg exactly fits")
	var before := inv.dump()
	_check(inv.add("screw", "bag", 30, "tools") == "", "reject 150 g excess")
	_check(inv.dump() == before, "overweight leaves serial and items untouched")
	inv.built = true
	var plate: String = inv.owned()[0].id
	_check(inv.move(plate, "store") == "" and inv.weight() == 57000, "stored weight")
	_check(inv.count_kind("metal") == 8 and inv.list_at("store").size() == 1, "one owner")
	var stock = _stock()
	before = stock.dump()
	var old: String = stock.list_at("kitchen")[0].id
	_check(stock.move(old, "bag") == "", "pack a meal before departure")
	var box: Array = stock.list_at("tools")
	var first: Dictionary = box[0]
	_check(stock.move(first.id, "bag") == "", "retrieve a part")
	_check(stock.move(box[2].id, "tools", first.x, first.y) != "", "return slot held")
	_check(stock.move(first.id, "shelf") != "", "pending cargo cannot leave the bag")
	var relief: String = stock.list_at("relief")[0].id
	_check(stock.move(relief, "bag") == "", "retrieve relief")
	var saved := Inventory.new()
	_check(saved.restore(_copy(stock.dump())), "reload pending cargo")
	saved.finish_run(false)
	_check(saved.items[old].loc == "bag" and saved.items[first.id] == before.items[first.id],
		"failed run preserves old cargo and returns fresh cargo")
	_check(saved.items[relief] == before.items[relief] and saved.items.size() == before.items.size(),
		"relief returned exactly once")
	_check(saved.move(relief, "bag") == "", "retrieve returned relief")
	saved.finish_run(true)
	saved.finish_run(false)
	_check(saved.items[relief].home == "" and saved.list_at("relief").size() == 1,
		"finished run cannot be rolled back twice")
	return true


func _expedition() -> bool:
	var run := Run.new()
	run.begin(2)
	_check(run.health == 2, "pressure reduces stamina")
	_check(run.tick(1.9, Run.EXIT_X, 1, false) == "", "exit requires two seconds")
	run.tick(0.2, Run.EXIT_X, 2, false)
	_check(run.exit_time == 0, "leaving exit cancels hold")
	run.tick(1.0, Run.EXIT_X, 1, false)
	var loaded := Run.new()
	loaded.restore(_copy(run.dump()))
	_check(loaded.tick(1.0, Run.EXIT_X, 1, false) == "escaped", "saved exit progress")
	run.begin(0)
	run.tick(0.01, run.patrol_x, 1, true)
	_check(run.health == 3, "sneaking avoids patrol")
	run.tick(0.01, run.patrol_x, 1, false)
	_check(run.health == 2, "contact costs one stamina")
	_check(run.tick(run.remaining, Run.EXIT_X, 1, false) == "escaped", "long frame stops at earlier exit")
	_check(run.remaining>470 and run.exit_time==Run.HOLD,"unused part of frame not simulated")
	_check(run.tick(0.4,Run.EXIT_X,1,false)=="","do not award a second exit")
	run.begin(0)
	run.remaining = 1.99
	_check(run.tick(5,Run.EXIT_X,1,false)=="failed" and run.remaining==0 and run.exit_time<2,"deadline first")
	run.begin(0)
	run.remaining = 2.0
	_check(run.tick(3,Run.EXIT_X,1,false)=="escaped" and run.remaining==0,"exact tie with stamina")
	run.begin(0)
	run.remaining=.1
	run.exit_time=1.9
	run.health=0
	_check(run.tick(.2,Run.EXIT_X,1,false)=="failed" and not run.escaped,"stamina lost first")
	return true


func _clock() -> bool:
	var d := Day.new()
	var inv = _stock()
	_check(d.cash == 60 and d.rep == 50 and d.hour == 7 and d.days_left(inv) == 2, "opening")
	_check(d.settle(inv) != "" and inv.count_kind("water") == 2, "no early settlement")
	_check(d.wait_until(12) == "" and d.shop == "missed" and d.raid == "fresh", "skip shop")
	_check(d.wait_until(18) == "" and d.raid == "fresh", "night is independent")
	d.raid = "away"
	_check(d.wait_until(22) != "" and d.hour == 18, "no skipping active run")
	d.raid = "fresh"
	_check(d.wait_until(22) == "" and d.raid == "missed", "skip expedition")
	for target in [0, 0, 2, 4, 5]:
		if d.hour != 22:
			d.wait_until(22)
		_check(d.settle(inv) == "" and d.pressure == target, "starvation pressure %d" % target)
	_check(d.day == 5 and d.settle(inv) != "" and d.wait_until(12) != "", "evacuation final")
	d = Day.new()
	inv = _stock()
	d.temperature = 9
	d.wait_until(22)
	d.settle(inv)
	_check(d.pressure == 1, "cold checked after full meal")
	d.temperature = 10
	d.wait_until(22)
	d.settle(inv)
	_check(d.pressure == 0, "10 C sufficient, full meal relieves pressure")
	inv.add("raw", "bag", 100, "test")
	d.wait_until(22)
	d.settle(inv)
	_check(d.pressure == 2 and inv.count_kind("raw") == 1, "raw water is not drinking water")
	return true


func _customers() -> bool:
	var d := Day.new()
	var trd := Trade.new()
	var inv = _stock()
	trd.generate(d, 2)
	_check(trd.current().is_empty() and trd.queue.size() == trd.buyers, "nobody before opening")
	_check(trd.open(d) == "" and trd.current().id == "tao", "story occupies a buyer slot")
	_check(trd.open(d) != "" and d.wait_until(12) != "", "no reopening or waiting during service")
	trd.tick(d, 45.0)
	var before := trd.dump()
	trd.restore(_copy(before))
	trd.generate(d, 8)
	_check(trd.dump() == before and trd.patience == 15.0, "reload never refreshes queue or time")
	_check(trd.tick(d, 15.0) != "" and not trd.current().story, "timeout advances to next buyer")
	_check(trd.start_service() == "", "start serving")
	trd.tick(d, 120.0)
	_check(trd.patience == 60.0 and d.hour == 7, "conversation freezes patience and world")
	for i in trd.queue.size():
		trd.dismiss(d)
	_check(d.shop == "closed" and d.hour == 8 and d.rep == 50, "rejection costs no reputation")
	_check(trd.dismiss(d) != "" and trd.open(d) != "" and d.hour == 8, "one closing per day")
	for next_day in range(2, 6):
		d.wait_until(22)
		d.settle(inv)
		trd.generate(d, 2)
		_check((trd.queue[0].id=="tao") == (next_day >= 4), "D+3 and deferred Tao visit D%d" % next_day)
	return true


func _quotes() -> bool:
	var d := Day.new()
	var trd := Trade.new()
	var inv = _stock()
	trd.generate(d, 14) # First ordinary customer asks for water.
	trd.open(d)
	var clue: String = inv.list_at("locker")[0].id
	_check(trd.quote(inv, clue) == 0, "outside items cannot be sold")
	_check(inv.add("clue","bag",33,"test")=="" and inv.move(clue,"bag")=="","only the original clue can be retrieved")
	inv.finish_run(true)
	var offer: String = clue
	_check(trd.sell(d, inv, offer) != "", "no sale before service")
	trd.start_service()
	var snapshot: Dictionary = inv.dump()
	var price := trd.quote(inv, offer)
	_check(price > 0 and price <= 8 and inv.dump() == snapshot and d.cash == 60,
		"unsolicited quote is cancellable and within budget")
	_check(trd.sell(d, inv, offer) == "" and not inv.items.has(offer) and d.cash == 60 + price,
		"selling a clue transfers both item and payment")
	trd.start_service()
	_check(trd.current().kind == "water" and trd.sell(d, inv, offer) != "", "no duplicate sale")
	var quotes := {1: 20, 39: 20, 40: 24, 59: 24, 60: 30, 79: 30, 80: 40, 94: 40, 95: 52, 100: 52}
	for q in quotes:
		var id: String = inv.add("water", "bag", q, "workshop")
		_check(trd.quote(inv, id) == quotes[q], "water grade %d" % q)
		inv.remove(id)
	return true


func _vendor() -> bool:
	var d := Day.new()
	var trd := Trade.new()
	var inv = _stock()
	trd.generate(d, 8)
	_check(trd.vendor and trd.queue.size() == trd.buyers + 1 and trd.queue.size()==trd.total and trd.total in [3,4], "seller occupies one visitor slot")
	trd.open(d)
	trd.dismiss(d)
	trd.start_service()
	var guest := trd.current()
	_check(guest.seller and guest.offers.size() == 3, "seller has three batches")
	for offer in guest.offers:
		_check("vendor" in inv.info(offer.kind).sources and offer.kind not in ["meal", "water", "raw"],
			"stock respects allowed sources")
	_check(trd.sell(d, inv, inv.owned()[0].id) != "", "seller cannot buy")
	d.cash = 0
	var before := trd.dump()
	_check(trd.buy(d, inv, 0) != "" and trd.dump() == before and inv.weight() == 0, "no credit")
	d.cash = 60
	var empty: Dictionary = inv.dump()
	for i in 48:
		inv.add("screw", "bag", 20, "test")
	var full: Dictionary = inv.dump()
	_check(trd.buy(d, inv, 0) != "" and d.cash == 60 and inv.dump() == full and trd.dump() == before,
		"full pack never charged")
	inv.restore(empty)
	var spent := 0
	for batch in guest.offers:
		spent += int(batch.price)
		_check(trd.buy(d, inv, 0) == "" and d.cash == 60 - spent, "purchase one batch")
		trd.restore(_copy(trd.dump()))
		trd.generate(d, 4)
	_check(trd.current().offers.is_empty() and inv.list_at("bag").size() == 3, "no restock")
	_check(trd.buy(d, inv, 0) != "" and d.cash == 60 - spent, "empty stock cannot be billed")
	return true


func _workshop() -> bool:
	var d := Day.new()
	var inv := Inventory.new()
	for i in 2:
		inv.add("wood", "bag", 40, "tools")
		inv.add("screw", "bag", 40, "tools")
	var before := inv.dump()
	_check(Workshop.build(d, inv, "store") != "" and inv.dump() == before and d.hour == 7,
		"missing metal keeps wood, screws and time")
	d.hour = 11
	_check(Workshop.build(d, inv, "sign") == "" and d.hour == 12 and d.shop == "missed",
		"noon construction closes the unused shop window")
	var raw := inv.add("raw", "bag", 84, "tank")
	_check(Workshop.produce(d, inv, raw) != "" and inv.items.has(raw), "waterworks required")
	d.waterworks = true
	d.hour = 17
	for i in 45:
		inv.add("screw", "bag", 20, "test")
	_check(inv.occupied("bag").size() == 48, "pack initially full")
	_check(Workshop.produce(d, inv, raw) == "" and d.hour == 18, "production reuses input cells")
	_check(inv.count_kind("water") == 1 and inv.count_kind("raw") == 0, "exact yield")
	_check(Workshop.build(d, inv, "store") != "" and d.hour == 18, "no night construction")
	return true


func _route(route: String) -> bool:
	# Identical first morning and apartment haul. No relief, no seller, no second trip.
	const SEED := 2
	var d := Day.new()
	var trd := Trade.new()
	var inv = _stock()
	trd.generate(d, SEED)
	_check(not trd.vendor and trd.buyers in [3, 4], route + " day 1 draw")
	trd.open(d)
	trd.start_service()
	var water: String = inv.owned().filter(func(it): return it.kind == "water")[0].id
	_check(trd.quote(inv, water) == 8 and d.days_left(inv) == 2, route + " water preview")
	_check(trd.sell(d, inv, water) == "" and d.cash == 68 and d.days_left(inv) == 1,
		route + " special buyer pays 8")
	for i in trd.queue.size():
		trd.dismiss(d)
	d.wait_until(18)
	d.raid = "away"
	for loc in ["tools", "fridge", "tank", "locker", "closet"]:
		for item in inv.list_at(loc):
			_check(inv.move(item.id, "bag") == "", route + " retrieve " + item.kind)
	inv.finish_run(true)
	d.raid = "returned"
	d.hour = 22
	_check(d.settle(inv) == "" and d.day == 2 and d.pressure == 0, route + " first night")
	_check(inv.count_kind("water") == 0 and inv.count_kind("meal") == 3, route + " remaining stock")
	trd.generate(d, SEED)
	var initial := trd.dump()
	_check(not trd.vendor and trd.buyers in [3, 4], route + " day 2 draw")
	_check(Workshop.build(d, inv, route) == "" and d.hour == 8, route + " construction")
	_check(inv.count_kind("wood") == 0 and inv.count_kind("screw") == 0
		and inv.count_kind("metal") == int(route == "sign"), route + " exact material debit")
	for other in ["store", "sign", "waterworks"]:
		_check(Workshop.build(d, inv, other) != "" and d.hour == 8, route + " no second construction")
	trd.generate(d, SEED)
	_check(trd.dump() == initial, route + " no same-day sign bonus")
	if route == "waterworks":
		var raw: String = inv.owned().filter(func(it): return it.kind == "raw")[0].id
		_check(Workshop.produce(d, inv, raw) == "" and d.hour == 9, "separate production hour")
		var product: Dictionary = inv.owned().filter(func(it): return it.kind == "water")[0]
		_check(product.q == 65 and raw in product.origin, "quality and batch provenance")
		_check(Workshop.produce(d, inv, raw) != "" and d.hour == 9, "no duplicate production")
	d.restore(_copy(d.dump()))
	trd.restore(_copy(trd.dump()))
	_check(inv.restore(_copy(inv.dump())), route + " inventory reload")
	d.wait_until(22)
	_check(d.settle(inv) == "" and d.day == 3 and not d.made, route + " second night")
	trd.generate(d, SEED)
	var cells: int = inv.dimensions("store").x * inv.dimensions("store").y
	_check(cells == (96 if route == "store" else 0), route + " storage")
	_check(d.pressure == (0 if route == "waterworks" else 1), route + " pressure")
	_check(not trd.vendor and trd.buyers in ([4, 5] if route == "sign" else [3, 4]), route + " draw")
	_check(d.cash == 68 and d.rep == 50 and inv.count_kind("meal") == 2, route + " ending ledger")
	print("Seed %d / %s: day %d, slots %d, buyers %d, pressure %d, cash %d" % [
		SEED, route, d.day, cells, trd.buyers, d.pressure, d.cash])
	return true
