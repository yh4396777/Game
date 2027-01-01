extends "res://tests/trail_walk.gd"
## 餐票、原件与唱机。除布置场地外只推视口输入。录音和报幕人的证词不得提前出现。
var desk
var s
var mode:=""
var title:=""
var _prev:=Vector2.ZERO

func _move(p:Vector2,held:=false)->void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.global_position=p
	e.relative=p-_prev
	_prev=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)

func _swipe(a:Vector2,b:Vector2,parts:=10)->void:
	_move(a)
	_left_edge(a,true)
	for i in parts: _move(a.lerp(b,float(i+1)/parts),true)
	_left_edge(b,false)

func _tap(id:String)->void:
	for b in desk.controls.get_children():
		if b is Button and b.get_meta("intent","")==id:
			click(b.get_global_rect().get_center())
			return
	check(false,"没找到 "+id)

func _near(area:String)->void:
	s.day.raid="fresh"
	s.day.hour=18
	s.day.shop="closed"
	s.harbor.shortcuts[area]=true
	var refusal:String=s.enter(area)
	check(refusal=="",area+" "+refusal)
	s.level=2
	s.feet=Vector2(699 if area=="ferry" else 602,465)
	g._sync(true)
	g.notice.hide()
	key(KEY_E)
	check(desk.visible and desk.page=="port" and desk.surface!=null,"手上是值班簿或餐票 "+area)

func _photo(id:String)->void:
	var leak:=preload("res://tests/visible_copy.gd").leak(desk)
	check(leak.is_empty(),mode+"/"+id+" 工坊实物、焦点提示和朗读 "+leak)
	await shot(mode+"-"+id)

func _hide()->void:
	g._background(true)
	g._background(false)

func _visits()->void:
	_near("ferry")
	if not desk.surface: return
	var leaf:=Vector2(1152,644)
	check(desk.surface._read_here()=="","默认焦点不亮译文")
	_move(Vector2(489,301))
	check(desk.surface._read_here()=="六份饭","食堂收据只译眼前的数字")
	await _photo("ledger-six")
	_move(Vector2(712,492))
	check(desk.surface._read_here()=="","移到空处即收")
	key(KEY_T)
	check(desk.surface._read_here()=="夜班码头","无鼠标逐处读")
	_move(Vector2(0,0))
	await _photo("ledger")
	_move(leaf)
	click(leaf,MOUSE_BUTTON_WHEEL_UP)
	check(desk.surface._more>0.,"滚轮看纸面")
	_swipe(leaf,leaf+Vector2(-35,0))
	check(not s.records.flags.has("date"),"只摸页角没有翻完")
	_left_edge(leaf,true)
	_move(leaf-Vector2(105,0),true)
	await _photo("ledger-edge")
	_hide()
	_left_edge(leaf-Vector2(395,0),false)
	check(not s.records.flags.has("date"),"翻页失焦")
	_swipe(leaf,leaf-Vector2(285,0))
	check(s.records.flags.has("date"),"纸页翻过才记下名字和章")
	_move(Vector2(923,563))
	check(desk.surface._read_here()=="七号　梁","翻稳才认第七行")
	_move(Vector2(564,527))
	check(desk.surface._read_here()=="旧磅房" and desk.surface.buttons.wipe.accessibility_description=="旧磅房","红印只译地名")
	await _photo("ledger-stamp")
	_hide()
	check(desk.surface._read_here()=="" and desk.surface.buttons.wipe.accessibility_description=="","失焦收起译文和朗读")
	await _photo("ledger-back")
	key(KEY_ESCAPE)
	s.finish(true)
	_near("depot")
	if not desk.surface: return
	var corner:Vector2=desk.surface.SHEAF.get_center()
	var bin:Vector2=desk.surface.BAG.get_center()
	var lp:Vector2=desk.surface.RECORD.get_center()
	check(desk.surface.who()=="" and desk.surface._alert=="" and desk.allowed.size()==2,"自动焦点不报数、不读内容、不露出拿取")
	await _photo("table")
	click(corner)
	_swipe(corner,corner+Vector2(27,-14))
	check(s.records.serial=="" and not s.records.flags.has("seal"),"点一下和挪一点不翻票")
	_left_edge(corner,true)
	_move(corner-Vector2(0,116),true)
	await _photo("table-half")
	_hide()
	_left_edge(corner-Vector2(0,241),false)
	check(s.records.serial=="","离开窗口不揭票")
	_swipe(corner,corner-Vector2(0,245))
	title=s.records.serial
	check(title!="" and "take:"+title in desk.allowed and s.inv.items[title].loc=="manifest","手底下是一张原片")
	check(not s.records.flags.has("heard") and not s.records.owns(s,"seat"),"没拿就不算拥有")
	await _photo("table-lp")
	if not title: return
	_left_edge(lp,true)
	_move(lp.lerp(bin,.54),true)
	await _photo("table-lift")
	_left_edge(Vector2(246,270),false)
	check(s.inv.items[title].loc=="manifest","松错地方退还")
	_left_edge(lp,true)
	_move(bin,true)
	_hide()
	_left_edge(bin,false)
	check(s.inv.items[title].loc=="manifest","失焦不能装包")
	_left_edge(lp,true)
	_move(bin,true)
	s.inv.items[title].q-=1
	_left_edge(bin,false)
	check(s.inv.items[title].loc=="manifest","原件变化要再看一眼")
	s.inv.items[title].q+=1
	_swipe(lp,bin)
	check(s.inv.items[title].loc=="bag" and not s.records.owns(s,"seat"),"原件拿到，没回店还是借着")
	_left_edge(bin,false)
	check(s.inv.list_at("bag").filter(func(x):return x.kind=="disc_seat").size()==1,"不能连拿")
	await _photo("table-taken")
	key(KEY_ESCAPE)
	s.finish(false)
	check(s.inv.items[title].loc=="manifest","空手回来原物仍在")
	_near("depot")
	check("take:"+title in desk.allowed,"重访仍找得到同一件")
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	s.finish(true)
	check(s.records.owns(s,"seat"),"亲手取回，回店后可听")

func _at(id:String)->Vector2:
	return desk.VIEW.position+desk.model.point(id)

func _wait_arm()->void:
	for i in 60: desk.model._process(1./60.)

func _test_model()->void:
	var m=desk.model
	var hand=desk.surface
	check(hand!=null and m!=null and desk.visible and desk.page=="deck","进入工坊摸得到机盖")
	if not hand or not m: return
	var cash:int=s.day.cash
	var inventory:Dictionary=s.inv.dump()
	var shot_at:Vector2=hand.jackets["track:seat"].get_center()
	click(shot_at)
	_move(Vector2(1536,864))
	check(desk.key=="seat","选《空座》")
	check(not m.opened and not desk.surface.who(),"机盖合着，默认焦点没有操作提示")
	for c in desk.controls.get_children():
		if c is Button: check(c.get_meta("intent","") in ["shop","mix","deck","close"],"没有独立动作按钮 "+c.text)
	for b in desk.surface.buttons.values(): check(b.text.is_empty() and not b.accessibility_name.is_empty(),"朗读贴着物件")
	var knob:=_at("lid")
	await _photo("closed")
	click(knob)
	_swipe(knob,knob-Vector2(0,41))
	check(not m.opened,"点一下机盖和提半程不打开")
	_left_edge(knob,true)
	_move(knob-Vector2(0,76),true)
	await _photo("handle")
	_hide()
	_left_edge(knob-Vector2(0,126),false)
	check(not m.opened,"失焦不代开盖")
	_wait_arm()
	var origin:=_at("lid")
	click(origin,MOUSE_BUTTON_WHEEL_UP)
	key(KEY_Q)
	knob=_at("lid")
	check(origin.distance_to(knob)>4. and m.zoom>1.,"跟随机位变化")
	_swipe(knob,knob-Vector2(0,159))
	check(m.opened,"抓盖子前沿掀起")
	_wait_arm()
	key(KEY_R)
	click(knob,MOUSE_BUTTON_WHEEL_DOWN)
	await _photo("open")
	var jacket:=_at("cover")
	var peg:=_at("peg")
	_swipe(jacket,jacket+Vector2(50,0))
	check(not m.lifted,"没放到转盘前不自己弹出")
	_wait_arm()
	_left_edge(jacket,true)
	_move(jacket.lerp(peg,.54),true)
	await _photo("extract")
	_move(peg,true)
	_left_edge(peg,false)
	_wait_arm()
	check(m.lifted and m.dirt.visible and not s.records.flags.has("heard"),"装在盘上不等于已听")
	await _photo("dust")
	click(peg)
	_swipe(peg-Vector2(85,51),peg-Vector2(10,68))
	check(m.dirt.visible,"没有扫到标签不能算干净")
	_swipe(peg-Vector2(87,0),peg+Vector2(87,0))
	check(not m.dirt.visible and not m.flipped,"擦一遍只擦灰")
	await _photo("clean")
	_left_edge(peg,true)
	_move(peg+Vector2(79,0),true)
	await _photo("flip")
	_left_edge(peg+Vector2(79,0),false)
	check(not m.flipped,"半途松开")
	_wait_arm()
	_swipe(peg,peg+Vector2(159,0))
	_wait_arm()
	check(m.flipped and not s.records.flags.has("heard"),"翻过来没落针，不能写进手记")
	await _photo("reverse")
	var needle:=_at("play")
	_swipe(needle,peg)
	check(m.playing and desk.sound.playing and not s.records.flags.has("heard") and not s.records.heard.has("seatB"),"落针才开始听，不能立刻得到背面的证词")
	_wait_arm()
	if m.playing: key(KEY_ENTER)
	_wait_arm()
	check(not m.playing and not s.records.flags.has("heard") and not desk.needle.pending,"抬针停下，没有偷听结尾")
	var before:Array=s.day.log.duplicate()
	var voice:float=g.audio.levels[5]
	var bus:=AudioServer.get_bus_index(&"HarborDialogue")
	var slot:=AudioServer.get_bus_effect_count(bus)
	var capture:=AudioEffectCapture.new()
	var save_voice:=mode=="normal" and "--shots" in OS.get_cmdline_user_args()
	if save_voice:
		capture.buffer_length=10.
		AudioServer.add_bus_effect(bus,capture)
	if mode=="ink": g.audio.volume(5,0.)
	_swipe(_at("play"),peg)
	check(desk.sound.bus==&"HarborDialogue" and absf(desk.sound.stream.get_length()-6.90)<.02,"《空座》B 面接入已录的两人对话")
	if mode=="ink": check(AudioServer.is_bus_mute(bus),"静音时只凭字幕听懂")

	check(m.playing and desk.needle.caption!=null and not s.records.flags.has("heard"),"第二次落针从头听")
	if m.playing:
		var end:=Time.get_ticks_msec()+15000
		var heard:=""
		var saved:=false
		var question:=false
		while m.playing and Time.get_ticks_msec()<end:
			await process_frame
			if not m.playing or not is_instance_valid(desk.needle.caption): break
			var now:String=desk.needle.caption.text
			if now!="" and not heard.contains(now): heard+=now
			if not question and "司机" in now:
				question=true
				check(desk.sound.get_playback_position()>=5.07 and not s.records.flags.has("heard"),"椅响以后才出提问")
				await _photo("driver")
			if not saved and "六" in now:
				saved=true
				check(not heard.contains("司机") and s.day.log==before,"数到六时原话还没被抢先写下来")
				await _photo("listen")
		check("一、二" in heard and "六" in heard and "椅" in heard and "司机那份呢" in heard,"从引槽到尾音字幕逐句，静音也能读到")
	if mode=="ink": g.audio.volume(5,voice)
	if save_voice:
		AudioServer.remove_bus_effect(bus,slot)
		var data:=capture.get_buffer(capture.get_frames_available())
		var rate:=int(AudioServer.get_mix_rate())
		var wave:=AudioStreamWAV.new()
		var samples:=PackedByteArray()
		samples.resize(data.size()*2)
		var energy:=[0.,0.,0.]
		for i in data.size():
			var sample:float=(data[i].x+data[i].y)*.5
			samples.encode_s16(2*i,roundi(clampf(sample,-1.,1.)*32767.))
			var at:=float(i)/rate
			var part:=0 if at<4.12 else (1 if at<5.10 else 2)
			energy[part]=maxf(absf(sample),energy[part])
		wave.mix_rate=rate
		wave.format=AudioStreamWAV.FORMAT_16_BITS
		wave.data=samples
		check(energy.min()>.006 and wave.save_to_wav("user://record-at-desk.wav")==OK,"混音里有数饭盒、移椅子和提问三段声音 "+str(energy))
	check(not m.playing and s.records.flags.has("heard") and s.records.heard.has("seatB") and s.day.log.size()==before.size()+1,"整面播完才能记下原话")
	_wait_arm()
	check(s.inv.dump()==inventory and s.day.cash==cash,"试听不扣费也不丢片")
	if not (m.flipped and m.lifted and not m.dirt.visible): return
	await _mix(peg)

func _no_rehearsal()->void:
	var before:Array=desk.draft.duplicate()
	var state:Dictionary=s.records.dump()
	for id in ["trial","trial:0","trial:1","restart","manual","event:reply","event:hit","event:carry","event:interrupt","event:miss"]:
		check(id not in desk.allowed,"旧回放没有入口 "+id)
		desk._act(id)
	check(desk.page=="mix" and before==desk.draft and state==s.records.dump(),"旧操作不能改实物或进度")
	for n in desk.controls.find_children("*","Control",true,false):
		var info:String=n.accessibility_name+n.accessibility_description+n.tooltip_text
		if n is Label or n is Button: info+=n.text
		for token in ["交锋","自己试","回应","行动","受击","搬运","落空","包里放不下片套","试装","余 %d 痕","试演"]:
			check(token not in info,"不能把试验事件写进可见内容和读屏 "+token)
	var tracks:=[]
	for id in desk.surface.cards:
		var track:String=desk.draft[int(id.get_slice(":",1))] if id.begins_with("slot:") else id.get_slice(":",1)
		check(track not in tracks and s.records.owns(s,track),"桌上同一张唱片只画一次")
		tracks.append(track)
	check(tracks.size()==3,"保留两张在用唱片和另一张")

func _mix(peg:Vector2)->void:
	var m=desk.model
	var mark:=_at("grid")
	_left_edge(mark,true)
	_move(mark.lerp(peg,.49),true)
	await _photo("grid-mid")
	_hide()
	_left_edge(peg,false)
	_wait_arm()
	check(not m.stacked,"透明片没放稳")
	_swipe(_at("grid"),peg)
	_wait_arm()
	check(m.stacked and m.aligned==2,"装透明片后还要对准")
	await _photo("grid")
	if not m.stacked: return
	var tip:=_at("mark")
	var phase:float=m._angle-PI
	var end:Vector2=desk.VIEW.position+m.camera.unproject_position(m.spot("grid")+Vector3(.83*cos(phase),0,-.83*sin(phase)))
	_swipe(tip,tip+Vector2(2,3))
	check(not m.locked and m.aligned==2,"误碰不对位")
	_swipe(tip,end)
	_wait_arm()
	check(m.aligned==0 and not m.locked,"转动片缘，两道标记重合")
	await _photo("grid-aligned")
	_swipe(_at("weight"),peg)
	_wait_arm()
	check(m.locked and "assign" in desk.allowed,"套上压片")
	await _photo("locked")
	_tap("mix")
	check(desk.page=="mix" and not s.records.current,"配片只给玩家手里的原件")
	if desk.page!="mix": return
	_no_rehearsal()
	await _photo("mix")
	var old:Array=desk.draft.duplicate()
	var l:Vector2=desk.surface.A.get_center()
	var r:Vector2=desk.surface.B.get_center()
	_left_edge(l,true)
	_move(r,true)
	_hide()
	_left_edge(r,false)
	check(old==desk.draft,"半途退回没有换序")
	_swipe(l,r)
	check(desk.draft[0]==old[1] and desk.draft[1]==old[0] and not s.records.current,"拖片互换主副位，还只是试装")
	_swipe(desk.surface.cards["sleeve:seat"].get_center(),l)
	check(desk.draft[0]=="seat" and desk.draft[1]!="seat","新片插到手选的槽")
	_no_rehearsal()
	await _photo("reordered")
	var final:Array=desk.draft.duplicate()
	for ctrl in desk.controls.get_children():
		if ctrl is Button: check(ctrl.get_meta("intent","") in ["deck","shop","mix","close"],"没有另一排配片或试演按钮")
	var middle:Vector2=desk.surface.BRIDGE.get_center()
	var start:=middle-Vector2(94,0)
	var engaged:=middle+Vector2(94,0)
	var before_cash:int=s.day.cash
	var chosen:String=desk.gear
	var original:Dictionary=s.inv.items[chosen].duplicate(true)
	_left_edge(start,true)
	_move(middle,true)
	check(is_equal_approx(desk.surface.latch.travel,94./181.) and not s.records.current,"铜柄跟手，半途尚未写入")
	await _photo("half")
	_hide()
	_left_edge(engaged,false)
	check(not s.records.current and desk.surface.latch.travel==0.,"失焦断开，旧松手不写入")
	_swipe(start,middle)
	check(not s.records.current and desk.surface.latch.travel==0.,"短推后松开，铜柄弹回")
	_swipe(start,engaged)
	check(s.records.current==final and s.records.editor==desk.gear and desk.surface.latch.down,"铜柄推过中点才把这一对装好")
	await _photo("engaged")
	_left_edge(engaged,false)
	check(s.records.current==final,"重复松手不会再断开")
	if not desk.surface.buttons.has("basic"): return
	desk.surface.buttons.basic.grab_focus()
	gate_key(true,KEY_ENTER)
	check(s.records.current==final and desk.surface._lever_pressed,"按着回车没有当场拆开")
	gate_key(false,KEY_ENTER)
	check(not s.records.current and not desk.surface.latch.down,"松键后取下，留下原件")
	desk.surface.buttons.accept.grab_focus()
	key(KEY_ENTER)
	check(s.records.current==final and s.day.cash==before_cash and s.inv.items[chosen]==original,"重新合上，钱与手电不变")
	key(KEY_ESCAPE)
	check(not desk.visible,"离开工坊")
	key(KEY_E)
	check(desk.visible and desk.old==final and desk.page=="deck","再回来仍是刚才的排列")
	if desk.model:
		var m2=desk.model
		key(KEY_ENTER)
		check(m2.opened,"键盘第一下开盖")
		gate_key(true,KEY_ENTER)
		_hide()
		gate_key(false,KEY_ENTER)
		check(not m2.lifted,"键盘松开时已经失焦")
		key(KEY_ENTER)
		key(KEY_ENTER)
		key(KEY_F)
		check(m2.lifted and m2.flipped and not m2.dirt.visible and not m2.playing,"键盘抽片、擦灰和翻转")
	key(KEY_ESCAPE)

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	desk=g.record_desk
	for style in ["normal","large","ink"]:
		mode=style
		g.command("new")
		g.focus_lost=false
		s=g.s
		s.flow.stage="trading"
		s.flow.rank=3
		s.inv.opening_kit=false
		s.day.day=8
		s.day.cash=900
		s.flow.acknowledged=s.day.day
		g._apply_access({"large":style=="large","ink":style=="ink","quiet_motion":true,"show_keys":false})
		g.world.markers=false
		await _visits()
		if not title or not s.records.owns(s,"seat"): break
		for k in ["turntable","disc_night","disc_boat","flashlight"]:
			if s.inv.count_kind(k)==0: check(s.inv.add(k,"bag",72,"旧货")!="",k)
		s.records.changed(s)
		s.level=2
		s.feet=Vector2(820,465)
		g._sync(true)
		settle(36)
		g.notice.hide()
		key(KEY_E)
		check(g._use_held==0,"开工坊的 E 已松开")
		await process_frame
		await _test_model()
		if desk.visible: desk.close()
		if failed>0: break
	g.queue_free()
	await process_frame
	await create_timer(.18).timeout
	print("Record handling %d checks, %d failed"%[checks,failed])
	quit(int(failed>0))
