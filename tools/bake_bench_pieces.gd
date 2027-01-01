extends SceneTree
## 用现有拆机模型生成旧货行与零件盒共用的 18 张缩图。
## godot --path game --script ../tools/bake_bench_pieces.gd -- <已存在的输出目录>
## 先比对输出，确认构图、裁边和明暗再替换 game/art/bench_pieces.png。
const Device=preload("res://shop/device.gd")
const Model=preload("res://world/bench_models.gd")
const KIND:={"radio":"receiver","fan":"desk_fan","box":"port_box","record":"turntable"}
const INDEX:=[
	"fan/swing","radio/board","radio/speaker","radio/plug","record/tone/standard","record/tone",
	"fan/board","fan/board/quiet","record/board","box/board","radio/knob","radio/screw",
	"fan/grill","fan/blade","radio/cover","record/cover","box/cover","fan/cover"
]
const PITCH=192
var scene:=SubViewport.new()
var errors:=0

func _initialize()->void:
	_run.call_deferred()

func _light(at:Vector3,color:Color,power:float,deep:=false)->void:
	var lamp:=DirectionalLight3D.new()
	scene.add_child(lamp)
	lamp.position=at
	lamp.look_at(Vector3.ZERO)
	lamp.light_color=color
	lamp.light_energy=power
	lamp.shadow_enabled=deep
	lamp.directional_shadow_max_distance=10.

func _piece(body,key:String,n:int)->void:
	var model:=key.get_slice("/",0)
	var slot:=key.get_slice("/",1)
	var version:=key.get_slice("/",2)
	var d:=Device.make({"id":"G197","kind":KIND[model],"origin":"旧货行","q":68},"","original" if version=="" else version)
	body.build(model,d.parts)
	var part:Node3D=body.pieces[slot]
	part.reparent(scene,false)
	part.position=Vector3.ZERO
	for label in part.find_children("*","Label3D",true,false): label.hide()
	if slot=="screw":
		part.get_child(1).position=Vector3(.18,.106,.005)
		part.get_child(1).rotation.y=.56
	var front:=slot in ["blade","grill","knob"]
	var angle:=Vector3(.25,.28 if front else PI+.33,-.16)
	match slot:
		"screw": angle=Vector3(-.58,PI+.52,-.45)
		"plug": angle=Vector3(.66,-.36,.31)
		"cover": angle=Vector3(.33,PI+.29,-.09)
		"speaker": angle=Vector3(.60,PI-.47,.02)
		"board": angle=Vector3(.31,PI-.34,.09)
		"knob": angle=Vector3(.34,-.28,.23)
	part.rotation=angle
	var bounds:=AABB()
	var first:=true
	for mesh:MeshInstance3D in part.find_children("*","MeshInstance3D",true,false):
		var sub:=mesh.global_transform*mesh.get_aabb()
		bounds=sub if first else bounds.merge(sub)
		first=false
	var s:=.936/maxf(bounds.size.x,bounds.size.y)
	part.scale=Vector3.ONE*s
	part.position=Vector3(-2.5+float(n%6),1-float(n/6),0)-bounds.get_center()*s


func _run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]) or DisplayServer.get_name()=="headless":
		push_error("请在图形模式指定一个已有的输出目录。")
		quit(2)
		return
	root.add_child(scene)
	scene.size=Vector2i(6*PITCH,3*PITCH)
	scene.own_world_3d=true
	scene.msaa_3d=Viewport.MSAA_4X
	scene.transparent_bg=true
	scene.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var eye:=Camera3D.new()
	scene.add_child(eye)
	eye.position.z=5.
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.size=3.
	eye.current=true
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(0,0,0,0)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e1efff")
	env.ambient_light_energy=.48
	eye.environment=env
	_light(Vector3(-3,4,5),Color("ffe4bf"),1.12,true)
	_light(Vector3(3,2,-4),Color("aed6ed"),.96)
	_light(Vector3(3,-1,3),Color("ede5d1"),.27)
	var body:=Model.new()
	scene.add_child(body)
	for n in INDEX.size(): _piece(body,INDEX[n],n)
	body.free()
	for n in 4: await RenderingServer.frame_post_draw
	var atlas:=scene.get_texture().get_image()
	for n in INDEX.size():
		var src:=Rect2i(PITCH*(n%6),PITCH*(n/6),PITCH,PITCH)
		var used:=atlas.get_region(src).get_used_rect()
		if not used.has_area() or not Rect2i(3,3,PITCH-6,PITCH-6).encloses(used):
			push_error("检查图集裁边 "+INDEX[n]+" "+str(used))
			errors+=1
	if atlas.save_png(args[0].path_join("bench_pieces.png"))!=OK: errors+=1
	scene.queue_free()
	await process_frame
	quit(int(errors>0))
