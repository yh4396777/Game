extends Control
## Title screen has its own clock. No movement, trade, save or narrative hooks here.
signal choose(id: String)
const T=preload("res://ui/theme.gd")
const SHOP=preload("res://art/opening.png")
const BRASS=preload("res://art/west_lane/brass.png")
const RUBBING=preload("res://ui/title_ink.gdshader")
var _ink:=ShaderMaterial.new()
var _buttons:Array[Button]=[]
var _selection:=0
signal moved
var _elapsed:=0.0
var _quiet:=false
var _large:=false
var _waiting:=false
var _restore:=""
var _group:=Control.new()
var _key:Sprite2D
var _selected_at:=-1.
var _last_mouse:=Vector2.INF
var _light:=GradientTexture2D.new()

func _ready() -> void:
	hide()
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_STOP
	_group.size=size
	_group.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(_group)
	_ink.shader=RUBBING
	_light.width=96
	_light.height=96
	_light.fill=GradientTexture2D.FILL_RADIAL
	_light.fill_from=Vector2(.5,.5)
	_light.fill_to=Vector2(1,.5)
	_light.gradient=Gradient.new()
	_light.gradient.colors=PackedColorArray([Color.WHITE,Color("ffffff27"),Color("ffffff00")])
	_light.gradient.offsets=PackedFloat32Array([0,.46,1])
	set_process(false)

func present(resume: bool,has_slots: bool,large: bool,quiet: bool) -> void:
	for c in _group.get_children():
		_group.remove_child(c)
		c.queue_free()
	_buttons.clear()
	_quiet=quiet
	_large=large
	show()
	set_process(true)
	# 杂货铺的钥匙和菜单同进同退，开始后只留下雨里的门灯。
	_key=Sprite2D.new()
	_key.texture=BRASS
	_key.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_key.scale=Vector2.ONE*(76. if large else 66.)/BRASS.get_width()
	_key.modulate=Color(1.37,1.33,1.23)
	_selected_at=-1.
	_group.add_child(_key)
	_heading("雾港",112,146,164,7)
	_heading("杂货铺",133,352,51,49)
	var rows := []
	if resume: rows.append(["继续游戏","resume"])
	rows.append(["开始游戏" if not resume else "新的故事","begin"])
	if has_slots: rows.append(["读取存档","load_menu"])
	rows.append(["设置","settings"])
	if not OS.has_feature("web"): rows.append(["退出游戏","exit_game"])
	var y:=453 if rows.size()>=4 else 493
	for i in rows.size():
		var button:=Button.new()
		_group.add_child(button)
		# 钥匙和原位文字同属一个点击区。
		button.position=Vector2(52,y+66*i)
		button.size=Vector2(362,60)
		button.accessibility_name=rows[i][0]
		button.set_meta("intent",rows[i][1])
		button.flat=true
		for state in ["normal","hover","focus","pressed","hover_pressed"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.focus_entered.connect(_select.bind(i))
		button.pressed.connect(_activate.bind(rows[i][1]))
		_buttons.append(button)
		var label:=T.label(button,rows[i][0],Rect2(95,0,244,60),39 if large else 26,T.SOFT)
		label.add_theme_font_override("font",T.display())
	_selection=0
	if _restore!="":
		for i in _buttons.size():
			if _buttons[i].get_meta("intent")==_restore: _selection=i
	_restore=""
	reveal()

func _heading(body: String,x: float,y: float,px: int,space: int) -> void:
	var face:=FontVariation.new()
	face.base_font=T.display()
	face.spacing_glyph=space
	face.variation_embolden=.14 if px>60 else .08
	var title:=T.label(_group,body,Rect2(x,y,465,px*1.12),px,Color("ebe5d6"))
	title.material=_ink
	title.add_theme_font_override("font",face)

func _select(index: int) -> void:
	if _selection!=index:
		moved.emit()
		_selected_at=_elapsed
	_selection=index
	_key.position=Vector2(97,_buttons[index].position.y+31)
	for i in _buttons.size():
		var selected:=i==index
		_buttons[i].get_child(0).add_theme_color_override("font_color",T.FOCUS if selected else T.SOFT)
	queue_redraw()

func _activate(id: String) -> void:
	if not visible or _waiting: return
	_waiting=true
	_restore=id if id in ["settings","load_menu"] else ""
	_group.hide()
	queue_redraw()
	choose.emit(id)

func reveal() -> void:
	_waiting=false
	_group.show()
	_last_mouse=get_local_mouse_position()
	_buttons[_selection].grab_focus()
	_select(_selection)

func close() -> void:
	_restore=""
	_waiting=true
	hide()
	set_process(false)

func _input(event: InputEvent) -> void:
	if not visible or _waiting: return
	if event is InputEventMouseMotion:
		if event.position.distance_to(_last_mouse)<1.: return
		_last_mouse=event.position
		for b in _buttons:
			if b.get_rect().has_point(event.position): b.grab_focus()
	if not event is InputEventKey or not event.pressed: return
	get_viewport().set_input_as_handled()
	if event.echo: return
	match event.keycode:
		KEY_UP,KEY_W: _buttons[wrapi(_selection-1,0,_buttons.size())].grab_focus()
		KEY_DOWN,KEY_S,KEY_TAB: _buttons[(_selection+1)%_buttons.size()].grab_focus()
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E: _buttons[_selection].pressed.emit()
		KEY_ESCAPE: _buttons[0].grab_focus()

func _process(dt: float) -> void:
	if _quiet: return
	_elapsed+=dt
	if not _waiting:
		var settle:=smoothstep(0.,.18,_elapsed-_selected_at)
		_key.position.x=lerpf(91.,97.,settle)
		_key.rotation=lerpf(-.095,0.,settle)
	queue_redraw()

func _draw() -> void:
	if not visible: return
	draw_texture_rect(SHOP,Rect2(Vector2.ZERO,size),false,Color("e7ebee"))
	T.shade(self,Rect2(0,0,692,900),Vector2(.04,.56),.53)
	T.shade(self,Rect2(0,675,1600,225),Vector2(.55,1),.54)
	var t:=0.0 if _quiet else _elapsed
	# Only the halo, rain and drops change. Ink, perspective and the waiter's silhouette stay still.
	draw_texture_rect(_light,Rect2(1035,214,294,232),false,Color("ffae54",.13+.024*sin(t*2.1)))
	for j in 2:
		var lines:=PackedVector2Array()
		for n in (242 if j==0 else 68):
			var y:=fposmod(71.56*n+(373+j*240+n%5*52)*t,967.)-37
			var x:=fposmod(n*331.33+n*n*.133+.084*y+12*sin(t*.71+j),1618.)-8
			if j==0 and (x<475 or x>810): continue
			if x<423 and y<755: continue
			var a:=Vector2(x,y)
			lines.append(a)
			lines.append(a+Vector2(.09,1)*(7+n%8+14*j))
		if not lines.is_empty(): draw_multiline(lines,Color("c7d6db",.137 if j==0 else .115),.65+j*.4,true)
	for i in 78:
		var p:=Vector2(416.+fposmod(i*137.981,1134.),702.+fposmod(i*51.6,157.))
		var age:=fposmod(i*.81+t*1.17,1.)
		draw_set_transform(p,0,Vector2(1,.18))
		draw_arc(Vector2.ZERO,3+age*18,0,TAU,22,Color("cad4db",.22*(1.-age)),1.2,true)
	draw_set_transform(Vector2.ZERO)
	if _waiting: return
	# An old harbour stamp — lighthouse with two cut waves.
	draw_set_transform(Vector2(467,293),-.064)
	draw_rect(Rect2(-17,-26,34,52),Color("9e4432eb"))
	draw_rect(Rect2(-14,-23,28,45),Color("dba48293"),false,1.0)
	T.stamp(self,"beacon",Vector2(467,290),Color("e6cab2"),14)
	draw_set_transform(Vector2.ZERO)
