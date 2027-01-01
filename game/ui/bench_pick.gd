extends Control
## 共用台面。票据只属于当前摊开的这一张纸，拎起时物件仍在原柜。
const A=preload("res://ui/bench_draw.gd")
const T=preload("res://ui/theme.gd")
const C=preload("res://ui/charcoal.gd")
const Craft=preload("res://shop/handcraft.gd")
const Stock=preload("res://core/stock_text.gd")
const Icons=preload("res://ui/icons.gd")
const Tools=preload("res://art/bench_utensils.png")
const Blotter=preload("res://art/bench_blotter.png")
const TOOL:={"shears":0,"sew":1,"pliers":2,"iron":3}
const INK:=Color("192123")
const GHOST:=Color("303b3a")
const RUST:=Color("6d2923")
const BLUE:=Color("143e48")
var host
var sheet:=Rect2()
var pieces:Array[Button]=[]
var actions:Array[Button]=[]
var picks:Dictionary={}
var grip:Button
var over:Button
var previous:Control
var point:=Vector2.ZERO
var start:=Vector2.ZERO
var offset:=Vector2.ZERO
var moved:=false
var marks:=Node2D.new()
var lift:=Node2D.new()

static func consume(p)->Dictionary:
	var packet:Dictionary=p.get_meta("bench_next",{})
	if not packet: return {}
	p.remove_meta("bench_next")
	if packet.arg!=p.arg or packet.day!=p.s.day.day: return {}
	return packet.picks

func install(p,rect:Rect2,chosen:Dictionary)->void:
	name="BenchPicks"
	host=p
	sheet=rect
	picks=chosen
	size=host.card.size
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	host.card.add_child(self)
	host.card.set_meta("bench_picks",chosen)
	# 纸上的划线与缺件轮廓在纸之上、选料和工具之下。
	add_child(marks)
	add_child(lift)
	lift.z_index=8
	lift.draw.connect(_hand)

func _draw()->void:
	var paper:=Color(1.12,1.13,1.09) if host.deep_ink else Color(.965,.99,.945)
	for gap in [17.,9.,4.,1.]:
		draw_texture_rect(Blotter,Rect2(sheet.position+Vector2(.52,1.)*gap,sheet.size),false,Color("00060852"))
	draw_texture_rect(Blotter,sheet,false,paper)

func note(body:String,box:Rect2,px:=20,color:=INK,align:=HORIZONTAL_ALIGNMENT_LEFT,title:=false)->Label:
	var l:=T.label(host.card,body,box,T.px(px),color,align)
	l.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	l.add_theme_font_override("font",T.story() if title else T.print_face())
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.set_meta("reading_area",box)
	return l

func rule(a:Vector2,b:Vector2)->void:
	marks.draw.connect(func():C.line(marks,a,b,Color(INK,.35)))

static func where(inv,it:Dictionary)->String:
	var loc:String=it.loc
	if inv.is_bin(loc): return inv.bin_name(loc)
	return {"bag":"背包","store":"仓库","shelf":"主陈列柜"}.get(loc,"库存")

static func job(kind:String)->String:
	if kind=="patch": return "shears"
	if kind in ["gloves","raincoat","boots","packaging","spare_filter"]: return "sew"
	return "iron" if kind in ["flashlight","field_dynamo"] else "pliers"

static func art(c:CanvasItem,kind:String,box:Rect2,tint:=Color.WHITE,hero:=false)->void:
	if TOOL.has(kind):
		var side:=Tools.get_size()*.5
		var idx:int=TOOL[kind]
		c.draw_texture_rect_region(Tools,box,Rect2(Vector2(idx%2,idx/2)*side,side),tint)
	elif kind in ["kit","patch","tin","flashlight","spare_filter","gloves","raincoat","boots"]:
		if hero: Icons.stock(c,kind,box,tint)
		else: Icons._figure(c,kind,box,tint,false,0)
	else: A.on_table(c,kind,box,tint,hero)

func _flat(b:Button)->void:
	b.set_meta("custom_focus",true)
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal","hover","hover_pressed","pressed","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())

func _hot(b:Button)->bool:
	return not b.disabled and (b==over if grip else b.is_hovered() or b.has_focus())

func _object(b:Button,kind:String,box:Rect2,copies:=1)->void:
	b.set_meta("bench_picture",kind)
	b.set_meta("bench_area",box)
	b.draw.connect(func():
		var hot:=_hot(b)
		var area:=box
		var held:=grip==b and moved
		if hot and not host.quiet_motion: area.position.y-=4.
		for n in range(mini(2,copies-1),0,-1):
			var tucked:=Rect2(box.position+Vector2(6,-5)*n,box.size)
			art(b,kind,tucked,Color(.67,.66,.63,.76))
		if not held:
			art(b,kind,Rect2(area.position+Vector2(4,8 if hot else 4),area.size),Color("08151975"))
		art(b,kind,area,Color(1.,1.,1.,.18 if held else 1.))
		if hot or held:
			var y:=b.size.y-4.
			var tone:=Color(BLUE,.85)
			C.line(b,Vector2(9,y),Vector2(b.size.x-12,y-1.),tone,2.)
			if b==over:
				C.line(b,Vector2(22,y-5),Vector2(b.size.x-5,y-5),tone,1.3))

func reopen(arg:String,selected:Dictionary=picks,focus:="")->void:
	if not _current(): return
	host.set_meta("bench_next",{"arg":arg,"day":host.s.day.day,"picks":selected.duplicate(),"focus":focus})
	host.command.emit("desk/"+arg)
	if host.has_meta("bench_next"): host.remove_meta("bench_next")

func leaf(arg:String,rect:Rect2,description:String,title:="",selected:Dictionary=picks)->Button:
	var b:=T.button(host.card,title,rect,reopen.bind(arg,selected),false,T.px(19))
	b.set_meta("intent","desk/"+arg)
	b.accessibility_name=description
	b.focus_entered.connect(host._focus_tick)
	b.mouse_entered.connect(host._hover.bind(b))
	host._choices.append(b)
	return b

func _switch(b:Button,direction:=1)->void:
	var ids:Array=b.get_meta("lots",[])
	if ids.size()<2 or not _current(): return
	var part:String=b.get_meta("part")
	var next:=picks.duplicate()
	next[part]=ids[posmod(ids.find(picks.get(part,""))+direction,ids.size())]
	if host.sound: host.sound.cue("rub")
	reopen(host.arg,next,part)

func trace(spare:String,rect:Rect2)->void:
	var foot:=note(spare,rect,18,GHOST,HORIZONTAL_ALIGNMENT_CENTER)
	var update:=func():
		var match_item:Button
		for b in pieces:
			if b.is_hovered():
				match_item=b
				break
			if b.has_focus(): match_item=b
		foot.text=match_item.get_meta("source",spare) if match_item else spare
	for b in pieces:
		b.focus_entered.connect(update)
		b.focus_exited.connect(update)
		b.mouse_entered.connect(update)
		b.mouse_exited.connect(update)
	update.call()

func material(it:Dictionary,box:Rect2,compact:=false)->Button:
	var part:String=it.kind
	var options:=Craft.options(host.s,part)
	var many:=options.size()>1
	var title:String=host.s.inv.info(part).name
	var origin:=where(host.s.inv,it)
	picks[part]=it.id
	var ids:=options.map(func(row):return row.id)
	var b:=T.button(host.card,"",box,func():pass)
	_flat(b)
	b.name="Material_"+part
	b.set_meta("lots",ids)
	b.set_meta("part",part)
	b.set_meta("intent","material/"+part)
	var number:="" if not many else "%d / %d"%[ids.find(it.id)+1,ids.size()]
	var provenance:=Stock.source(it.origin)
	var from:=title+"　·　"+origin
	if provenance not in ["",origin]: from+="　·　"+provenance
	b.set_meta("source",from)
	b.accessibility_name=from+"，品质 %d"%it.q
	if many:
		b.accessibility_description="换一件"+title+"，现选第 %d 件，共 %d 件。"%[ids.find(it.id)+1,ids.size()]
		b.pressed.connect(_switch.bind(b))
		host._choices.append(b)
	else:
		b.focus_mode=Control.FOCUS_NONE
		b.mouse_default_cursor_shape=Control.CURSOR_MOVE
	pieces.append(b)
	if compact:
		_object(b,C.study(it),Rect2(5,6,79,79),ids.size())
		note(title+("  ›" if many else ""),Rect2(box.position+Vector2(109,0),Vector2(207,52)),21,BLUE if many else INK)
		note(origin,Rect2(box.position+Vector2(109,47),Vector2(box.size.x-(215 if many else 120),46)),18,GHOST)
		note("品质 %d"%it.q,Rect2(box.end.x-145,box.position.y+1,140,51),18,GHOST,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var side:=minf(box.size.y-89.,box.size.x-48.)
		_object(b,C.study(it),Rect2((box.size.x-side)*.5-3,7,side,side),ids.size())
		var line:=box.end.y-86.
		note(title+("  ›" if many else ""),Rect2(box.position.x,line-5,box.size.x,49),21,BLUE if many else INK,HORIZONTAL_ALIGNMENT_CENTER)
		var place:="主柜" if it.loc=="shelf" else origin
		if place.length()>3 and box.size.x<380: place="副柜"
		note(place+" · 品质 %d"%it.q,Rect2(box.position.x,line+39,box.size.x,44),18,GHOST,HORIZONTAL_ALIGNMENT_CENTER)
	if many:
		var count_rect:=Rect2(box.end.x-100,box.position.y+2,96,43)
		if compact: count_rect=Rect2(box.end.x-95,box.position.y+43,91,43)
		note(number,count_rect,17,BLUE,HORIZONTAL_ALIGNMENT_RIGHT)
	return b

func source(b:Button,kind:String)->void:
	_flat(b)
	b.mouse_default_cursor_shape=Control.CURSOR_MOVE
	pieces.append(b)
	b.set_meta("bench_picture",kind)
	b.set_meta("bench_area",Rect2(0,0,192,192))
	b.draw.connect(func():
		var rect:=Rect2(Vector2.ZERO,b.size)
		if not host.quiet_motion and _hot(b): rect.position.y-=4
		art(b,kind,rect,Color(1.,1.,1.,.25 if grip==b and moved else 1.),true)
		if _hot(b):
			C.line(b,Vector2(92,b.size.y-2),Vector2(b.size.x-92,b.size.y-4),T.SOFT,2.))

func destination(b:Button,kind:String)->void:
	_flat(b)
	actions.append(b)
	var side:=minf(109.,b.size.y-15)
	var icon:=Rect2(9,(b.size.y-side)*.5,side,side)
	b.set_meta("aim",icon.get_center())
	_object(b,kind,icon)
	b.draw.connect(func():
		if not _hot(b): C.line(b,Vector2(9,b.size.y-4),b.size-Vector2(11,4),Color(INK,.27),1.2))

func tool(op:String,kind:String,caption:String,rect:Rect2)->Button:
	var b:Button=host._btn("",op,rect.position.x,rect.position.y,rect.size.x,false,rect.size.y)
	b.name="BenchTool"
	_flat(b)
	var side:=minf(rect.size.x-24.,rect.size.y-78.)
	_object(b,kind,Rect2((rect.size.x-side)*.5,4,side,side))
	var title:=note(caption,Rect2(rect.position.x,rect.end.y-65,rect.size.x,57),22,BLUE,HORIZONTAL_ALIGNMENT_CENTER,true)
	title.add_theme_font_override("font",T.story())
	b.accessibility_name=caption
	b.accessibility_description="消耗台上所选的原件。"
	b.mouse_default_cursor_shape=Control.CURSOR_MOVE
	actions.append(b)
	return b

func _current()->bool:
	if not is_inside_tree() or not is_visible_in_tree() or host.page!="desk" or host.card!=get_parent(): return false
	var oil:Node=host.get_node_or_null("WristOil")
	return not oil or not oil.visible

func _at(buttons:Array,pos:Vector2)->Button:
	for b in buttons:
		if not b.disabled and b.get_global_rect().has_point(pos): return b
	return null

func _hand()->void:
	if not grip or not moved: return
	var raw:Rect2=grip.get_meta("bench_area")
	var k:String=grip.get_meta("bench_picture")
	var region:=Rect2(point-global_position-offset,raw.size)
	if over:
		var other:Rect2=over.get_meta("bench_area")
		var at:=over.global_position-global_position+other.get_center()
		if over.has_meta("aim"):
			# 初选去向只比对两件物，不盖住选项名称和价格。
			region.size=Vector2.ONE*minf(119.,raw.size.x)
			region.position=at-Vector2(region.size.x+other.size.x*.39,region.size.y*.5)
		elif TOOL.has(k):
			# 针尖、钳口和烙铁尖朝向左上。让尖端落在物件上，手柄留在右下。
			if not over.has_meta("part"): at=over.get_global_rect().get_center()-global_position
			elif over.get_meta("part")=="cloth" and k=="pliers": at+=other.size*Vector2(.29,-.08)
			var tip:=Vector2(.061,.129) if k=="sew" else Vector2(.084,.093)
			region.size=Vector2.ONE*minf(155.,raw.size.x)
			region.position=at-region.size*tip
		elif TOOL.has(over.get_meta("bench_picture")):
			region.size=Vector2.ONE*minf(150.,raw.size.x)
			region.position=at-other.size*.39-region.size*.5
		else:
			if not over.has_meta("part") and pieces.has(over): at=over.get_global_rect().get_center()-global_position
			region.size=Vector2.ONE*minf(142.,raw.size.x)
			region.position=at-region.size*.5
	art(lift,k,Rect2(region.position+Vector2(9,14),region.size),Color("0507086c"))
	art(lift,k,region)

func _reset(revert:=true)->void:
	if revert and grip and actions.has(grip) and grip.has_focus():
		# 中断拖动时把键盘落点也一并还回。下一次回车不能误把工具压下。
		if is_instance_valid(previous) and not actions.has(previous) and previous.is_visible_in_tree():
			previous.grab_focus()
		else: grip.release_focus()
	previous=null
	if grip: grip.queue_redraw()
	if over: over.queue_redraw()
	grip=null
	over=null
	moved=false
	lift.queue_redraw()

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_DISABLED] and grip: _reset()

func _input(ev:InputEvent)->void:
	if not _current(): return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if grip:
			get_viewport().set_input_as_handled()
			if ev.keycode==KEY_ESCAPE: _reset()
			return
		var focus:=get_viewport().gui_get_focus_owner()
		if pieces.has(focus) and ev.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			get_viewport().set_input_as_handled()
			_switch(focus,-1 if ev.keycode==KEY_PAGEUP else 1)
		return
	if not ev is InputEventMouse: return
	if grip:
		get_viewport().set_input_as_handled()
		if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
			_reset()
			return
		if ev is InputEventMouseMotion and not ev.button_mask&MOUSE_BUTTON_MASK_LEFT:
			_reset()
			return
		var active:Button=grip
		var handles:=actions.has(active)
		point=ev.position
		if not moved and point.distance_to(start)>6.:
			moved=true
			grip.queue_redraw()
			if host.sound: host.sound.cue("rub")
		var dst:=_at(pieces if handles else actions,point) if moved else null
		if over and over!=dst: over.queue_redraw()
		if dst and dst!=over and host.sound: host.sound.cue("tick")
		over=dst
		if over: over.queue_redraw()
		lift.queue_redraw()
		if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed:
			var tap:=not moved and active.get_global_rect().has_point(point)
			_reset(not tap and dst==null)
			if dst: (active if handles else dst).pressed.emit()
			elif tap: active.pressed.emit()
		return
	if not ev is InputEventMouseButton or not ev.pressed: return
	var hit:=_at(pieces,ev.position)
	if hit and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		_switch(hit,-1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if ev.button_index!=MOUSE_BUTTON_LEFT: return
	if not hit: hit=_at(actions,ev.position)
	if not hit: return
	get_viewport().set_input_as_handled()
	previous=get_viewport().gui_get_focus_owner()
	grip=hit
	if hit.focus_mode!=Control.FOCUS_NONE: hit.grab_focus()
	point=ev.position
	start=point
	var raw:Rect2=hit.get_meta("bench_area")
	var hold:=point-hit.global_position
	var on_art:=raw.has_point(hold) and (hit.has_meta("part") or actions.has(hit))
	offset=hold-raw.position if on_art else raw.size*.5
	grip.queue_redraw()
	lift.queue_redraw()
