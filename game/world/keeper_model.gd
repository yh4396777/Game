extends RefCounted
## 裁片名记录的是关节到网格的相对路径。背包可以单独放在柜上。
const PIECES:MeshLibrary=preload("res://art/anatomy/lei_field.res")
const PAINT=preload("res://art/anatomy/lei_2k.png")

static func fit(m,pack:Node3D=null,worn:=false) -> void:
	if not pack:
		for mat in [m.surface,m.finish,m.complexion]:
			mat.set_shader_parameter("keeper_atlas",PAINT)
			mat.set_shader_parameter("lei_actor",true)
	for id in PIECES.get_item_list():
		var path:=PIECES.get_item_name(id).split("/")
		if (path[0]=="CanvasPack")!=(pack!=null): continue
		if path[-1]=="Straps" and not worn: continue
		var parent:Node3D=pack if pack else m.joints[path[0]]
		for i in range(1,path.size()-1):
			parent=parent.get_node(path[i])
		var piece:=MeshInstance3D.new()
		piece.name=path[-1]
		piece.mesh=PIECES.get_item_mesh(id)
		piece.material_override=m.get(piece.mesh.get_meta("dye"))
		if piece.name==&"Glasses":
			piece.scale=Vector3(1.,.86,.98)
			piece.position=Vector3(-2.55,5.22,0.)
		if pack and piece.name==&"Panel0":
			piece.position=Vector3(-5,-16,-2)
			piece.scale=Vector3(1.16,1.85,2.32)
		parent.add_child(piece)
	if not pack:
		preload("res://world/lei_hair.gd").fit(m)
		preload("res://world/lei_link.gd").fit(m)
		preload("res://world/lei_jacket.gd").fit(m)
