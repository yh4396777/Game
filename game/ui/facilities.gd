extends RefCounted
const L=preload("res://ui/ledger.gd")
const Relative=preload("res://core/relative_time.gd")
const C = preload("res://shop/facility_catalog.gd")
const T = preload("res://ui/theme.gd")
const Model = preload("res://world/facilities.gd")
const Bag = preload("res://ui/facility_bag.gd")
const Rack = preload("res://ui/batch_rack.gd")
const Slate=preload("res://ui/work_slate.gd")
const WaterStation=preload("res://ui/water_station.gd")
const WaterPower=preload("res://ui/water_power.gd")
const Fluid = preload("res://shop/facility_fluid.gd")
const Guide = preload("res://shop/facility_guidance.gd")
const Production=preload("res://ui/production.gd")
const Jaw=preload("res://ui/spring_jaw.gd")
const Dock=preload("res://ui/dock_bakery.gd")
const Supply = preload("res://shop/supplies.gd")
const Access = preload("res://ui/business_access.gd")
const TABS := {"shop":"设备图纸","furniture":"家具成品","pending":"待摆放","owned":"已安装","stored":"已收纳","expand":"扩建"}
const ROWS := 5
const RECHECK:="这份料有变，得再挑一次。"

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
	b.add_theme_font_override("font",T.FONT)
	if main and intent.get_slice(":",0) in ["fill","samples","claim","discard","use","place"]:
		b.set_meta("entry",true)
	return b

static func _linked(step:Dictionary) -> bool:
	return step.has("target") or step.has("cart") or step.has("plan")

static func _offer(p,step:Dictionary,x:int,y:int,w:int,main:=false) -> void:
	if not step: return
	if step.has("target"):
		var target:String=step.target
		var unit:Dictionary=p.s.facilities.units.get(target,{})
		var clue:String=step.label.trim_prefix("去")
		if not unit.is_empty(): clue=unit.name+" · "+C.room_name(unit.level,unit.x)
		elif target=="delivery": clue="货在一楼配送箱"
		elif target=="kitchen": clue="一楼 · "+p.s.inv.bin_name(target)
		elif target=="shelf": clue="一楼 · 主陈列柜"
		elif target=="store": clue="仓库里有料"
		p._label(clue,x,y,w,56,T.px(18),T.SOFT)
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

static func _lift(p,id:String,label:String,area:Rect2,entry:=false)->void:
	var b:Button=p._btn("","facility/place:"+id,area.position.x,area.position.y,area.size.x,false,area.size.y)
	b.accessibility_name=label+"，拿起摆放"
	b.accessibility_description="放在空位，右键或 Esc 放回。"
	b.mouse_default_cursor_shape=Control.CURSOR_MOVE
	if entry: b.set_meta("entry",true)
	# 拖动从图纸或已收纳的原件开始。按住不动仍是普通点击，键盘共用同一个入口。
	var hand:Dictionary={}
	b.gui_input.connect(func(ev:InputEvent):
		if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
			hand.clear()
			if ev.pressed and not ev.double_click: hand.start=ev.position
		elif ev is InputEventMouseMotion and hand:
			if not ev.button_mask&MOUSE_BUTTON_MASK_LEFT:
				hand.clear()
			elif ev.position.distance_to(hand.start)>=10.:
				hand.clear()
				p.set_meta("facility_grip",b.get_global_transform_with_canvas()*ev.position)
				p.command.emit("facility/place:"+id)
				p.remove_meta("facility_grip"))
	b.draw.connect(func():
		if b.is_hovered() or b.has_focus():
			b.draw_line(Vector2(12,b.size.y-3),b.size-Vector2(12,3),T.GOLD,1.7))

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
				p._label("已到货" if ready else "预计%s送到"%Relative.when(u.eta,s.day.day),142,y+43,530,38,T.px(T.CAPTION),T.MINT if ready else T.SOFT)
				if ready: _lift(p,key,u.name+"，已到货",Rect2(40,y,874,84),true)
				continue
			var detail:String=f.state(key,p.s) if u.level>=0 else ""
			var auto:Dictionary=f.auto_info(s,key)
			if auto.get("active",false) and not u.batch:
				detail="自动补货　"+auto.status
			if not u.name.begins_with(C.title(u.plan)) and not u.has("purchase"):
				detail=C.PLANS[u.plan][0]+"　"+detail
			var tray:Dictionary=f.tray(s,key)
			if detail!="": p._label(detail,142,y+43,550,37,T.px(T.CAPTION),T.RUST if tray.get("life",-1) in [0,1] else T.SOFT)
			if u.level<0: _lift(p,key,u.name+"，已收纳",Rect2(40,y,874,84),true)
			else:
				# 手机上的安装簿只列机器的实际房间，不给寻路命令。
				var room:Label=p._label(C.room_name(u.level,u.x),700,y+13,198,56,T.px(19),T.SOFT)
				room.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
				room.set_meta("installed_unit",key)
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

# 用料齐全后，图纸上能拿的就是机器。按实际行数排开，给模型留出整块握持区。
static func _ready_plan(p,key:String,row:Array,description:String)->void:
	const Ink=preload("res://ui/reading.gd")
	var tracked:bool=p.s.facilities.tracked==key
	var px:=T.px(T.LINE_ITEM)
	var lines:=Ink.rows(description.replace("。","。\n"),440,px)
	var leading:=ceili(T.story().get_height(px))+6
	var top:=124+lines.size()*leading
	var stride:=maxi(52,px+25)
	var span:=maxi(407,top+row[3].size()*stride+34)
	p._card(row[0],808,span+(71 if tracked else 0))
	var y:=91+((span-91-272)>>1)
	_model(p,key,1,67,y+14,2.74)
	_lift(p,key,row[0],Rect2(46,y,230,272),true)
	var body:Label=p._label("\n".join(lines),310,100,449,leading*lines.size(),px,T.PAPER)
	Ink.typeset(body,px,leading)
	var sheet:Control=p.card
	var icons:Array=row[3].keys()
	sheet.draw.connect(func():
		for i in icons.size():
			preload("res://ui/icons.gd").stock(sheet,icons[i],Rect2(311,top+i*stride+3,stride-6,stride-6)))
	var n:=0
	for part in row[3]:
		var at:=top+n*stride
		p._label(C.material_name(p.s.inv,part),321+stride,at,260,stride,px,T.SOFT)
		var amount:Label=p._label("× "+str(row[3][part]),652,at,102,stride,px,T.PAPER)
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		n+=1
	if tracked: _button(p,"取消追踪","track:"+key,527,span-10,228)

static func _plan(p,key:String) -> void:
	var f=p.s.facilities
	var row:Array=C.PLANS[key]
	var missing:=Guide.missing_now(p.s,"plan:"+key)
	var owned:bool=f.known.has(key)
	var ready:bool=owned and not missing and not f.roof_station
	var description:String={
		"cabinet":"24 格，最多扩到 32 格。摆在柜台旁可直接售货。",
		"locker":"48 格，最多扩到 60 格。可连柜带货一起搬。",
		"chiller":"16 格，最多扩到 24 格。每晚用 1 点电。",
		"cold_case":"16 格，最多扩到 24 格。柜台旁可售货，每晚用 1 点电。",
		"test_station":"验水每瓶 1 点储能，复查读数免费。",
		"rain":"雨天蓄水，酸雨时关阀。",
		"strain":"雨水滤成原水，不能直接喝。",
		"purifier":"原水滤成瓶装水。做蒸馏水另用 1 张能源券。",
		"distiller":"原水蒸馏，每批用 1 张能源券。",
		"power":"1 块电池制成 1 张能源券，可换 5 点储能。",
	}.get(key,_products(p.s,row[4],440 if ready else 564))
	if ready:
		_ready_plan(p,key,row,description)
		return
	p._card(row[0],862,646)
	_model(p,key,1,80,116,1.52)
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
		var caption:="背包还缺　"+C.list_text(p.s.inv,missing) if missing else ""
		if not step and note!="": caption=note
		if step and not _linked(step):
			caption=step.label
			step={}
		var mount:bool=f.roof_station==2 and key in C.ROOF_PLANS and f.roof_device()==""
		if f.roof_station and not mount and not missing: caption="料齐了，回店就能装。"
		if caption!="": p._paragraph(caption,51,410,759,128,T.px(20),T.RUST if missing else T.MINT)
		if missing or f.tracked==key: _button(p,"取消追踪" if f.tracked==key else "追踪材料","track:"+key,50,546,224)
		if missing: _offer(p,step,361,546,450,true)
		elif mount: _button(p,"安装到引水台","fit:"+key,548,546,263,true)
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
			_lift(p,id,u.name,Rect2(60,118,193,225),true)
			_button(p,"拆除…","remove:"+id,314,330,177)
		else:
			p._label(f.manage_error(p.s,id) if action=="manage" else "已摆放",314,207,400,62,T.px(19),T.SOFT)
		return
	var entry:Array=C.PLANS[u.plan]
	if action=="use" and _needs_local_water(u) and not f.near(p.s,id):
		p._card("走近些再动手。",652,220)
		return
	if action=="use" and u.batch and u.batch.left:
		_running(p,id,u)
		return
	if action=="use" and u.batch.get("line")=="catch":
		_cistern(p,id,u)
		return
	var auto:Dictionary=f.auto_info(p.s,id) if action=="use" else {}
	var running:bool=auto.get("active",false)
	var many:bool=action=="use" and not u.batch and not running and C.lines_for(u.plan,u.tier).size()>4
	var dock:bool=action=="use" and f.production.bakery.accessible(p.s,id)
	p._card(u.name,866,763 if many or dock else 686)
	Slate.hang(p)
	if dock: Dock.entry(p,id,671)
	if auto: _model(p,u.plan,u.tier,98,111,1.32,id)
	else: _model(p,u.plan,u.tier,91,139,1.53,id)
	var type_label:String="" if u.name.begins_with(entry[0]) else entry[0]+"　"
	var tier:="%d 层炉架"%u.tier if u.plan=="stove" else "Lv.%d"%u.tier
	var used:=0
	var status:String=f.state(id,p.s)
	var tray:Dictionary=f.tray(p.s,id)
	if action=="use" and tray:
		p.card.set_meta("tray_quote",{"batch":u.batch,"seen":u.batch.duplicate(true),"tray":tray.duplicate(true)})
	var fresh:bool=action=="use" and not tray.is_empty() and not tray.spoiled and u.batch.line in C.PARALLEL_LINES and tray.out.size()==1
	if not fresh:
		var where:String=C.room_name(u.level,u.x) if action=="manage" or not f.near(p.s,id) else ""
		var detail:String=type_label+tier+("　·　"+where if where!="" else "")
		p._label(detail,261,130,544,52,T.px(21))
	var receipt:Dictionary=p.get_meta("facility_receipt",{})
	var spring:Dictionary=f.spring_offer(p.s,id) if u.plan=="reclaim" and receipt.get("id")!=id else {}
	if spring:
		Jaw.entry(_button(p,"","spring:"+id+":"+spring.part.id,484,236,309))
	elif u.get("return_spring",false) and not u.batch and not running: status+="　·　已装回位簧"
	if auto and (running and u.batch or not running and not u.batch):
		_button(p,"补货牌","auto_open:"+id,40,239,207)
		if running:
			p._label(auto.status,261,239,550,56,T.px(18),T.SOFT)
	if running and not u.batch: status=C.material_name(p.s.inv,C.machine_recipe(u,auto.line).out.keys()[0])+"　·　自动补货"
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
	if not fresh and status!="" and status!="空闲": p._label(status,261,189,550,49,T.px(20),T.RUST if tray.get("life",-1) in [0,1] or receipt.get("life",-1) in [0,1] else T.MINT)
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
			if u.level!=4: _lift(p,id,u.name,Rect2(64,103,155,132) if auto else Rect2(63,127,160,159))
			if used==0:
				if u.level==4: _button(p,"收纳","stow:"+id,541,432,231)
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
		_button(p,"看补货牌","auto_open:"+id,501,578,306,true).set_meta("entry",true)
		if p.s.power.energy<1 and f.available(p.s,{"energy":1}): _energy(p,id,55,578,415)
	elif u.plan=="power" and not u.batch:
		p._label("店内储能　%d 点"%p.s.power.energy,55,325,396,56,T.px(22))
		_energy(p,id,445,325,353)
		_button(p,"电池 ×1　→　能源券 ×%d"%u.tier,"fill:"+id+":power",56,416,742,true)
	elif u.batch:
		var spec:Dictionary=f.output(id)
		var result:=C.list_text(p.s.inv,spec.out)
		if u.batch.lots>1: result+="　·　%d 批齐了"%u.batch.lots
		if not u.batch.left and u.batch.line in C.WATER_LINES: result+="　·　未检测"
		elif not u.batch.left and not tray.get("spoiled",false): result+="　·　品质 %d"%spec.quality
		if fresh: p._paragraph(result,261,113,559,76,T.px(22),T.PAPER)
		else: p._paragraph(result,56,347,756,78,T.px(22),T.PAPER)
		if tray.spoiled:
			p._label("不能再食用、加工或出售。",56,438,742,63,T.px(20),T.RUST)
			_button(p,"仍装入背包","claim:"+id,56,582,273)
			_button(p,"清理托盘…","discard:"+id,530,582,264,true)
		else:
			if u.batch.line=="kits":
				p._label("能修斧头、气枪，也能补焊零件。",261,185,554,52,T.px(18),T.SOFT)
			elif tray.life>0:
				var freshness:="常温再过 %d 夜变质"%tray.life
				if tray.life==1:
					freshness="冷柜里还有空位。" if Guide.cooling_bin(p.s,tray.out.keys()[0])!="" else "放到明早就坏了。"
				p._label(freshness,261 if fresh else 56,185 if fresh else 438,554 if fresh else 744,52,T.px(20),T.RUST if tray.life==1 else T.SOFT)
			if fresh:
				Slate.claim(p,id,spec.out,u.batch.lots,tray.basis)
				return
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
			var duration:="%d 天"%spec.days if spec.days else "即时"
			if line=="catch": duration="雨天"
			var y:=315+84*i
			var row:Button=p._btn("","facility/fill:"+id+":"+line,44,y,776,false,79)
			var inputs:=C.list_text(p.s.inv,spec.need).replace(" ×1","")
			row.accessibility_name=result+"　"+inputs+"　"+duration+("，最多同做 %d 批"%capacity if capacity>1 else "")
			if i==0: row.set_meta("entry",true)
			var product:String=spec.out.keys()[0]
			row.draw.connect(Slate.sample.bind(row,product,Rect2(9,4,70,70),p.quiet_motion))
			p._label(result,139,y,500,47,T.px(22))
			p._label(duration+"　›",646,y,148,47,T.px(18),T.SOFT).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			if inputs!="": p._label(inputs,139,y+45,662,39,T.px(18),T.SOFT)


# 到槽边才看这一槽的水。可以直接装瓶，验完也不会替老雷把水取走。
static func _cistern(p,id:String,u:Dictionary)->void:
	var f=p.s.facilities
	var batch:Dictionary=u.batch
	var measured:bool=batch.proof==3
	var cost:=0 if u.tier==3 or measured else 1
	var width:=1040 if T.large else 924
	var seam:=377 if cost else 300
	p._card(u.name,width,seam+177)
	Slate.hang(p)
	_model(p,u.plan,u.tier,105,145,1.50,id)
	var receipt:Dictionary=f.tray(p.s,id)
	p.card.set_meta("tray_quote",{"batch":batch,"seen":batch.duplicate(true),"tray":receipt.duplicate(true)})
	var volume:="%d / %d mL"%[batch.ml,C.recipe("catch",u.tier).out.rainwater*1000]
	p._label(volume,297,92,width-340,57,T.px(T.ITEM))
	var sample:=batch.duplicate()
	sample.liquid="water"
	var result:=Goods.proof(sample)
	p._label(result,297,148,width-340,53,T.px(T.LINE_ITEM),T.MINT if measured else T.SOFT)
	if not measured:
		var quote:=WaterPower.new()
		quote.prepare(p,id,cost)
		var sensor:="test_rain:%s:%d:%d"%[id,batch.last,batch.ml]
		var test:=_button(p,"验水　耗 1 点" if cost else "自供电验水",sensor,282,214,265)
		test.disabled=quote.energy<cost
		test.accessibility_name="槽里有 %d mL 水。%s。%s"%[batch.ml,test.text,quote.warning()]
		if cost:
			var balance:="储能 %d 点"%quote.energy
			p._label(balance,565,214,width-613,56,T.px(T.LINE_ITEM),T.SOFT)
			var warning:=quote.warning()
			if warning: p._label(warning,49,288,444,57,T.px(T.LINE_ITEM),T.RUST)
			if quote.ticket or quote.energy<cost: _energy(p,id,width-428,289,379,quote.energy<cost)
	p._line(seam)
	var count:int=receipt.out.rainwater
	var span:=321+(count-1)*67
	var take:Button=p._btn("","facility/claim:"+id,width-59-span,seam+19,span,true,124)
	take.set_meta("custom_focus",true)
	take.set_meta("tray",true)
	take.accessibility_name="把这槽水装进背包，%d 瓶。%s。"%[count,result]
	for state in ["hover","pressed"]: take.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	take.draw.connect(func():
		for n in count: Slate.sample(take,"water",Rect2(n*67,9,104,104),p.quiet_motion)
		var hot:=take.is_hovered() or take.has_focus()
		T.text(take,"装 %d 瓶"%count,span-193,62+T.px(8),T.px(T.ACTION),T.FOCUS if hot else T.PAPER,193,HORIZONTAL_ALIGNMENT_CENTER)
		if hot: take.draw_line(Vector2(span-133,96),Vector2(span-60,96),T.FOCUS,1.8,true))

static func _needs_local_water(u:Dictionary)->bool:
	var batch:Dictionary=u.get("batch",{})
	if not batch: return false
	return batch.line=="catch" and not batch.left or batch.line in C.WATER_LINES and u.tier==3 and batch.left==1

# 旧的一次点击绝不能挪到新一批、另一台机器或另一张券上。
static func _settle_water(g,param:String)->bool:
	var p=g.panel
	var id:=param.get_slice(":",1)
	if p.arg!="use:"+id or not WaterPower.allowed(g,param): return false
	if not g.s.facilities.near(g.s,id):
		p.clear()
		return false
	if not p.card.has_meta("water_power"): return false
	var quote:WaterPower=p.card.get_meta("water_power")
	var op:=param.get_slice(":",0)
	var cost:=C.BOOST_COST if op=="boost" else (0 if g.s.facilities.units[id].tier==3 else 1)
	if op=="charge": cost=quote.cost
	var change:=""
	if not quote.same_machine(g.s,id): change="这批水动过了。"
	elif op=="test_rain" and cost==0: return quote.cost==0
	elif not quote.current(g.s,id,cost): change="店里的用电变了。"
	elif op=="charge" and not quote.same_ticket(g.s): change="这张能源券用不了。"
	if change=="": return true
	g.show_page("facilities",p.arg)
	g.toast(change)
	return false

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
	Slate.hang(p)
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
		_button(p,"看补货牌","auto_open:"+id,568,y,265,true).set_meta("entry",true)
	if not boost: return
	p._line(318)
	var quote:=WaterPower.new()
	quote.prepare(p,id,C.BOOST_COST)
	var warning:=quote.warning()
	p._label("储能 %d 点"%quote.energy,53,334,289,50,T.px(T.LINE_ITEM),T.SOFT)
	if warning: p._label(warning,349,334,479,50,T.px(T.LINE_ITEM),T.RUST)
	var action:=_button(p,"耗 %d 点立即完成"%quote.cost,"boost:"+id,471,404,357)
	action.disabled=quote.energy<quote.cost
	action.accessibility_name=title+"。"+action.text+"。"+warning
	if quote.energy<quote.cost or warning and quote.ticket: _energy(p,id,56,404,360,true)

static func _roof(p) -> void:
	var f=p.s.facilities
	p._card("屋顶引水台",876,676)
	Slate.hang(p)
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
	Slate.hang(p)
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
	Slate.hang(p)
	p.card.set_meta("manual_items",_manual_items(p.s,ids,p.get_meta("water_dose",{})))
	var rack:Rack
	if capacity>1 or u.plan=="stove" and not upgrade:
		rack=Rack.new()
		rack.setup(p,id,u,line,lots)
		rack.accepted.connect(func():
			var entry:=_draft_entry(p,ids)
			if entry: entry.grab_focus())
	elif not fixed: _model(p,u.plan,u.tier,76,123,1.03)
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
		var eta:=_completion(p.s,u,line,spec.days)
		if rack:
			var total:Label=p._label(yield_label,385,107,463,66,T.px(T.ITEM),T.PAPER)
			rack.trial.connect(func(n): total.text=C.list_text(p.s.inv,C.machine_recipe(u,key,n).out))
			p._paragraph(eta,385,176,463,75,T.px(T.CAPTION),T.SOFT).add_theme_font_override("font",T.FONT)
		else:
			p._label(yield_label,199,119,643,70,T.px(T.ITEM),T.PAPER)
			p._paragraph(eta,199,190,661,78,T.px(T.CAPTION),T.SOFT).add_theme_font_override("font",T.FONT)
	if not rack: p._line(272)
	if liquid:
		_water(p,id,line,ids,page,spec)
		return
	var n:=0
	for kind in need:
		var present:=[]
		for uid in ids:
			if f.ingredient(p.s.inv.items.get(uid,{}).get("kind",""),need)==kind: present.append(uid)
		if rack: rack.filled=mini(rack.filled,floori(float(present.size()*lots)/need[kind]))
		var slot:=_ingredient(p,kind,261+n*93 if rack else 297+n*71,present.size(),need[kind],true,"",rack,lots)
		_material_slot(p,slot,_accept.bind(p,kind,ids,need[kind],present.size()))
		n+=1
	if need: Bag.new().setup(p,need,ids,page)
	else: p._paragraph("无雨或遇酸雨时自动暂停。",54,349,751,155,T.px(21),T.SOFT)
	var footer:int=p.card.get_child_count()
	var error:String=f.check(p.s,need,ids)
	var notice:=error
	var caution:=""
	if error.begins_with("缺少"):
		var missing:=Guide.missing_now(p.s,p.arg)
		notice="包里还缺　"+C.list_text(p.s.inv,missing) if missing else ""
		if missing: _shortage(p,missing,52,672,440)
		elif (not ids or capacity>1) and _complete(p.s,need,ids):
			_button(p,"配齐原料","select:"+id,52,672,316)
	elif error=="":
		if not upgrade and ids: notice=_cost(p,ids,spec)
		caution=Bag.warning(p.s,ids)
		if caution!="":
			p._label(caution,52,553,801,47,T.px(18),T.RUST)
			if notice!="": p._label(notice,52,606,801,47,T.px(18),T.SOFT)
	if need.has("water") and not need.is_empty() and not ids: notice+=("　" if notice!="" else "")+"可用 500 mL 蒸馏水。"
	if notice!="" and caution=="": p._paragraph(notice,52,565,801,95,T.px(T.CAPTION),T.SOFT).add_theme_font_override("font",T.FONT)
	var action:String={"catch":"打开集雨阀","soup":"熬汤","meal":"做口粮","bread":"烤面包","pack":"分装营养膏","power":"制作能源券","grain":"播种","grape":"播种","leaf":"播种","herbs":"播种","beer":"开始酿造","wine":"开始酿造"}.get(line,"开工")
	var commit:=_button(p,"确认升级" if upgrade else action,"commit:"+id,538,672,312,true)
	commit.disabled=error!=""
	commit.accessibility_description="　".join([caution,notice,"" if upgrade else C.list_text(p.s.inv,spec.out)]).strip_edges()
	if rack:
		# 拖着炉架时没有确认。松手后用新草稿重算成本、留货、缺口。
		for child in p.card.get_children().slice(footer):
			if child is CanvasItem and child.visible:
				rack.trial.connect(func(n): child.visible=n==lots)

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
	if n>1 and basis>0:
		var unit:="%.2f"%(float(basis)/n)
		label+="　·　%s G / 件"%unit.trim_suffix(".00")
	for kind in spec.out:
		if Goods.NIGHTS.has(kind):
			label+=("　·　" if label!="" else "")+"常温 %d 夜变质"%Goods.NIGHTS[kind][0]
			break
	return label

# 实物、所需数量和退料操作对齐。未投料的格子仍是拖入目标。
static func _ingredient(p,kind:String,y:int,amount:int,capacity:int,can_undo:=true,unit:="",rack:Rack=null,lots:=1) -> Button:
	var name:=C.material_name(p.s.inv,kind)
	if kind=="empty_bottle" and unit=="只": name="原瓶或空瓶"
	var amount_text:="%d / %d%s"%[amount,capacity,unit]
	var slot:Button=p._btn("","facility/undo:"+kind,368,y,480,false,85) if rack else _button(p,"","undo:"+kind,52,y,794)
	var undo:=can_undo and amount>0
	slot.accessibility_name=name+"　"+amount_text+("，撤回一份" if undo else "")
	if undo:
		var back:Label=p._label("撤回",761 if rack else 732,y,87 if rack else 103,85 if rack else 56,T.px(18),T.SOFT)
		back.hide()
		slot.focus_entered.connect(back.show)
		slot.focus_exited.connect(back.hide)
	else:
		slot.disabled=true
		slot.mouse_default_cursor_shape=Control.CURSOR_ARROW
	if rack:
		slot.draw.connect(Slate.sample.bind(slot,kind,Rect2(12,5,79,74),p.quiet_motion or slot.disabled))
		p._label(name,472,y,184,85,T.px(20))
		var measure:Label=p._label(amount_text,649,y,100,85,T.px(20),T.MINT if amount==capacity else T.SOFT)
		measure.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		rack.trial.connect(func(n):
			var total:=int(capacity*n/lots)
			measure.text="%d / %d"%[mini(amount,total),total]
			measure.add_theme_color_override("font_color",T.MINT if amount>=total else T.SOFT))
		return slot
	slot.draw.connect(Slate.sample.bind(slot,kind,Rect2(10,-3,66,62),p.quiet_motion or slot.disabled))
	p._label(name,139,y,306,56,T.px(20))
	p._label(amount_text,445,y,238,56,T.px(20),T.MINT if amount==capacity else T.SOFT).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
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
	var caution:=""
	if receipt.error!="":
		var missing:=Guide.missing_now(p.s,p.arg)
		if missing:
			_shortage(p,missing,52,672,440)
			notice="背包还缺　"+C.list_text(p.s.inv,missing)
		elif not ids and Fluid.quote(p.s.inv,line,tier,p.s.facilities.available(p.s,spec.need)).error=="":
			_button(p,"配齐原料","select:"+id,52,672,316)
			notice="成品装回原瓶。"
		elif receipt.error.begins_with("还缺"): notice="待选　"+receipt.error.trim_prefix("还缺 ")
		if receipt.error=="需要能源券 ×1": notice="蒸馏还缺 1 张能源券。"
	if notice=="":
		notice=_cost(p,ids,spec,receipt)
		if receipt.take.keys().any(func(uid):return receipt.take[uid]<p.s.inv.items[uid].ml):
			notice+=("\n" if notice!="" else "")+"剩下的水留在包里。"
		caution=Bag.warning(p.s,ids,true)
		if caution!="": p._label(caution,52,496,801,46,T.px(18),T.RUST)
	p._paragraph(notice,52,548,801,92,T.px(T.CAPTION),T.SOFT).add_theme_font_override("font",T.FONT)
	var commit:=_button(p,{"strain":"过滤雨水","distill":"开始蒸馏","clean":"净化原水"}[line],"commit:"+id,538,672,312,true)
	commit.disabled=receipt.error!=""
	commit.accessibility_description="　".join([caution,notice,C.list_text(p.s.inv,spec.out)]).strip_edges()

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

static func _water_station(p,id:String,page:int)->void:
	var f=p.s.facilities
	if not f.near(p.s,id) or f.units[id].plan!="test_station":
		p._card("到验水台旁再动手。",680,220)
		return
	var table:=WaterStation.new()
	table.lay(p,id,page)
	if table.samples:
		if table.bench.ticket and (not table.selected or table.bench.affected) or table.bench.energy<table.selected.size():
			_energy(p,id,int(table.size.x)-393,568,343,table.bench.warning()!="")
	elif table.bench.ticket: _energy(p,id,472,247,355)

static func view(p,value:String) -> void:
	if p.has_meta("facility_step"): p.remove_meta("facility_step")
	var tab:=value.get_slice(":",0)
	var id:=value.get_slice(":",1)
	var station:bool=tab=="samples" or tab=="use" and p.s.facilities.units.get(id,{}).get("plan")=="test_station"
	if tab in ["fixed","manage","use","samples","fill","remove","discard","auto"]:
		var guard:=RangeCheck.new()
		guard.panel=p
		guard.id=id
		guard.local_only=station or tab=="use" and _needs_local_water(p.s.facilities.units.get(id,{})) or tab in ["fixed","manage","remove"] or tab=="fill" and value.get_slice(":",2)=="upgrade"
		p.add_child(guard)
	elif tab in ["shop","unlocked","plan"]:
		var back_click:=BackClick.new()
		back_click.panel=p
		p.add_child(back_click)
	if tab=="shop" and id=="all": _page(p,tab,int(value.get_slice(":",2)),true)
	elif tab in TABS or tab=="unlocked": _page(p,tab,int(id))
	elif tab=="fixed": _fixed(p,id)
	elif station: _water_station(p,id,int(value.get_slice(":",2)))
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
		Jaw.new().mount(p,offer)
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
			"roof":"二楼外梯通往集雨槽，屋顶可另装 1 台水处理设备。酸雨时暂停。",
			"base":"地下室能摆设备，作物晒不到太阳。\n有了窖藏的地方，外港买家会挑成色更好的回礼。",
			"third":"三楼能并排放几台大机器。晴天楼上种的谷物和葡萄成色更好。",
			"base_plus":"地下室西侧增设工位，可放大型设备。",
			"third_plus":"三楼东侧扩建，可在原工位旁加装大型设备。",
			"yard":"后院可放二级蒸馏机，放不下三级蒸馏机。酸雨时露天种植和水处理暂停。\n后院作堆场，外港买家代付泊位费。",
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

# 装在投料页上的报价，只记录会影响所选原件、成本和留货的状态，移动包内格子仍可用。
static func _manual_items(s,ids:Array,amounts:Dictionary)->Dictionary:
	var offer:={}
	for uid in ids:
		var item:Dictionary=s.inv.items.get(uid,{})
		if item.is_empty(): continue
		var row:=[s.trade.held_for(uid),uid in s.inv.equipped.values(),amounts.get(uid)]
		for k in ["kind","loc","home","q","liquid","ml","capacity","quality","proof","cost","vessel_price","personal","marked","order","order_tags"]:
			row.append(item.get(k))
		offer[uid]=row.duplicate(true)
	return offer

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
	var other:Button
	for b in p._choices:
		if b.disabled or not b.is_visible_in_tree(): continue
		if not other: other=b
		var intent:String=b.get_meta("intent","")
		if intent.begins_with("facility/commit:") or intent.begins_with("facility/select:"): return b
		if intent=="facility/next" and not ids: return b
		if intent.begins_with("facility/slot:") and intent.get_slice(":",1) not in ids:
			if not fallback or fallback.get_meta("intent","").begins_with("facility/undo:"): fallback=b
		elif not fallback and intent.begins_with("facility/undo:"): fallback=b
	if fallback: return fallback
	if other: return other
	# 空槽仍能接住拖入的货。没有材料也无从补料时，只把已有的叉交给键盘。
	for b in p.card.get_children():
		if b is Button and b.get_meta("intent","")=="back":
			p._choices.append(b)
			return b
	return null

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
	if arg.begins_with("fill:") and g.notice.text==RECHECK: g.notice.hide()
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
		"discard": g.show_page("facilities","use:"+id)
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
		"use","manage","fixed","samples":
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
				if g.paused or g.focus_lost or arg not in ["manage:"+id,"use:"+id]: return
				target="manage:"+id+":spring:"+arg.get_slice(":",0)+":"+uid
			else:
				if not arg.begins_with("manage:"+id+":spring:") or uid!=arg.get_slice(":",4): return
				var jaw=g.panel.card
				if g.paused or g.focus_lost or not jaw is Jaw or not jaw.placing: return
				error=f.fit_spring(s,id,jaw.ticket)
				if error!="": back(g)
				target="use:"+id
		"auto_open","auto_set","auto_stop","recipe","bin","write","refuel":
			if not (f.near(s,id) or f.remote(s,id)) or arg.get_slice(":",1)!=id: return
			var info:=Production.info_for(s,arg)
			if not info: return
			if op=="auto_open":
				if arg!="use:"+id: return
				target=Production.draft(id,info)
			elif arg!=Production.draft(id,info): return
			elif not g.panel.card.has_meta("production_offer") or g.panel.card.editing(): return
			elif op=="write":
				if not info.active and info.reason=="": g.panel.card.write()
				return
			elif op=="auto_stop":
				if not info.active: return
				if g.panel.card.get_meta("production_offer")!=info:
					g.show_page("facilities",arg)
					g.toast("托盘上的货变了。")
					return
				error=f.auto_stop(s,id)
				target="use:"+id
			elif info.active: return
			elif op=="auto_set":
				if not info.target or info.issue!="": return
				if info.reason!="":
					g.show_page("facilities",arg)
					return
				if g.panel.card.get_meta("production_offer",{})!=info:
					g.show_page("facilities",arg)
					g.toast("柜存或电量变了，请再看一眼用料。")
					return
				error=f.auto_set(s,id,info.line,info.target,info.bin,info.refuel)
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
			if not _settle_water(g,param): return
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
			else: return
		"redeem":
			if arg!="plan:"+id: return
			error=f.redeem(s,id)
		"test_rain":
			if not _settle_water(g,param): return
			error=f.test_rain(s,id,int(param.get_slice(":",2)),int(param.get_slice(":",3)))
		"charge","priority","sample","sample_page","sample_box","samples","verify":
			if arg.get_slice(":",1)!=id or not g.panel.card: return
			var station:WaterStation=g.panel.card.get_meta("water_table",null) if g.panel.card.has_meta("water_table") else null
			if station:
				if not station.act(g,param): return
				if op=="samples": target=param
			elif op in ["charge","priority"] and arg.get_slice(":",0) in ["use","manage"]:
				if not f.near(s,id) and not f.remote(s,id): return
				var unit:Dictionary=f.units[id]
				if op=="charge":
					if unit.plan=="test_station" or unit.plan in C.ROOF_PLANS and not WaterPower.allowed(g,param): return
					if arg=="use:"+id and (g.panel.card.has_meta("water_power") or _needs_local_water(unit)):
						if not _settle_water(g,param): return
						error=f.charge(s,id,g.panel.card.get_meta("water_power").ticket.id)
					else:
						var coupons:Array=f.available(s,{"energy":1})
						error=f.charge(s,id,coupons[0] if coupons else "")
				elif unit.plan in C.COLD:
					var index:=1
					for key in f.chillers():
						f.units[key].priority=index
						index+=1
					unit.priority=0
			else: return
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
			if g.paused or g.focus_lost or not Access.offered(g.panel,"facility/"+param): return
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
					if g.panel.has_meta("facility_grip") and g.layout.visible:
						g.layout.grab(g.layout.get_global_transform_with_canvas().affine_inverse()*g.panel.get_meta("facility_grip"),true)
						return
					# 从升级页移机时，先预览一处放得下新机身的位置，仍由玩家决定落点。
					if arg=="fill:"+id+":upgrade" and g.layout.visible and f.units.has(id):
						var unit:Dictionary=f.units[id]
						for n in g.layout.sites.size():
							var at:Vector2i=g.layout.sites[n]
							if f.blocked(s,at.x,at.y,unit.dir,id,unit.tier+1)=="":
								g.layout.cycle(n-g.layout.current)
								break
				return
		"name": error=f.rename_unit(s,id,g.panel.card.get_node("UnitName").text)
		"stow","destroy":
			if op=="stow" and (arg!="manage:"+id or not Access.offered(g.panel,"facility/"+param)): return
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
			var rack:=g.panel.card.get_node_or_null("BatchRack") as Rack
			if rack and rack.dragging(): return
			if op=="lots":
				if key!=id or line not in C.PARALLEL_LINES: return
				lots=int(param.get_slice(":",2))
				if lots==Guide.draft_lots(arg): return
				if not rack or not rack.is_visible_in_tree() or rack.disabled or rack.proposed!=lots: return
			if lots<1 or lots>C.lot_capacity(u,line): return
			var req:Dictionary=C.upgrade_cost(u.plan,u.tier) if line=="upgrade" else C.machine_recipe(u,line,lots).need
			if op=="commit":
				if key!=id or not Access.offered(g.panel,"facility/"+param): return
				var before:Dictionary=g.panel.card.get_meta("manual_items",{})
				var current:=_manual_items(s,ids,amounts)
				var kept:=ids.filter(func(uid): return current.has(uid) and current[uid]==before.get(uid))
				if kept.size()!=ids.size():
					_recover_draft(g,key,line,req,kept,amounts,page,lots)
					g.toast(RECHECK)
					return
			if op=="lots":
				# 扩批仍只认原先点过的料，缩批撤回超量的部分。确认前物品都留在包里。
				_recover_draft(g,key,line,req,ids,amounts,page,lots)
				for b in g.panel._choices:
					if b.get_meta("intent","")=="facility/rack:"+id: b.grab_focus()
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
			if _needs_local_water(f.units[id]) and not f.near(s,id): return
			var receipt:Dictionary=f.tray(s,id)
			var offer:Dictionary=g.panel.card.get_meta("tray_quote",{})
			var live:Dictionary=f.units[id].batch
			if not receipt or not offer or not is_same(live,offer.batch) or live!=offer.seen or receipt!=offer.tray:
				g.show_page("facilities",arg)
				g.toast("托盘里的货变了，再看看。")
				return
			receipt.merge({"id":id,"line":live.line})
			error=f.claim(s,id)
			if error=="": g.panel.set_meta("facility_receipt",receipt)
		_: return
	if error!="":
		g.toast(error)
		return
	if op in ["slot","select","dose"] and g.notice.text==RECHECK: g.notice.hide()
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
