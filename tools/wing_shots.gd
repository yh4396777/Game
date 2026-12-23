extends "res://tests/trail_access.gd"
## 图形模式实拍。例：godot --path game --audio-driver Dummy --rendering-method gl_compatibility
## --resolution 1280x720 --script ../tools/wing_shots.gd -- D:/review/inside-new
## 使用独立 APPDATA。只在沙盒中摆放人物与门闩，不验证取得证据或开门的过程。
var _out:String
var _index_file:FileAccess
var _frames:=0

func _capture(id:String,x:int,level:int,view:String) -> void:
	place(id,x,level)
	settle(50)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var t=g.s.harbor.trail
	var path:=id+"-"+view+".jpg"
	var frame:=root.get_texture().get_image()
	var valid:bool=t.at==id and g.s.level==level and frame!=null and not frame.is_empty()
	if valid: valid=frame.save_jpg(_out.path_join(path),.95)==OK
	check(valid,path)
	if not valid: return
	var row:Dictionary=t.SEGMENTS[id]
	_index_file.store_csv_line([path,row.building,row.name,str(row.floor),str(level),str(x)])
	_frames+=1

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or args.size()!=1 or not args[0].is_absolute_path():
		push_error("请启用图形渲染，并在 -- 后指定新截图目录的绝对路径。")
		quit(2)
		return
	_out=args[0]
	if DirAccess.dir_exists_absolute(_out) or DirAccess.make_dir_recursive_absolute(_out)!=OK:
		push_error("需要可创建的新目录，保留原有截图。")
		quit(2)
		return
	_index_file=FileAccess.open(_out.path_join("shots.csv"),FileAccess.WRITE)
	if not _index_file:
		quit(2)
		return
	_index_file.store_csv_line(["file","building","room","floor","level","x"])
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(9)
	settle(380)
	var t=g.s.harbor.trail
	var rooms:=0
	var upper:=0
	var gates:=0
	for id in t.SEGMENTS:
		var row:Dictionary=t.SEGMENTS[id]
		if not row.has("wing"): continue
		if row.role=="secret":
			t.cases[row.wing]=t.Cases.CLOSED|3
			t.apparatus[row.wing]=t.Cases.SOLVED[row.wing]
		var profile:Dictionary=Sections.sections[id]
		await _capture(id,clampi(718,row.left,row.right),profile.base,"full")
		rooms+=1
		if profile.top>profile.base:
			await _capture(id,profile.stair,profile.top,"upper")
			upper+=1
		if row.role=="listen":
			await _capture(id,820,profile.base,"listening")
		for gate in t.gates(id).values():
			if not t.Routes.PAIRS.has(gate.latch): continue
			var x:=clampi(gate.x+(103 if gate.x<818 else -103),row.left,row.right)
			var level:=Sections.floor_at(id,gate)
			await _capture(id,x,level,"gate")
			t.opened[gate.latch]=true
			await _capture(id,x,level,"open")
			t.opened.erase(gate.latch)
			gates+=1
		t.cases.erase(row.wing)
		t.apparatus.erase(row.wing)
	check(rooms>0 and gates==2*t.Routes.PAIRS.size(),"借道两端均应入镜")
	_index_file.close()
	g.queue_free()
	await create_timer(.25).timeout
	print("Wing shots ",_frames," rooms=",rooms," upper=",upper," passage ends=",gates," failed=",failed)
	quit(1 if failed else 0)
