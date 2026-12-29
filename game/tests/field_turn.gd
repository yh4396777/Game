extends "res://tests/field_detail.gd"
## 翻看不触发第二次现场操作；拖动中松手、失焦、收起都可恢复。
const CENTER := Vector2(320,532)

func _pointer(at: Vector2, held: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=at
	event.global_position=at
	event.pressed=held
	root.push_input(event,true)

func _drag(delta: Vector2) -> void:
	_pointer(CENTER,true)
	var motion:=InputEventMouseMotion.new()
	motion.position=CENTER+delta
	motion.global_position=motion.position
	motion.relative=delta
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=8
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=8
	s.level=1
	s.feet=Vector2(305,615)
	g._sync(true)
	check(s.enter("trail")=="","出发")
	g._sync(true)
	g.world.markers=false
	g._apply_access({"large":false,"ink":false,"quiet_motion":false,"show_keys":false})
	inspect("coat")
	var stories=s.harbor.trail.stories
	var read:Dictionary=stories.dump().duplicate(true)
	detail()._process(.6)
	await shot("yard-front")
	_drag(Vector2(89,22))
	check(detail()._drag and detail()._angles.x>1.,"相纸随手转")
	await shot("yard-edge")
	root.focus_exited.emit()
	_pointer(CENTER,false)
	check(not detail()._drag and detail()._angles==Vector2.ZERO,"失焦放回")
	_drag(Vector2(169,-20))
	_pointer(CENTER+Vector2(169,-20),false)
	await create_timer(.4).timeout
	check(detail()._reverse.visible and not detail()._front.visible,"松手翻到背面")
	click(CENTER,MOUSE_BUTTON_WHEEL_UP)
	check(detail()._near,"滚轮拉近")
	await shot("yard-back")
	check(stories.dump()==read,"翻看不再领取")
	key(KEY_ESCAPE)
	check(not g.panel.visible,"退出")
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	s.pickup.milo_on=2
	s.pickup.coffee="declined"
	inspect("bucket_tag")
	var leaf=g.panel.get_child(0)._paper
	await shot("bucket-front")
	var tag=g.panel.get_child(0)
	key(KEY_T)
	check(tag._translated and not leaf.back and not stories.read.has("bucket_tag"),"正面译文不记翻面")
	await shot("bucket-front-cn")
	key(KEY_T)
	check(not tag._translated and not leaf.back,"还原移交签")
	key(KEY_ENTER)
	check(leaf.back and stories.read.has("bucket_tag"),"键盘翻面、静态")
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(leaf.near,"键盘拉近")
	await shot("bucket-back")
	key(KEY_T)
	check(tag._translated and leaf.back and leaf.near,"背面译文保留距离")
	await shot("bucket-back-cn")
	key(KEY_E)
	check(not g.panel.visible,"互动键退出")
	inspect("pump_copy")
	leaf=g.panel.get_child(0)._paper
	await shot("pump-front")
	var bill=g.panel.get_child(0)
	check(not bill._translated,"验收单先看原文")
	_pointer(leaf.pivot,true)
	key(KEY_T)
	check(not bill._translated,"拿着纸时不换语言")
	root.focus_exited.emit()
	_pointer(leaf.pivot,false)
	root.focus_entered.emit()
	click(bill._language.get_global_rect().get_center())
	check(bill._translated and not stories.read.has("pump_copy"),"点译文不代读验收结论")
	await shot("pump-front-cn")
	click(leaf.pivot)
	check(leaf.back and stories.read.has("pump_copy"),"点击验收单翻面")
	check(bill._translated,"转动实物保留译文")
	await shot("pump-back-cn")
	key(KEY_T)
	check(not bill._translated and leaf.back,"回到背面原文")
	await shot("pump-back")
	key(KEY_ESCAPE)
	inspect("jetty_scale")
	var deck=g.panel.get_child(0)
	await shot("sample-ready")
	key(KEY_ENTER)
	check(deck.running and deck.side==0,"键盘放东岸版")
	deck._process(3.4)
	key(KEY_SPACE)
	var paused_at:float=deck.seconds
	deck._process(9.)
	check(not deck.running and deck.seconds==paused_at,"暂停保留机位")
	await shot("sample-east")
	key(KEY_ESCAPE)
	check(not stories.read.has("jetty_scale"),"中途收起没有两盘的记录")
	inspect("jetty_scale")
	deck=g.panel.get_child(0)
	click(Vector2(1078,468))
	check(deck.running and deck.side==1,"按机身西岸键")
	deck._process(3.4)
	root.focus_exited.emit()
	paused_at=deck.seconds
	deck._process(9.)
	check(deck.seconds==paused_at and not stories.read.has("jetty_scale"),"失焦不补放片尾")
	root.focus_entered.emit()
	press("pause_reel")
	await shot("sample-west")
	press("pause_reel")
	deck._process(4.)
	press("east")
	deck._process(7.)
	check(stories.read.has("jetty_scale"),"西东顺序都可")
	await shot("sample-mark")
	key(KEY_ESCAPE)
	inspect("carbon_leaf")
	deck=g.panel.get_child(0)
	check(not stories.read.has("carbon_leaf") and s.water_book.reel=="","未播放原带不生物件")
	await shot("original")
	press("original")
	deck._process(4.)
	press("rewind")
	check(deck.side<0 and not deck.running and s.water_book.reel=="","倒回不解锁")
	press("original")
	deck._process(10.)
	press("pause_reel")
	await shot("original-50")
	press("pause_reel")
	deck._process(5.)
	check(s.water_book.reel!="" and not s.water_book.has_reel(s),"片尾有原件，未自动装包")
	await shot("carbon")
	key(KEY_ESCAPE)
	inspect("ice")
	_drag(Vector2(-128,35))
	_pointer(CENTER+Vector2(-128,35),false)
	check(detail()._angles.x<-.5,"壁挂电话斜看")
	await shot("phone")
	_drag(Vector2(50,5))
	click(CENTER,MOUSE_BUTTON_RIGHT)
	_pointer(CENTER,false)
	check(not g.panel.visible,"拖到一半右键收起")
	inspect("pier_tape")
	click(CENTER)
	await shot("radio")
	key(KEY_ESCAPE)
	inspect("coat")
	check(detail()._front.visible and not detail()._near,"重访正面")
	key(KEY_ENTER)
	check(not g.panel.visible,"回车收起")
	g.queue_free()
	await create_timer(.12).timeout
	print("Field turn ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<35))
