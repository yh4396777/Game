extends Control
## 架上的瓶子来自随身背包。托盘只记放上来的原瓶，不搬库存，不预扣电。
const T=preload("res://ui/theme.gd")
const L=preload("res://ui/ledger.gd")
const Icons=preload("res://ui/icons.gd")
const Slate=preload("res://ui/work_slate.gd")
const Power=preload("res://ui/water_power.gd")
const Goods=preload("res://pack/consumables.gd")
const Stock=preload("res://core/stock_text.gd")
const PER_PAGE:=6
var host
var unit:String
var limit:int
var page:int
var pages:int
var per_page:=PER_PAGE
var bench:=Power.new()
var selected:Dictionary={}
var samples:Dictionary={}
var originals:Dictionary={}
var shelf:=Rect2()
var tray:=Rect2()
var seats:Dictionary={}
var imprints:Dictionary={}
var note:Label
var plating:=Node2D.new()
var pickup:=""
var start:=Vector2.INF
var point:=Vector2.ZERO
var dragging:=false

func lay(p,id:String,at:int)->void:
	host=p
	unit=id
	var machine:Dictionary=p.s.facilities.units[id]
	limit=machine.tier*4
	var draft:Dictionary=p.get_meta("station_next",{})
	if p.has_meta("station_next"): p.remove_meta("station_next")
	if draft.get("unit")==unit: selected=draft.selected
	for bottle in p.s.inv.list_at("bag"):
		if bottle.get("liquid")!="water" or bottle.ml<=0: continue
		samples[bottle.id]=bottle.duplicate(true)
		originals[bottle.id]=p.s.inv.items[bottle.id]
	var room:=str(p.s.level)+"/pins/"
	var compact:bool=p.s.inv.window_layout.has(room+"bag") or p.s.inv.window_layout.has(room+"gear")
	if compact and T.large: per_page=4
	pages=maxi(1,ceili(samples.size()/float(per_page)))
	page=clampi(at,0,pages-1)
	p.set_meta("test_selection",selected)
	var width:int=866 if compact or not samples else (1212 if T.large else 1060)
	var height:=754 if samples else 359
	var nameplate:String=machine.name.replace("固定水质检测台","验水台")
	p._card(nameplate,width,height)
	Slate.hang(p)
	p.card.set_meta("water_table",self)
	bench.prepare(p,id,selected.size())
	p.card.add_child(plating)
	plating.draw.connect(_draw_tray)
	size=p.card.size
	mouse_filter=MOUSE_FILTER_IGNORE
	name="WaterTable"
	tray=Rect2(38,341,width-76,227)
	shelf=Rect2(43,141,width-86,196)
	if samples:
		# 翻页与关闭中间保留空白。机名过长时将翻页让到下一行。
		var title_end:=T.display().get_string_size(nameplate,0,-1,T.px(T.TITLE)).x+64
		var second_line:=pages>1 and title_end>width-500
		note=p._label("",51,81,width-(597 if second_line else 102),53,T.px(T.LINE_ITEM),T.SOFT)
		note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		L.pager(p,"facility/samples:"+unit+":",page,pages,"",width-500,81 if second_line else 22)
		_load_shelf()
		_load_tray()
		p._label("%d / %d 瓶"%[selected.size(),limit],54,565,158,60,T.px(T.LINE_ITEM))
	else:
		tray=Rect2(46,85,440,222)
		var empty:Label=p._label("背包里没带水。",511,126,width-550,70,T.px(T.BODY),T.SOFT)
		empty.accessibility_name=empty.text
		L.focus_close(p,"离开验水台")
	_bill()
	# 瓶与托盘共用同一局部坐标。移动板面或切换字号不需要另算鼠标落点。
	p.card.add_child(self)

func _exit_tree()->void:
	host.set_meta("test_selection",{})

func _bill()->void:
	var balance:="储能 %d 点"%bench.energy
	if selected and bench.energy>=selected.size(): balance="检测后剩 %d 点"%(bench.energy-selected.size())
	var warning:=bench.warning()
	var x:=int(size.x)
	host._label(balance,207 if samples else 511,565 if samples else 188,249 if samples else 303,60,T.px(T.LINE_ITEM),T.SOFT)
	if warning: host._label(warning,53,641,x-442,66,T.px(T.LINE_ITEM),T.RUST)
	if not selected: return
	var b:Button=host._btn("验水　耗 %d 点"%selected.size(),"facility/verify:"+unit,x-383,641,331,true,68,T.px(T.ACTION))
	b.accessibility_name="验 %d 瓶，耗 %d 点。%s。%s"%[selected.size(),selected.size(),balance,warning]
	b.disabled=bench.energy<selected.size()

func _page_ids()->Array:
	return samples.keys().slice(page*per_page,(page+1)*per_page)

func _load_shelf()->void:
	var ids:=_page_ids()
	var step:=minf(182.,shelf.size.x/ids.size())
	var x:=shelf.get_center().x-step*ids.size()*.5
	for n in ids.size():
		var uid:String=ids[n]
		var bottle:Dictionary=samples[uid]
		var area:=_footprint(bottle,Rect2(x+step*n+10,shelf.position.y+3,step-20,139))
		if selected.has(uid):
			imprints[uid]=area
			continue
		_place(uid,area)
		if bottle.proof>0:
			var tint:=T.MINT if bottle.proof==3 else T.SOFT
			var mark:Label=host._label(Goods.proof(bottle),roundi(x+step*n),284,roundi(step),47,T.px(T.CAPTION),tint)
			mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func _load_tray()->void:
	var step:=minf(163.,(tray.size.x-140.)/limit)
	var x:=tray.get_center().x-step*limit*.5
	var n:=0
	for uid in selected:
		_place(uid,_footprint(samples[uid],Rect2(x+step*n+2,tray.position.y+46,step-4,130)))
		n+=1

# 命中范围跟瓶身走。两瓶之间应当能起框，不能隔着空处拿走旁边那瓶。
func _footprint(it:Dictionary,cell:Rect2)->Rect2:
	var dims:=cell.size
	if it.capacity<500: dims.y*=.78
	if _picture(it)=="water": dims.x=minf(dims.x,ceil(dims.y*.40+15))
	elif it.vessel in ["bottle","flask"]: dims.x=minf(dims.x,ceil(dims.y*.59+15))
	return Rect2(Vector2(cell.get_center().x-dims.x*.5,cell.end.y-dims.y),dims)

func _place(uid:String,area:Rect2)->void:
	var it:Dictionary=samples[uid]
	var name_tag:String=host.s.inv.info(it.kind).name+"　%d mL"%it.ml
	var origin:=Stock.source(it.get("origin",""))
	if origin!="": name_tag+="　"+origin
	var read_only:bool=it.proof==3
	var row:Button=host._btn("","facility/sample:"+unit+":"+uid,roundi(area.position.x),roundi(area.position.y),roundi(area.size.x),false,roundi(area.size.y))
	seats[uid]=row
	row.set_meta("entry",true)
	row.set_meta("custom_focus",true)
	row.set_meta("tested",read_only)
	var hint:="已验" if read_only else ("拿回背包" if selected.has(uid) else "放进验水盘")
	row.accessibility_name=name_tag+"，"+Goods.proof(it)+"，"+hint
	row.mouse_default_cursor_shape=CURSOR_HELP if read_only else CURSOR_DRAG
	for state in ["pressed","hover"]: row.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	row.draw.connect(_draw_bottle.bind(row,uid))
	row.focus_entered.connect(_read.bind(name_tag))
	row.mouse_entered.connect(_read.bind(name_tag))
	row.focus_exited.connect(_clear_note)
	row.mouse_exited.connect(_clear_note)

func _read(caption:String)->void:
	if not host._building and start==Vector2.INF: note.text=caption

func _clear_note()->void:
	note.text=""

func _draw_tray()->void:
	var c:=plating
	# 老漆的浅印留着原来的瓶位，拿回时有地方落手。
	for uid in imprints:
		Icons.stock(c,_picture(samples[uid]),imprints[uid],Color(0.,0.,.01,.38))
	var shadow:=tray
	shadow.position+=Vector2(2,8)
	c.draw_texture_rect(Slate.Tray,shadow,false,Color(.02,.03,.05,.53))
	var active:=dragging and pickup!="" and not selected.has(pickup) and tray.has_point(point)
	c.draw_texture_rect(Slate.Tray,tray,false,Color.WHITE if active else Color("c0ced2"))
	if not selected and not active:
		T.text(c,"验水盘",tray.position.x,tray.get_center().y+10,T.px(T.BODY),T.print_ink(),tray.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _draw_bottle(button:Button,uid:String)->void:
	if pickup==uid and dragging: return
	var hot:=button.is_hovered() or button.has_focus()
	var lift:=3. if not host.quiet_motion and hot else 0.
	var area:=Rect2(Vector2(0,-lift),button.size)
	var kind:=_picture(samples[uid])
	Icons.stock(button,kind,area,Color.WHITE,false,0,lift)
	if hot:
		var below:=Vector2(button.size.x*.5,button.size.y-1)
		button.draw_line(below-Vector2(20,0),below+Vector2(20,0),T.print_ink() if selected.has(uid) else T.FOCUS,2.,true)

func _picture(it:Dictionary)->String:
	if it.get("vessel")=="empty_jug": return "raw"
	if it.get("vessel") in ["bottle","flask"]: return it.vessel
	return "water"

func _box()->Rect2:
	return Rect2(start,point-start).abs().grow(1.).intersection(shelf)

func _draw()->void:
	if not dragging: return
	if pickup!="":
		var b:Button=seats[pickup]
		Icons.stock(self,_picture(samples[pickup]),Rect2(b.position+point-start,b.size),Color.WHITE,false,0,6.)
	elif shelf.has_point(start):
		draw_rect(_box(),Color(T.GOLD,.10))
		draw_rect(_box(),T.GOLD,false,1.5)

func _hit(at:Vector2)->String:
	for uid in seats:
		if seats[uid].get_rect().has_point(at): return uid
	return ""

func _release()->void:
	if pickup!="": seats[pickup].queue_redraw()
	start=Vector2.INF
	pickup=""
	dragging=false
	plating.queue_redraw()
	queue_redraw()

func _drop()->void:
	var ids:=PackedStringArray()
	var marquee:=pickup==""
	if marquee:
		var box:=_box()
		if dragging and shelf.has_point(point):
			for uid in seats:
				if not selected.has(uid) and samples[uid].proof<3 and box.intersects(seats[uid].get_rect()): ids.append(uid)
	elif not dragging:
		if _hit(point)==pickup: ids.append(pickup)
	elif (shelf if selected.has(pickup) else tray).has_point(point):
		ids.append(pickup)
	_release()
	if ids: host.command.emit("facility/"+("sample_box:" if marquee else "sample:")+unit+":"+",".join(ids))

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_WM_MOUSE_EXIT] and start!=Vector2.INF: _release()

func _input(event:InputEvent)->void:
	if not is_visible_in_tree() or host._motion and host._motion.captured: return
	var mouse:=event is InputEventMouseButton
	var key:bool=event is InputEventKey and event.pressed and not event.echo
	var pad:bool=event is InputEventJoypadButton and event.pressed
	var cancel:bool=mouse and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT or key and event.keycode==KEY_ESCAPE or pad and event.button_index==JOY_BUTTON_B
	var viewport:=get_viewport()
	if start!=Vector2.INF:
		viewport.set_input_as_handled()
		if cancel: _release()
		elif event is InputEventMouseMotion:
			point=to_local_point(event.position)
			dragging=dragging or start.distance_to(point)>5.
			if pickup!="": seats[pickup].queue_redraw()
			plating.queue_redraw()
			queue_redraw()
		elif mouse and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			point=to_local_point(event.position)
			dragging=dragging or start.distance_to(point)>5.
			if host.pins and host.pins.owns(event.position): _release()
			else: _drop()
		return
	if mouse and host.pins and host.pins.owns(event.position): return
	if cancel:
		viewport.set_input_as_handled()
		host.command.emit("back")
		return
	if event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_A,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
		viewport.set_input_as_handled()
		if not event.pressed: return
		var focus:=viewport.gui_get_focus_owner()
		if event.button_index==JOY_BUTTON_A:
			if focus is Button and host.card.is_ancestor_of(focus) and not focus.disabled: focus.pressed.emit()
			return
		var step:=-1 if event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP] else 1
		var buttons:Array=host._choices.filter(func(b):return not b.disabled and b.is_visible_in_tree())
		if buttons: buttons[posmod(buttons.find(focus)+step,buttons.size())].grab_focus()
		return
	if not samples: return
	if key and event.ctrl_pressed and event.keycode==KEY_A or pad and event.button_index==JOY_BUTTON_X:
		viewport.set_input_as_handled()
		host.command.emit("facility/sample_page:"+unit)
		return
	if not mouse or not event.pressed: return
	var at:=to_local_point(event.position)
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and shelf.has_point(at):
		var dest:=page+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		viewport.set_input_as_handled()
		if dest>=0 and dest<pages: host.command.emit("facility/samples:"+unit+":"+str(dest))
		return
	if event.button_index!=MOUSE_BUTTON_LEFT or not shelf.has_point(at) and not tray.has_point(at): return
	viewport.set_input_as_handled()
	var uid:=_hit(at)
	if uid!="":
		seats[uid].grab_focus()
		if samples[uid].proof==3: return
	elif not shelf.has_point(at): return
	pickup=uid
	start=at
	point=start

func to_local_point(pos:Vector2)->Vector2:
	return get_global_transform_with_canvas().affine_inverse()*pos

func _original(uid:String)->bool:
	return samples.has(uid) and is_same(host.s.inv.items.get(uid),originals[uid]) and Goods._current(host.s.inv,samples[uid])

func _changed(g,reason:String,keep:=false)->void:
	if keep: _carry()
	g.show_page("facilities",host.arg)
	g.toast(reason)

func _carry()->void:
	host.set_meta("station_next",{"unit":unit,"selected":selected})

func act(g,param:String)->bool:
	var op:=param.get_slice(":",0)
	if unit!=param.get_slice(":",1) or host.arg.get_slice(":",1)!=unit or g.paused or g.focus_lost: return false
	if not host.s.facilities.near(host.s,unit):
		host.clear()
		return false
	if not bench.same_machine(g.s,unit):
		_changed(g,"验水台动过了，得重新摆。")
		return false
	# 换瓶、倒水、改放或已在别处验过，都不允许用旧的整盘报价。
	if not selected.keys().all(_original) or selected.size()>limit:
		_changed(g,"盘里的水动过了，再挑一次。")
		return false
	if op in ["verify","charge"]:
		if not bench.current(g.s,unit,selected.size()):
			_changed(g,"店里的用电变了。",true)
			return false
		if op=="charge" and not bench.same_ticket(g.s):
			_changed(g,"这张能源券用不了。",true)
			return false
		if not Power.allowed(g,param): return false
		var error:String
		if op=="verify":
			if not selected: return false
			error=Goods.test_batch(g.s.inv,selected.values(),g.s.power)
			if error=="": selected={}
		else:
			error=g.s.facilities.charge(g.s,unit,bench.ticket.id)
		if error!="":
			_changed(g,error,true)
			return false
		if host.sound: host.sound.cue("click" if op=="verify" else "insert")
	elif op=="samples":
		if not param.get_slice(":",2).is_valid_int(): return false
		var next:=int(param.get_slice(":",2))
		if next<0 or next>=pages or absi(next-page)>1: return false
	elif op in ["sample","sample_page","sample_box"]:
		var ids:=param.get_slice(":",2).split(",",false)
		if op=="sample":
			if ids.size()!=1 or not seats.has(ids[0]) or samples[ids[0]].proof==3: return false
		else:
			var visible_ids:=_page_ids()
			ids=PackedStringArray(visible_ids.filter(func(uid): return samples[uid].proof<3 and (op=="sample_page" or uid in ids)))
		if ids.is_empty(): return false
		for uid in ids:
			if not _original(uid):
				_changed(g,"这瓶水动过了。")
				return false
		var full:=false
		var before:=selected.size()
		for uid in ids:
			if selected.has(uid):
				if op=="sample": selected.erase(uid)
			elif selected.size()<limit: selected[uid]=samples[uid]
			else: full=true
		if before!=selected.size() and host.sound: host.sound.cue("bottle" if selected.size()>before else "glass")
		if full: g.toast("验水盘放满了。")
	else: return false
	_carry()
	return true
