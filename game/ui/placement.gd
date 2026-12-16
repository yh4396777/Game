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
var _camera := {}
var decor = preload("res://ui/decor.gd").new()

func setup(host) -> void:
	game=host
	ghost=game.world.machines
	size=Vector2(1600,900)
	hide()
	title=T.label(self,"",Rect2(63,805,452,64),26)
	warning=T.label(self,"",Rect2(630,785,700,34),20,T.RUST,HORIZONTAL_ALIGNMENT_RIGHT)
	_button("‹",525,62,cycle.bind(-1))
	_button("›",590,62,cycle.bind(1))
	_button("R   转向",714,171,flip)
	_button("取消",1073,153,cancel)
	confirm=_button("放置",1250,274,commit,true)
	add_child(decor)
	decor.setup(self)

func _button(caption: String,x: int,width: int,cb: Callable,accent:=false) -> Button:
	var b:=T.button(self,caption,Rect2(x,817,width,61),cb,accent,24)
	b.focus_mode=Control.FOCUS_NONE
	return b

func begin(id: String) -> void:
	if (not Sites.CHOICES.has(id) and id!="decor") or game.s.away() or visible: return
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
	ghost.site=sites[current]
	title.text=Workshop.NAMES[kind]+"    "+str(Sites.SITES[ghost.site][2])
	warning.text=Sites.blocked(game.s,kind,ghost.site,ghost.dir)
	confirm.disabled=not warning.text.is_empty()
	ghost.sync(game.world)
	queue_redraw()

func cycle(offset: int) -> void:
	current=wrapi(current+offset,0,sites.size())
	update_preview()

func flip() -> void:
	ghost.dir=-ghost.dir
	update_preview()

func _draw() -> void:
	if kind=="decor": return
	T.shade(self,Rect2(0,752,1600,148),Vector2(0.5,1),0.98)
	draw_rect(Rect2(0,798,1600,102),Color("07090baa"))

func key(code: int) -> void:
	if kind=="decor":
		decor.keypress(code)
		return
	match code:
		KEY_A,KEY_LEFT,KEY_W,KEY_UP: cycle(-1)
		KEY_D,KEY_RIGHT,KEY_S,KEY_DOWN: cycle(1)
		KEY_R: flip()
		KEY_ESCAPE: cancel()
		KEY_ENTER,KEY_KP_ENTER: commit()

func _gui_input(ev: InputEvent) -> void:
	if kind=="decor": return
	if not ev is InputEventMouseButton or not ev.pressed: return
	if ev.button_index==MOUSE_BUTTON_RIGHT:
		cancel()
		return
	if ev.button_index!=MOUSE_BUTTON_LEFT: return
	var p: Vector2 = game.world.stage.to_local(ev.position)
	for n in sites.size():
		if Props.area(kind,sites[n]).grow(9).has_point(p):
			current=n
			update_preview()
			return

func end() -> void:
	hide()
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
	game.show_page("build")

func commit() -> void:
	if not visible: return
	var err := Sites.apply(game.s,kind,sites[current],ghost.dir)
	if err!="":
		warning.text=err
		return
	end()
	game.audio.cue("build")
	game._sync()
	game.toast(game.s.day.log.back())
	game.checkpoint()
