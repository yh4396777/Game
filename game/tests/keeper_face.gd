extends SceneTree
## 用实际导入的头部复查两个眼球和下颌。带 -- --shots 时还对比材质和雨夜光照。
const Keeper = preload("res://world/keeper_3d.gd")
const Field=preload("res://world/keeper_model.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, label:String) -> void:
	if not ok:
		push_error(label)
		errors+=1

func inspect(m) -> void:
	var skull:MeshInstance3D=m.head.get_node("Skull")
	var skin:Texture2D=m.complexion.get_shader_parameter("keeper_atlas")
	check(skin!=null and skin.get_size()==Vector2(2048,2048) and skull.material_override==m.complexion,"脸部贴图与材质")
	check(m.finish.get_shader_parameter("keeper_atlas")==skin and m.surface.get_shader_parameter("keeper_atlas")==skin,"整套角色共用底色图集")
	check(m.head.get_node("Auricle").material_override==m.complexion,"耳廓与脸部光照一致")
	var link:MeshInstance3D=m.head.get_node("EarLink")
	check(link.material_override==m.surface and link.mesh.get_aabb().position.z>0.,"耳后接头只在留疤这侧")
	for part in [m.head.get_node("Salt"),link,m.spine.get_node("Layers"),m.spine.get_node("Layers/Shoulder1"),m.spine.get_node("Layers/Shoulder-1")]:
		var geo:Array=part.mesh.surface_get_arrays(0)
		var points:PackedVector3Array=geo[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=geo[Mesh.ARRAY_NORMAL]
		var index:PackedInt32Array=geo[Mesh.ARRAY_INDEX]
		var ok:=not index.is_empty() and index.size()%3==0 and points.size()==normals.size()
		for i in points.size():
			if not ok: break
			ok=points[i].is_finite() and normals[i].is_normalized()
		for i in range(0,index.size(),3):
			if not ok: break
			var a:=points[index[i]]
			ok=(points[index[i+1]]-a).cross(points[index[i+2]]-a).length_squared()>0.
		check(ok,"实装部件的顶点、法线和三角面 "+str(part.name))
	var data:=skull.mesh.surface_get_arrays(0)
	var xyz:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var slots:PackedFloat32Array=data[Mesh.ARRAY_CUSTOM0]
	var atlas:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var colors:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var eyes:=[Rect2(.5,.5,0,0),Rect2(.5,.5,0,0)]
	var cheek:=[0,0]
	var valid:=true
	var mirrored:={}
	var beard:=0
	for i in xyz.size():
		var p:=xyz[i]
		var uv:=atlas[i]
		var side:=int(p.z>0)
		if slots[i*4]==8:
			beard+=1
			continue
		mirrored[p]=true
		if slots[i*4]==5:
			eyes[side]=eyes[side].expand(uv)
		elif slots[i*4]==4 and absf(p.z)>16 and p.y>21 and p.y<36 and colors[i].a>.4:
			cheek[side]+=1
			valid=valid and absf(uv.x-.5)<.27
	var asymmetric:=0
	for point:Vector3 in mirrored:
		if not mirrored.has(point*Vector3(1,1,-1)): asymmetric+=1
	check(asymmetric==0 and mirrored.size()>9000,"面部中线与左右顶点")
	check(beard>1000,"上唇与下颌须束保留几何")
	print("Face ",mirrored.size()," mirror points, ",asymmetric," unmatched, ",beard," beard vertices")
	for i in 2:
		check(cheek[i]>50 and valid,"鬓角不取原画里的耳朵")
		check(eyes[i].get_center().distance_to(Vector2(.5,.5))<.01 and eyes[i].size.distance_to(Vector2(.9,.9))<.02,"眼球各自展开")
	for worn in [false,true,false]:
		m.wear_glasses(worn)
		check(link.is_visible_in_tree(),"摘镜后接头仍在")
		check(m.head.get_node("Glasses").visible==worn and skull.material_override==m.complexion,"摘戴眼镜不换肤")

func inspect_model() -> void:
	var triangles:=0
	check(Field.PIECES.get_item_list().size()==31,"角色部件齐全")
	for id in Field.PIECES.get_item_list():
		var path:=Field.PIECES.get_item_name(id)
		var a:=Field.PIECES.get_item_mesh(id).surface_get_arrays(0)
		var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
		var tag:PackedFloat32Array=a[Mesh.ARRAY_CUSTOM0]
		var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		triangles+=idx.size()/3
		var valid:=idx.size()%3==0 and n.size()==p.size() and uv.size()==p.size() and tag.size()==4*p.size()
		for i in p.size():
			if not valid: break
			valid=p[i].is_finite() and n[i].is_normalized() and tag[i*4+2]==2. and uv[i].is_finite() and uv[i]==uv[i].clamp(Vector2.ZERO,Vector2.ONE)
		check(valid,path+" 法线与贴图边界")
		for j in range(0,idx.size(),3):
			var b:=idx[j]
			var c:=idx[j+1]
			var d:=idx[j+2]
			if (p[c]-p[b]).cross(p[d]-p[b]).length_squared()==0. or (uv[c]-uv[b]).cross(uv[d]-uv[b])==0.:
				check(false,path+" 退化的几何或 UV 三角面")
				break
	print("Keeper geometry ",triangles," triangles")
	check(triangles>=100000 and triangles<=225000,"角色精度和面数预算")

func shot(folder:String, name_tag:String) -> Image:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	if name_tag!="":
		check(frame.save_png(folder.path_join(name_tag+".png"))==OK,"保存 "+name_tag)
	return frame

func render(m) -> void:
	var folder:=OS.get_environment("FOG_FACE_SHOTS")
	if folder=="": folder=ProjectSettings.globalize_path("res://../build/keeper-face")
	DirAccess.make_dir_recursive_absolute(folder)
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=.405
	cam.near=.01
	cam.current=true
	cam.environment=Environment.new()
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color("#383d40")
	var center:Vector3=m.head.to_global(Vector3(-3,28,0))
	for angle in [0,44,-44,86,-86]:
		var a:=deg_to_rad(angle)
		cam.global_position=center+m.head.global_basis.orthonormalized()*Vector3(-cos(a),.05,sin(a))
		cam.look_at(center)
		m.lighting(Color(.70,.77,.87),Color(.8,.64,.48),-.5)
		m.wear_glasses(false)
		m.complexion.set_shader_parameter("torch",0.)
		m.complexion.set_shader_parameter("wet",0.)
		var face:=await shot(folder,"face"+str(angle))
		if angle==0:
			# Changing the leather swatch used to recolour exactly half of Lei's face.
			var swatch:=Image.create_empty(4,4,false,Image.FORMAT_RGB8)
			swatch.fill(Color.BLACK)
			m.complexion.set_shader_parameter("hide_grain",ImageTexture.create_from_image(swatch))
			var dark:=await shot(folder,"")
			check(face.get_data()==dark.get_data(),"更换皮革样本不影响皮肤")
			m.complexion.set_shader_parameter("hide_grain",null)
		m.wear_glasses(true)
		await shot(folder,"shades"+str(angle))
		m.lighting(Color(.27,.37,.48),Color(.55,.37,.21),.64)
		m.complexion.set_shader_parameter("torch",1.)
		m.complexion.set_shader_parameter("wet",.45)
		await shot(folder,"night"+str(angle))

func run() -> void:
	var actor:=Keeper.new()
	root.add_child(actor)
	actor.set_process(false)
	inspect_model()
	inspect(actor)
	if "--shots" in OS.get_cmdline_user_args(): await render(actor)
	print("Keeper face failures ",errors)
	quit(int(errors!=0))
