extends RefCounted
## Files use a checksummed envelope. A file can be readable JSON with a valid
## checksum and still describe an impossible transaction or a broken grid.
const Session = preload("res://core/session.gd")
const SCHEMA := 2
const CONTENT := 8
const RULES := 4
const DESIGN := "0.19.0"
const RETRY := "进度尚未保存 · 重试"
var terminal := {}
var prefix: String
var sequence := 0
var warning := ""
var _blocked := ""
var _loaded := false
var _branch := ""
var _issue := ""
var _damaged:={}

func _init(slot := "harbor") -> void:
	prefix = "user://" + slot

func auto_blocked() -> bool:
	return not _blocked.is_empty()

func can_repair()->bool:
	return auto_blocked() and not _damaged.is_empty() and not _damaged.has(prefix+".ending") and not _damaged.has(prefix+".ending.pending")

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
	if not trial.restore(state):
		if trial.restore_issue!="": _issue=trial.restore_issue
		else: _diagnose(state)
		return false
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
		if field.water.get("home")!="" or not trial.inv.owned_address(field.water.get("loc")): return false
		issued[id] = true
	return true

func _diagnose(state:Dictionary)->void:
	var items:Dictionary=state.inventory.items
	var held=state.inventory.get("held","")
	if held!="" and (not items.has(held) or items[held].get("loc")!="bag"):
		_issue="手持物 %s 未在背包中"%str(held).left(16)
		return
	var orders=state.market.get("orders",{})
	if orders is Dictionary:
		for uid in items:
			var tags=items[uid].get("order_tags",[])
			if not tags is Array: continue
			for id in tags:
				if not orders.has(id):
					_issue="物品 %s 标记的订单「%s」不存在"%[uid.left(16),str(id).left(24)]
					return
	var workshop=state.get("facilities",{})
	if workshop is Dictionary and workshop.get("known") is Dictionary and workshop.get("units") is Dictionary:
		for code in workshop.known:
			if not preload("res://shop/facilities.gd").PLANS.has(code):
				_issue="无法识别蓝图「%s」"%str(code).left(24)
				return
		if workshop.get("tracked","")!="" and not workshop.known.has(workshop.tracked):
			_issue="缺少追踪中的蓝图「%s」"%str(workshop.tracked).left(24)
			return
		for uid in workshop.units:
			var unit=workshop.units[uid]
			if uid!="intake" and unit is Dictionary and not unit.has("purchase") and not workshop.known.has(unit.get("plan")):
				_issue="设施 %s 缺少蓝图「%s」"%[str(uid).left(16),str(unit.get("plan","")).left(24)]
				return
	var field=state.inventory.get("field")
	if not field is Dictionary or not field.get("originals") is Dictionary:
		_issue="缺少原件登记，无法确认归属"
		return
	var used:={}
	for item in items.values():
		var code:=preload("res://raid/field_stock.gd").original(str(item.get("kind","")))
		if code!="" and not field.originals.has(code):
			_issue="原件「%s」缺少登记"%code
			return
	for code in field.originals:
		var entry=field.originals[code]
		if entry is Dictionary and entry.get("id") is String:
			var item=state.inventory.items.get(entry.id)
			if not used.has(entry.id) and ((entry.get("state")=="world" and item is Dictionary and preload("res://raid/field_stock.gd").original(str(item.get("kind","")))==code) or (entry.get("state")!="world" and item==null)):
				used[entry.id]=true
				continue
		_issue="无法确认原件「%s」的归属"%str(code).left(24)
		return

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
	if data.get("design",DESIGN)!=DESIGN:
		_issue="设计版本不兼容"
		return {}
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
			previous = previous or (data.get("content")==7 and data.get("rules")==3)
			previous = previous or (_integer(data.get("content"),5,6) and data.get("rules")==2)
			if not previous and data.get("content")==CONTENT and not state.has_all(["flow","body","run_id","power","ending"]): return {}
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
	# 正式进度只接受当前规则创建的局。旧试玩槽在新局首次成功保存后自然轮换。
	if prefix=="user://harbor" and (data.get("content")!=CONTENT or data.get("rules")!=RULES):
		_issue="旧试玩进度"
		return {}
	if not _valid(state): return {}
	return data

func _caption(state: Dictionary) -> String:
	return "第 %d 日  %02d:00 · %d G" % [state.day.day,state.day.hour,state.day.cash]

# 先落盘不可逆的终局意图。中断发生在重命名之前时，启动仍优先读取它。
func _read_end(path:String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var parser:=JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path))!=OK: return {}
	var data=parser.data
	return data if data is Dictionary and _valid_end(data) else {}

func _valid_end(data:Dictionary) -> bool:
	if not data.has_all(["run_id","day","cash","rank","causes","sequence"]): return false
	if not data.run_id is String or data.run_id=="" or not data.causes is Array or data.causes.is_empty(): return false
	for cause in data.causes:
		if not cause is String or cause.is_empty(): return false
	return _integer(data.day,1) and _integer(data.sequence,1) and _integer(data.rank,0,7) and _integer(data.cash)

func _newer_ending(living_run:="") -> bool:
	for suffix in [".ending.pending",".ending"]:
		var path:String=prefix+suffix
		if not FileAccess.file_exists(path): continue
		var record:=_read_end(path)
		if record.is_empty() or record.sequence>sequence:
			warning="终局记录已变化，请重新载入"
			return true
		if living_run!="" and record.run_id==living_run:
			warning="该局已经终止"
			return true
	return false

func seal(result:Dictionary) -> bool:
	if not result.get("run_id") is String or result.run_id=="": return false
	if not _loaded: load_latest()
	if terminal.get("run_id","")==result.run_id: return true
	if _newer_ending(): return false
	# Another writer might have resumed a *different* run. Do not stamp its
	# sequence with this older scene's result.
	for index in 2:
		var other:=_read(prefix+str(index)+".json")
		if not other.is_empty() and other.sequence>sequence:
			warning="自动档已变化，请重新载入"
			return false
	var record:=result.duplicate(true)
	record.sequence=sequence+1
	if not _valid_end(record): return false
	var temp:=prefix+".ending.pending"
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(record))
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if not ok or _read_end(temp).is_empty(): return false
	sequence+=1
	terminal=record
	DirAccess.rename_absolute(temp,prefix+".ending")
	return true

func load_latest() -> Dictionary:
	# Compare both slots from scratch even on the same reader.
	sequence = 0
	_loaded = true
	warning = ""
	_blocked = ""
	_damaged.clear()
	var best := {}
	terminal={}
	var winning_end:=""
	for suffix in [".ending.pending",".ending"]:
		var path:String=prefix+suffix
		if not FileAccess.file_exists(path): continue
		var end:=_read_end(path)
		if end.is_empty():
			_damaged[path]=FileAccess.get_sha256(path)
			_blocked="终局记录不完整，已禁止回退"
			warning=_blocked
			return {}
		if end.sequence>sequence:
			terminal=end
			winning_end=path
			sequence=int(end.sequence)
	for index in 2:
		var path := prefix + str(index) + ".json"
		if not FileAccess.file_exists(path): continue
		var data := _read(path)
		if data.is_empty():
			if _issue=="旧试玩进度": continue
			_damaged[path]=FileAccess.get_sha256(path)
			_blocked = _issue+"，原档已保留"
		elif int(data.sequence)>sequence:
			best = data
			sequence = int(data.sequence)
	if not _blocked.is_empty():
		_blocked += " · 已停用自动保存"
		if not best.is_empty(): _blocked += " · 可用进度 " + _caption(best.state)
		warning = _blocked
	if not terminal.is_empty():
		if best.is_empty() or best.state.get("run_id","")==terminal.run_id:
			if winning_end==prefix+".ending.pending":
				DirAccess.rename_absolute(prefix+".ending.pending",prefix+".ending")
			return {}
		terminal={}
	if best.is_empty(): return {}
	_branch = best.get("branch","main")
	return best.state

# Only the explicit recovery button or a confirmed restart may move a damaged
# record. Never expose an autosave while an incomplete ending is quarantined.
func recover(run_id:String,restart:=false)->bool:
	if not auto_blocked() or _damaged.is_empty(): return false
	var probe=get_script().new()
	probe.prefix=prefix
	var live:Dictionary=probe.load_latest()
	if probe.sequence!=sequence or probe._damaged!=_damaged:
		warning="存档已变化，请重新启动"
		return false
	if not restart and (run_id=="" or live.get("run_id")!=run_id): return false
	var paths:Array=_damaged.keys()
	if restart and paths.any(func(path): return path.ends_with(".ending") or path.ends_with(".pending")):
		# Keep the incomplete ending in place until every living record is safe.
		paths=[prefix+"0.json",prefix+"1.json",prefix+".ending",prefix+".ending.pending"]
	var stamp:=".damaged-%d-%d"%[Time.get_unix_time_from_system(),Time.get_ticks_usec()]
	for path in paths:
		if not FileAccess.file_exists(path): continue
		if FileAccess.file_exists(path+stamp) or DirAccess.rename_absolute(path,path+stamp)!=OK:
			warning="未能保留旧档，请检查保存目录"
			return false
	load_latest()
	return not auto_blocked()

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
	if prefix=="user://harbor" or index not in [1,2,3]: return {}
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
	if prefix=="user://harbor" or index not in [1,2,3]: return false
	var path := _manual_path(index)
	var old := _read(path)
	if old.is_empty() and FileAccess.file_exists(path):
		warning = "该槽损坏或版本不兼容，请另存到其他槽位"
		return false
	var revision := int(old.get("sequence",0))+1
	return _publish(path,state,revision,true,old)

func save(state: Dictionary) -> bool:
	if not _loaded: load_latest()
	if not state.get("ending",{}) is Dictionary or not state.get("run_id","") is String: return false
	if not state.get("ending",{}).is_empty(): return seal(state.ending)
	if not terminal.is_empty() and terminal.run_id==state.get("run_id",""): return false
	if _newer_ending(state.get("run_id","")): return false
	if not _blocked.is_empty():
		warning = _blocked
		return false
	var revision := sequence+1
	var path := prefix+str(revision%2)+".json"
	var active:=prefix+str(sequence%2)+".json"
	var latest:=_read(active)
	if (not latest.is_empty() and latest.sequence>sequence) or (latest.is_empty() and FileAccess.file_exists(active) and _issue!="旧试玩进度"):
		_blocked="自动档已变化，请重新载入"
		warning=_blocked
		return false
	var previous := _read(path)
	if (previous.is_empty() and FileAccess.file_exists(path) and _issue!="旧试玩进度") or (not previous.is_empty() and int(previous.sequence)>=sequence):
		_blocked = "自动档已变化，请重新载入"
		warning = _blocked
		return false
	if not _publish(path,state,revision,false,previous): return false
	sequence = revision
	terminal={}
	return true

func _publish(path: String, state: Dictionary, revision: int, manual: bool, old: Dictionary) -> bool:
	warning = RETRY
	if not state.get("world") is Dictionary or not state.world.get("seed") is int: return false
	var snap := state.duplicate(true)
	snap.world.seed = str(state.world.seed)
	var header := {"state":snap,"schema":SCHEMA,"design":DESIGN,"content":CONTENT,"rules":RULES,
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
		if code==OK and _issue!="存档损坏或内容不完整": warning=_issue+"，未覆盖最近完整进度"
		DirAccess.remove_absolute(temp)
		return false
	# Archive the source, not its converted in-memory representation.
	var migrate:bool=not old.is_empty() and (old.schema!=SCHEMA or old.get("content")!=CONTENT or old.get("rules")!=RULES)
	if not old.is_empty() and (manual or migrate):
		var archive := path+(".bak" if manual else (".v1" if old.schema==1 else ".v2-c%d-r%d"%[old.content,old.rules]))
		if manual or not FileAccess.file_exists(archive):
			if DirAccess.copy_absolute(path,archive+".tmp")!=OK or DirAccess.rename_absolute(archive+".tmp",archive)!=OK:
				DirAccess.remove_absolute(temp)
				return false
	if DirAccess.rename_absolute(temp,path)!=OK:
		DirAccess.remove_absolute(temp)
		return false
	warning = _blocked
	return true
