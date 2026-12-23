extends SceneTree
## 七类街景通路和两种换景口。-- --shots 保存底端、运行中、顶端三个机位。
const Props = preload("res://world/vertical_props.gd")
const PropLight = preload("res://world/prop_light.gd")
const Street = preload("res://art/street.png")
const TYPES := ["steps","escalator","heap","lift","pipe","spiral","drop","up","down"]
var progress := 0.
var draws := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _draw(c: Node2D) -> void:
	var light := PropLight.sample(Color("94b0ce"), Color("f5c889"), Vector2(-.8,-1.), .4,.93,.62)
	for j in 3:
		var y := 263+j*300
		c.draw_texture_rect_region(Street,Rect2(0,y-263,1600,300),Rect2(0,479,1672,300),Color("777f8a"))
		for i in 3:
			var foot := Vector2(267+i*533,y)
			var kind: String = TYPES[j*3+i]
			if kind in ["up","down"]:
				Props.gate(c,foot,kind=="up",light)
			else:
				var left := foot-Vector2(226,150)
				var right := foot+Vector2(226,-150)
				var a := foot+Vector2(-33,-150) if kind=="drop" else right
				Props._beam(c,left,a,10.,Color(1.36,1.43,1.48))
				if kind=="drop": Props._beam(c,foot+Vector2(49,-150),right,10.,Color(1.36,1.43,1.48))
				Props.draw(c,kind,foot,light,progress*2.5,progress)
				Props.foreground(c,kind,foot,light,progress)
			draws += 1

func _run() -> void:
	var c := Node2D.new()
	c.draw.connect(_draw.bind(c))
	root.add_child(c)
	var capture := DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	var folder := ProjectSettings.globalize_path("res://../build/trail-map").simplify_path()
	if capture: DirAccess.make_dir_recursive_absolute(folder)
	for phase in [0.,.5,1.]:
		var prior := draws
		progress = phase
		c.queue_redraw()
		for n in 3: await process_frame
		if capture:
			await RenderingServer.frame_post_draw
			var file := "vertical-%d.png" % roundi(phase*100)
			if root.get_texture().get_image().save_png(folder.path_join(file))!=OK: failed += 1
		if draws-prior < TYPES.size():
			push_error("没有绘制全部通路")
			failed += 1
	print("Vertical props: %d draws, %d failures" % [draws,failed])
	quit(int(failed>0))
