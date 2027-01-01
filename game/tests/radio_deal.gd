extends "res://tests/night_counter.gd"
## 同一件旧机从试音、议价、焊修到柜台或货索。复用开店和过门流程。
const Deal=preload("res://shop/radio_deal.gd")
const Counter=preload("res://ui/radio_deal.gd")
const Street=preload("res://raid/streetscape.gd")
const Plans=preload("res://shop/facility_catalog.gd")
const Goods=preload("res://shop/landed_goods.gd")
const MachineCard=preload("res://ui/work_orders.gd")

func receipt()->void:
	check(g.notice.visible and Copy.leak(g.notice)=="","收据给玩家看")
	for b in g.panel._choices:
		check(not g.notice.get_global_rect().intersects(b.get_global_rect()),"收据不遮住 "+b.text)

func context(s,mode:String)->void:
	g.command("new")
	g.panel.clear()
	g.s=s
	g.world.s=s
	g.hud.s=s
	g.panel.s=s
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	s.level=2
	s.feet=Vector2(656,465)
	g._sync(true)
	settle()

func _dial_move(at:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)

func _pad(code:JoyButton)->void:
	for state in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.button_index=code
		event.pressed=state
		root.push_input(event,true)

func _write(amount:int)->void:
	for digit in str(amount): key(KEY_0+int(digit))

func _trial():
	if not g.panel.card or not g.panel.card.has_meta("radio_deal"): return null
	return g.panel.card.get_meta("radio_deal")

func _switch(view,mode:String)->void:
	var knob:Vector2=view.fittings.projection.knob
	check(view._target(knob)=="knob","手作台实体旋钮的中点能按下")
	if mode=="normal": click(knob)
	elif mode=="large": key(KEY_SPACE)
	else: _pad(JOY_BUTTON_X)
	check(view.running and view.d.tests.has("0"),"按下才试听")
	var fault:String=view.lot.fault
	check(view.stage.lit==(fault!="plug") and (view.speaker.stream!=null)==(fault=="board"),"插头看灯、扬声器听声、接收板有两响")

func inspect_lot(s,mode:String)->String:
	context(s,mode)
	check(preload("res://tests/shop_gesture.gd").stand(g,"handbench"),"站到二楼工作灯下")
	preload("res://tests/shop_gesture.gd").tap(g,KEY_E)
	press("desk/stock")
	if not button(Counter.ENTRY): return ""
	var lot:=Deal.lot(s)
	var cash:int=s.day.cash
	var payment:int=lot.ask-1
	var before:Dictionary=s.inv.dump().duplicate(true)
	check(button("desk_do/buy:radio")==null,"旧货行不另设买入捷径")
	await shot(mode+"-stock")
	press(Counter.ENTRY)
	var view=_trial()
	if not view: return ""
	check(view.d.tests.is_empty() and not view.stage.lit and not view.running and view.reading=="","眼前只有原机，未开机不先报故障")
	check(g.panel._choices.is_empty(),"货主不列三份扣价单")
	await shot(mode+"-untouched")
	var knob:Vector2=view.fittings.projection.knob
	var tag=view.tag
	var cash_at:Vector2=tag.CASH.get_center()
	mouse(knob,true)
	g._background(true)
	g._background(false)
	mouse(knob,false)
	check(not view.running and view.d.tests.is_empty(),"按下旋钮切出不自动开机")
	key(KEY_F)
	click(knob)
	key(KEY_SPACE)
	check(view.d.tests.is_empty() and not view.running and not view.fittings.projection.has("knob"),"翻到背面，鼠标与键盘都不能隔着外壳按开关")
	key(KEY_HOME)
	click(knob,MOUSE_BUTTON_WHEEL_UP)
	check(view.d.freq==913,"旋钮滚轮与手作台同向")
	key(KEY_BRACKETLEFT)
	check(view.d.freq==912,"方括号调回原频率")
	click(Vector2(475,374),MOUSE_BUTTON_WHEEL_DOWN)
	check(view.d.view[2]<1. and not tag.writing,"机身上的滚轮只调远近")
	key(KEY_HOME)
	mouse(knob,true)
	_dial_move(knob+Vector2(52,0))
	mouse(knob+Vector2(52,0),false)
	check(view.d.freq==938 and not view.running and view.d.tests.is_empty(),"旋钮转动不等于按下开关")
	var band:Vector2=view.fittings.projection.band
	click(band)
	check(view.stage.mode==1 and not view.running,"波段键换档，仍需按开关")
	key(KEY_M)
	check(view.stage.mode==0 and not view.running,"手作台键盘档位一致")
	_switch(view,mode)
	await shot(mode+"-test")
	if mode=="normal": click(tag.SMALL.get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	elif mode=="large":
		key(KEY_ENTER)
		key(KEY_LEFT)
	else:
		_pad(JOY_BUTTON_A)
		_pad(JOY_BUTTON_DPAD_LEFT)
	check(tag.writing and tag.value==payment and s.day.cash==cash,"滚轮、键盘、手柄都能报一个没有预设的价")
	var tests:Dictionary=view.d.tests.duplicate()
	click(knob)
	check(view.running and view.d.tests==tests and not tag.writing,"纸签摊开后点机身只收签，不能同时切开关")
	_write(payment)
	await shot(mode+"-offer")
	mouse(cash_at,true)
	g._background(true)
	g._background(false)
	mouse(cash_at,false)
	check(tag.writing and s.day.cash==cash and not s.bench.rack,"按住钞票时失焦，松开不成交")
	key(KEY_ESCAPE)
	check(not tag.writing and _trial()==view and view.running and view.d.tests.has("0"),"只收起价签，保留刚试过的那台机子")
	key(KEY_ESCAPE)
	check(button(Counter.ENTRY)!=null and button(Counter.ENTRY).has_focus(),"返回原货")
	g.command("desk_do/buy:radio")
	g.command("desk_do/haggle:board")
	check(s.day.cash==cash and s.bench.rack.is_empty() and s.inv.dump()==before,"试音、失焦、返回和旧确认不动原件与钱")
	press(Counter.ENTRY)
	view=_trial()
	if not view: return ""
	_switch(view,mode)
	tag=view.tag
	if mode=="normal":
		click(tag.SMALL.get_center())
		var sheet:Vector2=tag.PAGE.get_center()
		mouse(sheet,true)
		_dial_move(sheet+Vector2(-7,0))
		mouse(sheet+Vector2(-7,0),false)
	else: _write(payment)
	check(tag.value==payment and tag.writing,"签上是玩家自己写的金额")
	if mode=="large":
		_hand_at(cash_at)
		key(KEY_ENTER)
		check(s.day.cash==cash and tag.writing,"鼠标已停在钱上，再按回车也只移焦，不立即付款")
		key(KEY_ENTER)
	else: click(cash_at)
	g.command("desk_do/buy:radio")
	check(s.day.cash==cash-payment and s.bench.rack.size()==1 and not Deal.available(s),"成交只收一次")
	if not s.bench.rack: return ""
	var id:String=s.bench.rack.keys().back()
	var d:Dictionary=s.bench.rack[id]
	check(d.q==lot.q and d.parts[lot.fault].broken and d.cost==payment,"试音、到手故障、账款一致")
	check(d.tests.has("0") and button("hands/"+id).has_focus(),"验货后回到刚买下的那台，保留试音结果")
	receipt()
	await shot(mode+"-rack")
	g.panel.clear()
	return id

func refusal(sample)->void:
	var s=copy(sample)
	for i in 100:
		s.draw_seed=i
		if Deal.lot(s).fault=="plug": break
	context(s,"normal")
	check(preload("res://tests/shop_gesture.gd").stand(g,"handbench"),"站到二楼工作灯下")
	preload("res://tests/shop_gesture.gd").tap(g,KEY_E)
	press("desk/stock")
	press(Counter.ENTRY)
	var view=_trial()
	if not view:
		check(false,"拒绝还价时有现场")
		return
	var tag=view.tag
	var row:=Deal.lot(s)
	var pay:=Deal.minimum(s,row)-1
	var cash:int=s.day.cash
	s.day.cash=0
	_write(pay)
	click(tag.CASH.get_center())
	check(tag.writing and Deal.buy(s,row,pay)!="" and Deal.available(s),"钱少不能送出报价")
	check(view._caption()=="" and "还差" in tag.accessibility_description,"付不起时只说差额，不叠加谈崩风险")
	await shot("empty-wallet")
	key(KEY_ESCAPE)
	s.day.cash=cash
	_write(pay)
	check("带走" in view._caption(),"真正递出低价之前说明后果")
	click(tag.CASH.get_center())
	check(s.bench.radio_refused==s.day.day and s.day.cash==cash and s.bench.rack.is_empty(),"压过实价，货主带走机子，没付钱")
	receipt()
	await shot("refused")
	g.panel.clear()
	s=copy(s)
	check(not Deal.available(s) and Deal.buy(s)!="" and not s.bench.in_stock(s,"radio"),"重进仍然收了摊")
	var data:Dictionary=s.dump()
	data.bench.erase("radio_refused")
	check(not Session.new().restore(data),"缺失当日还价状态拒读")
	s.day.day+=1
	check(Deal.available(s) and Deal.buy(s,row,pay)!="" and s.day.cash==cash,"明天换货后旧报价作废")

func _record_sound(view)->void:
	if "--listen" not in OS.get_cmdline_user_args():
		_switch(view,"normal")
		return
	# 只截手作台的动作总线，环境声、音乐和鼠标提示不混进故障读数。
	var bus:=AudioServer.get_bus_index(&"HarborMotion")
	check(bus>=0,"原机试音接到动作总线")
	if bus<0:
		_switch(view,"normal")
		return
	var tap:=AudioEffectCapture.new()
	tap.buffer_length=3.
	var slot:=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,tap)
	var rate:=int(AudioServer.get_mix_rate())
	var end:=Time.get_ticks_msec()+6500
	_switch(view,"normal")
	while tap.get_frames_available()<int(rate*.85) and Time.get_ticks_msec()<end: await process_frame
	var mix:=tap.get_buffer(tap.get_frames_available())
	AudioServer.remove_bus_effect(bus,slot)
	var peaks:=[0.,0.,0.]
	var pcm:=PackedByteArray()
	pcm.resize(mix.size()*2)
	for i in mix.size():
		var v:float=(mix[i].x+mix[i].y)*.5
		pcm.encode_s16(i*2,roundi(clampf(v,-1.,1.)*32767.))
		var seconds:=float(i)/rate
		if seconds<.21: peaks[0]=maxf(peaks[0],absf(v))
		elif seconds>.25 and seconds<.315: peaks[1]=maxf(peaks[1],absf(v))
		elif seconds>.32: peaks[2]=maxf(peaks[2],absf(v))
	var wav:=AudioStreamWAV.new()
	wav.data=pcm
	wav.mix_rate=rate
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	print("Motion ",view.lot.fault," rate ",rate," frames ",mix.size()," peaks ",peaks)
	check(wav.save_to_wav("user://radio-"+str(view.lot.fault)+".wav")==OK and not tap.get_discarded_frames(),"导出独立试音 "+str(view.lot.fault))
	if view.lot.fault=="board":
		check(mix.size()>=rate*.8 and peaks[0]>.001 and peaks[2]>.001 and minf(peaks[0],peaks[2])>4.*peaks[1],"动作总线收到两响")
	else:
		check(peaks.max()<.001,"断电和扬声器坏掉没有试音")

func _faults(sample)->void:
	var seen:={}
	for seed_id in 80:
		var s=copy(sample)
		s.draw_seed=seed_id
		var row:=Deal.lot(s)
		if seen.has(row.fault): continue
		seen[row.fault]=true
		context(s,"normal")
		g._apply_access({"show_keys":false,"quiet_motion":true,"captions":false})
		g.world.markers=false
		check(preload("res://tests/shop_gesture.gd").stand(g,"handbench"),"关标记到工作灯下")
		preload("res://tests/shop_gesture.gd").tap(g,KEY_E)
		press("desk/stock")
		press(Counter.ENTRY)
		var view=_trial()
		check(view!=null,"同一外壳能当面试音 "+row.fault)
		if not view: return
		await _record_sound(view)
		check(view._caption()=="" and view.reading in view.accessibility_name,"关闭字幕只看灯、听声，朗读保留验机结果")
		await shot("dark-"+row.fault)
		g.panel.captions=true
		view.ink.queue_redraw()
		check(view._caption()==view.d.tests["0"],"字幕只复述刚才的现象，不指认坏件")
		await shot("heard-"+row.fault)
		g.panel.captions=false
		view.ink.queue_redraw()
		if row.fault=="board" and view.speaker.stream:
			var sound:AudioStreamWAV=view.speaker.stream
			var pcm:=sound.data
			var peaks:=[0,0,0]
			for i in pcm.size()/2:
				var second:=float(i)/sound.mix_rate
				var zone:=0 if second<.18 else (1 if second<.32 else 2)
				peaks[zone]=maxi(peaks[zone],absi(pcm.decode_s16(i*2)))
			check(peaks[0]>peaks[1]*4 and peaks[2]>peaks[1]*4,"原生试音流两响之间衰减")
		key(KEY_M)
		key(KEY_SPACE)
		var d:Dictionary=view.d
		var knob:Vector2=view.fittings.projection.knob
		var old:Dictionary=d.duplicate(true)
		mouse(knob,true)
		_dial_move(knob+Vector2(40,0))
		click(knob,MOUSE_BUTTON_RIGHT)
		mouse(knob,false)
		check(old==d and not view.tag.writing,"调到一半松手反悔，原档位、频率和两条听音记录都保留")
		key(KEY_BRACKETRIGHT)
		var cash:int=s.day.cash
		var price:=Deal.minimum(s,row)
		var money:Vector2=view.tag.CASH.get_center()
		_write(price)
		s.feet.x+=150.
		click(money)
		check(not s.bench.rack and s.day.cash==cash and Deal.available(s),"离开手作台后不能付钱")
		s.feet.x-=150.
		_write(price)
		mouse(money,true)
		s.day.cash+=1
		mouse(money,false)
		check(s.day.cash==cash+1 and not s.bench.rack and view.tag.writing,"按下与松开之间零钱变了，不能交款")
		s.day.cash=cash
		click(money)
		check(s.bench.rack.size()==1 and s.day.cash==cash-price,"货主按真实坏件的底价成交")
		if s.bench.rack:
			var item:Dictionary=s.bench.rack.values()[0]
			check(item.parts[row.fault].broken and item.freq==913 and item.tests==d.tests and item.tests.size()==2,"收下的是同一台，同一频率，两档试听记录都在")
			var label:String=Deal.Device.label("radio",row.fault)
			var logged:=MachineCard._machine_note(item)
			check(label not in logged and "测试笔" not in logged and "港务台" not in logged and "91.3 MHz" in logged,"测量前只有实际频率和试听，不能推断坏件")
			check(item.probed.is_empty(),"验机不补测零件")
			copy(s)
			press("hands/"+item.id)
			if g.panel.page!="hands":
				check(false,"从原机打开真实手作台")
				return
			var h=g.panel.get_child(0)
			key(KEY_F)
			key(KEY_TAB)
			for n in 6: key(KEY_Q)
			key(KEY_ENTER)
			key(KEY_TAB)
			key(KEY_ENTER)
			check(not item.parts.has("cover") and item.tests.is_empty(),"开盖清除旧试机记录")
			key(KEY_3)
			var tip:Vector2=h.stage.project(row.fault)
			click(tip)
			check(item.probed.get(row.fault)=="断续" and "断续" in h.accessibility_description,"用测试笔亲手找到 "+label)
			await shot("probe-"+row.fault)
			key(KEY_ESCAPE)
			if g.panel.page=="hands": key(KEY_ESCAPE)
			var note:=MachineCard._machine_note(item)
			check(label in note and "断续" in note and "91.3 MHz" not in note,"拆装后只保留实际碰过的触点 "+label)
			check(note.begins_with("测试笔") and "背盖已取下" in note and "合上" not in note,"断续件还没修，记录不能催着合盖")
			await shot("probed-"+row.fault)
			copy(s)
		g.panel.clear()
		if seen.size()==3: break
	check(seen.size()==3,"关提示实测三种故障")

func _machine_notes()->void:
	for kind in ["desk_fan","turntable","port_box","scrap_radio"]:
		var d:=Deal.Device.make({"id":"lamp","kind":kind,"q":70,"origin":"工位"},"","standard")
		var note:=MachineCard._machine_note(d)
		check("合唱" not in note and "响了" not in note and "港务台" not in note and "轴承声" not in note,"未试听不公布结果 "+kind)
		var first:=Deal.Device.listen(d,0)
		note=MachineCard._machine_note(d)
		check(first.text in note and not d.tests.has("1") and "合唱" not in note,"只试一档，只留该档原声 "+kind)
		var second:=Deal.Device.listen(d,1)
		note=MachineCard._machine_note(d)
		check(second.text in note and first.text in note and "音色板" not in note and "开盖" not in note,"两档实测都留下，不写答案 "+kind)
		Deal.Device.check_part(d,"knob")
		check("旋钮　平稳" in MachineCard._machine_note(d),"测试笔测得完好才写平稳 "+kind)

func _stale(sample)->void:
	var s=copy(sample)
	var row:=Deal.lot(s)
	var before:Dictionary=s.inv.dump().duplicate(true)
	var cash:int=s.day.cash
	for amount in [0,-1,row.ask+1]:
		check(Deal.buy(s,row,amount)!="","非法出价不付钱")
	for key in row:
		var altered:=row.duplicate()
		altered[key]="plug" if key=="fault" and row.fault!="plug" else ("board" if key=="fault" else int(row[key])+1)
		check(Deal.buy(s,altered,row.ask)!="","原报价与当天货不符 "+key)
	var clone:=Deal.machine(row,"sample",row.ask)
	clone.tests["0"]="港务台"
	check(Deal.buy(s,row,row.ask,clone)!="","假冒的验机结果不带入手作台")
	clone.tests.clear()
	clone.parts[row.fault].broken=false
	check(Deal.buy(s,row,row.ask,clone)!="","试音期间不能无偿更换机件")
	for n in s.bench.RACK: s.bench.rack[str(n)]={}
	check(Deal.buy(s,row,1)!="" and Deal.available(s),"没有空位不能付款，也不消耗当天机会")
	s.bench.rack.clear()
	check(s.day.cash==cash and s.inv.dump()==before,"过期货签不付款、不消耗物品号")
	context(s,"normal")
	check(preload("res://tests/shop_gesture.gd").stand(g,"handbench"),"直接按原价到手作台")
	preload("res://tests/shop_gesture.gd").tap(g,KEY_E)
	press("desk/stock")
	press(Counter.ENTRY)
	var view=_trial()
	check(view!=null,"只看开价也能买")
	if view:
		click(view.tag.SMALL.get_center())
		click(view.tag.CASH.get_center())
		check(s.day.cash==cash-row.ask and s.bench.rack.size()==1 and s.bench.rack.values()[0].tests.is_empty(),"照开价收下，不凭空补上试音记录")
	g.panel.clear()

func welding(s,id:String)->void:
	var b=s.bench
	var d:Dictionary=b.rack[id]
	var fault:String=""
	for part in d.parts.values():
		if part.broken: fault=part.slot
	var slots:=["screw","cover"]
	if fault=="board": slots.append("plug")
	slots.append(fault)
	check(b.turn(s,id,4.4)=="","松螺钉")
	for slot in slots: check(b.detach(s,id,slot)=="","拆下 "+slot)
	var kit:String=b.repair_kit(s)
	check(kit!="" and b.mend(s,id,d.original[fault],kit)=="" and not s.inv.items.has(kit),"用刚领的一包焊修")
	slots.reverse()
	for slot in slots: check(b.install(s,id,d.original[slot],slot)=="","装回 "+slot)
	check(b.turn(s,id,-4.4)=="","合盖")
	d.freq=936
	check(not Deal.Device.tuned(d) and Deal.Device.listen(d,1).sound=="radio","试收到港务台")
	check(b.pack(s,id)=="" and s.inv.items.has(id),"原件收起")
	if s.inv.items[id].loc!="shelf": check(s.inv.move(id,"shelf")=="","原件摆柜")

func outlets(s,id:String)->void:
	var keep=copy(s)
	check(Street.receiver(keep)=="" and keep.inv.move(id,"bag")=="" and Street.receiver(keep)==id,"带去夜探")
	keep.prepare_counter()
	check(not keep.trade.queue.any(func(v):return v.get("shop_visit",false) and v.kind=="receiver"),"柜台没货不招揽")
	keep.day.shop="closed"
	keep.day.hour=18
	keep.flow.acknowledged=keep.day.day
	check(keep.enter("trail")=="","带原件过门")
	var t=keep.harbor.trail
	t.arrive(Roads.LINKS[0][0])
	t.road={"line":0,"index":2}
	keep.level=preload("res://raid/road_decks.gd").street(keep)
	var winch:=Street.fixture(keep)
	keep.feet=Vector2(winch.x,765-150*keep.level)
	Roads._arrive(keep)
	check(Street.lines_at_winch(keep).size()==3,"原件能听三条索")
	s=copy(s)
	s.prepare_counter()
	var roster:Array=s.trade.queue.duplicate(true)
	s.prepare_counter()
	check(s.trade.queue==roster,"门牌看两次不重约")
	check(s.trade.open(s.day,s.market.orders)=="","为这台机开店")
	s.market.opened(s)
	var paid:=0
	for i in s.trade.total:
		s.trade.start_service()
		s.trade.greet(s)
		var guest:Dictionary=s.trade.current()
		if guest.get("important",false):
			if guest.id=="rain": s.trade.answer_rain(s.day,0)
			s.trade.conclude(s.day)
			continue
		if guest.get("purpose","")!="港务台广播":
			s.trade.dismiss(s.day)
			continue
		var quote:Dictionary=s.trade.selection(s.inv,[id])
		var cash:int=s.day.cash
		check(quote.error=="" and s.trade.sell_group(s,[id])=="","柜台买家收货 "+str(quote.error))
		paid=s.day.cash-cash
		check(paid==quote.get("price",-1) and paid>0,"按报价结清")
	check(paid>0 and not s.inv.items.has(id) and Street.receiver(s)=="","卖出就不能再带走 "+str(roster.map(func(v):return v.id+"/"+v.kind)))
	print("Receiver sold for ",paid," G, or kept for ",Street.lines_at_winch(keep).size()," lines")
	await print_shop(keep)

func print_shop(s)->void:
	g.panel.clear()
	g.s=s
	g.world.s=s
	g.hud.s=s
	g.panel.s=s
	g._apply_access({"large":true,"ink":false,"quiet_motion":true})
	g._sync(true)
	settle(60)
	key(KEY_E)
	var line:=button("wire_2")
	check(line!=null and Goods.PRINT_CLOTH in line.accessibility_name,"印花作坊货签说清三号货")
	if not line: return
	press("wire_2")
	await shot("print-station")
	use_key(true)
	settle(240)
	use_key(false)
	check(g.panel.page=="pack" and g.panel.arg==Goods.PRINT_BIN,"按住换索后到原箱")
	if g.panel.page!="pack": return
	var pieces:Array=s.inv.list_at(Goods.PRINT_BIN)
	check(pieces.size()==1 and pieces[0].kind=="oilskin","一张作坊油布")
	if pieces.is_empty(): return
	var orig:Dictionary=pieces[0].duplicate(true)
	var uid:String=orig.id
	copy(s)
	search_freight()
	await shot("print-box")
	key(KEY_F)
	key(KEY_ESCAPE)
	check(s.inv.items[uid].loc=="bag" and not Goods.special_oilskin(s.inv.items[uid]),"搬到包里还没过门")
	if s.inv.items[uid].loc!="bag": return
	var cancelled=copy(s)
	cancelled.finish(false)
	check(copy(cancelled).inv.items[uid]==orig,"撤回只还一件原货")
	s.finish(true)
	check(s.close_day()=="" and Goods.special_oilskin(s.inv.items[uid]),"收工后认原货")
	var raw=copy(s)
	var sale:=Sort.quote(raw,uid,"sell")
	var maintenance:=Sort.quote(raw,uid,"upkeep")
	check(Sort.commit(raw,sale)=="" and Sort.commit(raw,maintenance)!="","卖料不能再钉窗")
	raw=copy(s)
	raw.day.temperature=9
	check(Sort.commit(raw,Sort.quote(raw,uid,"upkeep"))=="" and not raw.inv.items.has(uid),"同一张料也能钉风挡")
	var extra:String=s.inv.add("cord","bag",75,"店里备的棉绳")
	check(extra!="" and Sort.quote(s,uid,"pack").result==Goods.PRINT_COAT,"配普通棉绳")
	s.level=2
	s.feet=Vector2(656,465)
	g._sync(true)
	settle()
	var addr:="sort:0:"+uid
	g.show_page("desk",addr)
	await shot("print-sort")
	press("desk/"+addr+":pack")
	await shot("print-confirm")
	key(KEY_ESCAPE)
	check(s.inv.items.has(uid) and s.inv.items.has(extra),"取消不扣两份料")
	press("desk/"+addr+":pack")
	press("desk_do/sort:"+uid+":pack")
	check(not s.inv.items.has(uid) and not s.inv.items.has(extra),"两份材料只扣一次")
	g.panel.clear()
	var coats:Array=s.inv.owned().filter(func(i):return i.get("printed",false))
	check(coats.size()==1,"产出一件蓝印长雨衣")
	if not coats: return
	var id:String=coats[0].id
	var travel=copy(s)
	check(travel.inv.items[id].printed and not coats[0].has("sewn"),"独立衣款可续玩，不冒充绣样")
	var invalid:Dictionary=s.inv.dump()
	invalid.items[id].erase("printed")
	check(not Session.new().inv.restore(invalid),"缺款式的长雨衣拒读")
	check(s.inv.move(id,"shelf")=="" and s.flow.counter_book.premium(s.inv.items[id],s.day.day)==30,"成衣实物可加价一次")
	s.prepare_counter()
	check(s.trade.open(s.day,s.market.orders)=="","为成衣开店")
	s.market.opened(s)
	var paid:=0
	for i in s.trade.total:
		s.trade.start_service()
		s.trade.greet(s)
		var guest:Dictionary=s.trade.current()
		if guest.get("important",false):
			if guest.id=="rain": s.trade.answer_rain(s.day,0)
			s.trade.conclude(s.day)
			continue
		var quote:Dictionary=s.trade.selection(s.inv,[id])
		if paid or quote.error!="" or quote.get("premiums",{}).get(id)!=30:
			s.trade.dismiss(s.day)
			continue
		var cash:int=s.day.cash
		check(s.trade.sell_group(s,[id])=="","柜台成交")
		paid=s.day.cash-cash
		check(paid==quote.price and not s.inv.items.has(id),"已付款且原物交出")
	check(paid>30,"顾客为当天上柜的成衣实付加价")
	print("Print coat ",paid," G, including +30 G on the first morning")
	context(travel,"ink")
	check(travel.inv.equip(id)=="" and travel.harbor.tide(travel.day.day)=="west","穿上同一件长雨衣，今晚西潮")
	travel.day.shop="closed"
	travel.day.hour=18
	travel.flow.acknowledged=travel.day.day
	check(travel.enter("trail")=="","成衣出门")
	var gate:Dictionary=travel.harbor.trail.gates("sewer_store").trail_sewer_link
	place("sewer_store",gate.x,Sections.floor_at("sewer_store",gate))
	key(KEY_E)
	await shot("print-wade")
	check(not g.panel.visible and Goods.PRINT_COAT in g.grip.accessibility_name,"开口处见穿着的原衣")
	key(KEY_ENTER)
	check(travel.harbor.trail.at=="sewer_link" and travel.inv.items[id].get("uses_left")==31,"长雨衣在西潮借道一次")

func quotes(sample)->void:
	var kinds:={}
	var rows:={}
	var s=copy(sample)
	var cash:int=s.day.cash
	for seed_id in 250:
		s.draw_seed=seed_id
		var lot:=Deal.lot(s)
		var d:=Deal.machine(lot,"sample",lot.ask)
		var heard:=Deal.Device.listen(d,0)
		kinds[lot.fault]=heard.text
		if not s.bench.bought.has("radio"):
			check(Deal.buy(s)=="" and s.day.cash==cash-lot.ask,"不还价也可买")
			check(s.bench.rack.values()[0].tests.is_empty(),"没按试音不补记")
			s.day.day+=1
		else:
			rows[[lot.q,lot.fault]]=lot.ask
			if rows.size()==12: break
	check(kinds=={"speaker":"灯亮了，没动静","plug":"指示灯没亮","board":"试音响了两声"},"三种故障各有线索")
	check(rows.size()==12,"复购四档品质，每档都有三种故障")

func materials(s,need:Dictionary)->Array:
	var ids:=[]
	for kind in need:
		for n in need[kind]: ids.append(s.inv.add(kind,"bag",65,"备料"))
	return ids

func batch(s)->void:
	# 固定建造用料、上次营业日和晚间时刻。发条、批次、焊料和交易走实际结算。
	context(s,"normal")
	s.flow.flags.sale_days=2
	s.day.shop="closed"
	s.day.hour=18
	s.flow.acknowledged=s.day.day
	s.level=1
	s.feet=Vector2(1164,615)
	var f=s.facilities
	check(f.buy(s,"reclaim")=="","图纸")
	check(f.place(s,"reclaim",materials(s,Plans.PLANS.reclaim[3]),1164,1,1,false)=="","装台")
	if not f.units.has("unit_1"): return
	s.feet=Vector2(305,615)
	check(s.enter("trail")=="","去检票亭")
	var t=s.harbor.trail
	place("booth",t.SEGMENTS.booth.box,Sections.sections.booth.box)
	var it:Dictionary=s.inv.list_at(t.current().bin).front()
	check(it.kind=="spring" and s.inv.move(it.id,"bag")=="","检票亭原件入包")
	s.finish(true)
	check(s.inv.items[it.id].get("landed_from","")==t.SEGMENTS.booth.bin,"原发条过门")
	s.feet=Vector2(f.approach(f.units.unit_1),615)
	s.level=1
	check(f.fit_spring(s,"unit_1",f.spring_offer(s,"unit_1"))=="" and not s.inv.items.has(it.id),"原件装入")
	check(f.start(s,"unit_1","kits",materials(s,Plans.LINES.kits[0]))=="","投料")
	s.body.consume(100,1500)
	check(s.close_day()=="","过夜")
	s.feet=Vector2(f.approach(f.units.unit_1),615)
	s.level=1
	check(f.claim(s,"unit_1")=="" and s.inv.count_kind("kit")==3,"实际领三包")
	var lot:=Deal.lot(s)
	check(Deal.buy(s,lot,Deal.minimum(s,lot))=="","当天按货主底价购入")
	if not s.bench.rack: return
	var id:String=s.bench.rack.keys().front()
	welding(s,id)
	check(s.inv.count_kind("kit")==2,"焊一包还剩两包")
	await outlets(s,id)

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	var sample=opening(7)
	produce(sample,take_home(sample),false)
	quotes(sample)
	_machine_notes()
	for mode in ["normal","large","ink"]:
		var s=copy(sample)
		var id:=await inspect_lot(s,mode)
		check(id!="","有可用工位")
		if id!="": copy(s)
	await refusal(sample)
	await _faults(sample)
	_stale(sample)
	await batch(copy(sample))
	g.queue_free()
	await process_frame
	print("Radio deal ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<200))
