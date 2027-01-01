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
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if not capture: return
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	var folder:=OS.get_environment("FOG_HANDS_SHOTS")
	if folder=="": folder=ProjectSettings.globalize_path("res://../build/hands").simplify_path()
	DirAccess.make_dir_recursive_absolute(folder)
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"保存修理台图 "+label)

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
	check(d.parts.has("screw") and d.turn>=D.TURNS-.01,"旋松后还得把螺钉带到盘子上")
	mouse(h._nearest_head(dial),"down")
	mouse(Vector2(1161,242))
	mouse(Vector2(1161,242),"up")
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
	check(h.stage.held==lid_id and h.preview_flip and not d.tray[lid_id].flip,"手中翻背盖")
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
	check(_text_present("旋钮") and game.panel._choices.any(func(b):return b.text=="" and "放上工位" in b.accessibility_description),"旧收音机的去向和试音位置")
	await shot("13-radio-buy")
	_press_desk("desk_do/radio_test",true)
	if not check(game.panel.card.has_meta("radio_deal"),"整机拿到灯下"): return false
	var tag=game.panel.card.get_meta("radio_deal").tag
	key(KEY_ENTER)
	check(tag.writing and tag.value==11 and s.day.cash==500,"先看货主开价")
	key(KEY_ENTER)
	check(s.day.cash==500 and not s.bench.rack,"键盘移向钞票还没有付款")
	key(KEY_ENTER)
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
	check(game.panel.card.get_meta("desk_single","")==id,"只余收音机，灯下直接是原件")
	_press_desk("desk_do/pack:"+id)
	check(s.inv.items.has(id) and s.bench.rack.is_empty() and "收音机" in game.notice.text,"收回坏收音机")
	var loaded=resume(s)
	check(loaded.inv.items.has(id) and not loaded.bench.rack.has(fan),"存档只保留未拆的机器")
	return true

const BenchHardware=preload("res://ui/repair_hardware.gd")
const BenchType=preload("res://ui/theme.gd")
const BenchGesture=preload("res://tests/shop_gesture.gd")

func mb(pos:Vector2,button:MouseButton,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=pos
	e.global_position=pos
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)

func wheel(pos:Vector2,up:bool)->void:
	var btn:=MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	mb(pos,btn,true)
	mb(pos,btn,false)

func move_along(a:Vector2,z:Vector2,btn:=MOUSE_BUTTON_LEFT)->void:
	mb(a,btn,true)
	for i in range(1,9): mouse(a.lerp(z,i/8.))
	mb(z,btn,false)

func pad_button(button:JoyButton)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=button
	for down in [true,false]:
		e.pressed=down
		root.push_input(e,true)

func axis(axis_id:JoyAxis,rate:=1.)->void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis_id
	for v in [rate,rate,.0]:
		e.axis_value=v
		root.push_input(e,true)

func _lose()->void:
	game._background(true)
	game._background(false)

func _front_target(tag:String)->Vector2:
	var p:Vector2=h.fittings.projection.get(tag,Vector2.ZERO)
	check(p!=Vector2.ZERO and h._target(p)==tag,"手摸着眼前的部件 "+h.d.model+" / "+tag+" / "+h._target(p)+" / "+str(p))
	return p

func _no_clutter(label:String)->void:
	check(not game.panel.show_keys and not game.world.markers and not BenchType.hints,label+" 关闭交互标记和按键提示")
	check(h.find_children("*","Button",true,false).is_empty(),label+" 没有平行动词按钮")
	check(h._line()=="" and h.focus=="" and h.chosen=="" and not h.help,label+" 刚进门没替玩家挑零件")
	check(h.accessibility_name!="" and "Tab" in h.accessibility_description and "93.6" not in h.accessibility_description,label+" 读屏保留合法入口和眼前读数")
	var keep:Dictionary=h.d.duplicate(true)
	for point in [BenchHardware.tool_rect(1).get_center(),BenchHardware.tool_rect(2).get_center(),BenchHardware.tool_rect(3).get_center(),BenchHardware.LEAF.get_center(),BenchHardware.BOX.get_center(),h.stage.project("knob")]:
		mouse(point)
		check(h._line()=="" and h.d==keep,label+" 经过实物不抢答或触发")
		check(h.handle_cursor(point)!=Input.CURSOR_ARROW,label+" 指针知道哪里可碰")
	for n in range(1,4):
		mouse(BenchHardware.tool_rect(n).get_center())
		check(h.accessibility_description.ends_with(str(n+1)),label+" 朗读报的工具键和键盘一致")
		key(KEY_1+n)
		check(h.tool==n,label+" 正确拿到 "+h.TOOLS[n])
		key(KEY_1)
	var hidden:=Vector2(60,65)
	mouse(hidden)
	check(h._line()=="",label+" 移开无解释")
	for wrong in [Vector2(730,55),Vector2(926,55),Vector2(719,815),Vector2(931,815)]:
		click(wrong)
	check(not h.stage.exploded and not h.running and h.d==keep,label+" 旧按钮所在位置不留暗门")

func _fresh_bench()->void:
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
	check(BenchGesture.stand(game,"handbench"),"新店实际站在二楼台灯前")
	game.world.markers=false
	game._apply_access({"show_keys":false,"quiet_motion":true})
	BenchGesture.tap(game,KEY_E)
	check(game.panel.page=="desk","新店从手作台进入")

func _under_lamp(id:String)->bool:
	game.show_page("desk","rack:0:"+id)
	_press_desk("hands/"+id)
	if not check(game.panel.page=="hands","原件在灯下 "+id): return false
	h=game.panel.get_child(0)
	check(is_same(h.d,game.s.bench.rack[id]),"同一台机器 "+id)
	return true

func _turn_case()->void:
	var corner:=Vector2(318,491)
	move_along(corner,corner+Vector2(350,0),MOUSE_BUTTON_RIGHT)

func _back_plate()->bool:
	var d:Dictionary=h.d
	var cash:int=game.s.day.cash
	var home:=Vector2(1159,245)
	_turn_case()
	check(h.stage.face("screw") and not h.fittings.projection.has("band"),"右键转到背面后前面板藏住")
	var at:Vector2=h._nearest_head(h.stage.project("screw"))
	var opposite:Vector2=h.stage.eye.unproject_position(h.stage.model.pieces.screw.get_child(1).global_position)
	if not check(at.distance_to(opposite)>65 and h._target(at)=="screw" and h._target(opposite)=="screw","两端螺钉都能抓"): return false
	var center:Vector2=h.stage.project("cover")
	move_along(center,home)
	check(d.parts.has("screw") and d.parts.has("cover") and "螺钉" in h.status,"先拉盖会被锁紧螺钉挡住")
	await shot("19-blocked")
	mouse(opposite+Vector2(6,0),"down")
	for n in 10: mouse(opposite+Vector2.from_angle(-.23*n)*36)
	if check(h.preview_turn>1. and d.turn==0 and not d.work,"压到中途只改螺纹预览"):
		await shot("20-half-turn")
	_lose()
	mouse(home,"up")
	check(h.drag=="" and d.turn==0. and not d.work and d.parts.has("screw"),"失焦与迟到放手都不结算")
	mouse(at+Vector2(6,0),"down")
	for n in 23: mouse(at+Vector2.from_angle(-.24*n)*36)
	mouse(home)
	check(d.parts.has("screw") and d.tray.is_empty(),"手仍按着，没放到托盘")
	await shot("21-pair")
	mouse(home,"up")
	mouse(home,"up")
	if not check(d.tray.has(d.original.screw) and d.tray.size()==1 and d.work,"原装螺钉只收一次"): return false
	var cover:Dictionary=d.parts.cover
	var transform_at_start:Transform3D=h.stage.model.pieces.cover.transform
	mouse(center,"down")
	mouse(home)
	check(d.tray.size()==1 and d.parts.has("cover") and h.stage.model.pieces.cover.transform!=transform_at_start,"机盖跟手却未过账")
	await shot("22-in-hand")
	_lose()
	mouse(home,"up")
	check(d.tray.size()==1 and d.parts.has("cover") and h.stage.model.pieces.cover.transform.is_equal_approx(transform_at_start),"失焦后背盖在旧位置")
	mouse(center,"down")
	mouse(home)
	key(KEY_ESCAPE)
	mouse(home,"up")
	check(d.tray.size()==1 and h.stage.model.pieces.cover.transform.is_equal_approx(transform_at_start),"退出手势不弃件")
	move_along(center,Vector2(805,697))
	check(d.tray.size()==1 and d.parts.has("cover"),"落空后放回")
	mouse(center,"down")
	mouse(home)
	d.parts.cover=cover.duplicate(true)
	mouse(home,"up")
	check(d.parts.has("cover") and d.tray.size()==1,"换过实物，旧手势失效")
	d.parts.cover=cover
	move_along(center,home)
	if not check(d.tray.has(d.original.cover) and d.tray.size()==2 and is_same(d.tray[d.original.cover],cover),"松手才拆下原盖"): return false
	click(h.slots[cover.id].get_center())
	var rim:=BenchHardware.INSPECT+Vector2(124,0)
	wheel(BenchHardware.INSPECT,true)
	check(h.hand_scale>1.,"滚轮看放大的同一件")
	mouse(rim,"down")
	mouse(rim-Vector2(121,0))
	check(not cover.flip and absf(h.stage.inspect_angle)>.55,"抓边沿转过半圈前不改原件")
	await shot("23-rolling")
	_lose()
	mouse(BenchHardware.INSPECT,"up")
	check(h.stage.held=="" and not cover.flip and d.tray.has(cover.id),"检视失焦后回到原盘原面")
	click(h.slots[cover.id].get_center())
	var before:Vector3=h.stage.ghost.basis.z.normalized()
	move_along(rim,rim-Vector2(220,0))
	check(before.dot(h.stage.ghost.basis.z.normalized())<-.9,"手里的实物转到另一面")
	check(h.preview_flip and h.stage.held==cover.id,"抓着盖边直接翻转")
	check(not game.s.bench.dump().rack[d.id].tray[cover.id].flip,"手中翻看的方向不写进存档")
	await shot("24-label")
	key(KEY_ESCAPE)
	check(not cover.flip and game.s.day.cash==cash,"退出后托盘里的方向与钱都没变")
	return true

func _collect_sample()->bool:
	_fresh_bench()
	var s=game.s
	if not check(s.bench.buy(s,"radio")=="" and s.bench.buy(s,"kit")=="","备好一台原机和一包焊料"): return false
	var id:String=s.bench.rack.keys()[0]
	if not _under_lamp(id): return false
	_no_clutter("新店坏收音机")
	var d:Dictionary=h.d
	var startup:Dictionary=d.duplicate(true)
	for mode in ["normal","large","ink"]:
		game._apply_access({"quiet_motion":true,"show_keys":false,"large":mode!="normal","ink":mode=="ink"})
		h._update()
		await shot("17-desk-"+mode)
		click(BenchHardware.LEAF.get_center())
		check(h.stage.exploded,"手碰检修图散开展示 "+mode)
		await shot("17-open-"+mode)
		click(BenchHardware.LEAF.get_center())
		check(not h.stage.exploded and d==startup,"收图时不拆零件 "+mode)
		mb(BenchHardware.LEAF.get_center(),MOUSE_BUTTON_RIGHT,true)
		mb(BenchHardware.LEAF.get_center(),MOUSE_BUTTON_RIGHT,false)
		check(h.help,"主动要说明才展开 "+mode)
		await shot("17-help-"+mode)
		click(BenchHardware.LEAF.get_center())
		check(not h.help and d==startup,"合上提示不穿透 "+mode)
		key(KEY_F1)
		move_along(Vector2(452,240),Vector2(688,336),MOUSE_BUTTON_RIGHT)
		check(not h.help and d==startup,"收起提示时右键拖动不转机身 "+mode)
	game._apply_access({"quiet_motion":true,"show_keys":false})
	wheel(Vector2(237,342),false)
	move_along(Vector2(495,301),Vector2(559,362),MOUSE_BUTTON_MIDDLE)
	check(d.view[2]<startup.view[2] and d.view[3]>0 and d.view[4]>0,"滚轮与平移改变机位")
	var knob:=_front_target("knob")
	var band:=_front_target("band")
	click(band)
	check(h.stage.mode==1 and not h.running,"按前面的短键换档")
	click(knob)
	check(h.running,"按机身旋钮试机")
	await shot("18-tune")
	click(knob)
	check(not h.running and not d.work,"按同一颗钮停机，未拆机")
	key(KEY_HOME)
	if not await _back_plate(): return false
	return true

func _trace_joint(last_pad:int)->void:
	mouse(BenchHardware.pad(0),"down")
	for n in range(1,last_pad+1): mouse(BenchHardware.pad(n))

func _probe_joint()->bool:
	var s=game.s
	var d:Dictionary=h.d
	var broken:Dictionary
	for piece in d.parts.values():
		if piece.broken: broken=piece
	if not check(not broken.is_empty(),"拆开的是早先成交的同一台坏机"): return false
	var target:Vector2=h.stage.project(broken.slot)
	var probe:=BenchHardware.tool_rect(2).get_center()
	var iron:=BenchHardware.tool_rect(3).get_center()
	mouse(probe,"down")
	mouse(target)
	check(not broken.tested and not d.probed.has(broken.slot),"探笔只到半途不提前报结果")
	mouse(target,"up")
	if not check(broken.tested and d.probed.get(broken.slot)=="断续" and "断续" in h.accessibility_description,"笔尖抵到才得读数"): return false
	await shot("25-probe")
	click(probe)
	check(h.tool==0,"测试笔放回原位")
	if broken.slot=="board": take("plug")
	take(broken.slot)
	var place:Vector2=h.slots[broken.id].get_center()
	var kit:String=s.bench.repair_kit(s)
	var other:String=s.inv.add("kit","bag",89,"备用焊料")
	if not check(other!="" and kit!=other and kit!="","两包焊料有各自编号"): return false
	s.inv.items[other].cost=20
	move_along(iron,place)
	if not check(h._seated() and h.chosen==broken.id and h.selected_kit==kit,"烙铁落在刚刚测到的坏件"): return false
	var point:Vector2=h.stage.eye.unproject_position(h.stage.on_table[broken.id].global_position)
	check(point.distance_to(BenchHardware.JOINT)<.1 and h._loose_at(place)=="","坏件已到焊架，托盘空位不能再捡一次")
	check("一个修理包" in h._line() and "一个修理包" in h.accessibility_description,"动手前说清消耗")
	await shot("26-board")
	_trace_joint(2)
	check(h.seam==3 and broken.broken and not broken.has("repair") and "一个修理包" in h._line(),"焊到一半尚未扣料")
	await shot("27-joint")
	mouse(BenchHardware.pad(2),"up")
	check(h.seam==0 and broken.broken and s.inv.items.has(kit),"松开焊笔未完成还可重来")
	_trace_joint(4)
	_lose()
	mouse(BenchHardware.pad(4),"up")
	check(h.seam==0 and broken.broken and s.inv.items.has(kit) and h.selected_kit=="","最后一处没松手前失焦不交付")
	point=h.stage.eye.unproject_position(h.stage.on_table[broken.id].global_position)
	check(point.distance_to(place)<.1 and h._loose_at(place)==broken.id,"失焦时焊架上的原件回到原格")
	move_along(iron,place)
	_trace_joint(1)
	d.tray[broken.id]=broken.duplicate(true)
	mouse(BenchHardware.pad(4))
	mouse(BenchHardware.pad(4),"up")
	check(h.selected_kit=="" and d.tray[broken.id].broken and s.inv.items.has(kit) and s.inv.items.has(other),"同号替换零件也要重新核对")
	d.tray[broken.id]=broken
	_lose()
	move_along(iron,place)
	_trace_joint(1)
	var old_kit:Dictionary=s.inv.items[kit]
	s.inv.items[kit]=old_kit.duplicate(true)
	mouse(BenchHardware.pad(4))
	mouse(BenchHardware.pad(4),"up")
	check(h.selected_kit=="" and broken.broken and s.inv.items.has(kit) and s.inv.items.has(other),"相同编号的替换件不沿用旧报价")
	s.inv.items[kit]=old_kit
	_lose()
	move_along(iron,place)
	_trace_joint(1)
	s.inv.remove(kit)
	mouse(BenchHardware.pad(4))
	mouse(BenchHardware.pad(4),"up")
	check(h.selected_kit=="" and broken.broken and s.inv.items.has(other),"焊料临时撤回不静默用下一包")
	check(s.inv.reclaim(old_kit),"未消耗的包放回")
	_lose()
	move_along(iron,place)
	var exact:String=h.selected_kit
	var spare:=other if exact==kit else kit
	if not check(exact in [kit,other],"重新动手时另记本次所选原件"): return false
	_trace_joint(4)
	check(h.seam==5 and broken.broken and s.inv.items.has(exact),"最后触点松手前仍可停")
	await shot("28-before")
	mouse(BenchHardware.pad(4),"up")
	mouse(BenchHardware.pad(4),"up")
	if not check(not broken.broken and broken.get("repair","")==exact and not s.inv.items.has(exact) and s.inv.items.has(spare),"只焊好这件，只扣约定那一包"): return false
	await shot("29-soldered")
	click(iron)
	check(h.tool==0,"烙铁放下，手才拿件")
	fit(broken.slot)
	if broken.slot=="board": fit("plug")
	fit("cover")
	fit("screw")
	for i in 6: key(KEY_E)
	check(D.closed(d) and d.tray.is_empty(),"插回、盖上、旋紧")
	_turn_case()
	if not check(h.stage.face("knob"),"回到正面再试机"): return false
	if h.stage.mode==0: click(_front_target("band"))
	var dial:=_front_target("knob")
	click(dial)
	if not check(h.running and d.tests.get("1")=="沙沙的底噪","试机只听见当前频率 "+str([h.running,d.freq,h.stage.mode,d.tests,h.status])): return false
	mouse(dial+Vector2(45,0),"down")
	for i in range(1,9): mouse(dial+Vector2.from_angle(.1*i)*45)
	mouse(dial+Vector2.from_angle(.8)*45,"up")
	if not check(D.tuned(d) and d.freq==936,"转机身刻度轮复测"): return false
	var announcement:String=h.reading
	var counted:Array=s.bench.history.duplicate(true)
	wheel(dial,true)
	wheel(dial,false)
	check(h.reading==announcement and s.bench.history==counted and d.freq==936 and D.tuned(d),"同一频段来回拨动不堆叠播报")
	check(h._line()==s.bench.radio_line(s) and h.accessibility_description==announcement,"默认只留新闻，读屏同时保留信号情况")
	await shot("30-working")
	click(dial)
	click(BenchHardware.EXIT.get_center())
	check(game.panel.page=="desk" and d.parts[broken.slot].id==broken.id,"退出回到台灯前的原机")
	var loaded=resume(s)
	var recovered:Dictionary=loaded.bench.rack[d.id]
	check(recovered.parts[broken.slot].repair==exact and recovered.parts[broken.slot].id==broken.id,"同版续玩保存实际工料和归属")
	if not _under_lamp(d.id): return false
	check(h.d.freq==936 and h.d.tray.is_empty() and h.stage.held=="" and h.tool==0 and not h.running and h._line()=="","再次摆上桌，不替人自动试机")
	await shot("31-reopen")
	key(KEY_ESCAPE)
	return true

func _pad_test()->bool:
	var s=game.s
	if not check(s.bench.buy(s,"player")=="","带回海燕试机"): return false
	var id:String=s.bench.rack.keys().back()
	if not _under_lamp(id): return false
	_no_clutter("新店唱机")
	for yaw in [-.39,-.06,.18]:
		h.d.view[0]=yaw
		h.stage.pose()
		h._update()
		for keycap in ["record:0","record:1","power"]:
			var p:=_front_target(keycap)
			click(p)
			if keycap=="power":
				check(h.running,"压下机身红键试机")
				click(p)
			else: check(h.stage.mode==int(keycap.get_slice(":",1)),"实际琴键切换样张")
	key(KEY_HOME)
	var old:int=h.stage.mode
	var from:Vector2=h._disc_pos(0.)
	var to:Vector2=h._disc_pos(1.)
	move_along(from,to)
	check(h.disc_out and h.stage.mode!=old,"唱片跟着手抽出来")
	_lose()
	check(not h.disc_out and h.stage.mode==old and h.d.mode==old,"切出去不换样片")
	pad_button(JOY_BUTTON_BACK)
	check(h.help and "肩键" in h.accessibility_description,"按住手柄能查自己的操作")
	await shot("32-pad")
	pad_button(JOY_BUTTON_B)
	pad_button(JOY_BUTTON_START)
	check(h.running,"手柄试机")
	pad_button(JOY_BUTTON_START)
	pad_button(JOY_BUTTON_Y)
	pad_button(JOY_BUTTON_LEFT_SHOULDER)
	check(h.focus=="screw" and "螺钉" in h.accessibility_description,"手柄翻到背面并确认当前零件")
	axis(JOY_AXIS_TRIGGER_LEFT)
	check(is_equal_approx(h.d.turn,.9),"扳机持续压住不重复结算")
	for n in 5: axis(JOY_AXIS_TRIGGER_LEFT)
	pad_button(JOY_BUTTON_A)
	pad_button(JOY_BUTTON_LEFT_SHOULDER)
	pad_button(JOY_BUTTON_A)
	if not check(h.d.tray.size()==2 and not h.d.parts.has("cover"),"手柄开盖"): return false
	pad_button(JOY_BUTTON_RIGHT_SHOULDER)
	pad_button(JOY_BUTTON_RIGHT_SHOULDER)
	pad_button(JOY_BUTTON_A)
	if not check(h.stage.held==h.d.original.cover,"手柄托盘拿回同一件"): return false
	pad_button(JOY_BUTTON_Y)
	pad_button(JOY_BUTTON_A)
	check(h.stage.held==h.d.original.cover and "拿反" in h.status,"背面不会误装")
	pad_button(JOY_BUTTON_Y)
	pad_button(JOY_BUTTON_A)
	pad_button(JOY_BUTTON_RIGHT_SHOULDER)
	pad_button(JOY_BUTTON_A)
	pad_button(JOY_BUTTON_A)
	for n in 6: axis(JOY_AXIS_TRIGGER_RIGHT)
	check(D.closed(h.d) and h.d.tray.is_empty(),"手柄合盖")
	pad_button(JOY_BUTTON_B)
	check(game.panel.page=="desk","手柄收工")
	return true

func _move_part_to_tray(slot:String)->bool:
	var d:Dictionary=h.d
	var piece:Dictionary=d.parts[slot]
	var point:Vector2=h.stage.project(slot)
	if slot=="knob": point=h.fittings.projection.knob
	if not check(h._target(point)==slot,"%s 的 %s 挡在眼前，得到 %s"%[d.model,slot,h._target(point)]): return false
	move_along(point,BenchHardware.seat(h.slots.size()).get_center())
	return check(not d.parts.has(slot) and is_same(d.tray.get(piece.id),piece),"原件拆到眼前的盘里 "+d.model+" "+slot)

func _exercise_fan_and_box()->bool:
	var d:Dictionary=h.d
	var parts:Dictionary=d.parts.duplicate()
	key(KEY_HOME)
	var front:Array=["grill","blade"] if d.model=="fan" else []
	front.append("knob")
	for slot in front:
		if not _move_part_to_tray(slot): return false
	if d.model=="fan": await shot("35b-guard")
	front.reverse()
	for slot in front: fit(slot)
	key(KEY_F)
	var pair:Array=h.stage.model.screw_heads()
	var head:Vector2=h.stage.eye.unproject_position(pair[1].global_position)
	if not check(h._target(head)=="screw" and h._nearest_head(head).distance_to(head)<.01,d.model+" 第二颗螺钉也能碰到"): return false
	mouse(head+Vector2(6,0),"down")
	for n in 21: mouse(head+Vector2.from_angle(-.264*n)*35)
	var place:=BenchHardware.seat(0).get_center()
	mouse(place)
	mouse(place,"up")
	if not check(not d.parts.has("screw") and d.tray.has(parts.screw.id),d.model+" 从另一端拆下整对螺钉"): return false
	var copy:Node3D=h.stage.on_table[parts.screw.id].get_child(0)
	for head_copy in h.stage.model.screw_heads(copy):
		var center:Vector2=h.stage.eye.unproject_position(head_copy.global_position)
		check(BenchHardware.seat(0).has_point(center),d.model+" 两颗螺钉都在盘子里")
	var back:=["cover","plug","board","swing"] if d.model=="fan" else ["cover","plug","board","speaker","tone"]
	for slot in back:
		if not parts.has(slot): continue
		if not _move_part_to_tray(slot): return false
		if slot=="cover": await shot("35c-"+d.model+"-back")
	back.reverse()
	for slot in back:
		if parts.has(slot): fit(slot)
	var seat:Rect2=h.slots[parts.screw.id]
	move_along(seat.get_center(),head)
	if not check(d.parts.has("screw"),"装回右手碰到的那颗 "+d.model): return false
	head=h.stage.eye.unproject_position(h.stage.model.screw_heads()[1].global_position)
	mouse(head+Vector2(6,0),"down")
	for n in 21: mouse(head+Vector2.from_angle(.255*n)*38)
	mouse(head+Vector2.from_angle(5.1)*38,"up")
	for slot in parts: check(is_same(parts[slot],d.parts.get(slot)),d.model+" 依原编号回机身 "+slot)
	return check(D.closed(d) and d.tray.is_empty(),d.model+" 从同一处拧紧原机")

func _angles_and_switches()->bool:
	var s=game.s
	for kind in ["fan_b","box"]:
		if not check(s.bench.buy(s,kind)=="","台灯下留出工位 "+kind): return false
	for id in s.bench.rack:
		if not _under_lamp(id): return false
		var d:Dictionary=h.d
		var old:Array=d.view.duplicate()
		var tray:Dictionary=d.tray.duplicate(true)
		for yaw in [-.39,-.17,.0,.24,.45]:
			for factor in [.86,1.,1.075]:
				var pitch:=.43 if d.model=="record" else .18
				d.view=[yaw,pitch,factor,-17.,10.]
				h.stage.pose()
				h._update()
				var p:=_front_target("knob")
				if p.x>=1062. or p.y>=890.: continue
				mouse(p,"down")
				mouse(p,"up")
				if not check(h.running,"机身旋钮随冒头位置移动 "+str([d.model,yaw,factor,p])): return false
				click(p)
				check(not h.running and d.tray==tray,"原位停机不拆件")
				for tag in h.stage.model.caps:
					var cap:MeshInstance3D=h.stage.model.caps[tag]
					var hit:=_front_target(tag)
					var z:=cap.position.z
					mouse(hit,"down")
					check(cap.position.z<z,"手压下去，部件退进面板 "+tag)
					mouse(hit,"up")
					if tag=="power": click(_front_target(tag))
				check(d.tray==tray,"转着看机身不带走零件")
		if d.model=="radio":
			# 放大的机身越过右侧空白处仍是可碰的原件。被实盘或工具盖住的部分不能穿透。
			d.view=[0.,.12,1.26,288.,-32.]
			h.stage.pose()
			h._update()
			var hit:=_front_target("band")
			check(hit.x>1062. and hit.y<680. and not h.fittings.tray_covers(hit),"机身横移后调频键越过托盘下方空位")
			var previous:int=h.stage.mode
			click(hit)
			check(h.stage.mode!=previous,"直接按右侧实际机身上的键")
			await shot("32b-zoom-right")
			d.view[4]=maxf(-285.,d.view[4]-(hit.y-275.))
			h.stage.pose()
			h._update()
			var hidden:Vector2=h.fittings.projection.band
			check(h.fittings.tray_covers(hidden) and h._target(hidden)!="band","托盘遮住后不穿透")
		d.view=old
		key(KEY_HOME)
		if d.model in ["box","fan"]:
			var pivot:=_front_target("knob")
			wheel(pivot,true)
			check(d.mode==1 and h.stage.mode==1,"直接拨档 "+d.model)
			click(pivot)
			check(h.running and d.tests.has("1"),"试机 "+d.model)
			check(not game.panel.captions and h._line()=="" and h.accessibility_description==h.reading,"关字幕时不把手边听到的声音再写一遍")
			await shot("33-"+d.model)
			game.panel.captions=true
			h._update()
			check(h._line()==h.reading and h.reading!="","开启字幕能读试机声音")
			await shot("33-caption-"+d.model)
			game.panel.captions=false
			h._update()
			click(pivot)
		if d.model=="box":
			var brush:=BenchHardware.tool_rect(1).get_center()
			var plaque:Vector2=h.stage.dust_point(0)
			mouse(brush,"down")
			mouse(plaque)
			mouse(h.stage.dust_point(10))
			if check(d.clean.size()>0 and not D.state(d).clean,"刷毛扫过露出半边铭牌"):
				await shot("34-brushing")
			mouse(h.stage.dust_point(19))
			mouse(h.stage.dust_point(19),"up")
			for row in [2,4]:
				move_along(h.stage.dust_point(20*row),h.stage.dust_point(20*row+19))
			check(D.state(d).clean,"拖过以后露出铭牌")
			var cleaned:PackedByteArray=h.stage.grime.get_data()
			h.stage.rebuild()
			check(cleaned==h.stage.grime.get_data(),"切回同一台保留已擦过的地方")
			click(brush)
			await shot("35-clean")
		if d.model in ["box","fan"]:
			if not await _exercise_fan_and_box(): return false
		key(KEY_ESCAPE)
		check(game.panel.page=="desk","收好 "+d.model)
	return true

func _capacity()->bool:
	var s=game.s
	var id: String=""
	for uid in s.bench.rack:
		if s.bench.rack[uid].model=="record": id=uid
	if not check(id!="" and s.bench.box.is_empty(),"海燕旁有空零件盒"): return false
	for i in 12:
		s.day.day+=1
		if not check(s.bench.buy(s,"tone")=="","旧货行按日收到一块音色板"): return false
	if not _under_lamp(id): return false
	click(BenchHardware.BOX.get_center())
	if not check(h.box and h.slots.size()==12 and h.fittings.plates.size()==8,"一盒十二件都能摸到"): return false
	var ids:Array=h.slots.keys()
	for i in ids.size():
		var seat:Rect2=h.slots[ids[i]]
		for j in i:
			check(not seat.intersects(h.slots[ids[j]]),"实物间不串格")
		check(BenchHardware.TRAY.encloses(seat) and h._target(seat.get_center())=="part:"+ids[i],"点击原件所在位置")
	for mode in ["normal","large","ink"]:
		game._apply_access({"quiet_motion":true,"show_keys":false,"large":mode!="normal","ink":mode=="ink"})
		mouse(h.slots[ids[11]].get_center())
		check(h._line()=="","关提示不重复列出盘里十二件")
		await shot("36-full-"+mode)
	for i in 10:
		var pid:String=ids[i]
		var actual:Dictionary=s.bench.box[pid]
		var place:Vector2=h.slots[pid].get_center()
		move_along(place,BenchHardware.TRAY_RETURN.get_center())
		check(not h.box and h.d.tray.has(pid) and is_same(actual,h.d.tray.get(pid)) and not s.bench.box.has(pid),"放回时一件只占一处")
		click(BenchHardware.BOX.get_center())
	var last_id:String=ids[11]
	var last_spot:Vector2=h.slots[last_id].get_center()
	move_along(last_spot,BenchHardware.TRAY_RETURN.get_center())
	check(h.box and h.d.tray.size()==10 and s.bench.box.has(last_id) and "托盘满了" in h.status,"实盘满了不能再放")
	await shot("37-full-failure")
	key(KEY_ESCAPE)
	click(BenchHardware.TRAY_RETURN.get_center())
	check(not h.box and h.slots.size()==10,"退回原机的十件托盘")
	await shot("38-full-tray")
	key(KEY_ESCAPE)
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
	if check(await _collect_sample(),"关提示从机身拆出背盖"):
		if check(await _probe_joint(),"焊料与触点") and check(await _pad_test(),"手柄全程"):
			check(await _angles_and_switches(),"机身换角度试用")
			check(await _capacity(),"托盘和零件盒满件")
	if game: game.queue_free()
	await process_frame
	await create_timer(.5).timeout
	for n in 2:
		var path:String=store.prefix+str(n)+".json"
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("Hands: %d passed, %d failed"%[passed,failed])
	quit(int(failed>0))
