extends "res://tests/facilities_ui.gd"
## 机身日志和手记里的楼层图。设备实际安装、改名，按键鼠标都只收图。
const Book=preload("res://ui/journal.gd")
const Fixture=preload("res://tests/trading_fixture.gd")
const Stock=preload("res://shop/supplies.gd")
const T=preload("res://ui/theme.gd")
const Keys=preload("res://ui/keymap.gd")
const NAME="东码头修船厂夜班工具和零件柜"
var book
var chart

func fresh()->void:
	if is_instance_valid(g): g.free()
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.s.day.day=4
	g.s.day.cash=100000
	g.s.day.hour=18
	g.s.day.shop="closed"
	Fixture.prepare(g.s)
	g.world.markers=false
	g.panel.instant=true
	ready_view("normal")

func ready_view(style:String)->void:
	g._apply_access({"large":style=="large","ink":style=="ink","quiet_motion":true,"show_keys":false})
	g._sync(true)
	for i in 18: g._process(1./60.)

func open_plan()->void:
	key(KEY_P)
	hit("page/bulletin")
	hit("journal")
	book=null
	chart=null
	if not g.panel.card:
		check(false,"手记未打开")
		return
	for child in g.panel.card.get_children():
		if child is Book: book=child
	check(book!=null and book.floors!=null,"从机身手记找到本楼剖面图")
	if not book or not book.floors: return
	click(book.floors.get_global_transform()*(book.floors.size*.5))
	chart=book.chart
	check(chart!=null and chart.visible,"打开楼层纸")

func close_plan(use_mouse:=false)->void:
	if chart==null: return
	var before:Dictionary=g.s.dump().duplicate(true)
	var face:int=g.world.facing
	if use_mouse and not chart._labels.is_empty():
		var at:Rect2=chart._labels.values()[0]
		click(chart.get_global_transform()*chart._sheet.transform*at.get_center())
	else:
		key(KEY_RIGHT)
		key(KEY_UP)
		key(KEY_ENTER)
	check(g.panel.page=="journal" and book.chart==null and book.floors.has_focus(),"收楼层图，焦点还在刚才那页")
	if book.chart: key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(g.panel.page=="bulletin","原路回日志")
	key(KEY_ESCAPE)
	check(g.panel.page=="mobile","回机身")
	key(KEY_ESCAPE)
	check(not g.panel.visible and g.world.goal=="" and g.s.dump()==before and face==g.world.facing,"合起纸与机身不走、不换层、不动货")

func shot(label:String)->void:
	preload("res://tests/visible_copy.gd").review(root,label,check)
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if folder.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"截取 "+label)

func examine(label:String)->void:
	var previous:Array[Rect2]=[]
	var names:=[]
	for glyph in "雾港杂货铺楼层图街区低潮东西涨第日B1F203456789":
		check(chart.NOTES.has_char(glyph.unicode_at(0)),label+" 原笔迹 "+glyph)
	check(chart._selected=="" and g.world.goal=="",label+" 打开不自动圈答案")
	check(chart._pen==(Color("101715") if T.deep else T.PEN),label+" 墨色和模式一致")
	for id:String in chart._labels:
		var rect:Rect2=chart._labels[id]
		var title:String=chart._caption(id)
		var size:=T.story().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,T.px(T.BODY))
		var region:=label+" "+title
		names.append(title)
		check(rect.size.x>=size.x+16 and rect.size.y>=size.y,region+" 实际字号整句放得下")
		check(T.SAFE.encloses(chart.get_global_transform()*chart._sheet.transform*rect),region+" 在视口安全边界内")
		check(Rect2(125,144,925,414).encloses(rect.grow(4)),region+" 在楼板范围内")
		check(rect.end.x<=chart._steps.x-8 or rect.position.x>=chart._steps.y+8,region+" 不压楼梯")
		for other in previous: check(not other.grow(4).intersects(rect.grow(4)),region+" 笔圈和文字互不压住")
		previous.append(rect)
		check(not title.contains("·") and not title.contains(NAME),region+" 无状态和长机器名")
		var pos:Vector2=chart.get_global_transform()*chart._sheet.transform*rect.get_center()
		var move:=InputEventMouseMotion.new()
		move.position=pos
		move.global_position=pos
		move.relative=Vector2(4,3)
		root.push_input(move,true)
		check(chart._selected==id and g.world.goal=="",region+" 实际指针命中只画铅笔圈")
	if not g.s.away():
		var till:="收银台" if g.s.day.shop=="open" else "理货台"
		check(till in names and "临街门" in names,label+" 前门和柜台按眼前用途落笔")
		check(chart._labels.has("handbench")==g.world.places.has("handbench"),label+" 能用手作台时才画台灯")
		if chart._labels.has("handbench"):
			check(chart._points.handbench[0]==g.world.places.handbench[0] and chart._points.handbench[1]==2,label+" 手作台和现场同层同位")
		check(chart._labels.has("delivery")==(g.s.flow.supply_serial>0),label+" 摆过铁箱才记雨棚")
		check(chart._lid_up==g.world.places.has("delivery"),label+" 有实物能取才画开盖")
		if chart._labels.has("delivery"):
			check(chart._points.delivery[0]==Stock.DELIVERY_X and chart._points.delivery[1]==1,label+" 雨棚放在一楼送货位置")
		check(chart._levels==([0,1,2,3] if g.s.facilities.expansions.has("third") else [1,2]),label+" 不提前展示未扩建的楼层")
	else:
		for row in g.s.harbor.ROUTES.values():
			if not row.name.is_empty(): check(row.name not in names,label+" 不展示别栋建筑 "+row.name)
		for hidden in ["handover","referral","trunk","boarding","radio","shades","shipment"]:
			check(not chart._labels.has(hidden),label+" 不揭开隐藏人物、物资或线索 "+hidden)
		for name in names: check("×" not in name and "拉下" not in name and "缺" not in name,label+" 不写谜底或配料")
	check(not names.is_empty() and names.size()<=13,label+" 只收录少量实物地标")
	print("Plan ",label," / ",chart._labels.size(),"  ",names)

func view(label:String,mouse:=false)->void:
	open_plan()
	if chart==null: return
	await process_frame
	examine(label)
	if chart._labels.has("handbench"): chart._select("handbench")
	await shot(label)
	close_plan(mouse)

func remapped()->void:
	var old:=Keys.dump()
	check(Keys.rebind(KEY_M,KEY_U)=="","改绑合图键")
	open_plan()
	if chart:
		key(KEY_M)
		check(book.chart==chart,"原地图键失效")
		key(KEY_U)
		check(book.chart==null and book.floors.has_focus() and g.world.goal=="","改绑后只合图")
		for i in 3: key(KEY_ESCAPE)
		check(not g.panel.visible and g.world.goal=="","改绑后照常返回现场")
	Keys.restore(old)

func fill_shop()->void:
	var s=g.s
	var f=s.facilities
	for room in ["base","base_plus","third","third_plus","ground","up","yard","roof"]:
		check(f.buy(s,room,true)=="","现场扩建 "+room)
	for plan in ["stove","cabinet"]:
		check(f.buy(s,plan)=="","备齐图纸 "+plan)
	for x in C.COUNTER_SITES:
		check(f.place(s,"cabinet",supply(C.PLANS.cabinet[3]),x,1,1,false)=="","收银台下的实柜 "+str(x))
	for zone in C.spans(f.expansions,"stove"):
		var level:int=zone[0]
		var x:int=zone[1]
		while x<zone[2]:
			var width:=C.placed_width("stove",1,false,level,x)
			x+=width/2
			if x+width/2>zone[2]: break
			if f.blocked(s,x,level,1,"stove")!="":
				x-=width/2-1
				continue
			var result:String=f.place(s,"stove",supply(C.PLANS.stove[3]),x,level,1,false)
			check(result=="","安装蒸烤炉 "+str([level,x])+" "+result)
			if result!="": break
			x+=width/2+3
	var count:=0
	for id in f.units:
		var u:Dictionary=f.units[id]
		if u.level not in range(4): continue
		s.level=u.level
		s.feet=Vector2(f.approach(u),765-u.level*150)
		check(f.rename_unit(s,id,NAME)=="" and u.name==NAME and NAME.length()==14,"长名机器 "+id)
		count+=1
	check(count>=57,"四层实际装满的机器和柜子")
	for zone in C.spans(f.expansions,"stove"):
		var room_left:=false
		for x in range(zone[1],zone[2]):
			if f.blocked(s,x,zone[0],1,"stove")=="": room_left=true; break
		check(not room_left,"各段不能再塞下同款同向蒸烤炉 "+str(zone))
	print("Installed and renamed ",count)
	s.level=2
	s.feet=Vector2(578,465)

func run()->void:
	fresh()
	await view("01-first")
	remapped()
	g.s.flow.rank=7
	g.s.market.flags.shop_rank=7
	check(Stock.order(g.s,"meal",g.s.flow.supply_serial)=="","批发后铁箱才挂到雨棚下")
	ready_view("large")
	await view("02-wait",true)
	g.s.day.day=g.s.flow.deliveries.front().eta
	g.s.flow.acknowledged=g.s.day.day
	fill_shop()
	for mode in ["normal","large","ink"]:
		ready_view(mode)
		await view("03-dense-"+mode,true)
	var pending:int=g.s.flow.deliveries[0].uid
	check(Stock.collect(g.s,pending)!="","楼层纸上的铁箱不能远程领货")
	g.s.level=1
	g.s.feet=Vector2(Stock.DELIVERY_X,615)
	check(Stock.collect(g.s,pending)=="","人到真实箱边才能拿货")
	ready_view("large")
	await view("04-empty")
	g.s.day.shop="open"
	ready_view("normal")
	await view("04-open")
	for area in ["ferry","factory","apartment","depot","subway","office","scrapyard","fringe","club"]:
		fresh()
		var s=g.s
		for gate in s.harbor.STREET_DOORS: s.harbor.shortcuts[gate]=true
		check(s.enter(area)=="","实地进入 "+area)
		ready_view("large")
		await view("05-"+area,true)
	g.queue_free()
	await process_frame
	print("Floor plan ",checks," checks, ",errors," failed")
	quit(int(errors>0 or checks<1000))
