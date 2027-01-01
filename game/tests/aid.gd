extends SceneTree
const Game=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Save=preload("res://core/save_store.gd")
const Routes=preload("res://ui/routes.gd")
var errors:=0
var g

func _initialize()->void:
	run.call_deferred()

func check(ok:bool, msg:String)->void:
	if not ok:
		errors+=1
		push_error(msg)

func action(cmd:String)->Button:
	for b in g.panel._choices:
		if b.get_meta("intent","")==cmd: return b
	return null

func key(code:Key)->void:
	for state in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=code
		ev.pressed=state
		root.push_input(ev,true)

func setup_night(s)->void:
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=3
	s.day.cash=100
	s.day.shop="closed"
	s.day.pressure=3
	s.flow.close(s)

func full_test()->void:
	var s=Session.new()
	s.new_game(101)
	setup_night(s)
	s.flow.ack(s)
	s.harbor.referral=true
	s.harbor.driver_found=true
	check("病人转船" in Routes._need(s,"ferry") and "老梁" in Routes._need(s,"depot"),"缺餐水也应先展示当地剧情")
	check("收音机" in Routes._need(s,"apartment") and "样品柜" in Routes._need(s,"office"),"地图按当地物资指引")
	s.harbor.registered=true
	s.harbor._ship(s)
	s.day.day=4
	check("补给船" in Routes._need(s,"depot"),"未领补给跨日保留")
	s.day.day=3
	# 只腾出横向两格，第一件放得下，第二件必须触发回滚。
	for loc in ["kitchen","bag","shelf"]:
		while s.inv.add("screw",loc,50,"旧货")!="": pass
	var kitchen:Array=s.inv.list_at("kitchen")
	for i in 2: s.inv.remove(kitchen[i].id)
	check(s.inv.room_for("meal","kitchen")=="","回滚前确实放得下口粮")
	var before:Dictionary=s.inv.dump()
	check(s.seek_aid()!="" and s.inv.dump()==before and s.can_seek_aid(),"空间不足不发半份，不扣夜探")
	var old=Session.new()
	old.start(101)
	old.day.wait_until(18)
	old.day.pressure=4
	check(old.seek_aid()=="" and old.day.hour==22 and old.day.raid=="returned","旧时钟求助")

func run()->void:
	full_test()
	var folder:="qa_aid_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute("user://"+folder)!=OK:
		quit(1)
		return
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for large in [false,true]:
		g.command("new")
		var s=g.s
		setup_night(s)
		check(not s.can_seek_aid() and s.seek_aid()!="","报告确认前不能求助")
		s.flow.ack(s)
		s.day.pressure=2
		check(not s.can_seek_aid() and s.seek_aid()!="","压力不足")
		s.day.pressure=4 if large else 3
		s.day.hour=21 if large else 18
		s.level=1
		s.feet=Vector2(305,615)
		s.harbor.shortcuts.apartment=true
		s.harbor.rewards.append({"kind":"custom","q":100,"day":2})
		g._sync(true)
		g.panel.large_type=large
		g.panel.quiet_motion=true
		g.show_page("night")
		await process_frame
		key(KEY_ESCAPE)
		check(s.can_seek_aid() and not g.panel.visible,"收起地图不消耗机会")
		g.show_page("night")
		await process_frame
		var aid:=action("aid")
		check(aid!=null and aid.text=="" and "放弃夜探" in aid.accessibility_name and "一餐一水" in aid.accessibility_name,"求助前告知代价")
		if aid==null: continue
		g.command("aid")
		check(s.day.raid=="fresh","门前直接命令不领取")
		aid.grab_focus()
		key(KEY_ENTER)
		check(s.can_seek_aid() and g.panel.card._supper and s.inv.count_kind("meal")==0,"先看小满的饭和水")
		key(KEY_ESCAPE)
		check(not g.panel.card._supper and s.can_seek_aid(),"放回不消耗")
		key(KEY_ENTER)
		if "--shots" in OS.get_cmdline_user_args():
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/aid"+("_large" if large else "")+".png")
		if large: key(KEY_ENTER)
		else:
			for state in [true,false]:
				var ev:=InputEventMouseButton.new()
				ev.button_index=MOUSE_BUTTON_LEFT
				ev.pressed=state
				ev.position=aid.get_global_transform()*(aid.size*.5)
				ev.global_position=ev.position
				root.push_input(ev,true)
		await process_frame
		check(s.day.hour==22 and s.day.raid=="returned" and not g.panel.visible,"领取即算回家")
		check(s.seek_aid()!="" and s.enter()!="","不可重复领取或再出发")
		check(s.inv.count_kind("meal")==1 and s.inv.count_kind("water")==1 and s.day.cash==100,"一餐一水，不扣现金")
		var store=Save.new(folder+("/large" if large else "/standard"))
		check(store.save(g._snapshot()),"求助后可存档")
		var restored=Session.new()
		if not restored.restore(store.load_latest()):
			check(false,"求助后可读档")
			continue
		check(restored.day.raid=="returned" and restored.day.hour==22 and restored.seek_aid()!="","读档保留机会消耗")
		check(restored.inv.count_kind("meal")==1 and restored.inv.count_kind("water")==1 and restored.market.flags.get("aid",false),"读档保留餐水及事件")
		check(restored.close_day()=="" and restored.day.day==4 and restored.day.raid=="fresh","次日重置夜探")
		check(restored.inv.count_kind("meal")==1 and restored.inv.count_kind("water")==1 and restored.body.thirst==1500,"睡眠不替玩家吃喝")
	var dir:=DirAccess.open("user://"+folder)
	for file in dir.get_files(): dir.remove(file)
	DirAccess.remove_absolute("user://"+folder)
	print("AID failures ",errors)
	quit(int(errors>0))
