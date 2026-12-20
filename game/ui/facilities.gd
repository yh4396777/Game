extends RefCounted
const C = preload("res://shop/facility_catalog.gd")
const T = preload("res://ui/theme.gd")
const Model = preload("res://world/facilities.gd")
const Bag = preload("res://ui/facility_bag.gd")
const Fluid = preload("res://shop/facility_fluid.gd")
const Supply = preload("res://shop/supplies.gd")
const TABS := {"shop":"永久蓝图","furniture":"家具成品","pending":"待摆放","owned":"已安装","stored":"已收纳","expand":"扩建"}
const ROWS := 5

class RangeCheck extends Node:
	var panel
	var id: String
	var local_only:bool
	func _process(_delta:float) -> void:
		if panel.page!="facilities" or not panel.visible: return
		var s=panel.s
		var f=s.facilities
		if f.fixed_near(s,id) or f.near(s,id) or not local_only and f.remote(s,id): return
		panel.set_meta("water_dose",{})
		panel.set_meta("test_selection",{})
		panel.clear()


static func _button(p,text:String,intent:String,x:int,y:int,width:int,main:=false) -> Button:
	var b:Button=p._btn(text,"facility/"+intent,x,y,width,main,56,T.px(20))
	if main and intent.get_slice(":",0) in ["fill","samples","claim","use","place"]:
		b.set_meta("entry",true)
	return b

static func _model(p,key:String,level:int,x:int,y:int,scale_px:=1.,id:="") -> void:
	var n:=Node2D.new()
	p.card.add_child(n)
	n.position=Vector2(x,y)
	n.scale=Vector2.ONE*scale_px
	var u:={"plan":key,"tier":level,"dir":1,"mirror":false,"batch":{}}
	if id!="" and p.s.facilities.units.has(id):
		u.batch=p.s.facilities.display_unit(p.s,id).batch
	var rect:=Rect2(0,0,68,87)
	if C.decor(key):
		var shape:=preload("res://shop/facilities.gd").box(0,1,1,key)
		var dims:=shape.size*minf(68./shape.size.x,87./shape.size.y)
		rect=Rect2((rect.size-dims)*.5,dims)
	n.draw.connect(func(): Model.paint(n,u,rect,Color.WHITE))

static func _page(p,tab:String,ix:int) -> void:
	var s=p.s
	var f=s.facilities
	p._card("设备与扩建",954,762)
	p._label("%d G"%s.day.cash,628,26,210,47,T.px(22),T.GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var tabs:=[]
	for key in TABS:
		if tab!=key:
			if key in ["furniture","expand"] and s.shop_level()<2: continue
			if key=="owned" and not f.units.values().any(func(u):return u.level>=0): continue
			if key=="stored" and not f.units.values().any(func(u):return u.level<0 and not u.has("eta")): continue
			if key=="pending" and not f.units.values().any(func(u):return u.has("eta")): continue
		tabs.append(key)
	var tab_width:=floori(876./tabs.size())
	for i in tabs.size():
		var key:String=tabs[i]
		var label:String=TABS[key]
		if key=="shop" and tab=="unlocked": label="已解锁"
		_button(p,label,"go:"+key,39+i*tab_width,99,tab_width-6,tab==key or key=="shop" and tab=="unlocked")
	p._line(168)
	var entries:=[]
	match tab:
		"shop": entries=C.PLANS.keys()
		"unlocked": entries=f.known.keys()
		"expand": entries=C.EXTRA.keys()
		"furniture": entries=C.PRODUCTS.keys()
		_:
			for id in f.units:
				var u:Dictionary=f.units[id]
				if u.has("eta"):
					if tab=="pending": entries.append(id)
				elif (u.level<0)==(tab=="stored"): entries.append(id)
	entries.erase("tailor")
	if s.flow.modern:
		if tab=="shop": entries=entries.filter(func(k): return C.PLANS[k][1]<=s.shop_level() or f.known.has(k))
		if tab=="expand": entries=entries.filter(func(k):return C.EXTRA[k][1]<=s.shop_level() and (C.EXTRA[k][3]=="" or f.expansions.has(C.EXTRA[k][3])))
	p.set_meta("facility_listing",tab+":"+str(ix))
	var count:=maxi(1,ceili(entries.size()/float(ROWS)))
	ix=clampi(ix,0,count-1)
	if not entries: p._label("还没有设备",60,210,690,72,T.px(23),T.SOFT)
	for n in mini(ROWS,entries.size()-ix*ROWS):
		var key:String=entries[n+ix*ROWS]
		var y:=187+95*n
		if tab=="furniture":
			var item:Array=C.PRODUCTS[key]
			_model(p,key,1,63,y+8,.73)
			p._label(item[0],142,y,515,42,T.px(21))
			p._label("%d G"%item[1],142,y+43,530,38,T.px(17),T.SOFT)
			_button(p,"查看报价","product:"+key,689,y+12,221)
			continue
		if tab in ["owned","stored","pending"]:
			var u:Dictionary=f.units[key]
			_model(p,u.plan,u.tier,63,y+8,.73,key)
			p._label(u.name if C.decor(u.plan) else "%s · Lv.%d"%[u.name,u.tier],142,y,530,42,T.px(20))
			if tab=="pending":
				var ready:bool=u.eta<=s.day.day
				p._label("已到货" if ready else "第 %d 日送达"%u.eta,142,y+43,530,38,T.px(17),T.MINT if ready else T.SOFT)
				if ready: _button(p,"开始摆放","place:"+key,689,y+12,221,true)
				continue
			var detail:String=C.room_name(u.level,u.x)+"　"+f.state(key,p.s) if u.level>=0 else ""
			if not u.name.begins_with(C.title(u.plan)) and not u.has("purchase"):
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
		if is_plan and f.source(s,key)!="": detail=f.source(s,key)+"　·　可领取"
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
	var description:String={"cabinet":"24 → 32 格　售货区内可自动补货。","locker":"48 → 60 格　金属柜可整体搬移。","chiller":"16 → 24 格　售货区内可补货。每夜用电 1 点。","cold_case":"16 → 24 格　手动陈列冷藏食品。每夜用电 1 点。","test_station":"逐瓶检测水质，每份新增读数消耗 1 点储能。"}.get(key,"每批　"+" / ".join(result))
	p._paragraph("最高 Lv.3　"+description,255,115,560,122,T.px(20),T.PAPER)
	p._paragraph("建造材料　"+C.list_text(p.s.inv,row[3]),255,241,555,141,T.px(19),T.SOFT)
	p._line(390)
	if owned:
		var caption:="还缺　"+C.list_text(p.s.inv,missing) if missing else "背包材料齐全"
		p._paragraph(caption,49,418,759,104,T.px(19),T.RUST if missing else T.MINT)
		_button(p,"取消追踪" if f.tracked==key else "追踪材料","track:"+key,50,546,224)
		_button(p,"开始摆放","place:"+key,548,546,263,true).disabled=not missing.is_empty()
	elif f.source(p.s,key)!="":
		p._paragraph(f.source(p.s,key)+"　·　可领取永久图纸",51,426,759,98,T.px(20),T.MINT)
		_button(p,"领取图纸","redeem:"+key,457,546,353,true)
	else:
		var caption:="店铺 Lv.%d　·　蓝图永久保留，每次安装另耗材料"%row[1]
		p._paragraph(caption,51,426,759,98,T.px(20),T.SOFT)
		_button(p,"购买蓝图　%d G"%row[2],"buy:"+key,457,546,353,true).disabled=p.s.shop_level()<row[1]

static func _unit(p,id:String,action:String) -> void:
	var f=p.s.facilities
	if not f.near(p.s,id) and (action!="use" or not f.remote(p.s,id)):
		p._card("请靠近设施",652,220)
		return
	var u:Dictionary=f.units[id]
	if C.decor(u.plan):
		p._card(u.name,766,456)
		_model(p,u.plan,1,88,144,2.)
		p._label(C.room_name(u.level,u.x),313,120,340,50,T.px(22))
		if action=="manage" and f.manage_error(p.s,id)=="":
			_button(p,"移动","place:"+id,314,206,177,true)
			_button(p,"收纳","stow:"+id,507,206,177)
			_button(p,"拆除…","remove:"+id,314,330,177)
		else:
			p._label(f.manage_error(p.s,id) if action=="manage" else "已摆放",314,207,400,62,T.px(19),T.SOFT)
		return
	var entry:Array=C.PLANS[u.plan]
	p._card(u.name,866,686)
	_model(p,u.plan,u.tier,91,139,1.53,id)
	var type_label:String="" if u.name.begins_with(entry[0]) else entry[0]+"　"
	p._label(type_label+"Lv.%d　·　%s"%[u.tier,C.room_name(u.level,u.x)],261,130,544,52,T.px(21))
	var used:=0
	var status:String=f.state(id,p.s)
	if u.plan in C.STORAGE:
		used=p.s.inv.occupied(id).size()
		status="%d / %d 格"%[used,p.s.inv.capacity(id)]
		if id in p.s.inv.sale_locations(): status+="　可售"
		if u.plan in C.COLD:
			status+="　"+("今晚断电" if f.chillers().find(id)>=p.s.power.energy else "每晚用电 1 点")
	p._label(status,261,189,550,49,T.px(20),T.MINT)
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
			if used==0:
				_button(p,"收纳","stow:"+id,541,432,231)
				_button(p,"拆除…","remove:"+id,51,583,205)
		if u.plan in C.COLD:
			_button(p,"优先供电","priority:"+id,49,508,224)
			_button(p,"能源券  +5","charge:"+id,290,508,224)
			p._label("储能 %d 点"%p.s.power.energy,545,508,239,56,T.px(19),T.SOFT)
		_button(p,"打开储物柜" if u.plan in C.STORAGE else "操作设备","use:"+id,520,583,278,true)
	elif u.plan in C.STORAGE:
		_button(p,"打开储物柜","use:"+id,520,583,278,true)
	elif u.plan in ["test_station","power"] and not u.batch:
		p._label("店内储能　%d 点"%p.s.power.energy,55,325,396,56,T.px(22))
		_button(p,"兑换能源券  +5","charge:"+id,461,325,337)
		if u.plan=="test_station":
			_button(p,"选择待检水样","samples:"+id,56,416,742,true)
		else:
			_button(p,"制作能源券","fill:"+id+":power",56,416,742,true)
	elif u.batch:
		var spec:Dictionary=f.output(id)
		var result:=C.list_text(p.s.inv,spec.out)
		if u.batch.line=="catch":
			result="储槽　%d / %d mL"%[u.batch.get("ml",0),C.recipe("catch",u.tier).out.rainwater*1000]
			if not u.batch.left:
				var sample:Dictionary=u.batch.duplicate()
				sample.liquid="water"
				result+="　·　"+Goods.proof(sample)
				if u.batch.proof<3:
					_button(p,"检测　1 点","test_rain:%s:%d:%d"%[id,u.batch.last,u.batch.ml],56,435,224).disabled=p.s.power.energy<1
					p._label("储能 %d 点"%p.s.power.energy,310,435,190,56,T.px(20),T.SOFT)
					_button(p,"能源券  +5","charge:"+id,530,435,264)
		elif u.batch.line in C.WATER_LINES: result+="　·　未检测"
		else: result+="　·　品质 %d"%spec.quality
		p._paragraph(result,56,347,756,78,T.px(22),T.PAPER)
		if u.batch.left:
			var plan:Dictionary=f.forecast(p.s,id)
			var eta:="等待降雨" if not plan.day else "预计第 %d 天完成"%plan.day
			if spec.weather and plan.day: eta+="　·　%d mL"%int(plan.spec.out.rainwater*500)
			elif plan.spec.quality>spec.quality: eta+="　·　日照后品质 %d"%plan.spec.quality
			else: eta+="　·　还需 %d 天"%u.batch.left
			p._paragraph(eta,56,438,755,83,T.px(20),T.SOFT)
		if not u.batch.left: _button(p,"整批领取","claim:"+id,530,582,264,true)
	else:
		var lines:=C.lines_for(u.plan,u.tier)
		for i in lines.size():
			var line:String=lines[i]
			var spec:=C.recipe(line,u.tier)
			var label:String=C.list_text(p.s.inv,spec.out)+("　·　%d 天"%spec.days if spec.days else "　·　即时")
			_button(p,label,"fill:"+id+":"+line,49,331+73*i,765,i==0)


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
		var y:=184+i*115
		_model(p,plan,1 if stored=="" else f.units[stored].tier,59,y+17,.91)
		var name:String=C.PLANS[plan][0] if stored=="" else f.units[stored].name
		p._label(name,170,y,656,57,T.px(22))
		if stored!="": _button(p,"从收纳取出","fit:"+stored,537,y,288,true)
		elif f.known.has(plan): _button(p,"核对材料","fit:"+plan,537,y,288,true)
		else: p._label("手机商城购买蓝图",170,y+53,632,52,T.px(18),T.SOFT)

static func _fixed(p,id:String) -> void:
	var f=p.s.facilities
	if not f.fixed_near(p.s,id):
		p._card("请靠近设施",622,223)
		return
	var level:int=f.fixed_levels[id]
	p._card(C.FIXED[id],736,440)
	p._label("Lv.%d"%level,52,121,271,52,T.px(23),T.GOLD)
	var details:="陈列空间　%d 格"%p.s.inv.capacity("shelf")
	if id=="till":
		details="查看售货库存"
		if level>=2: details="可售物品　%d 件"%_sale_count(p.s)
		if level>=3: details+="　·　今日已接待 %d 位"%p.s.trade.served
	p._paragraph(details,52,184,621,97,T.px(20))
	if level<C.MAX_TIER:
		var b:=_button(p,"升级","fill:"+id+":upgrade",429,320,244,true)
		b.disabled=p.s.day.shop=="open"
		if b.disabled: p._label("请在歇业后升级",47,320,352,56,T.px(20),T.SOFT)

static func _sale_count(s) -> int:
	var count:=0
	for item in s.inv.owned():
		if s.inv.sellable(item): count+=1
	return count

static func _draft(p,id:String,line:String,ids:Array,page:int) -> void:
	var f=p.s.facilities
	var fixed:=C.FIXED.has(id)
	if not f.fixed_near(p.s,id) and not f.near(p.s,id) and (line=="upgrade" or not f.remote(p.s,id)):
		p._card("请靠近设施",620,224)
		return
	var upgrade:=line=="upgrade"
	var u:Dictionary={"plan":id,"tier":f.fixed_levels[id],"name":C.FIXED[id],"batch":{}} if fixed else f.units[id]
	if fixed and (not upgrade or u.tier>=3):
		_fixed(p,id)
		return
	if u.batch or C.decor(u.plan) or (not upgrade and not C.can_produce(u.plan,line,u.tier)) or (upgrade and u.tier>=3):
		_unit(p,id,"use")
		return
	var key:String=(C.PLANS[u.plan][4][0] if not fixed and C.PLANS[u.plan][4] else "power") if upgrade else line
	var spec:=C.recipe(key,u.tier)
	var need:Dictionary=C.upgrade_cost(u.plan,u.tier) if upgrade else spec.need
	p._card(("升级　" if upgrade else "")+u.name,897,753)
	if not fixed: _model(p,u.plan,u.tier,76,123,1.03)
	var liquid:=line in C.WATER_LINES
	if fixed:
		p._label("Lv.%d　→　Lv.%d"%[u.tier,u.tier+1],62,108,442,52,T.px(22),T.GOLD)
		var effect:="陈列空间 +6 格"
		if id=="till": effect="显示可售库存件数" if u.tier==1 else "显示今日接待人数"
		p._paragraph(effect,62,178,740,62,T.px(20))
	elif upgrade:
		_model(p,u.plan,u.tier+1,215,122,1.03)
		var old:=C.list_text(p.s.inv,spec.out)
		var improved:=C.recipe(key,u.tier+1)
		var fresh:=C.list_text(p.s.inv,improved.out)
		p._label("Lv.%d　→　Lv.%d"%[u.tier,u.tier+1],335,106,511,56,T.px(23),T.GOLD)
		var detail:="%s → %s　品质 %d → %d"%[old,fresh,spec.quality,improved.quality]
		if u.plan in C.STORAGE:
			var current:Vector2i=p.s.inv.cabinet_size(u.plan,u.tier)
			var expanded:Vector2i=p.s.inv.cabinet_size(u.plan,u.tier+1)
			detail="%d 格　→　%d 格"%[current.x*current.y,expanded.x*expanded.y]
			if u.plan in C.COLD: detail+=("　减缓老化，支持常温食品和饮料。" if u.tier==1 else "　可存放种苗。")
		elif u.plan in ["rain","purifier","distiller","strain"]:
			detail="每批 %d → %d mL"%[spec.out.values()[0]*500,improved.out.values()[0]*500]
			if u.tier==2: detail="升级设备外壳与状态显示"
		elif u.plan=="test_station": detail="每批 %d → %d 瓶"%[u.tier*4,(u.tier+1)*4]
		elif spec.days!=improved.days: detail+="　周期 %d → %d 天"%[spec.days,improved.days]
		for line_id in C.lines_for(u.plan,u.tier+1):
			if not C.can_produce(u.plan,line_id,u.tier):
				var output:String=C.recipe(line_id,u.tier+1).out.keys()[0]
				detail="解锁%s　·　品质 %d → %d"%[p.s.inv.info(output).name,spec.quality,improved.quality]
		p._paragraph(detail,335,166,505,104,T.px(18),T.PAPER)
	else:
		var plan:Dictionary=f.forecast(p.s,id,line)
		p._paragraph("Lv.%d　·　%s"%[u.tier,C.list_text(p.s.inv,plan.spec.out)],199,109,643,88,T.px(21),T.PAPER)
		var eta:="等待降雨" if not plan.day else "预计第 %d 天完成"%plan.day
		if spec.days and not spec.weather: eta="%d 天　·　"%spec.days+eta
		if spec.days==0: eta="即时完成"
		elif plan.pause=="酸雨暂停": eta+="　·　今日酸雨暂停"
		elif plan.spec.quality>spec.quality: eta+="　·　日照后品质 %d"%plan.spec.quality
		if liquid: eta+="　·　回用 %d 只原瓶"%int(spec.out.values()[0])
		p._label(eta,199,204,661,53,T.px(20),T.SOFT)
	p._line(272)
	if liquid:
		_water(p,id,line,ids,page,spec)
		return
	var n:=0
	for kind in need:
		var present:=[]
		for uid in ids:
			if f.ingredient(p.s.inv.items.get(uid,{}).get("kind",""),need)==kind: present.append(uid)
		var label:="%s　%d / %d"%[p.s.inv.info(kind).name,present.size(),need[kind]]
		if kind=="water": label+="　可用 500 mL 蒸馏水"
		if present: label+="　撤回一份"
		var slot:=_button(p,label,"undo:"+kind,64,297+n*71,746,present.size()==need[kind])
		_material_slot(p,slot,_accept.bind(p,kind,ids,need[kind],present.size()))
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
			if item.get("order","")!="" or item.get("order_tags",[]):
				notice="将消耗订单预留品，请在交货前补齐"
				break
			if item.get("personal",false): notice="将消耗个人保留的材料"
	if notice!="": p._paragraph(notice,52,589,801,72,T.px(18),T.RUST if error=="" else T.SOFT)
	_button(p,"确认升级" if upgrade else "启动生产","commit:"+id,538,672,312,true).disabled=error!=""

static func _water(p,id:String,line:String,ids:Array,page:int,spec:Dictionary) -> void:
	var amounts:Dictionary=p.get_meta("water_dose",{})
	var tier:int=p.s.facilities.units[id].tier
	var receipt:=Fluid.quote(p.s.inv,line,tier,ids,amounts)
	var slots:String=spec.need.keys()[0]
	var count:int=receipt.required/500
	var label:="%s　%d / %d mL"%[p.s.inv.info(slots).name,receipt.total,receipt.required]
	var source:=_button(p,label,"undo:"+slots,64,297,746,receipt.total==receipt.required)
	_material_slot(p,source,_accept_water.bind(p,line,ids,false))
	var bottles:="回用或另备空瓶　%d / %d"%[receipt.vessels.size(),count]
	var empty:=_button(p,bottles,"undo:empty_bottle",64,368,746,receipt.vessels.size()==count)
	_material_slot(p,empty,_accept_water.bind(p,line,ids,true))
	if spec.need.has("energy"):
		var coupon:=_button(p,"能源券　%d / 1"%receipt.energy.size(),"undo:energy",64,439,746,receipt.energy.size()==1)
		_material_slot(p,coupon,_accept.bind(p,"energy",ids,1,receipt.energy.size()))
	Bag.new().setup(p,spec.need,ids,page,line)
	var notice:String=receipt.error
	if notice=="":
		notice="开工后移入 %d 只配套容器，未用完的源瓶留在背包。"%count
		for uid in ids:
			var item:Dictionary=p.s.inv.items[uid]
			if item.get("marked",false) or item.get("personal",false) or item.get("order","")!="" or item.get("order_tags",[]):
				notice="选入了标记物品，确认后才会消耗。"
				break
	p._paragraph(notice,52,548,801,92,T.px(18),T.SOFT)
	_button(p,"启动生产","commit:"+id,538,672,312,true).disabled=receipt.error!=""

static func _material_slot(p,slot:Button,accepts:Callable) -> void:
	slot.set_meta("accept_material",accepts)
	slot.set_drag_forwarding(Callable(),accepts,_drop.bind(p))

static func _accept_water(_pos:Vector2,data,p,line:String,ids:Array,empty:bool) -> bool:
	if not data is Dictionary or data.get("uid") in ids: return false
	var item:Dictionary=p.s.inv.items.get(data.get("uid"),{})
	return Fluid.accepts(line,item) and empty==(item.kind in Fluid.EMPTY)

static func _accept(_pos:Vector2,data,p,kind:String,ids:Array,limit:int,count:int) -> bool:
	if count>=limit or not data is Dictionary or data.get("uid") in ids: return false
	var item:Dictionary=p.s.inv.items.get(data.get("uid"),{})
	return p.s.facilities.ingredient(item.get("kind",""),{kind:true})==kind and p.s.facilities.material_error(item)==""

static func _drop(_pos:Vector2,data,p) -> void:
	p.command.emit("facility/slot:"+str(data.uid))

const Goods=preload("res://pack/consumables.gd")

class SampleBox extends Control:
	var host
	var unit:=""
	var rows:={}
	var start:=Vector2.INF
	var point:=Vector2.ZERO
	var active:=false

	func _range() -> Rect2:
		return Rect2(start,point-start).abs().grow(1.).intersection(Rect2(Vector2.ZERO,size))

	func _input(event:InputEvent) -> void:
		if not is_visible_in_tree(): return
		if start==Vector2.INF:
			if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT: return
			if host.pins and host.pins.owns(event.position): return
			var local:Vector2=event.position-global_position
			if not Rect2(Vector2.ZERO,size).has_point(local): return
			start=local
			point=start
			active=false
			get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		if event is InputEventMouseMotion:
			point=event.position-global_position
			active=active or point.distance_to(start)>5.
			queue_redraw()
		elif event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			point=event.position-global_position
			var box:=_range()
			var drag:=active or point.distance_to(start)>5.
			start=Vector2.INF
			queue_redraw()
			var ids:=PackedStringArray()
			for uid in rows:
				var row:Rect2=rows[uid]
				if drag and box.intersects(row) or not drag and row.has_point(point): ids.append(uid)
			if ids: host.command.emit("facility/"+("sample_box:" if drag else "sample:")+unit+":"+",".join(ids))
		elif event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE or event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
			start=Vector2.INF
			queue_redraw()

	func _notification(what:int) -> void:
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
			start=Vector2.INF
			queue_redraw()

	func _draw() -> void:
		if start==Vector2.INF or not active: return
		var box:=_range()
		draw_rect(box,Color(T.GOLD,.12))
		draw_rect(box,T.GOLD,false,1.5)

static func _sample_cards(s) -> Array:
	var owned:Array=s.inv.owned()
	var samples:Array=owned.filter(func(i):return i.get("liquid")=="water" and i.ml>0)
	samples.append_array(owned.filter(func(i):return i.get("ml",-1)==0 and i.get("capacity",0)>0))
	return samples

static func _samples(p,id:String,page:int) -> void:
	var s=p.s
	var f=s.facilities
	if not f.near(s,id) and not f.remote(s,id):
		p._card("请靠近检测台",680,220)
		return
	var cards:=_sample_cards(s)
	var chosen:Dictionary=p.get_meta("test_selection",{})
	var cost:int=chosen.values().filter(func(i):return i.proof<3).size()
	var left:int=s.power.energy-cost
	var pages:=maxi(1,ceili(cards.size()/6.0))
	page=clampi(page,0,pages-1)
	p._card("水质检测　·　"+f.units[id].name,920,798)
	var after:="还差 %d 点"%(-left) if left<0 else "检测后剩 %d 点"%left
	p._label("待测 %d / %d 瓶　需要 %d 点　现有 %d 点　%s"%[chosen.size(),f.units[id].tier*4,cost,s.power.energy,after],46,98,830,54,T.px(20))
	var box:=SampleBox.new()
	box.host=p
	box.unit=id
	box.position=Vector2(34,152)
	box.size=Vector2(846,399)
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for n in mini(6,cards.size()-page*6):
		var it:Dictionary=cards[page*6+n]
		var result:="空瓶 · 不计费" if it.ml==0 else "%d mL　%s"%[it.ml,Goods.proof(it)]
		if it.get("proof",0)==3: result+=" · 免检"
		var label:="%02d　%s　%s"%[page*6+n+1,s.inv.bin_name(it.loc) if s.inv.is_bin(it.loc) else {"bag":"背包","shelf":"主陈列柜","store":"仓库"}.get(it.loc,""),result]
		var row:=_button(p,("✓  " if chosen.has(it.id) else "　 ")+label,"sample:"+id+":"+it.id,46,161+n*65,822,chosen.has(it.id))
		row.disabled=it.ml==0 or it.get("proof",0)==3
		row.tooltip_text="%s　第 %d 行 %d 列"%[s.inv.info(it.kind).name,it.y+1,it.x+1]
		box.rows[it.id]=Rect2(row.position-box.position,row.size)
	p.card.add_child(box)
	if not cards: p._label("没有可检测的水。",46,192,805,64,T.px(22),T.SOFT)
	if page>0: _button(p,"上一页","samples:"+id+":"+str(page-1),46,559,162)
	if page<pages-1: _button(p,"下一页","samples:"+id+":"+str(page+1),226,559,162)
	if left<f.chillers().size():
		p._label("能源不足，整批未检测。" if left<0 else "检测后有冷柜会断电。",46,621,815,52,T.px(21),T.RUST)
	_button(p,"取消","use:"+id,46,697,190)
	_button(p,"全选本页","sample_page:"+id,260,697,232)
	_button(p,"确认检测","verify:"+id,582,697,287,true).disabled=left<0 or cost==0

static func view(p,value:String) -> void:
	var tab:=value.get_slice(":",0)
	var id:=value.get_slice(":",1)
	if tab in ["fixed","manage","use","samples","fill","remove"]:
		var guard:=RangeCheck.new()
		guard.panel=p
		guard.id=id
		guard.local_only=tab in ["fixed","manage","remove"] or tab=="fill" and value.get_slice(":",2)=="upgrade"
		p.add_child(guard)
	if tab in TABS or tab=="unlocked": _page(p,tab,int(id))
	elif tab=="fixed": _fixed(p,id)
	elif tab=="samples": _samples(p,id,int(value.get_slice(":",2)))
	elif tab=="plan": _plan(p,id)
	elif tab=="roof": _roof(p)
	elif tab=="fit":
		var f=p.s.facilities
		var stored:bool=f.units.has(id)
		var label:String=f.units[id].name if stored else C.PLANS[id][0]
		var cost:String="收纳的原机，免费重摆" if stored else C.list_text(p.s.inv,C.PLANS[id][3])
		p._choice("安装"+label,"屋顶引水台　·　"+cost,"确认安装","facility/mount:"+id)
	elif tab in ["use","manage"]: _unit(p,id,tab)
	elif tab=="fill":
		var ids:=_selected(value)
		_draft(p,id,value.get_slice(":",2),ids,int(value.get_slice(":",4)))
		var entry:=_draft_entry(p,ids)
		if entry: entry.set_meta("entry",true)
	elif tab=="remove":
		var refund:Dictionary=p.s.facilities.salvage(id)
		var notice:="拆除后不退货款。"
		if not p.s.facilities.units[id].has("purchase"): notice="拆除后等级丢失，蓝图保留。"
		if refund: notice+="回收　"+C.list_text(p.s.inv,refund)
		p._choice("拆除"+p.s.facilities.units[id].name,notice,"确认拆除","facility/destroy:"+id)
	elif tab=="product":
		var item:Array=C.PRODUCTS[id]
		var detail:="货款 %d G　运费 %d G\n第 %d 日送达，届时可直接摆放。"%[item[1],Supply.FREIGHT,Supply.arrival(p.s,[id])]
		p._choice(item[0],detail,"支付 %d G"%(item[1]+Supply.FREIGHT),"facility/order:"+id+":"+str(p.s.facilities.serial))
	elif tab=="quote":
		var row:Array=C.EXTRA[id]
		var where:String=C.FLOORS[row[4]]+"安装区"
		if id=="roof": where="二楼外梯、屋顶集雨槽和引水台"
		elif id=="yard": where="后院安装区"
		p._choice(row[0],"开放"+where+"　·　需要店铺 Lv.%d"%row[1],"支付 %d G"%row[2],"facility/expand:"+id)
	else: _page(p,"shop",0)

static func _selected(arg:String) -> Array:
	return Array(arg.get_slice(":",3).split(",",false))

static func _draft_entry(p,ids:Array) -> Button:
	var fallback:Button
	for b in p._choices:
		if b.disabled: continue
		var intent:String=b.get_meta("intent","")
		if intent.begins_with("facility/commit:"): return b
		if intent.begins_with("facility/slot:") and intent.get_slice(":",1) not in ids:
			if not fallback or fallback.get_meta("intent","").begins_with("facility/undo:"): fallback=b
		elif not fallback and intent.begins_with("facility/undo:"): fallback=b
	return fallback

# A pinned inventory can change while the draft is open. Keep only the
# player's still-valid selections. A replacement always needs a new click.
static func _recover_draft(g,key:String,line:String,need:Dictionary,ids:Array,amounts:Dictionary,page:int) -> void:
	var valid:=[]
	var f=g.s.facilities
	for uid in ids:
		var item:Dictionary=g.s.inv.items.get(uid,{})
		if uid in valid or item.get("id")!=uid: continue
		if Fluid.accepts(line,item):
			if amounts.get(uid,0)>item.get("ml",0): continue
		elif f.material_error(item)!="" or not f.outstanding(g.s,need,valid).has(f.ingredient(item.kind,need)): continue
		valid.append(uid)
	for uid in amounts.keys():
		if uid not in valid: amounts.erase(uid)
	g.panel.set_meta("water_dose",amounts)
	g.show_page("facilities","fill:%s:%s:%s:%d"%[key,line,",".join(valid),page])
	var entry:=_draft_entry(g.panel,valid)
	if entry: entry.grab_focus()

static func back(g) -> void:
	var arg:String=g.panel.arg
	var id:=arg.get_slice(":",1)
	match arg.get_slice(":",0):
		"samples": g.show_page("facilities","use:"+id)
		"plan","product": g.show_page("facilities",g.panel.get_meta("facility_listing","shop:0"))
		"quote": g.show_page("facilities",g.panel.get_meta("facility_listing","expand:0"))
		"remove": g.show_page("facilities","manage:"+id)
		"fit": g.show_page("facilities","roof")
		"roof":
			g.panel.clear()
			g.halls.refresh()
		"fill":
			g.panel.set_meta("water_dose",{})
			g.show_page("facilities",("fixed:" if C.FIXED.has(id) else ("manage:" if arg.get_slice(":",2)=="upgrade" else "use:"))+id)
		"use","manage","fixed":
			g.panel.clear()
			g._sync()
			if g.halls.visible: g.halls.refresh()
		_: g.show_page(g.panel.get_meta("facility_from","mobile") if g.s.flow.modern else "phone")

static func act(g,param:String) -> void:
	var op:=param.get_slice(":",0)
	var id:=param.get_slice(":",1)
	var s=g.s
	var f=s.facilities
	var arg:String=g.panel.arg
	var target:=arg
	var error:=""
	match op:
		"redeem":
			if arg!="plan:"+id: return
			error=f.redeem(s,id)
		"test_rain":
			if arg!="use:"+id: return
			error=f.test_rain(s,id,int(param.get_slice(":",2)),int(param.get_slice(":",3)))
		"charge","priority","sample","sample_page","sample_box","samples","verify":
			if not f.near(s,id) and not f.remote(s,id): return
			if arg.get_slice(":",1)!=id or arg.get_slice(":",0) not in ["use","samples","manage"]: return
			var unit:Dictionary=f.units[id]
			if op=="charge":
				var coupon:Dictionary=s.carried("energy")
				error=f.charge(s,id,coupon.get("id",""))
			elif op=="priority" and unit.plan in C.COLD:
				var index:=1
				for key in f.chillers():
					f.units[key].priority=index
					index+=1
				unit.priority=0
			elif unit.plan=="test_station":
				var selected:Dictionary=g.panel.get_meta("test_selection",{})
				if op=="samples":
					if not arg.begins_with("samples:"): selected={}
					target=param
				elif arg.begins_with("samples:"):
					if op=="verify":
						error=Goods.test_batch(s.inv,selected.values(),s.power)
						if error=="": selected.clear()
						elif error.contains("清单"):
							selected.clear()
							g.panel.set_meta("test_selection",selected)
							g.show_page("facilities",arg)
					else:
						var page:=int(arg.get_slice(":",2))
						var cards:=_sample_cards(s)
						var ids:=param.get_slice(":",2).split(",",false)
						var duplicate:=0
						var excess:=0
						for it in cards.slice(page*6,page*6+6):
							if it.ml==0 or it.get("proof",0)==3: continue
							if op!="sample_page" and it.id not in ids: continue
							if selected.has(it.id) and op=="sample": selected.erase(it.id)
							elif selected.has(it.id): duplicate+=1
							elif selected.size()<unit.tier*4: selected[it.id]=it.duplicate(true)
							else: excess+=1
						var skipped:=PackedStringArray()
						if duplicate: skipped.append("已选 %d 瓶，不重复计费。"%duplicate)
						if excess: skipped.append("每批最多 %d 瓶，另有 %d 瓶未选。"%[unit.tier*4,excess])
						if skipped: g.toast("".join(skipped))
				g.panel.set_meta("test_selection",selected)
		"go": target=param.trim_prefix("go:")
		"use":
			if not f.near(s,id) and not f.remote(s,id): return
			if s.inv.is_bin(id):
				g.show_page("pack",id)
				return
			target=param
		"plan","quote","remove","manage","fit","product": target=param
		"order":
			if arg!="product:"+id: return
			error=f.order_product(s,id,int(param.get_slice(":",2)))
			target="pending"
		"mount":
			if arg!="fit:"+id or f.roof_station!=2: return
			var parts:Array=[] if f.units.has(id) else f.available(s,C.PLANS[id][3])
			error=f.place(s,id,parts,C.PAD_X,4,1,false)
			target=""
		"fill":
			g.panel.set_meta("water_dose",{})
			target=param
			var held:Dictionary=s.inv.items.get(s.inv.held,{})
			var recipe:=param.get_slice(":",2)
			if held and recipe!="upgrade" and not held.get("order_tags",[]) and ((C.LINES[recipe][0].has(f.ingredient(held.kind,C.LINES[recipe][0])) and f.material_error(held,false)=="") or Fluid.accepts(recipe,held) and held.get("ml",0)>0 and not held.get("marked",false) and not held.get("personal",false) and held.get("order","")==""):
				target+=":"+held.id+":0"
		"buy","expand":
			error=f.buy(s,id,op=="expand")
			if op=="expand": target="expand:"+str(floori(C.EXTRA.keys().find(id)/float(ROWS)))
		"track": f.tracked="" if f.tracked==id else id
		"place":
			var materials:=[]
			if f.units.has(id):
				if f.units[id].level>=0: error=f.manage_error(s,id)
				elif f.units[id].get("eta",0)>s.day.day: error="还没送到"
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
		"slot","undo","pouch","commit","dose":
			if not arg.begins_with("fill:"): return
			var ids:=_selected(arg)
			var key:=arg.get_slice(":",1)
			var line:=arg.get_slice(":",2)
			var fixed:=C.FIXED.has(key)
			if not f.fixed_near(s,key) and not f.near(s,key) and (line=="upgrade" or not f.remote(s,key)):
				g.panel.clear()
				g.toast("请靠近设施")
				return
			var u:Dictionary={"plan":key,"tier":f.fixed_levels[key]} if fixed else f.units[key]
			var amounts:Dictionary=g.panel.get_meta("water_dose",{})
			var liquid:=line in C.WATER_LINES
			var page:=int(arg.get_slice(":",4))
			var req:Dictionary=C.upgrade_cost(u.plan,u.tier) if line=="upgrade" else C.recipe(line,u.tier).need
			if op=="dose":
				if not liquid or id not in ids: return
				var bottle:Dictionary=s.inv.items.get(id,{})
				var amount:=int(param.get_slice(":",2))
				if amount<=0 or amount>bottle.get("ml",0): return
				amounts[id]=amount
			elif op=="slot":
				if id in ids:
					ids.erase(id)
					amounts.erase(id)
				elif liquid and Fluid.accepts(line,s.inv.items.get(id,{})): ids.append(id)
				else:
					var picked:Dictionary=s.inv.items.get(id,{})
					error=f.material_error(picked)
					if error=="":
						if f.outstanding(s,req,ids).has(f.ingredient(picked.kind,req)): ids.append(id)
						else: error="材料槽已满或类型不符"
			elif op=="undo":
				for i in range(ids.size()-1,-1,-1):
					var uid:String=ids[i]
					var item:Dictionary=s.inv.items.get(uid,{})
					if f.ingredient(item.get("kind",""),req)==id or liquid and Fluid.accepts(line,item) and ((id=="empty_bottle" and item.kind in Fluid.EMPTY) or (id in ["raw","rainwater"] and item.ml>0)):
						ids.erase(uid)
						amounts.erase(uid)
						break
			elif op=="pouch": page=int(id)
			g.panel.set_meta("water_dose",amounts)
			target="fill:%s:%s:%s:%d"%[key,line,",".join(ids),page]
			if op=="commit" and key==id:
				if fixed: error=f.upgrade_fixed(s,id,ids)
				elif line=="upgrade": error=f.upgrade(s,id,ids)
				else: error=f.start(s,id,line,ids,amounts)
				if error!="": _recover_draft(g,key,line,req,ids,amounts,page)
				target=("fixed:" if fixed else ("manage:" if u.plan in C.STORAGE else "use:"))+id
		"claim": error=f.claim(s,id)
		_: return
	if error!="":
		g.toast(error)
		return
	if op in ["order","charge","redeem","test_rain","priority","verify","buy","expand","track","name","stow","destroy","claim","commit","mount"]:
		g.notice.hide()
		s.changed()
		g._sync()
		if g.halls.visible: g.halls.refresh()
		g.checkpoint()
	if target=="": g.panel.clear()
	else: g.show_page("facilities",target)
	if op=="commit" and arg.get_slice(":",2)!="upgrade" and g.halls.hall=="roof":
		g.work_action.open_roof_valve(g,id)
