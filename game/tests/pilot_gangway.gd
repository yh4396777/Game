extends "res://tests/coastal.gd"
## 从理货台一路按住横向移动。关掉热区和按键提示，原生截取沿路机位。
const Hands=preload("res://tests/shop_gesture.gd")
const Supplies=preload("res://shop/supplies.gd")
const RAIL:=Vector2(1540,582)
const HATCH:=Vector2(1562,543)
const TREAD:=Vector2(1509,613)

func shot(name:String)->void:
	preload("res://tests/visible_copy.gd").review(root,name,check)
	await super.shot(name)
	if live:
		var image:=FileAccess.open(OS.get_environment("APPDATA")+"/"+name+".png",FileAccess.READ)
		check(image!=null and image.get_length()>0,"实机留图 "+name)

func _mouse(at:Vector2)->void:
	var point:Vector2=g.world.stage.to_global(at)
	Hands.mouse(g,point,true)
	Hands.mouse(g,point,false)

func _idle(steps:=44)->void:
	for i in steps: g.step(1./60.)

func _check_swell(moving:bool)->void:
	var house=g.world.house
	var low:=INF
	var high:=-INF
	for i in 56:
		house._process(.1)
		var y:float=house._mooring.position.y
		low=minf(low,y)
		high=maxf(high,y)
	if moving:
		check(high-low>.8 and maxf(absf(low),absf(high))<1.2,"船随水动，舷梯仍搭在门槛上")
	else:
		check(is_zero_approx(low) and is_zero_approx(high),"减少动态时船身停稳")

func _walk(x:int,label:String)->void:
	for i in 600:
		if g.panel.visible or g.world.goal!="" or s.feet.x>=x: break
		g.step(1./60.,1)
	check(s.feet.x>=x and not g.panel.visible and g.world.goal=="",label+" 只走路，不代开")
	_idle()
	await shot(label)

func _empty()->void:
	start_sea(8,3)
	g._apply_access({"show_keys":false,"quiet_motion":false,"large":false,"ink":false})
	g.world.markers=false
	g.focus_lost=false
	for item in s.inv.list_at("bag"): s.inv.remove(item.id)
	s.day.cash=0
	g._sync(true)
	await process_frame
	var stock:Dictionary=s.inv.items.duplicate(true)
	var coast:Dictionary=s.coast.dump()
	check(not g.world.markers and not g.panel.show_keys and s.inv.list_at("bag").is_empty(),"无按键、无标记、空背包")
	check(g.world.house._mooring.visible and g.world.house._launch and g.world.places.pilot[2]=="登船","船在后栈桥，只说当前动作")
	check(not s.coast.launch_ready(s),"理货台不能上船")
	await _walk(524,"00-till")
	await _walk(1024,"01-stairs")
	await _walk(1222,"02-door")
	check(g.world.at_pointer(HATCH)=="pilot","室内能看见舱门")
	_mouse(HATCH)
	check(not g.panel.visible and g.world.goal=="" and not s.coast.launch_ready(s),"远点舱门不能传送或代走")
	_idle(150)
	await _walk(1350,"03-exit")
	await _walk(1420,"04-deck")
	await _walk(1496,"05-boat")
	var feet:Vector2=s.feet
	check(g.world.nearby()=="pilot" and s.coast.launch_ready(s),"人到舷梯前才能登船")
	check(g.world.at_pointer(RAIL)=="pilot" and g.world.at_pointer(HATCH)=="pilot","扶手与船门同一热区")
	check(g.world.at_pointer(TREAD)=="pilot" and g.world.at_pointer(Vector2(1477,590))!="pilot","最下一级可以踩，旁边土槽不能当梯子")
	_check_swell(true)
	Hands.tap(g,KEY_E)
	check(g.panel.page=="pilot","键盘上船")
	if g.panel.page!="pilot": return
	g.panel.card.set_process(false)
	check(g.panel._choices.is_empty() and g.panel.card.course.slip==1.,"空船没有虚构的货或操作表")
	await shot("06-aboard")
	Hands.tap(g,KEY_ESCAPE)
	check(not g.panel.visible and g.world.nearby()=="pilot" and s.feet==feet,"取消回到起点")
	check(s.coast.dump()==coast and s.day.cash==0 and s.inv.items==stock,"无运单、预扣或货物变化")
	_idle()
	await shot("07-revisit")
	_mouse(RAIL)
	check(g.panel.page=="pilot","从舷梯登船")
	if g.panel.page!="pilot": return
	if not _visit("R"): return
	check(s.coast.landing=="R" and not s.coast.voyage and not s.coast.trips,"空船认路，靠岸不成交")
	if not _visit(""): return
	_idle()
	check(not g.panel.visible and g.world.nearby()=="pilot" and s.feet==feet,"空船返家仍在同一舷梯")
	check(not s.coast.voyage and not s.coast.trips and s.day.cash==0 and s.inv.items==stock,"空手不增加航次、返礼或回款")
	await shot("08-home")
	_mouse(TREAD)
	check(g.panel.page=="pilot","返家后点脚边第一级再登船")
	if g.panel.page=="pilot": Hands.tap(g,KEY_ESCAPE)

func _availability()->void:
	start_sea(8,2)
	await _walk(1496,"09-unrepaired")
	check(not g.world.house._mooring.visible and not g.world.places.has("pilot"),"未修船不画船和舷梯")
	start_sea(8,3)
	s.day.shop="open"
	s.day.hour=10
	g._sync(true)
	await _walk(1496,"10-trading")
	check(g.world.house._mooring.visible and not g.world.house._launch and not g.world.places.has("pilot"),"营业收梯，船仍在")
	_mouse(HATCH)
	check(not g.panel.visible and not s.coast.launch_ready(s),"营业点船门不能出航")

func _busy()->void:
	start_sea(8,7,true,true)
	var err:String=Supplies.order(s,"water",s.flow.supply_serial)
	check(err=="","下单测试配送箱 "+err)
	if err!="": return
	fresh(s.flow.deliveries[0].eta)
	s.day.hour=19
	s.day.shop="closed"
	var uid:String=s.inv.add("grain_seed","shelf",75,"试种")
	check(uid!="" and s.industry._plant(s,1,uid)=="","梯后留着真实的种植槽")
	var fields:Array=s.industry.fields.duplicate(true)
	var delivery:Array=s.flow.deliveries.duplicate(true)
	g._sync(true)
	await _walk(1350,"11-delivery")
	check(g.world.nearby()=="delivery","先到配送箱")
	Hands.tap(g,KEY_E)
	check(g.panel.page=="delivery","配送箱可独立打开")
	Hands.tap(g,KEY_ESCAPE)
	await _walk(1496,"12-evening")
	check(g.world.nearby()=="pilot" and g.world.house._launch,"配送箱不挡舷梯")
	_mouse(HATCH)
	check(g.panel.page=="pilot","从船门登船")
	if g.panel.page=="pilot":
		Hands.tap(g,KEY_ESCAPE)
		check(s.industry.fields==fields and s.flow.deliveries==delivery,"登船不取货、不挪种植槽")
	# 按暴雨晚间布景，后槽有成熟植株，供水管和待取箱同时在场。
	var water:String=s.inv.add("raw","shelf",73,"试种")
	check(water!="" and s.industry._irrigate(s,1,water,false)=="","给梯后植株浇水")
	s.industry._grow(s)
	s.day.day=16
	s.day.hour=22
	s.day.waterworks=true
	g._sync(true)
	_idle()
	_check_swell(false)
	check(g.world.weather.intensity>.65 and not s.industry.fields[1].ready.is_empty(),"暴雨夜，槽内仍有庄稼")
	check(g.world.nearby()=="pilot" and g.world.at_pointer(HATCH)=="pilot","植株与供水管不抢舱门")
	await shot("13-storm")
	s.day.pressure=5
	g._sync()
	check(not g.world.house._launch and not g.world.places.has("pilot"),"体力不足收梯")

func run()->void:
	live=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await _empty()
	await _availability()
	await _busy()
	await _farewell("Pilot gangway")
