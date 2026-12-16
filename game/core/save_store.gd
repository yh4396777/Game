extends RefCounted
## Files use a checksummed envelope. A file can be readable JSON with a valid
## checksum and still describe an impossible transaction or a broken grid.
const Session = preload("res://core/session.gd")
const SCHEMA := 2
const CONTENT := 7
const RULES := 3
const RETRY := "进度尚未保存 · 重试"
var prefix: String
var sequence := 0
var warning := ""
var _blocked := ""
var _loaded := false
var _branch := ""
var _issue := ""

func _init(slot := "harbor") -> void:
	prefix = "user://" + slot

func auto_blocked() -> bool:
	return not _blocked.is_empty()

func _integer(value: Variant, low := 0, high := 9007199254740991) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=low and value<=high and int(value)==value

func _numeric(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value)

func _direction(value: Variant) -> bool:
	return _numeric(value) and absf(float(value))==1.0

func _typed(record: Dictionary, sample: Dictionary) -> bool:
	for key in sample:
		if not record.has(key): continue
		if key=="seed" and record[key] is int: continue
		if sample[key] is int:
			if not _integer(record[key],-9007199254740991): return false
		elif sample[key] is float:
			if not _numeric(record[key]): return false
		elif typeof(sample[key])!=typeof(record[key]):
			return false
	return true

func _valid(state: Dictionary) -> bool:
	for key in ["world","inventory","day","trade","run","market","industry","harbor"]:
		if not state.get(key) is Dictionary: return false
	var trial := Session.new()
	var sample: Dictionary = trial.dump()
	for key in sample:
		if sample[key] is Dictionary and state.has(key):
			if not state[key] is Dictionary or not _typed(state[key],sample[key]): return false
	if state.has("flow") and not state.flow.has_all(sample.flow.keys()): return false
	var d: Dictionary = state.day
	if not d.has_all(["day","hour","cash","pressure","rep","shop","raid","sign","waterworks","made","temperature","log"]): return false
	if d.day<1 or d.cash<0 or d.hour<7 or d.hour>22 or d.pressure<0 or d.pressure>5: return false
	if d.shop not in ["fresh","missed","open","closed"] or d.raid not in ["fresh","missed","away","returned"]: return false
	var tutorial:bool=state.get("flow",{}).get("stage","") in ["walk","setup","ready"]
	if not tutorial and d.raid=="away" and (d.shop=="open" or d.hour<18 or d.hour>=22): return false
	if not tutorial and d.raid=="returned" and d.hour!=22: return false
	for line in d.log:
		if not line is String: return false
	if not trial.day.valid_receipts(d.get("receipts",[]),trial.inv): return false
	if not state.inventory.get("items") is Dictionary: return false
	for item in state.inventory.items.values():
		if not item is Dictionary or not _integer(item.get("loops",5),0,5): return false
	var w: Dictionary = state.world
	if not w.has_all(["seed","floor","x","tao","note","relief"]): return false
	if w.floor<0 or w.floor>3 or w.x<0 or w.x>1600: return false
	if state.has("settings"):
		var prefs = state.settings
		if not prefs is Dictionary or not prefs.get("markers",true) is bool or not prefs.get("volumes",[]) is Array: return false
		for setting in ["large","ink","quiet","instant","speaker","quiet_motion","show_keys","captions","auto_zoom"]:
			if not prefs.get(setting,false) is bool: return false
		for level in prefs.get("volumes",[]):
			if not _numeric(level) or level<0 or level>1: return false
	var r: Dictionary = state.run
	if not r.has_all(["time","health","x","direction","grace","hold","escaped"]): return false
	if r.time<0 or r.time>480 or r.health<0 or r.health>3 or not _direction(r.direction) or r.hold<0: return false
	if d.raid=="away" and (r.hold>=2.0 or r.escaped or r.time<=0 or r.health<=0): return false
	for patrol in r.get("patrols",[]):
		if not patrol is Dictionary or not _numeric(patrol.get("x")) or not _direction(patrol.get("dir")): return false
		if not _integer(patrol.get("floor"),0,3) or not patrol.get("gone") is bool: return false
	if not trial.harbor.ROUTES.has(state.harbor.get("area","apartment")): return false
	for route in state.harbor.get("patrols",{}).values():
		if not route is Array: return false
		for actor in route:
			if not actor is Dictionary or not _numeric(actor.get("x")) or not _direction(actor.get("dir")): return false
	var t: Dictionary = state.trade
	if not t.has_all(["queue","serving","patience","buyers","vendor","draw_day","tao_due","tao_bought"]): return false
	if t.patience<0 or t.patience>60 or (t.serving and d.shop!="open"): return false
	if d.shop=="open" and (t.patience<=0 or t.queue.is_empty()): return false
	for guest in t.queue:
		if not guest is Dictionary or not guest.get("offers") is Array or not _integer(guest.get("budget")): return false
		if not guest.get("seller") is bool or not guest.get("story") is bool: return false
		if not _integer(guest.get("qty",1),1,3) or not _integer(guest.get("min_q",1),1,100): return false
		for key in ["id","kind","name","line","more"]:
			if not guest.get(key) is String: return false
		if not guest.seller and trial.inv.info(guest.kind).is_empty(): return false
		for offer in guest.offers:
			if not offer is Dictionary or not _integer(offer.get("price")) or not _integer(offer.get("q"),1,100): return false
			if not offer.get("kind") is String or trial.inv.info(offer.kind).is_empty(): return false
	if not trial.restore(state): return false
	if d.raid!="away" and not state.inventory.returns.is_empty(): return false
	for item in trial.inv.items.values():
		var order = item.get("order","")
		if order!="" and (not order is String or not trial.market.orders.has(order)): return false
	for order in trial.market.orders.values():
		if not _integer(order.min_q,1,100) or not order.name is String: return false
	var issued := {}
	for field in trial.industry.fields + [trial.industry.garden]:
		if field.is_empty() or field.water.is_empty(): continue
		var id = field.water.get("id")
		if not id is String or issued.has(id) or trial.inv.items.has(id): return false
		if not _integer(field.water.get("q"),1,100) or field.water.get("order","")!="": return false
		if field.water.get("home")!="" or field.water.get("loc") not in trial.inv.OWN: return false
		issued[id] = true
	return true

func _read(path: String) -> Dictionary:
	_issue = "存档损坏或内容不完整"
	if not FileAccess.file_exists(path): return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK: return {}
	var wrap = json.data
	if not wrap is Dictionary or not wrap.get("payload") is String: return {}
	var serialized: String = wrap.payload
	if serialized.sha256_text()!=wrap.get("digest") or json.parse(serialized)!=OK: return {}
	var data = json.data
	if not data is Dictionary or not data.get("state") is Dictionary or not _integer(data.get("sequence"),1): return {}
	var state: Dictionary = data.state
	if not state.get("world") is Dictionary: return {}
	# v1 had no regional history, industrial queues or contract book. Add their
	# empty initial state on the parsed copy only. Do not recreate stock.
	match data.get("schema"):
		1,1.0:
			state.merge({"industry":{},"market":{},"harbor":{}})
			if not _integer(state.world.get("seed"),-9007199254740991): return {}
			state.world.seed = int(state.world.seed)
		2,2.0:
			# Keep the serialized queue and stock. New rules only generate the next day.
			var previous: bool = data.get("content")==4 and data.get("rules")==1
			previous = previous or (_integer(data.get("content"),5,6) and data.get("rules")==2)
			if not previous and data.get("content")==CONTENT and not state.has("flow"): return {}
			if not previous and (data.get("content")!=CONTENT or data.get("rules")!=RULES):
				_issue = "需要内容版本 %s、生成规则 %s" % [data.get("content","?"),data.get("rules","?")]
				return {}
			if not data.get("branch") is String or not data.get("identity") is String: return {}
			var seed = state.world.get("seed")
			if not seed is String or not seed.is_valid_int() or str(int(seed))!=seed: return {}
			state.world.seed = int(seed)
		_:
			if _integer(data.get("schema"),1):
				_issue = "需要存档格式 v%d" % data.schema
			return {}
	if not _valid(state): return {}
	return data

func _caption(state: Dictionary) -> String:
	return "第 %d 日  %02d:00 · %d G" % [state.day.day,state.day.hour,state.day.cash]

func load_latest() -> Dictionary:
	# Compare both slots from scratch even on the same reader.
	sequence = 0
	_loaded = true
	warning = ""
	_blocked = ""
	var best := {}
	for index in 2:
		var path := prefix + str(index) + ".json"
		if not FileAccess.file_exists(path): continue
		var data := _read(path)
		if data.is_empty():
			_blocked = _issue+"，原档已保留"
		elif int(data.sequence)>sequence:
			best = data
			sequence = int(data.sequence)
	if not _blocked.is_empty():
		_blocked += " · 已停用自动保存"
		if not best.is_empty(): _blocked += " · 可用进度 " + _caption(best.state)
		warning = _blocked
	if best.is_empty(): return {}
	_branch = best.get("branch","main")
	return best.state

func _manual_path(index: int) -> String:
	return prefix + "_manual%d.json" % index

func slot_info(index: int) -> String:
	if index not in [1,2,3]: return "无效槽位"
	var path := _manual_path(index)
	var data := _read(path)
	if not data.is_empty(): return _caption(data.state)
	var backup := _read(path+".bak")
	if not backup.is_empty(): return "备份 · "+_caption(backup.state)
	return "损坏或版本不兼容" if FileAccess.file_exists(path) else "空档"

func manual_load(index: int) -> Dictionary:
	if index not in [1,2,3]: return {}
	if not _loaded: load_latest()
	var path := _manual_path(index)
	var data := _read(path)
	warning = _blocked
	if data.is_empty():
		data = _read(path+".bak")
		if data.is_empty():
			warning = "该槽没有可用存档"
			return {}
		warning = "手动档不可用，已读备份 · "+_caption(data.state)
	_branch = "manual-%d-%d" % [index,data.sequence]
	return data.state

func manual_save(index: int, state: Dictionary) -> bool:
	if index not in [1,2,3]: return false
	var path := _manual_path(index)
	var old := _read(path)
	if old.is_empty() and FileAccess.file_exists(path):
		warning = "该槽损坏或版本不兼容，请另存到其他槽位"
		return false
	var revision := int(old.get("sequence",0))+1
	return _publish(path,state,revision,true,old)

func save(state: Dictionary) -> bool:
	if not _loaded: load_latest()
	if not _blocked.is_empty():
		warning = _blocked
		return false
	var revision := sequence+1
	var path := prefix+str(revision%2)+".json"
	var previous := _read(path)
	if (previous.is_empty() and FileAccess.file_exists(path)) or (sequence>0 and int(previous.get("sequence",0))>=sequence):
		_blocked = "自动档已变化，请重新载入或另存到手动槽"
		warning = _blocked
		return false
	if not _publish(path,state,revision,false,previous): return false
	sequence = revision
	return true

func _publish(path: String, state: Dictionary, revision: int, manual: bool, old: Dictionary) -> bool:
	warning = RETRY
	if not state.get("world") is Dictionary or not state.world.get("seed") is int: return false
	var snap := state.duplicate(true)
	snap.world.seed = str(state.world.seed)
	var header := {"state":snap,"schema":SCHEMA,"content":CONTENT,"rules":RULES,
		"identity":(prefix+"/"+snap.world.seed).sha256_text(),"sequence":revision,
		"branch":"main" if _branch.is_empty() else _branch}
	var payload := JSON.stringify(header,"",true,true)
	var temp := path+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify({"payload":payload,"digest":payload.sha256_text()}))
	file.flush()
	var code := file.get_error()
	file.close()
	if code!=OK or int(_read(temp).get("sequence",0))!=revision:
		DirAccess.remove_absolute(temp)
		return false
	# Keep the first v1 original and the previous complete manual save. On
	# failure before publication the original slot is still the active file.
	if not old.is_empty() and (manual or old.schema==1):
		var archive := path+(".bak" if manual else ".v1")
		if manual or not FileAccess.file_exists(archive):
			if DirAccess.copy_absolute(path,archive+".tmp")!=OK or DirAccess.rename_absolute(archive+".tmp",archive)!=OK:
				DirAccess.remove_absolute(temp)
				return false
	if DirAccess.rename_absolute(temp,path)!=OK:
		DirAccess.remove_absolute(temp)
		return false
	warning = _blocked
	return true
