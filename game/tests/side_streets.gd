extends "res://tests/trail_map.gd"
## 直接布置各处脚点，按实机键鼠入口查阅、收手与选择。角色、库存和读档都在隔离会话内。
const Content=preload("res://core/content.gd")
const Journal=preload("res://story/journal.gd")
const Layout=preload("res://raid/trail_layout.gd")
const Stories=preload("res://raid/trail_stories.gd")
const Optics=preload("res://shop/window_optics.gd")
var book:=Content.table("trail_stories")

func _note(s,title:String) -> String:
	var records:=Journal.new().collect(s).filter(func(row):return row.title==title)
	check(records.size()<=1,"手记不重复 "+title)
	return records.front().body if records else ""

func _look(id:String,field:String) -> void:
	var s=g.s
	var obj:Dictionary=book.objects[id]
	s.harbor.trail.arrive(obj.segment)
	s.level=Layout.base(obj.segment)
	s.feet=Vector2(obj.x,765-s.level*150)
	g._sync(true)
	g.step(.01)
	for target in g.world.places:
		var point:Array=g.world.places[target]
		if target!="story_"+id and point[1]==s.level:
			check(absf(point[0]-obj.x)>94.,"现场互动不和出入口重叠 "+id+" / "+target)
	key(KEY_E)
	check(g.panel.page=="field_detail" and g.panel.arg=="story_"+id,"在实物前按键 "+id)
	check(g.panel.get_meta("field_line","")==obj[field],field+" "+id)

func _visit(s,job:String) -> void:
	var info:Dictionary=s.neighbours.JOBS[job]
	var guest:={"intro_job":job,"id":info.id,"kind":"cup","story":true,"name":info.name,
		"seller":false,"budget":130,"line":info.hello%"搪瓷杯","more":info.answer,"offers":[]}
	s.day.day+=1
	s.day.hour=8
	s.day.raid="fresh"
	s.day.shop="fresh"
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders,s)
	s.trade.queue=[guest]
	s.trade.total=1
	s.trade.buyers=1
	check(s.trade.open(s.day)=="" and s.trade.start_service()=="","开门接待 "+job)
	s.trade.greet(s)
	check(s.trade.dismiss(s.day)=="" and s.trade.clues.has("met:"+job),"当面来过 "+job)

func _return_visits(s,refund:bool) -> void:
	check(_note(s,"玻璃上的小手")=="" and _note(s,"饭吃了没有")=="","没见过的人不往身上认")
	s.finish(true)
	_visit(s,"vitrine")
	check("售票员" in _note(s,"玻璃上的小手") and "换线" not in _note(s,"玻璃上的小手"),"相识不等于知道换线")
	_visit(s,"parcel")
	var first:=_note(s,"饭吃了没有")
	check("大姐" in first and "回信" not in first,"相识不等于寄出和回信")
	check(("围裙" in first)==refund and ("我拉了铃" in first)!=refund,"只联想到我做过的事")
	# 下列是委托人回访后的收信状态。各自的验收、寄出、签收和读信仍走实物系统。
	for job in ["vitrine","parcel"]:
		s.trade.clues["asked:"+job]=s.day.day
		s.trade.clues["read:"+job]=s.day.day
		check(s.neighbours.accept(s,job),"回信接下 "+job)
	check("换线" in _note(s,"玻璃上的小手") and "全家福" in _note(s,"饭吃了没有"),"送样和交付前保留她的难处")
	s.inv.built=true
	for kind in Optics.STUDY:
		var item:String=s.inv.add(kind,"store",70,"橱窗")
		var pose:Dictionary=Optics.study()[kind]
		check(s.display.place(s,item,pose.x,pose.y,pose.z,pose.rot)=="","摆进橱窗 "+kind)
	check(s.display.deliver(s)=="" and "鲸" in _note(s,"玻璃上的小手"),"两幅影子验收后才记")
	var parcel=s.parcel
	check(parcel.place(s,"lunch",Vector2i(1,0),1)=="" and parcel.place(s,"ticket",Vector2i(1,1),0)=="" and parcel.place(s,"family",Vector2i(1,2),0)=="","饭盒、回程票、全家福")
	check(parcel.post(s)=="" and "饭吃光了" not in _note(s,"饭吃了没有"),"寄出仍未读信")
	s.day.day=parcel.due
	parcel.morning(s)
	check(parcel.unread and "饭吃光了" not in _note(s,"饭吃了没有"),"签收不代读")
	parcel.read_reply()
	check("饭吃光了" in _note(s,"饭吃了没有"),"读过才记")
	var complete:Dictionary=s.dump()
	Journal.new().collect(s)
	check(s.dump()==complete,"翻手记不推进故事、不重复给钱")

func _press_use(down:bool,code:=KEY_E)->void:
	var ev:=InputEventKey.new()
	ev.pressed=down
	ev.keycode=code
	ev.physical_keycode=code
	root.push_input(ev,true)

func _controller(down:bool)->void:
	var ev:=InputEventJoypadButton.new()
	ev.pressed=down
	ev.button_index=JOY_BUTTON_A
	root.push_input(ev,true)

func _pull(pad:=false) -> void:
	if pad: _controller(true)
	else: _press_use(true)
	var detail=g.panel.get_child(0)
	detail._process(.8)
	check(detail._supper.travel==1. and not detail.accepts_choice(g.panel.arg),"扳到底也要松手才算")

func _branch(refund:bool) -> void:
	g.command("new")
	g._apply_access({"large":refund,"ink":refund,"show_keys":false,"quiet_motion":refund})
	g.world.markers=false
	var s=g.s
	s.flow.stage="trading"
	s.flow.rank=2
	s.market.flags.shop_rank=2
	s.inv.opening_kit=false
	s.day.day=5
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=5
	s.level=1
	s.feet=Vector2(305,615)
	check(s.enter("trail")=="","打烊后去夜探")
	var st=s.harbor.trail.stories
	var chosen:="wage_ticket" if refund else "supper_bell"
	var opposite:="supper_bell" if refund else "wage_ticket"
	var act:="field_choice/story_"+chosen
	var money:int=s.day.cash
	var stock:Dictionary=s.inv.dump()
	_look(chosen,"before")
	g.command(act)
	check(not button(act) and st.read.is_empty(),"提前抵达不能选")
	key(KEY_ESCAPE)
	for id in ["kite_request","tram_prints","palm_wheel","pier_tape","apron_lamp","meal_basket"]:
		_look(id,"line")
		if id=="palm_wheel": await shot("one-stop"+("-large" if refund else ""))
		key(KEY_ESCAPE)
		check(st.read.has(id) and not g.panel.visible,"完成后可回现场 "+id)
	_look("palm_wheel","after")
	key(KEY_ESCAPE)
	var pending:Dictionary=st.dump()
	_look(opposite,"preview")
	click(Vector2(912,470),MOUSE_BUTTON_RIGHT)
	check(st.dump()==pending and not g.panel.visible,"右键取消")
	_look(chosen,"preview")
	check(g.panel._choices.is_empty() and root.gui_get_focus_owner()==g.panel.get_child(0),"默认只摸到实物")
	await shot(chosen+"-choice")
	key(KEY_DOWN)
	key(KEY_ENTER)
	g.command(act)
	check(not button(act) and st.dump()==pending,"旧方向键、回车与命令不能交票 "+chosen)
	key(KEY_ESCAPE)
	g.command(act)
	check(st.dump()==pending and not g.panel.visible,"关闭后旧选择无效")
	_look(chosen,"preview")
	_pull()
	g._background(true)
	g.command(act)
	g._background(false)
	_press_use(false)
	check(st.dump()==pending and g.panel.visible and g.panel.get_child(0)._supper.travel==0.,"失焦收手仍在原物，不交票")
	key(KEY_ESCAPE)
	_look(chosen,"preview")
	_pull()
	key(KEY_ESCAPE)
	_press_use(false)
	check(st.dump()==pending and g.panel.visible,"拉到底仍可反悔")
	key(KEY_ESCAPE)
	_look(chosen,"preview")
	_pull()
	g.command("back")
	_look(opposite,"preview")
	_press_use(false)
	g.command(act)
	check(st.dump()==pending and g.panel.arg=="story_"+opposite,"按下后换场，松手不能代交任何一头")
	key(KEY_ESCAPE)
	_look(chosen,"preview")
	g.command("field_choice/story_"+opposite)
	_pull()
	s.feet.x+=48
	_press_use(false)
	check(st.confirm(s,"story_"+chosen)=="" and st.dump()==pending,"越界松手不能交票")
	s.feet.x-=48
	check(st.dump()==pending and not _note(s,"送船人的晚饭").contains(book.objects[chosen].line),"另一头的命令无效，预览不写结局")
	_pull(refund)
	g.command(act)
	check(st.dump()==pending,"拉到底仍不能从旁发命令")
	for i in 2:
		if refund: _controller(false)
		else: _press_use(false)
	g.command(act)
	check(g.panel.get_meta("field_line")==book.objects[chosen].line and not button(act),"确认后才看结果")
	await shot(chosen+"-result")
	key(KEY_ESCAPE)
	var chosen_state:Dictionary=st.dump()
	g.command(act)
	_look(chosen,"after")
	key(KEY_ESCAPE)
	_look(opposite,"closed")
	g.command("field_choice/story_"+opposite)
	key(KEY_ESCAPE)
	check(st.dump()==chosen_state and st.read.has(chosen) and not st.read.has(opposite),"同票不可二用")
	var note:=_note(s,"送船人的晚饭")
	check(book.objects[chosen].line in note and book.objects[opposite].line not in note,"手记只保留所选结局")
	check(s.day.cash==money and s.inv.dump()==stock,"不扣店里的钱或物")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var resumed=Main.Session.new()
	check(resumed.restore(saved) and _note(resumed,"送船人的晚饭")==note,"读档保留决定")
	check(resumed.harbor.trail.stories.interact(resumed,"story_"+opposite)==book.objects[opposite].closed and resumed.harbor.trail.stories.confirm(resumed,"story_"+opposite)=="","续玩时不能改投另一头")
	for cheat in ["both","orphan"]:
		var bad:=saved.duplicate(true)
		if cheat=="both": bad.harbor.trail.stories[opposite]=true
		else: bad.harbor.trail.stories.erase("meal_basket")
		check(not Main.Session.new().restore(bad),"拒读重票与跳过经历 "+cheat)
	_return_visits(s,refund)

func run() -> void:
	var trail:=Content.table("trail")
	var items:=Content.table("items")
	for field in ["preview","confirm","closed","after"]:
		var bad:=book.duplicate(true)
		bad.objects.wage_ticket.erase(field)
		check(Stories.validate(bad,trail,items)!="","缺少后果或操作时拒绝 "+field)
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	for refund in [false,true]: await _branch(refund)
	g.queue_free()
	await create_timer(.15).timeout
	print("Side streets ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<110))
