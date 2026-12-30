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
	_check_tree(view,node)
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
	views+=1

func _anchors(node:Node,ids:Array)->void:
	const VOYAGE_TABS=preload("res://ui/coastal.gd").TABS
	var prior:=root.gui_get_focus_owner()
	for id in ids:
		var matches:=node.get_children().filter(func(b):
			if b.get_meta("intent","")!=id or not b.is_visible_in_tree(): return false
			return not id.begins_with("voyage/") or b.text==VOYAGE_TABS[id.get_slice("/",1)])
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
	var edge:=-1.0
	var count:=0
	for b in controls.get_children():
		var id:String=b.get_meta("intent","")
		if not id.begins_with("buy:"): continue
		var price:Label=b.get_child(0)
		if edge<0: edge=price.get_global_rect().end.x
		var title_width:=T.FONT.get_string_size(b.text,0,-1,T.px(T.LINE_ITEM)).x
		check(title_width+20<price.position.x and price.get_global_rect().end.x==edge,"售价右对齐，不盖住货名")
		check(price.text==T.money(s.records.PRICE[id.get_slice(":",1)]) and price.text in b.accessibility_name,"实付与朗读一致")
		count+=1
	check(count==s.records.PRICE.size(),"旧货商全单报价")

func _record()->void:
	var d:Record=g.record_desk
	var cash:int=s.day.cash
	var bag:Dictionary=s.inv.dump()
	d.open()
	d.set_process(false)
	check(d.visible and d.page=="deck","在同一台实物唱机前")
	const TABS:=["shop","deck","trial","close"]
	_anchors(d.controls,TABS)
	await _sample("deck",d.controls,true)
	for action in ["shop","deck","lid","cover","disc","trial","trial:1","manual","deck"]:
		check(action in d.allowed,"找不到唱机操作 "+action)
		if action not in d.allowed: continue
		d._act(action)
		_anchors(d.controls,TABS)
		if action=="shop":
			await _sample("shop",d.controls,true)
			_shop_rows(d.controls)
		if action=="disc": await _sample("plate",d.controls,true)
		if action=="trial:1":
			d.step=d.inputs.size()
			d._refresh()
			await _sample("trial",d.controls,true)
		if action=="manual": await _sample("manual",d.controls,true)
		if action=="deck": await _sample("revisit",d.controls,true)
	key(KEY_ESCAPE)
	check(not d.visible and s.day.cash==cash and s.inv.dump()==bag,"切页和取消不花钱、不装配、不换货")
	d.set_process(true)

func _business()->void:
	# 在柜台拿起运单。两次换页都走真实按钮，不改变托运结果。
	const LINKS:=["voyage/local","voyage/sea","voyage/flags"]
	var cash:int=s.day.cash
	check(preload("res://tests/shop_gesture.gd").open_book(g,KEY_V),"翻阅理货台上的运单")
	for tab in ["sea","flags","local","sea"]:
		hit("voyage/"+tab)
		_anchors(g.panel.card,LINKS)
		await _sample(tab,g.panel.card,true)
	g.panel.clear()
	check(s.day.cash==cash and s.coast.voyage.is_empty(),"只翻航图，不发船")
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
	for kind in ["turntable","disc_night","disc_boat"]: s.records.buy(s,kind)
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
	check(views==SIZES.size()*17 and seen>500,"覆盖所有指定页面")
	g.queue_free()
	await process_frame
	print("Typography ",checks," checks, ",views," views, ",seen," text nodes, ",errors," failed")
	quit(int(errors>0))
