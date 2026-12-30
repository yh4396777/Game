extends SceneTree
## Isolated transaction replay and full-panel input. Run with -- --shots to capture.
const Session=preload("res://core/session.gd")
const Save=preload("res://core/save_store.gd")
const D=preload("res://shop/device.gd")
const Audio=preload("res://world/bench_audio.gd")
const Main=preload("res://main.gd")
var passed:=0
var failed:=0
var game
var h
var store=Save.new("test-hands-"+str(Time.get_ticks_usec()))
var capture:=false

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,what:String) -> bool:
	if ok: passed+=1
	else:
		failed+=1
		push_error("手作台 · "+what)
	return ok

func fresh(day:=1):
	var s=Session.new()
	s.start(2)
	s.day.day=day
	s.level=2
	return s

func resume(s):
	if not check(store.save(s.dump()),"存档 "+store.warning): return s
	var t=Session.new()
	if not check(t.restore(store.load_latest()),"重载"): return s
	return t

func open(s,id:String) -> void:
	var b=s.bench
	check(b.detach(s,id,"board")!="","遮挡")
	check(b.turn(s,id,4.4)=="" and b.detach(s,id,"screw")=="" and b.detach(s,id,"cover")=="","开盖")
	check(b.detach(s,id,"board")!="","插头挡住主板")

func close(s,id:String) -> void:
	var d:Dictionary=s.bench.rack[id]
	for slot in ["cover","screw"]: check(s.bench.install(s,id,d.original[slot],slot)=="","装回 "+slot)
	check(s.bench.turn(s,id,-4.4)=="" and D.closed(d),"锁紧")

func brush(s,id:String) -> void:
	for i in 75: s.bench.clean(s,id,i)

func replay(day:int) -> void:
	var s=fresh(day)
	check(s.bench.accept(s)=="","接单")
	var id:String=s.bench.rack.keys()[0]
	var d:Dictionary=s.bench.rack[id]
	var pid:String=d.original.tone
	check(s.bench.strip(s,id)!="" and s.bench.pack(s,id)!="" and s.bench.sell(s,id)!="","寄存禁止处置")
	var first:=D.listen(d,1)
	var ordinary:=D.listen(d,0)
	brush(s,id)
	open(s,id)
	check(s.bench.detach(s,id,"tone")=="","独立取板")
	s=resume(s)
	d=s.bench.rack[id]
	check(d.tray.has(pid) and not d.parts.has("tone") and not s.bench.box.has(pid),"托盘唯一性")
	close(s,id)
	check(D.listen(d,0)==ordinary and D.listen(d,1).sound=="solo","少选件基础模式仍工作")
	check(s.bench.deliver(s,id)!="","有散件先核对")
	open(s,id)
	check(s.bench.install(s,id,pid,"tone")=="","复原")
	close(s,id)
	check(D.listen(d,1)==first and s.day.hour==8 and s.day.cash==60,"试验可逆")
	open(s,id)
	s.bench.detach(s,id,"tone")
	s.bench.transfer(s,id,pid,true)
	check(s.bench.buy(s,"tone")=="" and s.bench.buy(s,"tone")!="","稳定货源")
	var other:String=s.bench.box.keys().back()
	check(s.bench.install(s,id,other,"tone")=="","同系试装")
	close(s,id)
	s=resume(s)
	check(s.bench.part_deal(s,pid,false)=="" and s.bench.part_deal(s,pid,false)!="","售出唯一")
	if day==3:
		check(s.bench.deliver(s,id)!="" and s.day.cash==94,"当面核对题字")
		return
	check(s.bench.deliver(s,id)=="" and s.day.cash==(67 if day==2 else 106) and s.bench.deliver(s,id)!="","按原件实际成交价入账")
	s=resume(s)
	s.day.day=int(s.bench.jobs[id].check)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	s.bench.morning(s)
	s=resume(s)
	if day in [2,5]:
		check(s.bench.jobs[id].status=="settled","日常用途")
		return
	check(s.bench.jobs[id].status=="claim" and s.bench.outside[id].parts.tone.id==other,"演出后回访")
	var fork=Session.new()
	check(fork.restore(s.dump()) and fork.bench.resolve(fork,id,"pay")=="" and fork.day.cash==56 and fork.bench.resolve(fork,id,"pay")!="","赔付后毛差 −4 G")
	check(s.bench.part_deal(s,pid,true)=="" and s.day.cash==59,"付费向现持有人购回")
	check(s.bench.resolve(s,id,"rework")=="","返工")
	open(s,id)
	s.bench.detach(s,id,"tone")
	s.bench.transfer(s,id,other,true)
	s.bench.install(s,id,pid,"tone")
	close(s,id)
	check(s.bench.deliver(s,id)=="" and s.day.cash==59,"返工不二次收款")
	s=resume(s)
	check(s.bench.outside[id].parts.tone.id==pid and s.bench.jobs[id].status=="settled","原件复位")

func fans(day:int) -> void:
	var s=fresh(day)
	var b=s.bench
	b.buy(s,"fan_a")
	b.buy(s,"fan_b")
	var a:Dictionary=b.rack.values()[0]
	var c:Dictionary=b.rack.values()[1]
	check(D.state(a).quiet and not D.state(c).quiet,"同款不同马达")
	D.listen(a,1)
	b.display(s,a.id)
	if day==2:
		open(s,c.id)
		var wheel:String=c.original.swing
		b.detach(s,c.id,"swing")
		b.transfer(s,c.id,wheel,true)
		close(s,c.id)
		open(s,a.id)
		check(b.install(s,a.id,wheel,"swing")=="","摆头互换")
		close(s,a.id)
		check(D.state(a).swing and not D.state(c).swing,"单件只在一处")
	var id:String=a.id if day==2 else c.id
	check(b.sell(s,id)=="","按实物交货")
	s.day.wait_until(22)
	check(s.close_day()=="","夜结")
	s=resume(s)
	check(s.bench.jobs[id].status==("claim" if day==1 else "settled"),"三种约定 "+str(day))

func concert() -> void:
	var s=fresh()
	check(s.bench.accept(s)=="","接下演出前的清理")
	var id:String=s.bench.rack.keys()[0]
	brush(s,id)
	check(s.bench.deliver(s,id)=="" and s.bench.festival.day==5,"演出日期按营业日计算")
	for date in range(2,6):
		for kind in ["meal","water"]:
			if not s.inv.count_kind(kind): s.inv.add(kind,"bag",50,"试验库存")
		check(s.day.wait_until(22)=="" and s.close_day()=="" and s.day.day==date,"自然跨天 "+str(date))
		s=resume(s)
		check(s.trade.total==s.trade.queue.size(),"回访和备货没有增加名额")
		if date==5: break
		check(s.trade.open(s.day)=="","开门")
		while s.day.shop=="open":
			var g:Dictionary=s.trade.current()
			if not g.get("concert",false):
				if s.trade.dismiss(s.day)!="": break
				continue
			s.trade.start_service()
			var item:String=s.inv.add(g.kind,"bag",50,"试验库存")
			if date==3:
				check(s.sell(item)!="" and s.inv.items.has(item),"普通雨衣不顶替旧绣样")
				s.inv.items[item].sewn={"pocket":true,"seams":90,"crest":true,"holes":0,"at":[65,0]}
			else:
				check(s.sell(item)!="" and s.inv.items.has(item),"两瓶齐了才成交")
				s.inv.add(g.kind,"bag",50,"试验库存")
			if not check(s.sell(item)=="" and not s.inv.items.has(item),"交付演出备货 "+g.kind): return
		if date==3: check(s.bench.festival.coat!="","乐队取走雨衣")
		if date==4: check(s.bench.festival.drinks!="","酒吧取走饮品")
	check(s.bench.festival.track=="choir" and s.bench.jobs[id].status=="settled","原机演出留下合唱")
	check(s.market.partners.has_all(["engineer","tailor","bar"]),"演出后的三家买主")
	check(s.trade.queue.any(func(g):return g.id=="bar"),"老板回到柜台")

func music_box() -> void:
	var s=fresh()
	s.bench.buy(s,"box")
	var d:Dictionary=s.bench.rack.values()[0]
	var ref:String=s.inv.add("port_tone","bag",80,"地下音像室")
	check(D.listen(d,1).sound=="solo" and s.bench.receive(s,ref)=="","琴匣先听原曲")
	open(s,d.id)
	check(s.bench.install(s,d.id,ref,"tone")=="" and not s.inv.items.has(ref),"旧港同系选配板")
	close(s,d.id)
	s=resume(s)
	d=s.bench.rack[d.id]
	check(D.listen(d,1).sound=="choir" and s.bench.quote(s,d)==70,"琴匣复听全曲")
	check(s.bench.sell(s,d.id)=="" and s.bench.outside[d.id].parts.tone.id==ref,"琴匣带走实装板")

func radio() -> void:
	for n in 5:
		var s=fresh()
		for i in n: s.inv.issue()
		var id:String=s.inv.add("scrap_radio","bag",80,"旧磅房")
		check(s.bench.receive(s,id)=="","上工位")
		var d:Dictionary=s.bench.rack[id]
		var fault:=""
		for p in d.parts.values():
			if p.broken: fault=p.slot
		check(fault!="" and not D.state(d).runs,"可观测故障")
		open(s,id)
		if fault=="board": s.bench.detach(s,id,"plug")
		s.bench.detach(s,id,fault)
		var ref:String=d.original[fault]
		var kit:String=s.inv.add("kit","bag",80,"南堤")
		check(s.bench.mend(s,id,ref,kit)=="" and not s.inv.items.has(kit),"消耗修理包")
		s.bench.install(s,id,ref,fault)
		if fault=="board": s.bench.install(s,id,d.original.plug,"plug")
		close(s,id)
		d.freq=936
		check(D.listen(d,1).sound=="radio" and s.bench.display(s,id)=="" and s.market.flags.radio_craft,"柜台实播")
		s=resume(s)
		check(s.bench.playing==id and s.bench.pack(s,id)=="" and s.inv.items[id].kind=="receiver" and s.bench.playing=="","按原编号入库")
		s=resume(s)
		check(s.bench.receive(s,id)=="" and s.bench.rack[id].parts[fault].id==ref,"重复打开")
		var duplicate:Dictionary=s.dump()
		duplicate.bench.box[ref]=d.parts[fault]
		check(not Save.new()._valid(duplicate),"拒绝复制部件")
		check(s.bench.strip(s,id)=="" and not s.bench.rack.has(id) and s.bench.strip(s,id)!="","永久拆料一次")
	var legacy:Dictionary=fresh().dump()
	legacy.erase("bench")
	legacy.erase("stitch")
	check(not Save.new()._valid(legacy),"缺少手作记录时拒绝读档")
	var a:=Audio.render("choir")
	var c:=Audio.render("solo")
	check(a.data.slice(0,72000)==c.data.slice(0,72000) and a.data!=c.data,"实播波形同前半段，不同后半段")

func key(k:Key) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=k
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)

func mouse(pos:Vector2,action:="move") -> void:
	if action=="move":
		var motion:=InputEventMouseMotion.new()
		motion.position=pos
		root.push_input(motion,true)
	else:
		var ev:=InputEventMouseButton.new()
		ev.position=pos
		ev.global_position=pos
		ev.pressed=action=="down"
		ev.button_index=MOUSE_BUTTON_LEFT
		root.push_input(ev,true)

func click(pos:Vector2) -> void:
	mouse(pos,"down")
	mouse(pos,"up")

func shot(label:String) -> void:
	if not capture: return
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	var folder:=ProjectSettings.globalize_path("res://../build/hands").simplify_path()
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(label+".png"))

func surface() -> void:
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.panel.quiet_motion=true
	var s=game.s
	s.level=2
	s.feet=Vector2(656,465)
	game._sync(true)
	game.step(.3)
	game.interact("build")
	if not check(game.panel.page=="build","走到二楼工坊"): return
	game.command("desk/mail")
	check(_text_present("2 天后取件") and not _text_present("周五"),"未收件只显示客人希望的取件时间")
	await shot("01-mail")
	game.command("desk_do/accept")
	var id:String=s.bench.rack.keys()[0]
	check(_text_present("2 天后到期"),"寄修期限从今天算")
	await shot("02-rack")
	game.command("hands/"+id)
	if not check(game.panel.page=="hands","三维入口"): return
	h=game.panel.get_child(0)
	var d:Dictionary=h.d
	await shot("03-record")
	var from:Vector2=h._disc_pos(0.)
	var to:Vector2=h._disc_pos(1.)
	mouse(from,"down")
	mouse(to)
	mouse(to,"up")
	check(h.disc_out,"手动移出样片")
	await shot("03b-disc")
	mouse(to,"down")
	mouse(from)
	mouse(from,"up")
	check(not h.disc_out and h.stage.mode==1,"手动换片")
	key(KEY_SPACE)
	check(h.running and d.tests["1"]=="弦音后响起合唱","正常试听")
	await shot("04-playing")
	key(KEY_2)
	for row in [0,2,4]:
		mouse(h.stage.dust_point(row*20),"down")
		mouse(h.stage.dust_point(row*20+19))
		mouse(h.stage.dust_point(row*20+19),"up")
	check(D.state(d).clean,"连续扫灰")
	key(KEY_1)
	key(KEY_F)
	await shot("05-back")
	var dial:Vector2=h.stage.project("screw")
	check(h.stage.pick(dial)=="screw","点选螺钉")
	mouse(dial+Vector2(6,0),"down")
	for n in 21: mouse(dial+Vector2.from_angle(-.25*n)*36)
	mouse(dial+Vector2(110,0))
	mouse(dial+Vector2(110,0),"up")
	check(not d.parts.has("screw"),"鼠标旋松提起")
	var lid:Vector2=h.stage.project("cover")
	mouse(lid,"down")
	mouse(lid+Vector2(18,0))
	h._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(d.parts.has("cover") and h.drag=="","失焦取消提起")
	mouse(lid,"down")
	mouse(lid+Vector2(71,0))
	mouse(Vector2(1220,226),"up")
	if not check(not d.parts.has("cover"),"拖走背盖"): return
	await shot("06-tray")
	var lid_id:String=d.original.cover
	click(h.slots[lid_id].get_center())
	key(KEY_R)
	check(h.stage.held==lid_id and d.tray[lid_id].flip,"手中翻背盖")
	await shot("07-lid")
	key(KEY_R)
	key(KEY_ESCAPE)
	key(KEY_3)
	click(h.stage.project("board"))
	check(d.probed.has("board"),"触笔实测")
	key(KEY_1)
	var at:Vector2=h.stage.project("tone")
	mouse(at,"down")
	mouse(at+Vector2(60,0))
	mouse(Vector2(1240,204),"up")
	var pid:String=d.original.tone
	if not check(d.tray.has(pid),"鼠标分件"): return
	await shot("08-open")
	mouse(h.slots[pid].get_center(),"down")
	mouse(h.BOX.get_center(),"up")
	check(s.bench.box.has(pid),"零件盒")
	key(KEY_B)
	for slot in ["cover","screw"]:
		var center:Vector2=h.slots[d.original[slot]].get_center()
		mouse(center,"down")
		mouse(h.stage.project(slot))
		mouse(h.stage.project(slot),"up")
	for n in 6: key(KEY_E)
	check(D.closed(d),"手动合盖")
	key(KEY_SPACE)
	check(d.tests.get("1")=="一段弦音，随后是空白","手动试听差别")
	key(KEY_ESCAPE)
	check(game.panel.page=="desk","返回工位")
	game.command("desk_do/deliver:"+id)
	check(s.day.cash==72 and s.bench.outside.has(id) and s.day.hour==8,"一段连续操作只结一次")
	check(s.feet.x==656 and s.level==2,"原地恢复")
	game.command("desk_do/buy:radio")
	var rid:String=s.bench.rack.keys()[0]
	game.command("desk_do/buy:kit")
	game.command("hands/"+rid)
	h=game.panel.get_child(0)
	await shot("09-radio")
	key(KEY_F)
	key(KEY_TAB)
	for n in 6: key(KEY_Q)
	key(KEY_ENTER)
	key(KEY_TAB)
	key(KEY_ENTER)
	check(not h.d.parts.has("cover"),"键盘拆开")
	await shot("10-radio-open")
	var part:Dictionary
	for p in h.d.parts.values():
		if p.broken: part=p
	key(KEY_3)
	click(h.stage.project(part.slot))
	check(h.d.probed.get(part.slot)=="断续","找出故障")
	key(KEY_1)
	if part.slot=="board": take("plug")
	take(part.slot)
	key(KEY_4)
	click(h.slots[part.id].get_center())
	mouse(Vector2(1140,746),"down")
	for n in range(1,5): mouse(Vector2(1140+82*n,746))
	mouse(Vector2(1468,746),"up")
	check(not part.broken and s.inv.count_kind("kit")==0,"触点修复")
	key(KEY_1)
	fit(part.slot)
	if part.slot=="board": fit("plug")
	fit("cover")
	fit("screw")
	for n in 6: key(KEY_E)
	key(KEY_F)
	key(KEY_M)
	key(KEY_SPACE)
	for n in 24: key(KEY_BRACKETRIGHT)
	check(h.d.freq==936 and h.running and D.state(h.d).runs,"修复并复测调频")
	await shot("10b-radio-live")
	key(KEY_ESCAPE)
	game.command("desk_do/display:"+rid)
	check(s.bench.playing==rid,"选择播放这台")
	var ret=resume(s)
	check(ret.bench.rack[rid].mode==1 and ret.bench.playing==rid,"前台调频档与播音存档")
	game.command("hands/"+rid)
	h=game.panel.get_child(0)
	key(KEY_BRACKETRIGHT)
	check(s.bench.playing=="" and not h.d.tests.has("1"),"转动旋钮后停止陈列播放")
	key(KEY_BRACKETLEFT)
	key(KEY_SPACE)
	key(KEY_ESCAPE)
	game.command("desk_do/display:"+rid)
	game.command("desk_do/buy:fan_a")
	game.command("hands/"+str(s.bench.rack.keys().back()))
	key(KEY_M)
	key(KEY_SPACE)
	await shot("11-fan")
	game.command("bench_exit")
	game.command("desk_do/display:"+str(s.bench.rack.keys().back()))
	game.command("sew")
	check(game.panel.page=="sew","裁缝入口")
	key(KEY_ESCAPE)
	check(game.panel.page=="desk","裁缝返回")
	game.panel.clear()
	s.level=1
	s.feet=Vector2(564,615)
	game._sync(true)
	game.step(.4)
	check(game.audio._counter_radio,"店内有广播")
	check(game.world.closeup._bench_display.mounts.size()==2,"同机身进入柜台近景")
	await shot("12-shop")
	# A visiting regular can also leave a unit at the till during the conversation.
	var caller=game.s
	check(caller.restore(fresh().dump()),"新营业日测试环境")
	caller.level=1
	caller.feet=Vector2(564,615)
	var rng:=RandomNumberGenerator.new()
	rng.seed=34
	caller.trade.queue=[caller.trade._regular("bar",rng,false)]
	caller.trade.open(caller.day)
	caller.trade.start_service()
	game._sync(true)
	game.show_page("dialog")
	game.command("intake")
	check(caller.bench.rack.is_empty(),"听完来意才可接件")
	game.command("more")
	game.panel._responses_view()
	check(caller.bench.visiting(caller),"受理在场熟客")
	game.command("intake")
	game.command("intake")
	check(caller.bench.rack.size()==1 and caller.trade.serving and caller.day.cash==60,"先收实物，不重复签收或收款")
	caller=resume(caller)
	check(caller.bench.rack.size()==1 and not caller.bench.visiting(caller),"营业中存读后仍是同一单")

func take(slot:String) -> void:
	var at:Vector2=h.stage.project(slot)
	mouse(at,"down")
	mouse(at+Vector2(58,0))
	mouse(Vector2(1153,244),"up")
	check(not h.d.parts.has(slot),"拖到托盘 "+slot)

func fit(slot:String) -> void:
	var at:Vector2=h.slots[h.d.original[slot]].get_center()
	mouse(at,"down")
	mouse(h.stage.project(slot))
	mouse(h.stage.project(slot),"up")
	check(h.d.parts.has(slot),"压入 "+slot)

func _press_desk(cmd:String,keyboard:=false) -> void:
	for button in game.panel._choices:
		if button.get_meta("intent","")!=cmd or button.disabled or not button.is_visible_in_tree(): continue
		if keyboard:
			button.grab_focus()
			key(KEY_ENTER)
		else: click(button.get_global_rect().get_center())
		return
	check(false,"手作台缺少 "+cmd+"，所在页 "+game.panel.arg)

func _text_present(word:String) -> bool:
	return game.panel.find_children("*","Label",true,false).any(func(label): return word in label.text)

func modern_routes() -> bool:
	game.command("new")
	game.panel.clear()
	var s=game.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.market.flags.shop_rank=3
	s.day.day=8
	s.day.cash=500
	s.level=2
	s.feet=Vector2(656,465)
	game._sync(true)
	game.step(.3)
	check(preload("res://tests/shop_gesture.gd").stand(game,"handbench"),"在二楼手作台收机")
	preload("res://tests/shop_gesture.gd").tap(game,KEY_E)
	_press_desk("desk/stock")
	check(_text_present("放上工位") and _text_present("测试笔"),"旧收音机的去向和诊断")
	await shot("13-radio-buy")
	_press_desk("desk_do/buy:radio",true)
	if not check(s.bench.rack.size()==1 and s.day.cash==489,"旧货行付款，整机上工位"): return false
	var id:String=s.bench.rack.keys()[0]
	check(game.panel._choices.all(func(button):return button.get_meta("intent","")!="desk_do/display:"+id),"没调到港务台不让坏机播音")
	_press_desk("hands/"+id)
	if not check(game.panel.page=="hands","从实物开灯"): return false
	h=game.panel.get_child(0)
	key(KEY_4)
	check("修理包" in h.status and "18 G" in h.status,"未动焊前告知缺料与售价")
	await shot("14-no-kit")
	key(KEY_ESCAPE)
	_press_desk("desk/stock")
	_press_desk("desk/stock:1")
	_press_desk("desk/stock:1:kit")
	_press_desk("desk_do/buy:kit")
	check(s.inv.count_kind("kit")==1 and "修理包" in game.notice.text and "陈列柜" in game.notice.text,"买到修理包，知道放在哪")
	_press_desk("desk/stock:0:fan_a")
	_press_desk("desk_do/buy:fan_a",true)
	if not check(s.bench.rack.size()==2 and s.day.cash==455,"台扇上工位"): return false
	var fan:String=s.bench.rack.keys().back()
	check(_text_present("高档") and not _text_present("掌柜"),"自己试台扇，不出现未接的单")
	_press_desk("desk/rack:0:"+fan+":strip")
	check(_text_present("装不回去") and _text_present("线圈、螺丝") and _text_present("冷藏柜"),"核实不可逆、散料和用途")
	await shot("15-strip")
	_press_desk("desk/rack:0:"+fan,true)
	check(s.bench.rack.has(fan),"键盘返回，原件仍在")
	_press_desk("desk/rack:0:"+fan+":strip")
	_press_desk("desk_do/strip:"+fan)
	check(not s.bench.rack.has(fan) and "线圈、螺丝" in game.notice.text and "陈列柜" in game.notice.text,"拆料后实际落柜")
	await shot("16-received")
	_press_desk("desk/rack:0:"+id)
	_press_desk("desk_do/pack:"+id)
	check(s.inv.items.has(id) and s.bench.rack.is_empty() and "收音机" in game.notice.text,"收回坏收音机")
	var loaded=resume(s)
	check(loaded.inv.items.has(id) and not loaded.bench.rack.has(fan),"存档只保留未拆的机器")
	return true

func _run() -> void:
	capture=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	for i in [1,2,3]:
		replay(i)
		fans(i)
	replay(5)
	concert()
	music_box()
	radio()
	await surface()
	check(await modern_routes()==true,"新店旧货行流程")
	if game: game.queue_free()
	await process_frame
	await create_timer(.5).timeout
	for n in 2:
		var path:String=store.prefix+str(n)+".json"
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("Hands: %d passed, %d failed"%[passed,failed])
	quit(int(failed>0))
