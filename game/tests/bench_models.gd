extends SceneTree
## Independent geometry and lighting study. Add -- --shots for front, open
## rear and reverse-cover views. This script never starts a game session.
const Cabinet = preload("res://world/bench_models.gd")
const Device = preload("res://shop/device.gd")
const Stage = preload("res://world/bench_stage.gd")
var shots := false
var folder := ""
var errors := 0
var camera: Camera3D

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, issue: String) -> void:
	if not ok:
		push_error(issue)
		errors+=1

func _frame(key: String, angle: Vector3) -> void:
	if not shots: return
	camera.position=angle
	camera.look_at(Vector3.ZERO)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var photo:=root.get_texture().get_image()
	_check(photo.save_png(folder.path_join(key+".png"))==OK,key)

func _light(at: Vector3, tint: Color, power: float, deep: bool) -> void:
	var light:=DirectionalLight3D.new()
	root.add_child(light)
	light.position=at
	light.look_at(Vector3.ZERO)
	light.light_color=tint
	light.light_energy=power
	light.shadow_enabled=deep
	light.directional_shadow_max_distance=16.

func _reach(item: Dictionary) -> void:
	var stage:=Stage.new()
	root.add_child(stage)
	stage.setup({"bench":null},item)
	var initial: Array=item.view
	for yaw in [0.,-.28,.28]:
		for part in stage.model.pieces.values(): part.show()
		for rear in [false,true]:
			item.view=[PI+yaw if rear else yaw,.14 if rear else initial[1],1.,0.,0.]
			stage.pose()
			for slot in ["screw","cover","plug","board","speaker","tone","swing"] if rear else ["knob","grill","blade"]:
				if not stage.pivots.has(slot): continue
				var hit:=stage.pick(stage.project(slot))
				_check(hit==slot,"%s / %s hit %s, angle %s"%[item.model,slot,hit,yaw])
				stage.model.pieces[slot].hide()
	item.view=initial
	stage.free()

func _run() -> void:
	shots="--shots" in OS.get_cmdline_user_args()
	if shots:
		folder=ProjectSettings.globalize_path("res://../build/bench-models").simplify_path()
		DirAccess.make_dir_recursive_absolute(folder)
		camera=Camera3D.new()
		root.add_child(camera)
		root.msaa_3d=Viewport.MSAA_4X
		camera.fov=30.
		camera.environment=Environment.new()
		camera.environment.background_mode=Environment.BG_COLOR
		camera.environment.background_color=Color("182226")
		camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		camera.environment.ambient_light_color=Color("c7dde7")
		camera.environment.ambient_light_energy=.43
		_light(Vector3(-3,4,3),Color("ffddb1"),1.57,true)
		_light(Vector3(3,2,-4),Color("aed6ed"),1.13,true)
	var cabinet:=Cabinet.new()
	root.add_child(cabinet)
	for kind in ["receiver","turntable","port_box","desk_fan"]:
		var item:=Device.make({"id":"G197","kind":kind,"origin":"test","q":78})
		var key:String=item.model
		var t:=Time.get_ticks_msec()
		cabinet.build(key,item.parts,item.id)
		print(key," ",Time.get_ticks_msec()-t," ms")
		for slot in ["body"]+Device.SLOTS[key]:
			_check(cabinet.pieces.has(slot) and cabinet.pieces[slot].get_child_count()>0,key+"/"+slot)
		_check(cabinet.plate_size.x>0. and cabinet.floor_y<0.,key)
		cabinet.animate(.5,true,1,true)
		cabinet.set_tuning(.28)
		await _frame(key+"-front",Vector3(-2.4,2.2,7.96) if key not in ["record","box"] else Vector3(-2.4,4.31,7.44))
		cabinet.animate(.7,false,0,false)
		if key=="record":
			cabinet.set_disc_lift(.91,.79)
			cabinet.animate(.27,false,1,false)
			_check(cabinet._spin.position.y>cabinet.disc_center.y+.6,"抬起唱片")
			_check(cabinet._pressings[1].visible and not cabinet._pressings[0].visible,"第二张样片")
			await _frame(key+"-lift",Vector3(1.27,4.23,7.48))
			cabinet.set_disc_lift(0.,0.)
			_check(cabinet._spin.position.is_equal_approx(cabinet.disc_center),"复位唱片")
		cabinet.set_turn(Device.TURNS)
		await _frame(key+"-back",Vector3(1.57,.831,-7.7))
		cabinet.pieces.screw.hide()
		cabinet.pieces.cover.hide()
		await _frame(key+"-open",Vector3(-.66,.06,-6.14))
		if key=="record":
			for slot in cabinet.pieces: cabinet.pieces[slot].visible=slot=="cover"
			await _frame(key+"-inside",Vector3(0,.06,3.29))
		if key=="fan":
			cabinet.pieces.grill.hide()
			await _frame(key+"-blade",Vector3(2.72,1.2,7.74))
		_reach(item)
	cabinet.queue_free()
	await process_frame
	quit(1 if errors else 0)
