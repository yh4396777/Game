extends RefCounted
## 夜探保留 1600×900 的中央操作区，把窗口多出的横向或纵向空间让给场景。
const BASE := Vector2(1600, 900)
var expanded := false
var _switching := false

static func rect(m: CanvasItem) -> Rect2:
	if not m.is_inside_tree():
		return Rect2(Vector2.ZERO, BASE)
	var window := m.get_window()
	var size := window.get_visible_rect().size if window.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND else BASE
	if size.x<=0. or size.y<=0.: size=BASE
	return Rect2((BASE-size)*.5, size)

# 手机、轮盘和确认框只延展整屏底色。控件的大小与点击区域保留原布局。
static func backdrop(control: Control) -> Rect2:
	var window := control.get_window()
	if not window.size_changed.is_connected(control.queue_redraw):
		window.size_changed.connect(control.queue_redraw)
	return rect(control)

func sync(game) -> void:
	# 第一天白天清仓也会离店，沿用开场构图。
	var night:bool = game.world.visible and game.s.away() and game.s.flow.stage != "walk"
	if night == expanded: return
	expanded = night
	_switching = true
	var window:Window = game.get_window()
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if night else Window.CONTENT_SCALE_ASPECT_KEEP
	_switching = false
	resize(game)

func resize(game) -> void:
	if _switching: return
	var m = game.world
	var frame := rect(m)
	# 视口本身同时变换 CanvasLayer、场景和原始鼠标事件。控件的局部坐标、
	# 轮盘的圆心以及 stage.to_local 收到的点始终属于同一个坐标系。
	game.get_window().global_canvas_transform = Transform2D(0., -frame.position)
	for layer:Control in [m._finish, m._curtain]:
		layer.position = frame.position
		layer.size = frame.size
	# 暂停、读信或失焦时没有世界时钟。窗口变动只更新投影，不推进剧情与人物。
	m.building.reframe(m)
	m._night_exposure.reframe(m)
	game.beam.fit(frame)
	m.marks.queue_redraw()
	if m.lens._front: m.lens._front.queue_redraw()
	if m.weather._spray: m.weather._spray.queue_redraw()
	m.street.queue_redraw()
	m.pier.queue_redraw()

func restore(window:Window) -> void:
	if not expanded: return
	expanded = false
	window.global_canvas_transform = Transform2D.IDENTITY
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
