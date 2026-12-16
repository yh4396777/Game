extends RefCounted
const C = preload("res://shop/facility_catalog.gd")
const T = preload("res://ui/theme.gd")
const Model = preload("res://world/facilities.gd")
const Bag = preload("res://ui/facility_bag.gd")
const TABS := {"shop":"永久蓝图","owned":"我的设备","stored":"已收纳","expand":"店铺扩建"}
const ROWS := 5

static func _button(p,text:String,intent:String,x:int,y:int,width:int,main:=false) -> Button:
	return p._btn(text,"facility/"+intent,x,y,width,main,56,T.px(20))

static func _model(p,key:String,level:int,x:int,y:int,scale_px:=1.) -> void:
	var n:=Node2D.new()
	p.card.add_child(n)
	n.position=Vector2(x,y)
	n.scale=Vector2.ONE*scale_px
	var u:={"plan":key,"tier":level,"dir":1,"mirror":false,"batch":{}}
	n.draw.connect(func(): Model.paint(n,u,Rect2(0,0,68,87),Color.WHITE))

static func _page(p,tab:String,ix:int) -> void:
	var s=p.s
	var f=s.facilities
	p._card("设备与扩建",954,762)
	p._label("%d G"%s.day.cash,628,26,210,47,T.px(22),T.GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var col:=0
	for key in TABS:
		_button(p,TABS[key],"go:"+key,39+col*217,99,210,tab==key)
		col+=1
	p._line(168)
	var entries:=[]
	match tab:
		"shop": entries=C.PLANS.keys()
		"unlocked": entries=f.known.keys()
		"expand": entries=C.EXTRA.keys()
		_:
			for id in f.units:
				if (f.units[id].level<0)==(tab=="stored"): entries.append(id)
	var count:=maxi(1,ceili(entries.size()/float(ROWS)))
	ix=clampi(ix,0,count-1)
	if not entries: p._label("还没有设备",60,210,690,72,T.px(23),T.SOFT)
	for n in mini(ROWS,entries.size()-ix*ROWS):
		var key:String=entries[n+ix*ROWS]
		var y:=187+95*n
		if tab in ["owned","stored"]:
			var u:Dictionary=f.units[key]
			_model(p,u.plan,u.tier,63,y+8,.73)
			p._label("%s · Lv.%d"%[u.name,u.tier],142,y,585,42,T.px(20))
			var detail:String=C.FLOORS[u.level]+"　"+f.state(key) if u.level>=0 else ""
			if not u.name.begins_with(C.PLANS[u.plan][0]):
				detail=C.PLANS[u.plan][0]+"　"+detail
			if detail!="": p._label(detail,142,y+43,550,37,T.px(17),T.SOFT)
			if u.level<0: _button(p,"重新摆放","place:"+key,689,y+12,221,true)
			else: _button(p,"查看位置","locate:"+key,689,y+12,221)
			continue
		var is_plan:=tab in ["shop","unlocked"]
		var row:Array=C.PLANS[key] if is_plan else C.EXTRA[key]
		var owned:bool=f.known.has(key) if is_plan else f.expansions.has(key)
		if is_plan: _model(p,key,1,66,y+12,.7)
		var col_x:=143 if is_plan else 63
		p._label(row[0],col_x,y,530,42,T.px(21))
		var detail:="Lv.%d　·　%d G"%[row[1],row[2]]
		if owned: detail="可重复建造" if is_plan else "已开通"
		elif not is_plan and row[3]!="": detail+="　·　需"+C.EXTRA[row[3]][0]
		if is_plan and f.tracked==key: detail+="　·　追踪中"
		p._label(detail,col_x,y+42,541,36,T.px(17),T.GOLD if owned else T.SOFT)
		if is_plan:
			_button(p,"查看蓝图" if not owned else "前往建造","plan:"+key,688,y+11,221,owned)
		elif not owned:
			_button(p,"查看报价","quote:"+key,688,y+11,221,s.shop_level()>=row[1])
	if count>1:
		_button(p,"‹","go:"+tab+":"+str(ix-1),313,681,75).disabled=ix==0
		p._label("%d / %d"%[ix+1,count],421,681,116,56,T.px(21)).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		_button(p,"›","go:"+tab+":"+str(ix+1),582,681,75).disabled=ix==count-1

static func _plan(p,key:String) -> void:
	var f=p.s.facilities
	var row:Array=C.PLANS[key]
	var missing:Dictionary=f.outstanding(p.s,row[3],f.available(p.s,row[3]))
	var owned:bool=f.known.has(key)
	p._card(row[0],862,646)
	_model(p,key,1,80,162,1.63)
	var result:=PackedStringArray()
	for line in row[4]: result.append(C.list_text(p.s.inv,C.LINES[line][1]))
	p._paragraph("每批　"+" / ".join(result),255,115,560,122,T.px(20),T.PAPER)
	p._paragraph("建造材料　"+C.list_text(p.s.inv,row[3]),255,241,555,141,T.px(19),T.SOFT)
	p._line(390)
	if owned:
		var caption:="还缺　"+C.list_text(p.s.inv,missing) if missing else "背包材料齐全"
		p._paragraph(caption,49,418,759,104,T.px(19),T.RUST if missing else T.MINT)
		_button(p,"取消追踪" if f.tracked==key else "追踪材料","track:"+key,50,546,224)
		_button(p,"开始摆放","place:"+key,548,546,263,true).disabled=not missing.is_empty()
	else:
		var caption:="店铺 Lv.%d　·　蓝图永久保留，每次安装另耗材料"%row[1]
		p._paragraph(caption,51,426,759,98,T.px(20),T.SOFT)
		_button(p,"购买蓝图　%d G"%row[2],"buy:"+key,457,546,353,true).disabled=p.s.shop_level()<row[1]

static func _unit(p,id:String,action:String) -> void:
	var f=p.s.facilities
	if not f.near(p.s,id):
		p._card("请靠近设施",652,220)
		return
	var u:Dictionary=f.units[id]
	var entry:Array=C.PLANS[u.plan]
	p._card(u.name,866,686)
	_model(p,u.plan,u.tier,91,139,1.53)
	var type_label:String="" if u.name.begins_with(entry[0]) else entry[0]+"　"
	p._label(type_label+"Lv.%d　·　%s"%[u.tier,C.FLOORS[u.level]],261,130,544,52,T.px(21))
	p._label(f.state(id),261,189,550,49,T.px(20),T.MINT)
	p._line(302)
	if action=="manage":
		var field:=LineEdit.new()
		field.name="UnitName"
		field.max_length=14
		field.text=u.name
		field.position=Vector2(51,334)
		field.size=Vector2(523,55)
		field.text_submitted.connect(func(_text): p.command.emit("facility/name:"+id))
		p.card.add_child(field)
		_button(p,"重命名","name:"+id,588,332,215)
		var reason:String=f.manage_error(p.s,id)
		if reason!="":
			p._label(reason,54,422,737,55,T.px(21),T.RUST)
		else:
			if u.tier<3: _button(p,"升级","fill:"+id+":upgrade",45,432,231,true)
			if u.level!=4: _button(p,"移动","place:"+id,288,432,231)
			_button(p,"收纳","stow:"+id,541,432,231)
			_button(p,"拆除…","remove:"+id,51,583,205)
		_button(p,"操作设备","use:"+id,520,583,278,true)
	elif u.batch:
		var spec:=C.recipe(u.batch.line,u.tier)
		p._paragraph(C.list_text(p.s.inv,spec.out)+"　·　品质 %d"%spec.quality,56,347,756,78,T.px(22),T.PAPER)
		var end:int=u.batch.last+u.batch.left
		if u.batch.left:
			var eta:="雨天或暴雨日收集，酸雨暂停" if spec.weather else "预计第 %d 天完成"%end
			p._paragraph(eta,56,438,755,83,T.px(20),T.SOFT)
		if not u.batch.left: _button(p,"整批领取","claim:"+id,530,582,264,true)
	else:
		for i in entry[4].size():
			var line:String=entry[4][i]
			var spec:=C.recipe(line,u.tier)
			var label:String=C.list_text(p.s.inv,spec.out)+"　·　%d 天"%spec.days
			_button(p,label,"fill:"+id+":"+line,49,331+73*i,765,i==0)
	if action=="use" and id!="intake": _button(p,"管理设备","manage:"+id,49,583,224)

static func _roof(p) -> void:
	var f=p.s.facilities
	p._card("屋顶引水台",876,676)
	p._label("可装一台水处理设备",54,102,740,63,T.px(21),T.SOFT)
	for i in C.ROOF_PLANS.size():
		var plan:String=C.ROOF_PLANS[i]
		var stored:=""
		for id in f.units:
			if f.units[id].plan==plan and f.units[id].level<0:
				stored=id
				break
		var y:=196+i*133
		_model(p,plan,1 if stored=="" else f.units[stored].tier,59,y+17,.91)
		var name:String=C.PLANS[plan][0] if stored=="" else f.units[stored].name
		p._label(name,170,y,656,57,T.px(22))
		if stored!="": _button(p,"从收纳取出","fit:"+stored,537,y,288,true)
		elif f.known.has(plan): _button(p,"核对材料","fit:"+plan,537,y,288,true)
		else: p._label("手机商城购买蓝图",170,y+53,632,52,T.px(18),T.SOFT)

static func _draft(p,id:String,line:String,ids:Array,page:int) -> void:
	var f=p.s.facilities
	if not f.near(p.s,id):
		p._card("请靠近设施",620,224)
		return
	var u:Dictionary=f.units[id]
	var upgrade:=line=="upgrade"
	if u.batch or (not upgrade and line not in C.PLANS[u.plan][4]) or (upgrade and u.tier>=3):
		_unit(p,id,"use")
		return
	var key:String=C.PLANS[u.plan][4][0] if upgrade else line
	var spec:=C.recipe(key,u.tier)
	var need:Dictionary=C.upgrade_cost(u.plan,u.tier) if upgrade else spec.need
	p._card(("升级　" if upgrade else "")+u.name,897,753)
	_model(p,u.plan,u.tier,76,123,1.03)
	if upgrade:
		_model(p,u.plan,u.tier+1,215,122,1.03)
		var old:=C.list_text(p.s.inv,spec.out)
		var improved:=C.recipe(key,u.tier+1)
		var fresh:=C.list_text(p.s.inv,improved.out)
		p._label("Lv.%d　→　Lv.%d"%[u.tier,u.tier+1],335,106,511,56,T.px(23),T.GOLD)
		p._paragraph("%s → %s　品质 %d → %d"%[old,fresh,spec.quality,improved.quality],335,166,505,104,T.px(18),T.PAPER)
	else:
		p._paragraph("产出　"+C.list_text(p.s.inv,spec.out),199,109,643,88,T.px(21),T.PAPER)
		var eta:="下个雨天或暴雨日收集" if spec.weather else "预计第 %d 天完成"%(p.s.day.day+spec.days)
		p._label(eta,199,204,661,53,T.px(20),T.SOFT)
	p._line(272)
	var n:=0
	for kind in need:
		var present:=[]
		for uid in ids:
			if p.s.inv.items.get(uid,{}).get("kind")==kind: present.append(uid)
		var label:="%s　%d / %d"%[p.s.inv.info(kind).name,present.size(),need[kind]]
		if present: label+="　　 撤回一份"
		var slot:=_button(p,label,"undo:"+kind,64,297+n*71,746,present.size()==need[kind])
		slot.set_drag_forwarding(Callable(),_accept.bind(p,kind,ids,need[kind],present.size()),_drop.bind(p))
		n+=1
	if need: Bag.new().setup(p,need,ids,page)
	else: p._paragraph("无雨或遇酸雨时自动暂停。",54,349,751,155,T.px(21),T.SOFT)
	var error:String=f.check(p.s,need,ids)
	var notice:=error
	if error.begins_with("缺少"):
		var missing:Dictionary=f.outstanding(p.s,need,f.available(p.s,need,true))
		notice="可用材料还缺　"+C.list_text(p.s.inv,missing) if missing else "待选　"+C.list_text(p.s.inv,f.outstanding(p.s,need,ids))
	elif error=="":
		for uid in ids:
			var item:Dictionary=p.s.inv.items[uid]
			if item.get("order","")!="":
				notice="将消耗订单预留品，请在交货前补齐"
				break
			if item.get("personal",false): notice="将消耗个人保留的材料"
	if notice!="": p._paragraph(notice,52,589,801,72,T.px(18),T.RUST if error=="" else T.SOFT)
	_button(p,"确认升级" if upgrade else "启动生产","commit:"+id,538,672,312,true).disabled=error!=""

static func _accept(_pos:Vector2,data,p,kind:String,ids:Array,limit:int,count:int) -> bool:
	if count>=limit or not data is Dictionary or data.get("kind")!=kind or data.get("uid") in ids: return false
	var item:Dictionary=p.s.inv.items.get(data.get("uid"),{})
	return item.get("kind")==kind and p.s.facilities.material_error(item)==""

static func _drop(_pos:Vector2,data,p) -> void:
	p.command.emit("facility/slot:"+str(data.uid))

static func view(p,value:String) -> void:
	var tab:=value.get_slice(":",0)
	var id:=value.get_slice(":",1)
	if tab in TABS or tab=="unlocked": _page(p,tab,int(id))
	elif tab=="plan": _plan(p,id)
	elif tab=="roof": _roof(p)
	elif tab=="fit":
		var f=p.s.facilities
		var stored:bool=f.units.has(id)
		var label:String=f.units[id].name if stored else C.PLANS[id][0]
		var cost:String="收纳的原机，免费重摆" if stored else C.list_text(p.s.inv,C.PLANS[id][3])
		p._choice("安装"+label,"屋顶引水台　·　"+cost,"确认安装","facility/mount:"+id)
	elif tab in ["use","manage"]: _unit(p,id,tab)
	elif tab=="fill": _draft(p,id,value.get_slice(":",2),_selected(value),int(value.get_slice(":",4)))
	elif tab=="remove":
		p._choice("拆除"+p.s.facilities.units[id].name,"拆除后等级丢失，蓝图保留。回收　"+C.list_text(p.s.inv,p.s.facilities.salvage(id)),"确认拆除","facility/destroy:"+id)
	elif tab=="quote":
		var row:Array=C.EXTRA[id]
		var where:String=C.FLOORS[row[4]]+"安装区"
		if id=="roof": where="二楼外梯、屋顶集雨槽和引水台"
		elif id=="yard": where="后院安装区"
		var service:String={"ground":"每日多送一次样","roof":"可等次日潮","base":"回程货品质 +12","yard":"前两港同日签收"}.get(id,"")
		if service!="": where+="　·　"+service
		p._choice(row[0],"开放"+where+"　·　需要店铺 Lv.%d"%row[1],"支付 %d G"%row[2],"facility/expand:"+id)
	else: _page(p,"shop",0)

static func _selected(arg:String) -> Array:
	return Array(arg.get_slice(":",3).split(",",false))

static func back(g) -> void:
	var arg:String=g.panel.arg
	var id:=arg.get_slice(":",1)
	match arg.get_slice(":",0):
		"plan": g.show_page("facilities","shop:"+str(floori(C.PLANS.keys().find(id)/float(ROWS))))
		"quote": g.show_page("facilities","expand:"+str(floori(C.EXTRA.keys().find(id)/float(ROWS))))
		"remove": g.show_page("facilities","manage:"+id)
		"fit": g.show_page("facilities","roof")
		"roof":
			g.panel.clear()
			g.halls.refresh()
		"fill": g.show_page("facilities",("manage:" if arg.get_slice(":",2)=="upgrade" else "use:")+id)
		"use","manage":
			g.panel.clear()
			g._sync()
			if g.halls.visible: g.halls.refresh()
		_: g.show_page("mobile" if g.s.flow.modern else "phone")

static func act(g,param:String) -> void:
	var op:=param.get_slice(":",0)
	var id:=param.get_slice(":",1)
	var s=g.s
	var f=s.facilities
	var arg:String=g.panel.arg
	var target:=arg
	var error:=""
	match op:
		"go": target=param.trim_prefix("go:")
		"plan","quote","remove","manage","use","fit": target=param
		"mount":
			if arg!="fit:"+id or f.roof_station!=2: return
			var parts:Array=[] if f.units.has(id) else f.available(s,C.PLANS[id][3])
			error=f.place(s,id,parts,C.PAD_X,4,1,false)
			target=""
		"fill":
			target=param
			var held:Dictionary=s.inv.items.get(s.inv.held,{})
			var recipe:=param.get_slice(":",2)
			if held and recipe!="upgrade" and C.LINES[recipe][0].has(held.kind) and f.material_error(held,false)=="":
				target+=":"+held.id+":0"
		"buy","expand":
			error=f.buy(s,id,op=="expand")
			if op=="expand": target="expand:"+str(floori(C.EXTRA.keys().find(id)/float(ROWS)))
		"track": f.tracked="" if f.tracked==id else id
		"place":
			var materials:=[]
			if f.units.has(id):
				if f.units[id].level>=0: error=f.manage_error(s,id)
			elif f.known.has(id):
				var need:Dictionary=C.PLANS[id][3]
				materials=f.available(s,need)
				error=f.check(s,need,materials,false)
			else: return
			if error=="":
				if s.away() or s.day.shop=="open": g.toast("请在营业前后回店布置")
				else: g.layout.begin_facility(id,materials,arg)
				return
		"locate":
			g.panel.clear()
			g._sync()
			g.world.request("roof_access" if f.units[id].level==4 else id)
			return
		"name": error=f.rename_unit(s,id,g.panel.card.get_node("UnitName").text)
		"stow","destroy":
			error=f.stow(s,id) if op=="stow" else f.dismantle(s,id,arg=="remove:"+id)
			target=""
		"slot","undo","pouch","commit":
			if not arg.begins_with("fill:"): return
			var ids:=_selected(arg)
			var key:=arg.get_slice(":",1)
			if not f.near(s,key): g.toast("请靠近设施"); return
			var u:Dictionary=f.units[key]
			var line:=arg.get_slice(":",2)
			var page:=int(arg.get_slice(":",4))
			var req:Dictionary=C.upgrade_cost(u.plan,u.tier) if line=="upgrade" else C.recipe(line,u.tier).need
			if op=="slot":
				if id in ids: ids.erase(id)
				else:
					var picked:Dictionary=s.inv.items.get(id,{})
					error=f.material_error(picked)
					if error=="":
						if f.outstanding(s,req,ids).has(picked.kind): ids.append(id)
						else: error="材料槽已满或类型不符"
			elif op=="undo":
				for i in range(ids.size()-1,-1,-1):
					var uid:String=ids[i]
					if s.inv.items.get(uid,{}).get("kind")==id:
						ids.erase(uid)
						break
			elif op=="pouch": page=int(id)
			target="fill:%s:%s:%s:%d"%[key,line,",".join(ids),page]
			if op=="commit" and key==id:
				error=f.upgrade(s,id,ids) if line=="upgrade" else f.start(s,id,line,ids)
				target="use:"+id
		"claim": error=f.claim(s,id)
		_: return
	if error!="":
		g.toast(error)
		return
	if op in ["buy","expand","track","name","stow","destroy","claim","commit","mount"]:
		g.notice.hide()
		s.changed()
		g._sync()
		if g.halls.visible: g.halls.refresh()
		g.checkpoint()
	if target=="": g.panel.clear()
	else: g.show_page("facilities",target)
	if op=="commit" and arg.get_slice(":",2)!="upgrade" and g.halls.hall=="roof":
		g.work_action.open_roof_valve(g,id)
