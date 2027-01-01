extends SubViewportContainer
const Models=preload("res://world/bench_models.gd")
const D=preload("res://shop/device.gd")
const CENTER:=Vector2(543,414)
var scene:=SubViewport.new()
var eye:=Camera3D.new()
var model:=Models.new()
var light:=SpotLight3D.new()
var loose:=Node3D.new()
var hand:=Node3D.new()
var dust:=MeshInstance3D.new()
var grime:=Image.create(240,60,false,Image.FORMAT_RGBA8)
var patina:ImageTexture
var d:Dictionary
var bench
var triangles:={}
var targets:={}
var bounds:={}
var held:=""
var on_table:={}
var ghost:Node3D
var mode:=0
var playing:=false
var lit:=false
var inspect_angle:=0.
var exploded:=false
var anchors:={}
var pivots:={}
var held_at:=Vector2.ZERO
var contact:MeshInstance3D
var desk_surface:MeshInstance3D

func setup(s,device:Dictionary) -> void:
	d=device
	bench=s.bench
	size=Vector2(1600,900)
	mouse_filter=MOUSE_FILTER_IGNORE
	add_child(scene)
	scene.own_world_3d=true
	scene.size=Vector2i(1600,900)
	scene.msaa_3d=Viewport.MSAA_2X
	scene.add_child(eye)
	eye.position.z=9.
	eye.fov=32
	eye.near=.08
	eye.current=true
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("101318")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e1efff")
	env.ambient_light_energy=.46
	eye.environment=env
	scene.add_child(model)
	scene.add_child(loose)
	scene.add_child(hand)
	var tray_light:=OmniLight3D.new()
	scene.add_child(tray_light)
	tray_light.position=Vector3(1.04,1.11,6.72)
	tray_light.omni_range=3.4
	tray_light.light_energy=2.5
	tray_light.light_color=Color("ffe4bf")
	scene.add_child(light)
	light.position=Vector3(-4.,3.8,5.9)
	light.look_at(Vector3(-1.4,0,0))
	light.spot_range=18.
	light.spot_angle=37.
	light.spot_angle_attenuation=1.15
	light.light_color=Color("ffddb3")
	light.light_energy=11.
	light.shadow_enabled=true
	light.shadow_bias=.071
	var fill:=DirectionalLight3D.new()
	scene.add_child(fill)
	fill.rotation_degrees=Vector3(24,-54,9)
	fill.light_color=Color("b1d6e8")
	fill.light_energy=.58
	var mat:=MeshInstance3D.new()
	desk_surface=mat
	var desk:=QuadMesh.new()
	desk.size=Vector2.ONE*24
	mat.mesh=desk
	var tex:=ShaderMaterial.new()
	tex.shader=preload("res://world/bench_mat.gdshader")
	mat.material_override=tex
	scene.add_child(mat)
	mat.position.z=-3.3
	var dust_mat:=StandardMaterial3D.new()
	dust_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	patina=ImageTexture.create_from_image(grime)
	dust_mat.albedo_texture=patina
	dust_mat.roughness=.99
	dust.material_override=dust_mat
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.mesh=QuadMesh.new()
	scene.add_child(dust)
	rebuild()

func rebuild() -> void:
	contact=null
	targets.clear()
	bounds.clear()
	pivots.clear()
	triangles.clear()
	var cast:Dictionary=d.parts.duplicate()
	for p in d.tray.values():
		if not cast.has(p.slot): cast[p.slot]=p
	model.build(d.model,cast,d.id)
	for k in model.pieces:
		var pivot:Node3D=model.pieces[k]
		pivots[k]=pivot.position
		pivot.visible=k=="body" or d.parts.has(k)
		var nodes:=pivot.find_children("*","MeshInstance3D",true,false)
		targets[k]=nodes
		var bb:=AABB()
		for mesh:MeshInstance3D in nodes:
			if not mesh.mesh: continue
			var tr:Transform3D=pivot.global_transform.affine_inverse()*mesh.global_transform
			var rect:AABB=tr*mesh.get_aabb()
			bb=rect if not bb.has_volume() else bb.merge(rect)
		bounds[k]=bb
	dust.mesh.size=model.plate_size
	grime.fill(Color.TRANSPARENT)
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(d.id)
	for y in 60:
		for x in 240:
			var v:=rng.randf_range(.54,1.04)
			var col:=Color("998971")*v
			var rim:=minf(mini(x,239-x),mini(y,59-y))
			var edge:=smoothstep(-.48,5.3,rim+rng.randf_range(-1.7,1.7))
			col.a=edge*clampf(.91+.15*sin(.09*x)*cos(.21*y)+rng.randf_range(-.09,.10),.64,1.)
			grime.set_pixel(x,y,col)
	for cell in d.clean: wipe(cell,false)
	patina.update(grime)
	pose()
	sync_table()

func pose() -> void:
	var v:Array=d.view
	var dist:float=9./clampf(v[2],.76,1.9)
	model.position=eye.project_position(CENTER+Vector2(v[3],v[4]),dist)
	model.basis=Basis(Vector3.RIGHT,v[1])*Basis(Vector3.UP,v[0])
	model.set_turn(d.turn)
	model.set_tuning((d.freq-880.)/200.)
	model.pieces.knob.rotation.z=-.028*(d.freq-912) if d.model=="radio" else 0.
	for k in model.pieces:
		if k=="body": continue
		var away:float={"screw":-1.55,"cover":-1.02,"plug":-.62,"knob":.94,"grill":1.03,"blade":.54}.get(k,-.36)
		model.pieces[k].position=pivots[k]+Vector3.BACK*away*float(exploded)
	dust.transform=model.transform*Transform3D(Basis.IDENTITY,model.plate)

func project(slot:String) -> Vector2:
	return eye.unproject_position(model.to_global(pivots[slot]))

func face(slot:String) -> bool:
	var normal:=Vector3.BACK if slot in ["knob","grill","blade","body"] else Vector3.FORWARD
	return (model.basis*normal).z>.14

func dust_point(cell:int) -> Vector2:
	var at:=Vector2(cell%20+.5,floori(cell/20.)+.5)/Vector2(20,5)-Vector2.ONE*.5
	var pos:=at*model.plate_size*Vector2(1,-1)
	return eye.unproject_position(dust.to_global(Vector3(pos.x,pos.y,.001)))

func wipe(cell:int,update:=true) -> void:
	# 存档仍记落刷区。毛尖越出边线，重叠处按更干净的一笔保留，重进可还原。
	var center:=Vector2i((cell%20)*12+6,(cell/20)*12+6)
	for y in range(maxi(0,center.y-12),mini(60,center.y+12)):
		for x in range(maxi(0,center.x-12),mini(240,center.x+12)):
			var dust_pixel:=grime.get_pixel(x,y)
			if dust_pixel.a==0.: continue
			var distance:=Vector2(x+.5-center.x,y+.5-center.y).length()
			var fringe:=smoothstep(7.84,10.35+1.36*sin(3.77*x+2.13*y),distance)
			dust_pixel.a=minf(dust_pixel.a,fringe)
			grime.set_pixel(x,y,dust_pixel)
	if update: patina.update(grime)

func pick(point:Vector2) -> String:
	contact=null
	# Ray in each mesh's own frame. Hollow fronts and open backs stay hollow.
	var origin:=eye.project_ray_origin(point)
	var direction:=eye.project_ray_normal(point)
	var nearest:=INF
	var key:=""
	for k in targets:
		if not model.pieces[k].visible: continue
		for mesh:MeshInstance3D in targets[k]:
			if not mesh.mesh or not mesh.is_visible_in_tree(): continue
			var inv:=mesh.global_transform.affine_inverse()
			var from:=inv*origin
			var ray:=inv.basis*direction
			if mesh.get_aabb().intersects_ray(from,ray)==null: continue
			if not triangles.has(mesh.mesh):
				var tri:=TriangleMesh.new()
				if not tri.create_from_faces(mesh.mesh.get_faces()): continue
				triangles[mesh.mesh]=tri
			var hit:Dictionary=triangles[mesh.mesh].intersect_ray(from,ray)
			if hit.is_empty(): continue
			var distance:float=origin.distance_squared_to(mesh.to_global(hit.position))
			if distance<nearest:
				contact=mesh
				key=k
				nearest=distance
	return key

func _mini(part:Dictionary,parent:Node3D) -> Node3D:
	var slot:String=part.slot
	var cradle:=Node3D.new()
	parent.add_child(cradle)
	var copy:Node3D
	if not d.tray.has(part.id) or d.parts.has(slot) or part.variant!="original" or part.broken or part.serial!=d.original.get(slot,""):
		var donor:=Models.new()
		donor.build(part.model,{slot:part})
		copy=donor.pieces[slot].duplicate(0)
		donor.free()
	else: copy=model.pieces[slot].duplicate(0)
	cradle.add_child(copy)
	copy.visible=true
	copy.position=-bounds[slot].get_center()
	if slot=="screw":
		copy.position=Vector3.ZERO
		var pair:=model.screw_heads(copy)
		for n in pair.size():
			pair[n].position.x=float(n)*.31-.155
	return cradle

func _place(node:Node3D,part:Dictionary,point:Vector2,pixels:float,angle:float) -> void:
	var extent:Vector3=bounds[part.slot].size
	var width:=maxf(.23,maxf(extent.x,maxf(extent.y,extent.z)))
	if part.slot=="screw": width=.67
	var unit:=eye.project_position(Vector2(1,0),4.).distance_to(eye.project_position(Vector2.ZERO,4.))
	node.position=eye.project_position(point,4.)
	node.rotation=Vector3(.21,angle+(PI if part.flip else 0.)+(0. if part.slot in ["grill","knob","blade"] else PI),-.08)
	node.scale=Vector3.ONE*(pixels*unit/width)

func sync_table() -> void:
	for n in loose.get_children(): n.free()
	on_table.clear()
	for id in anchors:
		var part:Dictionary=bench.locate(d,id)
		if part.is_empty() or not D.fits(d,part): continue
		var n:=_mini(part,loose)
		on_table[id]=n
		place_at(id,anchors[id])
		n.visible=id!=held

func place_at(pid:String,point:Vector2,pixels:float=0.) ->void:
	if not on_table.has(pid): return
	var part:Dictionary=bench.locate(d,pid)
	if part.is_empty(): return
	if pixels<=0.: pixels=100. if part.slot in ["cover","screw"] else 76.
	_place(on_table[pid],part,point,pixels,.17)

func grasp(pid:String,at:Vector2) -> void:
	release()
	var part:Dictionary=bench.locate(d,pid)
	if part.is_empty() or not D.fits(d,part): return
	held=pid
	ghost=_mini(part,hand)
	if on_table.has(pid): on_table[pid].hide()
	move_hand(at)

func move_hand(at:Vector2) -> void:
	if held=="": return
	held_at=at
	var part:Dictionary=bench.locate(d,held)
	if part.is_empty(): return
	var large:=at.x>980 and at.y>400
	var pixels:=389. if part.slot=="cover" else 225.
	_place(ghost,part,at,pixels if large else 115.,inspect_angle)

func release() -> void:
	if on_table.has(held): on_table[held].show()
	held=""
	inspect_angle=0.
	for n in hand.get_children(): n.free()

func _process(dt:float) -> void:
	model.animate(dt,playing,mode,lit)
