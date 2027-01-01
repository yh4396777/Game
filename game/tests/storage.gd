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
	for test in [_roundtrip,_manual,_recovery,_reject_versions,_current_format,_repair,_interrupted]:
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

func _encoded(data: Dictionary) -> String:
	var payload:=JSON.stringify(data,"",true,true)
	return JSON.stringify({"payload":payload,"digest":payload.sha256_text()})

func _reject_versions() -> bool:
	var game:=Session.new()
	game.new_game(2)
	var store:=Store.new(folder+"/foreign")
	var path:=store.prefix+"1.json"
	_check(store.save(game.dump()),"current format")
	var original:Dictionary=JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string(path)).payload)
	var variants:=[{"schema":1},{"schema":2},{"schema":999},{"content":4,"rules":1},{"content":5,"rules":2},
		{"content":6,"rules":2},{"content":7,"rules":3},{"schema":3},{"content":8},{"rules":4},{"design":"0.19.0"},
		{"schema":5},{"content":10},{"rules":6},{"design":"0.20.0"},
		{"schema":6},{"content":11},{"rules":7},{"design":"0.21.0"},
		{"schema":7},{"content":12},{"rules":8},{"design":"0.22.0"},
		{"schema":8},{"content":13},{"rules":9},
		{"schema":9},{"content":14},{"rules":10},
		{"schema":10},{"rules":11},
		{"schema":11},{"content":15},{"rules":12},
		{"schema":12},{"rules":13},{"schema":13},{"content":16},{"rules":14},
		{"schema":14},{"content":17},{"rules":15},{"schema":15},{"content":18},{"rules":16},
		{"content":19},{"content":20},{"rules":17},{"design":"0.23.0"},
		{"schema":16,"content":20,"rules":17,"design":"0.23.0"},
		{"schema":17,"content":21,"rules":18,"design":"0.24.0"},
		{"schema":17},{"content":22},{"rules":19},{"design":"0.24.1"},
		{"schema":17,"content":22,"rules":19,"design":"0.24.1"},
		{"schema":18},{"content":23},{"design":"0.25.0"},
		{"schema":18,"content":23,"rules":20,"design":"0.25.0"},
		{"schema":19,"content":24,"rules":20,"design":"0.26.0"},
		{"schema":20,"content":25,"rules":21,"design":"0.27.0"},
		{"schema":24,"content":29,"rules":26,"design":"0.31.0"},
		{"schema":25,"content":30,"rules":27,"design":"0.32.0"},
		{"schema":25},{"content":30},{"rules":27},{"design":"0.32.0"},
		{"rules":Store.RULES+1},{"content":Store.CONTENT+1},{"design":"0.18.0"}]
	for field in Store.FORMAT:
		variants.append({field:null})
	for patch in variants:
		var data:=original.duplicate(true)
		for field in patch:
			if patch[field]==null: data.erase(field)
			else: data[field]=patch[field]
		var raw:=_encoded(data)
		_raw(path,raw)
		_check(store.load_latest().is_empty() and store.incompatible and store.auto_blocked(),"reject "+str(patch))
		_check(not store.save(game.dump()) and FileAccess.get_file_as_string(path)==raw,"leave foreign file untouched")
		_raw(store._manual_path(1),raw)
		_check(store.manual_load(1).is_empty() and store.slot_info(1)==Store.WRONG_VERSION and not store.manual_save(1,game.dump()),"manual version gate")
	var bytes:=FileAccess.get_file_as_string(path)
	_check(not store.recover(game.run_id) and FileAccess.get_file_as_string(path)==bytes,"no implicit replacement")
	_check(store.recover("",true) and store.save(game.dump()),"explicit restart")
	var kept:=false
	for name in DirAccess.open("user://"+folder).get_files():
		if name.begins_with("foreign1.json.incompatible-"):
			kept=FileAccess.get_file_as_string("user://"+folder+"/"+name)==bytes
	_check(kept,"restart preserves incompatible bytes")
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
	_check(not store.load_latest().is_empty() and "蓝图" in store.warning and "wrong" not in store.warning and store.auto_blocked(),"说明蓝图问题，不显示程序名")
	_check("wrong" in store.diagnostics.get(broken,""),"保留损坏文件的蓝图编号供核查")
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

func _current_format() -> bool:
	var s:=Session.new()
	s.new_game(9)
	var store:=Store.new(folder+"/generation")
	var snap:=s.dump()
	_check(store.save(snap),"write current opening")
	var original:Dictionary=store.load_latest()
	for field in ["flow","body","market","industry","inventory","skills","facilities","power","run_id","records","coast","bench","stitch","neighbours"]:
		var bad:=original.duplicate(true)
		bad.erase(field)
		_check(not Session.new().restore(bad) and not store.save(bad) and store.sequence==1,"missing "+field)
	for design in ["design-v0.16.0","design-v0.17.0","design-v0.18.0","design-v0.19.0","design-v0.20.0","design-v0.21.0","future"]:
		var bad:=original.duplicate(true)
		bad.flow.design=design
		_check(not Session.new().restore(bad) and not store.save(bad),"reject "+design)
	var marked:=original.duplicate(true)
	marked.flow.legacy=true
	_check(not Session.new().restore(marked) and not store.save(marked),"no migrated progression flags")
	var closed:=original.duplicate(true)
	closed.world.note=true
	closed.market.flags.erase("lid")
	_check(not Session.new().restore(closed) and not store.save(closed),"picking up a tin never implies reading its lid")
	_check(store.load_latest()==original and s.restore(original),"still resumable")
	var before:=FileAccess.get_file_as_string(store.prefix+"1.json")
	var end:=store.prefix+".ending.pending"
	var record:={"run_id":s.run_id,"sequence":2,"day":1,"cash":0,"rank":0,"causes":["测试"]}
	_raw(end,JSON.stringify(record))
	_check(store.load_latest().is_empty() and store.incompatible and store.terminal.is_empty(),"incompatible ending blocks rollback")
	_check(not store.save(snap) and FileAccess.get_file_as_string(store.prefix+"1.json")==before,"no change to living file")
	return true
