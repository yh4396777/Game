extends Control
const T = preload("res://ui/theme.gd")
const Sites = preload("res://shop/placement.gd")
const Workshop = preload("res://shop/workshop.gd")
const Props = preload("res://world/machines.gd")
var game
var ghost
var kind := ""
var sites: Array
var current := 0
var title: Label
var warning: Label
var confirm: Button
var rotate_tool: Button
var mirror_tool: Button
var facility_key:=""
var materials:Array=[]
var place_from:=""
var _camera := {}
var decor = preload("res://ui/decor.gd").new()

func setup(host) -> void:
	game=host
	ghost=game.world.machines
	size=Vector2(1600,900)
	hide()
	title=T.label(self,"",Rect2(76,787,432,64),26)
	title.add_theme_font_override("font",T.story())
	warning=T.label(self,"",Rect2(92,714,1416,62),20,T.RUST,HORIZONTAL_ALIGNMENT_RIGHT)
	_button("‹",525,62,cycle.bind(-1))
	_button("›",590,62,cycle.bind(1))
	rotate_tool=_button("转向",714,171,flip)
	mirror_tool=_button("镜像",897,154,mirror_facility)
	_button("取消",1073,153,cancel)
	confirm=_button("放置",1250,274,commit,true)
	add_child(decor)
	decor.setup(self)

func _button(caption: String,x: int,width: int,cb: Callable,accent:=false) -> Button:
	var b:=T.button(self,caption,Rect2(x,788,width,61),cb,accent,24)
	b.focus_mode=Control.FOCUS_NONE
	return b

func begin(id: String) -> void:
	if (not Sites.CHOICES.has(id) and id not in ["decor","facility"]) or game.s.away() or visible: return
	kind=id
	var w=game.world
	_camera={"zoom":w.zoom,"follow":w.follow,"desk":w.at_desk}
	if w.follow or w.closeup.visible: w.camera()
	w.zoom=1.0
	w.follow=false
	w.at_desk=false
	game.panel.clear()
	game.hud.refresh(true)
	game.notice.hide()
	for control in get_children():
		if control!=decor: control.visible=kind!="decor"
	rotate_tool.text="R   转向" if game.panel.show_keys else "转向"
	for child in get_children():
		if child is Button: child.add_theme_font_size_override("font_size",T.px(24 if child==confirm else 22))
	title.add_theme_font_size_override("font_size",T.px(24))
	warning.add_theme_font_size_override("font_size",T.px(22))
	mirror_tool.visible=kind=="facility"
	if kind=="facility":
		_start_facility()
		return
	if kind=="decor":
		show()
		decor.catalog()
		return
	sites=Sites.CHOICES[kind]
	current=sites.find(Sites.site(game.s,kind))
	ghost.picking=kind
	ghost.dir=Sites.facing(game.s,kind)
	confirm.text="移到这里" if Sites.built(game.s,kind) else "施工    1 小时"
	show()
	update_preview()

func update_preview() -> void:
	warning.add_theme_color_override("font_color",T.RUST)
	if kind=="facility":
		_facility_preview()
		return
	ghost.site=sites[current]
	title.text=Workshop.NAMES[kind]+"    "+str(Sites.SITES[ghost.site][2])
	warning.text=Sites.blocked(game.s,kind,ghost.site,ghost.dir)
	var new_build:=not Sites.built(game.s,kind)
	if new_build and warning.text.is_empty():
		var missing:=PackedStringArray()
		for part in Workshop.COSTS[kind]:
			var shortfall:int=Workshop.COSTS[kind][part]-game.s.inv.count_kind(part)
			if shortfall>0: missing.append("%s × %d"%[game.s.inv.info(part).name,shortfall])
		if not missing.is_empty(): warning.text="缺　"+"　".join(missing)
	confirm.disabled=not warning.text.is_empty()
	if new_build and not confirm.disabled and game.s.day.misses_opening():
		warning.text="完工将错过今天营业"
	ghost.sync(game.world)
	queue_redraw()

func cycle(offset: int) -> void:
	current=wrapi(current+offset,0,sites.size())
	if kind=="facility":
		ghost.facilities.preview.x=sites[current].x
		ghost.facilities.preview.level=sites[current].y
	game.audio.focus_tick()
	update_preview()

func flip() -> void:
	ghost.dir=-ghost.dir
	game.audio.focus_tick()
	update_preview()

func _draw() -> void:
	if kind=="decor": return
	T.shade(self,Rect2(-60,706,1720,194),Vector2(.5,1),.85)
	T.carbon(self,Rect2(44,774,1512,92),.93)
	if not warning.text.is_empty():
		var width:=T.FONT.get_string_size(warning.text,0,-1,T.px(22)).x+62
		T.carbon(self,Rect2(1540-width,710,width,69),.94)

func key(code: int) -> void:
	if kind=="decor":
		decor.keypress(code)
		return
	match code:
		KEY_F: mirror_facility()
		KEY_A,KEY_LEFT,KEY_W,KEY_UP: cycle(-1)
		KEY_D,KEY_RIGHT,KEY_S,KEY_DOWN: cycle(1)
		KEY_R: flip()
		KEY_ESCAPE: cancel()
		KEY_ENTER,KEY_KP_ENTER: commit()

func _gui_input(ev: InputEvent) -> void:
	if kind=="decor": return
	if kind=="facility" and ev is InputEventMouseMotion:
		if ev.position.y<773: _at_mouse(ev.position)
		return
	if not ev is InputEventMouseButton or not ev.pressed: return
	if ev.button_index==MOUSE_BUTTON_RIGHT:
		cancel()
		return
	if ev.button_index!=MOUSE_BUTTON_LEFT: return
	if kind=="facility":
		if ev.position.y<773:
			_at_mouse(ev.position)
			commit()
		return
	var p: Vector2 = game.world.stage.to_local(ev.position)
	for n in sites.size():
		if Props.area(kind,sites[n]).grow(9).has_point(p):
			current=n
			update_preview()
			return

func end() -> void:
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

func cancel() -> void:
	if not visible: return
	if kind=="decor":
		decor.keypress(KEY_ESCAPE)
		return
	end()
	if kind=="facility":
		game.show_page("facilities",place_from)
		return
	game.show_page("build")

func commit() -> void:
	if not visible or confirm.disabled: return
	var err:=""
	var tip:=""
	if kind=="facility":
		var p:Dictionary=ghost.facilities.preview
		var f=game.s.facilities
		if not f.Catalog.decor(p.plan) and not f.units.values().any(func(u):return u.plan==p.plan and u.level>=0):
			var use:String="按 "+preload("res://ui/keymap.gd").label(KEY_E) if game.panel.show_keys else ""
			tip=f.Catalog.room_name(p.level,p.x)+"已装好。走近"+use+"操作"
		err=game.s.facilities.place(game.s,facility_key,materials,p.x,p.level,p.dir,p.mirror)
	else: err=Sites.apply(game.s,kind,sites[current],ghost.dir)
	if err!="":
		warning.add_theme_color_override("font_color",T.RUST)
		warning.text=err
		queue_redraw()
		return
	if kind=="facility": game.s.changed()
	end()
	game.audio.cue("build")
	game._sync()
	game.toast(game.s.day.log.back() if tip=="" else tip)
	game.checkpoint()

func begin_facility(id:String,ids:Array,source:String) -> void:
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
	rotate_tool.text="R  转向" if game.panel.show_keys else "转向"
	mirror_tool.text="F  镜像" if game.panel.show_keys else "镜像"
	confirm.text="确认安装" if not u or u.level<0 else "移到这里"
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

func _facility_preview() -> void:
	var f=game.s.facilities
	var p:Dictionary=ghost.facilities.preview
	p.dir=ghost.dir
	title.text=p.name+"　"+f.Catalog.room_name(p.level,p.x)
	warning.text=f.blocked(game.s,p.x,p.level,p.dir,facility_key)
	if warning.text=="" and not f.units.has(facility_key):
		warning.text=f.check(game.s,f.PLANS[p.plan][3],materials,false)
	p.invalid=warning.text!=""
	confirm.disabled=p.invalid
	if not p.invalid:
		warning.add_theme_color_override("font_color",T.MINT)
		if p.plan in f.Catalog.STORAGE:
			warning.text="柜中货品可参与售货" if p.level==1 and p.x<820 else "这里仅作储物，移到售货区才能售货"
		if materials and not f.units.has(facility_key):
			var cost:String="安装消耗　"+f.Catalog.list_text(game.s.inv,f.PLANS[p.plan][3])
			warning.text=cost if warning.text.is_empty() else cost+"　　　"+warning.text
	ghost.sync(game.world)
	queue_redraw()

func _at_mouse(pos:Vector2) -> void:
	var at:Vector2=game.world.stage.to_local(pos)
	var p:Dictionary=ghost.facilities.preview
	p.x=roundi(at.x)
	p.level=clampi(roundi((765.-at.y-42.)/150.),0,3)
	# Match the projected drawer face to its approach point behind the counter.
	if p.plan in game.s.facilities.Catalog.STORAGE and at.x<820 and at.y>=465 and at.y<615:
		p.level=1
		var f=game.s.facilities
		for x in f.Catalog.COUNTER_SITES:
			if not f.Catalog.drawer_face(x).grow(6).has_point(at): continue
			p.x=x
			break
	update_preview()

func mirror_facility() -> void:
	if kind!="facility": return
	var p:Dictionary=ghost.facilities.preview
	p.mirror=not p.mirror
	update_preview()
