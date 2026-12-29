extends SceneTree
## 片头近景离线细分。保留眼球、衣领硬边与面部关节标记，不影响街景模型和存档。
const Actor=preload("res://world/keeper_3d.gd")
const FOLDER:="res://art/anatomy/"
var deep:=false
var vertices:PackedVector3Array
var normals:PackedVector3Array
var colours:PackedColorArray
var uv:PackedVector2Array
var second:PackedVector2Array
var paint:PackedFloat32Array
var seams:Dictionary

func _initialize()->void:
	var boy:=Actor.new("buyer")
	boy.as_guest("buyer","shed_milo","dockworker")
	var vic:=Actor.new()
	for man in [boy,vic]:
		var adult:bool=man==vic
		var head:ArrayMesh=man.head.get_node("Skull").mesh
		var a:=head.surface_get_arrays(0)
		var source_count:int=a[0].size()
		var result:=_finish(a,adult)
		var path:=FOLDER+("shed_vic" if adult else "shed_milo")+".res"
		var code:=ResourceSaver.save(result,path,ResourceSaver.FLAG_COMPRESS)
		print(path," ",source_count," > ",vertices.size()," ",code)
		if code!=OK:
			quit(1)
			return
	boy.free()
	vic.free()
	quit()

func _finish(a:Array,adult:bool)->ArrayMesh:
	vertices=a[Mesh.ARRAY_VERTEX]
	normals=a[Mesh.ARRAY_NORMAL]
	uv=a[Mesh.ARRAY_TEX_UV]
	if adult:
		second=a[Mesh.ARRAY_TEX_UV2]
		colours=a[Mesh.ARRAY_COLOR]
		paint=a[Mesh.ARRAY_CUSTOM0]
	var triangles:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	deep=adult
	for pass_id in (1 if adult else 2):
		seams={}
		var output:=PackedInt32Array()
		for k in range(0,triangles.size(),3):
			var x:=triangles[k]
			var y:=triangles[k+1]
			var z:=triangles[k+2]
			var surface:=paint[4*x] if deep else uv[x].x
			if surface>5.5:
				output.append_array(PackedInt32Array([x,y,z]))
				continue
			var xy:=_middle(x,y)
			var yz:=_middle(y,z)
			var zx:=_middle(z,x)
			output.append_array(PackedInt32Array([x,xy,zx,xy,y,yz,zx,yz,z,xy,yz,zx]))
		triangles=output
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=triangles
	var format:=0
	if deep:
		arrays[Mesh.ARRAY_TEX_UV2]=second
		arrays[Mesh.ARRAY_COLOR]=colours
		arrays[Mesh.ARRAY_CUSTOM0]=paint
		format=Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m:=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},format)
	return m

func _middle(a:int,b:int)->int:
	# 共享边用相同切线作 Hermite 插值。法线在局部切平面上修正，保留鼻翼与上唇。
	var edge:=Vector2i(mini(a,b),maxi(a,b))
	if seams.has(edge): return seams[edge]
	var next:=vertices.size()
	seams[edge]=next
	var na:=normals[a]
	var nb:=normals[b]
	var v:=vertices[b]-vertices[a]
	var d:=(na+nb).normalized()
	var correction:=(nb*v.dot(nb)-na*v.dot(na))*.125
	var stiffness:=smoothstep(.04,.74,na.dot(nb))
	vertices.append((vertices[a]+vertices[b])*.5+correction*stiffness)
	var n:=(d-v.normalized()*d.dot(v.normalized())*.52*stiffness).normalized()
	normals.append(n)
	uv.append((uv[a]+uv[b])*.5)
	if deep:
		second.append((second[a]+second[b])*.5)
		colours.append(colours[a].lerp(colours[b],.5))
		for j in 4: paint.append((paint[4*a+j]+paint[4*b+j])*.5)
	return next
