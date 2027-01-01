extends "res://tests/trail_access.gd"
## 用现场的鼠标命中、键盘交互和实际过门来验证不同人际关系。
const WORDS:={
	"dorm":["丫头","粮","昨晚","十点进门","半夜点名","两点交班","三个孔","领钱","签过字"],
	"mill":["铺里买过货","拆机队","我来说","Ⅲ号泵","水没断","烧的是断水那台"],
	"salon":["管家","玻璃船","员工门","递名单","丁香酒","领班下楼","才给Ⅰ号倒酒"],
	"tower":["七个人都到了","回信","断电","一台能发报","五〇五","Ⅱ号机","电池一直在我手里"]
}

func visit(id:String,x:int=820) -> void:
	place(id,x,Sections.base(id))
	g.world.update_view(.5,true)

func open_at(id:String,mouse:=false) -> void:
	var m=g.world
	check(m.nearby()==id,"脚点 "+id+" / "+str(m.nearby()))
	if not m.places.has(id): return
	check(m.at_pointer(m.pin(id))==id,"指针 "+id)
	if mouse: click(m.stage.to_global(m.pin(id)))
	else: key(KEY_E)
	if id!="wing_person":
		check(g.panel.visible and g.panel.page=="field_detail","主动查看物证 "+id)
		return
	var p=g.panel
	check(p.visible and p.page=="field_talk" and p._flow!=null,"听证人，不打开检视")
	if not p._flow: return
	var person:Dictionary=g.s.harbor.trail.People.resident(g.s)
	var who:String=person.label
	var line:String=p._flow._body.text.replace("\n","")
	check(p._flow._byline!=null and p._flow._byline.text==who and "「" not in line and not line.begins_with(who),"姓名与证词分排 "+who)
	check(p._choices.size()==1 and p._choices[0].get_meta("intent","")=="back","问话只需告辞 "+who)
	var witness:Dictionary=p.get_meta("witness",{})
	check(not p._flow.reading and line==witness.get("line","") and not line.is_empty(),"证词首屏完整 "+who+" / "+line)
	var body:Label=p._flow._body
	check(body.get_theme_font_size("font_size")==T.px(T.SPEECH),"现场证词沿用当前字号 "+who)
	for row in body.text.split("\n"):
		check(T.story().get_string_size(row,0,-1,T.px(T.SPEECH)).x<=p.Band.measure(),"证词不越行 "+who+" / "+row)
	if person.done:
		for word in WORDS[g.s.harbor.trail.current().wing]:
			check(word in body.text,"证词的来由和线索不能丢失或拆行 "+who+" / "+word)
	var response:Button=button("back")
	if response:
		var box:=response.get_global_rect()
		check(response.is_visible_in_tree() and not response.disabled and response.has_focus() and not response.accessibility_name.is_empty(),"告辞可见可选 "+who)
		check(p._flow._clip.get_global_rect().encloses(box) and box.position.y>=body.get_global_rect().end.y+p.Band.GAP and box.end.y<=p.Band.EDGE,"证词与告辞不遮挡 "+who)
	if p.large_type: check(p._flow._body.text.split("\n")[-1].length()>3,"大字证词不要留下孤行 "+who)
	check(p._slip.position.y>=p.Band.TOP and p._flow._body.get_global_rect().position.x==p.Band.LEFT,"现场下沿 "+who)

func inspect(id:String,mouse:=false) -> void:
	open_at(id,mouse)
	key(KEY_ESCAPE)
	check(not g.panel.visible,"收起 "+id)

# 独立写下可从证物与人证推得的操作和中间读数，包含走错、重排和逆序的路径。
const TRIALS := {
	"villa":[["slide",1],["slide",2],["slide",0],["focus",3],["slide",4],["focus",7]],
	"dorm":[["ten",1],["two",0,true],["ten",1],["midnight",2],["two",3]],
	"mill":[["belt",0,true],["furnace_iii",2],["furnace_i",3],["belt",7],["furnace_i",6,true],["furnace_i",7],["furnace_iii",5]],
	"sewer":[["outlet",0],["tide",20],["equalize",12],["tide",22],["equalize",18]],
	"salon":[["last_pair",231],["last_pair",213],["first_pair",123],["last_pair",132],["first_pair",312]],
	"tower":[["fine",17],["fine",16],["coarse",4],["coarse",10]]
}

func try_mechanism(wing:String,step:Array,mouse:bool) -> void:
	var t=g.s.harbor.trail
	var input:String=step[0]
	var id:String=t.Cases.PREFIX+input
	var win:bool=step[1]==t.Cases.SOLVED[wing]
	visit(wing+"_verdict",t.Cases.HANDLES[wing][input])
	if win or step.size()>2:
		inspect(id,mouse)
	else:
		var m=g.world
		check(m.nearby()==id and m.at_pointer(m.pin(id))==id,"机关脚点和指针 "+id)
		if mouse: click(m.stage.to_global(m.pin(id)))
		else: key(KEY_E)
		check(not g.panel.visible,"有效操作只变动现场 "+id)
	check(t.apparatus.get(wing,t.Cases.START[wing])==step[1],"实际位置 "+wing+" / "+input+" "+str(t.apparatus.get(wing)))
	check(t.Cases.solved(t.cases.get(wing,0))==win and g.world.places.has("trail_"+wing+"_secret")==win,wing+" 现场揭开暗门")

func mechanics() -> void:
	var cases=g.s.harbor.trail.Cases
	for wing in cases.FILES:
		var states:Dictionary=cases.reachable(wing)
		check(states.has(cases.SOLVED[wing]),wing+" 初始局面能解")
		var can_recover:={cases.SOLVED[wing]:true}
		for i in states.size():
			var n:=can_recover.size()
			for v in states:
				if can_recover.has(v): continue
				for handle in cases.HANDLES[wing]:
					if can_recover.has(cases.advance(wing,v,handle)):
						can_recover[v]=true
						break
			if can_recover.size()==n: break
		check(can_recover.size()==states.size(),wing+" 任何操作后都能解，无死局")
		for v in states:
			var solved:bool=v==cases.SOLVED[wing]
			var seen:={wing+"_evidence":true,wing+"_listen":true,wing+"_verdict":true}
			check(cases.valid({wing:7 if solved else 3},seen,{wing:cases.EAR},{wing:v}),wing+" 可保存位置 "+str(v))
			check(not cases.valid({wing:3 if solved else 7},seen,{wing:cases.EAR},{wing:v}),wing+" 拒绝案件与设备不符")
			check(cases.valid({wing:2},seen,{wing:cases.EAR},{wing:v})==(not solved and wing in ["villa","sewer"]),wing+" 单凭偷听的权限")
		print(wing," · ",states.size()," reachable and recoverable positions")

func evidence(wing:String) -> void:
	var t=g.s.harbor.trail
	var code:String=wing+"_verdict"
	var door:String="trail_"+wing+"_secret"
	var sequence:Array=TRIALS[wing]
	var first:String=sequence[0][0]
	visit(code,1260)
	check(not g.world.places.has(door) and t.cross(door)==-1,wing+" 暗门不开也没有热点")
	visit(wing+"_listen")
	g.world.quiet=false
	inspect("case_ear")
	check(not t.cases.has(wing),wing+" 脚步惊动说话人")
	g.world.quiet=true
	inspect("case_ear",true)
	check(t.cases.get(wing)==2,wing+" 听到半句")
	if wing not in ["villa","sewer"]:
		visit(code,t.Cases.HANDLES[wing][first])
		inspect(t.Cases.PREFIX+first)
		check(not t.apparatus.has(wing),wing+" 只凭偷听缺少证物")
		check(not g.world.places.has(door),wing+" 暗门仍未开")
	visit(wing+"_evidence")
	inspect("case_read",true)
	check(t.cases.get(wing)==3,wing+" 两条线索")
	visit(code,t.Cases.HANDLES[wing][first]+130)
	var target:String=t.Cases.PREFIX+first
	check(t.Cases.use(g.s,target,true)=="" and not t.apparatus.has(wing),wing+" 远距离不可操作")
	var m=g.world
	click(m.stage.to_global(m.pin(target)))
	check(m.goal==target,wing+" 先走近机关")
	g.step(.04,1)
	check(m.goal=="" and not t.apparatus.has(wing),wing+" 走开取消")
	for i in sequence.size():
		try_mechanism(wing,sequence[i],i%2==1)
		if i==1:
			restore_probe(wing+" 中途保存")
			var before:Dictionary=t.dump()
			for broken in [false,999,1.5,null,"2"]:
				var tampered:Dictionary=before.duplicate(true)
				tampered.apparatus[wing]=broken
				check(not t.restore(tampered) and t.dump()==before,wing+" 拒绝非法读数")
			visit(wing+"_evidence")
			visit(code,755)
			check(t.dump().apparatus==before.apparatus,wing+" 离场返回")
			await shot(wing+"-middle")
	var solved:Dictionary=t.dump()
	inspect(t.Cases.PREFIX+sequence.back()[0],true)
	check(t.dump()==solved,wing+" 复访不重复结算")
	visit(code,864)
	await shot(wing+"-solved")
	approach(door)
	check(t.at==wing+"_secret" and g.world.places.has(t.current().bin),wing+" 走入密室取物")
	restore_probe(wing+" 密室")
	approach("trail_"+code)
	check(t.at==code,wing+" 原路退回")
	var invalid:Dictionary=t.dump()
	invalid.cases[wing]=3
	check(not t.restore(invalid) and t.cases[wing]==7,wing+" 拒绝无解锁记录的密室")

func hear(shot_name:String,mouse:=false) -> void:
	var at:String=g.s.harbor.trail.at
	open_at("wing_person",mouse)
	if not g.panel._flow: return
	var current=g.panel._flow
	var day_log:Array=g.s.day.log.duplicate()
	var sources:Dictionary=g.s.harbor.trail.sources.duplicate()
	settle(15)
	await shot(shot_name)
	g.interact("wing_person")
	check(current==g.panel._flow and g.s.day.log==day_log and g.s.harbor.trail.sources==sources,"开口后重复输入不重取证词")
	if mouse: click(g.panel._choices[0].get_global_rect().get_center())
	else: key(KEY_E)
	check(not g.panel.visible,"告辞回现场 "+shot_name)
	check(g.s.harbor.trail.at==at and g.s.day.log==day_log and g.s.harbor.trail.sources==sources,"告辞留在原地，不重取证 "+shot_name)
	if g.panel.visible: key(KEY_ESCAPE) # 已记为失败，防止下一个人的图沿用上一段。

func revisit(shot_name:String,large:bool,mouse:bool)->void:
	var log_before:Array=g.s.day.log.duplicate()
	var source_before:Dictionary=g.s.harbor.trail.sources.duplicate()
	var old_large:bool=g.panel.large_type
	var old_ink:bool=g.panel.deep_ink
	g.panel.large_type=large
	g.panel.deep_ink=large
	await hear(shot_name,mouse)
	check(g.s.day.log==log_before and g.s.harbor.trail.sources==source_before,"换字号复访不重复取证 "+shot_name)
	g.panel.large_type=old_large
	g.panel.deep_ink=old_ink

func neighbours() -> void:
	g.panel.show_keys=false
	g.world.markers=false
	var s=g.s
	var t=s.harbor.trail
	for wing in t.Cases.FILES:
		visit(wing+"_watch")
		check(s.run.patrols.is_empty(),wing+" 初到不主动开战")
		check(g.world.places.has("wing_person")== (wing in ["salon","dorm"]),wing+" 在场人物符合当晚背景")
	visit("dorm_watch")
	await hear("dorm-keeper",true)
	await revisit("dorm-keeper-large",true,false)
	check(not t.cases.has("dorm"),"陌生宿管不提供证言")
	s.trade.memories.dockworker={"last":"sold","kind":"meal","visits":1,"date":1}
	visit("dorm_watch")
	await shot("returning-worker")
	await hear("worker")
	var report:Array=s.day.log.duplicate()
	check(report.back().contains("港口工人　「") and report.back().contains("三个孔"),"手记仍按原话署名")
	g.panel.large_type=true
	g.panel.deep_ink=true
	await hear("worker-large",true)
	check(s.day.log==report,"复访说话不重复记账")
	check(t.cases.get("dorm")==2 and not t.seen.has("dorm_listen"),"帮过工人，口述可替代偷听")
	check(t.Cases.valid(t.cases,t.seen,t.sources,t.apparatus),"友人作证可保存")
	restore_probe("口粮证言")
	var lost:Dictionary=t.dump()
	lost.sources.erase("dorm")
	check(not t.restore(lost),"不能按去过的房间猜测信息来源")
	visit("dorm_listen")
	check("脚步" in t.Cases.use(s,"case_ear",false) and t.sources.dorm==t.Cases.SPOKEN,"证言不补发未听过的原话")
	check("汽笛" in t.Cases.use(s,"case_ear",true) and t.sources.dorm==3,"可独立核实两种来源")
	visit("drydock")
	check(s.run.patrols.is_empty(),"熟人不在船坞拦路")
	s.harbor.searched.relay_call=true
	visit("tower_watch",658)
	inspect("wing_person")
	await hear("tower-wait-large",true)
	await revisit("tower-wait",false,false)
	check(not t.cases.has("tower"),"报平安之前只问接车")
	s.harbor.searched.relay_lit=true
	visit("tower_watch",658)
	await hear("tower-large",true)
	await revisit("tower",false,false)
	g.panel.large_type=false
	g.panel.deep_ink=false
	check(t.cases.get("tower")==2,"报务员回报故障情报")
	visit("relay")
	check(s.run.patrols.is_empty(),"中继站放行")
	s.trade.memories.engineer={"last":"booked","order_result":"kept","visits":1,"date":3}
	visit("mill_watch",658)
	await hear("mill")
	await revisit("mill-large",true,true)
	check(t.cases.get("mill")==2 and s.run.patrols.is_empty(),"工程师担保")
	visit("mill_evidence")
	inspect("case_read")
	visit("mill_watch",658)
	check(s.run.patrols.is_empty(),"拿到证物仍可带出")
	s.trade.memories.engineer.order_result="broken"
	visit("mill_watch",658)
	check(not g.world.places.has("wing_person") and s.run.patrols.size()==1,"失约没有担保，打手来截工牌")
	visit("salon_watch")
	await hear("salon-wait")
	await revisit("salon-wait-large",true,true)
	check(not t.cases.has("salon"),"没有供货约定的侍者不作证")
	s.market.orders["city-club-7"]={}
	visit("salon_watch")
	await hear("salon")
	await revisit("salon-large",true,true)
	check(t.cases.get("salon")==2,"领班认识受托的供货人")
	t.cases.salon=7
	visit("salon_watch")
	check(s.run.patrols.is_empty(),"持委托由领班掩护")
	s.market.orders.clear()
	visit("salon_watch")
	check(s.run.patrols.size()==1 and not g.world.places.has("wing_person"),"名单外泄引出收债人")
	visit("villa_watch")
	check(s.run.patrols.is_empty(),"其他区的冲突不波及老宅")

func duty() -> void:
	var s=g.s
	var t=s.harbor.trail
	var count:=0
	for line in Roads.LINKS.size():
		for i in Roads.COUNT:
			if t.People.road_watch(s,line,i): count+=1
	check(count==26,"旧街仅在有实际职责的地点轮值")
	visit("pump",760)
	check(s.run.patrols.size()==1,"泵房仍有人值夜")
	var actor:Dictionary=s.run.patrols[0]
	actor.x=820.
	actor.dir=-1
	s.run.grace=0.
	var health:int=s.run.health
	var uid:String=s.inv.add("fire_axe","bag",70,"码头")
	check(uid!="" and s.inv.equip(uid)=="","握斧经过泵房")
	key(KEY_K)
	check(s.run.encounter.cycle=="" and s.run.encounter.target.is_empty(),"在岗人员不会被自动锁定")
	settle(120)
	check(actor.peaceful and s.run.health==health and actor.state not in ["rush","alert"] and actor.x!=820.,"有人靠近时让路")
	restore_probe("在岗中立人物")
	var bad:Dictionary=JSON.parse_string(JSON.stringify(s.dump()))
	bad.run.patrols[0].erase("peaceful")
	check(not Session.new().restore(bad),"拒绝丢失关系的进度")
	visit("laundry",544)
	key(KEY_E)
	check(s.harbor.area=="apartment" and s.run.patrols[0].peaceful,"公寓住户不因看见老雷就攻击")
	approach("to_street")
	settle(36)
	visit("loom",1405)
	key(KEY_E)
	key(KEY_DOWN)
	gate_key(true)
	check(g.panel.card.action=="smash" and t.at=="loom","动手前卷闸仍在")
	settle(54)
	gate_key(false)
	check(t.at=="vent" and not s.run.patrols[0].peaceful and s.run.patrols[0].state=="alert","破坏卷闸才有理由拦路")

func cross_rooms() -> void:
	var s=g.s
	var t=s.harbor.trail
	var visited:={}
	var doors:=0
	var expected:=0
	var rooms:int=t.SEGMENTS.values().filter(func(row): return row.has("wing")).size()
	for edge in t.EDGES:
		if not t.SEGMENTS[edge.a].has("wing") and not t.SEGMENTS[edge.b].has("wing"): continue
		expected+=2
		for origin in [edge.a,edge.b]:
			var target:String=edge.b if origin==edge.a else edge.a
			var id:="trail_"+target
			t.arrive(origin)
			var gate:Dictionary=t.gates()[id]
			s.level=Sections.floor_at(origin,gate)
			s.feet=Vector2(gate.x,765-s.level*150)
			s.harbor.TrailRun._land(s)
			var points:Dictionary=s.harbor.TrailRun.places(s)
			check(points.has(id) and gate.usable,"开闩后现场入口 "+origin+" → "+target)
			for other in points:
				if other==id or points[other][1]!=s.level: continue
				check(absf(gate.x-points[other][0])>94,"入口净距 "+origin+" / "+target+" / "+other)
			s.harbor.cross(s,id)
			check(t.at==target and s.feet.x==gate.arrival,"真正换景 "+origin+" → "+target)
			var reverse:Dictionary=t.gates().get("trail_"+origin,{})
			check(not reverse.is_empty() and s.level==Sections.floor_at(target,reverse),"回程脚点 "+target)
			if t.current().has("wing"):
				check(s.feet.x>=t.current().left and s.feet.x<=t.current().right,"房间落点 "+target)
				visited[target]=true
			doors+=1
	print(visited.size()," rooms / ",doors," crossings")
	check(visited.size()==rooms and doors==expected and rooms>0,"六区全房间双向过门")
	restore_probe("六条楼内后门")

func independent_paths() -> void:
	for wing in ["sewer","dorm","villa","mill","tower"]:
		start(4)
		var s=g.s
		var t=s.harbor.trail
		var state:=4
		match wing:
			"villa":
				visit("villa_listen")
				g.world.quiet=true
				inspect("case_ear")
				state=6
			"dorm":
				s.trade.memories.dockworker={"last":"sold","kind":"meal","visits":1,"date":1}
				visit("dorm_watch")
				inspect("wing_person")
				state=6
			"mill","tower":
				visit(wing+"_evidence")
				inspect("case_read")
				state=5
		for step in TRIALS[wing]:
			try_mechanism(wing,step,false)
			if wing=="sewer" and step[1]==0: restore_probe("没有证词也可保存水位")
		check(t.cases[wing]==state and t.sources.has(wing)==bool(state&2),wing+" 不代读证物、不补证词")
		approach("trail_"+wing+"_secret")
		check(t.at==wing+"_secret",wing+" 不同取证方式结案")
		restore_probe(wing+" 只记录真实经历")
		if state!=5:
			visit(wing+"_evidence")
			inspect("case_read")
			check(t.cases[wing]==(state|1),wing+" 事后补取证据不重置结案")
			restore_probe("补取证据")

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	await process_frame
	mechanics()
	independent_paths()
	start(4)
	duty()
	start(5)
	await neighbours()
	start(6)
	for wing in g.s.harbor.trail.Cases.FILES:
		await evidence(wing)
	cross_rooms()
	print("Wing inquiry ",checks," checks, ",failed," failed")
	g.queue_free()
	await process_frame
	quit(int(failed>0 or checks<150))
