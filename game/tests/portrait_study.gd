extends SceneTree
## Check the actual shared performer through consecutive costume changes.
const Keeper=preload("res://world/keeper_3d.gd")
const Guests=preload("res://world/guest_tailor.gd")
const Garments=preload("res://world/garment_layers.gd")
const Cast=preload("res://world/cast_faces.gd")
var bad:=0

func check(ok:bool,id:String) -> void:
	if not ok:
		push_error(id)
		bad+=1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var actor=Keeper.new()
	root.add_child(actor)
	var seen:={}
	for id:String in ["vic"]+Guests.CUTS.keys():
		var role:=id if id in ["vendor","tao"] else "patrol" if id.begins_with("patrol") else "buyer"
		if id!="vic": actor.as_guest(role,id,id)
		var layer:MeshInstance3D=actor.spine.get_node("Layers")
		check(Garments.CUT.has(id) and layer.mesh==Garments.garments[id],id+" costume")
		check(layer.material_override==actor.finish and layer.mesh.get_surface_count()==1,id+" material")
		var bounds:=layer.mesh.get_aabb()
		check(bounds.has_volume() and bounds.end.y>112. and bounds.end.y<145.,id+" collar")
		var data:Array=layer.mesh.surface_get_arrays(0)
		var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		check(indices.size()>0 and indices.size()<=2200,id+" budget")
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
