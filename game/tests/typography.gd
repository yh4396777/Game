extends "res://tests/coastal.gd"
## 同一进度、同一批货。入口→下一页→返回，再换字号、墨色，不替玩家交易。
const T=preload("res://ui/theme.gd")
const Record=preload("res://ui/record_desk.gd")
const Wheel=preload("res://ui/field_wheel.gd")
const ORDER={"name":"邮局","id":"letters","kind":"cloth","min_q":60,"qty":2,"deposit":12,"total":72,"due":3}
const SIZES=["normal","ink","large","large-ink"]
var mode:=""
var normal:={}
var positions:={}
var seen:=0
var views:=0
var sampled:={}
var frames:={}
var outfit:=""
var _out:=""

func _type(node)->Array:
	var face:Font=node.get_theme_font("font")
	return [node.get_theme_font_size("font_size"),face.get_instance_id(),node.get_global_transform().get_scale()]

func _check_tree(view:String,node:Node)->void:
	for child in node.get_children():
		if child.is_queued_for_deletion() or not child is CanvasItem or not child.is_visible_in_tree(): continue
		if (child is Button or child is Label) and not child.text.is_empty():
			var face:Font=child.get_theme_font("font")
			var spec:=_type(child)
			var stamp:String=view+"/"+child.get_class()+"/"+str(child.get_meta("intent",""))+"/"+child.text
			if mode=="normal": normal[stamp]=spec
			else:
				check(normal.has(stamp),mode+" 与常规档文字不一致 "+stamp)
				if normal.has(stamp):
					var original:Array=normal[stamp]
					check(spec==[T.px(original[0]),original[1],original[2]],mode+" 同一位置放大一次且只换字号 "+stamp)
			var r:Rect2=child.get_global_rect()
			check(Rect2(-1,-1,1602,902).encloses(r),mode+" 超出屏幕 "+stamp)
			var h:=face.get_height(spec[0])
			if child is Label and child.autowrap_mode!=TextServer.AUTOWRAP_OFF:
				check(child.get_line_count()*h<=r.size.y+3,mode+" 多行溢出 "+stamp)
			else:
				var dims:=face.get_multiline_string_size(child.text,HORIZONTAL_ALIGNMENT_LEFT,-1,spec[0])
				check(dims.x<=r.size.x+1 and dims.y<=r.size.y+3,mode+" 文字溢出 "+stamp)
			seen+=1
		_check_tree(view,child)

func _sample(view:String,node:Node,buttons:=false)->void:
	check(node!=null,mode+" 丢失界面 "+view)
	if not node: return
	await process_frame
	var initial:=seen
	var leak:=preload("res://tests/visible_copy.gd").leak(node)
	check(leak.is_empty(),mode+" "+view+" 可见内容和朗读 "+leak)
	_check_tree(view,node)
	if g.record_desk.visible and node==g.record_desk.controls and g.record_desk.page=="deck":
		var surface=g.record_desk.surface
		check(surface.jackets.size()==2,"同一张桌上的两张片套")
		for id in surface.jackets:
			var label:Dictionary=surface.sleeve_text(id)
			var rect:Rect2=label.at
			var face:Font=label.face
			var wh:=face.get_string_size(label.body,0,-1,label.px)
			check(label.px==T.px(T.LINE_ITEM) and face==T.story(),"唱片套同字形同字号")
			check(wh.x<=rect.size.x and wh.y<=rect.size.y and Rect2(0,0,1600,900).encloses(rect),"手绘片套下的片名不越界")
			for r in surface.jackets.values(): check(not r.intersects(rect),"实物不压片名")
			seen+=1
	if g.record_desk.visible and node==g.record_desk.controls and g.record_desk.page=="mix":
		var mix=g.record_desk.surface
		check(mix.cards.size()==2 and mix._order==g.record_desk.draft,mode+" 只摆两张实际拥有的唱片")
		for key in ["slot:0","slot:1","gear"]:
			var nameplate:String=mix.label_for(key)
			check(nameplate!="" and T.story().get_string_size(nameplate,0,-1,T.px(T.BODY)).x<=336,mode+" 配片和随身物原字级完整显示 "+nameplate)
			seen+=1
		var switch:Button=mix.buttons.get("accept")
		check(switch!=null and switch.text=="" and not switch.accessibility_description.is_empty(),mode+" 实物拨杆保留读屏，不用屏幕按钮")
		if switch:
			var ink:=T.FONT.get_string_size(switch.accessibility_name,0,-1,T.px(T.LINE_ITEM))
			check(ink.x<=mix.BRIDGE.size.x and mix.BRIDGE.encloses(switch.get_rect()),mode+" 落闸就地提示不出界")
			seen+=1
	if buttons:
		var rects:=[]
		for child in node.get_children():
			if not child is Button or not child.visible: continue
			for other in rects:
				check(not child.get_rect().intersects(other.get_rect()),view+" 操作重叠 "+child.text+"/"+other.text)
			rects.append(child)
	if live:
		for n in 3: await process_frame
		await RenderingServer.frame_post_draw
		var file:=mode+"-"+view
		frames[file]=frames.get(file,0)+1
		if frames[file]>1: file+="-"+str(frames[file])
		check(root.get_texture().get_image().save_png(_out.path_join(file+".png"))==OK,view)
	# 逐机位比较实际文字量，避免用多添按钮凑出最低数量。
	if not sampled.has(mode): sampled[mode]={}
	if not sampled[mode].has(view): sampled[mode][view]=[]
	sampled[mode][view].append(seen-initial)
	views+=1

func _anchors(node:Node,ids:Array)->void:
	var prior:=root.gui_get_focus_owner()
	for id in ids:
		var matches:=node.get_children().filter(func(b):
			return b.get_meta("intent","")==id and b.is_visible_in_tree())
		check(matches.size()==1,mode+" 页签不唯一 "+id)
		if matches.is_empty(): continue
		var b:Button=matches[0]
		var current:=[_type(b),b.get_global_rect(),b.alignment]
		if not positions.has(id): positions[id]=current
		check(current==positions[id],mode+" 切页后字号、字体或对齐改变 "+id)
		b.grab_focus()
		check(current==[_type(b),b.get_global_rect(),b.alignment],mode+" 聚焦改变字号 "+id)
	if is_instance_valid(prior): prior.grab_focus()

func _shop_rows(controls:Node)->void:
	for b in controls.get_children():
		var id:String=b.get_meta("intent","")
		check(not id.begins_with("buy:") and not id.begins_with("trade:"),"没见来客时工坊不能直接买卖")

func _record()->void:
	var d:Record=g.record_desk
	var cash:int=s.day.cash
	var bag:Dictionary=s.inv.dump()
	var level:int=s.level
	var feet:Vector2=s.feet
	s.level=2
	s.feet=Vector2(820,465)
	d.open()
	d.set_process(false)
	check(d.visible and d.page=="deck","在同一台实物唱机前")
	const TABS:=["shop","deck","mix","close"]
	_anchors(d.controls,TABS)
	await _sample("deck",d.controls,true)
	for action in ["shop","deck","lid","cover","disc","mix","reverse","deck"]:
		check(action in d.allowed,"找不到唱机操作 "+action)
		if action not in d.allowed: continue
		d._act(action)
		_anchors(d.controls,TABS)
		if action=="shop":
			await _sample("shop",d.controls,true)
			_shop_rows(d.controls)
		if action=="disc": await _sample("plate",d.controls,true)
		if action in ["mix","reverse"]: await _sample(action,d.controls,true)
		if action=="deck": await _sample("revisit",d.controls,true)
	key(KEY_ESCAPE)
	check(not d.visible and s.day.cash==cash and s.inv.dump()==bag,"切页和取消不花钱、不装配、不换货")
	d.set_process(true)
	s.level=level
	s.feet=feet
	g._sync(true)

func _business()->void:
	var cash:int=s.day.cash
	var original:Dictionary=s.inv.items.duplicate(true)
	var goods:String=s.inv.add("cell","bag",72,"灯塔备件")
	if not Trip.visit(g,"L"):
		check(false,"实船去灯塔 "+str([mode,s.day.shop,s.feet,s.level,g.world.nearby(),s.coast.dock_open(s),g.panel.page,g.focus_lost,g.paused,g.world.stair,g.world.goal]))
		return
	await _sample("quay",g.panel.card)
	check(Trip.meet(g),"上岸见人")
	var table=g.panel.card.trade
	await _sample("talk",g.panel.card)
	check(Trip.offer(g,goods),"当面报价")
	await _sample("quote",g.panel.card)
	for line in table.Read.speech(table._talk,T.px(T.SPEECH)):
		check(T.story().get_string_size(line,0,-1,T.px(T.SPEECH)).x<=table.Band.WIDTH,"栈桥对白边界")
	check(table.box("cash").end.y<=table.Band.top(2),"实物不压底部对白")
	key(KEY_ESCAPE)
	await _sample("retract",g.panel.card)
	key(KEY_ESCAPE)
	check(Trip.visit(g,""),"原船返港")
	s.inv.remove(goods)
	check(s.day.cash==cash and not s.coast.voyage and s.inv.items==original,"只询价，原货带回")
	s.market.orders={ORDER.id:ORDER.duplicate(true)}
	g.show_page("market","counter:"+ORDER.id)
	hit("market/tags:"+ORDER.id)
	await _sample("tag",g.panel.card)
	var caption:String=s.inv.info("cloth").name
	var row:Array=g.panel.card.get_children().filter(func(c):return c is Label and c.text==caption)
	check(row.size()>=2,mode+" 同两件布")
	if row.size()>=2:
		var style:=_type(row[0])
		hit("order_item/"+outfit)
		await _sample("tagged",g.panel.card)
		for label in g.panel.card.get_children():
			if label is Label and label.text==caption: check(_type(label)==style,"标记后物名换字号")
		hit("order_item/"+outfit)
		check(s.market.locked(s,s.market.orders[ORDER.id]).is_empty(),"取消标记恢复原货")
	key(KEY_ESCAPE)
	check(g.panel.arg=="counter","返回原柜台")
	g.panel.clear()
	s.market.orders={}

func _archive()->void:
	# 本版没有独立缺货页和手动槽入口。用原有复查夹具做布局回归，不给试玩开放新菜单。
	var m=s.market
	var modern:bool=s.flow.modern
	var history:Array=m.history
	var targets:Dictionary=m.targets
	s.flow.modern=false
	m.history=[{"cloth:60":1,"cloth:45":1,"cloth:1":1,"raw:1":1,"lamp:1":1,"metal:1":2,"wire:1":2,"tin:1":2,"watch:1":1}]
	m.targets={}
	g.show_page("market","gaps")
	const GAP:=["market/gaps:0:1","market/gaps:0:0"]
	_anchors(g.panel.card,GAP)
	await _sample("stock",g.panel.card,true)
	hit(GAP[0])
	_anchors(g.panel.card,GAP)
	await _sample("ready",g.panel.card,true)
	hit(GAP[1])
	_anchors(g.panel.card,GAP)
	g.panel.clear()
	m.history=history
	m.targets=targets
	g.show_page("slots")
	await _sample("slots",g.panel.card,true)
	g.panel.clear()
	s.flow.modern=modern

func _wheel()->void:
	# 拿真实改装件和耐久上限做长编号压力样本，不给游戏库存加十二件武器。
	var w:Wheel=g.field_wheel
	for n in [0,1]:
		var kind:String=Wheel.KINDS[n]
		for tune in Wheel.Gear.Mods.OPTIONS[kind]:
			w.choices[n].resize(12)
			w.choices[n].fill({"kind":kind,"tune":tune})
			w.index[n]=11
			w._preview(g,n)
			var lines:=w.inscriptions()
			check(lines.size()==4 and lines[0].px==T.px(T.LINE_ITEM),"轮换编号、改装件和耐久独立排版")
			if lines.size()!=4: continue
			check(lines[1].text=="12/12" and lines[2].text==Wheel.Gear.Mods.PARTS[tune].name,"随装备轮换铭文")
			for line in lines:
				check(T.FONT.get_string_size(line.text,0,-1,line.px).x<=line.width,"快选字面宽度 "+line.text)
	w.selected=1
	w.show()
	w.queue_redraw()
	await _sample("wheel",w)
	w._preview(g,2)
	check(w.inscriptions().size()==1 and w.inscriptions()[0].px==T.px(T.LINE_ITEM),"空手不残留改装和轮换编号")
	w.cancel()

func run()->void:
	live=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	if live:
		_out=OS.get_environment("FOG_TRAIL_SHOTS")
		if _out.is_empty(): _out=OS.get_environment("APPDATA").path_join("typography")
		DirAccess.make_dir_recursive_absolute(_out)
	g=Game.new()
	g.sandbox=true
	root.add_child(g)
	g.set_process(false)
	g.command("new")
	g.focus_lost=false
	s=g.s
	s.flow.stage="trading"
	s.flow.rank=7
	s.market.flags.shop_rank=7
	s.flow.flags.sale_days=1
	s.inv.opening_kit=false
	s.day.cash=3600
	fresh(2)
	s.level=1
	s.feet=Vector2(674,615)
	for kind in ["turntable","disc_night","disc_boat"]: s.inv.add(kind,"bag",72,"旧藏")
	s.records.changed(s)
	s.inv.add("flashlight","bag",70,"店里")
	outfit=s.inv.add("cloth","shelf",70,"店里")
	s.inv.add("cloth","shelf",70,"店里")
	for n in 4: s.inv.add("tin","shelf",70,"店里")
	for id in SIZES:
		mode=id
		positions.clear()
		g._apply_access({"large":id.begins_with("large"),"ink":id.ends_with("ink"),"show_keys":false,"quiet_motion":true})
		g.panel.instant=true
		g.world.markers=false
		g.notice.hide()
		g._sync(true)
		await _record()
		await _business()
		await _archive()
		await _wheel()
	var views_by_name:=["deck","shop","revisit","plate","mix","reverse","quay","talk","quote","retract","tag","tagged","stock","ready","slots","wheel"]
	check(views==SIZES.size()*17,"四档各十六个位置和第二次返回唱机")
	for style in SIZES:
		check(sampled[style].has_all(views_by_name) and sampled[style].get("revisit",[]).size()==2,style+" 入口、各页、复访齐全")
		check(sampled[style]==sampled.normal,style+" 同一进度没有被遮住或丢失的整行")
	g.queue_free()
	await process_frame
	print("Typography ",checks," checks, ",views," views, ",seen," text nodes, ",errors," failed")
	quit(int(errors>0))
