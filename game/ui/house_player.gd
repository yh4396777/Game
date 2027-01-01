extends SubViewport
## 报幕桌上的备份唱机。与修理台共用机身和唱臂，只跟实际声音走，不产生播放结果。
const Player=preload("res://world/bench_models.gd")
const Props=preload("res://ui/counter_props.gd")
var box:=Player.new()
var sound:AudioStreamPlayer
var _live:=false

func mount(owner_node:Control,voice:AudioStreamPlayer,near:bool)->void:
	size=Vector2i(534,378) if near else Vector2i(326,230)
	own_world_3d=true
	transparent_bg=true
	gui_disable_input=true
	msaa_3d=Viewport.MSAA_2X
	owner_node.add_child(self)
	add_child(box)
	box.build("record",{},"","空  座" if near or voice else "")
	sound=voice
	_live=voice!=null
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=3.38
	add_child(camera)
	camera.position=Vector3(1.84 if near else -1.41,4.3 if near else 2.9,9.)
	camera.look_at(Vector3(0,-.103,.055))
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-51,-29,0)
	sun.light_color=Color("ffe1ba")
	sun.light_energy=1.26
	add_child(sun)
	var bounce:=OmniLight3D.new()
	bounce.position=Vector3(-3,3,-2)
	bounce.omni_range=9.
	bounce.light_color=Color("b1cfe4")
	bounce.light_energy=.72
	add_child(bounce)
	if not _live:
		render_target_update_mode=SubViewport.UPDATE_ONCE
		set_process(false)

func _process(delta:float)->void:
	if not _live or not is_instance_valid(sound) or sound.stream_paused: return
	box.animate(delta,sound.playing,0,sound.playing)

func paint(canvas:CanvasItem,bounds:Rect2,lit:bool)->void:
	var foot:=Vector2(bounds.get_center().x,bounds.end.y-bounds.size.y*.125)
	Props.shadow(canvas,foot,bounds.size.x*.914)
	canvas.draw_texture_rect(get_texture(),bounds,false,Color.WHITE if lit else Color("d2c6b7"))
