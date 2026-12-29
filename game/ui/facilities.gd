extends RefCounted
const L=preload("res://ui/ledger.gd")
const Relative=preload("res://core/relative_time.gd")
const C = preload("res://shop/facility_catalog.gd")
const T = preload("res://ui/theme.gd")
const Model = preload("res://world/facilities.gd")
const Bag = preload("res://ui/facility_bag.gd")
const Fluid = preload("res://shop/facility_fluid.gd")
const Guide = preload("res://shop/facility_guidance.gd")
const Production=preload("res://ui/production.gd")
const Dock=preload("res://ui/dock_bakery.gd")
const Supply = preload("res://shop/supplies.gd")
const Access = preload("res://ui/business_access.gd")
const TABS := {"shop":"设备图纸","furniture":"家具成品","pending":"待摆放","owned":"已安装","stored":"已收纳","expand":"扩建"}
const ROWS := 5

class BackClick extends Node:
	var panel
	func _input(event:InputEvent)->void:
		if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_RIGHT: return
		if panel.page!="facilities" or not panel.visible: return
		if panel.arg.get_slice(":",0) not in ["auto","plan","shop","unlocked"] and panel.arg.get_slice(":",2) not in ["cart","route"]: return
		if panel._motion and panel._motion.captured or panel.pins and panel.pins.owns(event.position): return
		get_viewport().set_input_as_handled()
		panel.command.emit("back")

class RangeCheck extends BackClick:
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
	if main and intent.get_slice(":",0) in ["fill","samples","claim","discard","use","place"]:
		b.set_meta("entry",true)
	return b

static func _linked(step:Dictionary) -> bool:
	return step.has("target") or step.has("cart") or step.has("plan")

static func _offer(p,step:Dictionary,x:int,y:int,w:int,main:=false) -> void:
	if not step: return
	if step.has("target") and p.s.facilities.roof_station:
		p._label(step.label.replace("去","前往"),x,y,w,56,T.px(18),T.SOFT)
	elif _linked(step):
		p.set_meta("facility_step",step)
		_button(p,step.label,"next",x,y,w,main)
	else: p._paragraph(step.label,x,y,w,56,T.px(18),T.SOFT)

static func _shortage(p,missing:Dictionary,x:int,y:int,w:int,main:=false) -> void:
	var step:=Guide.source(p.s,missing,p.get_meta("cart",[]))
	_offer(p,step,x,y,w,main)

static func _energy(p,id:String,x:int,y:int,w:int,shortage:=false) -> void:
	if p.s.facilities.available(p.s,{"energy":1}):
		_button(p,"用 1 张能源券  +5","charge:"+id,x,y,w)
	elif not shortage and p.s.power.energy>0: return
	elif p.s.facilities.available(p.s,{"energy":1},true):
		p._label("包里的能源券都留着有用。",x,y,w,56,T.px(18),T.SOFT)
	elif p.s.facilities.units[id].plan!="power":
		_shortage(p,{"energy":1},x,y,w)

static func _model(p,key:String,level:int,x:int,y:int,scale_px:=1.,id:="") -> void:
	var n:=Node2D.new()
	p.card.add_child(n)
	n.position=Vector2(x,y)
	n.scale=Vector2.ONE*scale_px
	var u:={"plan":key,"tier":level,"dir":1,"mirror":false,"batch":{}}
	if id!="" and p.s.facilities.units.has(id):
		var view:Dictionary=p.s.facilities.display_unit(p.s,id)
		u.batch=view.batch
		u.auto_active=view.get("auto_active",false)
		u.auto_waiting=view.get("auto_waiting",false)
	var rect:=Rect2(0,0,68,87)
	if C.decor(key):
		var shape:=preload("res://shop/facilities.gd").box(0,1,1,key)
		var dims:=shape.size*minf(68./shape.size.x,87./shape.size.y)
		rect=Rect2((rect.size-dims)*.5,dims)
	n.draw.connect(func(): Model.paint(n,u,rect,Color.WHITE))

# 整行都是报价入口，物件与价格共用同一个焦点和朗读名称。
static func _listing(p,intent:String,title:String,price:String,y:int,detail:="",model:="") -> void:
	if intent!="":
		var row:Button=p._btn("","facility/"+intent,40,y,874,false,84)
		row.accessibility_name="　".join(PackedStringArray([title,detail,price]))+"，查看详情"
		p._label("›",870,y,35,84,T.px(24),T.SOFT)
	var x:=144 if model!="" else 62
	if model!="": _model(p,model,1,65,y+7,.78)
	p._label(title,x,y,491,48 if detail!="" else 84,T.px(22))
	if detail!="": p._label(detail,x,y+46,502,38,T.px(18),T.SOFT)
	p._label(price,650,y,202,84,T.px(22),T.PAPER).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

# 把正追踪的图、手上能用的料和缺的下一道工序放到前面。完整目录仍按原顺序翻页。
static func _first_plans(s,plans:Array)->Dictionary:
	var f=s.facilities
	var proposed:={}
	var placed:={}
	for u in f.units.values():
		if not u.has("eta"): placed[u.plan]=true
	for key in plans:
		var entry:Array=C.PLANS[key]
		var need:Dictionary=entry[3]
		var held:Array=f.available(s,need)
		var missing:Dictionary=f.outstanding(s,need,held)
		var reason:String=f.source(s,key)
		var score:=0
		if f.tracked==key: score=7
		elif reason!="": score=6
		elif placed.has(key): continue
		elif f.known.has(key): score=5
		elif not missing: score=4
		if reason=="":
			if not missing: reason="材料齐全"
			elif not held.is_empty() and missing.size()==1:
				reason="还缺　"+C.list_text(s.inv,missing)
				score=maxi(score,3)
			else:
				for line in entry[4]:
					var parts:Dictionary=C.LINES[line][0]
					if parts.is_empty(): continue
					var ready:Array=f.available(s,parts)
					if f.outstanding(s,parts,ready): continue
					reason=C.material_name(s.inv,s.inv.items[ready[0]].kind)+"　→　"+C.material_name(s.inv,C.LINES[line][1].keys()[0])
					score=maxi(score,3)
					break
				if reason=="" and held:
					reason="包里有"+C.material_name(s.inv,s.inv.items[held[0]].kind)
					score=maxi(score,2)
		if f.tracked==key: reason=("追踪中　"+reason).strip_edges()
		if score: proposed[key]=[score,reason]
	var ordered:=proposed.keys()
	ordered.sort_custom(func(a,b):return proposed[a][0]>proposed[b][0] if proposed[a][0]!=proposed[b][0] else plans.find(a)<plans.find(b))
	var first:={}
	for key in ordered.slice(0,3): first[key]=proposed[key][1]
	# 没带料时只看集雨、吃饭这两件事。已经摆过的工位不再挤掉新图。
	var basics:={"rain":"雨天蓄水","stove":"煮汤、烤面包","reclaim":"拆旧货、做修理包","cabinet":"多放 24 格货"}
	for key in basics:
		if first.size()>=2: break
		if key in plans and not placed.has(key) and not first.has(key): first[key]=basics[key]
	return first

static func _page(p,tab:String,ix:int,all_plans:=false) -> void:
	var s=p.s
	var f=s.facilities
	var tabs:=[]
	for key in TABS:
		if tab!=key and s.flow.modern and not Access.facility(s,key): continue
		tabs.append(key)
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
	if tab=="owned":
		var groups:=[[],[],[],[]]
		for id in entries:
			var tray:Dictionary=f.tray(s,id)
			if tray.is_empty(): groups[3].append(id)
			elif tray.life==1: groups[0].append(id)
			elif tray.spoiled: groups[2].append(id)
			else: groups[1].append(id)
		entries=groups[0]+groups[1]+groups[2]+groups[3]
	if s.flow.modern:
		if tab=="shop": entries=entries.filter(func(k): return Access.plan(s,k))
		if tab=="expand": entries=entries.filter(func(k):return Access.expansion(s,k))
	var total:=entries.size()
	var first:={}
	if tab=="shop" and s.flow.modern and not all_plans:
		first=_first_plans(s,entries)
		if first: entries=first.keys()
	var single:=tab=="shop" and tabs.size()==1
	var top:=112 if single else 187
	var foot:=top+95*(entries.size() if first else ROWS)+19
	var heading:="设备与扩建" if s.shop_level()>=2 else "设施商城"
	if single: heading="全部图纸" if all_plans else "设备图纸"
	p._card(heading,954,foot+81)
	if tab in ["shop","furniture","expand"]: p._label("%d G"%s.day.cash,628,26,210,47,T.px(22),T.GOLD).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if not single:
		var tab_width:=floori(876./tabs.size())
		for i in tabs.size():
			var key:String=tabs[i]
			var label:String=TABS[key]
			if key=="shop" and tab=="unlocked": label="已有图纸"
			elif key=="shop" and all_plans: label="全部图纸"
			L.mark(_button(p,label,"go:"+key,39+i*tab_width,99,tab_width-6),tab==key or key=="shop" and tab=="unlocked")
	p._line(top-19)
	var count:=maxi(1,ceili(entries.size()/float(ROWS)))
	ix=clampi(ix,0,count-1)
	var route:="shop:all:" if all_plans else tab+":"
	p.set_meta("facility_listing",route+str(ix))
	if not entries: p._label("还没有设备",60,210,690,72,T.px(23),T.SOFT)
	for n in mini(ROWS,entries.size()-ix*ROWS):
		var key:String=entries[n+ix*ROWS]
		var y:=top+95*n
		if tab=="furniture":
			var item:Array=C.PRODUCTS[key]
			_listing(p,"product:"+key,item[0],"%d G"%item[1],y,"",key)
			continue
		if tab in ["owned","stored","pending"]:
			var u:Dictionary=f.units[key]
			_model(p,u.plan,u.tier,63,y+8,.73,key)
			p._label(u.name if C.decor(u.plan) else "%s · Lv.%d"%[u.name,u.tier],142,y,530,42,T.px(20))
			if tab=="pending":
				var ready:bool=u.eta<=s.day.day
				p._label("已到货" if ready else "预计%s送到"%Relative.when(u.eta,s.day.day),142,y+43,530,38,T.px(17),T.MINT if ready else T.SOFT)
				if ready: _button(p,"开始摆放","place:"+key,689,y+12,221,true)
				continue
			var detail:String=C.room_name(u.level,u.x)+"　"+f.state(key,p.s) if u.level>=0 else ""
			var auto:Dictionary=f.auto_info(s,key)
			if auto.get("active",false) and not u.batch:
				detail="自动补货　"+auto.status
			if not u.name.begins_with(C.title(u.plan)) and not u.has("purchase"):
				detail=C.PLANS[u.plan][0]+"　"+detail
			var tray:Dictionary=f.tray(s,key)
			if detail!="": p._label(detail,142,y+43,550,37,T.px(17),T.RUST if tray.get("life",-1) in [0,1] else T.SOFT)
			if u.level<0: _button(p,"重新摆放","place:"+key,689,y+12,221,true)
			elif tray.get("spoiled",false): _button(p,"清理托盘","locate:"+key,689,y+12,221)
			else:
				var pickup:bool=u.batch and not u.batch.left
				_button(p,"去领取" if pickup else "查看位置","locate:"+key,689,y+12,221,pickup)
			continue
		var is_plan:=tab in ["shop","unlocked"]
		var row:Array=C.PLANS[key] if is_plan else C.EXTRA[key]
		var owned:bool=f.known.has(key) if is_plan else f.expansions.has(key)
		var price:="%d G"%row[2]
		var detail:=""
		if owned: price="已有图纸" if is_plan else "已开通"
		elif is_plan and f.source(s,key)!="":
			price="可领取"
			detail=f.source(s,key)
		elif s.shop_level()<row[1]: detail="需店铺 %d 级"%row[1]
		elif not is_plan and row[3]!="" and not f.expansions.has(row[3]): detail="需"+C.EXTRA[row[3]][0]
		if is_plan and not f.outstanding(s,row[3],f.available(s,row[3])): detail="材料齐全"
		if is_plan and f.tracked==key: detail=("追踪中　"+detail).strip_edges()
		if first: detail=first[key]
		_listing(p,"plan:"+key if is_plan else ("" if owned else "quote:"+key),row[0],price,y,detail,key if is_plan else "")
		if tab=="shop" and n==0: p._choices.back().set_meta("entry",true)
	if first and total>entries.size():
		p._line(foot-15)
		_button(p,"全部图纸　%d 张　›"%total,"go:shop:all:0",568,foot,341)
	elif count>1:
		_button(p,"‹","go:"+route+str(ix-1),313,foot,75).disabled=ix==0
		p._label("%d / %d"%[ix+1,count],421,foot,116,56,T.px(20)).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		_button(p,"›","go:"+route+str(ix+1),582,foot,75).disabled=ix==count-1

# 用完整配方换行，件数跟着成品走。
static func _products(s,lines:Array,width:int)->String:
	var result:=PackedStringArray()
	var rows:=PackedStringArray()
	var current:="每批　"
	for line in lines:
		var output:=C.list_text(s.inv,C.LINES[line][1])
		if output in result: continue
		var next:=current+(" / " if result else "")+output
		if result and T.story().get_string_size(next,0,-1,T.px(20)).x>width:
			rows.append(current)
			current=output
		else: current=next
		result.append(output)
	rows.append(current)
	return "\n".join(rows)

static func _plan(p,key:String) -> void:
	var f=p.s.facilities
	var row:Array=C.PLANS[key]
	var missing:=Guide.missing_now(p.s,"plan:"+key)
	var owned:bool=f.known.has(key)
	p._card(row[0],862,646)
	_model(p,key,1,80,116,1.52)
	var description:String={
		"cabinet":"24 格，最多扩到 32 格。摆在柜台旁可直接售货。",
		"locker":"48 格，最多扩到 60 格。可连柜带货一起搬。",
		"chiller":"16 格，最多扩到 24 格。每晚用 1 点电。",
		"cold_case":"16 格，最多扩到 24 格。柜台旁可售货，每晚用 1 点电。",
		"test_station":"验水每瓶 1 点储能，复查读数免费。",
		"rain":"雨天蓄水，酸雨时关阀。",
		"strain":"雨水滤成原水，不能直接喝。",
		"purifier":"原水净化成瓶装水。加 1 张能源券可改做蒸馏水。",
		"distiller":"原水蒸馏，每批用 1 张能源券。",
		"power":"1 块电池制成 1 张能源券，可换 5 点储能。",
	}.get(key,_products(p.s,row[4],564))
	p._paragraph(description,255,106,564,152,T.px(20),T.PAPER)
	var n:=0
	for kind in row[3]:
		var x:=51+393*(n%2)
		var y:=267+56*(n>>1)
		var have:int=row[3][kind]-missing.get(kind,0)
		p._label(C.material_name(p.s.inv,kind),x,y,253,50,T.px(20))
		p._label("%d / %d"%[have,row[3][kind]],x+254,y,111,50,T.px(20),T.RUST if missing.has(kind) else T.MINT)
		n+=1
	p._line(390)
	var note:=Guide.fitting_note(p.s,missing) if owned or p.s.shop_level()>=row[1] else ""
	if owned:
		var step:=Guide.source(p.s,missing,p.get_meta("cart",[])) if missing else {}
		var caption:="背包还缺　"+C.list_text(p.s.inv,missing) if missing else "摆好再扣料。"
		if not step and note!="": caption=note
		if step and not _linked(step):
			caption=step.label
			step={}
		var mount:bool=f.roof_station==2 and key in C.ROOF_PLANS and f.roof_device()==""
		if f.roof_station and not mount and not missing: caption="料齐了，回店就能装。"
		p._paragraph(caption,51,410,759,128,T.px(20),T.RUST if missing else T.MINT)
		_button(p,"取消追踪" if f.tracked==key else "追踪材料","track:"+key,50,546,224)
		if missing: _offer(p,step,361,546,450,true)
		elif mount: _button(p,"安装到引水台","fit:"+key,548,546,263,true)
		elif not f.roof_station: _button(p,"开始摆放","place:"+key,548,546,263,true)
	elif f.source(p.s,key)!="":
		p._paragraph(f.source(p.s,key),51,410,759,128,T.px(20),T.MINT)
		_button(p,"领取图纸","redeem:"+key,457,546,353,true)
	else:
		var caption:="图纸能反复用，材料按台算。"
		if note!="": caption+="\n"+note
		if p.s.day.cash<row[2]: caption+="还差 %d G。"%(row[2]-p.s.day.cash)
		p._paragraph(caption,51,410,759,128,T.px(20),T.SOFT)
		_button(p,"购买图纸　%d G"%row[2],"buy:"+key,457,546,353,true).disabled=p.s.shop_level()<row[1] or p.s.day.cash<row[2]

static func _unit(p,id:String,action:String) -> void:
	var f=p.s.facilities
	if not f.near(p.s,id) and (action!="use" or not f.remote(p.s,id)):
		p._card("走近些再动手。",652,220)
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
	if action=="use" and u.batch and u.batch.left:
		_running(p,id,u)
		return
	var auto:Dictionary=f.auto_info(p.s,id) if action=="use" else {}
	var running:bool=auto.get("active",false)
	var many:bool=action=="use" and not u.batch and not running and C.lines_for(u.plan,u.tier).size()>4
	var dock:bool=action=="use" and f.production.bakery.accessible(p.s,id)
	p._card(u.name,866,763 if many or dock else 686)
	if dock: Dock.entry(p,id,671)
	if auto: _model(p,u.plan,u.tier,98,111,1.32,id)
	else: _model(p,u.plan,u.tier,91,139,1.53,id)
	var type_label:String="" if u.name.begins_with(entry[0]) else entry[0]+"　"
	var tier:="%d 层炉架"%u.tier if u.plan=="stove" else "Lv.%d"%u.tier
	p._label(type_label+tier+"　·　"+C.room_name(u.level,u.x),261,130,544,52,T.px(21))
	var used:=0
	var status:String=f.state(id,p.s)
	var tray:Dictionary=f.tray(p.s,id)
	var receipt:Dictionary=p.get_meta("facility_receipt",{})
	var spring:Dictionary=f.spring_offer(p.s,id) if u.plan=="reclaim" and receipt.get("id")!=id else {}
	if spring:
		_button(p,"用发条改装…　修理包 2 → 3","spring:"+id+":"+spring.part.id,261,239,547)
	elif u.get("return_spring",false) and not u.batch and not running: status+="　·　已装回位簧"
	if auto and (running and u.batch or not running and not u.batch):
		_button(p,"自动补货…","auto_open:"+id,40,239,207)
		if running:
			p._label(auto.status,261,239,550,56,T.px(18),T.SOFT)
	if running and not u.batch: status="自动补货　·　"+C.list_text(p.s.inv,C.machine_recipe(u,auto.line,auto.lots).out)
	if receipt.get("id")==id:
		p.remove_meta("facility_receipt")
		status="已装入背包　"+C.list_text(p.s.inv,receipt.out)
		var step:Dictionary={} if receipt.spoiled else Guide.after_claim(p.s,receipt.line,receipt.life==1)
		if step.get("target")=="shelf": status="可上架　"+C.list_text(p.s.inv,receipt.out)
		if receipt.line in ["clean","distill"]: status+="　·　未检测"
		if receipt.spoiled: status="已装入背包　·　已变质"
		elif receipt.life==1: status="今晚变质　·　"+C.list_text(p.s.inv,receipt.out)
		if step: _offer(p,step,261,239,439)
		elif receipt.line=="strain": p._label("原水不能直接喝。",261,239,550,56,T.px(18),T.SOFT)
	if u.plan in C.STORAGE:
		used=p.s.inv.occupied(id).size()
		status="%d / %d 格"%[used,p.s.inv.capacity(id)]
		if id in p.s.inv.sale_locations(): status+="　可售"
		if u.plan in C.COLD:
			status+="　"+("今晚断电" if f.chillers().find(id)>=p.s.power.energy else "每晚用电 1 点")
	p._label(status,261,189,550,49,T.px(20),T.RUST if tray.get("life",-1) in [0,1] or receipt.get("life",-1) in [0,1] else T.MINT)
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
			if u.tier<3: _button(p,"升级","fill:"+id+":upgrade",45,432,231)
			if u.level!=4: _button(p,"移动","place:"+id,288,432,231)
			if used==0:
				_button(p,"收纳","stow:"+id,541,432,231)
				_button(p,"拆除…","remove:"+id,51,583,205)
		if u.plan in C.COLD:
			if f.chillers().size()>1: _button(p,"优先供电","priority:"+id,49,508,208)
			p._label("储能 %d 点"%p.s.power.energy,277,508,177,56,T.px(19),T.SOFT)
			_energy(p,id,451,508,347,f.chillers().find(id)>=p.s.power.energy)
		_button(p,"打开储物柜" if u.plan in C.STORAGE else "查看机器","use:"+id,520,583,278,true)
	elif u.plan in C.STORAGE:
		_button(p,"打开储物柜","use:"+id,520,583,278,true)
	elif running and not u.batch:
		p._label(auto.status,55,347,748,60,T.px(22),T.MINT)
		p._label("%s　·　现有 %d 件，补到 %d 件"%[p.s.inv.bin_name(auto.bin),auto.stock,auto.target],55,421,748,59,T.px(19),T.SOFT)
		_button(p,"管理自动补货","auto_open:"+id,501,578,306,true).set_meta("entry",true)
		if not f.roof_station: _button(p,"去柜边","bin_walk:"+id,55,578,226)
	elif u.plan in ["test_station","power"] and not u.batch:
		p._label("店内储能　%d 点"%p.s.power.energy,55,325,396,56,T.px(22))
		_energy(p,id,445,325,353)
		if u.plan=="test_station":
			_button(p,"选择待检水样","samples:"+id,56,416,742,true)
		else:
			_button(p,"电池 ×1　→　能源券 ×%d"%u.tier,"fill:"+id+":power",56,416,742,true)
	elif u.batch:
		var spec:Dictionary=f.output(id)
		var result:=C.list_text(p.s.inv,spec.out)
		if u.batch.lots>1: result+="　·　%d 批齐了"%u.batch.lots
		if u.batch.line=="catch":
			result="储槽　%d / %d mL"%[u.batch.get("ml",0),C.recipe("catch",u.tier).out.rainwater*1000]
			if not u.batch.left:
				var sample:Dictionary=u.batch.duplicate()
				sample.liquid="water"
				result+="　·　"+Goods.proof(sample)
				if u.batch.proof<3:
					var sensor:="test_rain:%s:%d:%d"%[id,u.batch.last,u.batch.ml]
					if u.tier==3: _button(p,"自供电检测",sensor,56,435,295)
					else:
						_button(p,"检测　1 点",sensor,56,435,224).disabled=p.s.power.energy<1
						p._label("储能 %d 点"%p.s.power.energy,294,435,169,56,T.px(19),T.SOFT)
						_energy(p,id,461,435,333)
		elif not u.batch.left and u.batch.line in C.WATER_LINES: result+="　·　未检测"
		elif not u.batch.left and not tray.get("spoiled",false): result+="　·　品质 %d"%spec.quality
		p._paragraph(result,56,347,756,78,T.px(22),T.PAPER)
		if tray.spoiled:
			p._label("不能再食用、加工或出售。",56,438,742,63,T.px(20),T.RUST)
			_button(p,"仍装入背包","claim:"+id,56,582,273)
			_button(p,"清理托盘…","discard:"+id,530,582,264,true)
		else:
			if u.batch.line=="kits":
				p._label("随身修斧头、气枪，或在工位补焊零件。",56,438,742,63,T.px(18),T.SOFT)
			elif tray.life>0:
				var freshness:="常温再过 %d 夜变质"%tray.life
				if tray.life==1:
					freshness="冷柜里还有空位。" if Guide.cooling_bin(p.s,tray.out.keys()[0])!="" else "放到明早就坏了。"
				p._label(freshness,56,438,744,63,T.px(20),T.RUST if tray.life==1 else T.SOFT)
			if u.batch.line in C.PARALLEL_LINES: Production.bundles(p,spec.out,u.batch.lots,56,504,738,68)
			if u.batch.line!="catch" and tray.basis>0:
				p._label("材料成本　%d G"%tray.basis,56,582,434,56,T.px(19),T.SOFT)
			_button(p,"整批领取","claim:"+id,530,582,264,true)
	else:
		var lines:=C.lines_for(u.plan,u.tier)
		for i in lines.size():
			var line:String=lines[i]
			var spec:=C.machine_recipe(u,line)
			var result:=Production.product(p.s.inv,line,spec) if line!="catch" else "开始集雨"
			var capacity:=C.lot_capacity(u,line)
			if capacity>1:
				var per_lot:int=spec.out.values()[0]
				for lots in range(2,capacity+1): result+=" / %d"%(per_lot*lots)
			var duration:="%d 天"%spec.days if spec.days else "即时"
			if line=="catch": duration="雨天"
			var y:=315+84*i
			var row:Button=p._btn("","facility/fill:"+id+":"+line,44,y,776,false,79)
			var inputs:=C.list_text(p.s.inv,spec.need).replace(" ×1","")
			row.accessibility_name=result+"　"+inputs+"　"+duration
			if i==0: row.set_meta("entry",true)
			p._icon(spec.out.keys()[0],60,y+3,50)
			p._label(result,126,y,500,47,T.px(22))
			p._label(duration+"　›",646,y,148,47,T.px(18),T.SOFT).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			if inputs!="": p._label(("每批　" if capacity>1 else "")+inputs,126,y+45,665,39,T.px(18),T.SOFT)


# 还在机内时只看这一批和估期。停工、加速及冷柜的用电互斥就地交代。
static func _running(p,id:String,u:Dictionary) -> void:
	var f=p.s.facilities
	var line:String=u.batch.line
	var boost:bool=u.tier==3 and line in C.WATER_LINES and not f.display_unit(p.s,id).batch.paused
	var auto:Dictionary=f.auto_info(p.s,id)
	var running:bool=auto.get("active",false)
	var dock:bool=f.production.bakery.accessible(p.s,id)
	var height:=(502 if boost else 368)+(94 if running else 0)
	p._card(u.name,885,height+(87 if dock else 0))
	if dock: Dock.entry(p,id,height-6)
	_model(p,u.plan,u.tier,70,128,2.12,id)
	var output:Dictionary=f.output(id).out
	var title:=C.list_text(p.s.inv,output)
	if u.batch.lots>1: title+="　·　%d 批同做"%u.batch.lots
	if line=="catch": title="储槽　%d mL"%u.batch.get("ml",0)
	p._label(title,264,127,574,64,T.px(25))
	p._paragraph(_completion(p.s,u,line,u.batch.left),264,211,576,115,T.px(21),T.SOFT)
	if running:
		var y:=488 if boost else 341
		p._label("完工送至　"+p.s.inv.bin_name(auto.bin),53,y,483,61,T.px(19),T.MINT)
		_button(p,"管理自动补货","auto_open:"+id,568,y,265,true).set_meta("entry",true)
	if not boost: return
	p._line(318)
	var energy:int=p.s.power.energy
	var risk:bool=energy>=C.BOOST_COST and energy-C.BOOST_COST<f.chillers().size()
	var note:="储能 %d 点"%energy
	if risk: note+="　·　加速后有冷柜会断电"
	if energy<C.BOOST_COST: note+="　·　加速还差 %d 点"%(C.BOOST_COST-energy)
	p._label(note,53,334,775,50,T.px(19),T.RUST if risk else T.SOFT)
	_button(p,"耗 %d 点立即完成"%C.BOOST_COST,"boost:"+id,471,404,357).disabled=energy<C.BOOST_COST
	if energy<C.BOOST_COST: _energy(p,id,56,404,360,true)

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
		if stored=="" and not f.known.has(plan) and C.PLANS[plan][1]>p.s.shop_level(): continue
		var y:=184+i*115
		_model(p,plan,1 if stored=="" else f.units[stored].tier,59,y+17,.91)
		var name:String=C.PLANS[plan][0] if stored=="" else f.units[stored].name
		p._label(name,170,y,656,57,T.px(22))
		if stored!="": _button(p,"从收纳取出","fit:"+stored,537,y,288,true)
		elif f.known.has(plan): _button(p,"核对材料","fit:"+plan,537,y,288,true)
		elif C.PLANS[plan][1]<=p.s.shop_level(): _button(p,"查看蓝图","plan:"+plan,537,y,288)

static func _fixed(p,id:String) -> void:
	var f=p.s.facilities
	if not f.fixed_near(p.s,id):
		p._card("走近些再动手。",622,223)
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
		if b.disabled: p._label("打烊后再升级。",47,320,352,56,T.px(20),T.SOFT)

static func _sale_count(s) -> int:
	var count:=0
	for item in s.inv.owned():
		if s.inv.sellable(item): count+=1
	return count

static func _draft(p,id:String,line:String,ids:Array,page:int) -> void:
	var f=p.s.facilities
	var fixed:=C.FIXED.has(id)
	if not f.fixed_near(p.s,id) and not f.near(p.s,id) and (line=="upgrade" or not f.remote(p.s,id)):
		p._card("走近些再动手。",620,224)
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
	if upgrade and not fixed:
		for choice in C.lines_for(u.plan,u.tier):
			if choice in C.PARALLEL_LINES:
				key=choice
				break
	var lots:=Guide.draft_lots(p.arg)
	var capacity:=C.lot_capacity(u,line)
	if lots<1 or lots>capacity:
		p._card("机器的生产能力变了，重新选一次。",620,224)
		return
	var spec:=C.machine_recipe(u,key,lots)
	var need:Dictionary=C.upgrade_cost(u.plan,u.tier) if upgrade else spec.need
	p._card(("升级　" if upgrade else "")+u.name,897,753)
	if not fixed: _model(p,u.plan,u.tier,76,123,1.03)
	var liquid:=line in C.WATER_LINES
	if fixed:
		p._label("Lv.%d　→　Lv.%d"%[u.tier,u.tier+1],62,108,442,52,T.px(22),T.GOLD)
		var effect:="陈列空间 +6 格"
		if id=="till": effect="账上能查到还有几件货可卖。" if u.tier==1 else "账上能查到今天来了几位客人。"
		p._paragraph(effect,62,178,740,62,T.px(20))
	elif upgrade:
		_model(p,u.plan,u.tier+1,215,122,1.03)
		var updated:=u.duplicate()
		updated.tier+=1
		var improved:=C.machine_recipe(updated,key)
		p._label("Lv.%d　→　Lv.%d"%[u.tier,u.tier+1],335,106,511,56,T.px(23),T.GOLD)
		var detail:="成品品相更好。"
		if u.plan in C.STORAGE:
			var current:Vector2i=p.s.inv.cabinet_size(u.plan,u.tier)
			var expanded:Vector2i=p.s.inv.cabinet_size(u.plan,u.tier+1)
			detail="%d 格　→　%d 格"%[current.x*current.y,expanded.x*expanded.y]
			if u.plan in C.COLD: detail+=("　食物保鲜更久，也能放干粮和饮料。" if u.tier==1 else "　也能放种苗。")
		elif u.plan in ["rain","purifier","distiller","strain"]:
			detail="每批 %d → %d mL"%[spec.out.values()[0]*500,improved.out.values()[0]*500]
			if u.tier==2:
				detail="检测用槽里的电，不再消耗店内储能。" if u.plan=="rain" else "每批仍是 2 L。可用 %d 点储能立即完成。"%C.BOOST_COST
		elif u.plan=="test_station": detail="每批 %d → %d 瓶"%[u.tier*4,(u.tier+1)*4]
		elif spec.out!=improved.out:
			detail="%s　每批 %d → %d 件"%[C.material_name(p.s.inv,spec.out.keys()[0]),spec.out.values()[0],improved.out.values()[0]]
		elif spec.days!=improved.days: detail="工期 %d → %d 晚"%[spec.days,improved.days]
		for line_id in C.lines_for(u.plan,u.tier+1):
			if not C.can_produce(u.plan,line_id,u.tier):
				var output:String=C.recipe(line_id,u.tier+1).out.keys()[0]
				var extra:String="能做"+p.s.inv.info(output).name
				detail=detail+"\n"+extra if spec.out!=improved.out else extra
		if key in C.PARALLEL_LINES:
			var per_lot:int=spec.out.values()[0]
			var name:=C.material_name(p.s.inv,spec.out.keys()[0])
			var period:="%d 晚"%improved.days if improved.days else "当场"
			if spec.days!=improved.days: period="%d → %d 晚"%[spec.days,improved.days]
			detail="同做 %d 批　%s %d → %d 件\n%s"%[updated.tier,name,u.tier*per_lot,updated.tier*per_lot,period]+("　·　"+detail if detail.begins_with("能做") else "　·　成品品相更好")
		p._paragraph(detail,335,166,505,104,T.px(18),T.PAPER)
		var obstacle:String=f.blocked(p.s,u.x,u.level,u.dir,id,u.tier+1)
		if obstacle!="":
			p._line(272)
			var wider:=C.width(u.plan,u.tier+1)>C.width(u.plan,u.tier)
			p._paragraph(("升级后机器更宽。" if wider else "")+obstacle,54,334,760,155,T.px(21),T.RUST)
			if u.level!=4 and f.manage_error(p.s,id)=="": _button(p,"先移动设备","place:"+id,538,672,312,true)
			return
	else:
		var yield_label:="储槽容量 %d mL"%(spec.out.rainwater*1000) if spec.weather else C.list_text(p.s.inv,spec.out)
		p._label(yield_label,199,119,350 if capacity>1 else 643,70,T.px(25),T.PAPER)
		if capacity>1:
			var width:=floori(306./capacity)
			for n in range(1,capacity+1):
				var b:=_button(p,"%d 批"%n,"lots:%s:%d"%[id,n],548+(n-1)*width,126,width-5)
				L.mark(b,n==lots)
				b.accessibility_name="同做 %d 批%s"%[n,"，已选" if n==lots else ""]
			Production.bundles(p,spec.out,lots,548,190,300,56)
		var eta:=_completion(p.s,u,line,spec.days)
		p._paragraph(eta,199,190,335 if capacity>1 else 661,78,T.px(18),T.SOFT)
	p._line(272)
	if liquid:
		_water(p,id,line,ids,page,spec)
		return
	var n:=0
	for kind in need:
		var present:=[]
		for uid in ids:
			if f.ingredient(p.s.inv.items.get(uid,{}).get("kind",""),need)==kind: present.append(uid)
		var slot:=_ingredient(p,kind,297+n*71,present.size(),need[kind])
		_material_slot(p,slot,_accept.bind(p,kind,ids,need[kind],present.size()))
		n+=1
	if need: Bag.new().setup(p,need,ids,page)
	else: p._paragraph("无雨或遇酸雨时自动暂停。",54,349,751,155,T.px(21),T.SOFT)
	var error:String=f.check(p.s,need,ids)
	var notice:=error
	if error.begins_with("缺少"):
		var missing:=Guide.missing_now(p.s,p.arg)
		notice="包里还缺　"+C.list_text(p.s.inv,missing) if missing else ""
		if missing: _shortage(p,missing,52,672,440)
		elif (not ids or capacity>1) and _complete(p.s,need,ids):
			_button(p,"配齐 %d 批"%lots if capacity>1 else "配齐一批","select:"+id,52,672,316)
	elif error=="":
		if not upgrade and ids: notice=_cost(p,ids,spec)
		for uid in ids:
			var item:Dictionary=p.s.inv.items[uid]
			if item.get("order","")!="" or item.get("order_tags",[]) or f.reserved(p.s,item):
				notice="开工会用掉给客人留的%s。"%C.material_name(p.s.inv,item.kind)
				break
			if item.get("personal",false) or item.get("marked",false): notice="开工会用掉标记的%s。"%C.material_name(p.s.inv,item.kind)
	if need.has("water") and not need.is_empty() and not ids: notice+=("　" if notice!="" else "")+"可用 500 mL 蒸馏水。"
	if notice!="": p._paragraph(notice,52,565,801,95,T.px(18),T.RUST if notice.begins_with("开工会用") else T.SOFT)
	var action:String={"catch":"打开集雨阀","soup":"熬汤","meal":"做口粮","bread":"烤面包","pack":"分装营养膏","power":"制作能源券","grain":"播种","grape":"播种","leaf":"播种","herbs":"播种","beer":"开始酿造","wine":"开始酿造"}.get(line,"开工")
	if lots>1: action+="　·　%d 批"%lots
	_button(p,"确认升级" if upgrade else action,"commit:"+id,538,672,312,true).disabled=error!=""

# 只按今天已知的停工情况估算。往后哪天出太阳、会下多少雨，等到那天再看。
static func _completion(s,u:Dictionary,line:String,left:int) -> String:
	if not left: return "即时完成"
	var pause:String=s.facilities._pause_reason(u,s.weather_name())
	if line=="catch":
		if pause=="酸雨暂停": return "酸雨时关阀，等下一场好雨。"
		return "今天有雨，明早看水位。" if pause=="" else "等下雨时蓄水。"
	var wait:=left+int(pause!="")
	var eta:=("预计 " if wait>1 else "预计")+Relative.when(s.day.day+wait,s.day.day)+"完成"
	if pause!="": return eta+"　·　今天下酸雨，停一天"
	if u.level>0 and line in s.facilities.SUN_CROPS: return eta+"　·　晴天日照有助生长"
	return eta

static func _cost(p,ids:Array,spec:Dictionary,receipt:Dictionary={}) -> String:
	var basis:int=p.s.facilities.input_basis(p.s.inv,ids,receipt)
	if basis<0: return "这批料的成本还算不出来。"
	var n:=0
	for count in spec.out.values(): n+=int(count)
	var label:="材料 %d G"%basis if basis else ""
	if n>1 and basis>0: label+="　·　%.2f G / 件"%(float(basis)/n)
	for kind in spec.out:
		if Goods.NIGHTS.has(kind):
			label+=("　·　" if label!="" else "")+"常温 %d 夜变质"%Goods.NIGHTS[kind][0]
			break
	return label

# 实物、所需数量和退料操作对齐。未投料的格子仍是拖入目标。
static func _ingredient(p,kind:String,y:int,amount:int,capacity:int,can_undo:=true,unit:="") -> Button:
	var name:=C.material_name(p.s.inv,kind)
	if kind=="empty_bottle" and unit=="只": name="原瓶或空瓶"
	var amount_text:="%d / %d%s"%[amount,capacity,unit]
	var slot:=_button(p,"","undo:"+kind,52,y,794)
	var undo:=can_undo and amount>0
	slot.accessibility_name=name+"　"+amount_text+("，撤回一份" if undo else "")
	p._icon(kind,72,y+4,48)
	p._label(name,139,y,306,56,T.px(20))
	p._label(amount_text,445,y,238,56,T.px(20),T.MINT if amount==capacity else T.SOFT).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if undo: p._label("撤回",732,y,103,56,T.px(18),T.SOFT)
	return slot

static func _water(p,id:String,line:String,ids:Array,page:int,spec:Dictionary) -> void:
	var amounts:Dictionary=p.get_meta("water_dose",{})
	var tier:int=p.s.facilities.units[id].tier
	var receipt:=Fluid.quote(p.s.inv,line,tier,ids,amounts)
	var slots:String=spec.need.keys()[0]
	var count:int=receipt.required/500
	var source:=_ingredient(p,slots,297,receipt.total,receipt.required,true," mL")
	_material_slot(p,source,_accept_water.bind(p,line,ids,false))
	var has_empty:=ids.any(func(uid):return p.s.inv.items.get(uid,{}).get("kind") in Fluid.EMPTY)
	var empty:=_ingredient(p,"empty_bottle",368,receipt.vessels.size(),count,has_empty,"只")
	_material_slot(p,empty,_accept_water.bind(p,line,ids,true))
	if spec.need.has("energy"):
		var coupon:=_ingredient(p,"energy",439,receipt.energy.size(),1)
		_material_slot(p,coupon,_accept.bind(p,"energy",ids,1,receipt.energy.size()))
	Bag.new().setup(p,spec.need,ids,page,line)
	var notice:String=receipt.error
	if receipt.error!="":
		var missing:=Guide.missing_now(p.s,p.arg)
		if missing:
			_shortage(p,missing,52,672,440)
			notice="背包还缺　"+C.list_text(p.s.inv,missing)
		elif not ids and Fluid.quote(p.s.inv,line,tier,p.s.facilities.available(p.s,spec.need)).error=="":
			_button(p,"配齐一批","select:"+id,52,672,316)
			notice="成品装回原瓶。"
		elif receipt.error.begins_with("还缺"): notice="待选　"+receipt.error.trim_prefix("还缺 ")
		if receipt.error=="需要能源券 ×1": notice="蒸馏还缺 1 张能源券。"
	if notice=="":
		notice=_cost(p,ids,spec,receipt)
		if receipt.take.keys().any(func(uid):return receipt.take[uid]<p.s.inv.items[uid].ml):
			notice+=("\n" if notice!="" else "")+"剩下的水留在包里。"
		for uid in ids:
			var item:Dictionary=p.s.inv.items[uid]
			if item.get("marked",false) or item.get("personal",false) or item.get("order","")!="" or item.get("order_tags",[]) or p.s.facilities.reserved(p.s,item):
				notice="开工会用掉预留的%s。"%C.material_name(p.s.inv,item.kind)
				break
	p._paragraph(notice,52,548,801,92,T.px(18),T.SOFT)
	_button(p,{"strain":"过滤雨水","distill":"开始蒸馏","clean":"净化原水"}[line],"commit:"+id,538,672,312,true).disabled=receipt.error!=""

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
		p._card("走到检测台旁再验水。",680,220)
		return
	var cards:=_sample_cards(s)
	var chosen:Dictionary=p.get_meta("test_selection",{})
	var cost:int=chosen.values().filter(func(i):return i.proof<3).size()
	var left:int=s.power.energy-cost
	var pages:=maxi(1,ceili(cards.size()/6.0))
	page=clampi(page,0,pages-1)
	var visible_count:=mini(6,cards.size()-page*6)
	var footer:=184+maxi(1,visible_count)*65+int(pages>1)*63
	var warning:bool=cost>0 and left<f.chillers().size()
	var actions:=footer+(72 if warning or f.chillers().size()>0 or s.power.energy<mini(f.units[id].tier*4,cards.size()) else 0)
	p._card(f.units[id].name,920,actions+96)
	p._label("已选 %d / %d 瓶"%[chosen.size(),f.units[id].tier*4],46,88,405,54,T.px(21))
	var balance:="检测后剩 %d 点"%left if cost and left>=0 else "储能 %d 点"%s.power.energy
	p._label(balance,516,88,350,54,T.px(20),T.SOFT).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	p._line(147)
	var box:=SampleBox.new()
	box.host=p
	box.unit=id
	box.position=Vector2(34,152)
	box.size=Vector2(846,visible_count*65+9)
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for n in mini(6,cards.size()-page*6):
		var it:Dictionary=cards[page*6+n]
		var result:="空瓶　不计费" if it.ml==0 else Goods.proof(it)
		var location:String=s.inv.bin_name(it.loc) if s.inv.is_bin(it.loc) else {"bag":"背包","shelf":"主陈列柜","store":"仓库"}.get(it.loc,"")
		var y:=161+n*65
		var row:=_button(p,"","sample:"+id+":"+it.id,46,y,822)
		row.disabled=it.ml==0 or it.get("proof",0)==3
		L.mark(row,chosen.has(it.id),true)
		if chosen.has(it.id): p._label("✓",62,y,35,56,T.px(19),T.MINT)
		p._icon(it.kind,98,y+3,49)
		p._label(location,161,y,356,56,T.px(18),T.SOFT)
		if it.ml>0:
			p._label("%d mL"%it.ml,513,y,151,56,T.px(18))
			p._label(result,645,y,204,56,T.px(18),T.SOFT if row.disabled else T.PAPER).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		else:
			row.text=result
			row.alignment=HORIZONTAL_ALIGNMENT_RIGHT
			row.add_theme_font_size_override("font_size",T.px(18))
			row.add_theme_color_override("font_disabled_color",T.SOFT)
		row.tooltip_text="%s　第 %d 行 %d 列"%[s.inv.info(it.kind).name,it.y+1,it.x+1]
		row.accessibility_name=("已选　" if chosen.has(it.id) else "")+location+"　"+row.tooltip_text+"　%d mL　%s"%[it.ml,result]
		if not row.disabled: box.rows[it.id]=Rect2(row.position-box.position,row.size)
	p.card.add_child(box)
	if not cards: p._label("没有可检测的水。",46,192,805,64,T.px(22),T.SOFT)
	L.pager(p,"facility/samples:"+id+":",page,pages,"",278,footer-65)
	if warning:
		p._label("还差 %d 点储能"%(-left) if left<0 else "检测后有冷柜会断电。",46,footer,408,52,T.px(21),T.RUST)
		_energy(p,id,457,footer,411,true)
	_button(p,"取消","use:"+id,46,actions,190)
	if box.rows.size()>1: _button(p,"全选本页","sample_page:"+id,260,actions,232)
	if cost: _button(p,"检测　%d 点"%cost,"verify:"+id,582,actions,287,true).disabled=left<0

static func view(p,value:String) -> void:
	if p.has_meta("facility_step"): p.remove_meta("facility_step")
	var tab:=value.get_slice(":",0)
	var id:=value.get_slice(":",1)
	if tab in ["fixed","manage","use","samples","fill","remove","discard","auto"]:
		var guard:=RangeCheck.new()
		guard.panel=p
		guard.id=id
		guard.local_only=tab in ["fixed","manage","remove"] or tab=="fill" and value.get_slice(":",2)=="upgrade"
		p.add_child(guard)
	elif tab in ["shop","unlocked","plan"]:
		var back_click:=BackClick.new()
		back_click.panel=p
		p.add_child(back_click)
	if tab=="shop" and id=="all": _page(p,tab,int(value.get_slice(":",2)),true)
	elif tab in TABS or tab=="unlocked": _page(p,tab,int(id))
	elif tab=="fixed": _fixed(p,id)
	elif tab=="samples": _samples(p,id,int(value.get_slice(":",2)))
	elif tab=="plan": _plan(p,id)
	elif tab=="roof": _roof(p)
	elif tab=="fit":
		var f=p.s.facilities
		var stored:bool=f.units.has(id)
		var label:String=f.units[id].name if stored else C.PLANS[id][0]
		var cost:String="从收纳里搬出来，不另收费。" if stored else C.list_text(p.s.inv,C.PLANS[id][3])
		p._choice("安装"+label,"屋顶引水台　·　"+cost,"确认安装","facility/mount:"+id)
	elif tab=="manage" and value.get_slice(":",2)=="spring":
		var offer:Dictionary=p.s.facilities.spring_offer(p.s,id)
		if not offer or offer.part.id!=value.get_slice(":",4):
			p._card("这根发条不在手边了。",654,226)
			return
		var part:Dictionary=offer.part
		var detail:="发条（%d 分）　%s"%[part.q,part.origin]
		if p.s.inv.list_at("bag").any(func(it):return it.id!=part.id and it.kind=="spring" and it.q==part.q and it.origin==part.origin):
			detail+="\n背包第 %d 行第 %d 列。"%[part.y+1,part.x+1]
		detail+="\n装进分料爪就取不下来了。\n修理包每批 2 → 3 份，用料不变。"
		if offer.trained: detail+="\n改装后要先领一批，才能再开自动补货。"
		p._choice("给分拣台装回位簧",detail,"装上发条","facility/fit_spring:"+id+":"+part.id,"先不装")
		p.card.set_meta("spring_offer",offer)
	elif tab=="use" and value.get_slice(":",2) in ["cart","route"]:
		Dock.show(p,id,value.get_slice(":",2),int(value.get_slice(":",3)))
	elif tab in ["use","manage"]: _unit(p,id,tab)
	elif tab=="auto":
		var f=p.s.facilities
		var info:=Production.info_for(p.s,value)
		if not info or not (f.near(p.s,id) or f.remote(p.s,id)):
			p._card("回到做过这批货的机器旁。",640,220)
			return
		Production.show(p,id,info)
		if not info.active and p.s.power.energy<1 and not f.available(p.s,{"energy":1}):
			_energy(p,id,246,693,int(p.card.size.x)-568,true)
	elif tab=="fill":
		var ids:=_selected(value)
		_draft(p,id,value.get_slice(":",2),ids,int(value.get_slice(":",4)))
		var entry:=_draft_entry(p,ids)
		if entry: entry.set_meta("entry",true)
	elif tab=="discard":
		var tray:Dictionary=p.s.facilities.tray(p.s,id)
		if not tray.get("spoiled",false):
			p._card("托盘里没有变质的货",622,223)
			return
		var batch:Dictionary=p.s.facilities.units[id].batch
		p._choice("清理变质品",C.list_text(p.s.inv,tray.out)+"\n整批丢弃，无法找回。","确认丢弃","facility/empty:"+id+":"+str(batch.finished))
	elif tab=="remove":
		var refund:Dictionary=p.s.facilities.salvage(id)
		var notice:="拆除后不退货款。"
		if not p.s.facilities.units[id].has("purchase"): notice="图纸会留下，重装得从一级开始。"
		if p.s.facilities.units[id].get("return_spring",false): notice+="回位簧无法回收。"
		if refund: notice+="回收　"+C.list_text(p.s.inv,refund)
		p._choice("拆除"+p.s.facilities.units[id].name,notice,"确认拆除","facility/destroy:"+id)
	elif tab=="product":
		var item:Array=C.PRODUCTS[id]
		var total:int=item[1]+Supply.FREIGHT
		var detail:="货款 %d G　运费 %d G\n预计%s送到。"%[item[1],Supply.FREIGHT,Relative.when(Supply.arrival(p.s,[id]),p.s.day.day)]
		if total>p.s.day.cash: detail+="还差 %d G。"%(total-p.s.day.cash)
		var command:="facility/order:"+id+":"+str(p.s.facilities.serial)
		p._choice(item[0],detail,"支付 %d G"%total,command)
		if total>p.s.day.cash:
			for b in p._choices:
				if b.get_meta("intent","")==command: b.disabled=true
	elif tab=="quote":
		var row:Array=C.EXTRA[id]
		var where:String={
			"ground":"一楼 B 室往东加宽，可放大型设备。\n每日可多送 1 份样品。",
			"up":"二楼 D 室东侧加个工位，能放二级蒸馏机。",
			"roof":"二楼外梯通往集雨槽，屋顶可另装 1 台水处理设备。酸雨时暂停。\n出航可选明日潮。",
			"base":"地下室能摆设备，作物晒不到太阳。\n回程货品质 +12，上限 95。",
			"third":"三楼能并排放几台大机器。地上培养谷物、葡萄有日照加成。",
			"base_plus":"地下室西侧增设工位，可放大型设备。",
			"third_plus":"三楼东侧扩建，可在原工位旁加装大型设备。",
			"yard":"后院可放二级蒸馏机，放不下三级蒸馏机。酸雨时露天种植和水处理暂停。\n出航后前两港同日收货。",
		}[id]
		if p.s.flow.modern and not p.s.coast.unlocked(p.s): where=where.get_slice("\n",0)
		var after:int=p.s.day.cash-row[2]
		var balance:="支付后余 %d G"%after if after>=0 else "还差 %d G"%(-after)
		p._choice(row[0],where+"\n"+balance,"支付 %d G"%row[2],"facility/expand:"+id)
		if after<0:
			for b in p._choices:
				if b.get_meta("intent","")=="facility/expand:"+id: b.disabled=true
	else: _page(p,"shop",0)

static func _selected(arg:String) -> Array:
	return Array(arg.get_slice(":",3).split(",",false))

static func _fill_arg(id:String,line:String,ids:Array,page:int,lots:int) -> String:
	var arg:="fill:%s:%s:%s:%d"%[id,line,",".join(ids),page]
	return arg+(":%d"%lots if lots>1 else "")

# 扩批后保留亲手选过的料。补选只拿未标记的普通货。
static func _complete(s,need:Dictionary,ids:Array)->Array:
	var f=s.facilities
	var fill:=ids.duplicate()
	for uid in f.available(s,need):
		if uid in fill: continue
		if f.outstanding(s,need,fill).has(f.ingredient(s.inv.items[uid].kind,need)):
			fill.append(uid)
	return fill if f.check(s,need,fill,false)=="" else []

static func _draft_entry(p,ids:Array) -> Button:
	var fallback:Button
	for b in p._choices:
		if b.disabled: continue
		var intent:String=b.get_meta("intent","")
		if intent.begins_with("facility/commit:") or intent.begins_with("facility/select:"): return b
		if intent=="facility/next" and not ids: return b
		if intent.begins_with("facility/slot:") and intent.get_slice(":",1) not in ids:
			if not fallback or fallback.get_meta("intent","").begins_with("facility/undo:"): fallback=b
		elif not fallback and intent.begins_with("facility/undo:"): fallback=b
	return fallback

# A pinned inventory can change while the draft is open. Keep only the
# player's still-valid selections. A replacement always needs a new click.
static func _recover_draft(g,key:String,line:String,need:Dictionary,ids:Array,amounts:Dictionary,page:int,lots:int) -> void:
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
	g.show_page("facilities",_fill_arg(key,line,valid,page,lots))
	var entry:=_draft_entry(g.panel,valid)
	if entry: entry.grab_focus()

static func back(g) -> void:
	var arg:String=g.panel.arg
	var id:=arg.get_slice(":",1)
	if arg.get_slice(":",0)=="use" and arg.get_slice(":",2) in ["cart","route"]:
		Dock.back(g,id,arg.get_slice(":",2),int(arg.get_slice(":",3)))
		return
	if arg.begins_with("manage:"+id+":spring:"):
		g.show_page("facilities",arg.get_slice(":",3)+":"+id)
		for b in g.panel._choices:
			if b.get_meta("intent","")=="facility/spring:"+id+":"+arg.get_slice(":",4): b.grab_focus()
		return
	match arg.get_slice(":",0):
		"shop":
			if id=="all":
				g.show_page("facilities","shop")
				for b in g.panel._choices:
					if b.get_meta("intent","")=="facility/go:shop:all:0": b.grab_focus()
			else: g.show_page(g.panel.get_meta("facility_from","mobile") if g.s.flow.modern else "phone")
		"auto":
			g.show_page("facilities","use:"+id)
			for b in g.panel._choices:
				if b.get_meta("intent","")=="facility/auto_open:"+id: b.grab_focus()
		"samples","discard": g.show_page("facilities","use:"+id)
		"plan","product":
			g.show_page("facilities",g.panel.get_meta("facility_listing","shop:0"))
			for b in g.panel._choices:
				if b.get_meta("intent","")=="facility/"+arg: b.grab_focus()
		"quote": g.show_page("facilities",g.panel.get_meta("facility_listing","expand:0"))
		"remove": g.show_page("facilities","manage:"+id)
		"fit": g.show_page("facilities","roof")
		"roof":
			g.panel.clear()
			g.halls.refresh()
		"fill":
			g.panel.set_meta("water_dose",{})
			g.show_page("facilities",("fixed:" if C.FIXED.has(id) else ("manage:" if arg.get_slice(":",2)=="upgrade" else "use:"))+id)
			for b in g.panel._choices:
				if b.get_meta("intent","")=="facility/fill:"+id+":"+arg.get_slice(":",2): b.grab_focus()
		"use","manage","fixed":
			g.panel.clear()
			g._sync()
			if g.halls.visible: g.halls.refresh()
		_: g.show_page(g.panel.get_meta("facility_from","mobile") if g.s.flow.modern else "phone")

static func act(g,param:String) -> void:
	var op:=param.get_slice(":",0)
	if op.begins_with("dock_"):
		Dock.act(g,param)
		return
	var id:=param.get_slice(":",1)
	var s=g.s
	var f=s.facilities
	var arg:String=g.panel.arg
	var target:=arg
	var error:=""
	match op:
		"spring","fit_spring":
			if not Access.offered(g.panel,"facility/"+param): return
			var uid:=param.get_slice(":",2)
			if op=="spring":
				if arg not in ["manage:"+id,"use:"+id]: return
				target="manage:"+id+":spring:"+arg.get_slice(":",0)+":"+uid
			else:
				if not arg.begins_with("manage:"+id+":spring:") or uid!=arg.get_slice(":",4): return
				error=f.fit_spring(s,id,g.panel.card.get_meta("spring_offer",{}))
				if error!="": back(g)
				target="use:"+id
		"auto_open","auto_set","auto_stop","bin_walk","recipe","bin","target","refuel":
			if not (f.near(s,id) or f.remote(s,id)) or arg.get_slice(":",1)!=id: return
			var info:=Production.info_for(s,arg)
			if not info: return
			if op=="auto_open":
				if arg!="use:"+id: return
				target=Production.draft(id,info)
			elif op=="bin_walk":
				if not info.active or arg not in ["use:"+id,Production.draft(id,info)] or f.roof_station: return
				_walk(g,info.bin)
				return
			elif arg!=Production.draft(id,info): return
			elif op=="auto_stop":
				if not info.active: return
				error=f.auto_stop(s,id)
				target="use:"+id
			elif info.active: return
			elif op=="auto_set":
				if info.reason!="":
					g.show_page("facilities",arg)
					return
				if g.panel.card.get_meta("production_offer",{})!=info:
					g.show_page("facilities",arg)
					g.toast("柜存或电量变了，请再看一眼用料。")
					return
				error=f.auto_set(s,id,info.line,info.limit,info.bin,info.refuel)
				target="use:"+id
			else:
				var next:=Production.change(info,op,int(param.get_slice(":",2)))
				if not next: return
				target=Production.draft(id,next)
		"discard":
			if arg!="use:"+id or not f.tray(s,id).get("spoiled",false): return
			target=param
		"empty":
			if arg!="discard:"+id: return
			error=f.discard(s,id,int(param.get_slice(":",2)))
			target="use:"+id
		"boost":
			if arg!="use:"+id: return
			error=f.boost(s,id)
		"next":
			var step:Dictionary=g.panel.get_meta("facility_step",{})
			if step.has("cart"):
				var current:=Guide.source(s,Guide.missing_now(s,arg),g.panel.get_meta("cart",[]))
				if current.get("cart")!=step.cart:
					g.show_page("facilities",arg)
					return
				g.panel.set_meta("cart",step.cart)
				g.panel.set_meta("facility_cart_back",arg)
				g.show_page("cart")
				return
			if step.has("plan"):
				g.panel.set_meta("facility_listing",arg)
				target="plan:"+step.plan
			elif step.has("target"):
				_walk(g,step.target)
				return
		"redeem":
			if arg!="plan:"+id: return
			error=f.redeem(s,id)
		"test_rain":
			if arg!="use:"+id: return
			error=f.test_rain(s,id,int(param.get_slice(":",2)),int(param.get_slice(":",3)))
		"charge","priority","sample","sample_page","sample_box","samples","verify":
			if not f.near(s,id) and not f.remote(s,id): return
			if arg.get_slice(":",1)!=id: return
			if arg.begins_with("auto:"):
				if op!="charge" or Production.info_for(s,arg).is_empty(): return
			elif arg.get_slice(":",0) not in ["use","samples","manage"]: return
			var unit:Dictionary=f.units[id]
			if op=="charge":
				var coupons:Array=f.available(s,{"energy":1})
				error=f.charge(s,id,coupons[0] if coupons else "")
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
						elif selected.values().any(func(sample): return not Goods._current(s.inv,sample)):
							selected.clear()
							g.panel.set_meta("test_selection",selected)
							g.show_page("facilities",arg)
					else:
						var page:=int(arg.get_slice(":",2))
						var cards:=_sample_cards(s)
						var ids:=param.get_slice(":",2).split(",",false)
						var excess:=0
						for it in cards.slice(page*6,page*6+6):
							if it.ml==0 or it.get("proof",0)==3: continue
							if op!="sample_page" and it.id not in ids: continue
							if selected.has(it.id) and op=="sample": selected.erase(it.id)
							elif selected.has(it.id): continue
							elif selected.size()<unit.tier*4: selected[it.id]=it.duplicate(true)
							else: excess+=1
						if excess: g.toast("每批最多 %d 瓶，另有 %d 瓶没放下。"%[unit.tier*4,excess])
				g.panel.set_meta("test_selection",selected)
		"go": target=param.trim_prefix("go:")
		"use":
			if not f.near(s,id) and not f.remote(s,id): return
			if s.inv.is_bin(id):
				g.show_page("pack",id)
				return
			target=param
		"plan","quote","remove","manage","fit","product":
			if op=="plan" and arg=="roof": g.panel.set_meta("facility_listing",arg)
			target=param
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
			if held and recipe!="upgrade" and not f.reserved(s,held) and not held.get("order_tags",[]) and ((C.LINES[recipe][0].has(f.ingredient(held.kind,C.LINES[recipe][0])) and f.material_error(held,false)=="") or Fluid.accepts(recipe,held) and held.get("ml",0)>0 and not held.get("marked",false) and not held.get("personal",false) and held.get("order","")==""):
				target+=":"+held.id+":0"
		"buy","expand":
			if arg!=("plan:" if op=="buy" else "quote:")+id: return
			error=f.buy(s,id,op=="expand")
			if op=="expand": target="expand:"+str(floori(C.EXTRA.keys().find(id)/float(ROWS)))
		"track":
			if arg!="plan:"+id or not f.known.has(id): return
			f.tracked="" if f.tracked==id else id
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
				if s.away() or s.day.shop=="open": g.toast("回店歇业后再摆放。")
				else:
					g.layout.begin_facility(id,materials,arg)
					# 从升级页移机时，先预览一处放得下新机身的位置，仍由玩家决定落点。
					if arg=="fill:"+id+":upgrade" and g.layout.visible and f.units.has(id):
						var unit:Dictionary=f.units[id]
						for n in g.layout.sites.size():
							var at:Vector2i=g.layout.sites[n]
							if f.blocked(s,at.x,at.y,unit.dir,id,unit.tier+1)=="":
								g.layout.cycle(n-g.layout.current)
								break
				return
		"locate":
			_walk(g,id)
			return
		"name": error=f.rename_unit(s,id,g.panel.card.get_node("UnitName").text)
		"stow","destroy":
			error=f.stow(s,id) if op=="stow" else f.dismantle(s,id,arg=="remove:"+id)
			target=""
		"slot","undo","pouch","commit","dose","select","lots":
			if not arg.begins_with("fill:"): return
			var ids:=_selected(arg)
			var key:=arg.get_slice(":",1)
			var line:=arg.get_slice(":",2)
			var fixed:=C.FIXED.has(key)
			if not f.fixed_near(s,key) and not f.near(s,key) and (line=="upgrade" or not f.remote(s,key)):
				g.panel.clear()
				g.toast("走近些再动手。")
				return
			var u:Dictionary={"plan":key,"tier":f.fixed_levels[key]} if fixed else f.units[key]
			var amounts:Dictionary=g.panel.get_meta("water_dose",{})
			var liquid:=line in C.WATER_LINES
			var page:=int(arg.get_slice(":",4))
			var lots:=Guide.draft_lots(arg)
			if op=="lots":
				if key!=id or not Access.offered(g.panel,"facility/"+param) or line not in C.PARALLEL_LINES: return
				lots=int(param.get_slice(":",2))
				if lots==Guide.draft_lots(arg): return
			if lots<1 or lots>C.lot_capacity(u,line): return
			var req:Dictionary=C.upgrade_cost(u.plan,u.tier) if line=="upgrade" else C.machine_recipe(u,line,lots).need
			if op=="lots":
				# 扩批仍只认原先点过的料，缩批撤回超量的部分。确认前物品都留在包里。
				_recover_draft(g,key,line,req,ids,amounts,page,lots)
				for b in g.panel._choices:
					if b.get_meta("intent","")=="facility/"+param: b.grab_focus()
				return
			if op=="select":
				if key!=id or ids and C.lot_capacity(u,line)==1: return
				ids=_complete(s,req,ids)
				if not ids or liquid and Fluid.quote(s.inv,line,u.tier,ids).error!="":
					g.show_page("facilities",arg)
					return
			elif op=="dose":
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
						else: error="这批用不着更多"+C.material_name(s.inv,picked.kind)+"。"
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
			target=_fill_arg(key,line,ids,page,lots)
			if op=="commit" and key==id:
				if fixed: error=f.upgrade_fixed(s,id,ids)
				elif line=="upgrade": error=f.upgrade(s,id,ids)
				else: error=f.start(s,id,line,ids,amounts,lots)
				if error!="": _recover_draft(g,key,line,req,ids,amounts,page,lots)
				target=("fixed:" if fixed else ("manage:" if u.plan in C.STORAGE else "use:"))+id
		"claim":
			if arg!="use:"+id or not f.units.has(id) or not f.units[id].batch: return
			var receipt:Dictionary=f.tray(s,id)
			if not receipt: return
			receipt.merge({"id":id,"line":f.units[id].batch.line})
			error=f.claim(s,id)
			if error=="": g.panel.set_meta("facility_receipt",receipt)
		_: return
	if error!="":
		g.toast(error)
		return
	if op in ["order","charge","redeem","test_rain","priority","verify","buy","expand","track","name","stow","destroy","claim","commit","mount","empty","boost","auto_set","auto_stop","fit_spring"]:
		g.notice.hide()
		s.changed()
		g._sync()
		if g.halls.visible: g.halls.refresh()
		g.checkpoint()
	if target=="": g.panel.clear()
	else: g.show_page("facilities",target)
	if op=="fit_spring":
		for b in g.panel._choices:
			if b.get_meta("intent","")=="facility/fill:"+id+":kits": b.grab_focus()
	if op in ["recipe","bin","target","refuel"]:
		for b in g.panel._choices:
			if b.get_meta("intent","")=="facility/"+param: b.grab_focus()
	if op=="expand": g.toast("从二楼东侧外梯上屋顶" if id=="roof" else C.EXTRA[id][0]+"扩建好了，可以摆设备了。")
	if op=="commit" and arg.get_slice(":",2)!="upgrade" and g.halls.hall=="roof":
		g.work_action.open_roof_valve(g,id)

static func _walk(g,id:String) -> void:
	var u:Dictionary=g.s.facilities.units.get(id,{})
	var target:="roof_access" if u.get("level")==4 else id
	if not g.world.places.has(target) or g.halls.visible:
		g.toast("回店后再布置。")
		return
	g.panel.clear()
	g._sync()
	g.world.request(target)
