extends "res://tests/report_recovery.gd"
## 同一份打烊账，核对抽出一半、失焦、读档、纸面落印和键盘收单。
const T=preload("res://ui/theme.gd")
const Roll=preload("res://ui/closing_roll.gd")
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	super.check(ok,msg)

func mouse(at:Vector2,down:bool,which:=MOUSE_BUTTON_LEFT)->void:
	var e:=InputEventMouseButton.new()
	e.pressed=down
	e.position=at
	e.global_position=at
	e.button_index=which
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down and which==MOUSE_BUTTON_LEFT else 0
	root.push_input(e,true)

func move(at:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func run()->void:
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for mode in ["normal","large","ink","full"]:
		check(await _evening(mode),"打烊收据 "+mode)
	g.queue_free()
	await process_frame
	print("Closing roll ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<120))

func _evening(mode:String)->bool:
	g.command("new")
	g.panel.clear()
	var large:=mode in ["large","full"]
	g._apply_access({"large":large,"ink":mode in ["ink","full"],"show_keys":false,"quiet_motion":mode!="ink"})
	g.world.markers=false
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=3
	s.inv.opening_kit=false
	s.day.day=4
	s.day.shop="closed"
	s.day.cash=100
	s.market.day_start=100
	s.day.post(-9,"采购","面粉")
	s.day.post(52,"零售","热面包","bread",2)
	s.flow.close(s)
	g._sync(true)
	if mode=="full":
		# 只加大显示样本，账外不结算这份排版样单。
		var sample:Dictionary=s.flow.report
		sample.rows["商品销售"]=213552
		sample.rows["订单收入"]=348521
		sample.arrived=17
		sample.count=15
		sample.units=28
		sample.completed=4
		sample.cash=995045
	g.show_page("report")
	report("初访")
	var roll=g.panel.card
	check(roll is Roll and g.panel._choices.size()==1,"一张账单，一个收起键")
	var found:=false
	for child in roll.get_children():
		if child is Label:
			if "现有现金" in child.text: found=true
			var face:Font=child.get_theme_font("font")
			var px:int=child.get_theme_font_size("font_size")
			var words:Vector2=face.get_string_size(child.text,0,-1,px)
			check(child.size.x>=words.x-1 and child.size.y>=px and not child.clip_text,mode+" "+child.text+" 不截字")
			check(Rect2(Vector2.ZERO,roll.size).encloses(child.get_rect()),"内容在纸上 "+child.text)
			check(not child.get_global_rect().intersects(button("ack").get_global_rect()),"不压印章 "+child.text)
	check(found and Rect2(25,24,1550,852).encloses(roll.get_global_rect()),"现金可读")
	await shot("roll-"+mode)
	if mode=="full":
		g.panel.clear()
		return true
	var start:Vector2=roll.get_global_rect().get_center()
	var origin:Vector2=roll.position
	var pull:=start+Vector2(6,119)
	for why in ["partial","escape","right","lost","sideways"]:
		mouse(start,true)
		move(pull if why!="partial" else start+Vector2(0,44))
		check(roll.position.y>origin.y and roll.harbor_pointer()==Input.CURSOR_DRAG,"纸跟手 "+why)
		if why=="partial" and mode=="normal": await shot("roll-pull")
		if why=="escape": escape()
		if why=="right":
			mouse(pull,true,MOUSE_BUTTON_RIGHT)
			mouse(pull,false,MOUSE_BUTTON_RIGHT)
		if why=="lost": root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		mouse(start+Vector2(0,44) if why=="partial" else (pull+Vector2(516,1) if why=="sideways" else pull),false)
		if mode=="ink": await create_timer(.22).timeout
		report("半途松开 "+why)
		check(roll.position.is_equal_approx(origin) and s.day.cash==143,"抽纸不改账，原位放回 "+why)
	var ledger:Dictionary=s.flow.report.duplicate(true)
	check(ledger.cash==143,"已入账")
	if mode=="normal":
		mouse(start,true)
		move(pull)
		mouse(pull,false)
		mouse(pull,false)
	elif mode=="large":
		for state in [true,false]:
			var e:=InputEventKey.new()
			e.keycode=KEY_ENTER
			e.pressed=state
			root.push_input(e,true)
	else: press("ack")
	g.command("ack")
	check(not g.panel.visible and s.flow.acknowledged==4 and s.flow.report.is_empty(),"只收一次 "+mode)
	check(s.day.cash==ledger.cash and s.day.day==4,"收单不跳日，不重结 "+mode)
	return true
