extends SceneTree
const Prefs=preload("res://core/preferences.gd")
const Keys=preload("res://ui/keymap.gd")
var failures:=0
var n:=0
func verify(value:bool,desc:String)->void:
	n+=1
	if value: return
	failures+=1
	push_error(desc)

func _initialize()->void:
	var path:="user://check_view_%d.json"%Time.get_ticks_usec()
	var settings:=Prefs.new(path)
	verify(settings.read().is_empty(),"missing")
	var options:={"large":true,"quiet_motion":false,"volumes":[0,.2,.3,.4,.5,.6],"keymap":{str(KEY_M):KEY_X,"secret":42},"quiet":true,"cash":12931}
	var windows:={"snap":false,"inside/bag":[12,17,1.1,true,false],"delivery":[20,30,320,450],"shelf_name":"私人物资","sale":{"box":[3,4,5,6],"selection":["old-id"]}}
	verify(settings.store(options,windows),"write")
	options.quiet_motion=true
	verify(settings.store(options,windows),"overwrite")
	var encoded:=FileAccess.get_file_as_string(path)
	for key in ["secret","私人物资","cash","old-id","shelf_name"]:
		verify(not encoded.contains(key),"no progress "+key)
	var data:=Prefs.new(path).read()
	verify(data.options.quiet_motion and data.options.large and not data.options.has("quiet"),"across runs")
	verify(data.layout["inside/bag"][3] and not data.layout.snap and data.layout.sale.box.size()==4,"geometry")
	Keys.restore(data.options.keymap)
	verify(Keys.key(KEY_M)==KEY_X,"binding")
	Keys.restore({})
	verify(Prefs.select({"volumes":[1,1,NAN,1,1,1],"ink":1},{"fake/bin":[null,1,1,true,false]}).options.is_empty(),"bad values")
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string("{")
	file.close()
	verify(Prefs.new(path).read().is_empty(),"partial")
	DirAccess.remove_absolute(path)
	print("Preferences 019 · %d checks, %d failures"%[n,failures])
	quit(int(failures>0))
