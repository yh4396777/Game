extends Control
## 拿起、落点与付款是三件事。拖动只改场景里的预览，成交前再查一遍实物。
const T = preload("res://ui/theme.gd")
const Sites = preload("res://shop/placement.gd")
const Workshop = preload("res://shop/workshop.gd")
const Props = preload("res://world/machines.gd")
const Art = preload("res://ui/icons.gd")
const Furnish = preload("res://shop/decor.gd")
const RETURN := Rect2(1374,674,156,155)
const KEYS:={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_F,
	JOY_BUTTON_Y:KEY_R,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
	JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_BACK:KEY_F1}
var game
var ghost
var kind := ""
var sites: Array
var current := 0
var title: Label
var warning: Label
var confirm: Button
var facility_key:=""
var materials:Array=[]
var place_from:=""
var _camera := {}
var decor = preload("res://ui/decor.gd").new()
var _owner
var _unit:Dictionary={}
var _grip:Dictionary={}
var _quote:Dictionary={}
var _tag:=Rect2()
var _foot:=Rect2()
var _help:=false
var _shelving:=false
var _pointer:=Vector2.ZERO
var _blocked:=""
var _returned:=""
var _missed:=Rect2()
var _fade:=0.
var _charges:Dictionary={}
var _material_lines:Array[String]=[]
var _legacy_due:=false
var _label:=""
var _capacity:=""

func setup(host) -> void:
	game=host
	ghost=game.world.machines
	size=Vector2(1600,900)
	hide()
	focus_mode=FOCUS_ALL
	add_child(decor)
	decor.setup(self)
	title=T.label(self,"",Rect2(),T.px(T.BODY))
	title.add_theme_font_override("font",T.story())
	warning=T.label(self,"",Rect2(),T.px(T.BODY),T.RUST)
	confirm=T.button(self,"用料安装",Rect2(),commit,true)
	confirm.focus_mode=FOCUS_NONE
	confirm.hide()

func begin(id: String) -> void:
	if (not Sites.CHOICES.has(id) and id not in ["decor","facility"]) or game.s.away() or visible: return
	kind=id
	_owner=game.s
	_unit={}
	_charges={}
	_legacy_due=false
	_help=false
	_capacity=""
	_blocked=""
	_reset()
	var w=game.world
	_camera={"zoom":w.zoom,"follow":w.follow,"desk":w.at_desk}
	if w.follow or w.closeup.visible: w.camera()
	w.zoom=1.0
	w.follow=false
	w.at_desk=false
	game.panel.clear()
	game.hud.refresh(true)
	game.notice.hide()
	for control in [title,warning,confirm]:
		control.hide()
		control.add_theme_font_size_override("font_size",T.px(T.ACTION if control==confirm else T.BODY))
	confirm.text="用料安装"
	show()
	grab_focus()
	if kind=="facility":
		_start_facility()
		return
	if kind=="decor":
		decor.catalog()
		return
	sites=Sites.CHOICES[kind]
	current=sites.find(Sites.site(game.s,kind))
	ghost.picking=kind
	ghost.dir=Sites.facing(game.s,kind)
	_legacy_due=not Sites.built(game.s,kind)
	if _legacy_due: _charges=Workshop.COSTS[kind]
	update_preview()

func _live()->bool:
	return visible and _owner==game.s and not game.focus_lost and not game.paused and not game.s.away()

func _catalog()->bool:
	return kind=="decor" and not decor.edit

func _reset()->void:
	_grip={}
	_quote={}
	_shelving=false
	_returned=""
	_fade=0.
	_material_lines.clear()
	confirm.hide()
	warning.hide()
	title.hide()
	_tag=Rect2()
	queue_redraw()

func footprint()->Rect2:
	if kind=="decor": return Furnish.box(decor.key,ghost.decor.at.x,ghost.decor.at.y)
	if kind=="facility": return game.s.facilities.footprint(ghost.facilities.preview)
	return Props.area(kind,sites[current])

func _screen(box:Rect2)->Rect2:
	var top:Vector2=game.world.stage.to_global(box.position)
	return Rect2(top,game.world.stage.to_global(box.end)-top)

func _process(dt:float)->void:
	if not visible or _catalog(): return
	if _owner!=game.s:
		end()
		return
	if _returned!="":
		_fade-=dt
		if _fade<=0.:
			_returned=""
			_arrange()
	if _screen(footprint())!=_foot: _arrange()

func update_preview() -> void:
	_quote={}
	_returned=""
	_capacity=""
	if kind=="decor":
		decor.update_item()
		_label=Furnish.ITEMS[decor.key][0]
		_blocked=decor.error
	elif kind=="facility":
		_facility_preview()
	else:
		ghost.site=sites[current]
		_label=Workshop.NAMES[kind]
		_blocked=Sites.blocked(game.s,kind,ghost.site,ghost.dir)
		if _legacy_due and _blocked=="":
			var missing:=PackedStringArray()
			for part in _charges:
				var shortfall:int=_charges[part]-game.s.inv.count_kind(part)
				if shortfall>0: missing.append("%s × %d"%[game.s.inv.info(part).name,shortfall])
			if missing: _blocked="缺　"+"　".join(missing)
			elif game.s.day.misses_opening(): _capacity="完工会错过今天营业"
	ghost.sync(game.world)
	_arrange()

func _facing()->int:
	return ghost.decor.facing if kind=="decor" else ghost.dir

func _can_stow()->bool:
	if kind=="decor": return decor.edit and decor.placed()
	if kind!="facility" or _unit.get("level",-1) not in range(4): return false
	return _unit.plan not in game.s.facilities.Catalog.STORAGE or game.s.inv.list_at(facility_key).is_empty()

func _paid()->bool:
	return not decor.owned() if kind=="decor" else not _charges.is_empty()

func _terms()->Dictionary:
	if kind=="decor":
		return {"key":decor.key,"at":ghost.decor.at,"dir":_facing(),"cost":Furnish.ITEMS[decor.key][1],
			"cash":game.s.day.cash,"owned":decor.owned()}
	var rows:=[]
	for id in materials: rows.append(game.s.inv.items.get(id,{}).duplicate(true))
	return {"parts":rows,"unit":ghost.facilities.preview.duplicate(true),"day":game.s.day.day}

func _drop()->void:
	if not _live() or _catalog() or _grip: return
	update_preview()
	# 固定机位的用料已经随落点显示，松开机身不等于按下用料单。
	if _blocked!="" or _legacy_due: return
	if _paid():
		_quote=_terms()
		_arrange()
		return
	commit()

func _reject(message:String)->void:
	_quote={}
	_blocked=message
	_arrange()

func commit() -> void:
	if not _live() or _catalog() or _grip or confirm.disabled: return
	if _legacy_due and not confirm.visible: return
	if _quote and (_terms()!=_quote or not _paid()):
		_reject("东西变了，再看一眼。")
		return
	if _paid() and not _legacy_due and not _quote: return
	if kind=="decor":
		decor.save(false)
		return
	var err:=""
	var tip:=""
	if kind=="facility":
		var p:Dictionary=ghost.facilities.preview
		var f=game.s.facilities
		if f.units.get(facility_key,{})!=_unit:
			_reject("设备已经挪过了。")
			return
		if not f.Catalog.decor(p.plan) and not f.units.values().any(func(u):return u.plan==p.plan and u.level>=0):
			tip=f.Catalog.room_name(p.level,p.x)+"装好了"+p.name+"。"
		err=f.place(game.s,facility_key,materials,p.x,p.level,p.dir,p.mirror)
	else:
		if _legacy_due==Sites.built(game.s,kind): return
		err=Sites.apply(game.s,kind,sites[current],ghost.dir)
	if err!="":
		_reject(err)
		return
	_finish(tip)

func _finish(tip:="")->void:
	if kind=="facility": game.s.changed()
	end()
	game.audio.cue("build")
	game._sync()
	game.toast(game.s.day.log.back() if tip=="" else tip)
	game.checkpoint()

func _stow()->void:
	if not _can_stow(): return
	if kind=="decor":
		decor.save(true)
		return
	var f=game.s.facilities
	if f.units.get(facility_key,{})!=_unit:
		_reject("设备已经挪过了。")
		return
	var err:String=f.stow(game.s,facility_key)
	if err=="": _finish()
	else: _reject(err)

func cycle(offset:int)->void:
	if not _live() or kind=="decor": return
	current=wrapi(current+offset,0,sites.size())
	if kind=="facility":
		ghost.facilities.preview.x=sites[current].x
		ghost.facilities.preview.level=sites[current].y
	game.audio.focus_tick()
	update_preview()

func flip() -> void:
	if not _live() or _catalog(): return
	if kind=="decor": ghost.decor.facing=-ghost.decor.facing
	else: ghost.dir=-ghost.dir
	game.audio.focus_tick()
	update_preview()

func mirror_facility() -> void:
	if kind!="facility" or not _live(): return
	var p:Dictionary=ghost.facilities.preview
	p.mirror=not p.mirror
	game.audio.focus_tick()
	update_preview()

func end() -> void:
	_reset()
	decor.reset()
	hide()
	ghost.facilities.preview={}
	materials=[]
	decor.hide()
	ghost.decor.chosen=""
	ghost.decor.queue_redraw()
	ghost.picking=""
	ghost.sync(game.world)
	var w=game.world
	w.zoom=_camera.zoom
	w.follow=_camera.follow
	w.at_desk=_camera.desk
	_owner=null

func cancel() -> void:
	if not visible: return
	if kind=="decor":
		decor.back()
		return
	end()
	if kind=="facility":
		game.show_page("facilities",place_from)
		return
	game.show_page("build")

func begin_facility(id:String,ids:Array,source:String) -> void:
	if visible: return
	facility_key=id
	materials=ids.duplicate()
	place_from=source
	begin("facility")

func _start_facility() -> void:
	var f=game.s.facilities
	var u:Dictionary=f.units.get(facility_key,{})
	var plan:String=u.get("plan",facility_key)
	ghost.picking="facility"
	ghost.dir=u.get("dir",1)
	_unit=u.duplicate(true)
	if not u: _charges=f.PLANS[plan][3]
	sites=[]
	if plan in f.Catalog.STORAGE:
		for x in f.Catalog.COUNTER_SITES:
			if f.blocked(game.s,x,1,ghost.dir,facility_key)=="": sites.append(Vector2i(x,1))
	for zone in f.Catalog.spans(f.expansions,plan):
		if plan in f.Catalog.STORAGE and zone[0]==1 and zone[1]<820: continue
		var half:=ceili(f.Catalog.placed_width(plan,u.get("tier",1),u.has("purchase"),zone[0],zone[1])*.5)
		var left:int=zone[1]+half
		var right:int=zone[2]-half
		while left<=right:
			var at:=Vector2i(left if half<=10 else (left+mini(right,left+12))>>1,zone[0])
			if f.blocked(game.s,at.x,at.y,ghost.dir,facility_key)=="":
				sites.append(at)
				left=at.x+half*2+3
			else: left+=4
	if sites.is_empty(): sites.append(Vector2i(1164,1))
	var selected:Vector2i=sites[0]
	if u.get("level",-1)>=0:
		selected=Vector2i(u.x,u.level)
		if not sites.has(selected): sites.append(selected)
	current=sites.find(selected)
	ghost.facilities.preview={"key":facility_key,"plan":plan,"name":u.get("name",f.Catalog.title(plan)),
		"x":selected.x,"level":selected.y,"dir":ghost.dir,"tier":u.get("tier",1),"mirror":u.get("mirror",false),"batch":{}}
	if u.has("purchase"): ghost.facilities.preview.purchase=u.purchase
	show()
	update_preview()

func _facility_preview()->void:
	var f=game.s.facilities
	var p:Dictionary=ghost.facilities.preview
	p.dir=ghost.dir
	_label=p.name
	_blocked=f.blocked(game.s,p.x,p.level,p.dir,facility_key)
	if _blocked=="" and _charges:
		_blocked=f.check(game.s,_charges,materials,false)
	p.invalid=_blocked!=""
	if not p.invalid and p.plan in f.Catalog.STORAGE:
		_capacity="柜台可售" if p.level==1 and p.x<820 else "只作储物"

func _location()->String:
	if kind=="decor": return Furnish.LEVELS[ghost.decor.at.y]
	if kind=="facility":
		var p:Dictionary=ghost.facilities.preview
		return game.s.facilities.Catalog.room_name(p.level,p.x)
	return str(Sites.SITES[ghost.site][2])

func _instructions()->String:
	var line:="方向键移位，滚轮或 R 转向"
	if kind=="facility": line+="，中键或 F 翻面"
	if _can_stow(): line+="，拖进柜里或按"+(" F" if kind=="decor" else " Delete")+" 收纳"
	return line+"。松手或回车放下，右键或 Esc 放回。"

func _arrange()->void:
	_foot=_screen(footprint())
	var bad:=_blocked!=""
	var buying:=kind=="decor" and not decor.owned()
	var price:=T.money(Furnish.ITEMS[decor.key][1]) if buying else ""
	var review:=not bad and (not _quote.is_empty() or _legacy_due and _grip.is_empty())
	var px:=T.px(T.BODY)
	confirm.disabled=bad
	confirm.visible=review
	title.visible=not _shelving
	title.text=_label
	if buying and not review: title.text+="　"+price
	if not bad and _capacity!="" and not _legacy_due: title.text+="　"+_capacity
	warning.text=_blocked if bad else _capacity if _legacy_due else ""
	warning.visible=warning.text!="" and not _shelving
	var text_width:float=T.story().get_string_size(title.text,0,-1,px).x
	text_width=maxf(text_width,T.FONT.get_string_size(warning.text,0,-1,px).x)
	var line:=T.px(T.BODY)+19
	var height:=line*(2 if warning.visible else 1)+16
	_material_lines.clear()
	if review:
		confirm.text="买下　"+price if buying else "用料安装"
		for part in _charges:
			var label:String=game.s.inv.info(part).name+" × "+str(_charges[part])
			_material_lines.append(label)
			text_width=maxf(text_width,T.print_face().get_string_size(label,0,-1,T.px(T.LINE_ITEM)).x+59.)
		text_width=maxf(text_width,T.story().get_string_size(confirm.text,0,-1,T.px(T.ACTION)).x+48.)
		height+=_material_lines.size()*line+74
	var w:=ceilf(text_width)+55.
	var left:=_foot.get_center().x-w*.5
	var top:=_foot.position.y-height-29.
	if review or top<55:
		left=_foot.end.x+30. if _foot.get_center().x<800 else _foot.position.x-30.-w
		top=_foot.get_center().y-height*.5
	_tag=Rect2(clampf(left,45.,1555.-w),clampf(top,49.,844.-height),w,height)
	title.position=_tag.position+Vector2(26,8)
	title.size=Vector2(w-48,line)
	warning.position=title.position+Vector2(0,line)
	warning.size=title.size
	confirm.position=Vector2(_tag.position.x+20,_tag.end.y-77)
	confirm.size=Vector2(w-40,65)
	confirm.accessibility_name=title.text+"。"+ "，".join(_material_lines)+"。"+confirm.text
	accessibility_name=_label+"，"+_location()+"，"+("朝左" if _facing()<0 else "朝右")
	if kind=="facility" and ghost.facilities.preview.mirror: accessibility_name+="，已翻面"
	if buying: accessibility_name+="，"+price
	if _capacity!="": accessibility_name+="，"+_capacity
	if bad: accessibility_name+="，"+_blocked
	if _returned!="": accessibility_name+="。"+_returned+"，放回了原处。"
	if review: accessibility_name+="。"+confirm.accessibility_name
	accessibility_description=_instructions()
	if _shelving: accessibility_name=_label+"，松手收进柜里"
	queue_redraw()

func _draw()->void:
	if not visible or _catalog() or not _tag.has_area(): return
	var px:=T.px(T.BODY)
	var can_stow:=_can_stow()
	if can_stow:
		var shelf:=RETURN.grow(-12)
		T.shade(self,RETURN.grow(23),Vector2(.5,.5),.74)
		Art.draw_item(self,"store",shelf,Color.WHITE if _shelving else Color(.85,.8,.74))
		if _shelving or RETURN.has_point(_pointer):
			T.carbon(self,Rect2(RETURN.position.x,RETURN.position.y-58,RETURN.size.x,55),.95)
			T.text(self,"收纳",RETURN.position.x,RETURN.position.y-20,px,T.PAPER,RETURN.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if _shelving: return
	if kind=="decor":
		for level in 4:
			if game.s.flow.modern and ((level==0 and not game.s.facilities.expansions.has("base")) or (level==3 and not game.s.facilities.expansions.has("third"))): continue
			for span in Furnish.spans(decor.key,level):
				var box:=Furnish.box(decor.key,roundi(span.x),level)
				var half:=ceili(box.size.x*.5)
				var left:int=roundi(span.x)+half
				if level==2 and game.s.flow.modern and span.x<346: continue
				if left>span.y-half: continue
				var rail:=_screen(Rect2(span.x,box.end.y+1,span.y-span.x,2.))
				draw_line(rail.position,rail.end,Color(T.GOLD,.66),2.)
	if not confirm.visible:
		var mark:=_edge()
		var bright:bool=_grip.get("edge",false) or mark.has_point(_pointer)
		var point:=mark.get_center()
		var tint:=T.RUST if confirm.disabled else T.FOCUS if bright else T.GOLD
		draw_arc(point,11,.18*PI,1.52*PI,18,Color("171715cc"),5.,true)
		draw_arc(point,11,.18*PI,1.52*PI,18,tint,2.3,true)
		T.pointer(self,point+Vector2(2,-11),tint,4.6)
	if confirm.visible:
		var p:=_foot.get_center()
		var near:=Vector2(_tag.position.x if p.x<_tag.position.x else _tag.end.x,p.y)
		draw_line(near,p,Color(T.GOLD,.38),1.4,true)
	T.carbon(self,_tag,.99 if game.panel.deep_ink else .93)
	# 物件已经归位，受阻痕迹留在刚才试过的地方。
	if _returned!="":
		var missed:=_screen(_missed)
		var corner:=Vector2(missed.get_center().x,missed.end.y)
		var width:=T.FONT.get_string_size(_returned,0,-1,px).x+48.
		var reason:=Rect2(clampf(corner.x-width*.5,38.,1562.-width),corner.y+14.,width,px+31)
		if reason.intersects(_tag) or reason.end.y>875: reason.position.y=maxf(76.,missed.position.y-reason.size.y-15.)
		draw_line(Vector2(missed.position.x,corner.y),missed.end,T.RUST,3.,true)
		T.carbon(self,reason,.97)
		T.text(self,_returned,reason.position.x,reason.position.y+px+12,px,T.RUST,width,HORIZONTAL_ALIGNMENT_CENTER)
	if confirm.visible:
		var row:=px+19
		var start:=title.position.y+row*(2 if warning.visible else 1)
		var i:=0
		for part in _charges:
			var pos:=Vector2(_tag.position.x+24,start+row*i)
			Art.stock(self,part,Rect2(pos,Vector2(row,row).floor()-Vector2(4,4)))
			draw_string(T.print_face(),pos+Vector2(row+6,row*.67),_material_lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,T.px(T.LINE_ITEM),T.PAPER)
			i+=1
		draw_line(confirm.position,confirm.position+Vector2(confirm.size.x,0),T.RULE,1.)
	if _help:
		var words:=_instructions()
		var size_px:=T.px(T.CAPTION)
		var width:=T.FONT.get_string_size(words,0,-1,size_px).x+54.
		T.carbon(self,Rect2(800-width*.5,12,width,61),.98)
		T.text(self,words,0,53,size_px,T.PAPER,1600,HORIZONTAL_ALIGNMENT_CENTER)

func _input(ev:InputEvent)->void:
	# 起始按钮随图纸退场，鼠标仍然按着。接过该次拖动直到松手或失焦。
	if _grip.get("relay",false) and (ev is InputEventMouseButton or ev is InputEventMouseMotion):
		handle(make_input_local(ev))
		get_viewport().set_input_as_handled()
		return
	if not visible or not ev is InputEventJoypadButton or not ev.pressed or not KEYS.has(ev.button_index): return
	key(KEY_DELETE if kind=="facility" and ev.button_index==JOY_BUTTON_BACK and _can_stow() else KEYS[ev.button_index])
	get_viewport().set_input_as_handled()

func key(code:int)->void:
	if not _live(): return
	if code==KEY_ESCAPE:
		cancel()
		return
	if _catalog():
		decor.keypress(code)
		return
	if code==KEY_F1:
		_help=not _help
		queue_redraw()
		return
	if code==KEY_R:
		flip()
		return
	if kind=="facility" and code==KEY_F:
		mirror_facility()
		return
	if _grip: return
	if code in [KEY_ENTER,KEY_KP_ENTER,KEY_E]:
		if confirm.visible: commit()
		else: _drop()
	elif code==KEY_DELETE or kind=="decor" and code==KEY_F: _stow()
	elif kind=="decor": decor.keypress(code)
	elif code in [KEY_A,KEY_LEFT,KEY_W,KEY_UP]: cycle(-1)
	elif code in [KEY_D,KEY_RIGHT,KEY_S,KEY_DOWN]: cycle(1)

func _edge()->Rect2:
	var centre:=Vector2(_foot.end.x+19 if _facing()>0 else _foot.position.x-19,_foot.position.y+5)
	return Rect2(centre-Vector2(18,18),Vector2(36,36))

func harbor_pointer()->int:
	if _catalog(): return decor.harbor_pointer()
	if _grip: return Input.CURSOR_DRAG
	if _edge().has_point(_pointer) or _foot.grow(8.).has_point(_pointer): return Input.CURSOR_MOVE
	return Input.CURSOR_ARROW

func _gui_input(ev:InputEvent)->void:
	if kind!="decor": handle(ev)

func handle(ev:InputEvent)->void:
	if not _live() or _catalog() or not (ev is InputEventMouseMotion or ev is InputEventMouseButton): return
	_pointer=ev.position
	queue_redraw()
	if ev is InputEventMouseMotion:
		if _grip:
			if not ev.button_mask&MOUSE_BUTTON_MASK_LEFT:
				_restore()
			else: _drag(ev.position)
		return
	if ev.button_index==MOUSE_BUTTON_LEFT:
		if ev.pressed and not ev.double_click: grab(ev.position)
		elif not ev.pressed and _grip: _release(ev.position)
	elif ev.pressed:
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				if ev.shift_pressed and kind=="facility": mirror_facility()
				else: flip()
			MOUSE_BUTTON_MIDDLE: mirror_facility()
			MOUSE_BUTTON_RIGHT: cancel()
	accept_event()

func grab(pos:Vector2,from_book:=false)->void:
	if _grip or not _live() or _catalog(): return
	var hold:=_foot.has_point(pos) and not from_book
	var edge:=not from_book and not confirm.visible and _edge().has_point(pos)
	_grip={"edge":edge,"offset":_foot.get_center()-pos if hold else Vector2.ZERO,
		"slot":current,"facing":_facing(),"centre":_foot.get_center(),"start":pos}
	if kind=="facility":
		_grip.unit=ghost.facilities.preview.duplicate(true)
		_grip.relay=from_book
	if kind=="decor": _grip.at=ghost.decor.at
	_quote={}
	_pointer=pos
	_drag(pos)

func _drag(pos:Vector2)->bool:
	if _grip.edge:
		var x:float=pos.x-_grip.centre.x
		if absf(x)>7 and signf(x)!=_facing(): flip()
		return true
	_shelving=_can_stow() and RETURN.has_point(pos)
	if _shelving:
		_arrange()
		return true
	var at:Vector2=game.world.stage.to_local(pos+_grip.offset)
	if kind=="decor":
		if not Rect2(218,165,1094,603).has_point(at): return false
		ghost.decor.at=Vector2i(roundi(at.x),clampi(floori((765.-at.y)/150.),0,3))
	elif kind=="facility":
		if at.y<165 or at.y>768 or at.x<100 or at.x>1520: return false
		_at_mouse(at)
	else:
		var found:=false
		for n in sites.size():
			if Props.area(kind,sites[n]).grow(9).has_point(at):
				found=true
				current=n
				break
		if not found: return false
	update_preview()
	return true

func _release(pos:Vector2)->void:
	if not _drag(pos):
		_restore()
		return
	if _grip.edge:
		_grip={}
		update_preview()
		return
	if _shelving:
		_restore()
		_stow()
		return
	if _blocked!="":
		var reason:=_blocked
		_missed=footprint()
		_restore()
		if _blocked=="":
			_returned=reason
			_fade=2.25
		_arrange()
		return
	_grip={}
	_drop()

func _restore()->void:
	current=_grip.slot
	_shelving=false
	if kind=="decor":
		ghost.decor.at=_grip.at
		ghost.decor.facing=_grip.facing
	else:
		ghost.dir=_grip.facing
		if kind=="facility": ghost.facilities.preview=_grip.unit
	_grip={}
	update_preview()

func _at_mouse(at:Vector2)->void:
	var p:Dictionary=ghost.facilities.preview
	p.x=roundi(at.x)
	p.level=clampi(floori((765.-at.y)/150.),0,3)
	if p.plan in game.s.facilities.Catalog.STORAGE and at.x<820 and at.y>=465 and at.y<615:
		p.level=1
		var f=game.s.facilities
		for x in f.Catalog.COUNTER_SITES:
			if not f.Catalog.drawer_face(x).grow(6).has_point(at): continue
			p.x=x
			break
	var index:=sites.find(Vector2i(p.x,p.level))
	if index>=0: current=index
