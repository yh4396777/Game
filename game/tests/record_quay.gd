extends "res://tests/record_handling.gd"
## 同一张唱片从店里带回磅房。出示、作证、交付和重播不能互相代办。
const PaperTable=preload("res://ui/record_tickets.gd")
const Scale=preload("res://ui/record_quay.gd")
const Story=preload("res://raid/record_story.gd")

func _return()->void:
	if desk.visible: desk.close()
	if s.away(): s.finish(true)
	await process_frame
	await _near("depot")
	settle(30)
	check(desk.surface is Scale,"听过以后要见到人，不能还在一叠纸上")
	if not desk.surface is Scale: return
	var shot_actor=desk.surface.stage
	check(shot_actor.actors.has("vic") and shot_actor.actors.has(desk.surface._person),"双方确实同框 "+mode)

func _find_item(id:String)->Vector2:
	var node=desk.surface
	if not node or id not in node.buttons:
		check(false,"没有 "+id+" 可用 "+str(desk.allowed))
		return Vector2(-50,-50)
	return node.buttons[id].get_global_rect().get_center()

func _inspect(id:String)->void:
	check(desk.controls.get_children().filter(func(node):return node is Button and node.text!="" and node.text!="×").is_empty(),"没有旧场次和试演菜单 "+id)
	await _photo(id)

func _reset()->void:
	g.command("new")
	g.focus_lost=false
	s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.inv.opening_kit=false
	s.day.day=9
	s.day.cash=1200
	s.flow.acknowledged=s.day.day
	g._apply_access({"large":mode=="large","ink":mode=="ink","quiet_motion":mode!="normal","show_keys":false})
	g.world.markers=false
	var r=s.records
	_near("ferry")
	key(KEY_ENTER)
	desk.close()
	s.finish(true)
	_near("depot")
	key(KEY_ENTER)
	key(KEY_ENTER)
	desk.close()
	s.finish(true)
	s.level=2
	s.feet=Vector2(820,465)
	check(r.in_hand(s) and r.ring(s),"取回原件后才能请师傅")
	check("司机那份呢" in r.listen(s,"seat","B","engineer"),"先在二楼听完片子")
	r.flags.date=true
	await _return()

func _offer()->void:
	var r=s.records
	var item:Dictionary=s.inv.items[r.serial].duplicate(true)
	check("show_record" in desk.allowed and "claim:gift" not in desk.allowed and "claim:receipt" not in desk.allowed and "claim:witness" not in desk.allowed,"只见在场的人与物")
	await _inspect("evidence")
	var sleeve:=_find_item("show_record")
	_swipe(sleeve,Vector2(440,80))
	check(not desk._shown_record and not r.route,"拖到空处不交片")
	_move(sleeve)
	_left_edge(sleeve,true)
	_move(sleeve.lerp(Scale.CUSTOMER.get_center(),.7),true)
	await _inspect("cross")
	_hide()
	_left_edge(Scale.CUSTOMER.get_center(),false)
	check(not desk._shown_record and not r.route and s.inv.items[r.serial]==item,"失焦不交片")
	_swipe(sleeve,Scale.CUSTOMER.get_center())
	check("claim:gift" in desk.allowed and s.inv.items[r.serial]==item and not r.route,"只把纸套递到眼前")
	await _inspect("held")
	key(KEY_ESCAPE)
	desk._act("claim:gift")
	check(not r.route and s.inv.items[r.serial]==item,"收回后旧确认无效")
	click(_find_item("show_receipt"))
	check("claim:receipt" in desk.allowed and not r.route,"见章还不是授权")
	await _inspect("permission")
	key(KEY_ESCAPE)
	desk._act("claim:receipt")
	check(not r.route,"取消签字")
	var receipt:=_find_item("show_receipt")
	_move(receipt)
	desk.surface.buttons.show_receipt.grab_focus()
	key(KEY_ENTER)
	_tap("claim:receipt")
	check(r.route=="receipt" and r.flags.has("license") and r.serial in s.inv.items and "touch_player" not in desk.allowed and not r.flags.has("meal_terms"),"署名只授权，不卖片、不提前托付下次的事")
	await _inspect("signed")

func _venue()->void:
	var r=s.records
	s.market.flags.canteen=true
	for i in 2: check(s.inv.add("meal","bag",70+i,"本店")!="","带饭")
	await _return()
	check("bring_meals" in desk.allowed and "touch_player" in desk.allowed and r.flags.has("meal_terms"),"有来源的两份饭和实际的唱机")
	await _inspect("choice")
	var places:Dictionary=desk.surface.stage.targets.duplicate()
	check(places.has("bar") and places.has("announcer"),"报幕人和老板同在桌边")
	var ids:Array=r._meals(s,true)
	click(_find_item("bring_meals"))
	await _inspect("meal-quote")
	key(KEY_ESCAPE)
	check(s.inv.items.has_all(ids) and not r.hosted,"收回两份")
	click(_find_item("bring_meals"))
	s.inv.items[ids[1]].personal=true
	desk._act("venue:rack")
	check(s.inv.items.has_all(ids) and not r.hosted,"临时换货后旧确认作废")
	desk.close()
	s.inv.items[ids[1]].erase("personal")
	key(KEY_E)
	click(_find_item("touch_player"))
	check(desk.surface.stage.targets==places,"转头问老板，两人没有换位")
	check("venue:bar" in desk.allowed and not r.flags.has("replay"),"看机器未广播")
	_tap("venue:bar")
	check(desk.sound.playing and not r.flags.has("asked") and not r.hosted,"未听完无人打听首版")
	check(is_instance_valid(desk.needle.caption) and desk.needle.caption.text=="","刚落针不预告第七份")
	key(KEY_ESCAPE)
	desk._act("venue:bar")
	check(not desk.visible and not desk.sound.playing and r.booked!=r.trip and s.inv.items.has_all(ids),"途中停播不占场次")
	key(KEY_E)
	if mode=="normal":
		click(_find_item("touch_player"))
		_tap("venue:bar")
		var deadline:=Time.get_ticks_msec()+15000
		var voice:=false
		var driver:=false
		while desk.needle.pending and Time.get_ticks_msec()<deadline:
			await process_frame
			if not desk.needle.pending or not is_instance_valid(desk.needle.caption): continue
			var words:String=desk.needle.caption.text
			if "司机" in words and not driver:
				driver=true
				check(voice and not r.flags.has("asked") and r.booked!=r.trip,"先有数饭盒声，司机那句还没播完")
				check(desk.surface.stage.targets==places and desk.surface.player.box.revolutions>0.,"转盘随声音走，没换站位")
				await _inspect("broadcast-voice")
			elif words in ["「一、二。」","「三、四。」","「五……六。」"]: voice=true
		check(driver and not is_instance_valid(desk.needle.caption),"磅房放的是同一段，收针同步收字幕")
		check(r.booked==r.trip and r.hosted=="bar" and r.flags.has("asked") and s.inv.items.has_all(ids),"听完才占今晚，饭还在")
		await _inspect("broadcast")
		_tap("reserve:rack")
		await _return()
		check("touch_player" not in desk.allowed and "bring_meals" in desk.allowed,"上一场放完，今晚只摆饭")
	for goods in s.run.encounter.freight(s): s.inv.remove(goods.id)
	desk.close()
	s.harbor.driver_found=false
	g._sync(true)
	key(KEY_E)
	check(r.at_scales(s) and desk.surface.stage.actors.has("xiaoman"),"轮渡交接完了，小满来桌边")
	_swipe(_find_item("bring_meals"),Scale.CUSTOMER.get_center())
	_tap("venue:rack")
	desk._act("venue:rack")
	check(r.hosted=="rack" and r.flags.has("request") and not s.inv.items.has(ids[0]) and not s.inv.items.has(ids[1]),"当面交出原来两份，重复无效")
	if mode=="normal": check(r.flags.has("replay") and r.at_scales(s),"前天放过片不妨碍今天小满取餐")
	await _inspect("given")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(r.dump()))
	var read:=Story.new()
	check(read.restore(saved,s) and read.hosted=="rack","读回真实场次")
	for mutation in ["remove","", "other"]:
		var bad:=saved.duplicate(true)
		if mutation=="remove": bad.erase("hosted")
		else: bad.hosted=mutation
		check(not Story.new().restore(bad,s),"本次场次不能从历史标记猜测 "+mutation)
	desk.close()
	s.finish(true)

func _witness()->void:
	s.market.flags.sent=true
	for goods in s.run.encounter.freight(s): s.inv.remove(goods.id)
	desk.close()
	g._sync(true)
	key(KEY_E)
	check(s.records.at_scales(s) and "ask_witness" in desk.allowed and "claim:witness" not in desk.allowed,"人到场才能问")
	await _inspect("witness")
	var standing:Dictionary=desk.surface.stage.targets.duplicate()
	click(_find_item("ask_witness"))
	check(desk.surface.stage.targets==standing,"小满开口时不跟报幕人换位置")
	await _inspect("answer")
	s.market.flags.sent=false
	desk._act("claim:witness")
	check(not s.records.route,"人走后不能代她作证")
	desk.close()
	s.market.flags.sent=true
	key(KEY_E)
	click(_find_item("ask_witness"))
	_tap("claim:witness")
	check(s.records.route=="witness" and s.records.at_scales(s) and not s.records.flags.has("license"),"小满当面签名不准播")
	desk.close()
	s.finish(true)

func _missing()->void:
	g.command("new")
	s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.inv.opening_kit=false
	s.day.day=9
	s.flow.acknowledged=9
	g._apply_access({"large":false,"ink":false,"quiet_motion":true,"show_keys":false})
	var r=s.records
	_near("depot")
	key(KEY_ENTER)
	desk.close()
	var original:String=r.serial
	s.finish(true)
	preload("res://raid/loot_cycles.gd")._clear(s,"manifest",12)
	s.day.day=12
	s.flow.acknowledged=s.day.day
	check(original!="" and r.custody=="lost" and not s.inv.items.has(original),"旧箱清轮没留下片子")
	_near("depot")
	key(KEY_ENTER)
	if not desk.surface is PaperTable:
		check(false,"无唱片时仍然看手里的票")
		return
	check(r.flags.has("stubs") and not r.flags.has("date") and not r.flags.has("heard") and desk.surface._stub,"手迹不能代看册子和听音乐")
	await _photo("stub")
	_move(Vector2(791,483))
	check(desk.surface._read_here().contains("司机"),"票根留了司机的饭")
	await _photo("stub-words")
	_move(Vector2.ZERO)
	check(not desk.surface._read_here(),"移开即收")
	await _return()
	check("show_receipt" not in desk.allowed and "claim:invite" not in desk.allowed and "show_record" not in desk.allowed,"只拿到票根，不给准播回条和私人试听")
	desk.close()
	s.finish(true)
	_near("ferry")
	check(not desk.surface._back and not r.flags.has("date"),"从未见过的值班簿仍是正面")
	key(KEY_ENTER)
	check(r.flags.has("date"),"亲手翻到最后一页")
	await _return()
	check("show_receipt" in desk.allowed and "claim:invite" not in desk.allowed,"读过轮渡簿才有盖章的回条")
	for a in s.run.patrols:
		if a.floor==2:
			a.gone=true
			a.delay=0.
	_tap("announce")
	check("claim:seal" in desk.allowed and "claim:contest" in desk.allowed and "claim:invite" not in desk.allowed,"报幕人已回到桌边，对证后可继续说话")
	await _photo("claim")
	desk.close()
	s.finish(true)

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	desk=g.record_desk
	for style in ["normal","large","ink"]:
		mode=style
		await _reset()
		if failed: break
		await _offer()
		if failed: break
		await _venue()
		if failed: break
	if not failed:
		mode="witness"
		await _reset()
		await _witness()
	if not failed:
		mode="missing"
		await _missing()
	g.queue_free()
	await create_timer(.28).timeout
	print("Record quay %d checks, %d failed"%[checks,failed])
	quit(int(failed>0))
