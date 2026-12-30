extends "res://tests/trail_map.gd"
## 不从菜单寻路。关掉按键和标记，沿楼梯、货架和窗下的灯找回原处。
const Stock=preload("res://shop/supplies.gd")
const Marks=preload("res://world/shop_landmarks.gd")
const Gesture=preload("res://tests/shop_gesture.gd")

func _walk(frames:int,axis:=0)->void:
	for i in frames: g.step(1./60.,axis)

func _start_at(x:float,level:int)->void:
	g.panel.clear()
	g.s.level=level
	g.s.feet=Vector2(x,765.-level*150.)
	g._sync(true)
	_walk(64)

func _to(x:float)->void:
	var direction:=signi(int(x-g.s.feet.x))
	for i in 480:
		if (x-g.s.feet.x)*direction<=0. or g.panel.visible: break
		g.step(1./60.,direction)
	_walk(12)
	check(absf(g.s.feet.x-x)<8.,"步行到 "+str(x)+"，实际 "+str(g.s.feet))

func _point(id:String)->void:
	var pin:Vector2=g.world.pin(id)
	check(g.world.at_pointer(pin)==id,"站在附近能指到 "+id)
	click(g.world.stage.to_global(pin))
	_walk(12)

# 只比同一世界位置在两次拍照的变化。镜头会跟着人，不能以固定屏幕像素判断。
func _light(at:Vector2,radius:float)->float:
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return -1.
	var frame:=root.get_texture().get_image()
	var scale:=minf(frame.get_width()/1600.,frame.get_height()/900.)
	var screen:Vector2=(g.world.stage.to_global(at)-Vector2(800,450))*scale+Vector2(frame.get_size())*.5
	var span:=maxi(1,roundi(g.world.stage.scale.x*radius*scale))
	var rect:=Rect2i(Vector2i(roundi(screen.x),roundi(screen.y))-Vector2i.ONE*span,Vector2i.ONE*span*2)
	if not Rect2i(Vector2i.ZERO,frame.get_size()).encloses(rect):
		check(false,"可交互物件超出取景 "+str(at))
		return -1.
	var mean:=0.
	for x in range(rect.position.x,rect.end.x):
		for y in range(rect.position.y,rect.end.y):
			mean+=frame.get_pixel(x,y).get_luminance()
	return mean/rect.get_area()

func _front_row()->void:
	# 同种货物分散放置时，先露出不同样品。容量外的库存也不能被视图改动。
	var items:=[]
	for kind in ["meal","meal","water","bread","cup","coffee","screw"]:
		items.append({"id":items.size(),"kind":kind})
	var initial:=items.duplicate(true)
	var shown:=Marks.sideboard_row(items)
	check(shown.map(func(i):return i.id)==[0,2,3,4,5],"柜前先看不同货")
	check(Marks.sideboard_row(items.slice(0,3)).map(func(i):return i.id)==[0,2,1],"余位露同一种货")
	check(items==initial and Marks.sideboard_row([]).is_empty(),"取景不移动原件")

func run()->void:
	_front_row()
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.panel.clear()
	g.notice.hide()
	g._apply_access({"quiet_motion":false,"show_keys":false})
	g.world.markers=false
	var s=g.s
	var m=g.world
	s.flow.stage="trading"
	s.flow.rank=1
	s.flow.flags={"mobile":true,"read_tip":true,"bag":true,"till":true,"shelf":true,"sign":true,"sale_days":1,"last_sale":2}
	s.day.shop="closed"
	s.day.day=3
	s.day.cash=500
	s.day.hour=22
	s.inv.opening_kit=false
	var cord:String=s.inv.add("cord","bag",72,"旧街")
	check(not cord.is_empty(),"早班前只带回一股绳")
	s.flow.acknowledged=2
	s.trade.queue.clear()
	_start_at(407,2)
	check(not m.markers and not m.show_keys and not m.places.has("handbench"),"夜深工位无操作")
	await shot("bench-out")
	var bulb:=Marks.BENCH_FOOT-Vector2(0,15)
	var cold:=_light(bulb,4)
	s.day.hour=8
	s.day.shop="fresh"
	_start_at(407,2)
	check(m.places.has("handbench"),"清早可在灯下干活")
	check(m.at_pointer(Marks.BENCH_FOOT-Vector2(0,14))=="handbench","亮灯落在手作台热区，右侧图纸另开")
	await shot("bench-lit")
	if cold>=0.: check(_light(bulb,4)>cold+.12,"开工时同一盏灯亮起来")
	_to(580)
	check(m.nearby()=="handbench","工具和装配图分开")
	_walk(42)
	await shot("bench-near")
	if cold>=0.: check(_light(bulb,4)>cold+.12,"站到桌前，灯不会被老雷或转场遮住")
	key(KEY_E)
	check(g.panel.page=="desk","走到手作桌按下操作键")
	key(KEY_ESCAPE)
	check(not g.panel.visible and m.goal=="","取消留在桌前")
	_point("handbench")
	check(g.panel.page=="desk","再次点击工具")
	key(KEY_ESCAPE)
	check(s.inv.items.has(cord) and Gesture.walk(g,"shelf"),"取消后亲自下楼，货没动，途中不代走")
	_to(726)
	_walk(38)
	check(not Marks.has_box(s),"从没付过批发单的住处不出现配送箱")
	await shot("shelf-empty")
	var goods:=Vector2(887,Marks.LEDGE_Y-11)
	var bare:=_light(goods,8)
	for kind in ["bread","cup","coffee","meal"]:
		check(Stock.local_buy(s,kind,s.day.day,Stock.local_left(s,kind))=="","旧街摊直送副柜 "+kind)
	g._sync()
	_walk(16)
	check(s.inv.list_at("kitchen").size()==4,"副柜收到四种旧街实物")
	await shot("shelf-has")
	if bare>=0.: check(_light(goods,8)>bare+.06,"副柜收到咖啡后有实物")
	s.inv.set_bin_enabled("kitchen",false)
	g._sync()
	_walk(12)
	check(s.inv.list_at("kitchen").size()==4 and not s.inv.bin_enabled("kitchen"),"停卖未动副柜里的货")
	await shot("shelf-private")
	s.inv.set_bin_enabled("kitchen",true)
	g._sync()
	_to(895)
	_point("kitchen")
	check(g.panel.page=="pack" and g.panel.arg=="kitchen","副柜前点货")
	key(KEY_ESCAPE)
	_walk(12)
	key(KEY_E)
	check(g.panel.page=="pack" and g.panel.arg=="kitchen","副柜前按键复访")
	key(KEY_ESCAPE)
	_to(1212)
	s.flow.rank=2
	s.flow.flags.port=true
	check(Stock.checkout(s,["meal","water"],s.flow.supply_serial)=="","合单送货")
	g._sync()
	_walk(16)
	var saved:int=s.day.cash
	check(not m.places.has("delivery") and Marks.has_box(s) and Marks.arrived(s)==0 and s.flow.deliveries.size()==2,"货还在路上，箱子合着")
	check(Marks.replaces_trough(s) and m.house._trough_removed,"首笔订货挪开檐下的空土槽和槽底")
	s.industry.fields[0]={"kind":"grain"}
	check(not Marks.replaces_trough(s),"有作物时保留土槽")
	s.industry.fields[0]={}
	await shot("box-wait")
	var waybill:=Marks.DELIVERY_FOOT-Vector2(10,34)
	var shut:=_light(waybill,6)
	s.day.day=s.flow.deliveries.front().eta
	g._sync()
	_walk(18)
	check(m.places.has("delivery") and Marks.arrived(s)==2 and not Stock.delivery_near(s),"窗下到货，还没走过去")
	check(m.at_pointer(Marks.DELIVERY_FOOT-Vector2(0,36))=="delivery","搭扣对着配送箱热区")
	await shot("box-arrived")
	if shut>=0.: check(_light(waybill,6)>shut+.07,"已到的货签可辨")
	if m.places.has("delivery"):
		click(m.stage.to_global(m.pin("delivery")))
		_walk(15)
		check(not g.panel.visible and not Stock.delivery_near(s) and m.goal=="","隔着墙不能自动领货")
		_to(1320)
		check(m.nearby()=="delivery","站到箱锁一侧")
		_point("delivery")
		check(g.panel.page=="delivery","近看配送箱")
		key(KEY_ESCAPE)
		_walk(12)
		check(not g.panel.visible and s.flow.deliveries.size()==2,"合上箱子不自动拿取")
		key(KEY_E)
		check(g.panel.page=="delivery","按键重开配送箱")
		if g.panel.page=="delivery":
			press("receive/1")
			g.command("receive/1")
			check(s.flow.deliveries.size()==1 and Marks.arrived(s)==1 and s.inv.count_kind("meal")==2,"原件只领一次")
			if g.panel.page=="delivery": key(KEY_ESCAPE)
			_to(1212)
			await shot("box-part")
			_to(1320)
			key(KEY_E)
			press("receive_stock/2")
			if g.panel.page=="delivery": key(KEY_ESCAPE)
			_to(1212)
			check(not m.places.has("delivery") and s.flow.deliveries.is_empty() and Marks.has_box(s) and Marks.arrived(s)==0,"空箱合盖，不再能领")
			check(s.day.cash==saved and s.inv.list_at("kitchen").size()==5,"整单后取货不再扣钱")
			await shot("box-empty")
			_to(726)
			await shot("shelf-claimed")
			check(Stock.checkout(s,["water"],s.flow.supply_serial)=="","再订一单")
			check(Stock.checkout(s,["cloth"],s.flow.supply_serial)=="","同日订第二单")
			check(Stock.checkout(s,["cell"],s.flow.supply_serial)=="","同日订第三单")
			s.day.day=s.flow.deliveries.front().eta
			s.day.hour=21
			_start_at(1212,1)
			check(Marks.arrived(s)==2 and s.flow.deliveries.size()==3,"只显示到箱的两单，第三单还在路上")
			await shot("box-several")
			_to(1320)
			key(KEY_E)
			check(g.panel.page=="delivery" and not button("receive/5"),"未到货没有领取动作")
			g._background(true)
			g._background(false)
			check(Marks.arrived(s)==2 and s.flow.deliveries.size()==3,"失焦不自动取货")
			if g.paused: key(KEY_ESCAPE)
			if g.panel.page=="delivery": key(KEY_ESCAPE)
			_start_at(1212,1)
			check(Marks.arrived(s)==2,"复访仍在原处")
	g.queue_free()
	await create_timer(.3).timeout
	print("Shop landmarks ",checks," checks, ",failed," failed")
	quit(int(failed>0))
