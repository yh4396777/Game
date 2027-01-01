extends "res://tests/facilities_ui.gd"
## Fixture gives a funded shop, unlocked floors and raw stock. Construction,
## upgrades, work orders, placement, returns and ledger entries are live.
const Session=preload("res://core/session.gd")
const Facility=preload("res://shop/facilities.gd")
var cycles:=0
var poses:=0
var demolished:=0
var seen:={}
var variants:=0
var pads:=0
var rejected:=0
const Style=preload("res://ui/theme.gd")

func _prepare(s) -> void:
	s.new_game(732)
	s.flow.stage="trading"
	s.flow.rank=7
	s.market.flags.shop_rank=7
	s.day.day=9
	s.day.cash=200000
	s.inv.opening_kit=false
	s.level=1
	s.feet=Vector2(1164,615)
	for n in 4: s.inv.upgrade_bag()
	s.market.morning(s)
	s.trade.generate(s.day,s.draw_seed,s.market.flags,s.market.orders)
	for key in C.EXTRA:
		check(s.facilities.buy(s,key,true)=="","expand "+key)

func _parts(s,need:Dictionary) -> Array:
	var ids:=[]
	for kind in need:
		for n in need[kind]:
			var uid:String=s.inv.add(kind,"bag",60,"货样")
			check(uid!="","allocate "+kind)
			ids.append(uid)
	return ids

func _stand(s,id:String) -> void:
	var f=s.facilities
	var u:Dictionary=f.units[id]
	s.level=2 if u.level==4 else u.level
	f.roof_station=2 if u.level==4 else 0
	s.feet=Vector2(f.approach(u),765-150*s.level)
	check(f.near(s,id),"reachable "+u.plan)

func _install(s,plan:String,product:bool,x:int,level:int) -> String:
	var f=s.facilities
	var key:=plan
	var parts:=[]
	if product:
		if f.order_product(s,key,f.serial)!="": return ""
		key="unit_%d"%f.serial
		check(f.place(s,key,[],x,level,1,false)!="","cannot place before arrival "+plan)
		s.day.day=f.units[key].eta
	else:
		if not f.known.has(plan) and f.buy(s,plan)!="": return ""
		parts=_parts(s,C.PLANS[plan][3])
	var err:String=f.place(s,key,parts,x,level,1,false)
	if err!="":
		check(false,plan+" "+err)
		return ""
	var id:="unit_%d"%f.serial
	_stand(s,id)
	return id

func _roundtrip(s,plan:String,id:String) -> void:
	var other=Facility.new()
	check(other.restore(JSON.parse_string(JSON.stringify(s.facilities.dump()))),"restore "+plan)
	check(JSON.parse_string(JSON.stringify(other.units.get(id,{})))==JSON.parse_string(JSON.stringify(s.facilities.units[id])),"kept identity and pose "+plan)

func _zones(s,id:String) -> void:
	var f=s.facilities
	var u:Dictionary=f.units[id]
	for zone in C.spans(f.expansions,u.plan):
		var x:=floori((zone[1]+zone[2])*.5)
		var w:=Facility.box(x,zone[0],1,u.plan,u.tier,u.has("purchase")).size.x
		var backup:Dictionary=f.dump()
		var error:String=f.place(s,id,[],x,zone[0],1,false)
		if x-.5*w<zone[1] or x+.5*w>zone[2]:
			check(error!="" and f.dump()==backup,"too wide "+u.plan)
			rejected+=1
			continue
		check(error=="","placement %s %s %s"%[u.plan,zone,error])
		if error!="": continue
		_stand(s,id)
		pads+=1
	if u.plan in C.ROOF_PLANS:
		check(f.stow(s,id)=="","prepare roof")
		s.level=2
		f.roof_station=2
		check(f.place(s,id,[],C.PAD_X,4,-1,true)=="" and f.roof_device()==id,"roof "+u.plan)
		_stand(s,id)
		_roundtrip(s,u.plan,id)
		check(f.stow(s,id)=="","leave roof")
		f.roof_station=0

func _pose(s,id:String,tier:int) -> bool:
	var f=s.facilities
	var u:Dictionary=f.units[id]
	var plan:String=u.plan
	var original:Dictionary=f.dump()
	var cash:int=s.day.cash
	_zones(s,id)
	for turn in [-1,1]:
		for mirror in [false,true]:
			for zone in [[738,0],[(888 if C.decor(plan) else 1164),1],[809,2],[600,3]]:
				var failure:String=f.place(s,id,[],zone[0],zone[1],turn,mirror)
				check(failure=="","move %s %s %s"%[plan,zone,failure])
				if failure!="": return false
				_stand(s,id)
				check(u.tier==tier and u.dir==turn and u.mirror==mirror and u.level==zone[1] and u.x==zone[0],"pose "+plan)
				check(f.bounds(id).has_area() and s.day.cash==cash,"live footprint without fees")
				poses+=1
				var snapshot:Dictionary=f.dump()
				check(f.place(s,id,[],959,1,-turn,not mirror)!="" and f.dump()==snapshot,"blocked landing does not move "+plan)
			_roundtrip(s,plan,id)
	check(f.place(s,id,[],(888 if C.decor(plan) else 1164),1,1,false)=="","return to workbench "+plan)
	_stand(s,id)
	check(f.place(s,id,[],(888 if C.decor(plan) else 1164),1,0,false)!="" and f.dump()==original,"invalid direction rejected")
	return true

func _batch(s,id:String,line:String,tier:int) -> bool:
	var f=s.facilities
	var u:Dictionary=f.units[id]
	var spec:=C.recipe(line,tier)
	var parts:=_parts(s,spec.need)
	var tag:="%s Lv.%d %s "%[u.plan,tier,line]
	if parts:
		var backup:Dictionary=s.inv.dump()
		check(f.start(s,id,line,parts.slice(1))!="" and s.inv.dump()==backup and not u.batch,tag+"missing material rollback")
		s.inv.hold(parts[0])
	var error:String=f.start(s,id,line,parts)
	if error!="":
		check(false,tag+error)
		return false
	check(s.inv.held=="" and s.inv.list_at("bag").is_empty(),tag+"inputs consumed once")
	check(f.start(s,id,line,parts)!="" and f.manage_error(s,id)!="" and f.stow(s,id)!="",tag+"busy")
	for n in spec.days:
		check(f.claim(s,id)!="" and u.batch.left==spec.days-n,tag+"wait")
		s.day.day+=1
		for repeat in 2: f.next_day(s,"雨天" if line=="catch" else "阴天")
	check(u.batch.left==0 and f.output(id).out==spec.out,tag+"ready")
	check(f.place(s,id,[],809,2,1,false)!="" and f.dismantle(s,id,true)!="",tag+"occupied output")
	_roundtrip(s,u.plan,id)
	var result:String=f.claim(s,id)
	check(result=="" and f.claim(s,id)!="" and u.batch.is_empty(),tag+"claim once "+result)
	var actual:={}
	for item in s.inv.list_at("bag"):
		actual[item.kind]=actual.get(item.kind,0)+1
		if line in C.WATER_LINES: check(item.id in parts and item.proof==0,tag+"same bottle, no free proof")
		s.inv.remove(item.id)
	check(actual==spec.out,tag+"complete tray "+str(actual))
	cycles+=1
	seen[line]=true
	return true

func _salvage(s,id:String,spent:Dictionary) -> bool:
	var f=s.facilities
	var plan:String=f.units[id].plan
	var before:Dictionary=f.dump()
	var cash:int=s.day.cash
	check(f.dismantle(s,id,false)!="" and f.dump()==before,"confirmation required "+plan)
	var refund:Dictionary=f.salvage(id)
	check(refund.is_empty()==spent.is_empty(),"only real material is refundable "+plan)
	for kind in refund:
		check(refund[kind]<=spent.get(kind,0) and refund[kind]>0,"refund bounded "+kind)
	if f.dismantle(s,id,true)!="": return false
	check(not f.units.has(id) and f.dismantle(s,id,true)!="" and s.day.cash==cash,"one demolition "+plan)
	check(f.known==before.known,"permanent plans")
	var actual:={}
	for item in s.inv.list_at("bag"):
		actual[item.kind]=actual.get(item.kind,0)+1
	check(actual==refund,"refund "+plan)
	demolished+=1
	return true

func _page_controls(tag:String) -> void:
	var rects:=[]
	for l in g.panel.card.get_children():
		if not l is Label: continue
		var font:Font=l.get_theme_font("font")
		var sz:int=l.get_theme_font_size("font_size")
		var dims:Vector2=font.get_multiline_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,l.size.x if l.autowrap_mode else -1,sz)
		check(dims.x<=l.size.x+1 and dims.y<=l.size.y+1,tag+" text "+l.text+" "+str(dims)+" "+str(l.size))
	for b in g.panel._choices:
		if not b.is_visible_in_tree(): continue
		var rect:Rect2=b.get_global_rect()
		var text_width:float=b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
		check(text_width<rect.size.x and Rect2(0,0,1600,900).encloses(rect),tag+" fit "+b.text)
		for other in rects: check(not other.intersects(rect),tag+" overlap "+b.text)
		rects.append(rect)
	variants+=1

func _menus(s,id:String) -> void:
	var u:Dictionary=s.facilities.units[id]
	var p=g.panel
	var prev=p.s
	p.s=s
	var tag:="%s %d "%[u.plan,u.tier]
	for large in [false,true]:
		p.large_type=large
		Style.large=large
		p.view("facilities","manage:"+id)
		_page_controls(tag+"manage")
		var can_upgrade:bool=not C.decor(u.plan) and u.tier<3
		check((_find("fill:"+id+":upgrade")!=null)==can_upgrade,tag+"upgrade available")
		if not can_upgrade and C.decor(u.plan): continue
		if can_upgrade:
			p.view("facilities","fill:"+id+":upgrade")
			_page_controls(tag+"upgrade")
			check(_find("commit:"+id).disabled and _focused(),tag+"unfunded upgrade")
		p.view("facilities","use:"+id)
		_page_controls(tag+"use")
		for line in C.lines_for(u.plan,3):
			check((_find("fill:"+id+":"+line)!=null)==C.can_produce(u.plan,line,u.tier),tag+"unlock "+line)
		for line in C.lines_for(u.plan,u.tier):
			var need:Dictionary=C.recipe(line,u.tier).need
			p.view("facilities","fill:"+id+":"+line)
			_page_controls(tag+line)
			check(_find("commit:"+id).disabled==(not need.is_empty()) and _focused(),tag+"empty "+line)
			var ids:=_parts(s,need)
			p.view("facilities","fill:"+id+":"+line+":"+",".join(ids)+":0")
			_page_controls(tag+line)
			check(not _find("commit:"+id).disabled and _focused(),tag+"ready "+line)
			for uid in ids: s.inv.remove(uid)
	p.clear(true)
	p.s=prev

func _fixture(plan:String,product:bool) -> bool:
	var s=Session.new()
	_prepare(s)
	var f=s.facilities
	var id:=_install(s,plan,product,(888 if C.decor(plan) else 1164),1)
	if id=="": return false
	var spent:Dictionary={} if product else C.PLANS[plan][3].duplicate()
	for tier in range(1,2 if C.decor(plan) else 4):
		if tier>1:
			var materials:=C.upgrade_cost(plan,tier-1)
			var cost:=_parts(s,materials)
			var result:String=f.upgrade(s,id,cost)
			if result!="":
				check(false,plan+" upgrade "+result)
				return false
			for k in materials: spent[k]=spent.get(k,0)+materials[k]
		if not _pose(s,id,tier): return false
		_menus(s,id)
		if not product:
			for line in C.lines_for(plan,tier):
				if not _batch(s,id,line,tier): return false
		if plan in C.STORAGE:
			var uid:String=s.inv.add("milk",id,60,"样品")
			if uid=="": return false
			check(f.stow(s,id)!="" and f.dismantle(s,id,true)!="","occupied "+plan)
			var milk:Dictionary=s.inv.items[uid].duplicate(true)
			check(f.place(s,id,[],C.COUNTER_SITES[0],1,1,false)=="" and id in s.inv.sale_locations(),"at till "+plan)
			_stand(s,id)
			check(f.place(s,id,[],809,2,-1,true)=="" and id not in s.inv.sale_locations(),"upstairs "+plan)
			_stand(s,id)
			check(s.inv.items[uid]==milk,"inventory follows cabinet")
			s.inv.remove(uid)
		var cash:int=s.day.cash
		check(f.stow(s,id)=="" and f.units[id].level==-1 and f.units[id].tier==tier,"stored "+plan)
		check(f.place(s,id,[],(888 if C.decor(plan) else 1164),1,1,false)=="" and s.day.cash==cash,"reinstall "+plan)
		_stand(s,id)
		# Demolish a separate copy so the same machine can be upgraded again.
		var copy=Session.new()
		check(copy.facilities.restore(JSON.parse_string(JSON.stringify(f.dump()))),"restore copy")
		check(copy.inv.restore(JSON.parse_string(JSON.stringify(s.inv.dump()))),"copy installation")
		_stand(copy,id)
		check(_salvage(copy,id,spent),"dismantle "+plan)
	return true

func _at(x:int,level:=1) -> void:
	g.s.feet=Vector2(x,765-150*level)
	g.s.level=level
	g._sync(true)
	g.step(.55)

func _picture(label:String) -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_cmdline_user_args().has("--shots"): return
	for frame in 3: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_environment("APPDATA")+"/"+label+".png")==OK,"picture "+label)

func _find(intent:String) -> Button:
	for b in g.panel._choices:
		if b.is_visible_in_tree() and b.get_meta("intent","")=="facility/"+intent: return b
	return null

func _focused() -> bool:
	var b:=root.gui_get_focus_owner()
	return b is Button and b in g.panel._choices and b.is_visible_in_tree() and not b.disabled

func _controls(large:bool) -> void:
	g.command("new")
	g.panel.clear()
	g.panel.large_type=large
	Style.large=large
	var s=g.s
	_prepare(s)
	var f=s.facilities
	_at(524)
	var counter=g.world.closeup
	var point:Vector2=counter.projected(counter._point(1087,345,counter.CASE_Z))
	var before:Vector2=s.feet
	check(counter.target(point)=="shelf","T13 shelf hit")
	click(point)
	check(g.panel.page=="pack" and g.panel.arg=="shelf" and s.feet==before,"T13 default shelf "+g.panel.page+" "+g.panel.arg)
	g.panel.clear()
	click(point,MOUSE_BUTTON_RIGHT)
	check(not g.panel.visible and g.notice.visible and s.feet==before and f.upgrade_fixed(s,"shelf",[])!="","T13 no remote upgrade")
	var first:=_install(s,"purifier",false,1164,1)
	var second:=_install(s,"purifier",false,809,2)
	var parts:=_parts(s,{"metal":2,"filter":1,"electronic":1})
	_at(821,2)
	point=g.world.stage.to_global(f.bounds(second).get_center())
	click(point)
	check(not g.panel.visible,"T13 upstairs mouse")
	key(KEY_E)
	check(g.panel.arg=="use:"+second,"T13 upstairs E "+g.panel.arg)
	key(KEY_ESCAPE)
	click(point,MOUSE_BUTTON_RIGHT)
	check(g.panel.arg=="manage:"+second,"T13 upstairs right "+g.panel.arg)
	if not _find("fill:"+second+":upgrade"): return
	hit("facility/fill:"+second+":upgrade")
	for uid in parts: hit("facility/slot:"+uid)
	check(_find("commit:"+second).disabled and f.units[second].tier==1,"T15 missing")
	_at(1100,2)
	for frame in 2: await process_frame
	check(not g.panel.visible and s.inv.items.has_all(parts),"T15 leave")
	_at(821,2)
	parts.append_array(_parts(s,{"electronic":1}))
	g.show_page("facilities","manage:"+second)
	hit("facility/fill:"+second+":upgrade")
	for uid in parts: hit("facility/slot:"+uid)
	check(not _find("commit:"+second).disabled,"T15 funded")
	check(s.inv.move(parts.back(),"kitchen")=="","T15 change while open")
	hit("facility/commit:"+second)
	check(f.units[second].tier==1 and s.inv.items.has_all(parts),"T15 stale transaction")
	check(_find("commit:"+second).disabled and _focused() and g.panel.arg.get_slice(":",3)==",".join(parts.slice(0,-1)),"T15 stale refocus "+g.panel.arg)
	await _picture("matrix-stale-"+str(large))
	check(s.inv.move(parts.back(),"bag")=="","T15 return")
	g.show_page("facilities",g.panel.arg)
	if parts.back() not in g.panel.arg.get_slice(":",3).split(","): hit("facility/slot:"+parts.back())
	hit("facility/commit:"+second)
	g.command("facility/commit:"+second)
	check(f.units[first].tier==1 and f.units[second].tier==2 and s.inv.list_at("bag").is_empty(),"T15 only second upgraded once")
	var snapshot:Dictionary=f.dump()
	g.show_page("facilities","manage:"+second)
	hit("facility/place:"+second)
	check(g.layout.visible,"move opened")
	key(KEY_R)
	key(KEY_F)
	key(KEY_ESCAPE)
	check(not g.layout.visible and f.dump()==snapshot,"cancel move")
	g.panel.clear()
	for id in [first,second]:
		_stand(s,id)
		var line:="clean" if id==first else "distill"
		check(f.start(s,id,line,_parts(s,C.recipe(line,f.units[id].tier).need))=="","parallel launch")
	s.day.day+=1
	f.next_day(s,"晴天")
	for id in [second,first]:
		_stand(s,id)
		check(f.claim(s,id)=="","independent output")
	check(s.inv.list_at("bag").size()==6,"parallel quantity")
	g.panel.clear()
	# A moved source bottle must not retain a dose or silently select its replacement.
	for it in s.inv.list_at("bag"): s.inv.remove(it.id)
	var raw:=_parts(s,{"raw":3})
	g.show_page("facilities","use:"+first)
	hit("facility/fill:"+first+":clean")
	for uid in raw.slice(0,2): hit("facility/slot:"+uid)
	g.command("facility/dose:"+raw[0]+":500")
	check(s.inv.move(raw[0],"kitchen")=="","change liquid while open")
	hit("facility/commit:"+first)
	check(_find("commit:"+first).disabled and _focused() and g.panel.arg.get_slice(":",3)==raw[1],"prune expired water only")
	check(not g.panel.get_meta("water_dose",{}).has(raw[0]) and s.inv.items.has_all(raw),"clear dose without consumption")
	hit("facility/slot:"+raw[2])
	check(not _find("commit:"+first).disabled,"new bottle needs manual selection")
	key(KEY_ESCAPE)
	check(not f.units[first].batch and s.inv.items.has_all(raw),"cancel after liquid error")
	g.panel.clear()
	for spot in [[1164,1],[737,0],[636,3],[1425,1]]:
		check(f.place(s,first,[],spot[0],spot[1],1,false)=="","T13 move "+str(spot))
		_at(f.approach(f.units[first]),spot[1])
		point=g.world.stage.to_global(f.bounds(first).get_center())
		click(point)
		check(not g.panel.visible,"T13 no mouse default "+str(spot))
		key(KEY_E)
		check(g.panel.visible and g.panel.arg=="use:"+first,"T13 E "+str(spot)+" "+g.panel.arg)
		g.panel.clear()
		click(point,MOUSE_BUTTON_RIGHT)
		check(g.panel.visible and g.panel.arg=="manage:"+first,"T13 right "+str(spot)+" "+g.panel.arg)
		g.panel.clear()

func _interrupt(s) -> void:
	var f=s.facilities
	var snapshot:Dictionary=f.dump()
	for id in f.units:
		if id=="intake": continue
		_at(f.approach(f.units[id]),2)
		g.show_page("facilities","manage:"+id)
		hit("facility/place:"+id)
		check(g.layout.visible,"begin moving "+f.units[id].plan)
		key(KEY_R)
		key(KEY_F)
		key(KEY_ESCAPE)
		check(not g.layout.visible and f.dump()==snapshot,"cancel moving "+f.units[id].plan)
		g.panel.clear()

func _decor() -> void:
	g.command("new")
	var s=g.s
	_prepare(s)
	for plan in ["rug","sconce","sofa","wallpaper","boards"]:
		check(_install(s,plan,true,808,2)!="","furniture "+plan)
	var props:={"pendant":860,"plant":897,"poster":902,"table":510,"statue":580,"neon":565}
	for key in props:
		var x:int=props[key]
		check(_install(s,key,true,x,2)!="","decor "+key)
	_at(747,2)
	# Let the fresh session's opening comment finish before documenting the room.
	for frame in 40: g.step(.1)
	await _picture("matrix-salon")
	_interrupt(s)
	g.command("new")
	s=g.s
	_prepare(s)
	check(_install(s,"cot",true,799,2)!="","cot")
	check(_install(s,"cabinet",true,892,2)!="","cabinet")
	_at(705,2)
	for frame in 40: g.step(.1)
	await _picture("matrix-bedroom")
	_interrupt(s)

func _parallel(tier:int) -> void:
	var s=Session.new()
	_prepare(s)
	var f=s.facilities
	var spaces:=[[310,3],[410,3],[510,3],[610,3],[710,3],[810,3],[897,3],[690,0],[790,0],[890,0],[290,0],[385,0],[1164,1],[860,1],[521,2],[809,2]]
	var machines:={}
	for plan in C.PLANS:
		if plan=="tailor" or not C.lines_for(plan,tier): continue
		var at:Array=spaces.pop_front()
		var id:=_install(s,plan,false,at[0],at[1])
		if id=="": return
		for level in range(1,tier):
			check(f.upgrade(s,id,_parts(s,C.upgrade_cost(plan,level)))=="","parallel upgrade "+plan)
		var line:String=C.lines_for(plan,tier).back()
		var spec:=C.recipe(line,tier)
		check(f.start(s,id,line,_parts(s,spec.need))=="","parallel "+line)
		machines[id]=spec
	check(machines.size()==16,"all production machines")
	for step in range(1,6):
		s.day.day+=1
		f.next_day(s,"雨天" if step==1 else "阴天")
		f.next_day(s,"阴天")
		var copy=Facility.new()
		check(copy.restore(JSON.parse_string(JSON.stringify(f.dump()))),"parallel persistence")
		for id in machines:
			check(copy.units[id].batch.left==maxi(0,machines[id].days-step),"independent calendars "+id)
	var ids:=machines.keys()
	ids.reverse()
	for id in ids:
		_stand(s,id)
		check(f.claim(s,id)=="","independent tray "+id)
		var actual:={}
		for item in s.inv.list_at("bag"):
			actual[item.kind]=actual.get(item.kind,0)+1
			s.inv.remove(item.id)
		check(actual==machines[id].out,"parallel results "+id)

func run() -> void:
	g=Main.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.panel.quiet_motion=true
	for large in [false,true]: await _controls(large)
	await _decor()
	if not OS.get_cmdline_user_args().has("--controls"):
		for tier in [1,2,3]: _parallel(tier)
		for plan in C.PLANS:
			if plan!="tailor": check(_fixture(plan,false),"machine "+plan)
			await process_frame
		for plan in C.PRODUCTS:
			check(_fixture(plan,true),"furniture "+plan)
			await process_frame
		for line in C.LINES:
			if line not in ["coat","bag"]: check(seen.has(line),"line "+line)
	print("Workshop matrix 019 · ",poses," moves, ",pads," sites, ",rejected," rejected, ",demolished," demolitions, ",cycles," batches, ",variants," UI cases, ",checks," checks, ",errors," failures")
	var full:=not OS.get_cmdline_user_args().has("--controls")
	g.queue_free()
	await process_frame
	await process_frame
	quit(int(errors>0 or full and (cycles<118 or variants<848 or demolished<78)))
