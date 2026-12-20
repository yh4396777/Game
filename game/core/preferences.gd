extends RefCounted
## Personal preferences outlive a run. Only allow presentation data here.
const SWITCHES:=["markers","large","ink","instant","speaker","show_keys","captions","auto_zoom","quiet_motion"]
var path:String
var _last:=""

func _init(location:="user://interface.json") -> void:
	path=location

static func _numbers(list:Variant,count:int) -> bool:
	if not list is Array or list.size()<count: return false
	for n in count:
		if not (list[n] is int or list[n] is float) or not is_finite(list[n]) or absf(list[n])>32768.: return false
	return true

static func select(options:Dictionary,layout:Dictionary)->Dictionary:
	var view:={}
	for key in SWITCHES:
		if options.get(key) is bool: view[key]=options[key]
	if options.get("keymap") is Dictionary:
		var keys:={}
		for action in preload("res://ui/keymap.gd").ACTIONS:
			var code=options.keymap.get(str(action))
			if (code is int or code is float) and is_finite(code) and code>0 and code<=KEY_CODE_MASK and int(code)==code:
				keys[str(action)]=int(code)
		view.keymap=keys
	if options.get("volumes") is Array and options.volumes.size()==6 and _numbers(options.volumes,6) and options.volumes.all(func(v):return v>=0 and v<=1):
		view.volumes=options.volumes.duplicate()
	var windows:={}
	for key in layout:
		if not key is String: continue
		var d=layout[key]
		if key=="snap" and d is bool: windows.snap=d
		elif key=="sale" and d is Dictionary and _numbers(d.get("box"),4) and d.box.size()==4: windows.sale={"box":d.box.duplicate()}
		elif key=="delivery" and _numbers(d,4) and d.size()==4: windows[key]=d.duplicate()
		elif key=="delivery_bag" and _numbers(d,3) and d.size()==3: windows[key]=d.duplicate()
		elif "/" in key and _numbers(d,3) and d.size()==5 and d[3] is bool and d[4] is bool: windows[key]=d.duplicate()
	return {"options":view,"layout":windows}

func read()->Dictionary:
	if not FileAccess.file_exists(path): return {}
	var parser:=JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path))!=OK: return {}
	var parsed=parser.data
	if not parsed is Dictionary or not parsed.get("options") is Dictionary or not parsed.get("layout") is Dictionary: return {}
	var settings:=select(parsed.options,parsed.layout)
	_last=JSON.stringify(settings)
	return settings

func store(options:Dictionary,layout:Dictionary)->bool:
	var snapshot:=JSON.stringify(select(options,layout))
	if _last==snapshot: return true
	var temp:=path+".new"
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if not file: return false
	file.store_string(snapshot)
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if not ok or DirAccess.rename_absolute(temp,path)!=OK: return false
	_last=snapshot
	return true
