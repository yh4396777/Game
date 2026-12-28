extends "res://tests/trail_access.gd"
## 隔离 APPDATA 后用 --path game --audio-driver Dummy --resolution 1280x720
## --script ../tools/night_camera_audit.gd -- D:/FogHarborReview/night-camera/audit
## 追加 upper 拍各层高处，near 拍默认跟随，edges 拍街角，effects 拍手电与交锋，或追加 probe 和要检查的地段编号。
## 对照表在复拍目录运行，追加 pairs、首次截图目录和手电调整前的截图目录。
const FACE=preload("res://fonts/HarborSC.ttf")
const TILE=Vector2i(400,225)
const CELL=Vector2i(404,257)
var dest:String
var mode:String
var rows:FileAccess
var board:SubViewport
var index:=0
var pages:=0
var m
var t

func _paper() -> void:
	board=SubViewport.new()
	board.size=CELL*4
	board.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(board)
	var back:=ColorRect.new()
	back.color=Color("141b22")
	back.size=board.size
	board.add_child(back)

func _finish_sheet() -> void:
	pages+=1
	board.render_target_update_mode=SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var file:=dest.path_join("%s-%02d.jpg"%[mode,pages])
	check(board.get_texture().get_image().save_jpg(file,.97)==OK,file)
	board.queue_free()
	if rows: rows.flush()
	print(file)

func _tile(image:Image,name:String) -> void:
	if index%16==0: _paper()
	var pos:=Vector2i(index%4,index%16/4)*CELL
	var label:=Label.new()
	label.text=name
	label.position=pos+Vector2i(6,1)
	label.add_theme_font_override("font",FACE)
	label.add_theme_font_size_override("font_size",17)
	label.add_theme_color_override("font_color",Color("efeddb"))
	board.add_child(label)
	var photo:=TextureRect.new()
	image.resize(TILE.x,TILE.y,Image.INTERPOLATE_LANCZOS)
	photo.texture=ImageTexture.create_from_image(image)
	photo.position=pos+Vector2i(2,30)
	board.add_child(photo)
	index+=1
	if index%16==0: await _finish_sheet()

func _position(id:String,x:int,level:int) -> void:
	place(id,x,level)
	m.bearings.age=m.bearings.DISPLAY
	m.follow=mode!="wide"
	m.update_view(.75,true)
	m.update_view(.55,true)

func _record(id:String,x:int,level:int,n:int,mark:="") -> void:
	if mode!="effects": _position(id,x,level)
	var row:Dictionary=t.SEGMENTS[id]
	var section:Dictionary=Sections.sections[id]
	var filename:="%03d-%s%s.jpg"%[n,id,mark]
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var file:=dest.path_join(mode).path_join(filename)
	check(id==t.at and level==g.s.level and not g.panel.visible and not g.opening.visible,filename)
	check(image.save_jpg(file,.98)==OK,filename)
	var zone:String=t.ZONES[row.zone].name
	var wing:String=row.get("building",zone)
	rows.store_csv_line(PackedStringArray([n,id,zone,wing,row.name,section.scene,section.base,
		section.top,x,level,m.stage.scale.x,g.s.run.patrols.size(),file]))
	await _tile(image,"%03d  %s · %s  %s"%[n,wing,row.name,id])

func _effects() -> void:
	var s=g.s
	if s.carried("flashlight").is_empty(): s.inv.add("flashlight","bag",55,"旧手电")
	for id in ["laundry","tower_gallery","sewer_sump","pump"]:
		var level:=Sections.base(id)
		_position(id,630,level)
		m.facing=1
		if not s.lit(): key(KEY_L)
		settle(21)
		check(s.lit(),id+" 手电开启")
		await _record(id,630,level,t.SEGMENTS.keys().find(id)+1,"-lit")
		key(KEY_L)
		settle(21)
		check(not s.lit(),id+" 手电关闭")
		await _record(id,630,level,t.SEGMENTS.keys().find(id)+1,"-dark")
	var n:int=t.SEGMENTS.keys().find("pump")+1
	for kind in ["fire_axe","slug_pistol"]:
		var uid:String=s.inv.add(kind,"bag",73,"旧货")
		check(uid!="" and s.inv.equip(uid)=="","穿戴 "+kind)
		if kind=="slug_pistol": s.inv.add("pellet","bag",69,"气枪弹")
		_position("pump",700,1)
		# 老泵房有非敌对居民。与 field_gear 共用敌哨初态，避免把居民当作目标。
		s.run.patrols=[{"x":835. if kind=="fire_axe" else 914.,"floor":1,"dir":-1,"state":"rest","delay":1.8,"gone":false}]
		s.run.grace=1.
		m.facing=1
		g._sync(true)
		settle(15)
		key(KEY_K)
		var elapsed:=0
		for ticks in ([5,6,10,7] if kind=="fire_axe" else [4,4,2,5]):
			settle(ticks)
			elapsed+=ticks
			check(s.run.encounter.cycle in ["chop","shot"],"交锋 "+kind)
			await _record("pump",700,1,n,"-"+kind+"-"+str(elapsed))
		settle(37)

func _pairs(before:String,lights:String) -> void:
	var shots:={
		"near/033-beacon":"雾角灯塔", "upper/030-court":"空中花园",
		"near/004-kite":"风筝架", "near/020-loom":"布市长廊",
		"near/003-pump":"老泵房", "near/043-villa_verdict":"藏画室",
		"wide/058-dorm_roof":"晾晒台", "effects/106-tower_gallery-lit":"聚光镜室 · 手电",
		"near/038-villa_entry":"温家别墅穿堂", "near/111-tower_entry":"守塔前厅",
		"near/095-salon_roof":"乐师包厢", "near/080-sewer_sump":"退潮池",
		"near/015-crane":"天车道", "near/011-drydock":"干船坞",
		"effects/003-pump-lit":"老泵房 · 手电", "effects/002-laundry-lit":"晾衣巷 · 手电",
	}
	for shot_id in shots:
		var first:=lights if shot_id.begins_with("effects/") else before
		for path in [first,dest]:
			var file:String=path.path_join(shot_id+".jpg")
			var image:=Image.load_from_file(file)
			if not image:
				push_error(file)
				quit(2)
				return
			await _tile(image,shots[shot_id]+("   修改前" if path==first else "   修改后"))
	quit(int(failed>0))

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()==0 or DisplayServer.get_name()=="headless":
		push_error("需要图形渲染和截图目录")
		quit(2)
		return
	dest=args[0]
	mode=args[1] if args.size()>1 else "wide"
	if mode=="pairs" and args.size()==4:
		await _pairs(args[2],args[3])
		return
	if mode not in ["wide","near","upper","probe","effects","edges"] or DirAccess.make_dir_recursive_absolute(dest.path_join(mode))!=OK:
		quit(2)
		return
	rows=FileAccess.open(dest.path_join(mode+".csv"),FileAccess.WRITE)
	if not rows:
		quit(2)
		return
	rows.store_line("number,id,zone,building,room,scene,base,top,x,level,zoom,patrols,file")
	seed(2)
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	start(8)
	m=g.world
	t=g.s.harbor.trail
	g.notice.hide()
	g.countdown=0.
	var n:=0
	if mode=="effects":
		await _effects()
		n=16
	for id in t.SEGMENTS:
		if mode=="effects": break
		n+=1
		var row:Dictionary=t.SEGMENTS[id]
		var profile:Dictionary=Sections.sections[id]
		if mode=="edges":
			if not row.has("wing"):
				for door in t.gates(id).values():
					if door.axis and Roads.between(id,door.dest)<0:
						await _record(id,door.x-door.axis*40,Sections.floor_at(id,door),n,"-"+str(door.dest))
			continue
		if mode=="upper" and profile.base==profile.top: continue
		if mode=="probe" and not args.has(id): continue
		if row.get("role","")=="secret":
			t.cases[row.wing]=t.Cases.CLOSED|3
			t.apparatus[row.wing]=t.Cases.SOLVED[row.wing]
		if mode=="probe":
			for x in [row.left+100,(row.left+row.right)/2,row.right-100]:
				await _record(id,x,profile.base,n,"-"+str(x))
			if profile.top!=profile.base:
				await _record(id,profile.stair,profile.top,n,"-high")
		else:
			var upper:=mode=="upper"
			var x:int=profile.stair if upper else clampi(757,row.left,row.right)
			await _record(id,x,profile.top if upper else profile.base,n)
		if row.has("wing"):
			t.cases.erase(row.wing)
			t.apparatus.erase(row.wing)
	if index%16: await _finish_sheet()
	rows.close()
	if mode in ["wide","near"]: check(index==t.SEGMENTS.size(),"覆盖所有夜探地段")
	g.queue_free()
	await process_frame
	print("Night camera audit ",mode," ",index," / ",n,", errors ",failed)
	quit(int(failed>0))
