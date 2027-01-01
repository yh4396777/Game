extends SceneTree
## Test the real panel with input events, isolated from the player's save slots.
const Main=preload("res://main.gd")
const Tape=preload("res://shop/foley.gd")
const Studio=preload("res://ui/foley.gd")
const Pickup=preload("res://ui/foley_pickup.gd")
const Type=preload("res://ui/theme.gd")
var game
var page
var failures:=0
var count:=0
var waiting_save:={}

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,reason:String) -> void:
	count+=1
	if not ok:
		push_error(reason)
		failures+=1

func key(code:Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	for value in [true,false]:
		event.pressed=value
		root.push_input(event,true)

func click(pos:Vector2,drop:=Vector2.INF,button:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.pressed=true
	e.position=pos
	e.global_position=pos
	e.button_index=button
	root.push_input(e,true)
	if drop.is_finite():
		var motion:=InputEventMouseMotion.new()
		motion.position=drop
		motion.global_position=drop
		root.push_input(motion,true)
		e.position=drop
		e.global_position=drop
	e.pressed=false
	root.push_input(e,true)

func shot(label:String) -> void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if folder.is_empty(): folder=OS.get_environment("APPDATA")
	DirAccess.make_dir_recursive_absolute(folder)
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"保存画面 "+label)

func _button(pos:Vector2,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=pos
	e.global_position=pos
	e.pressed=down
	root.push_input(e,true)

func _slide(pos:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=pos
	e.global_position=pos
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)

func _base(n:int)->Vector2:
	var uv:Array=page.f.layout[n]
	return page.point(uv[0],uv[1])

func _labels()->void:
	for flags in [{},{"large":true},{"ink":true},{"large":true,"ink":true,"show_keys":false}]:
		game._apply_access(flags)
		var size:=Type.px(Type.CAPTION)
		for n in Tape.SOUNDS.size():
			var width:=Type.FONT.get_string_size(Tape.SOUNDS[n],0,-1,size).x
			check(width<=page.NAME_WIDTH and size+5<=page.ROW,"声轨完整并与相邻行分开 "+Tape.SOUNDS[n])
			var prop_name:=Type.FONT.get_string_size(Tape.NAMES[n],0,-1,Type.px(Type.ACTION)).x
			check(prop_name<=184.,"道具名与租金分开 "+Tape.NAMES[n])
			var hit:Rect2=page._hit_rect(page.f.hit(page.s,n,500,70))
			check(page.TRACK.encloses(hit),"声段位于时间尺内")
		check(Type.FONT.get_string_size("酬金 160 G　借用 −30 G",0,-1,size).x<340,"借物和报酬可读")

func _contract_edges()->void:
	var f=page.f
	var before:Array=f.draft
	check(page._contract_progress()==Vector2.ZERO and not page._can_submit(),"空带两项都没达标")
	# 把四声都推到带尾，最前面那段空带绝不能计入小满的时长。
	var first:=Tape.Reel.LIMIT-Tape.MIN_SPAN
	f.draft=[]
	for n in [0,1,2,3]:
		f.draft.append(f.hit(page.s,n,first+1+n*900,75))
	f.draft[3].t=Tape.Reel.LIMIT-1
	var paid:int=page.s.day.cash
	check(f.recorded_span(f.draft)==3999 and page._contract_progress().x==1. and page._contract_progress().y<1. and not page._can_submit(),"声源齐而带尾被截，差一毫秒仍不亮达标钩")
	key(KEY_ENTER)
	check(page.s.day.cash==paid and f.delivered==0,"未达标回车不结账")
	f.draft[0].t=first
	check(f.recorded_span(f.draft)==4000 and page._contract_progress()==Vector2.ONE and page._can_submit(),"恰满四秒且四种声音才可拿起带子")
	f.draft[1].n=2
	check(page._contract_progress()==Vector2(.75,1.) and not page._can_submit(),"同一声源录两次只算一种")
	f.draft.append(f.hit(page.s,1,first,85))
	f.draft.append(f.hit(page.s,4,first,85))
	check(page._contract_progress()==Vector2.ONE and page._can_submit(),"多录的声音不挤出进度条")
	f.draft=before
	check(page._peak()==0.,"安静时表针归零")

func _gestures()->void:
	var layout:Array=page.f.layout.duplicate(true)
	var force:int=page.force
	var cash:int=page.s.day.cash
	var sel:int=page.selected
	click(Vector2(98,page.TRACK.position.y+page.ROW*6.5))
	check(page.selected==sel,"唱机未到时空行不能代选雨伞")
	check(page._pick(_base(5)+Vector2(-53,-30))==-1,"伞下空白不遮住别的东西")
	var slide:Vector2=page.FORCE.get_center()
	_slide(page.RECORD.get_center())
	check(page.harbor_pointer()==Input.CURSOR_POINTING_HAND,"录制用食指")
	_button(slide,true)
	_slide(slide+Vector2(-96,0))
	check(page.force<50 and page.harbor_pointer()==Input.CURSOR_DRAG,"力度跟手")
	key(KEY_ESCAPE)
	_button(slide,false)
	check(page.force==force and not page.sliding,"撤销力度复原")
	var hub:Vector2=_base(0)+page.HUB*page.depth(layout[0][1])
	var phase:float=page.fan_phase
	_slide(hub+Vector2(35,0))
	check(page.harbor_pointer()==Input.CURSOR_MOVE,"扇叶上可抓握")
	_button(hub+Vector2(35,0),true)
	_slide(hub+Vector2(10,37))
	check(page.rotating and page.fan_phase>1. and page.f.layout==layout and page.harbor_pointer()==Input.CURSOR_DRAG,"扇叶绕轴转，底座留在原位")
	page._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(hub+Vector2(10,37),false)
	page._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(page.grab==-1 and is_equal_approx(page.fan_phase,phase),"失焦复位扇叶")
	var handle:=_base(4)-Vector2(0,9)
	_button(handle,true)
	_slide(handle-Vector2(0,70))
	check(page.slat_lift>75. and page.f.layout==layout,"只提起卷帘")
	await shot("foley-lift")
	key(KEY_ESCAPE)
	_button(handle-Vector2(0,70),false)
	check(page.slat_lift<0. and page.settling==0.,"卷帘取消即停")
	var cup:=_base(3)-Vector2(5,26)
	_button(cup,true)
	_slide(cup-Vector2(137,48))
	check(page.f.layout[3]!=layout[3],"搪瓷杯可以搬动")
	page._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(cup,false)
	page._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(page.f.layout==layout and not page.f.draft and page.s.day.cash==cash,"试响或失焦不录入、不收费，物件归位")
	game._apply_access({"large":true,"ink":true,"show_keys":false})
	key(KEY_1)
	key(KEY_SPACE)
	await shot("foley-ink")
	game._apply_access({"quiet_motion":true,"show_keys":false})
	var prior:float=page.fan_phase
	page._process(.2)
	check(page.fan_phase==prior,"减少动效时仍可选扇叶，停止惯性运动")
	var level:float=page._needle
	for i in 6: page._process(.03)
	check(page._needle>0. and page._needle>=level and page._needle<=1.,"试音时电平有响应，减少动效下不反复抖动")
	game._apply_access({"show_keys":false})
	key(KEY_5)

func _handoff()->void:
	var s=game.s
	var f=s.foley
	var money:int=s.day.cash
	var receipts:Array=s.day.receipts.duplicate(true)
	var original:Array=f.draft.duplicate(true)
	var previous_day:int=s.day.day
	s.level=2
	check(not f.wait_at_counter(s),"上层没有交接人")
	s.level=1
	s.feet.x=783
	check(not f.wait_at_counter(s),"货架前不能隔空收钱")
	s.feet.x=524
	s.day.shop="open"
	check(not f.wait_at_counter(s),"营业中不越过柜前的客人")
	s.day.shop="closed"
	s.trade.clues.erase("read:foley")
	check(not f.wait_at_counter(s),"未读来信不能直接交带")
	s.trade.clues["read:foley"]=previous_day
	var ghost=f.wait_at_counter(s)
	f.advance(s,ghost,ghost.WALK)
	check(f.pass_tape(s,ghost),"手里的样带有效")
	f.advance(s,ghost,ghost.REACH)
	f.draft[0].t+=1
	check(f.deliver(s,ghost)!="","上次递过的是另一版")
	f.draft[0].t-=1
	check(f.deliver(s,ghost)!="","改回来也得重新递")
	ghost=f.wait_at_counter(s)
	f.advance(s,ghost,ghost.WALK)
	check(f.pass_tape(s,ghost),"重拿原带")
	f.advance(s,ghost,ghost.REACH)
	s.day.day+=1
	check(f.deliver(s,ghost)!="" and s.day.cash==money and s.day.receipts==receipts,"旧日当面报价不可重用")
	s.day.day=previous_day
	check(f.deliver(s)!="" and s.day.cash==money and not f.delivered,"空房和旧交付命令不能收钱")
	key(KEY_ENTER)
	var counter=page.pickup
	if not counter: check(false,"柜台有人等待"); return
	check(not f.delivered and not counter._arrived() and counter.visitor.position.x< -2.,"回车只拿带子等人")
	page.set_process(false)
	key(KEY_ENTER)
	check(not counter.visit.offered and f.deliver(s,counter.visit)!="","客人还在路上")
	counter.tick(1.11)
	await shot("pickup-door")
	counter.tick(1.)
	check(counter._arrived() and not counter.visit.offered,"小满亲自走近")
	await shot("pickup-arrived")
	key(KEY_P)
	check(page.deck.running and page.deck._events==original,"在柜台回听当天的原样")
	key(KEY_P)
	_button(Pickup.HOME,true)
	_slide(Pickup.MEET)
	counter.tick(0.)
	check(counter.contacts.size()==2,"暂停在交接处，两只手摸到同一盘带")
	var worst:=0.
	for actor in counter.contacts:
		var side:=1 if actor==counter.vic else -1
		var wrist:Node3D=actor.joints["Hand"+str(side)]
		var tip:Vector3=wrist.get_parent().to_global(wrist.position+wrist.position.normalized()*17.)
		if tip.distance_to(counter.contacts[actor])*Pickup.SCALE>=2.: print("Offset ",side," ",(tip-counter.contacts[actor])*Pickup.SCALE)
		worst=maxf(worst,tip.distance_to(counter.contacts[actor])*Pickup.SCALE)
	print("Foley hands max error %.2f px"%worst)
	check(worst<2.,"手指与带盒实际触点误差")
	await shot("pickup-contact")
	page._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(Pickup.TAKEN,false)
	page._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not counter.visit.offered and not counter.grip,"失焦放开不交带")
	click(Pickup.HOME,Vector2(1310,471))
	check(not counter.visit.offered,"松在空处收回手")
	key(KEY_ENTER)
	check(counter.visit.offered and not counter._money() and f.deliver(s,counter.visit)!="","小满要先拿稳带子")
	counter.tick(1.)
	check(counter._money() and not f.delivered and s.day.cash==money,"拿稳后票子才在柜台上")
	waiting_save=JSON.parse_string(JSON.stringify(s.dump()))
	check(waiting_save.foley.draft.size()==4 and waiting_save.foley.master.is_empty(),"收钱前存档只有工作带")
	await shot("pickup-quote")
	key(KEY_ESCAPE)
	check(not page.pickup and not f.delivered and s.day.receipts==receipts and f.draft==original and f.master.is_empty(),"收钱前取回带子、撤回全笔")
	check(f.deliver(s,counter.visit)!="","撤回后旧柜台无效")
	game._apply_access({"large":true,"ink":true,"show_keys":false})
	click(page.TAPE.get_center())
	counter=page.pickup
	if not counter: check(false,"拿起磁带重访"); return
	counter.tick(2.)
	click(Pickup.HOME,Pickup.TAKEN)
	counter.tick(1.)
	check(counter._money() and not f.delivered,"拖到小满手里再松开")
	await shot("pickup-quote-large")
	_button(Pickup.NOTES.get_center(),true)
	_slide(Pickup.TILL.get_center())
	page._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(Pickup.TILL.get_center(),false)
	page._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(s.day.cash==money and not f.delivered,"收钱时失焦不追收")
	click(Pickup.NOTES.get_center(),Pickup.TILL.get_center())
	counter.tick(.7)
	await shot("pickup-paid")
	check(counter.paid and f.master==original and f.deliver(s,counter.visit)!="","拿钱后母带锁定，不可重付")
	check(s.day.receipts.size()==receipts.size()+2 and s.day.cash==money+Tape.FEE-f.rental(original),"尾款和借用费各一笔")
	key(KEY_ENTER)
	check(not page.pickup,"收好名片后回拟音台")
	page.set_process(true)
	game._apply_access({"show_keys":false})

func _resume_at_till()->void:
	game.command("new")
	check(game.s.restore(waiting_save),"重新读入交接中的存档")
	if not game.s.foley.accepted: return
	var f=game.s.foley
	check(f.deliver(game.s)!="" and f.master.is_empty() and not f.delivered,"恢复工作带不恢复一次性交接")
	check(preload("res://tests/shop_gesture.gd").open_book(game,KEY_N),"实际走到柜前翻开街坊托付")
	game.command("studio/foley")
	if game.panel.page!="foley": check(false,"柜前重开拟音台"); return
	page=game.panel.get_child(0)
	var money:int=game.s.day.cash
	key(KEY_ENTER)
	var counter=page.pickup
	if not counter: check(false,"键盘拿起磁带"); return
	check(not counter._arrived(),"不能从旧交接半途直接付钱")
	counter.tick(2.)
	key(KEY_E)
	key(KEY_E)
	check(counter.visit.offered and not counter._money() and not f.delivered,"接带没结束时连按不抢收款")
	counter.tick(1.)
	key(KEY_E)
	check(counter.paid and f.master==f.draft and game.s.day.cash==money+Tape.FEE-f.rental(f.draft),"键盘分开递带和收款")
	key(KEY_ESCAPE)
	key(KEY_ENTER)
	check(page.playing_master and page.deck.running and page.deck._events==f.master,"交完再回车只播放留底")
	key(KEY_ESCAPE)

func run() -> void:
	if "--mix" in OS.get_cmdline_user_args():
		await mix()
		return
	game=Main.new()
	game.sandbox=true
	root.add_child(game)
	game.set_process(false)
	game.command("new")
	var s=game.s
	s.flow.stage="trading"
	s.flow.rank=1
	s.day.day=4
	s.day.cash=100
	s.day.shop="closed"
	s.flow.acknowledged=4
	s.level=1
	s.feet=Vector2(524,615)
	var f=s.foley
	s.trade.clues["asked:foley"]=4
	s.trade.clues["read:foley"]=4
	check(s.neighbours.try_sound(s),"试过卷闸门")
	game.show_page("counter_stock")
	game.command("neighbours")
	game.command("agree/foley")
	check(game.panel.page=="neighbours" and f.accepted,"accept through counter")
	var cup:String=s.inv.add("cup","bag",51,"街坊")
	check(f.owns(s,3) and not f.owns(s,0) and f.available()==6,"inventory sources")
	game.command("studio/foley")
	if game.panel.get_child_count()==0 or not (game.panel.get_child(0) is Studio):
		check(false,"无法进入拟音台")
		quit(1)
		return
	page=game.panel.get_child(0)
	game.world.markers=false
	_labels()
	game._apply_access({"show_keys":false})
	await process_frame
	check(page.f==f,"panel owns the live tape")
	_contract_edges()
	await shot("foley-start")
	await _gestures()
	# Parallel graphical test windows can move OS focus during screenshot waits.
	page.deck._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	click(page.FORCE.get_center())
	check(page.force==50,"drag speed")
	var source:Vector2=page.point(f.layout[2][0],f.layout[2][1])-Vector2(0,60)
	click(source,source+Vector2(-66,45))
	check(f.layout[2]!=Tape.START[2] and f.draft.is_empty(),"prop depth and pan")
	key(KEY_ENTER)
	check(f.delivered==0 and s.day.cash==100,"silent tape cannot be sold")
	var prior_keys:bool=Type.hints
	page.hovered=-1
	Type.hints=true
	key(KEY_2)
	check("选物件" in page._gesture_hint() and f.draft.is_empty() and page.selected==1,"停录时数字键只选择")
	key(KEY_R)
	page.deck.set_process(false)
	check("录一声" in page._gesture_hint() and not "试听" in page._gesture_hint(),"录制不写成试听")
	key(KEY_1)
	check(f.draft.size()==1 and page.selected==0,"录制时数字键录进工作带")
	Type.hints=false
	check(page._gesture_hint()=="","关提示时不留说明")
	Type.hints=prior_keys
	page.deck._process(.68)
	key(KEY_2)
	check(page._contract_progress().x==.5 and not page._can_submit(),"两种声音只画半条")
	await shot("foley-partial")
	page.deck._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	page.deck._process(1.54)
	key(KEY_3)
	page.deck._process(1.92)
	var here:Vector2=page.point(f.layout[3][0],f.layout[3][1])-Vector2(0,23)
	click(here)
	check(f.draft.size()==4,"four recorded events")
	if f.draft.size()!=4: quit(1); return
	check(f.types(f.draft)==4 and f.ready(f.draft),"four different sources, four seconds")
	check(page._contract_progress()==Vector2.ONE and not page._can_submit(),"已达标仍要停录才能交付")
	check(f.draft[2].y==f.layout[2][1] and f.draft[2].force==50,"captured stage position")
	check(not f.draft[3].loan and f.rental(f.draft)==18,"borrow only missing props")
	page.deck._process(.56)
	await shot("foley-record")
	page.deck._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	if page.deck.running: key(KEY_R)
	check(not page.deck.running and page._can_submit() and page._peak()==0. and page._needle==0.,"停录后才出现交付，指针同时归零")
	await shot("foley-ready")
	var clip:Vector2=page._hit_rect(f.draft[1]).get_center()
	var before:int=f.draft[1].t
	click(clip,clip+Vector2(65,0))
	check(f.draft[1].t==before+1000,"slide a clip one second")
	key(KEY_U)
	check(f.draft[1].t==before,"undo slide")
	click(page.LISTEN.get_center())
	check(page.deck.running and not page.deck.live,"run from start")
	page.deck._process(2.25)
	check(page.last_sound.n==2 and page.last_sound.y==f.layout[2][1],"playback reuses position")
	page.deck._process(6.)
	check(not page.deck.running and page._peak()==0. and page._needle==0.,"回听结束后表针落回零")
	var draft:=Tape.new()
	check(draft.restore(JSON.parse_string(JSON.stringify(f.dump()))) and draft.draft==f.draft,"restore working tape")
	await _handoff()
	check(f.delivered==4 and s.day.cash==242 and f.master==f.draft,"settled once")
	if f.master.is_empty(): quit(1); return
	check(s.inv.items.has(cup),"no material duplicated or taken")
	page.deck.stop()
	click(page.CLEAR.get_center())
	click(page.CLEAR.get_center())
	check(f.draft.is_empty() and f.master.size()==4,"changes do not erase delivered tape")
	key(KEY_R)
	key(KEY_1)
	page._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not page.deck.running and f.draft.size()==1,"interruption keeps notes")
	page._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	key(KEY_R)
	page.deck.set_process(false)
	var hub:Vector2=page.point(f.layout[0][0],f.layout[0][1])-Vector2(0,98)*page.depth(f.layout[0][1])
	click(hub+Vector2(40,0),hub+Vector2(0,40))
	check(page.fan_phase>1 and f.draft.back().n==0 and f.layout[0]==Tape.START[0],"rotate fan blades around fixed hub")
	var handle:Vector2=page.point(f.layout[4][0],f.layout[4][1])-Vector2(0,9)
	click(handle,handle-Vector2(0,70))
	check(f.draft.back().n==4 and f.layout[4]==Tape.START[4],"raise roller shutter")
	var tin:Vector2=page.point(f.layout[1][0],f.layout[1][1])-Vector2(0,50)
	click(tin,tin+Vector2(-156,0))
	check(f.draft.back().n==1,"shake the can")
	key(KEY_R)
	click(page._hit_rect(f.draft.back()).get_center(),Vector2.INF,MOUSE_BUTTON_RIGHT)
	check(f.draft.size()==3 and f.master.size()==4,"remove a working clip")
	var copy:=Tape.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(f.dump()))) and copy.master==f.master,"restore master")
	var loaded=preload("res://core/session.gd").new()
	check(loaded.restore(JSON.parse_string(JSON.stringify(s.dump()))) and loaded.foley.master==f.master,"restore session")
	for k in ["n","t","x","y","force"]:
		var bad:Dictionary=copy.dump()
		bad.master[0][k]=-1
		check(not Tape.new().restore(bad),"reject out of range "+k)
	var wrong:Dictionary=copy.dump()
	wrong.master[0].n=6
	check(not Tape.new().restore(wrong),"no phantom theatre cue")
	var reader=copy.play(game)
	check(reader.running and reader._events==copy.master,"persistence outside the shop")
	reader._process(22.)
	check(reader.is_queued_for_deletion(),"one shot ends")
	f.archive_click=true
	game._apply_access({"large":true,"show_keys":false})
	key(KEY_2)
	for _i in 6: key(KEY_RIGHT)
	key(KEY_7)
	page.set_process(false)
	key(KEY_SPACE)
	page._process(.06)
	check(page.last_sound.n==6 and page.last_sound.loan==false,"fourth-turn archive")
	await shot("foley-large")
	var record:=_base(6)-Vector2(55,65)
	click(record)
	check(page.selected==6 and page.last_sound.n==6,"唱机可由唱盘直接点按")
	key(KEY_1)
	page.set_process(true)
	key(KEY_ESCAPE)
	check(game.panel.page=="neighbours","back")
	s.day.day=6
	check(not s.neighbours.father_ready(s),"no early performance")
	s.day.day=7
	check(not s.neighbours.father_ready(s),"a recording cannot bring a missing driver home")
	s.market.flags.reunion=true
	check(s.neighbours.father_ready(s),"restaurant unlocks after reunion and three nights")
	game.show_page("listening")
	var first=f._listener.get_ref()
	game.command("replay")
	var other=f._listener.get_ref()
	check(first!=other and not first.running and other.running and other._events==f.master,"restaurant replaces playback")
	key(KEY_ESCAPE)
	check(not game.panel.visible,"leave restaurant")
	_resume_at_till()
	print("Foley ",count," checks, ",failures," failed")
	game.queue_free()
	await process_frame
	quit(int(failures>0))

# Optional listening check. Both passes are performed by the same four
# instruments via the in-game playback path, recorded from the Godot bus.
func mix() -> void:
	if DisplayServer.get_name()=="headless": quit(1); return
	var tape:=Tape.new()
	for row in [[0,0,130,280,55],[1,170,630,330,45],[2,500,210,120,62],
			[0,2650,360,540,65],[1,3180,400,810,77],[2,4070,480,710,52],
			[0,5480,680,830,62],[1,5680,540,890,53],[3,6810,780,950,55],[3,7620,770,940,51],
			[3,10200,770,940,51],[3,11040,780,950,55],[1,11610,540,890,53],[0,11650,710,890,72],
			[2,13250,600,650,59],[1,13790,410,680,67],[0,14330,400,580,72],[1,15560,630,450,62],
			[0,16200,130,160,58],[2,16900,120,110,52]]:
		tape.master.append({"n":row[0],"t":row[1],"x":row[2],"y":row[3],"force":row[4],"loan":false})
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=24.
	AudioServer.add_bus_effect(0,capture)
	tape.play(root)
	await create_timer(20.08).timeout
	var stereo:=capture.get_buffer(capture.get_frames_available())
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	var dst:=AudioStreamWAV.new()
	dst.mix_rate=int(AudioServer.get_mix_rate())
	dst.stereo=true
	dst.format=AudioStreamWAV.FORMAT_16_BITS
	var pcm:=PackedByteArray()
	pcm.resize(stereo.size()*4)
	var peak:=0.
	var spread:=0.
	for i in stereo.size():
		peak=maxf(peak,maxf(absf(stereo[i].x),absf(stereo[i].y)))
		spread=maxf(spread,absf(stereo[i].x-stereo[i].y))
		pcm.encode_s16(i*4,roundi(stereo[i].x*32767.))
		pcm.encode_s16(i*4+2,roundi(stereo[i].y*32767.))
	dst.data=pcm
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if folder.is_empty(): folder=ProjectSettings.globalize_path("res://../build/foley-check/")
	if not folder.ends_with("/"): folder+="/"
	DirAccess.make_dir_recursive_absolute(folder)
	check(dst.save_to_wav(folder+"FogHarbor-Original-Foley.wav")==OK,"write audio")
	check(peak>.03 and peak<.95 and spread>.005 and capture.get_discarded_frames()==0,"audible stereo, no clipping")
	print("Godot mix ",dst.get_length()," s · peak ",linear_to_db(peak)," dBFS · spread ",spread)
	quit(int(failures>0))
