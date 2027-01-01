extends "res://tests/street_salvage.gd"
## 只布置站点和楼层。验单、拉索、翻盖、取物、实走到原箱都经实际输入。
const Life=preload("res://raid/streetscape.gd")
const Decks=preload("res://raid/road_decks.gd")
const R=preload("res://raid/receptacles.gd")
var seen_kinds:={}

func prepare(line:int,station:int,n:int,remote:bool) -> String:
	start(8)
	var s=g.s
	var t=s.harbor.trail
	# start() 在新开局上切到夜探，等床头独白自然结束。
	if g.notice.visible and g.notice.text==s.flow.INTRO_LINE: g.step(g.countdown+.01)
	t.arrive(Roads.LINKS[line][0])
	var base:=station*Roads.SPAN
	t.road={"line":line,"index":base+n}
	var street:=Decks.street(s)
	s.level=street
	if n==21:
		var layer:=Decks.live(s,base+n)
		if not layer or layer.stairs: return ""
		s.level+=layer.offset
	var row:=Life.fixture(s)
	check(row.get("kind")=="haul","货运绞盘所在层 %d/%d/%d"%[line,station,n])
	if row.get("kind")!="haul": return ""
	var loc:=Roads.bin_id({"line":line,"index":base+Life.CABLES[n]})
	if n==21:
		s.level=street
		s.feet=Vector2(row.x,765-150*street)
		check(not Life.cable(s),"同一脚点隔层不能拉货")
		s.level+=Decks.live(s,base+n).offset
	if n==34:
		t.road.index=base+30
		var supply:=Life.fixture(s)
		check(supply.get("kind")=="supply","货栈有配电闸")
		if not supply: return ""
		s.feet=Vector2(supply.x,765-150*s.level)
		g._sync(true)
		settle()
		key(KEY_E)
		check(t.power.has(Life.key(line,base+30)),"拉闸给本站送电")
		t.road.index=base+n
	s.feet=Vector2(row.x-(104 if remote else 0),765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle(60)
	g.step(2.25)
	check(t.due(loc,s.day.day) and not s.inv.list_at(loc),"未经拉动，原箱待补给")
	check(g.world.places.has("street_fixture"),"现场有绞盘")
	return loc

func manifest(loc:String) -> bool:
	return g.panel.page=="salvage" and g.panel.arg=="street_fixture" and g.panel.salvage and g.panel.salvage.loc==loc and button("haul")!=null

func walk_to_box(loc:String) -> void:
	var s=g.s
	var t=s.harbor.trail
	var target:=int(loc.get_slice("_",2))
	var dir:=1 if target>t.road.index else -1
	for i in 500:
		if t.road.index==target: break
		if s.level!=Decks.street(s) and g.world.places.has("road_steps"):
			approach("road_steps")
			for j in 360:
				g.step(1./60.)
				if not g.world.stair and g.world.destination<0: break
			check(s.level==Decks.street(s),"夹层沿现场梯口回到原街")
		g.step(.1,dir)
	check(t.road.index==target and g.world.places.has(loc),"沿街走到原货位 "+loc)
	if not g.world.places.has(loc): return
	approach(loc)
	check(g.panel.page=="pack" and g.panel.arg==loc and g.panel.pack._crate.kind==R.kind(loc),"原容器入口和绞盘通向同一只箱")
	if g.panel.page=="pack" and DisplayServer.get_name()!="headless":
		g.panel.pack._process(1.)
		await create_timer(.32).timeout
		await shot("empty-"+loc)
	key(KEY_ESCAPE)

func hauling(line:int,station:int,n:int,pointer:bool) -> void:
	var loc:=prepare(line,station,n,pointer)
	if loc=="": return
	var s=g.s
	var t=s.harbor.trail
	var label:="cable-%d-%d"%[line,n]
	var expected:Array=t.cargo(loc,s.day.day,s.draw_seed)
	var extra:=preload("res://raid/district_stock.gd").extra(s,loc,s.day.day,expected)
	if extra!="": expected.append(extra)
	var items:int=s.inv.items.size()
	var bag:int=s.inv.list_at("bag").size()
	var pin:Vector2=g.world.pin("street_fixture")
	var rim:=Vector2(pin.x+43.,s.feet.y-42.)
	check(g.world.at_pointer(pin)=="street_fixture" and g.world.at_pointer(rim)=="street_fixture","绞盘轮缘和货签均可点击")
	await shot(label+"-site")
	if pointer:
		key(KEY_E)
		check(not g.panel.visible and not Life.cable(s),"远处按键不能拉货")
		click(g.world.stage.to_global(rim))
		settle(48)
	else: key(KEY_E)
	check(manifest(loc),"核对货签 "+loc)
	if not manifest(loc): return
	var connection:=Life.cable(s)
	check(connection.powered==(n==34) and connection.east==(n!=34),"电源与来货方向")
	check(s.harbor.TrailRun.manifest(s,connection)==expected,"绞盘清单和本站应有实物一致")
	var air:float=s.run.remaining
	settle(64)
	check(air==s.run.remaining and s.inv.items.size()==items and t.due(loc,s.day.day),"看单不扣滤罐，不填货")
	check(button("haul").has_focus() and not button("salvage_take"),"只有拉近，未提供隔空拆取")
	var control:=button("haul")
	var words:=control.accessibility_name
	check(control.text=="" and control.get_global_rect().has_point(Vector2(667,481)),"拉索只从绞盘握把开始")
	check(R.label(loc) in words and (("通电" in control.accessibility_description)==connection.powered),"读屏能辨别箱体与供电")
	for node in g.panel.card.find_children("*","Label",true,false):
		check(not node.visible or node.text=="","现场不再铺一张报货单")
	for kind in expected:
		var red:=preload("res://raid/find_grade.gd").is_red(kind)
		check((s.inv.info(kind).name in words)!=red,"货签只报普通物资")
	await shot(label+"-tag")
	press("back")
	check(not g.panel.visible and not s.inv.list_at(loc) and t.due(loc,s.day.day),"放下货签不填货")
	key(KEY_E)
	check(manifest(loc),"再次按 E 仍可核对")
	if not manifest(loc): return
	air=s.run.remaining
	use_key(true)
	settle(18)
	use_key(false)
	settle(70)
	check(is_equal_approx(air-s.run.remaining,.3) and not s.inv.list_at(loc),"松手只扣实际用时")
	use_key(true)
	settle(15)
	air=s.run.remaining
	g._background(true)
	settle(22)
	g._background(false)
	settle(56)
	use_key(false)
	check(manifest(loc) and s.run.remaining==air and not g.panel.salvage.holding(),"失焦松手，复访不续拉")
	if not manifest(loc): return
	var at:=button("haul").get_global_rect().get_center()
	var span:=60 if n==34 else 240
	if pointer: mouse(at,true)
	else: use_key(true)
	settle(30)
	if n==2 or n==34: await shot(label+"-pull")
	settle(span-31)
	check(manifest(loc) and not s.inv.list_at(loc) and t.due(loc,s.day.day),"最后一帧前仍未拉到")
	settle(1)
	if pointer: mouse(at,false)
	else: use_key(false)
	check(is_equal_approx(air-s.run.remaining,span/60.),"手摇四秒，通电一秒")
	check(g.panel.page=="pack" and g.panel.arg==loc and g.panel.pack._crate!=null,"拉到面前才开原箱")
	if g.panel.page!="pack": return
	var box=g.panel.pack._crate
	seen_kinds[box.kind]=true
	check(box.kind==R.kind(loc) and box.style==R.style(loc) and box.phase<1.,"沿用原容器开法 "+loc)
	var original:Array=s.inv.list_at(loc).duplicate(true)
	check(original.map(func(it): return it.kind)==expected and t.stamps.get(loc)==s.day.day and s.inv.list_at("bag").size()==bag,"只填入当日货签所列物品，不入包")
	g.panel.pack._process(1.)
	await shot(label+"-box")
	key(KEY_F)
	check(s.inv.list_at(loc).map(func(it):return it.id)==original.map(func(it):return it.id),"拉到跟前仍须翻找，不能直接全取 "+loc)
	for frame in 300:
		if not g.panel.pack or g.panel.pack.search.current(s.inv)=="": break
		g.step(.1)
	key(KEY_F)
	key(KEY_ESCAPE)
	check(not g.panel.visible and not s.inv.list_at(loc) and s.inv.items.size()==items+original.size(),"取走货物，货位为空")
	for it in original:
		check(s.inv.items[it.id].loc=="bag" and s.inv.field.sources.get(it.id)==[loc,it.x,it.y,it.rot],"入包保留原格 "+loc)
	key(KEY_E)
	check(manifest(loc) and button("haul").disabled and button("back").has_focus(),"空箱不能继续摇出货物")
	key(KEY_ESCAPE)
	restore_probe("绞盘收货")
	var before_walk:Dictionary=t.stamps.duplicate()
	var start:int=t.road.index
	await walk_to_box(loc)
	# 实走时会经过别的街边容器。它们在初次到达时补货，不能算作绞盘原箱的第二份。
	var on_route:=0
	for bin in t.stamps:
		if before_walk.has(bin): continue
		var index:int=bin.get_slice("_",2).to_int()
		check(Roads.BINS.get(bin)==line and index>mini(start,t.road.index) and index<maxi(start,t.road.index),"只补沿途货位 "+bin)
		on_route+=s.inv.list_at(bin).size()
	check(s.inv.list_at(loc).is_empty() and s.inv.items.size()==items+original.size()+on_route and not t.due(loc,s.day.day),"原货位不能刷第二份")
	check(not s.harbor.TrailRun.haul(s,connection),"离开绞盘的旧操作不能提交")
	s.finish(false)
	check(not s.away() and s.inv.list_at(loc).size()==original.size(),"撤回只还原一份货")
	for it in original: check(s.inv.items[it.id]==it,"原件、朝向、品质和位置完全还原")
	if DisplayServer.get_name()!="headless": await create_timer(.32).timeout

func expire() -> void:
	var loc:=prepare(0,1,2,false)
	var s=g.s
	g._apply_access({"large":true,"ink":true,"quiet_motion":true,"show_keys":false})
	g.world.markers=false
	s.run.remaining=4.
	key(KEY_E)
	if not manifest(loc):
		check(false,"核对滤罐余量")
		return
	use_key(true,KEY_ENTER)
	settle(239)
	check(manifest(loc) and not g.panel.salvage._air.visible and g.panel.salvage._dial.low and "撤回" in g.panel.salvage._dial.accessibility_description,"危急时表上有警示，读屏能获知后果")
	await shot("cable-expire-large")
	settle(1)
	use_key(false,KEY_ENTER)
	check(not g.panel.visible and not s.away() and s.run.remaining==0.,"滤罐和手摇同时到点，先撤回")
	check(not s.inv.list_at(loc) and s.harbor.trail.due(loc,s.day.day),"未完成的货签不造货不落日戳")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	await hauling(0,1,2,true)
	await hauling(1,1,34,false)
	await hauling(0,1,41,true)
	await hauling(2,2,34,true)
	var deck:=1
	while deck<16:
		var row:=Decks.profile({"line":2},deck*Roads.SPAN+21)
		if row and not row.stairs and deck!=Roads.HUBS[2]: break
		deck+=1
	check(deck<16,"有能沿梯口折返的夹层")
	if deck<16: await hauling(2,deck,21,false)
	check(seen_kinds.size()==4,"覆盖四种沿街容器 "+str(seen_kinds))
	await expire()
	g.queue_free()
	await create_timer(.2).timeout
	print("Cable freight ",checks," checks, ",failed," failed")
	quit(int(failed>0 or checks<135))
