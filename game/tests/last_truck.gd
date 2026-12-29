extends SceneTree
## 撤离车独立样片。--shots 时在 FOG_TRAIL_SHOTS 输出画幅，文件名为毫秒。
const Truck=preload("res://world/last_truck.gd")
const FRAMES:=[0.,.65,1.,1.65,2.,2.5,3.,3.3,3.52,3.72,3.9,4.1,4.26,4.39,60.,60.57,60.95,61.25,61.5,61.8,62.15,62.4,63.,63.7,64.,64.5,65.,65.5,65.99]
var checked:=0
var failed:=0
func _initialize()->void:
	_run.call_deferred()

func _verify(condition:bool,description:String)->void:
	checked+=1
	if not condition:
		failed+=1
		push_error(description)

func _run()->void:
	var shots:=DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args()
	var folder:=OS.get_environment("FOG_TRAIL_SHOTS")
	if folder.is_empty(): folder=ProjectSettings.globalize_path("user://truck")
	if shots: DirAccess.make_dir_recursive_absolute(folder)
	var stamp:=Time.get_ticks_usec()
	var stage:=Truck.new()
	root.add_child(stage)
	print("装车耗时 %d ms" % ((Time.get_ticks_usec()-stamp)/1000))
	var border:=ColorRect.new()
	border.color=Color.BLACK
	border.size=Vector2(1600,900)
	root.add_child(border)
	var frame:=Sprite2D.new()
	frame.centered=false
	frame.texture=stage.get_texture()
	frame.position.y=120
	var negative:=ShaderMaterial.new()
	negative.shader=preload("res://art/pickup/negative.gdshader")
	negative.set_shader_parameter("tin_plate",preload("res://art/pickup/receipt.png"))
	negative.set_shader_parameter("exposure",1.12)
	frame.material=negative
	root.add_child(frame)
	_verify(stage.size==Vector2i(1600,660),"画幅")
	_verify(stage.wheels.size()==6 and stage.doors.size()==2,"车轴和门轴")
	var x:=-50.
	var last:=Vector2(PI,PI)
	for at in FRAMES:
		var t:float=at
		stage.pose(t)
		if t==60.: x=0.
		_verify(stage.engine.position.x>=x,"倒车 %f" % t)
		x=stage.engine.position.x
		for wheel in stage.wheels:
			_verify(is_equal_approx(wheel.global_position.y,Truck.RADIUS),"车轮离地 %f" % t)
		var angle:=Vector2(absf(stage.doors[0].rotation.y),absf(stage.doors[1].rotation.y))
		if t<60. or t>=Truck.DEPART:
			_verify(angle.is_zero_approx(),"车门未闭 %f" % t)
		elif t<Truck.DEPART:
			_verify(angle.x<=last.x and angle.y<=last.y,"车门回弹 %f" % t)
			last=angle
		_verify(stage.vic.visible==(t>=60.),"留在车外的人")
		if t>=60.:
			_verify(stage.vic.position.is_equal_approx(Truck.VIC_SPOT),"老雷脚底打滑")
		if t==60.:
			print("米洛 ",stage.milo.head.global_position," ",stage.milo.hips.global_position," ",stage.milo.joints.Boot1.global_position)
			print("老雷 ",stage.vic.head.global_position," ",stage.vic.hips.global_position," ",stage.vic.joints.Boot1.global_position)
		if shots:
			negative.set_shader_parameter("grain_frame",floorf(t*24.))
			await process_frame
			await RenderingServer.frame_post_draw
			var photo:=root.get_texture().get_image()
			_verify(photo.save_png(folder.path_join("%05d.png"%roundi(t*1000.)))==OK,"导出 %f"%t)
	# 整段逐帧检查镜头轴、机位、出画时刻及镜像的接地点。
	var field:=Rect2(Vector2.ZERO,Vector2(stage.size))
	for index in range(0,24*11):
		var t:=float(index)/24.
		if index>=24*5: t+=55.
		elif t>4.4: continue
		stage.pose(t)
		var tyre:=stage.wheels[0].global_position-Vector3.UP*Truck.RADIUS
		var a:=stage.camera.unproject_position(tyre)
		var b:=stage.reflected.unproject_position(tyre)
		if not stage.camera.is_position_behind(tyre):
			_verify(absf(a.x-b.x)<.15 and absf(a.y+b.y-stage.size.y)<.15,"镜像悬空 %.2f"%t)
		if t<3.05:
			var p:=stage.camera.unproject_position(stage.engine.position+Vector3(3.6,1.32,0))
			_verify(field.has_point(p),"车头过早出画 %.2f"%t)
		if t>=60.:
			_verify(field.has_point(stage.camera.unproject_position(stage.vic.head.global_position)),"老雷被截 %.2f"%t)
		if t>=60. and t<61.4:
			_verify(field.has_point(stage.camera.unproject_position(stage.milo.head.global_position)),"车内看不见米洛 %.2f"%t)
		if t>=65.:
			var p:=stage.camera.unproject_position(stage.engine.position+Vector3(-3.54,1.2,-1.22))
			_verify(p.x>=stage.size.x,"车尾未离开画面 %.2f"%t)
	stage.size=Vector2i(1920,792)
	stage.pose(60.57)
	_verify(stage.size==stage.mirror.size,"高分辨率反射与画幅不符")
	stage.size=Vector2i(1600,660)
	stage.pose(60.57)
	var eye:=stage.milo.head.global_transform
	var lens:=stage.camera.global_transform
	stage.pose(65.41)
	stage.pose(.14)
	stage.pose(60.57)
	_verify(stage.milo.head.global_transform.is_equal_approx(eye),"倒带后米洛变姿")
	_verify(stage.camera.global_transform.is_equal_approx(lens),"倒带后机位变化")
	stage.pose(60.1,true)
	var frozen:=stage.milo.head.global_transform
	stage.pose(61.,true)
	_verify(stage.milo.head.global_transform.is_equal_approx(frozen),"减少动态时人物仍在移动")
	stage.free()
	frame.free()
	border.free()
	await process_frame
	print("撤离车 %d 项检查，失败 %d" % [checked,failed])
	quit(int(failed>0))
