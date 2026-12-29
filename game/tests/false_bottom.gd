extends "res://tests/night_tools.gd"
## 用同一局走完看锁、练习、带针、试转和取货，另开一局验双封。
const Seal=preload("res://raid/false_bottom.gd")
const AccessUI=preload("res://ui/business_access.gd")
const PUMP:="trail_box_pump"

func rummage_box() -> void:
	g.notice.hide()
	key(KEY_E)
	var p=g.panel.pack
	check(g.panel.page=="pack" and p and p.search,"查看货柜 "+g.world.nearby()+" "+g.panel.page+" "+g.notice.text)
	if not p or not p.search: return
	p._process(1.)
	if p.search.current(g.s.inv)!="":
		key(KEY_C)
		check(g.panel.page=="pack" and not p._has_case(),"不能越过未辨认的货")
	for i in 400:
		if not g.panel.pack or p.search.current(g.s.inv)=="": break
		g.step(.1)
	check(g.panel.pack and p._has_case(),"摸清原箱后才露出锁眼")

func turn_pin(c,pointer:bool) -> void:
	var seat:float=c.tension.seat
	var point:Vector2=c.LOCK_PLATE+Vector2.UP.rotated(seat)*165.
	if pointer:
		pressure(point,true)
		c._process(.78)
		pressure(point,false)
	else:
		var direction:=KEY_RIGHT if seat>0. else KEY_LEFT
		hold(direction,true)
		c._process(absf(seat)/1.32)
		hold(direction,false)
		hold(KEY_E,true)
		c._process(.78)
		hold(KEY_E,false)

func solve(pointer:bool,paired:bool,tag:String) -> void:
	check(g.panel.page=="lock","打开锁芯 "+tag)
	if g.panel.page!="lock": return
	var c=g.panel.get_child(0)
	c.set_process(false)
	var s=g.s
	var goods:Dictionary=s.inv.items.duplicate(true)
	var air:float=s.run.remaining
	var cash:int=s.day.cash
	var hour:int=s.day.hour
	var stamina:float=s.body.stamina
	check(c._allowed() and c.tension.paired==paired,"锁芯与封条相符")
	await shot(tag+"-pin")
	turn_pin(c,pointer)
	if paired:
		check(c.stage==0 and c.tension.second,"第一道松开仍不能压把手")
		c._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		await shot(tag+"-second")
		turn_pin(c,not pointer)
	check(c.stage==1 and not c._finished and s.inv.items==goods,"试转不结算")
	await shot(tag+"-lever")
	if pointer:
		var grip:Vector2=c.LEVER+Vector2.RIGHT*296.
		var end:Vector2=c.LEVER+Vector2.RIGHT.rotated(c.PRESS+.04)*296.
		pressure(grip,true)
		slide(grip,end)
		pressure(end,false)
		c._process(.4)
	else:
		hold(KEY_E,true)
		hold(KEY_DOWN,true)
		c._process(.5)
		hold(KEY_DOWN,false)
		hold(KEY_E,false)
	check(cash==s.day.cash and air==s.run.remaining and hour==s.day.hour and stamina==s.body.stamina,"撬锁不扣钱、气、时间或体力")
	for id in goods:
		check(s.inv.items.get(id)==goods[id],"不扣工具或材料 "+id)
	var count:int=s.inv.items.size()
	g.command("unbolt/pick")
	check(s.inv.items.size()==count,"重放输入不再发货")

func lesson() -> void:
	start(4)
	var s=g.s
	g._apply_access({"show_keys":false})
	g.world.markers=false
	check(not AccessUI.desk(s,"practice") and not s.skills.knows("pick"),"没见过锁眼，没有练习入口")
	place("pump",895,1)
	settle(22)
	await shot("01-pump")
	rummage_box()
	var p=g.panel.pack
	if not p: return
	var original:String=p._page_items()[0].id
	p._center_on(original)
	await shot("02-clasp")
	key(KEY_C)
	check(g.panel.page=="lock" and s.skills.saw_lock and not g.panel.get_child(0)._allowed(),"见锁才想起桌上的针组")
	await shot("03-locked")
	g.command("unbolt/pick")
	key(KEY_ESCAPE)
	check(g.panel.page=="pack" and g.panel.pack._selected==original and Seal.state(s,PUMP)=="sealed","取消回到原件")
	key(KEY_ESCAPE)
	s.finish(true)
	s.day.day+=1
	s.day.raid="fresh"
	s.day.shop="fresh"
	s.day.hour=8
	s.level=2
	s.feet=Vector2(698,465)
	g._sync(true)
	approach("handbench")
	check(g.panel.page=="desk","次日上楼，走到手作台")
	press("desk/practice")
	await shot("04-desk")
	press("desk_do/practice")
	key(KEY_ESCAPE)
	check(g.panel.page=="desk" and g.panel.arg=="practice" and not s.skills.knows("pick") and not s.inv.count_kind("lockpick"),"中途收手回练习锁，不发工具")
	press("desk_do/practice")
	await solve(false,false,"05-learn")
	check(s.can_pick() and s.inv.count_kind("lockpick")==1,"第一次亲手试开获得一副针")
	if not s.can_pick(): return
	await shot("06-learned")
	press("desk_do/practice")
	await solve(true,false,"07-again")
	check(s.inv.count_kind("lockpick")==1 and s.skills.progress.pick==0,"练习不复制针组、不刷熟练")
	key(KEY_ESCAPE)
	var pick:String=s.carried("lockpick").id
	check(s.inv.move(pick,"shelf")=="" and not s.can_pick(),"针组留在铺内不能用")
	check(s.inv.move(pick,"bag")=="" and s.can_pick(),"背包携带才可开锁")
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.day.hour=18
	s.level=1
	s.feet=Vector2(305,615)
	for seed_id in 1000:
		if Seal.draw(seed_id,s.day.day,"pump","lanes").kind=="harbor_compass":
			s.draw_seed=seed_id
			break
	g._apply_access({"large":true,"quiet_motion":true,"show_keys":false})
	check(s.enter("trail")=="","携针再次出发")
	g._sync(true)
	settle()
	place("pump",895,1)
	rummage_box()
	p=g.panel.pack
	if not p: return
	await shot("08-return")
	click(p._inner.get_center())
	if g.panel.page!="lock":
		check(false,"鼠标点铅封")
		return
	var c=g.panel.get_child(0)
	c.set_process(false)
	var air:float=s.run.remaining
	hold(KEY_E,true)
	c._process(.94)
	check(c.tension.jam and s.run.remaining==air,"角度不对只会卡住")
	await shot("09-jam")
	g._background(true)
	hold(KEY_E,false)
	g._background(false)
	check(not c.tension.pressure and c.tension.turn==0.,"失焦松开工具")
	key(KEY_ESCAPE)
	check(Seal.state(s,PUMP)=="sealed" and s.skills.progress.pick==0,"半途退出不破封")
	key(KEY_C)
	await solve(true,false,"10-pry")
	p=g.panel.pack
	check(p and Seal.state(s,PUMP)=="open" and s.skills.progress.pick==1,"开过一次")
	if not p: return
	var uid:String=p.search.current(s.inv)
	check(uid!="" and s.inv.items[uid].kind=="harbor_compass" and s.inv.items[uid].loc==PUMP,"开锁没有代拿")
	if uid=="": return
	check(s.inv.move(uid,"bag")!="" and not p._has_case(),"未辨认不能直接拿走或再撬")
	g.step(1.)
	var snap:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	var copy=Session.new()
	check(copy.restore(snap) and copy.inv.field.concealed(uid) and Seal.state(copy,PUMP)=="open","半途读档仍是同一件")
	snap.harbor.trail.seals[PUMP]="sealed"
	check(not Session.new().restore(snap),"不能用完好的封条再开一遍")
	snap.harbor.trail.seals.erase(PUMP)
	check(not Session.new().restore(snap),"缺少封条状态拒读")
	key(KEY_ESCAPE)
	key(KEY_E)
	p=g.panel.pack
	if not p: return
	for i in 140:
		if not s.inv.field.concealed(uid): break
		g.step(.1)
	await shot("11-find")
	p._center_on(uid)
	key(KEY_V)
	await shot("12-compass")
	key(KEY_ESCAPE)
	key(KEY_F)
	check(s.inv.items[uid].loc=="bag" and s.inv.move(uid,PUMP)=="" and s.inv.move(uid,"bag")=="","放回再取原件")
	key(KEY_ESCAPE)
	copy=Session.new()
	var valid:bool=copy.restore(JSON.parse_string(JSON.stringify(s.dump())))
	check(valid,"携带绝品可以续玩")
	if valid:
		copy.run.remaining=0.
		var reason:String=copy.finish(false)
		check(copy.inv.items[uid].loc==PUMP and not copy.flow.counter_book.arrivals and "滤罐" in reason and copy.inv.info("harbor_compass").name in reason,"耗尽时归还同一件，点明没带回的货")
	var result:String=s.finish(true)
	check("绝品" in result and s.inv.items[uid].home=="" and s.flow.counter_book.arrivals.has(uid),"撤离才入账")

func two_pins() -> void:
	start(7)
	var s=g.s
	g._apply_access({"ink":true,"quiet_motion":true})
	s.skills.saw_lock=true
	s.skills.progress.pick=0
	s.skills.studied.pick=6
	s.inv.add("lockpick","bag",70,"手作台")
	var at:="tunnel" if Seal.posted(s.draw_seed,7,"tunnel") else "plaza"
	var row:Dictionary=s.harbor.trail.SEGMENTS[at]
	place(at,row.box,Sections.sections[at].box)
	check(s.run.patrols.size()>0,"押货人已到场")
	if not s.run.patrols: return
	var guard:Dictionary=s.run.patrols[0]
	check(guard.floor==s.level and not guard.peaceful,"守在双封同一层")
	guard.x=s.feet.x+84.
	s.run.noise(s.feet.x,s.level,1100.)
	check(guard.get("sense",{}).get("task")=="listen","押货人听到响动")
	for n in 3:
		check(s.run.pulse(s.feet.x,s.level)=="","近身出手")
		s.run.encounter.step(s.run,.45,s.feet.x,s.level)
	check(guard.gone and s.run.cleared==1,"应战后再开箱")
	rummage_box()
	if not g.panel.pack: return
	key(KEY_C)
	await solve(false,true,"13-deep")
	check(Seal.state(s,row.bin)=="open" and s.skills.progress.pick==1,"双锁只结算一次")

func draws() -> void:
	for pair in Seal.POSTS:
		for date in range(1,16):
			check(Seal.posted(17,date,pair[0])!=Seal.posted(17,date,pair[1]),"每对街段只押一处")
			check(Seal.posted(17,date,pair[0])!=Seal.posted(17,date+1,pair[0]),"次日换岗")
	for site in ["pump","silo","tunnel","villa_secret"]:
		var reds:=0
		for i in 2000:
			var item:=Seal.draw(i,4,site,"lanes")
			if Seal.Grade.is_red(item.kind): reds+=1
			if i<25: check(item==Seal.draw(i,4,site,"lanes"),"取消重进不能重抽")
		check(absi(reds-Seal.chance(site)*20)<60,"掉落分布 "+site+" "+str(reds))

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	draws()
	await lesson()
	await two_pins()
	g.queue_free()
	await create_timer(.2).timeout
	print("Seals ",checks," checks, ",failed," failed")
	quit(int(failed!=0 or checks<55))
