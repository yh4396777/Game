extends SceneTree
## godot --headless --path game --script ../tools/export_keeper_motion.gd
## FOG_KEEPER_OUT 指定输出目录。FOG_KEEPER_BASE=1 由 tailor.gd 在构建主角时读取。
## 命令末尾追加 -- --idle 输出带背包的单帧站姿。平时预热一圈、采样下一圈。
## 同 export_cast.gd 的 Godot 本地轴与米制平移。frames[帧][节点] 为行序 4×4。
## colors[i] / uv2[i] 分别是 colors.bin / uv2.bin 的字节偏移，每顶点 4 / 2 个 float32。
const Keeper = preload("res://world/keeper_3d.gd")
const Gear = preload("res://world/opening_gear.gd")
const Halls = preload("res://world/halls.gd")
var fps := 120 if "--dense" in OS.get_cmdline_user_args() else 30
var cycle_frames := roundi(fps*Halls.Locomotion.PERIOD) # 末帧不重复落脚。
const HEIGHT := 435.*1.7/Halls.CAMERA_SIZE
var actor: Keeper
var geometry: FileAccess
var paint: FileAccess
var masks: FileAccess
var forms := {}
var meshes := []
var colors := []
var uv2 := []
var nodes := []
var parts: Array[Node3D] = []

func _initialize() -> void:
	_export.call_deferred()

func _mesh(mesh: Mesh) -> int:
	if forms.has(mesh): return forms[mesh]
	if mesh.get_surface_count()!=1 or mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:
		return -1
	var arrays:=mesh.surface_get_arrays(0)
	var xyz:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var rgba:=PackedColorArray()
	if arrays[Mesh.ARRAY_COLOR]!=null: rgba=arrays[Mesh.ARRAY_COLOR]
	if rgba.is_empty():
		rgba.resize(xyz.size())
		rgba.fill(Color.WHITE)
	var mask:=PackedVector2Array()
	if arrays[Mesh.ARRAY_TEX_UV2]!=null: mask=arrays[Mesh.ARRAY_TEX_UV2]
	if mask.is_empty(): mask.resize(xyz.size())
	if indices.is_empty() or indices.size()%3 or xyz.is_empty(): return -1
	for stream in [normals,uv,rgba,mask]:
		if stream.size()!=xyz.size(): return -1
	var id:=meshes.size()
	forms[mesh]=id
	meshes.append([geometry.get_position(),xyz.size(),indices.size()])
	colors.append(paint.get_position())
	uv2.append(masks.get_position())
	for data in [xyz,normals,uv,indices]:
		if not geometry.store_buffer(data.to_byte_array()): return -1
	if not paint.store_buffer(rgba.to_byte_array()): return -1
	if not masks.store_buffer(mask.to_byte_array()): return -1
	return id

func _texture(value: Variant) -> String:
	if not value is Texture2D or value.resource_path.is_empty(): return ""
	return ProjectSettings.globalize_path(value.resource_path).simplify_path()

func _material(part: MeshInstance3D,entry: Dictionary) -> void:
	# 同一网格可以被多个节点引用，材质和贴图必须跟随实例。
	var mat:=part.get_active_material(0)
	var label:="gear"
	if mat==actor.surface: label="surface"
	elif mat==actor.finish: label="finish"
	elif mat==actor.complexion: label="complexion"
	elif mat and mat.resource_name!="": label=mat.resource_name
	var textures:={}
	if mat is ShaderMaterial:
		for param in ["canvas","uncovered_eye","cuts"]:
			var path:=_texture(mat.get_shader_parameter(param))
			if path!="": textures[param]=path
	elif mat is BaseMaterial3D:
		var path:=_texture(mat.albedo_texture)
		if path!="": textures.albedo=path
	entry.material=label
	entry.textures=textures
	entry.texture=textures.get("canvas",textures.get("albedo",""))

func _matrix(part: Node3D) -> Array:
	var b:=part.basis
	var p:=part.position
	if part==actor.root:
		b=Basis(b.x/Keeper.UNIT,b.y/Keeper.UNIT,b.z/Keeper.UNIT)
	else:
		p*=Keeper.UNIT
	return [[b.x.x,b.y.x,b.z.x,p.x],[b.x.y,b.y.y,b.z.y,p.y],[b.x.z,b.y.z,b.z.z,p.z],[0,0,0,1]]

func _capture(part: Node3D,parent:=-1) -> bool:
	if not part.visible: return true
	var label:=String(part.name)
	if parent==-1: label="Root"
	# CanvasPack 复制衣料时，Godot 会把自动编号的 @MeshInstance3D@... 改成下划线。
	elif label.begins_with("@") or label.begins_with("_MeshInstance3D_"):
		label=nodes[parent].name+".surface"+str(part.get_index())
	var entry:={"name":label,"parent":parent,"matrix":_matrix(part)}
	if part is MeshInstance3D and part.mesh:
		entry.mesh=_mesh(part.mesh)
		if entry.mesh<0:
			push_error("无法写入网格 "+str(part.get_path()))
			return false
		_material(part,entry)
	var index:=nodes.size()
	nodes.append(entry)
	parts.append(part)
	for child in part.get_children():
		if child is Node3D and not _capture(child,index): return false
	return true

func _sample(idle: bool) -> Dictionary:
	# 导出源裁片，避免对已经重新展开的网格重复减面、烘焙。
	Keeper.Profile.master=true
	actor=Keeper.new()
	root.add_child(actor)
	# 与 Keeper.condition 一样挂到脊柱，避免依赖玩家的存档、天气和负重。
	actor.rucksack=Gear.pack(actor,true)
	actor.spine.add_child(actor.rucksack)
	actor.rucksack.position=Gear.BACK
	actor.set_stride(Halls.CYCLE,HEIGHT)
	var frames:=[]
	var phase:=[]
	var count:=1 if idle else cycle_frames
	for tick in cycle_frames+count:
		var stride:=.25 if idle else float(tick%cycle_frames)/cycle_frames
		actor.perform("idle" if idle else "walk",stride,-1,0.,false,false,float(tick)/fps)
		if tick<cycle_frames: continue
		if tick==cycle_frames and not _capture(actor.root): return {}
		var frame:=[]
		for part in parts: frame.append(_matrix(part))
		frames.append(frame)
		phase.append(actor.finish.get_shader_parameter("step_phase"))
	var vic:={"id":"vic","nodes":nodes,"grip":[actor.grasp.x,actor.grasp.y],
		"tailoring":[0,0,0],"features":[.97,.27,.065,0.],"stride_m":0. if idle else Halls.CYCLE*1.7/HEIGHT}
	return {"unit":Keeper.UNIT,"actors":[vic],"meshes":meshes,"colors":colors,"uv2":uv2,
		"frames":frames,"fps":fps,"step_phase":phase}

func _export() -> void:
	var out:=OS.get_environment("FOG_KEEPER_OUT")
	if out=="": out=ProjectSettings.globalize_path("res://../build/keeper").simplify_path()
	if DirAccess.make_dir_recursive_absolute(out)!=OK:
		push_error("无法创建 "+out)
		quit(1)
		return
	geometry=FileAccess.open(out.path_join("standing.bin"),FileAccess.WRITE)
	paint=FileAccess.open(out.path_join("colors.bin"),FileAccess.WRITE)
	masks=FileAccess.open(out.path_join("uv2.bin"),FileAccess.WRITE)
	if not geometry or not paint or not masks:
		push_error("无法写入网格、顶点色或 UV2 "+out)
		quit(1)
		return
	var idle:=OS.get_cmdline_user_args().has("--idle")
	var data:=_sample(idle)
	geometry.close()
	paint.close()
	masks.close()
	parts.clear()
	forms.clear()
	if actor: actor.free()
	if data.is_empty():
		quit(1)
		return
	var meta:=FileAccess.open(out.path_join("standing.json"),FileAccess.WRITE)
	if not meta or not meta.store_string(JSON.stringify(data,"",true,true)):
		push_error("无法写入 standing.json")
		quit(1)
		return
	meta.close()
	print("Keeper %s · %d frames @ %d fps / %d nodes / %d meshes · %s"%[
		"idle" if idle else "walk",data.frames.size(),fps,nodes.size(),meshes.size(),out])
	quit()
