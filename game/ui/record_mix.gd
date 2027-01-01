extends "res://ui/record_surface.gd"
## 桌上永远只有玩家真的拥有的唱片。一张只能占一个位置，抽出或换序不改上次选择。
const Beat=preload("res://raid/record_beats.gd")
const Icons=preload("res://ui/icons.gd")
const A:=Rect2(178,210,310,310)
const B:=Rect2(614,210,310,310)
const GEAR:=Rect2(1116,278,273,214)
const Latch=preload("res://world/record_latch.gd")
const BRIDGE:=Rect2(1018,591,466,228)
const MAT=preload("res://art/repair_mat.png")
var latch:Latch
var view:SubViewport
var _switch:=""
var _saved:=[]
var _writer:=""
var _lever_pressed:=false
var cards:={}
var selection:=""
var _order:=[]
var _tool:=""
var _note:=""

func mount(d)->void:
	place(d)
	_order=d.draft.duplicate()
	if not Beat.valid(_order):
		_order.clear()
		for k in Beat.TITLE:
			if d.r.owns(d.s,k) and _order.size()<2: _order.append(k)
		d.draft=_order.duplicate()
	if not Beat.valid(_order): return
	_slot(0,A)
	_slot(1,B)
	for track in Beat.TITLE:
		if not d.r.owns(d.s,track) or track in _order: continue
		var card:=Rect2(455,607,186,186)
		var id:="sleeve:"+str(track)
		cards[id]=card
		target(id,card,"《"+Beat.TITLE[track]+"》")
	_saved=d.old.duplicate()
	_writer=d.gear
	if d.gear!="" and d.gear in d.s.inv.items:
		_tool=d.s.inv.info(d.s.inv.items[d.gear].kind).name
		var gear:=target("gear",GEAR,"随身物，"+_tool)
		gear.disabled=d._gear_ids().size()<2
	if d.old and _order==d.old and d.gear==d.r.editor:
		_switch="basic"
	elif _tool!="": _switch="accept"
	view=SubViewport.new()
	view.own_world_3d=true
	view.transparent_bg=true
	view.size=Vector2i(BRIDGE.size*1.5)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(view)
	latch=Latch.new()
	view.add_child(latch)
	latch.install(_switch=="basic")
	if _switch:
		var state:="拆开这对唱片" if latch.down else "把这两张配在一起"
		var handle:=target(_switch,BRIDGE.grow_individual(-44,-28,-44,-28),state)
		handle.accessibility_description=("已接通。" if latch.down else "未接通。")+label_for("slot:0")+"，"+label_for("slot:1")+"。"+_tool
	if d.old and (d.old!=d.draft or d.gear!=d.r.editor): d.allowed.append("cancel")
	d.allowed.append("reverse")
	_note=d.notes
	d.notes=""
	queue_redraw()

func _slot(i:int,area:Rect2)->void:
	var value:String=_order[i]
	var role:="A 位" if i==0 else "B 位"
	var k:="slot:"+str(i)
	cards[k]=area
	target(k,area,role+"，《"+Beat.TITLE[value]+"》",i==0)

func _find(where:Vector2)->String:
	for id in buttons:
		if not buttons[id].disabled and buttons[id].get_rect().has_point(where): return id
	return ""

func interrupt()->void:
	super.interrupt()
	selection=""
	if latch: _slide(float(latch.down),false)

func _slide(amount:float,touch:bool)->void:
	latch.move_to(amount,touch)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	_lever_pressed=touch
	queue_redraw()

func _drag()->void:
	var dx:=at.x-down.x
	_slide(clampf(float(latch.down)+dx/181.,0.,1.),true)

func _engage()->void:
	if _switch=="" or not _live(): return
	# 指向同一双片、同一件随身物，实际松手后才把排列交给夜探。
	if desk.draft!=_order or desk.r.current!=_saved or desk.gear!=_writer:
		interrupt()
		return
	var equipped:=_switch=="accept"
	var owner=desk
	desk._act(_switch)
	if owner.visible and owner.host.has_method("_sync") and ((equipped and owner.r.current==_order and owner.r.editor==_writer) or (not equipped and owner.r.current.is_empty())):
		owner.host.audio.cue("latch")

func _activate(id:String)->void:
	if not _live() or grabbed or held_key: return
	if id==_switch and _switch!="":
		_engage()
		return
	if id not in cards:
		if id=="gear": desk._act(id)
		return
	if selection==id: selection=""
	elif selection=="": selection=id
	elif selection.begins_with("slot:") and id.begins_with("slot:"):
		selection=""
		desk._act("reverse")
	elif id.begins_with("slot:") or selection.begins_with("slot:"):
		var slot:=int((selection if selection.begins_with("slot:") else id).get_slice(":",1))
		var insert:=(id if id.begins_with("sleeve:") else selection).get_slice(":",1)
		selection=""
		if _order[slot]!=insert:
			if _order[1-slot]==insert: _order.reverse()
			else: _order[slot]=insert
			if desk.r.at_desk(desk.s) and desk.r.owns(desk.s,insert) and desk.r.machine(desk.s):
				desk.draft=_order.duplicate()
				desk._refresh()
	else: selection=id
	queue_redraw()

func handle(ev:InputEvent)->bool:
	if not _live(): return false
	if ev is InputEventKey or ev is InputEventJoypadButton:
		if ev.pressed and _input_key(ev)==KEY_ESCAPE and selection:
			interrupt()
			return true
		var handle_key:=focused==_switch and _switch!=""
		var result:=keys(ev)
		if result and handle_key and _live() and _input_key(ev) in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			_slide(float(latch.down),held_key!=0)
		return result
	if not ev is InputEventMouse or held_key: return false
	at=ev.position
	hot=_find(at)
	by_key=false
	queue_redraw()
	if ev is InputEventMouseMotion:
		if grabbed==_switch and grabbed: _drag()
		return grabbed!="" or hot!=""
	if not ev is InputEventMouseButton: return false
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		if grabbed or selection: interrupt()
		elif "cancel" in desk.allowed: desk._act("cancel")
		else: desk._act("deck")
		return true
	if ev.button_index!=MOUSE_BUTTON_LEFT: return false
	if ev.pressed:
		if grabbed or ev.double_click: return true
		if not hot: return false
		down=at
		grabbed=hot
		if grabbed==_switch: _drag()
		return true
	if not grabbed: return false
	var from:=grabbed
	grabbed=""
	if from==_switch:
		var dx:=at.x-down.x
		var crossed:=dx*signf(.5-float(latch.down))>=103.
		var fits:=BRIDGE.has_point(at) and absf(at.y-down.y)<=88.
		if fits and (crossed or hot==from and at.distance_to(down)<12.): _activate(from)
		else: interrupt()
	elif hot==from and down.distance_to(at)<15.: _activate(from)
	elif hot in cards and from in cards and hot!=from:
		selection=from
		_activate(hot)
	else: selection=""
	return true

func handle_cursor(pos:Vector2)->int:
	if grabbed: return Input.CURSOR_DRAG
	var here:=_find(pos)
	if here==_switch and _switch!="": return Input.CURSOR_HSIZE
	return Input.CURSOR_MOVE if here else -1

func _title(body:String,center:Vector2,tone:Color)->void:
	var px:=T.px(T.BODY)
	draw_string(T.story(),center+Vector2(-168.,px*.36),body,HORIZONTAL_ALIGNMENT_CENTER,336.,px,tone)

func label_for(id:String)->String:
	if id=="gear": return _tool
	if not id.begins_with("slot:"): return Beat.TITLE[id.get_slice(":",1)]
	var idx:=int(id.get_slice(":",1))
	return ("A   " if idx==0 else "B   ")+Beat.TITLE[_order[idx]]

func _card(id:String)->void:
	var slot:=id.begins_with("slot:")
	var idx:=int(id.get_slice(":",1)) if slot else 0
	var key:String=_order[idx] if slot else id.get_slice(":",1)
	var r:Rect2=cards[id]
	var lit:=who()==id or selection==id or (grabbed and hot==id)
	var c:=r.get_center()
	var nameplate:=label_for(id)
	_title(nameplate,Vector2(r.get_center().x,r.end.y+(42. if slot else 34.)),T.PAPER if not lit else T.GOLD)
	if grabbed==id and at.distance_to(down)>8.: c=at
	elif lit: c.y-=9.
	draw_set_transform(c,-.044 if lit else (.017 if slot else -.094))
	jacket(Beat.TITLE.keys().find(key),Rect2(-r.size*.5,r.size),lit or slot,14. if grabbed==id else 0.)
	draw_set_transform(Vector2.ZERO)
	if lit: T.pointer(self,c-Vector2(r.size.x*.5+14,0),T.FOCUS,6)

func _draw()->void:
	if not _live(): return
	var mat:=Rect2(72,136,1456,723)
	draw_texture_rect(MAT,Rect2(mat.position+Vector2(9,14),mat.size),false,Color("040807ba"))
	draw_texture_rect(MAT,mat,false,Color("d1cfbc") if not T.deep else Color("bfc1bf"))
	if view:
		T.shade(self,BRIDGE.grow(23),Vector2(.51,.69),.77)
		draw_texture_rect(view.get_texture(),BRIDGE,false)
		if who()==_switch and _switch!="":
			if by_key: T.pointer(self,BRIDGE.position+Vector2(2,117),T.FOCUS,6.)
			if T.hints:
				var hint:=buttons[_switch].accessibility_name as String
				T.text(self,hint,BRIDGE.position.x,838,T.px(T.LINE_ITEM),T.PAPER,BRIDGE.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if _tool!="":
		var hint:Color=Color.WHITE if who()=="gear" else Color("d9d7ce")
		Props.shadow(self,Vector2(GEAR.get_center().x,GEAR.end.y),117.)
		if desk.gear in desk.s.inv.items: Icons.stock(self,desk.s.inv.items[desk.gear].kind,GEAR,hint)
		_title(label_for("gear"),Vector2(GEAR.get_center().x,562),T.PAPER)
	else: Props.caption(self,"还少一件手电或星辰饰物。",Vector2(1252,430),482.,T.BODY,T.SOFT)
	if _note!="": Props.caption(self,_note,Vector2(836,711),338.,T.BODY,T.PAPER)
	for id in cards:
		if id!=grabbed: _card(id)
	if grabbed in cards: _card(grabbed)
