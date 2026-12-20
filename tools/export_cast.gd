extends SceneTree
## Offline first pass. Run from the repository root with
## godot --headless --path game --script ../tools/export_cast.gd
## Export visible geometry and local joints, not sprites or screen captures.
const Keeper=preload("res://world/keeper_3d.gd")
const Model=preload("res://world/anatomy.gd")
var geometry:FileAccess
var forms:Dictionary={}
var meshes:Array=[]
var actors:Array=[]

func _initialize() -> void:
	export_all.call_deferred()

func mesh_id(mesh:Mesh) -> int:
	if forms.has(mesh): return forms[mesh]
	assert(mesh.get_surface_count()==1 and mesh.surface_get_primitive_type(0)==Mesh.PRIMITIVE_TRIANGLES)
	var arrays:=mesh.surface_get_arrays(0)
	var xyz:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normal:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	assert(not indices.is_empty() and indices.size()%3==0)
	var index:=meshes.size()
	forms[mesh]=index
	meshes.append([geometry.get_position(),xyz.size(),indices.size()])
	for data in [xyz,normal,uv,indices]:
		geometry.store_buffer(data.to_byte_array())
	return index

func capture(part:Node3D,tree:Array,parent:=-1) -> void:
	if not part.visible: return
	var m:=part.transform
	# Express local coordinates in metres throughout. Only the top-level
	# wardrobe correction is already folded into Godot's miniature scale.
	var b:=m.basis
	if parent==-1:
		b=Basis(b.x/Keeper.UNIT,b.y/Keeper.UNIT,b.z/Keeper.UNIT)
	else:
		m.origin*=Keeper.UNIT
	var p:=m.origin
	var name:=String(part.name)
	if parent==-1: name="Root"
	elif name.begins_with("@"): name=tree[parent].name+".surface"+str(part.get_index())
	var entry:={"name":name,"parent":parent,"matrix":[
		[b.x.x,b.y.x,b.z.x,p.x],[b.x.y,b.y.y,b.z.y,p.y],[b.x.z,b.y.z,b.z.z,p.z],[0,0,0,1]]}
	if part is MeshInstance3D: entry.mesh=mesh_id(part.mesh)
	var here:=tree.size()
	tree.append(entry)
	for child in part.get_children():
		if child is Node3D: capture(child,tree,here)

func export_all() -> void:
	var out:=ProjectSettings.globalize_path("res://../build/anatomy").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	geometry=FileAccess.open(out.path_join("standing.bin"),FileAccess.WRITE)
	if not geometry:
		push_error("Cannot create standing.bin")
		quit(1)
		return
	for id:String in ["vic"]+Model.CAST.keys():
		var actor:=Keeper.new()
		root.add_child(actor)
		if id!="vic":
			var role:=id if id in ["vendor","tao"] else ("patrol" if id.begins_with("patrol") else "buyer")
			actor.as_guest(role,id,id)
		for i in 20: actor.perform("idle",.25,-1,0.,false,false,i/30.)
		var nodes:=[]
		capture(actor.root,nodes)
		var pattern:Vector4=Vector4.ZERO if id=="vic" else actor.finish.get_shader_parameter("pattern")
		var features:Vector4=Vector4(.97,.27,.065,0.) if id=="vic" else actor.complexion.get_shader_parameter("features")
		actors.append({"id":id,"nodes":nodes,"grip":[actor.grasp.x,actor.grasp.y],
			"tailoring":[pattern.x+3.*pattern.y,pattern.z,pattern.w],
			"features":[features.x,features.y,features.z,features.w]})
		actor.free()
	geometry.close()
	var data:=FileAccess.open(out.path_join("standing.json"),FileAccess.WRITE)
	if not data:
		push_error("Cannot create standing.json")
		quit(1)
		return
	data.store_string(JSON.stringify({"unit":Keeper.UNIT,"actors":actors,"meshes":meshes},"",true,true))
	data.close()
	forms.clear()
	print("Standing study ",actors.size()," actors / ",meshes.size()," distinct surfaces")
	quit()
