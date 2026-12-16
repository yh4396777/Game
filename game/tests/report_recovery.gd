extends SceneTree
## 模拟暂时不可写的目录和重复写入两个故障。只读写本次测试独占的 user:// 子目录。
const Game=preload("res://main.gd")
const Save=preload("res://core/save_store.gd")
var g
var errors:=0
var folder:="qa_report_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,msg:String)->void:
	if not ok:
		push_error(msg)
		errors+=1

func button(cmd:String)->Button:
	for b in g.panel._choices:
		if b.get_meta("intent","")==cmd and not b.disabled: return b
	return null

func press(cmd:String)->void:
	var b:=button(cmd)
	if not b:
		check(false,"%s 找不到 %s"%[g.panel.page,cmd])
		return
	for state in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=state
		ev.position=b.get_global_transform()*(b.size*.5)
		ev.global_position=ev.position
		root.push_input(ev,true)

func escape()->void:
	for state in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=KEY_ESCAPE
		ev.pressed=state
		root.push_input(ev,true)

func report(stage:String)->void:
	check(g.panel.page=="report" and not g.s.flow.report.is_empty() and g.s.flow.acknowledged!=g.s.day.day,stage+" 必须留在未确认报告")
	check(not g.paused and not g._auto_failure and g.world.process_mode==Node.PROCESS_MODE_INHERIT,stage+" 恢复运行")

func shot(name:String)->void:
	if not "--shots" in OS.get_cmdline_user_args(): return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/report_"+name+".png")

func run()->void:
	var directory:="user://"+folder
	if DirAccess.dir_exists_absolute(directory):
		quit(1)
		return
	var slot:=folder+"/night"
	g=Game.new()
	g.sandbox=true
	g.saves=Save.new(slot)
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.quiet_motion=true
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=3
	s.day.shop="closed"
	s.day.cash=100
	s.market.day_start=100
	s.day.post(-9,"采购","材料")
	s.flow.close(s)
	check(s.flow.report.rows["商品采购"]==-9 and s.flow.report.net==-9,"现金变化与采购一致")
	g._sync(true)
	g.show_page("slots")
	report("日常操作不得绕过")
	g.sandbox=false
	g._background(true)
	g.checkpoint()
	g._background(false)
	check(g.paused and g._auto_failure and g.panel.page=="save_error","焦点切换时无法保存")
	await shot("error")
	press("retry")
	check(g.paused and g._auto_failure and g.panel.page=="save_error","失败后仍可重试")
	escape()
	report("失败后返回")
	g.checkpoint()
	press("slots")
	check(g.panel.page=="slots" and g.paused,"进入另存")
	press("slot_write/1")
	check(g.panel.page=="slot_write","另存确认")
	escape()
	check(g.panel.page=="slots","取消写入返回存档列表")
	escape()
	report("取消另存")
	g.checkpoint()
	press("slots")
	press("slot_write/1")
	press("write/1")
	check(g.panel.page=="slots" and g._auto_failure and g.paused,"写入失败可换槽")
	if DirAccess.make_dir_absolute(directory)!=OK:
		g.sandbox=true
		quit(1)
		return
	press("slot_write/2")
	press("write/2")
	report("另存成功")
	var manual:Dictionary=Save.new(slot).manual_load(2)
	check(manual.get("flow",{}).get("report",{}).get("date")==3,"手动档保留报告")
	g._save_failure("")
	press("retry")
	report("自动保存恢复")
	check(Save.new(slot).load_latest().get("flow",{}).get("report",{}).get("date")==3,"重试落盘")
	var other:=Save.new(slot)
	check(other.save(g._snapshot()),"第二个写入者先保存")
	g.checkpoint()
	check(g.panel.page=="save_error" and g.saves.auto_blocked() and button("retry")==null,"自动档更新不覆盖")
	press("slots")
	await shot("slots")
	press("slot_write/3")
	press("write/3")
	report("冲突时可另存")
	press("ack")
	check(not g.paused and not g.panel.visible and s.flow.acknowledged==3 and s.day.cash==91,"确认后能继续游戏")
	g._restore_slot(3)
	report("读档后")
	await shot("restored")
	press("ack")
	check(not g.panel.visible and g.s.flow.acknowledged==3 and g.s.day.cash==91,"读档后只确认一次")
	g._save_failure("")
	escape()
	check(g.paused and g.panel.page=="pause","原有无报告流程仍应停在暂停菜单")
	escape()
	check(not g.paused and not g.panel.visible,"退出暂停后恢复")
	g.sandbox=true
	var dir:=DirAccess.open(directory)
	for file in dir.get_files(): dir.remove(file)
	DirAccess.remove_absolute(directory)
	g.queue_free()
	await process_frame
	if DisplayServer.get_name()!="headless": await create_timer(.35).timeout
	print("REPORT RECOVERY failures ",errors)
	quit(int(errors>0))
