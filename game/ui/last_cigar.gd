extends "res://ui/film_controls.gd"
## 西巷九号。图上只有住院单本身的字；两楼和桌面共用雨声和同一段低音。
const Desk=preload("res://world/cigar_desk.gd")
const DURATION:=8.
var desk:Desk
var rain:AudioStreamPlayer
var touch:AudioStreamPlayer
var plate:TextureRect
var wash:=ShaderMaterial.new()

func _ready()->void:
	touch=AudioStreamPlayer.new()
	plate=TextureRect.new()
	super()
	plate.position=Vector2(0,100)
	plate.size=Vector2(1600,660)
	plate.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	plate.mouse_filter=MOUSE_FILTER_IGNORE
	plate.show_behind_parent=true
	wash.shader=preload("res://art/west_lane/window_pass.gdshader")
	plate.material=wash
	add_child(plate)
	touch.bus=&"HarborAmbience"
	touch.stream=preload("res://art/foley/enamel.wav")
	touch.pitch_scale=.86
	touch.volume_db=-13.
	add_child(touch)

func begin(reduce:bool,big:bool,ink:bool,shortcuts:bool,review:=false)->void:
	quiet=reduce
	large=big
	deep=ink
	keys=shortcuts
	paused=false
	background=false
	preview=review
	_press=-1
	_hover=-1
	_hint_time=-1.
	mouse_default_cursor_shape=CURSOR_ARROW
	if not desk:
		desk=Desk.new()
		var w:=clampi(roundi(get_viewport().get_texture().get_size().x),1600,3200) if DisplayServer.get_name()!="headless" else 1600
		desk.size=Vector2i(w,roundi(w*660./1600.))
		add_child(desk)
		plate.texture=desk.get_texture()
	desk.typography(big,ink)
	show()
	set_process_input(not preview)
	seek_picture(0.)
	if not preview:
		if doorway: doorway.start_film()
		if rain: rain.stream_paused=false

func seek_picture(at:float)->void:
	elapsed=clampf(at,0.,DURATION)
	desk.pose(elapsed,quiet)
	wash.set_shader_parameter("sweep",smoothstep(4.1,6.63,elapsed) if not quiet else 0.)
	accessibility_name="盒里只剩碎烟叶。" if elapsed<4. else "旧纸上画着桥。两盏红灯，右边一盏缺了半边。"
	queue_redraw()

func advance(delta:float)->void:
	if not visible or paused or background: return
	if elapsed<1.45 and 1.45<=elapsed+delta and not preview and delta<.6: touch.play()
	seek_picture(elapsed+delta)
	if elapsed>=DURATION: finish()

func suspend(lost:bool)->void:
	super(lost)
	if rain and not preview: rain.stream_paused=lost or paused
	touch.stream_paused=lost or paused

func finish()->void:
	if not visible: return
	touch.stop()
	touch.stream_paused=false
	plate.texture=null
	if desk:
		desk.queue_free()
		desk=null
	super()

func _draw()->void:
	draw_rect(Rect2(0,0,1600,100),Color("060c0f"))
	draw_rect(Rect2(0,760,1600,140),Color("060c0f"))
	var dark:=1.-smoothstep(0.,.45,elapsed)+smoothstep(DURATION-.45,DURATION,elapsed)
	if dark>0.: draw_rect(Rect2(0,0,1600,900),Color(Color.BLACK,dark))
	_buttons()
