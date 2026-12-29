extends "res://tests/trail_access.gd"
## --path game --fixed-fps 30 --script ../tools/night_search_reel.gd
## FOG_NIGHT_OUT 指向隔离的录制目录。用同一趟、同一批物资录下先收一件和撞门的后果。
var frames:=0
var out:=""
var threatened:=""
var hit:=false

func film(steps:int,axis:=0) -> void:
	for n in steps:
		if failed: return
		for sub in 2:
			g.step(1./60.,axis)
			if g.s.run.snatch_warning!="": threatened=g.s.run._snatch.id
			if g.s.run.last_hit: hit=true
		if DisplayServer.get_name()!="headless":
			await process_frame
		if out!="" and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			var image:=root.get_texture().get_image()
			check(image.save_jpg(out.path_join("night-%04d.jpg"%frames),.98)==OK,"保存实机画面")
		frames+=1

func arrive(id:String) -> void:
	g.world.request(id)
	for n in 260:
		if failed or g.world.goal=="": break
		await film(1)
	check(g.world.goal=="","到达 "+id)

func route() -> void:
	start(4)
	g.audio.volume(3,0.)
	g.notice.hide()
	var s=g.s
	var t=s.harbor.trail
	for n in 125:
		if failed or t.at=="laundry": break
		await film(1,1)
	check(t.at=="laundry","过街")
	await arrive(t.LAUNDRY_BOX)
	check(g.panel.page=="pack","翻找旧料自取盒")
	await film(57)
	key(KEY_F)
	check(s.inv.pending_loot().size()==1,"只收下第一件")
	await film(110)
	key(KEY_F)
	await film(19)
	key(KEY_ESCAPE)
	check(s.inv.pending_loot().size()>=2,"带货走到门前")
	await arrive("trail_pump")
	await film(45)
	key(KEY_2)
	await film(28)
	check(t.at=="pump","撞开钉板门")
	for n in 140:
		if failed or hit: break
		await film(1)
	check(threatened!="" and s.inv.items[threatened].loc=="ground_trail_box_pump","警告、接触、掉落")
	if failed: return
	await film(16)
	await arrive("trail_box_pump")
	check(g.panel.page=="pack","在储物柜旁认出散落物")
	key(KEY_PAGEDOWN)
	await film(18)
	key(KEY_F)
	check(s.inv.items[threatened].loc=="bag","捡回同一件物资")
	await film(12)
	key(KEY_ESCAPE)
	await film(22)

func run() -> void:
	out=OS.get_environment("FOG_NIGHT_OUT")
	if out!="" and DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(1)
		return
	seed(2)
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await route()
	print("Search reel ",frames," frames, ",failed," failures")
	g.queue_free()
	await process_frame
	quit(int(failed>0))
