extends "res://tests/trail_access.gd"
const Folk=preload("res://raid/road_folk.gd")
const Yards=Folk.Yards
const Decks=Folk.Decks
const ThemeKit=preload("res://ui/theme.gd")
var visited:={}

func photograph(id:String) -> void:
	if DisplayServer.get_name()=="headless" or "--shots" not in OS.get_cmdline_user_args(): return
	var folder:=OS.get_environment("FOG_FOLK_SHOTS")
	if folder=="": folder="user://folk"
	DirAccess.make_dir_recursive_absolute(folder)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_jpg(folder.path_join(id+".jpg"),.94)==OK,"保存街坊机位")

func puzzle(id:String) -> void:
	var s=g.s
	var t=s.harbor.trail
	match id:
		"cinema":
			t.settings[id]=2
			check("两格" in Folk.use(s),"能读出片孔相差两格")
			if s.carried("flashlight").is_empty(): s.inv.add("flashlight","bag",80,"夜探")
			check(s.switch_light()=="" and "反光" in Folk.use(s),"灯光影响票根辨读")
			s.switch_light()
		"relay":
			t.settings[id]=2
			check("中柄" in Folk.use(s),"信号员读另一段轨")
		"tank":
			t.settings[id]=11
			check("排空" in Folk.use(s),"记得小罐里剩下的一格")
			t.settings[id]=6
			check("一格打底" in Folk.use(s),"保留余水的提示")
	t.settings.erase(id)

func watch(row:Dictionary) -> void:
	var s=g.s
	var t=s.harbor.trail
	var prior:Dictionary=t.road.duplicate()
	if row.line in [0,2]:
		var restored=Session.new()
		check(restored.restore(JSON.parse_string(JSON.stringify(s.dump()))),"岗哨前存档")
		if row.line==2:
			check(restored.harbor.patrols.get(row.watch,[{}])[0].get("sense",{}).get("task")=="listen","读档保留调查目标")
		else:
			check(restored.run.forewarn,"读档保留脚步预警")
		t.road.index+=2
		s.feet.x=247 if row.line==2 else 890
		Roads._arrive(s)
		s.run.tick(.21,s.feet.x,s.level,false)
		var guard:Dictionary=s.run.patrols[0]
		if row.line==2:
			check(guard.sense.task=="search" and guard.sense.point==Folk.Watch.WEST,"到场后真去西铃")
		else:
			check(s.run.heads_up>0 and not s.run.forewarn,"听到脚步时提前提醒一次")
		t.road=prior
		s.feet.x=row.x-Folk.GAP
		Roads._arrive(s)
	s.harbor.patrols[row.watch]=[{"gone":true}]
	s.run.forewarn=false
	check("巡街的走了" in Folk.use(s) and not s.run.forewarn,"已离开的人不会再发出脚步声")
	check(s.harbor.patrols[row.watch]==[{"gone":true}],"不会让旧岗哨复活")

func trial(id:String) -> void:
	start(9)
	var s=g.s
	var t=s.harbor.trail
	var m=g.world
	var site:Dictionary=Yards.SITES[id]
	g.world.markers=false
	g.panel.show_keys=false
	g.panel.large_type=site.watch==49
	g.panel.deep_ink=site.watch==49
	t.arrive(Roads.LINKS[site.line][0])
	Roads.enter(s,site.line,true)
	t.road.index=site.stop*Roads.SPAN+site.watch-2
	s.level=Decks.street(s)
	var row:=Folk.station(s,t.road.index)
	var x:int=row.x-Folk.GAP
	s.feet=Vector2(x-124,765-150*s.level)
	Roads._arrive(s)
	g._sync(true)
	settle(8)
	var npc=m.street.trail_stage.folk
	var spots:=Roads.spots(t.road,s.level)
	check(not Decks.change(s) and spots.keys()==["road_spur_back"] and absf(spots.road_spur_back[0]-x)>94 and not m.places.has("street_fixture"),id+" 返程门与街坊不抢触点")
	check(Folk.use(s)=="" and m.places.has("road_folk"),id+" 不隔空交谈")
	if not m.places.has("road_folk"): return
	var target:Vector2=m._objects.road_folk.get_center()
	check(target.distance_to(npc.position-Vector2(0,52))<=1.,id+" 触点落在人身上")
	check(m.places.road_folk[2]==row.label and row.label.length() in range(1,6),id+" 只留身份称谓")
	check(Folk.Cast.has_person(row.face) and not visited.values().has(row.face),id+" 各站各有其人")
	for bond in s.local_trade.BONDS.values():
		check(bond.partner!=row.face,id+" 与店门口的街坊区分")
	s.harbor.area="club"
	check(Folk.point(s).is_empty(),"室内无街坊触点")
	s.harbor.area="street"
	s.level+=Decks.profile(t.road,t.road.index).offset
	check(Folk.point(s).is_empty(),"不能跨层交谈")
	s.level=row.level
	s.run.encounter.cycle="carry"
	check(Folk.point(s).is_empty(),"抬运时不插话")
	s.feet.x=x
	for busy in ["hit","shot"]:
		s.run.encounter.cycle=busy
		check(Folk.use(s)=="","交手时不触发帮忙")
	s.feet.x=x-124
	s.run.encounter.cancel()
	var health:int=s.run.health
	s.run.health=0
	check(Folk.point(s).is_empty(),"倒地时不交谈")
	s.run.health=health
	if site.watch==17:
		click(m.stage.to_global(target))
		g.step(1./60.,-1)
		check(m.goal=="" and not npc._slot.model.speaking,"走开中断，无远程回应")
		click(m.stage.to_global(target))
		settle(25)
	else:
		s.feet.x=x
		g._sync(true)
		settle(8)
		key(KEY_E)
	settle(31)
	check(g.notice.visible and g.notice.line and Folk._advice(s,row) in g.notice.text.replace("\n","") and not g.panel.visible and m.goal=="",id+" 现场答话")
	var band=preload("res://ui/dialogue_band.gd")
	check(g.notice._byline.text==row.label and g.notice.position.x==band.LEFT and g.notice.position.y>=band.TOP,id+" 路人有署名，文字留在下沿")
	check(g.notice.get_theme_font_size("font_size")==ThemeKit.px(ThemeKit.SPEECH),id+" 路人和柜台同字号")
	check(npc.person.visible and npc.person.picture_id==row.face and npc._slot.model.visible,id+" 人物在场")
	var body=npc._slot.model
	check(body.appearance==row.face and body.parcel!=null and body.parcel.visible and body.speaking and body.parcel.name==npc.OBJECTS[id],id+" 手持物与回应")
	check(body.parcel.get_parent()==body.joints.Hand1 and body.joints.Finger1_2.rotation.x>.8,id+" 右手抓握")
	check(npc.person._power>.12,id+" 工作灯照到衣物")
	check(npc._slot.shade.visible and npc._slot.contacts.size()==2 and npc._slot.contacts[0].visible,id+" 落地阴影")
	if row.line==0: check(s.run.forewarn,"裁缝听脚步")
	if row.line==2: check(Folk._guard(s,row).get("sense",{}).get("task")=="listen","调车铃传到岗哨")
	if row.line==4: check(Roads.name_of(t.road) in g.notice.text.replace("\n",""),"实报返程车站")
	await photograph(id)
	restore_probe(id)
	var answer:String=g.notice.text.replace("\n","")
	watch(row)
	s.harbor.patrols.erase(row.watch)
	for n in site.work.size():
		if id in Yards.Puzzles.CONFIG and Yards.Puzzles.CONFIG[id].step==n: puzzle(id)
		t.yards[id]=n+1
		g._sync(true)
		settle(4)
		var updated:String
		if row.line==1 and n==site.work.size()-1:
			key(KEY_E)
			settle(25)
			updated=g.notice.text.replace("\n","")
			await photograph(id+"-done")
		else:
			updated=Folk.use(s)
		check(updated!="" and updated!=answer,id+" 操作后更新对白")
		answer=updated
	if row.line==1:
		check(s.body.water==Folk.SHARE and "壶底" in answer,"修好机关分水")
		check("壶底" not in Folk.use(s) and s.body.water==Folk.SHARE,"不能重复要水")
	restore_probe(id+" 重逢")
	check(not t.People.road_watch(s,row.line,t.road.index+2),id+" 安静修复后撤岗")
	t.road.index+=1
	g._sync(true)
	settle(3)
	var stage=m.street.trail_stage
	check(not m.places.has("road_folk") and not Folk.point(s),id+" 相邻街段不能隔街对话")
	if stage.machine:
		check(stage.lights[0].x==stage.machine.x-27,id+" 机关工作灯不被街坊路灯顶替")
	t.road.index-=1
	g._sync(true)
	settle(3)
	check(npc._slot.model.appearance==row.face and npc._slot.model.visible and not npc._slot.model.speaking,id+" 原路折返认得到人，不重播旧动作")
	place("shop",611,1)
	check(not m.places.has("road_folk") and not npc.person.visible and not npc._slot.model.visible and not npc._slot.shade.visible,id+" 离场无残影和触点")
	visited[id]=row.face

func household(liang:String,xiaoman:String,why:String) -> void:
	var m=g.world
	for area in ["depot","ferry"]:
		g.s.harbor.area=area
		m.refresh(true)
		m.update_view(1./60.,false)
		var who:=[]
		for slot in m.building._actors:
			if slot.model and slot.model.visible: who.append(slot.model.appearance)
		check(who.count("liang")==int(area==liang) and who.count("xiaoman")==int(area==xiaoman),why+" "+area)

func roster() -> void:
	start(9)
	var s=g.s
	var t=s.harbor.trail
	var npc=g.world.street.trail_stage.folk
	var sites:={}
	for line in Roads.LINKS.size():
		t.arrive(Roads.LINKS[line][0])
		Roads.enter(s,line,true)
		for index in Roads.COUNT:
			var row:=Folk.station(s,index)
			if not row: continue
			check(not sites.has(row.key) and row.face==visited.get(row.key),"同夜每站一人 "+row.key)
			sites[row.key]=row.face
			t.road.index=index
			s.feet.x=row.x-Folk.GAP
			Roads._arrive(s)
			g._sync(true)
			settle(4)
			var model=npc._slot.model
			check(model.visible and model.appearance==row.face and model.parcel.name==npc.OBJECTS[row.key],"同夜换站换人换手持物 "+row.key)
	check(sites==visited,"五条街全部街块只有指定的十个站点")

func family() -> void:
	start(9)
	var s=g.s
	s.harbor._arrive(s,"ferry")
	s.harbor._arrive(s,"depot")
	household("depot","ferry","老梁在安置点，小满在配餐台")
	s.records.flags.rack=true
	s.records.hosted="rack"
	s.records.route="receipt"
	s.records.settled_on=s.records.trip-1
	s.records.booked=s.records.trip-1
	household("depot","ferry","上次已取餐不会永久驻留")
	s.records.booked=s.records.trip
	check(not s.run.encounter.freight(s).is_empty(),"轮渡有货等交接")
	household("depot","ferry","有箱待交时保留接货人")
	for item in s.run.encounter.freight(s): s.inv.remove(item.id)
	g.world.update_view(1./60.,false)
	check(g.world.building._residents.any(func(a):return a.visible and a._guest_id=="xiaoman"),"取完最后一箱不在眼前消失")
	household("depot","depot","本趟在旧磅房摆餐桌")
	s.records.flags.replay=true
	household("depot","depot","以前播过但今晚交了饭，小满仍在桌边")
	s.records.hosted="bar"
	household("depot","ferry","本次是酒吧的节目，不能把上次摆餐的记录当成今晚")
	s.records.trip+=1
	household("depot","ferry","下一趟回配餐台")
	s.harbor.driver_found=true
	s.market.flags.sent=true
	s.trade.clues.family_message=s.day.day
	s.records.route="witness"
	s.records.settled_on=s.records.trip
	household("depot","depot","本趟小满来作证")
	s.harbor.registered=true
	s.day.day+=1
	household("ferry","ferry","约好晚饭老梁才回到父女桌")
	s.market.flags.reunion=true
	s.records.trip+=1
	household("ferry","ferry","团聚后安置点不再常驻老梁")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	var previous:=ThemeKit.reduced
	for id in Yards.SITES:
		ThemeKit.reduced=Yards.SITES[id].watch==49
		await trial(id)
	ThemeKit.reduced=previous
	check(visited.size()==10,"十处机关都有街坊")
	roster()
	family()
	g.queue_free()
	await create_timer(.2).timeout
	print("Road folk ",checks,", ",failed," failed")
	quit(int(failed>0 or checks<245))
