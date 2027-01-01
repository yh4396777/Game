extends "res://tests/till_view.gd"
## 从收银台接待第一位客人。镜头键、鼠标和手柄不产生回答、买卖或通关标记。
const Band=preload("res://ui/dialogue_band.gd")
const Read=preload("res://ui/reading.gd")
const T=preload("res://ui/theme.gd")
const Copy=preload("res://tests/visible_copy.gd")

func _lens(input:String,down:bool)->void:
	var event:InputEvent
	if input=="key":
		var k:=InputEventKey.new()
		k.keycode=KEY_C
		k.physical_keycode=KEY_C
		k.pressed=down
		event=k
	elif input=="pad":
		var j:=InputEventJoypadButton.new()
		j.button_index=JOY_BUTTON_RIGHT_STICK
		j.pressed=down
		event=j
	else:
		var m:=InputEventMouseButton.new()
		m.position=Vector2(640,277)
		m.global_position=m.position
		m.button_index=MOUSE_BUTTON_MIDDLE if input=="middle" else MOUSE_BUTTON_RIGHT
		m.pressed=down
		event=m
	root.push_input(event,true)

func _words(mode:String)->void:
	for phrase in ["你在等谁？","这瓶水，是给老梁的。明天你也在？","先回店，问问他上次那一船货是从哪儿来的。那里还能去吗？","雨歇了……我在门外等你。","我带了 1,200 G。能把另一份也留到明早吗？"]:
		var lines:=Read.speech(phrase,T.px(T.SPEECH))
		check("".join(lines)==phrase,mode+" 断句不吞字")
		for line in lines:
			check(T.story().get_string_size(line,0,-1,T.px(T.SPEECH)).x<=Band.measure(),mode+" 对白宽度 "+line)
			check(not line.left(1) in "，。：、？！“”》」",mode+" 行首不落单标点")
		if phrase.contains("1,200 G"): check("1,200 G" in "\n".join(lines),mode+" 钱数不拆行")

func _whole(flow:Control,mode:String)->void:
	check(g.panel._slip.position.y>=Band.TOP,mode+" 不盖住台面")
	check(flow._body.text.count("\n")<=1,mode+" 同时最多两行台词")
	var area:Rect2=flow._clip.get_global_rect()
	check(area.end.y<=Band.EDGE and area.position.y>=Band.TOP,mode+" 回答在下沿")
	for b in flow._buttons:
		var r:Rect2=b.get_global_rect()
		check(not area.intersects(r) or area.encloses(r),mode+" 每次只露完整回答 "+b.accessibility_name)
	check(area.encloses(flow._buttons[flow.focus].get_global_rect()),mode+" 选中的整行可见")

func _inspection(mode:String)->void:
	var p=g.panel
	var s=g.s
	var proof:=_open_shop()
	var inv:Dictionary=s.inv.dump().duplicate(true)
	var day:=int(s.day.day)
	var money:=int(s.day.cash)
	click(g.world.closeup._pins.till)
	_frames(78)
	if p.page!="dialog" or not p._speech:
		check(false,mode+" 在店内实际走到裁缝跟前")
		return
	var visitor:String=s.trade.visit_key()
	check(p._speech.get_theme_font_size("font_size")==T.px(T.SPEECH),mode+" 开口字号")
	var greeting:String=p._speech.text
	await shot(mode+"-first")
	click(Vector2(660,288))
	click(Vector2(1150,p._slip.get_center().y))
	check(not p._responses and p._speech.text==greeting,mode+" 右边桌面不归字幕")
	g._use_held=KEY_E
	_lens("middle",true)
	var released:=InputEventKey.new()
	released.keycode=KEY_E
	released.physical_keycode=KEY_E
	released.pressed=false
	root.push_input(released,true)
	check(g._use_held==0 and p.look.active(),mode+" 看人时也允许松掉开门键")
	_lens("middle",false)
	check(not p._responses and p._speech and p._speech.text==greeting,mode+" 点人不代听、代答")
	for source in ["middle","key","pad","right"]:
		_lens(source,true)
		check(p.look.active() and not p.card.visible and p.visible,mode+" 看清客人 "+source)
		key(KEY_SPACE)
		key(KEY_E)
		key(KEY_2)
		key(KEY_TAB)
		click(Vector2(451,800))
		g.command("dismiss")
		check(p.page=="dialog" and visitor==s.trade.visit_key() and not p._responses,mode+" 看人时按键不推进")
		if source=="key": await shot(mode+"-clear")
		_lens(source,false)
		check(not p.look.active() and p.card.visible and not p._responses and p._speech.text==greeting,mode+" 松开回到同一句")
	# 说话时拉开抽屉，只能动眼前的东西。
	var tools=p.counter_tools
	check(tools!=null and tools._spots.has("drawer"),mode+" 抽屉没有被对白挡住")
	if tools==null: return
	click(tools._spots.drawer.get_center())
	check(tools._opened and not p.card.visible,mode+" 说话时就可以拉抽屉")
	key(KEY_2)
	check(tools.mode=="paper" and p.page=="dialog",mode+" 看存根不接话")
	await shot(mode+"-paper")
	check("还没开单" in tools.accessibility_description and tools._sheets.size()==1,mode+" 抽屉里的空页也能读")
	key(KEY_ESCAPE)
	var entries:=["甜面包","甲板灯","李师傅的唱机转轴","码头南侧的修表摊","舷梯铜铃","旧港七号仓 · 黄铜闹钟","阿莫斯 · 手提收音机","旧街摊","雨衣","暖水瓶","瓶中船","白塔礁泊位费"]
	for i in entries.size():
		check(s.day.post(-15 if i==11 else 450+i,"零售",entries[i]),mode+" 有单可查")
	var cash:int=s.day.cash
	key(KEY_2)
	check(tools.mode=="paper" and tools._sheets.size()>=3 and "白塔礁" in tools.accessibility_description and "−15" in tools.accessibility_description,mode+" 看最新单、有收有付")
	var line_count:=0
	for group in tools._sheets:
		for row in group:
			for text in row.text:
				check(T.print_face().get_string_size(text,0,-1,T.px(T.BODY)).x<=row.width+1,mode+" 货名不碰金额")
			check(row.y+row.height<=tools.Stubs.BOTTOM,mode+" 整笔换页")
			line_count+=1
	check(line_count==entries.size(),mode+" 完整开单笔数")
	await shot(mode+"-paper-full")
	click(tools.Stubs.BOX.get_center(),MOUSE_BUTTON_WHEEL_DOWN)
	check(tools._page==1,mode+" 往下翻一张")
	key(KEY_LEFT)
	check(tools._page==0,mode+" 往前一张")
	var middle:Vector2=tools.Stubs.BOX.get_center()
	_pointer(middle+Vector2(80,0),true)
	_pointer(middle-Vector2(80,0),false)
	check(tools._page==1,mode+" 往左拖翻过去")
	for n in 4: key(KEY_RIGHT)
	check("甜面包" in tools.accessibility_description and s.day.cash==cash,mode+" 最早一张不重扣")
	key(KEY_ESCAPE)
	s.day.cash=money
	s.day.receipts.clear()
	key(KEY_ESCAPE)
	check(p.card.visible and not p._responses and p._speech.text==greeting,mode+" 合上抽屉回到问句")
	key(KEY_B)
	check(p.page=="pack" and not p.get_meta("counter_speech",{}).is_empty(),mode+" 招呼没说完可以看包")
	if p.page!="pack": return
	await shot(mode+"-bag")
	key(KEY_TAB)
	check(p.page=="dialog" and p._speech and p._speech.text==greeting and not p._responses,mode+" 看完包不重开一场对话")
	click(p._slip.get_center())
	if not _standing("tailor"): return
	var flow=p._flow
	_whole(flow,mode)
	var index:=mini(1,flow._buttons.size()-1)
	flow._buttons[index].grab_focus()
	var saved:Dictionary=flow.bookmark()
	var row:Vector2=flow._buttons[0].get_global_rect().get_center()
	var before:Dictionary=s.market.flags.duplicate(true)
	await shot(mode+"-answers")
	check(not KEY_C in p.shortcuts and not "close_early" in p.shortcuts.values(),mode+" 回答里没有打烊")
	_lens("key",true)
	key(KEY_1)
	click(row)
	g.command("close_early")
	g.command("goods")
	_lens("key",false)
	check(p.page=="dialog" and is_same(flow,p._flow) and flow.bookmark()==saved and flow._buttons[index].has_focus(),mode+" 看现场不重建回答也不丢焦点")
	key(KEY_TAB)
	key(KEY_B)
	check(p.page=="dialog" and p._flow and p._flow.bookmark()==saved,mode+" 看包返回同一条回答")
	_lens("middle",true)
	g._background(true)
	g._background(false)
	if p.page=="pause": key(KEY_ESCAPE)
	_lens("middle",false)
	check(not p.look.active() and p.page=="dialog" and p.card.visible and p._flow and p._flow.focus==index,mode+" 失焦后没留隐形按钮")
	check(s.inv.dump()==inv and s.inv.items.has(proof) and s.day.cash==money and day==s.day.day and s.market.flags==before and s.trade.visit_key()==visitor,mode+" 实物、来客、现金、承诺不变")
	key(KEY_ESCAPE)
	_frames(40)
	check(not p.visible and not s.trade.serving and s.day.shop=="open",mode+" 退出对话，买卖没有关门")
	var x:=float(s.feet.x)
	for n in 14: g.step(1./60.,-1.)
	check(absf(s.feet.x-x)>1.,mode+" 退开后可以走动")

func _overflow(mode:String)->void:
	var p=g.panel
	p.clear()
	p.page="talk"
	p.show()
	p._area(0,0,1600,900)
	p._remembered.clear()
	p._preferred.clear()
	var body:="我约了老梁，桥头等他。他只托人捎来一封信。信封上写着上次送货的地址，里面却什么也没有。老梁从不这么寄信的。我绕了三趟，到天黑也没等着他。你见过他吗？"
	var lines:=["我得先回铺子拿那封旧信，今天夜里过桥，你跟我一块儿去吗？","衣服先给我看看。","我去一趟。","你等一会儿。","就在这儿等。","我记住了。","下回吧。"]
	p._answers(body,lines,["back","back","back","back","back","back","back"],[{"voice":"guest","body":"他一早就走了。"}])
	var flow=p._flow
	var n:=0
	while flow.reading and n<16:
		var cursor:int=flow._cursor
		click(Vector2(640,257))
		check(cursor==flow._cursor,mode+" 长话点空白不跳段")
		click(flow._body.get_global_rect().get_center())
		n+=1
	check(not flow.reading and n>0,mode+" 按句读完才能选")
	var pos:Vector2=flow._body.get_global_rect().get_center()
	_pointer(pos,true)
	for i in 4:
		var move:=InputEventMouseMotion.new()
		move.relative=Vector2(1,-1)
		move.position=pos+Vector2(i+1,-i-1)
		move.global_position=move.position
		root.push_input(move,true)
	_pointer(pos+Vector2(4,-4),false)
	check(flow._start==0 and not flow.reviewing,mode+" 轻微手抖不翻整条回答")
	for i in 7:
		_whole(flow,mode)
		if i in [0,6]: await shot(mode+("-scroll" if i==0 else "-last"))
		if i<6: key(KEY_DOWN)
	for i in 6:
		click(Vector2(676,730),MOUSE_BUTTON_WHEEL_UP)
		if not flow.reviewing: _whole(flow,mode)
	key(KEY_PAGEUP)
	check(flow.reviewing,mode+" 可回看")
	_lens("key",true)
	check(p.look.active() and not flow.is_visible_in_tree(),mode+" 回看时也能抬头")
	key(KEY_ENTER)
	_lens("key",false)
	check(flow.reviewing,mode+" 问句仍在")
	key(KEY_ESCAPE)
	_whole(flow,mode)
	check(Copy.leak(p)=="",mode+" 回看与长话无内部信息")

func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	for style in ["normal","large","ink","no-keys"]:
		g.command("new")
		g._apply_access({"large":style=="large","ink":style=="ink","show_keys":style!="no-keys","quiet_motion":true,"instant":true})
		g.panel.instant=true
		g.world.markers=false
		await _inspection(style)
		await _overflow(style)
		g.panel.clear()
		await process_frame
	g.queue_free()
	await process_frame
	print("Dialogue space ",checks," checks, ",errors," failed")
	quit(int(errors!=0))
