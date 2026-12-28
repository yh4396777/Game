extends SceneTree
## Verify the actual imported surfaces and the side of each palm.
## -- --shots also renders both sides of the rotating, shader-driven hands.
const Keeper=preload("res://world/keeper_3d.gd")
const Pieces=preload("res://world/keeper_model.gd").PIECES
const Model=preload("res://world/anatomy.gd")
const Pose=preload("res://world/station_pose.gd")
var mistakes:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		mistakes+=1
		push_error(label)

func _initialize() -> void:
	replay.call_deferred()

func heads() -> void:
	var actor:=Keeper.new()
	root.add_child(actor)
	var shapes:={}
	var builds:={}
	for id:String in ["vic"]+Model.CAST.keys():
		if id!="vic":
			var role:=id if id in ["tao","vendor"] else ("patrol" if id.begins_with("patrol") else "buyer")
			actor.as_guest(role,id,id)
		var part:MeshInstance3D=actor.head.get_node("Skull")
		var mesh:Mesh=part.mesh
		check(mesh==Pieces.get_item_mesh(Pieces.find_item_by_name("Head/Skull")) if id=="vic" else mesh==Model.CAST[id][0],id+" identity")
		check(mesh.get_surface_count()==1 and part.material_override==actor.complexion,id+" material")
		var arrays:=mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var bounds:=mesh.get_aabb()
		check(bounds.position.y<=-22 and bounds.end.y>=64 and vertices.size()>5000,id+" joined neck")
		check(indices.size()%3==0 and indices.size()>22000,id+" triangulation")
		for j in indices:
			if j<0 or j>=vertices.size():
				check(false,id+" vertex outside surface")
				break
		var signature:=hash(vertices)
		check(not shapes.has(signature),id+" duplicate head")
		shapes[signature]=true
		builds[actor.root.scale*actor.spine.scale]=true
	check(shapes.size()==29 and builds.size()>=27,"cast coverage")
	actor.as_guest("buyer","rain","rain")
	var rain:Mesh=actor.spine.get_node("Coat").mesh
	actor.as_guest("buyer","rain_return","rain_return")
	check(actor.head.get_node("Skull").mesh==Model.CAST.rain[0] and rain==actor.spine.get_node("Coat").mesh,"rain return")
	actor.free()

func palms(actor:Keeper) -> void:
	for side:int in [-1,1]:
		var hand:Node3D=actor.joints["Hand"+str(side)]
		var palm:MeshInstance3D=hand.get_node("Palm")
		var expected:=Pieces.get_item_mesh(Pieces.find_item_by_name("Hand%s/Palm"%side))
		check(actor.root.to_local(hand.global_position).z*side>0. and palm.mesh==expected,"anatomical side")
		var a:=palm.mesh.surface_get_arrays(0)
		var slots:PackedFloat32Array=a[Mesh.ARRAY_CUSTOM0]
		var xyz:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var thumb:=0
		var inward:=0
		for i in xyz.size():
			if slots[4*i]!=(6 if side>0 else 7):
				check(false,"opposite grip channel")
				break
			if slots[4*i+1]>.9 and xyz[i].x< -10. and xyz[i].z*side< -9.: thumb+=1
			if xyz[i].y< -37. and xyz[i].z*side< -4.: inward+=1
		check(thumb>50 and inward>100,"thumb opposition and inward fingertips")
	var time:=0.
	for facing in [-1,1]:
		for kind in ["radio","water","key","meal","clue","ledger","wire"]:
			time+=.4
			actor.examining=true
			actor.study_kind=kind
			actor.perform("idle",.1,facing,0.,false,false,time)
			var extents:Vector2=actor.complexion.get_shader_parameter("held_size")
			check(actor.parcel.get_parent()==actor.joints.Hand1 and actor.grasp.x>.88 and extents.x>0.,kind+" left grip")
			check(actor.parcel.position.z< -7. and actor.parcel.position.y< -14.,kind+" palmar surface")
		actor.examining=false
		time+=.4
		actor.perform("idle",.1,facing,0.,true,false,time)
		var lamp:=actor.emitter()
		check(lamp.visible and lamp.get_parent()==actor.joints["Hand-1"] and actor.grasp.y>.88,"right torch")
		var lens:Vector3=lamp.get_parent().to_local(actor.emitter_tip())
		check(lens.z>8. and lens.x< -15. and not actor.parcel.visible,"torch clears knuckles")
		actor.station=Pose.new()
		actor.station.action="crate"
		actor.station.anchor=Vector2(90.*facing,-250.)
		actor.station.facing=facing
		actor.station.t=.52
		time+=.4
		actor.perform("idle",.2,facing,0.,false,false,time)
		var contact:Vector2=actor.complexion.get_shader_parameter("grip")
		check(contact.x>.86 and contact.y>.86 and actor.station.contact,"two-hand grip")
		actor.station.release(actor)
		check(actor.complexion.get_shader_parameter("grip")==actor.grasp,"release")

func photographs(actor:Keeper) -> void:
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.34
	camera.cull_mask=2
	root.add_child(camera)
	var sheet:Image
	var types:=["","light","water","radio","key","ledger"]
	for i in types.size():
		var kind:String=types[i]
		actor.examining=i>1
		actor.study_kind=kind
		actor.perform("idle",.2,-1,.0,i==1,false,10.+i)
		var side:=1 if actor.examining else -1
		var hand:Node3D=actor.joints["Hand"+str(side)]
		for part in actor.find_children("*","MeshInstance3D",true,false):
			part.layers=2 if hand.get_parent().is_ancestor_of(part) else 1
		var up:=hand.global_basis.y.normalized()
		camera.position=hand.to_global(Vector3(-90,-61,-150*side))
		camera.look_at(hand.to_global(Vector3(-5,-21,-7*side)),up)
		await process_frame
		await RenderingServer.frame_post_draw
		var frame:=root.get_texture().get_image()
		var span:=frame.get_height()
		var tile:=Rect2i((frame.get_width()-span)/2,0,span,span)
		if not sheet: sheet=Image.create(span*3,span*2,false,frame.get_format())
		sheet.blit_rect(frame,tile,Vector2i(i%3,i/3)*span)
	var out:=ProjectSettings.globalize_path("res://../build/anatomy").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	check(sheet.save_png(out.path_join("grips.png"))==OK,"hand study saved")
	camera.free()

func replay() -> void:
	heads()
	var actor:=Keeper.new()
	root.add_child(actor)
	palms(actor)
	if DisplayServer.get_name()!="headless" and "--shots" in OS.get_cmdline_user_args():
		await photographs(actor)
	actor.free()
	await process_frame
	print("Anatomy ",checks," checks, ",mistakes," errors")
	quit(int(mistakes>0))
