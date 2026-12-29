extends SceneTree
## Check the actual shared performer through consecutive costume changes.
const Keeper=preload("res://world/keeper_3d.gd")
const Jacket=preload("res://world/lei_jacket.gd")
const Guests=preload("res://world/guest_tailor.gd")
const Garments=preload("res://world/garment_layers.gd")
const Gear=preload("res://world/opening_gear.gd")
const Cast=preload("res://world/cast_faces.gd")
var bad:=0

func check(ok:bool,id:String) -> void:
	if not ok:
		push_error(id)
		bad+=1

func _initialize() -> void:
	_run.call_deferred()

# Close-up leather is unique to the keeper. The wardrobe still has the
# original NPC budget. Inspect actual indexed surfaces after packing.
func _inspect(piece:MeshInstance3D)->void:
	var data:Array=piece.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var masks:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var colors:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var id:=String(piece.name)
	var count:=vertices.size()
	var triangle_limit:=9500 if id=="CarryLoop" else 18000
	check(indices.size()%3==0 and indices.size()<=3*triangle_limit,id+" close-up triangle budget")
	for channel in [normals,uv,masks,colors]:
		if channel.size()!=count:
			check(false,id+" incomplete export")
			return
	var cap:=0.
	var stitches:=0
	var left:=0
	var right:=0
	var raised:=0
	for i in count:
		check(vertices[i].is_finite() and normals[i].is_normalized() and uv[i].is_finite()
			and masks[i].is_finite() and colors[i].a==0.,id+" vertex attributes")
		var tag:=roundi(masks[i].x)
		if tag==3: stitches+=1
		if tag==5:
			if vertices[i].z<0: left+=1
			else: right+=1
		if tag==1 and vertices[i].y>136. and vertices[i].x>0.: raised+=1
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		var ab:=vertices[b]-vertices[a]
		var ac:=vertices[c]-vertices[a]
		var face:=ab.cross(ac)
		if face.length_squared()<.000001 or face.dot(normals[a]+normals[b]+normals[c])>=0.:
			check(false,id+" collapsed or inverted triangle "+str(i/3))
			break
		if masks[a].x==5.:
			cap=maxf(cap,maxf(ab.length(),ac.length()))
	check(stitches>100 and left>100 and right>100,id+" stitches and two-sided snaps")
	check(cap>0. and cap<(2.3 if id=="CarryLoop" else 1.5),id+" rounded snap edge")
	if id=="Layers": check(raised>30,id+" collar rises behind the neck")
	print(id," vertices ",count,", triangles ",indices.size()/3,", thread vertices ",stitches)

func _harness(actor:Node3D)->void:
	var pack:=Gear.pack(actor,true)
	actor.spine.add_child(pack)
	pack.position=Gear.BACK
	var straps:MeshInstance3D=pack.get_node("Straps")
	if Keeper.Profile.master:
		_inspect(straps)
		_inspect(pack.get_node("CarryLoop"))
	else:
		check(straps.mesh.get_aabb().size.z>50. and pack.get_node("CarryLoop").mesh.get_aabb().size.x>20.,"backpack and loop on field model")
	var shelf:=Gear.pack(actor,false)
	check(shelf.get_node("CarryLoop").mesh==pack.get_node("CarryLoop").mesh and not shelf.has_node("Straps"),
		"same carry handle for the handoff, no worn straps on shelf")
	shelf.free()
	for swing:float in [-.0473,.0473]:
		pack.rotation.z=swing
		var local:=pack.transform*straps.transform
		check(local.basis.is_equal_approx(Basis.IDENTITY) and local.origin.is_equal_approx(Gear.BACK),
			"straps stay on shoulders during pack sway")
	pack.free()

func _run() -> void:
	# 针脚与弹扣在原裁片上单独验收。实机共用的裁片做过简化和展 UV。
	Keeper.Profile.master=true
	var source=Keeper.new()
	root.add_child(source)
	_inspect(source.spine.get_node("Layers"))
	_harness(source)
	source.free()
	Keeper.Profile.master=false
	var actor=Keeper.new()
	root.add_child(actor)
	var seen:={}
	for id:String in ["vic"]+Guests.CUTS.keys():
		var role:=id if id in ["vendor","tao"] else "patrol" if id.begins_with("patrol") else "buyer"
		if id!="vic": actor.as_guest(role,id,id)
		var layer:MeshInstance3D=actor.spine.get_node("Layers")
		var expected:Mesh=Jacket._cut if id=="vic" else Garments.garments[id]
		check(Garments.CUT.has(id) and layer.mesh==expected,id+" costume")
		check(layer.material_override==actor.finish and layer.mesh.get_surface_count()==1,id+" material")
		var bounds:=layer.mesh.get_aabb()
		if id=="vic":
			# 新领背从后颈 149.4 起卷。旧低领仍由上面的原裁片检查覆盖。
			var crest:float=Jacket.NECK[-1][0].y
			check(bounds.has_volume() and absf(bounds.end.y-crest)<2.,"keeper raised collar")
			for sign_id in [-1,1]:
				var sleeve=layer.get_node_or_null("Shoulder"+str(sign_id))
				check(sleeve is Jacket.Shoulder and sleeve.arm==actor.joints["Arm"+str(sign_id)],"keeper shoulder follows its arm")
				if not sleeve: continue
				check(sleeve.mesh==Jacket._shoulders[float(sign_id)] and sleeve.material_override==actor.finish,"shoulder leather")
				var rest:Vector3=sleeve.arm.rotation
				sleeve.arm.rotation.z=1.3
				sleeve._process(0.)
				var pivot:=Vector3(0,115,33*sign_id)
				check(not sleeve.transform.basis.is_equal_approx(Basis.IDENTITY) and (sleeve.transform*pivot).is_equal_approx(pivot),"sleeve follows without leaving seam")
				sleeve.arm.rotation.z=0.
				sleeve._process(0.)
				check(sleeve.transform.is_equal_approx(Transform3D.IDENTITY),"shoulder returns to rest")
				sleeve.arm.rotation=rest
		else:
			check(bounds.has_volume() and bounds.end.y>112. and bounds.end.y<145.,id+" collar")
			check(not layer.has_node("Shoulder1") and not layer.has_node("Shoulder-1"),id+" no keeper jacket")
		var data:Array=layer.mesh.surface_get_arrays(0)
		var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		if id=="vic":
			check(indices.size()>0 and indices.size()/3<=18000,"jacket collar budget")
			_harness(actor)
		else: check(indices.size()>0 and indices.size()<=2200,id+" budget")
		for vertex:Vector3 in data[Mesh.ARRAY_VERTEX]:
			check(vertex.is_finite(),id+" vertex")
		for normal:Vector3 in data[Mesh.ARRAY_NORMAL]:
			check(normal.is_finite() and normal.is_normalized(),id+" normal")
		for side in [1,-1]:
			actor.perform("idle",.15,side,.0,false,false,1.)
			check(layer.is_visible_in_tree() and layer.transform.basis.is_finite(),id+" mirrored")
		seen[id]=layer.mesh
	for id:String in Cast.CELLS:
		if id=="dockreturn": continue
		actor.as_guest("buyer","return-"+id,id)
		check(actor.spine.get_node("Layers").mesh==seen[id],id+" return")
	check(seen.size()==Garments.garments.size(),"bounded cache")
	actor.queue_free()
	await process_frame
	print("Portrait study ",seen.size()," garments, ",bad," errors")
	quit(int(bad>0))
