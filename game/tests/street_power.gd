extends "res://tests/trail_access.gd"
## 逐站核对回路，再让鼠标、键盘操作同一片街面的两个开关和货梯。
const Street=preload("res://raid/streetscape.gd")
const Decks=preload("res://raid/road_decks.gd")
const Trail=preload("res://raid/trail.gd")
const Climate=preload("res://world/climate.gd")
var sample_line:=-1
var station:=-1
var lamp_index:=-1
var camera_at:=Vector2.INF
var exposure:={}

func arrive(line:int) -> void:
	var t=g.s.harbor.trail
	t.arrive(Roads.LINKS[line][0])
	Roads.enter(g.s,line,true)

func grid() -> void:
	start(9)
	var s=g.s
	var t=s.harbor.trail
	var total:=0
	for line in Roads.LINKS.size():
		arrive(line)
		for zone in floori(Roads.COUNT/float(Roads.SPAN)):
			var base:=zone*Roads.SPAN
			var circuit:=Street.key(line,base)
			for n in [30,37]:
				t.road.index=base+n
				s.level=Decks.street(s)
				var row:=Street.fixture(s)
				check(row.get("kind")=="supply",circuit+" 两头都有配电闸")
				if not row: continue
				s.feet=Vector2(row.x,765-150*s.level)
				var on:bool=n==30
				check(Street.use(s)!="" and t.power.has(circuit)==on,circuit+" 两头共用回路")
				for i in range(29,39):
					check(Street.dark(t,base+i)==(not on and i>=30 and i<=37),circuit+" 灯区边界 "+str(i))
				for i in [19,45]:
					var deck:=Decks.live(s,base+i)
					check(deck.get("stairs",false)==on and (not on or deck.climb=="lift"),circuit+" 货梯 "+str(i))
				var neighbor:=((zone+1)%16)*Roads.SPAN
				check(Street.dark(t,neighbor+30) and not Decks.live(s,neighbor+45).stairs,circuit+" 不串到邻站")
				if on and station<0 and row.x<870:
					for i in [32,34,36]:
						t.road.index=base+i
						if Street.fixture(s).get("kind")=="lamp":
							sample_line=line
							station=base
							lamp_index=base+i
							break
				total+=1
	check(total==160 and t.power.is_empty() and station>=0,"八十片回路，百六十处闸口")
	print("Power grid ",total," switches, sample ",sample_line,"/",station," lamp ",lamp_index)

func load_probe() -> void:
	var t=g.s.harbor.trail
	var saved:Dictionary=t.dump()
	var copy=Trail.new()
	check(copy.restore(saved) and copy.power==t.power,"供电读回")
	copy.begin()
	check(copy.power==t.power,"下次夜探供电仍在")
	saved.erase("power")
	check(not copy.restore(saved) and copy.power==t.power,"缺少供电记录不覆盖通电状态")
	var id:=Street.key(sample_line,station)
	for invalid in [false,[],null,{id:false},{id:1},{id:"true"},{"0/16":true},{"5/0":true},{"0/00":true},
		{"-1/0":true},{"1/2/3":true},{"%d/0"%((sample_line+1)%5):true}]:
		saved.power=invalid
		check(not copy.restore(saved),"拒绝非法供电记录 "+str(invalid))
	restore_probe("带电站点")

func visit(index:int,x:int) -> void:
	var s=g.s
	s.harbor.trail.road.index=index
	s.level=Decks.street(s)
	s.feet=Vector2(x,765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle(30)

func fixture(index:int,kind:String,offset:int) -> Dictionary:
	var s=g.s
	s.harbor.trail.road.index=index
	s.level=Decks.street(s)
	var row:=Street.fixture(s)
	check(row.get("kind")==kind,"实物位置 "+kind)
	if not row: return {}
	visit(index,row.x-offset)
	var m=g.world
	check(m.places.has(Street.NAME) and m._objects[Street.NAME].get_center().x==row.x,"实物触点 "+kind)
	return row

func shot(id:String,pair:="") -> void:
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var path:=OS.get_environment("FOG_POWER_SHOTS")
	if path=="": path="user://street-power"
	DirAccess.make_dir_recursive_absolute(path)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	check(frame.save_jpg(path.path_join(id+".jpg"),.94)==OK,"保存 "+id)
	if pair=="": return
	var pixel:Vector2=g.world.stage.to_global(g.s.feet)
	if not camera_at.is_finite(): camera_at=pixel
	check(camera_at.distance_to(pixel)<1.,id+" 对照机位")
	var total:=0.
	var clipped:=0
	var count:=0
	for y in range(frame.get_height()/4,frame.get_height()*3/4,5):
		for x in range(frame.get_width()/6,frame.get_width()*5/6,5):
			var l:=frame.get_pixel(x,y).get_luminance()
			total+=l
			if l<.008 or l>.99: clipped+=1
			count+=1
	var mean:=total/count
	print(id," mean ",snappedf(mean,.001)," clipped ",clipped,"/",count)
	check(mean>.04 and mean<.8 and clipped<count*.08,id+" 未大面积死黑或过曝")
	if id.ends_with("-off"): exposure[pair]=mean
	else: check(mean>exposure[pair],pair+" 恢复供电后街面更亮")

func lift(i:int) -> void:
	var s=g.s
	var m=g.world
	var t=s.harbor.trail
	var deck:=Decks.live(s,station+i)
	visit(station+i,deck.x-87)
	var level:int=s.level
	check(m.places.has("road_steps") and Decks.change(s)==deck.offset,"货梯上客")
	if not m.places.has("road_steps"): return
	click(m.stage.to_global(m.pin("road_steps")))
	settle(43)
	check(m.stair==deck.offset and m.vertical_kind=="lift","鼠标走到吊笼并启动")
	check(absf(m.stage.scale.x-m.FOLLOW_SCALE)<.02,"货梯保留两端视野")
	await shot("lift-"+str(i))
	settle(164)
	check(s.level==level+deck.offset and Decks.change(s)==-deck.offset,"货梯落地")
	key(KEY_E)
	settle(194)
	check(s.level==level and m.stair==0,"按键乘梯回来")
	restore_probe("升降梯 "+str(i))

func lamp() -> void:
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	var row:=fixture(lamp_index,"lamp",39)
	var stage=m.street.trail_stage
	check(not Street.lamp(t,row) and stage.blackout,"起初无主电、无工作灯")
	await shot("lamp-off")
	key(KEY_E)
	settle(4)
	check(Street.lamp(t,row) and stage.blackout and not t.power,"小灯独立于主闸")
	check(stage.lights.any(func(light):return light.x==row.x),"独立工作灯照到脚边")
	await shot("lamp-on")
	fixture(station+30,"supply",36)
	key(KEY_E)
	settle(4)
	fixture(lamp_index,"lamp",39)
	check(Street.lamp(t,row) and not stage.blackout,"通电不重置工作灯")
	click(m.stage.to_global(m.pin(Street.NAME)))
	settle(19)
	check(not Street.lamp(t,row) and not stage.blackout,"单灯关闭不影响供电")
	key(KEY_E)
	settle(4)
	check(Street.lamp(t,row),"工作灯可重开")
	t.begin()
	check(not t.local_lamps and not t.power.is_empty(),"夜探结束后收起工作灯，保留供电")
	place("shop",611,1)

func trial(rain:bool) -> void:
	start(9 if rain else 8)
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	var sky:="rain" if rain else "clear"
	if not rain:
		for seed_value in range(1,100):
			if Climate.forecast(8,seed_value)=="晴天":
				s.draw_seed=seed_value
				break
	arrive(sample_line)
	var row:=fixture(station+30,"supply",39)
	var stage=m.street.trail_stage
	m.weather._process(5.)
	m.update_view(.9,true)
	# 等新档开场独白自然淡出，避免把无关字幕摄进四张对照图。
	if g.countdown>0: settle(ceili(g.countdown*60.)+1)
	settle(16)
	check(m.weather.intensity>.2 if rain else m.weather.intensity<.1,sky+" 天气与预期相符")
	check(stage.blackout and not row.active and t.power.is_empty(),"闸未合")
	await shot(sky+"-off",sky)
	key(KEY_E)
	check(not stage.blackout and Street.fixture(s).active,"按键合闸立即通电")
	settle(4)
	await shot(sky+"-on",sky)
	if not rain:
		check(absf(m.stage.scale.x-m.STREET_SCALE)<.01,"步行时镜头靠近")
		m.auto_zoom=false
		settle(44)
		check(absf(m.stage.scale.x-m.FOLLOW_SCALE)<.01,"关闭推近后沿用原景别")
		await shot("same-view-wide")
		m.auto_zoom=true
		settle(130)
		await shot("same-view-near")
		await valves()
	if rain:
		load_probe()
		for i in [19,45]: await lift(i)
	fixture(station+37,"supply",114)
	check(Street.use(s)=="" and not stage.blackout,"远处不能拉闸")
	var hit:Vector2=m.stage.to_global(m.pin(Street.NAME))
	click(hit)
	g.step(1./60.,-1)
	check(m.goal=="" and not stage.blackout,"中断不切换")
	click(m.stage.to_global(m.pin(Street.NAME)))
	settle(32)
	check(stage.blackout and not t.power and not g.panel.visible,"另一端点按断电")
	for n in [19,45]:
		visit(station+n,821)
		check(not m.places.has("road_steps") and not Decks.change(s),"停电时没有残留梯口")
	if rain: await lamp()

func valves() -> void:
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	fixture(station+8,"steam",38)
	key(KEY_E)
	settle(5)
	check(Street.fixture(s).active and Street.steaming(t,station+17) and not Street.steaming(t,station+49),"旁通阀分区")
	await shot("valve")
	for fog in [true,false]:
		visit(station+17,785)
		check(Street.obscured(t)==fog,"只遮蔽对应岗哨")
		var guard:Dictionary=s.run.patrols[0]
		guard.merge({"x":946.,"dir":-1,"state":"walk","sense":{"task":"search","time":1.,"point":750.}},true)
		s.run.grace=0.
		s.run.tick(.016,785,s.level,false)
		check((guard.sense.task=="search") if fog else (guard.sense.task=="watch"),"雾中搜寻距离变化")
		settle(8)
		check(m.stage.scale.x<m.STREET_SCALE-.18,"近敌时拉远")
		await shot("guard-mist" if fog else "guard-clear")
		if not fog: break
		fixture(station+25,"steam",34)
		click(m.stage.to_global(m.pin(Street.NAME)))
		settle(21)
		check(not t.local_steam,"另一端关阀")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	grid()
	if station>=0:
		await trial(false)
		await trial(true)
	g.queue_free()
	await create_timer(.2).timeout
	print("Street power ",checks,", ",failed," failed")
	quit(int(failed>0 or checks<2450))
