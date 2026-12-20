extends SceneTree
## Offline converter for the CC0 body parts prepared by bake_anatomy.py.
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/anatomy"))
	var folder:=ProjectSettings.globalize_path("res://../build/anatomy/").simplify_path()
	var ids:=FileAccess.get_file_as_string(folder.path_join("list.txt")).replace("\r","").split("\n",false)
	if ids.is_empty():
		push_error("No Blender bake found")
		quit(1)
		return
	for id in ids:
		var file:=FileAccess.open(folder.path_join(id+".bin"),FileAccess.READ)
		if not file:
			push_error("Missing mesh data for "+id)
			quit(1)
			return
		var count:=file.get_32()
		var indices:=file.get_32()
		var a:=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=vectors3(file,count)
		a[Mesh.ARRAY_NORMAL]=vectors3(file,count)
		a[Mesh.ARRAY_TEX_UV]=vectors2(file,count)
		a[Mesh.ARRAY_INDEX]=file.get_buffer(indices*4).to_int32_array()
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.resource_name="Fog Harbor / "+id
		if ResourceSaver.save(mesh,"res://art/anatomy/"+id+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	quit()

func vectors3(file:FileAccess,count:int)->PackedVector3Array:
	var data:=file.get_buffer(count*12).to_float32_array()
	var points:=PackedVector3Array()
	for i in range(0,data.size(),3): points.append(Vector3(data[i],data[i+1],data[i+2]))
	return points

func vectors2(file:FileAccess,count:int)->PackedVector2Array:
	var data:=file.get_buffer(count*8).to_float32_array()
	var points:=PackedVector2Array()
	for i in range(0,data.size(),2): points.append(Vector2(data[i],data[i+1]))
	return points
