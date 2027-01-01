extends SceneTree
## 常规回归用 4 个种子。命令行末尾追加 -- --loot-profile，在隔离用户目录写出 96 个种子的两张表。
## 清空全图只为独立测补货。实际原件、带回、放回、失败和次夜复访由另两趟独立开局验证。
const Session=preload("res://core/session.gd")
const Cycle=preload("res://raid/loot_cycles.gd")
const Field=preload("res://raid/field_stock.gd")
const District=preload("res://raid/district_stock.gd")
const Bottom=preload("res://raid/false_bottom.gd")
const Grade=preload("res://raid/find_grade.gd")
const Lids=preload("res://raid/receptacles.gd")
const TR=preload("res://raid/trail_run.gd")
const Roads=preload("res://raid/avenues.gd")
const Locations=preload("res://world/locations.gd")
const DATES:=[4,5,7,10,13]
var out:FileAccess
var meta:FileAccess
var rows:=0
var failed:=0
var empty:={}
var ranks:=[0,0,0,0,0,0]
var previous:={}
var pairs:=0
var repeated:=0

const Search=preload("res://raid/case_search.gd")
const Landed=preload("res://shop/landed_goods.gd")
const PUMP:="trail_box_pump"
var checks:=0
var totals:={"posted":0,"valuable":0,"red":0,"trips":0,"uids":0,"landed":0,"put_back":0,"failed_back":0,"partial":0,"same_uid":0,"refilled":0}

func check(ok:bool,reason:String) -> bool:
	checks+=1
	if ok: return true
	failed+=1
	if failed<=10: push_error(reason)
	return false

func _initialize() -> void:
	var full:="--loot-profile" in OS.get_cmdline_user_args()
	var samples:=96 if full else 4
	if full:
		out=FileAccess.open("user://loot-goods.tsv",FileAccess.WRITE)
		meta=FileAccess.open("user://loot-sources.tsv",FileAccess.WRITE)
		if not check(out!=null and meta!=null,"无法写入隔离用户目录"):
			quit(1)
			return
		meta.store_line("loc\ttitle\tname\tkind\tstyle\tdistrict\trisk\tx\tfloor\thostile\tnpassive\torigin")
		out.store_line("seed\tdate\tloc\titems\tsealed")
		print("Loot profile ",OS.get_user_data_dir())
	_stock_rules()
	for seed_id in range(1,samples+1):
		var s=Session.new()
		s.new_game(seed_id)
		s.flow.stage="trading"
		s.flow.rank=2
		s.inv.opening_kit=false
		for date in DATES: _night(s,date)
		_pump_run(seed_id)
		_guarded(seed_id)
		if seed_id%16==0: print("Seed ",seed_id," rows ",rows)
	if full:
		meta.close()
		out.close()
	check(rows==samples*DATES.size()*Field.BOX_IDS.size(),"全货位样本齐全")
	check(pairs==samples*(Roads.BINS.size()-1) and repeated*12<pairs,"相邻两夜按整箱品种复算重复")
	check(totals.landed==totals.uids and totals.failed_back==totals.uids,"两条分支的原件都可追溯")
	for key in ["trips","partial","posted","put_back","same_uid","refilled"]:
		check(totals[key]==samples,"结算样本数 "+key)
	print("Sweep rows ",rows," empty by day ",empty," grade counts ",ranks," repeated ",repeated,"/",pairs)
	print("Route samples ",totals)
	print("Loot profile ",checks," checks, ",failed," failed")
	quit(int(failed>0))

func _stock_rules()->void:
	var s:=Session.new()
	s.new_game(1)
	var t=s.harbor.trail
	for loc in t.BINS.keys()+Roads.BINS.keys():
		var pool:Array=t.stock_pool(loc)
		check(not pool.is_empty(),"常备货 "+loc)
		for kind in pool:
			var item:=s.inv.info(kind)
			check(item and item.get("earliest",1)==1 and Field.original(kind)=="" and pool.count(kind)==1,"可轮换且无重复 "+loc+" "+kind)
		if Roads.BINS.has(loc):
			var side:=int(loc.get_slice("_",2).to_int()>=8*Roads.SPAN)
			var zone:String=t.SEGMENTS[Roads.LINKS[Roads.BINS[loc]][side]].zone
			check(District.district(loc)==zone and t.stock_risk(loc)==t.STOCK_RISK[zone],"同区取货与估质 "+loc)
	for at in Bottom.HIDDEN+Bottom.POSTS[0]+Bottom.POSTS[1]+Bottom.POSTS[2]:
		for kind in Bottom.RESERVE[at]:
			var info:=s.inv.info(kind)
			check(info and info.price>6 and not Grade.is_red(kind) and Field.original(kind)=="","双封日常货 "+at+" "+kind)

func _night(s,date:int) -> void:
	s.day.day=date
	s.day.hour=18
	s.day.shop="closed"
	s.day.raid="fresh"
	s.flow.acknowledged=date
	s.level=1
	s.feet=Vector2(305,615)
	if date!=DATES[0]: Cycle.advance(s)
	if s.enter("trail")!="":
		failed+=1
		return
	var h=s.harbor
	var t=h.trail
	for loc in t.BINS:
		t.arrive(t.BINS[loc])
		TR.populate(s)
		if meta and s.draw_seed==1 and date==DATES[0]:
			var row:Dictionary=t.current()
			var ls:Dictionary=TR.Layout.sections[t.at]
			_source(s,loc,row.name,t.stock_risk(loc),row.box,ls.box,t.People.patrol(s,ls.patrol),",".join(row.items))
		_measure(s,loc)
	for loc in Roads.BINS:
		var line:int=Roads.BINS[loc]
		t.arrive(Roads.LINKS[line][0])
		t.road={"line":line,"index":loc.get_slice("_",2).to_int()}
		TR.populate(s)
		if meta and s.draw_seed==1 and date==DATES[0]:
			var f:int=TR.Decks.street(s)
			var pool:Array=t.stock_pool(loc)
			_source(s,loc,Roads.name_of(t.road),t.stock_risk(loc),Roads.spots(t.road,f)[loc][0],f,[f] if t.People.road_watch(s,line,t.road.index) else [],",".join(pool))
		_measure(s,loc)
	t.road={}
	t.arrive(t.HOME)
	for area in h.ROUTES:
		if area!="street": h._arrive(s,area,true)
		else: h.area="street"
		if area=="apartment":
			s.market.flags.trunk=true
			h.inspect(s,"trunk")
		for loc in Field.ROOMS:
			if Field.ROOMS[loc]!=area: continue
			if meta and s.draw_seed==1 and date==DATES[0]:
				var r:Dictionary=h.ROUTES[area]
				var point:Array=Locations.get_map(s)[loc]
				_source(s,loc,r.name,r.risk_id,point[0],point[1],r.levels,area)
			s.inv.field.touch(loc)
			_measure(s,loc)
	s.finish(true)

func _source(s,loc:String,title:String,risk:String,x:int,floor_id:int,actors:Array,contents:String)->void:
	var enemies:=[]
	var passive:=[]
	for z in actors:
		if s.harbor.trail.People.peaceful(s,z): passive.append(str(z))
		else: enemies.append(str(z))
	meta.store_line("\t".join([loc,title,Lids.label(loc),Lids.kind(loc),Lids.style(loc),District.district(loc),risk,str(x),str(floor_id),",".join(enemies),",".join(passive),contents]))


func _measure(s,loc:String)->void:
	var t=s.harbor.trail
	var goods:Array=s.inv.list_at(loc)
	var legacy:=Field.ROOMS.has(loc)
	var day:int=s.day.day
	var stopped:bool=(loc==t.LAUNDRY_BOX and day!=DATES[0]) or (legacy and day==5) or (loc=="relief" and day>7)
	if goods.is_empty(): empty[day]=empty.get(day,0)+1
	check(goods.is_empty()==stopped,"复访停供范围 "+loc+" "+str(day))
	var kinds:=[]
	var results:=[]
	for it in goods:
		var rank_id:=Grade.rank_of(it)
		ranks[rank_id]+=1
		kinds.append(it.kind)
		if out: results.append("%s:%d:%d:%d"%[it.kind,it.q,s.inv.base_value(it),rank_id])
	if out:
		var seal:=""
		if t.seals.get(loc)=="sealed":
			var shot:=Bottom.draw(s.draw_seed,day,t.at,t.current().zone)
			seal="%s:%d:%d:%d"%[shot.kind,shot.q,s.inv.info(shot.kind).price,Grade.rank_of(shot)]
		out.store_line("%s\t%s\t%s\t%s\t%s"%[s.draw_seed,day,loc,",".join(results),seal])
	rows+=1
	if Roads.BINS.has(loc) and loc!=Landed.PRINT_BIN:
		kinds.sort()
		if day==4: previous[loc]=kinds
		if day==5:
			pairs+=1
			if previous[loc]==kinds: repeated+=1
	if not legacy:
		TR.populate(s)
		check(goods==s.inv.list_at(loc),"到场重进无重抽 "+loc)
	for it in goods: s.inv.remove(it.id)
	if not legacy:
		TR.populate(s)
		check(not s.inv.list_at(loc),"取空重进无重发 "+loc)

func _at(s,spot:Array)->void:
	s.level=spot[1]
	s.feet=Vector2(spot[0],765-150*s.level)

func _pump(s)->bool:
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	_at(s,[305,1])
	if not check(s.enter("trail")=="","从铺门带包出发"): return false
	_at(s,TR.places(s).trail_laundry)
	s.harbor.cross(s,"trail_laundry")
	if not check(s.harbor.trail.at=="laundry","到晾衣巷"):return false
	_at(s,TR.places(s).bypass_pipe)
	s.harbor.cross(s,"bypass_pipe")
	if not check(s.harbor.trail.at=="pump","沿明管进入泵房"):return false
	_at(s,TR.places(s)[PUMP])
	return true

func _search(s,half:=false,loc:=PUMP)->void:
	var search:=Search.new()
	check(search.begin(s,loc,Lids.kind(loc)),"实物开法 "+loc)
	for n in 12:
		var uid:=search.current(s.inv)
		if uid=="": break
		var secs:=search.duration_for(s.inv,s.inv.items[uid])*(.5 if half else 1.)
		search.advance(s,secs,false)
		check(s.run.tick(secs,s.feet.x,s.level,false)=="","逐件翻找耗滤罐")
		if half: break
	if not half: check(search.current(s.inv)=="","没有未辨认的货")

func _resume(data:Dictionary):
	var copy:=Session.new()
	if not check(copy.restore(JSON.parse_string(JSON.stringify(data))),"同版原件和封条续读 "+copy.restore_issue):return null
	return copy

func _pump_run(seed_id:int)->void:
	var s:=Session.new()
	s.new_game(seed_id)
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=4
	s.skills.saw_lock=true
	s.skills.progress.pick=0
	s.skills.studied.pick=3
	var pick:=s.inv.add("lockpick","bag",70,"手作台 · 练习锁")
	if not check(pick!="" and s.can_pick(),"带针") or not _pump(s):return
	_search(s)
	var old:=s.inv.list_at(PUMP).duplicate(true)
	for item in old:
		if not check(s.inv.move(item.id,"bag")=="","泵房表层货能装入初始包 "+str(seed_id)):return
	if not check(s.open_case(PUMP)=="" and s.open_case(PUMP)!="","只有一次开底结算"):return
	var found:=s.inv.list_at(PUMP)
	if not check(found.size()==1,"一件夹层货"):return
	var original:Dictionary=found[0].duplicate(true)
	var uid:String=original.id
	var plan:=Bottom.draw(seed_id,s.day.day,"pump","lanes")
	check(original.kind==plan.kind and original.q==plan.q,"封底实物和抽取一致")
	_search(s,true)
	check(s.inv.field.concealed(uid) and s.inv.move(uid,"bag")!="","未翻明白不能取")
	var retry=_resume(s.dump())
	if not retry:return
	if check(retry.inv.field.concealed(uid) and retry.inv.items[uid]==original,"续读半件同一原物"): totals.partial+=1
	_search(retry)
	if not check(retry.inv.move(uid,"bag")=="","夹层实物装包 "+str(seed_id)):return
	old.append(original)
	totals.trips+=1
	totals.uids+=old.size()
	var stock:Dictionary=retry.dump()
	for branch in ["home","return","lost"]:
		_branch(stock,old,branch)

func _branch(stock:Dictionary,old:Array,branch:String)->void:
	var s=_resume(stock)
	if not s:return
	var last:Dictionary=old.back()
	var uid:String=last.id
	var all_items:Dictionary=s.inv.dump()
	TR.populate(s)
	check(s.inv.dump()==all_items and s.open_case(PUMP)!="","原件在包中，重进原柜不能再补")
	if branch=="lost":
		s.run.remaining=0.
		s.finish(true)
		for item in old:
			if check(s.inv.items[item.id].loc==PUMP and s.inv.items[item.id].q==item.q and not s.inv.items[item.id].has("landed_from"),"整趟撤回仍属原柜"):totals.failed_back+=1
		check(not s.flow.counter_book.arrivals,"撤回不记货")
		return
	if branch=="return":
		var src:Array=s.inv.field.sources[uid]
		if not check(s.inv.move(uid,src[0],src[1],src[2],src[3])=="" and s.inv.items[uid]==last,"中途退回夹层原格"):return
		totals.put_back+=1
	_at(s,TR.places(s).trail_laundry)
	s.harbor.cross(s,"trail_laundry")
	if not check(s.harbor.trail.at=="laundry","从泵房内抽闩返回"):return
	_at(s,TR.places(s).trail_shop)
	s.harbor.cross(s,"trail_shop")
	if not check(s.harbor.trail.at=="shop","走回铺门"):return
	_at(s,TR.places(s).exit)
	s.finish(true)
	if branch=="home":
		for item in old:
			var it:Dictionary=s.inv.items[item.id]
			if check(s.inv.is_owned_location(it.loc) and it.kind==item.kind and it.home=="" and it.q==Landed.kept_quality(item,s.inv.bag_tier),"原物入店，只有料受潮一次"):totals.landed+=1
	else: check(not s.flow.counter_book.arrivals.has(uid),"留在泵房的夹层件不记账")
	if not check(s.close_day()=="","收工结夜"):return
	if not _pump(s):return
	var next=_resume(s.dump())
	if not next:return
	var again:Array=next.inv.list_at(PUMP)
	if branch=="home":
		if check(again and Bottom.state(next,PUMP)=="sealed" and not again.any(func(v):return v.id==uid),"昨夜取清后新件新封"):totals.refilled+=1
	else:
		var unchanged:bool=next.inv.items.get(uid)==last and again.size()>1 and Bottom.state(next,PUMP)=="open" and not next.case_available(PUMP)
		if check(unchanged,"前夜夹层仍是原件，新料只进表层"):totals.same_uid+=1

# 以到达风井口的当晚为起点。沿主街进落客广场，隔日从留下的站牌回到原柜。
func _drive(s,dir:int,target:int)->void:
	var road:Dictionary=s.harbor.trail.road
	while dir*(target-road.index)>0:
		Roads._leave(s)
		road.index+=dir
		s.feet.x=Roads.BASE+2 if dir>0 else Roads.BASE+Roads.WIDTH-2
		Roads._arrive(s)

func _plaza(s)->bool:
	_drive(s,1,Roads.hub(3,Roads.EAST))
	_at(s,TR.places(s).road_east)
	s.harbor.cross(s,"road_east")
	if not check(s.harbor.trail.at=="plaza","从上城坡东口进入落客广场"):return false
	_at(s,TR.places(s).trail_box_plaza)
	return true

func _guarded(seed_id:int)->void:
	var s:=Session.new()
	s.new_game(seed_id)
	s.flow.stage="trading"
	s.flow.rank=2
	s.inv.opening_kit=false
	s.day.day=4 if Bottom.posted(seed_id,4,"plaza") else 5
	s.day.hour=18
	s.day.shop="closed"
	s.flow.acknowledged=s.day.day
	s.skills.saw_lock=true
	s.skills.progress.pick=0
	s.skills.studied.pick=3
	s.inv.add("lockpick","bag",70,"手作台 · 练习锁")
	_at(s,[305,1])
	if not check(s.enter("trail")=="","出发"):return
	s.harbor.trail.arrive("vent")
	TR._land(s)
	_at(s,TR.places(s).trail_plaza)
	s.harbor.cross(s,"trail_plaza")
	if not check(not s.harbor.trail.road.is_empty(),"进入上城坡") or not _plaza(s):return
	const LOC:="trail_box_plaza"
	var guards:Array=s.run.patrols
	if not check(guards.size()==1 and not guards[0].peaceful and guards[0].floor==s.level,"当夜押货人"):return
	s.feet.x=guards[0].x-84
	for _n in 3:
		check(s.run.pulse(s.feet.x,s.level)=="","应战")
		s.run.encounter.step(s.run,.45,s.feet.x,s.level)
	if not check(guards[0].gone and s.run.cleared==1,"清场"):return
	_at(s,TR.places(s)[LOC])
	_search(s,false,LOC)
	if not check(Bottom.double_lock(s,LOC) and s.open_case(LOC)=="" and s.open_case(LOC)!="","双封只交一件"):return
	_search(s,false,LOC)
	var found:=s.inv.list_at(LOC).filter(func(it):return it.origin.ends_with(Bottom.ORIGIN))
	if not check(found.size()==1,"实物夹层"):return
	var it:Dictionary=found[0].duplicate(true)
	var draw:=Bottom.draw(seed_id,s.day.day,"plaza","heights")
	check(draw.kind==it.kind and draw.q==it.q,"押货件与预抽一致")
	if not check(s.inv.move(it.id,"bag")=="","只取押货件"):return
	var again=_resume(s.dump())
	if not again:return
	_at(again,TR.places(again).trail_vent)
	again.harbor.cross(again,"trail_vent")
	if not check(not again.harbor.trail.road.is_empty(),"回站牌"):return
	_drive(again,-1,Roads.hub(3,Roads.PLATFORM))
	_at(again,TR.places(again).road_stop)
	TR.cross(again,"road_stop","board")
	var carried:Dictionary=again.inv.items[it.id]
	if not check(not again.away() and again.inv.is_owned_location(carried.loc) and carried.kind==it.kind and carried.home=="" and carried.q==Landed.kept_quality(it,again.inv.bag_tier),"乘车只带走原件"):return
	totals.posted+=1
	totals.valuable+=int(again.inv.base_value(carried)>=35)
	totals.red+=int(Grade.is_red(carried.kind))
	if not check(again.close_day()=="","隔天从站牌接续"):return
	again.day.hour=18
	again.day.shop="closed"
	again.flow.acknowledged=again.day.day
	if not check(again.enter("trail")=="","次夜出门"):return
	_at(again,TR.places(again).trail_laundry)
	again.harbor.cross(again,"trail_laundry")
	_at(again,TR.places(again).road_board)
	again.harbor.cross(again,"road_board")
	if not check(not again.harbor.trail.road.is_empty(),"回到原站牌") or not _plaza(again):return
	check(again.run.patrols.is_empty() and Bottom.state(again,LOC)=="" and not again.case_available(LOC),"次夜换岗，没有双封")
	check(again.inv.items[it.id].home=="" and again.inv.items[it.id].loc!=LOC,"原件仍在店方")
