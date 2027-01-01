extends "res://tests/production_ui.gd"
## 键鼠在同一张补货牌上改件数。分别在按下、拖动、落笔和挂起时打断。
const Flow=preload("res://shop/production_flow.gd")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for mode in ["normal","large","ink"]:
		check(await _walk(mode),"补货牌全程 "+mode)
		check(await _different_bins(mode),"料样跟着实柜 "+mode)
		check(await _kits(mode),"不同缺量和并批 "+mode)
		check(_all_slips(mode),"全机位料样 "+mode)
		check(await _instant(mode),"即做和交货分开 "+mode)
	_coupon_and_ingredient()
	g.queue_free()
	await process_frame
	print("Stock slip ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<6000))

func _press(at:Vector2,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.pressed=down
	e.button_index=MOUSE_BUTTON_LEFT
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e,true)

func _pull(at:Vector2,by:Vector2)->void:
	_press(at,true)
	var e:=InputEventMouseMotion.new()
	e.position=at+by
	e.global_position=e.position
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	e.relative=by
	root.push_input(e,true)

func _look(kind:String)->void:
	var c=g.panel.card
	var e:=InputEventMouseMotion.new()
	e.position=c.global_position+(c._samples[kind].art.get_center() if kind else c._stock.get_rect().get_center())
	e.global_position=e.position
	root.push_input(e,true)

func _check_samples(q:Dictionary,short:Dictionary,tag:String)->void:
	var c=g.panel.card
	var need:Dictionary=C.machine_recipe(g.s.facilities.units[c._id],q.line,q.lots).need
	check(c._samples.size()==need.size(),tag+" 每种只摆一件样品")
	var occupied:=[]
	for key in need:
		var piece=c._samples[key]
		var label:String=C.material_name(g.s.inv,key)
		check(piece.used==need[key] and piece.available==q.usable[key],tag+" 只认报价 "+key)
		check(piece.caption.text=="%s ×%d"%[label,need[key]],tag+" 当次投入 "+key)
		check(piece.shortage.text==("缺 %d"%short[key] if short.has(key) else ""),tag+" 按件数算缺口 "+key)
		var spoken:="%s需 %d，可用 %d"%[label,need[key],q.usable[key]]
		if short.has(key): spoken+="，缺 %d"%short[key]
		check(spoken in c._offer.accessibility_description,tag+" 挂牌时能读出 "+key)
		for rect in occupied: check(not rect.intersects(piece.art),tag+" 实物间距 "+key)
		occupied.append(piece.art)
		check(not piece.art.intersects(piece.caption.get_rect()) and (not piece.shortage.text or not piece.art.intersects(piece.shortage.get_rect())),tag+" 料样和字分开 "+key)
	_fit(tag)

func _all_slips(mode:String)->bool:
	# 这里只验整本配方的换样、热区和字宽。手做、领货与重新报价在独立用例里走。
	var tested:=0
	for plan in C.PLANS:
		var lines:=C.lines_for(plan,3).filter(func(line):return Flow.eligible({"plan":plan,"tier":3},line))
		if not lines: continue
		_reset()
		g._apply_access({"show_keys":false,"large":mode=="large","ink":mode=="ink","quiet_motion":true})
		var f=g.s.facilities
		var id:=_build_at(plan,1164)
		f.units[id].tier=3
		for line in lines: f.production.train(id,f.units[id],line)
		g.s.power.energy=1
		g.show_page("facilities","use:"+id)
		hit("facility/auto_open:"+id)
		for i in lines.size():
			if i: hit("facility/recipe:"+id+":1")
			var q:=_offer()
			if not q or q.line!=lines[i-1] or q.target or _shows("可用"): return false
			_number(q.amount)
			q=_offer()
			var spec:=C.machine_recipe(f.units[id],q.line)
			_look(spec.need.keys().back())
			check(_shows("可用"),"换样后指向本方案的实料 "+q.line)
			_check_samples(q,spec.need,plan+" "+q.line+" "+mode)
			tested+=1
	print("Stock slip layouts ",mode," ",tested)
	return tested>30

func _different_bins(mode:String)->bool:
	_reset()
	g._apply_access({"show_keys":false,"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	g.world.markers=false
	var s=g.s
	var f=s.facilities
	var id:=_build_at("mill",1164)
	var cabinet:=_build_at("locker",753,2)
	_at(1164)
	f.units[id].tier=3
	var need:Dictionary=C.LINES.glass_ship[0]
	check(f.start(s,id,"glass_ship",supply(need))=="","手做瓶中船 "+mode)
	for night in C.LINES.glass_ship[2]:
		s.day.day+=1
		f.next_day(s,"晴天")
	g.show_page("facilities","use:"+id)
	hit("facility/claim:"+id)
	s.power.energy=0
	var parts:={}
	for kind in need: parts[kind]=s.inv.add(kind,"kitchen",60,"老街")
	for kind in ["lens","bottle"]: s.inv.items[parts[kind]].marked=true
	var other:String=s.inv.add("lens",cabinet,60,"老街")
	for n in 10: check(s.inv.add("lens",cabinet,60,"老街")!="","另一柜只存玻璃片")
	var coupon:String=s.inv.add("energy","kitchen",60,"老街")
	check(not parts.values().has("") and other!="" and coupon!="","两只柜都备料")
	var open:="facility/auto_open:"+id
	var set_rule:="facility/auto_set:"+id
	var fuel:="facility/refuel:"+id
	hit(open)
	var c=g.panel.card
	check(c._field.text=="" and _offer().target==0 and c._offer.disabled and _shows("缺 1 点储能"),"没写数字也能看出一批缺什么")
	var gaps:={"lens":1,"bottle":1}
	_check_samples(_offer(),gaps,"空白 "+mode)
	var before:Dictionary=_offer().duplicate(true)
	key(KEY_3)
	_look("lens")
	check(c._samples.lens.reading.text=="可用 0" and not c._samples.cloth.reading.text,"只看指到的那件")
	check(c.editing() and c._editor.has_focus() and c._editor.text=="3" and _offer()==before,"指着料样不抢手写焦点、不落笔")
	_check_samples(c._offer.get_meta("ink_quote"),gaps,"边写边看 "+mode)
	await _picture("slip-inspect-"+mode)
	_look("wood")
	check(c._samples.wood.reading.text=="可用 1" and not c._samples.lens.reading.text,"移到下一件不留字")
	_look("")
	check(not _shows("可用"),"移开恢复纸面")
	key(KEY_ENTER)
	check(_offer().target==3 and _shows("缺 1 点储能") and not _offer().ready and _has("auto_set:"+id),"缺电不挡住两个缺口，仍能先挂")
	_check_samples(_offer(),gaps,"欠电 "+mode)
	await _picture("slip-gaps-"+mode)
	_look("bottle")
	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not _shows("可用") and _offer().target==3 and not f.units[id].batch,"失焦收起余数，不开工")
	hit(fuel)
	check(_offer().refuel and not _offer().ready and not _shows("先兑") and _shows("留着要用"),"缺料时只授权，留用原因还在")
	_check_samples(_offer(),gaps,"准许兑券 "+mode)
	hit("facility/bin:"+id+":1")
	check(_offer().bin==cabinet and _offer().target==3 and not _offer().refuel and not _has("refuel:"+id),"换柜留手写目标，清掉原柜授权")
	_look("lens")
	check(_shows("可用 11"),"可用数取自新柜，能读两位数")
	_check_samples(_offer(),{"wood":1,"bottle":1,"cloth":1},"另一柜 "+mode)
	await _picture("slip-bin-"+mode)
	hit("facility/bin:"+id+":1")
	hit(set_rule)
	hit(open)
	check(_offer().active and not _offer().ready and not g.panel.card.editing() and not f.units[id].batch and _shows("摘牌后"),"重访能查看等料中的牌")
	_check_samples(_offer(),gaps,"等料复访 "+mode)
	await _picture("slip-wait-"+mode)
	hit("facility/auto_stop:"+id)
	check(s.power.energy==0 and s.inv.items.has(coupon) and parts.values().all(func(uid):return s.inv.items.has(uid)),"仅查看、挂牌等料、摘牌不兑券不投料")
	s.inv.items[parts.lens].erase("marked")
	hit(open)
	_number(3)
	hit(fuel)
	_check_samples(_offer(),{"bottle":1},"还缺空瓶 "+mode)
	s.inv.items[parts.bottle].erase("marked")
	hit(set_rule)
	check(not f.auto_info(s,id).active and _offer().ready and _shows("先兑 1 张能源券") and s.inv.items.has(coupon),"添齐材料也需重新看过实价再签")
	check(_shows("预计 2 天后完成") and not _shows("入柜"),"只能估完工，不能承诺占好柜位")
	_check_samples(_offer(),{},"料齐 "+mode)
	var before_swap:Dictionary=_offer().duplicate(true)
	s.inv.remove(parts.bottle)
	parts.bottle=s.inv.add("bottle","kitchen",60,"老街")
	hit(set_rule)
	check(not f.auto_info(s,id).active and not f.units[id].batch and s.inv.items.has(coupon) and s.power.energy==0,"同款同量换原件，第一次落印不能兑券开工")
	check(_offer().usable==before_swap.usable and _offer().inputs!=before_swap.inputs and parts.bottle in _offer().inputs,"新报价只认换过的空瓶")
	hit(set_rule)
	check(f.units[id].batch.get("line")=="glass_ship" and s.power.energy==4 and not s.inv.items.has(coupon) and s.inv.items.has(other),"开机只兑一张，另柜原件不动")
	check(parts.values().all(func(uid):return not s.inv.items.has(uid)),"只投本柜报价过的四个原件")
	hit(open)
	check(_offer().active and _shows("摘牌不退料") and not g.panel.card._samples.wood.caption.text and not g.panel.card._energy.text,"开工后不把已投的料误报成缺货")
	key(KEY_ESCAPE)
	for i in C.KITCHEN_SIZE.x*C.KITCHEN_SIZE.y:
		if s.inv.add("screw","kitchen",60,"老街")=="": break
	for night in C.LINES.glass_ship[2]:
		s.day.day+=1
		f.next_day(s,"晴天")
	g.show_page("facilities","use:"+id)
	hit(open)
	check(_offer().active and _shows("成品留在托盘里") and not _shows("入柜") and _offer().stock==0,"开机后装满柜，做好只留原托盘")
	_fit("满柜 "+mode)
	await _picture("slip-tray-"+mode)
	return true

func _instant(mode:String)->bool:
	_reset()
	g._apply_access({"show_keys":false,"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	g.world.markers=false
	var s=g.s
	var f=s.facilities
	var id:=_build_at("packer",1164)
	var need:Dictionary=C.LINES.pack[0]
	check(f.start(s,id,"pack",supply(need))=="" and f.claim(s,id)=="","手做和领货都在当天")
	s.power.energy=1
	for key in need: check(s.inv.add(key,"kitchen",60,"老街")!="","备好包装料")
	g.show_page("facilities","use:"+id)
	hit("facility/auto_open:"+id)
	_number(4)
	check(_offer().ready and _shows("当场做好") and _shows("现在做 4 件") and not _shows("明早") and not _shows("入柜"),"即时完工不承诺次日入柜")
	_check_samples(_offer(),{},"即时做好 "+mode)
	await _picture("slip-pack-"+mode)
	hit("facility/auto_set:"+id)
	check(f.units[id].batch and not f.units[id].batch.left and s.power.energy==0 and f.auto_info(s,id).stock==0,"当场做好，并未直接入柜")
	return true

func _kits(mode:String)->bool:
	_reset()
	g._apply_access({"show_keys":false,"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	g.world.markers=false
	var s=g.s
	var f=s.facilities
	var id:=_build_at("reclaim",1164)
	f.units[id].tier=3
	check(f.start(s,id,"kits",supply(C.LINES.kits[0]))=="","亲手配好工具包")
	s.day.day+=1
	f.next_day(s,"晴天")
	g.show_page("facilities","use:"+id)
	hit("facility/claim:"+id)
	s.power.energy=0
	check(s.inv.add("cloth","kitchen",60,"老街")!="","备布")
	hit("facility/auto_open:"+id)
	_number(6)
	_check_samples(_offer(),{"screw":2,"wire":1},"一批差两枚 "+mode)
	await _picture("slip-trio-"+mode)
	check(s.inv.add("screw","kitchen",60,"老街")!="","补一枚")
	hit("facility/auto_set:"+id)
	check(not _offer().active and not _offer().ready and not f.units[id].batch,"缺电期间添料也要重看")
	_check_samples(_offer(),{"screw":1,"wire":1},"还差一枚 "+mode)
	g.step(4.)
	for key in ["screw","screw","screw","screw","wire","wire","wire","cloth","cloth"]:
		check(s.inv.add(key,"kitchen",60,"老街")!="","再备料 "+key)
	s.power.energy=1
	g.show_page("facilities",g.panel.arg)
	check(_offer().lots==2 and _offer().ready and _shows("现在做 4 件") and _shows("预计明早完成") and not _shows("可用"),"五枚螺丝，只开两批")
	_look("screw")
	check(g.panel.card._samples.screw.reading.text=="可用 5" and _shows("×4"),"可用五枚、本次投入四枚")
	_check_samples(_offer(),{},"实投两批 "+mode)
	await _picture("slip-lots-"+mode)
	key(KEY_ESCAPE)
	check(s.power.energy==1 and not f.auto_info(s,id).active,"看完反悔不扣费")
	return true

func _walk(mode:String)->bool:
	_reset()
	g._apply_access({"show_keys":false,"large":mode=="large","ink":mode=="ink","quiet_motion":true})
	g.world.markers=false
	var s=g.s
	var f=s.facilities
	var id:=_build_at("stove",1164)
	_build_at("locker",753,2)
	_at(1164)
	var open:="facility/auto_open:"+id
	var start:="facility/auto_set:"+id
	var use:="use:"+id
	s.power.energy=5
	check(f.start(s,id,"bread",supply(C.LINES.bread[0]))=="","亲手投料")
	s.day.day+=1
	f.next_day(s,"晴天")
	check(f.claim(s,id)=="","亲手领出面包")
	s.power.energy=4
	var grain:=[]
	for i in 4: grain.append(s.inv.add("grain","kitchen",65,"轮渡"))
	check(not grain.has(""),"备好两批料")
	check(s.inv.add("bread","kitchen",70,"早班")!="","柜里原有一只")
	g.show_page("facilities",use)
	hit(open)
	var c=g.panel.card
	var at:Vector2=c._field.get_global_rect().get_center()
	var seal:Vector2=c._offer.get_global_rect().get_center()
	var off:=Vector2(25,20)
	check(_offer().target==0 and _offer().stock==1 and c._offer.disabled,"首次不代填数量")
	_fit("blank "+mode)
	await _picture("slip-"+mode+"-blank")
	click(at)
	check(c.editing() and c._editor.active,"点空白能直接写")
	key(KEY_ENTER)
	check(not c.editing() and _offer().target==0 and not _offer().active,"空白回车不签单")
	_press(at,true)
	key(KEY_ESCAPE)
	_press(at,false)
	check(g.panel.arg.begins_with("auto:") and not c.editing() and _offer().target==0,"按住未拖就取消")
	var delta:=Vector2(50,0)
	for how in ["escape","right","focus","outside"]:
		_pull(at,delta)
		check(c.editing() and c._field.text=="5" and _offer().target==0,"松手前份数只做预览 "+how)
		g.command(start)
		check(not f.auto_info(s,id).active,"拖动时旧指令无效")
		if how=="escape": key(KEY_ESCAPE)
		if how=="right": click(at,MOUSE_BUTTON_RIGHT)
		if how=="focus": root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		_press(off if how=="outside" else at+delta,false)
		check(g.panel.card==c and not c.editing() and _offer().target==0 and not c._field.text,"取消后恢复 "+how)
		check(not c._field.is_pressed() and not c._offer.is_pressed(),"按键不滞留 "+how)
	_pull(at,delta)
	_press(at+delta,false)
	check(_offer().target==5 and not c.editing() and not c._offer.disabled,"拖到五件松开后留底")
	_number(2)
	check(_shows("再用掉 1 件") and not c._samples.grain.caption.text and not c._energy.text,"柜存只差一件，不开整炉就不报缺料")
	_number(5)
	click(at,MOUSE_BUTTON_WHEEL_UP)
	check(_offer().target==6,"向上滚一件")
	click(at,MOUSE_BUTTON_WHEEL_DOWN)
	check(_offer().target==5,"向下滚一件")
	click(at)
	key(KEY_KP_1)
	key(KEY_1)
	check(c.editing() and c._editor.text=="11" and not c._offer.disabled,"新数替代旧数，挂单红印随件数变化")
	root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not c.editing() and _offer().target==5,"失焦恢复五件")
	key(KEY_9)
	key(KEY_9)
	click(seal)
	check(c.editing() and c._offer.disabled and not _offer().active,"溢出不签")
	await _picture("slip-"+mode+"-blocked")
	key(KEY_KP_5)
	check(c.editing() and c._editor.text=="5","整段重写")
	click(c._cancel.get_global_rect().get_center())
	check(g.panel.arg==use and not f.auto_info(s,id).active and s.power.energy==4,"写到一半放下，留在设备")
	hit(open)
	c=g.panel.card
	check(_offer().target==0,"重访未保存的牌仍是空白")
	key(KEY_5)
	var over:=InputEventMouseMotion.new()
	over.position=seal
	over.global_position=seal
	root.push_input(over,true)
	check(c.editing() and c._editor.has_focus() and c._editor.text=="5","移到印章上不会抢走落笔焦点")
	_fit("write "+mode)
	await _picture("slip-"+mode+"-write")
	for uid in grain: s.inv.items[uid].marked=true
	click(seal)
	check(not f.auto_info(s,id).active and s.power.energy==4 and not f.units[id].batch,"预览后有人留货，第一次落印不能按旧价开工")
	check(not c.editing() and _offer().target==5 and not _offer().ready and c._result.text!="","原地显示变化")
	for uid in grain: s.inv.items[uid].marked=false
	hit(start)
	check(not f.auto_info(s,id).active and _offer().ready and s.power.energy==4,"撤销留货也要核对变化")
	key(KEY_KP_5)
	click(seal)
	g.command(start)
	check(f.auto_info(s,id).active and s.power.energy==3 and f.units[id].batch and s.inv.count_kind("grain")==2,"只点一次印，开一批，只扣一次")
	hit(open)
	_fit("active "+mode)
	await _picture("slip-"+mode+"-active")
	key(KEY_7)
	check(_offer().active and _offer().target==5 and not _has("write:"+id),"已挂牌不会误改")
	key(KEY_ESCAPE)
	for night in 2:
		s.day.day+=1
		f.next_day(s,"晴天")
	g.show_page("facilities",use)
	hit(open)
	check(_offer().stock==5 and s.power.energy==2 and not f.units[id].batch,"已有一件再补两批，停在五件")
	hit("facility/auto_stop:"+id)
	hit(open)
	check(_offer().stock==5 and _offer().target==0 and not _offer().active,"摘下后重访，货和空白牌都在")
	click(off)
	check(g.panel.arg==use and not f.auto_info(s,id).active,"纸外放下")
	return true

func _coupon_and_ingredient()->void:
	_reset()
	var s=g.s
	var f=s.facilities
	var id:=_build_at("distiller",1164)
	_at(1164)
	s.power.energy=5
	check(f.start(s,id,"distill",supply(C.LINES.distill[0]))=="","蒸馏")
	s.day.day+=1
	f.next_day(s,"晴天")
	check(f.claim(s,id)=="","取水")
	s.power.energy=0
	for kind in ["energy","raw","raw"]: check(s.inv.add(kind,"kitchen",65,"轮渡")!="","备好蒸馏料")
	g.show_page("facilities","use:"+id)
	hit("facility/auto_open:"+id)
	_number(3)
	check(not _has("refuel:"+id) and not _offer().voucher,"配方的券没有第二个用途")
	_look("energy")
	check(_shows("可用 1") and _shows("缺 1 点储能"),"实料够了，机器仍缺电")
	_check_samples(_offer(),{},"配方里的能源券")
	check(s.inv.add("energy","kitchen",65,"轮渡")!="","另备供电券")
	g.show_page("facilities",g.panel.arg)
	check(_offer().voucher and _has("refuel:"+id),"多出的券可明确授权")
	hit("facility/refuel:"+id)
	check(_offer().coupon!="" and _offer().coupon not in _offer().inputs and _offer().ready,"供电和投料用不同原件")
	hit("facility/auto_set:"+id)
	check(f.auto_info(s,id).active and s.power.energy==4 and not s.inv.list_at("kitchen").any(func(it):return it.kind=="energy"),"投一张券，兑一张券")
