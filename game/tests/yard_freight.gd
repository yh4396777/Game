extends "res://tests/street_salvage.gd"
const Deck=preload("res://raid/road_decks.gd")
const Life=preload("res://raid/streetscape.gd")
## 第一次从铺门走到印布轴，沿检修阶回站台。全程用实际脚点，不补气、不清巡逻。
const Sort=preload("res://shop/sorting.gd")
const Landed=preload("res://shop/landed_goods.gd")
var via:=[]
var count_motion:=0.

func pos()->String:
	var t=g.s.harbor.trail
	return str(t.road.get("index",t.at),"/",g.s.level)

func go(where:String,x:int,d:int)->bool:
	for i in 700:
		if via.is_empty() or via.back()!=pos():
			via.append(pos())

		if pos()==where and absf(g.s.feet.x-x)<=1.1:
			return true
		if g.panel.visible:break
		var dt:=.025
		if pos()==where:
			d=signi(int(roundf(x-g.s.feet.x)))
			dt=minf(dt,absf(g.s.feet.x-x)/332.)
		g.step(dt,d)
		count_motion+=dt
		if g.world._fade>0.:
			for j in 48:
				if g.world._fade<=0.:break
				g.step(.025)

	check(false,"走不到 "+where+" x"+str(x))
	return false

func action(where:String,expected:String,keycode:=KEY_E)->void:
	check(g.world.nearby()==expected or keycode in [KEY_S,KEY_W],"靠近 "+expected)
	key(keycode)
	for i in 480:
		g.step(1./60.)
		if i>60 and not g.world.gate_work and g.world._fade<=0. and not g.world.stair and g.world.goal=="" and g.world.destination<0:break

	check(pos()==where,"经过 "+expected+" 到达 "+where)

func test():
	start(2)
	g.world.markers=false
	g.panel.show_keys=false
	if g.notice.visible:g.step(g.countdown+.01)
	var t=g.s.harbor.trail
	if not go("laundry/1",905,1):return
	action("pump/1","bypass_drain")
	if not go("28/1",514,1):return
	await shot("print-28-west")
	action("15/1","road_spur_w")
	check(t.yards.is_empty() and not g.world.places.has("road_steps"),"未恢复转轴，十五段还没有近路")
	via=[]
	count_motion=0.
	await shot("print-15-arrive")
	if not go("13/1",733,-1):return
	await shot("print-13-top")
	action("13/0","road_steps",KEY_S)
	await shot("print-13-lower")
	if not go("14/0",720,1):return
	await shot("print-14-lower")
	if not go("15/0",878,1):return
	await shot("print-15-valve")
	if not go("16/0",724,1):return
	check(not g.world.places.has("road_steps") and not t.local_steam and t.yards.is_empty(),"印花轴尚未转动")
	await shot("print-16-roller")
	print("ROUTE ",via," horizontal approx ",snappedf(count_motion*332.,.1))
	action("16/0","road_work")
	await shot("print-16-unlocked")
	check(t.yards.get("print",0)==1 and g.world.places.has("road_steps"),"恢复布轴后能用检修梯")
	if not go("16/0",526,-1):return
	var s=g.s
	var loc:="waybox_0_46"

	key(KEY_E)
	check(g.panel.page=="salvage" and button("haul")!=null,"走到第三根索的拉手")
	if not button("haul"):return
	var c:=Life.cable(s)
	check(c.get("loc")==loc and c.direct and c.slot==2 and Life.lines_at_winch(s).size()==1,"三号索直连作坊原箱，没有报货机")
	var before:int=s.inv.items.size()
	check(g.panel.salvage._tags[2].sample==preload("res://ui/indigo_goods.gd").ROLL,"作坊三号索挂蓝印油布样签")
	var kept:String=s.inv.add("oilskin",loc,65,"柜里存的")
	check(kept!="" and g.panel.salvage._cargo(c).sample=="oilskin","自存普通布不借索号变蓝印")
	s.inv.remove(kept)
	await shot("coil-ticket")
	var handle:=Vector2(667,481)
	mouse(handle,true)
	settle(15)
	click(handle,MOUSE_BUTTON_RIGHT)
	mouse(handle,false)
	check(not g.panel.salvage.holding() and s.inv.items.size()==before and t.due(loc,2),"右键停下绞盘，不发货")
	mouse(handle,true)
	use_key(true)
	use_key(false)
	check(g.panel.salvage.holding(),"按键抬起不打断鼠标握持")
	check(g.panel.salvage.handle_cursor(handle)==Input.CURSOR_DRAG and g.panel.salvage.holding(),"手按实物握把开始摇索")
	settle(80)
	await shot("coil-pull")
	var leave:=InputEventMouseMotion.new()
	leave.position=Vector2(820,434)
	leave.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(leave,true)
	check(not g.panel.salvage.holding(),"手离开摇柄时停止卷动，不领货")
	mouse(leave.position,false)
	key(KEY_ESCAPE)
	check(not s.inv.list_at(loc) and t.due(loc,2),"中断拉索不提前发货")
	key(KEY_E)
	use_key(true)
	settle(239)
	check(t.due(loc,s.day.day) and s.inv.items.size()==before,"手摇未满不出货")
	settle(1)
	use_key(false)
	check(g.panel.page=="pack" and g.panel.arg==loc,"拉到后要亲自开包")
	if g.panel.page!="pack":return
	search_freight()
	var stock:Array=s.inv.list_at(loc)
	check(stock.size()==1 and stock[0].kind=="oilskin","索上只有一卷油布")
	if not stock:return
	var original:Dictionary=stock[0].duplicate(true)
	var uid:String=original.id
	await shot("coil-box")
	key(KEY_F)
	key(KEY_ESCAPE)
	check(s.inv.items[uid].loc=="bag" and s.inv.items[uid].home==loc,"入包后仍为原卷")
	restore_probe("取油布后")
	key(KEY_E)
	check(g.panel.page=="salvage" and button("haul").disabled,"本夜不能再拉到第二张")
	key(KEY_ESCAPE)
	check(not s.harbor.TrailRun.haul(s,c) and s.inv.items.size()==before+1,"旧货签不能再领")
	# 另开一条复制分支去货栈验同箱，主线保持原脚点。
	var alternate:=Session.new()
	check(alternate.restore(JSON.parse_string(JSON.stringify(s.dump()))),"同版续走")
	alternate.harbor.trail.road.index=46
	alternate.level=Deck.street(alternate)
	alternate.feet.y=765.-150.*alternate.level
	Roads._arrive(alternate)
	check(not alternate.inv.list_at(loc) and alternate.inv.items.size()==before+1,"晚一步再到原货栈不重复出货")
	alternate.run.breathe(alternate.run.remaining)
	alternate.finish(false)
	check(alternate.inv.items[uid]==original,"中途撤回货回原格")
	if not go("16/0",1028,1):return
	action("16/1","road_steps",KEY_W)
	await shot("coil-return")
	if not go("15/1",462,-1):return
	action("28/1","road_spur_back")
	if not go("29/1",827,1):return
	await shot("coil-stop")
	key(KEY_E)
	check(button("board_home")!=null,"board stop")
	if button("board_home")==null:return
	press("board_home")
	check(not s.away() and t.platform=={"line":0,"index":29},"arrived shop")
	check(s.inv.items.has(uid) and s.inv.items[uid].home=="" and s.inv.items[uid].origin=="印花作坊 · 三号索","结算原卷并能认出印花作坊")
	check(Landed.special_oilskin(s.inv.items[uid]) and s.close_day()=="","真实上车带回才能分料")
	var sale:=Sort.quote(s,uid,"sell")
	var patch:=Sort.quote(s,uid,"upkeep")
	check(Sort.commit(s,sale)=="" and Sort.commit(s,patch)!="","卖掉原件不能再钉窗")


func run()->void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await test()
	g.queue_free()
	await create_timer(.2).timeout
	print("Yard freight ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<30))
