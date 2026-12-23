extends SceneTree
## Import Blender's joint-local surfaces. The old pattern remains available for fitting and comparisons.
func _initialize() -> void:
	var folder:=OS.get_environment("FOG_KEEPER_OUT")
	if folder=="": folder=ProjectSettings.globalize_path("res://../build/keeper")
	var src:=FileAccess.open(folder.path_join("cut.bin"),FileAccess.READ)
	if not src:
		push_error("Missing cut.bin")
		quit(1)
		return
	var library:=MeshLibrary.new()
	for id in src.get_32():
		var part:=src.get_buffer(24).get_string_from_ascii()
		var n:=src.get_32()
		var count:=src.get_32()
		var a:=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=_points(src,n)
		a[Mesh.ARRAY_NORMAL]=_points(src,n)
		a[Mesh.ARRAY_TEX_UV]=_pairs(src,n)
		var colors:=PackedColorArray()
		colors.resize(n)
		for i in n: colors[i]=Color(src.get_float(),src.get_float(),src.get_float(),src.get_float())
		a[Mesh.ARRAY_COLOR]=colors
		a[Mesh.ARRAY_TEX_UV2]=_pairs(src,n)
		a[Mesh.ARRAY_INDEX]=src.get_buffer(count*4).to_int32_array()
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.resource_name=part
		if part=="Skull":
			if ResourceSaver.save(mesh,"res://art/anatomy/lei.res",ResourceSaver.FLAG_COMPRESS)!=OK:
				quit(1)
				return
			continue
		library.create_item(id)
		library.set_item_name(id,part)
		library.set_item_mesh(id,mesh)
	if src.get_position()!=src.get_length() or library.get_item_list().size()!=16:
		push_error("Incomplete wardrobe")
		quit(1)
		return
	var err:=ResourceSaver.save(library,"res://art/anatomy/keeper_cut.res",ResourceSaver.FLAG_COMPRESS)
	print("Keeper wardrobe ",library.get_item_list().size()," meshes, save ",error_string(err))
	quit(int(err!=OK))

func _points(src:FileAccess,n:int) -> PackedVector3Array:
	var p:=PackedVector3Array()
	p.resize(n)
	for i in n: p[i]=Vector3(src.get_float(),src.get_float(),src.get_float())
	return p

func _pairs(src:FileAccess,n:int) -> PackedVector2Array:
	var p:=PackedVector2Array()
	p.resize(n)
	for i in n: p[i]=Vector2(src.get_float(),src.get_float())
	return p
