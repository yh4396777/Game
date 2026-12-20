extends SceneTree
## Run in a new, private user:// subdirectory. Never open a player's slots.
const Store = preload("res://core/save_store.gd")
const Session = preload("res://core/session.gd")
var passed := 0
var failed := 0
var folder := ""

func _initialize() -> void:
	folder = "qa_saves_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute("user://"+folder)!=OK:
		quit(1)
		return
	for test in [_roundtrip,_manual,_recovery,_upgrade,_generation,_repair,_interrupted]:
		if test.call()!=true: _check(false,"test did not finish")
	var dir := DirAccess.open("user://"+folder)
	for file in dir.get_files(): dir.remove(file)
	DirAccess.remove_absolute("user://"+folder)
	print("Save checks: %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))

func _check(ok: bool, title: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error(title)

func _raw(path: String, content: String) -> void:
	var out := FileAccess.open(path,FileAccess.WRITE)
	out.store_string(content)
	out.close()

func _roundtrip() -> bool:
	var store := Store.new(folder+"/round")
	var game := Session.new()
	game.start(9007199254740997)
	game.day.wait_until(18)
	game.harbor.shortcuts.ferry = true
	game.enter("ferry")
	game.run.exit_time = 1.5
	game.run.remaining = 157.8125
	var snap := game.dump()
	snap.settings = {"markers":false,"volumes":[0.1,0.2,0.3]}
	_check(store.save(snap),"write away")
	var copy := store.load_latest()
	_check(copy.world.seed==9007199254740997 and snap.world.seed is int,"exact long seed")
	var other := Session.new()
	_check(other.restore(copy) and other.run.exit_time==1.5 and other.run.remaining==157.8125,"resume")
	_check(other.harbor.area=="ferry" and other.run.patrols.size()==2,"route and guards")
	_check(store.load_latest()==copy,"repeat read")
	var newer := Store.new(folder+"/round")
	newer.load_latest()
	_check(newer.save(snap) and not store.save(snap),"stale writer")
	return true

func _manual() -> bool:
	var store := Store.new(folder+"/manual")
	var game := Session.new()
	game.start(2)
	for i in range(1,4):
		game.day.cash += 1
		_check(store.manual_save(i,game.dump()),"manual save")
		_check(store.manual_load(i).day.cash==60+i,"manual read")
	_check(store.save(game.dump()) and store.sequence==1,"separate autosave")
	for i in range(1,4):
		_check(store.manual_load(i).day.cash==60+i,"independent slots")
	_check(store.manual_save(1,game.dump()) and store.manual_load(1).day.cash==63,"manual overwrite")
	_raw(store._manual_path(1),"{")
	_check(store.manual_load(1).day.cash==61 and "备份" in store.slot_info(1),"manual backup")
	_check(not store.manual_save(1,game.dump()) and not store.manual_save(0,game.dump()),"preserve damage")
	_check(store.manual_load(4).is_empty() and store.load_latest().day.cash==63,"bounds")
	return true

func _recovery() -> bool:
	var store := Store.new(folder+"/fallback")
	var game := Session.new()
	game.start(2)
	_check(store.save(game.dump()),"first")
	game.day.cash = 68
	_check(store.save(game.dump()),"second")
	var path := store.prefix+"0.json"
	_raw(path,"truncated")
	_check(store.load_latest().day.cash==60 and store.sequence==1,"fallback")
	_check(not store.save(game.dump()) and FileAccess.get_file_as_string(path)=="truncated","protect debug copy")
	_check(store.manual_save(2,game.dump()),"rescue to manual")
	_raw(store.prefix+"1.json","{}")
	_check(store.load_latest().is_empty() and store.warning!="" and not store.save(game.dump()),"both damaged")
	return true

func _upgrade() -> bool:
	var store := Store.new(folder+"/old")
	var game := Session.new()
	game.start(2)
	var old := game.dump()
	for key in ["market","industry","harbor","skills"]: old.erase(key)
	for key in ["exposure","outside","scarce"]: old.day.erase(key)
	for key in ["scarce","paid","received"]: old.trade.erase(key)
	for guest in old.trade.queue:
		guest.erase("qty")
		guest.erase("min_q")
	for key in ["exit_level","exit_x","patrols","cleared"]: old.run.erase(key)
	var data := JSON.stringify({"state":old,"sequence":1,"schema":1})
	var path := store.prefix+"1.json"
	var raw := JSON.stringify({"payload":data,"digest":data.sha256_text()})
	_raw(path,raw)
	var a := store.load_latest()
	_check(not a.is_empty() and store.load_latest()==a and FileAccess.get_file_as_string(path)==raw,"v1 on copy")
	_check(game.restore(a) and game.day.cash==60 and game.inv.count_kind("water")==2,"no duplicated stock")
	_check(store.save(game.dump()) and store.save(game.dump()),"write v2")
	_check(FileAccess.get_file_as_string(path+".v1")==raw,"v1 preserved")
	data = JSON.stringify({"state":old,"sequence":4,"schema":999})
	_raw(store.prefix+"0.json",JSON.stringify({"payload":data,"digest":data.sha256_text()}))
	_check(store.load_latest().day.cash==60 and not store.save(game.dump()),"future format protected")
	return true

func _repair()->bool:
	var game:=Session.new()
	game.new_game(17)
	var store:=Store.new(folder+"/repair")
	_check(store.save(game.dump()) and store.save(game.dump()),"modern slots")
	var broken:=store.prefix+"0.json"
	var original:String=FileAccess.get_file_as_string(broken)
	var payload:Dictionary=JSON.parse_string(JSON.parse_string(original).payload)
	payload.state.facilities.known.wrong=true
	var data:=JSON.stringify(payload)
	var incorrect:=JSON.stringify({"payload":data,"digest":data.sha256_text()})
	_raw(broken,incorrect)
	_check(not store.load_latest().is_empty() and "wrong" in store.warning and store.auto_blocked(),"identify missing blueprint")
	_check(not store.recover("different") and FileAccess.get_file_as_string(broken)==incorrect,"wrong run cannot archive")
	_raw(broken,"{")
	_check(not store.recover(game.run_id),"do not repair a changed file")
	_check(not store.load_latest().is_empty() and store.recover(game.run_id),"explicit repair")
	_check(store.save(game.dump()) and not store.auto_blocked(),"continue after recovery")
	var saved:=false
	for path in DirAccess.open("user://"+folder).get_files():
		if path.begins_with("repair0.json.damaged-"): saved=FileAccess.get_file_as_string("user://"+folder+"/"+path)=="{"
	_check(saved,"preserve bad bytes")
	_raw(store.prefix+".ending.pending","{")
	_check(store.load_latest().is_empty() and not store.recover(game.run_id),"broken ending blocks resurrection")
	_check(store.recover("",true) and store.load_latest().is_empty(),"confirmed restart does not revive a prior run")
	var fresh:=Session.new()
	fresh.new_game(8)
	_check(store.save(fresh.dump()) and store.load_latest().run_id==fresh.run_id,"fresh after broken ending")
	return true

func _interrupted() -> bool:
	var game := Session.new()
	game.start(2)
	var store := Store.new(folder+"/write")
	_check(store.save(game.dump()),"initial write")
	var snap := game.dump()
	snap.inventory.items.P00001.kind = "missing-template"
	_check(not store.save(snap) and store.sequence==1 and store.warning!="","reject undefined content")
	snap = game.dump()
	snap.trade.queue[0].offers = [{}]
	_check(not store.save(snap) and store.load_latest().day.cash==60,"reject malformed queue")
	snap = game.dump()
	snap.inventory.items.P00002.order = "unknown"
	_check(not store.save(snap) and store.sequence==1,"reject orphaned reservation")
	snap.market.orders.unknown = {"id":"unknown","kind":"water","qty":1,"min_q":80,
		"due":3,"name":"陶叔","total":44,"deposit":8}
	_check(not store.save(snap) and store.sequence==1,"reject under-grade reservation")
	var before := store.prefix
	store.prefix = "user://"+folder+"/absent/foo"
	_check(not store.save(game.dump()) and store.sequence==1 and store.warning==Store.RETRY,"unwritable")
	store.prefix = before
	_check(store.save(game.dump()) and store.sequence==2 and store.warning.is_empty(),"retry")
	return true

# The 0.4 queue must survive exactly as drawn, even when new content is active.
func _generation() -> bool:
	var store:=Store.new(folder+"/generation")
	var s:=Session.new()
	s.start(2)
	s.trade.open(s.day)
	var old:=s.dump()
	old.world.seed=str(old.world.seed)
	for field in ["level","served","total","arrived","greeted","closing","cen_seen","worker_met","worker_due","reopening_end","holds"]:
		old.trade.erase(field)
	for g in old.trade.queue: g.erase("priority")
	var payload:=JSON.stringify({"state":old,"sequence":1,"schema":2,"rules":1,"content":4,"branch":"legacy","identity":"old"})
	var path:=store.prefix+"1.json"
	var envelope:=JSON.stringify({"payload":payload,"digest":payload.sha256_text()})
	_raw(path,envelope)
	var copy:=store.load_latest()
	_check(not copy.is_empty() and s.restore(copy),"content 4 migration")
	_check(s.trade.queue.size()==old.trade.queue.size() and s.trade.current().id==old.trade.queue[0].id,"legacy visit order")
	_check(store.save(s.dump()) and FileAccess.get_file_as_string(path)==envelope,"previous slot retained")
	_check(store.load_latest().trade.has("holds"),"upgraded content is readable")
	var prev:=Store.new(folder+"/pre_workshop")
	var state:=s.dump()
	state.erase("bench")
	state.erase("stitch")
	state.world.seed=str(state.world.seed)
	payload=JSON.stringify({"state":state,"sequence":1,"schema":2,"rules":2,"content":5,"branch":"shop","identity":"five"})
	_raw(prev.prefix+"1.json",JSON.stringify({"payload":payload,"digest":payload.sha256_text()}))
	var next:=Session.new()
	_check(next.restore(prev.load_latest()) and next.bench.rack.is_empty() and next.trade.current().id==s.trade.current().id,"content 5 before workbench")
	var six:=Store.new(folder+"/six")
	state=s.dump()
	for section in ["flow","facilities","records"]: state.erase(section)
	state.world.seed=str(state.world.seed)
	payload=JSON.stringify({"state":state,"sequence":1,"schema":2,"rules":2,"content":6,"branch":"shop","identity":"six"})
	_raw(six.prefix+"1.json",JSON.stringify({"payload":payload,"digest":payload.sha256_text()}))
	var adopted:=Session.new()
	_check(adopted.restore(six.load_latest()),"read content 6")
	adopted.flow.adopt(adopted)
	_check(adopted.flow.floor_open(adopted,3) and adopted.inv.limit()==s.inv.limit() and adopted.inv.items.size()==s.inv.items.size() and adopted.trade.current().id==s.trade.current().id,"legacy capacity, assets and visitors")
	_check(six.save(adopted.dump()) and not six.load_latest().is_empty(),"adopted save loads")
	_check(prev.save(next.dump()) and prev._read(prev.prefix+"0.json").get("content")==Store.CONTENT,"new device data protected by content version")
	return true
