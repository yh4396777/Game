extends "res://tests/night_framing.gd"
## 以门口实物作起点，带着原本的值守、库存、体力和警戒。夹层在地面之上和之下都走。
const Life=preload("res://raid/streetscape.gd")
const Chain=preload("res://raid/chain_ladder.gd")
const Deck=preload("res://raid/road_decks.gd")
const Pull=preload("res://raid/pull_bell.gd")
const Watch=preload("res://world/watch_device.gd")

func start_test(low:bool) -> void:
	start(8)
	var large:bool="--large" in OS.get_cmdline_user_args()
	g._apply_access({"large":large,"ink":large,"show_keys":false,"quiet_motion":low,"auto_zoom":true})
	check(g.world.large_type==large and g.world.deep_ink==large and not g.world.show_keys,"同档文字与隐藏提示")
	g.world.markers=false
	if g.notice.visible: g.step(g.countdown+.01)

func _at(line:int,index:int) -> Dictionary:
	var s=g.s
	var t=s.harbor.trail
	Roads._leave(s)
	t.road={}
	t.arrive(Roads.LINKS[line][0])
	t.road={"line":line,"index":index}
	s.level=Deck.street(s)+Deck.profile(t.road,index).offset
	var row:=Life.fixture(s)
	s.feet=Vector2(row.get("x",820)-31,765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle(24)
	return row

func _readback(label:String,level:int,point:Vector2)->void:
	var s=g.s
	var copy:=Session.new()
	var saved:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	if not copy.restore(saved):
		check(false,label+" 现场存读失败 "+copy.restore_issue)
		return
	check(copy.feet.is_equal_approx(point) and copy.level==level and Deck.valid(copy),label+" 最近站稳的入口或出口")
	check(not copy.harbor.trail.local_steam and not Deck.change(copy),label+" 读档不带入临时汽压和半截梯")
	check(copy.harbor.trail.road==s.harbor.trail.road and copy.harbor.trail.power==s.harbor.trail.power and copy.harbor.trail.yards==s.harbor.trail.yards,label+" 仍是同一工场")
	check(is_equal_approx(copy.run.remaining,s.run.remaining) and copy.inv.list_at("bag")==s.inv.list_at("bag"),label+" 货与滤罐写实数")

func _interrupted(id:String,deck:int,landing:int)->void:
	var s=g.s
	var m=g.world
	var entry:=Vector2(landing,765.-150.*deck)
	var at:Vector2=m.player.position
	var left:float=s.run.remaining
	var side:int=Chain.side(s.harbor.trail,s.harbor.trail.road.index)
	check(s.feet==entry and s.level==deck and absf(at.y-entry.y)>30.,id+" 半途人离地，逻辑脚点未提交")
	g._background(true)
	g.step(.21)
	check(g.paused and s.run.remaining==left and m.player.position==at and m.stair!=0,id+" 失焦冻结，不把人甩回地面")
	_readback(id+" 过梯存读",deck,entry)
	g._background(false)
	if g.paused: key(KEY_ESCAPE)
	check(not g.paused and m.stair!=0 and Chain.side(s.harbor.trail,s.harbor.trail.road.index)==side,id+" 继续同一方向承重")

func _trip(id:String,mouse:bool) -> void:
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	var site:Dictionary=Life.Yards.SITES[id]
	var index:int=site.stop*Roads.SPAN+site.watch
	var feed:=int(site.stop)*Roads.SPAN+Chain.inlet(site)
	var before:=_at(site.line,feed)
	var deck:int=s.level
	var street:=Deck.street(s)
	var dir:=signi(index-feed)
	var content:Array=s.inv.list_at("bag").duplicate(true)
	var power:Dictionary=t.power.duplicate()
	var rig=m.street.trail_stage.device.rig
	var picture:=id in ["print","sluice","keel","aerial"]
	check(before.get("kind")=="steam" and before.get("toward")==dir and not before.active,id+" 夹层上的旁通阀")
	if before.get("kind")!="steam": return
	check(m.nearby()==Life.NAME and m.at_pointer(m.pin(Life.NAME))==Life.NAME,id+" 手轮看得见也能摸到")
	if id in ["print","sluice"]: await shot(id+"-shut")
	if mouse:
		click(m.stage.to_global(m.pin(Life.NAME)))
		settle(16)
	else: key(KEY_E)
	check(Life.steaming(t,index) and not Chain.side(t,index),id+" 只供气，铃未动")
	settle(30)
	if picture: await shot(id+"-valve")
	for i in 160:
		g.step(.04,dir)
		if t.road.index==index and m.nearby()==Life.NAME: break
	var bell:=Life.fixture(s)
	check(t.road.index==index and bell.get("kind")=="bell" and m.nearby()==Life.NAME,id+" 沿原夹层走到牵索")
	if t.road.index!=index or bell.get("kind")!="bell": return
	settle(42)
	check(rig.present and rig.pressurized and not Deck.change(s) and not m.places.has("road_steps"),id+" 接管后仍须拉铃")
	if picture: await shot(id+"-before")
	var facing:int=m.facing
	var landing:int=Chain.WEST if facing>0 else Chain.EAST
	var ring:=Vector2(bell.x+8,765.-150.*deck-58.)
	check(m.at_pointer(ring)==Life.NAME,id+" 直接点铜环")
	if mouse:
		click(m.stage.to_global(ring))
	else: key(KEY_E)
	settle(5)
	if not g.panel.quiet_motion:
		check(absf(rig.swing(facing))>.03 and is_zero_approx(rig.swing(-facing)),id+" 只响牵索这一端")
		check(rig.amount.length()>0. and rig.amount.length()<1.,id+" 导轮带动踏棍逐节下放")
	else:
		check(is_zero_approx(rig.swing(facing)) and rig.amount.length()==1.,id+" 减少动效时仍能看清落梯")
	if id in ["print","sluice"]: await shot(id+"-lifting")
	settle(23)
	check(Chain.side(t,index)==-facing and m.places.has("road_steps") and m.places.road_steps[0]==landing,id+" 铃和落脚在两侧")
	if not m.places.has("road_steps"): return
	check(rig.amount==(Vector2.RIGHT if facing>0 else Vector2.DOWN),id+" 挂梯的最末一节落地")
	check(m.nearby()==Life.NAME and m.at_pointer(m.pin("road_steps"))=="road_steps",id+" 牵索和梯口互不重叠 "+str(m.stage.to_global(m.pin("road_steps"))))
	check(not m.street.trail_stage.device.isolated and m.street.trail_stage.device.disabled==0.,id+" 不关闭扫灯")
	var view:=Frame.rect(m).grow(-10.)
	for level in [street,deck]:
		check(view.has_point(m.stage.to_global(Vector2(landing,765.-level*150.))),id+" 铃架前能看见两层落脚点 "+str(level))
	if picture: await shot(id+"-open")
	if id=="print":
		var copy=Session.new()
		var save:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
		check(copy.restore(save) and copy.level==deck and copy.feet==s.feet and not Deck.change(copy)
			and Life.fixture(copy).get("kind")=="bell" and not copy.harbor.trail.local_steam,"读档只保留已站稳的夹层，阀压和梯同时归位")
		check(Deck.change(s)==street-deck,"备份不干扰正在使用的梯")
	m.stairs(street-deck)
	g.step(.035)
	g.step(.035,facing)
	check(not m.stair and m.destination<0 and s.level==deck and Chain.side(t,index)==-facing,id+" 半途折返仍能上梯")
	if mouse: click(m.stage.to_global(m.pin("road_steps")))
	else: key(KEY_W if deck<street else KEY_S)
	var moving:=false
	var sampled:=false
	for i in 240:
		g.step(1./60.)
		if m.stair:
			if not moving:
				moving=true
				key(KEY_E)
				check(Chain.side(t,index)==-facing and s.level==deck,id+" 承重时不能抽走")
			if not sampled and m.vertical_progress>=.38 and m.vertical_progress<=.62:
				sampled=true
				if id in ["print","sluice"]:
					await shot(id+"-mid")
					_interrupted(id,deck,landing)
			body_visible(id+" 爬梯")
		if s.level==street: break
	check(moving and sampled and s.level==street and s.feet.x==landing,id+" 同一根梯落到街面")
	settle(19)
	check(not Chain.side(t,index) and not Deck.change(s) and not m.places.has("road_steps") and rig.amount==Vector2.ZERO,id+" 松手自动回收")
	check(t.yards.is_empty() and not t.opened and t.power==power and content==s.inv.list_at("bag"),id+" 未替人完成工序、用电或拿货")
	if picture:
		await shot(id+"-landed")
		_readback(id+" 出梯",street,s.feet)
	print(id," ",deck," to ",street," via ",landing)

func _limits() -> void:
	start_test(false)
	var s=g.s
	var t=s.harbor.trail
	var row:=_at(0,17)
	check(Pull.use(s,1)!="" and not Deck.change(s),"未供汽时只引铃")
	t.local_steam[Chain.circuit(0,17)]=0
	var guard:Dictionary=s.run.patrols[0].duplicate(true)
	s.feet.x=row.x+47.1
	check(Pull.use(s,-1)=="" and not Deck.change(s),"超出手臂范围")
	s.feet.x=row.x+47.
	check(Pull.use(s,-1)!="" and Deck.point(s)[0]==Chain.EAST,"边界触发")
	check(Pull.use(s,-1)!="" and not Deck.change(s),"原向再拉收回")
	Pull.use(s,-1)
	Pull.use(s,1)
	check(Deck.point(s)[0]==Chain.WEST and guard==s.run.patrols[0],"改向后只有一根梯，不重复唤醒")
	s.run.encounter.cycle="shot"
	check(Pull.use(s,-1)=="" and Deck.point(s)[0]==Chain.WEST,"交战时不能换边")
	s.run.encounter.cancel()
	Roads._leave(s)
	check(not Deck.change(s) and Life.steaming(t,17),"离开后弹簧卸力，管道仍有汽")
	_at(0,17)
	check(not Deck.change(s),"重进不凭空放下梯子")
	var other:=_at(0,49)
	t.local_steam[Chain.circuit(0,49)]=0
	s.feet.x=other.x
	Pull.use(s,1)
	check(not Chain.side(t,49) and not Deck.change(s),"同一站另一端的普通铃不带梯")
	_at(0,18)
	key(KEY_E)
	check(not Life.steaming(t,17) and Life.steaming(t,49),"关闭旁通阀只卸本侧压力")

func _switch() -> void:
	start_test(false)
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	var row:=_at(0,18)
	check(row.get("kind")=="steam","阀门在东侧夹层")
	key(KEY_E)
	for i in 165:
		g.step(.04,-1)
		if t.road.index==17 and m.nearby()==Life.NAME: break
	check(t.road.index==17 and m.facing==-1 and Life.steaming(t,17),"由东向西摸到牵索")
	if t.road.index!=17 or m.nearby()!=Life.NAME: return
	var rig=m.street.trail_stage.device.rig
	settle(42)
	key(KEY_E)
	settle(23)
	check(rig.side==1 and rig.amount==Vector2.DOWN,"向西按铃放东梯")
	key(KEY_C)
	settle(36)
	check(not m.follow and Deck.change(s) and m.at_pointer(m.pin("road_steps"))=="road_steps","整街视角仍找到东梯")
	await shot("print-wide")
	key(KEY_C)
	settle(36)
	check(m.follow and s.level!=Deck.street(s) and rig.side==1,"镜头切回站着的夹层")
	for i in 7: g.step(1./60.,-1)
	g.step(1./60.,1)
	check(m.facing==1 and m.nearby()==Life.NAME,"站在铃旁转身")
	key(KEY_E)
	for i in 30:
		g.step(1./60.)
		check(minf(rig.amount.x,rig.amount.y)==0.,"换向先收梯再放梯")
		if i==6: await shot("print-swap")
	check(rig.side==-1 and rig.amount==Vector2.RIGHT and Deck.point(s)[0]==Chain.WEST,"向东拉动换成西梯")
	await shot("print-west")
	key(KEY_E)
	settle(16)
	check(not Deck.change(s) and rig.amount==Vector2.ZERO,"原向再拉回收")
	key(KEY_E)
	settle(20)
	var deck:int=s.level
	# 不上梯。沿着夹层离开再走回来，汽阀不动，梯要再拉。
	for i in 220:
		g.step(.03,1)
		if t.road.index==18: break
	check(t.road.index==18 and s.level==deck and Life.steaming(t,17),"没上梯也能原路离开")
	check(not rig.present and not rig.pressurized and not rig.side and rig.amount==Vector2.ZERO,"离段不留旧梯、摆铃和表压")
	for i in 240:
		g.step(.03,-1)
		if t.road.index==17 and m.nearby()==Life.NAME: break
	check(t.road.index==17 and m.nearby()==Life.NAME and rig.pressurized and not Deck.change(s) and rig.amount==Vector2.ZERO,"重访同一铃架，气压未放、梯已收")
	await shot("print-return")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	_limits()
	await _switch()
	var count:=0
	for id in Life.Yards.SITES:
		if count%2==0: start_test(count%4==2)
		await _trip(id,count%2==1)
		count+=1
	g.queue_free()
	await create_timer(.18).timeout
	print("Pressure ladders ",count," sites ",checks," checks, ",failed," failed")
	quit(int(failed>0 or count!=10 or checks<400))
